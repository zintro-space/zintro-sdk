#if canImport(UIKit)
import AVFoundation
import UIKit
import WebKit
import ZintroWidgetCore

/// Hosts the web widget in a WKWebView sized above the keyboard.
///
/// The WebView's bottom is pinned to `keyboardLayoutGuide.top`, so the CSS
/// viewport itself shrinks when the keyboard opens. The widget's `100dvh`
/// layout then reflows and the composer stays visible without any
/// `visualViewport` guessing or width changes.
@MainActor
public final class ZintroWidgetWebView: UIView {
    public let webView: WKWebView
    public let configuration: ZintroWidgetConfiguration

    /// Called for every allow-listed widget event.
    public var onEvent: ((ZintroWidgetEvent) -> Void)?
    /// Called for links that must leave the widget.
    public var onExternalLink: ((URL) -> Void)?

    private let bridge: ZintroWidgetBridgeCoordinator
    private let audioSession: ZintroWidgetAudioSession
    private var isReady = false
    private enum QueuedCommand {
        case legacy(ZintroWidgetCommand)
        case host(ZintroWidgetHostCommand)
    }
    private var pendingCommands: [QueuedCommand] = []
    private var pendingHostCommands: [String: ([String: Any]?, Error?) -> Void] = [:]
    private var didLoad = false
    private var didTearDown = false
    private var isClosingGracefully = false

    /// Opt-in for `getUserMedia({ video })`. The widget only records audio
    /// (voice notes/calls), and granting camera would require the host app to
    /// ship `NSCameraUsageDescription`; off by default to avoid a crash.
    public var allowCamera = false

    public convenience init(
        configuration: ZintroWidgetConfiguration,
        dataStore: WKWebsiteDataStore? = nil
    ) {
        self.init(
            configuration: configuration,
            dataStore: dataStore,
            audioSession: ZintroWidgetAudioSession()
        )
    }

    init(
        configuration: ZintroWidgetConfiguration,
        dataStore: WKWebsiteDataStore? = nil,
        audioSession: ZintroWidgetAudioSession
    ) {
        self.configuration = configuration
        self.audioSession = audioSession

        let bridge = ZintroWidgetBridgeCoordinator()
        let webConfiguration = WKWebViewConfiguration()
        webConfiguration.websiteDataStore = dataStore ?? .default()
        webConfiguration.defaultWebpagePreferences.allowsContentJavaScript = true
        webConfiguration.allowsInlineMediaPlayback = true
        webConfiguration.mediaTypesRequiringUserActionForPlayback = []
        webConfiguration.applicationNameForUserAgent =
            "ZintroWidgetKit/\(ZintroWidgetBridge.scriptVersion)"
        webConfiguration.userContentController.add(
            bridge,
            name: ZintroWidgetBridge.messageHandlerName
        )
        webConfiguration.userContentController.addUserScript(
            WKUserScript(
                source: ZintroWidgetBridge.documentStartScript(),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        self.bridge = bridge
        self.webView = WKWebView(frame: .zero, configuration: webConfiguration)
        super.init(frame: .zero)

        bridge.onEvent = { [weak self] event in
            self?.handle(event)
        }
        bridge.onCommandResult = { [weak self] response in
            self?.handle(response)
        }

        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.delegate = self
        lockZoom()
        // Let the footer paint through the home-indicator area; the page's
        // safe-area padding keeps the footer copy above the indicator.
        if #available(iOS 17.0, *) {
            keyboardLayoutGuide.usesBottomSafeArea = false
        }
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.scrollView.alwaysBounceVertical = false
        webView.scrollView.bounces = false
        if #available(iOS 16.4, *) {
            #if DEBUG
            webView.isInspectable = true
            #endif
        }
        addSubview(webView)

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            // Available since iOS 15: the guide tracks the keyboard, and when
            // it is hidden it sits at the bottom safe area.
            webView.bottomAnchor.constraint(equalTo: keyboardLayoutGuide.topAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Keeps the native widget panel fixed at 1x. Native WebViews otherwise
    /// magnify on pinch/double-tap even when the web bundle is sized for a
    /// phone; disabling both the scroll view scale and page zoom keeps the
    /// panel unzoomable like the Capacitor shell.
    private func lockZoom() {
        webView.pageZoom = 1
        let scrollView = webView.scrollView
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 1
        scrollView.bouncesZoom = false
        scrollView.pinchGestureRecognizer?.isEnabled = false
        for recognizer in scrollView.gestureRecognizers ?? [] {
            if let tap = recognizer as? UITapGestureRecognizer, tap.numberOfTapsRequired >= 2 {
                tap.isEnabled = false
            }
        }
        if scrollView.zoomScale != 1 {
            scrollView.setZoomScale(1, animated: false)
        }
    }

    /// Loads the widget once. Repeated calls are ignored.
    public func load() {
        guard !didLoad else { return }
        guard let url = ZintroWidgetURL.make(configuration) else { return }
        didLoad = true
        webView.load(URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 60))
    }

    public func reload() {
        resetBridgeState()
        webView.reload()
    }

    /// Queues commands until the widget reports `ready`, so a caller cannot
    /// race the page's listener registration.
    public func send(_ command: ZintroWidgetCommand) {
        guard isReady else {
            pendingCommands.append(.legacy(command))
            return
        }
        evaluate(command)
    }

    /// Sends a host catalog command (`getUnread`, `markRead`, ...) with an id
    /// and resolves the completion when the widget posts a matching result.
    public func sendHostCommand(
        _ command: ZintroWidgetHostCommandName,
        args: [String: Any] = [:],
        completion: (([String: Any]?, Error?) -> Void)? = nil
    ) {
        guard !didTearDown else {
            completion?(nil, ZintroWidgetCommandError(code: "destroyed", message: "Widget is not available"))
            return
        }
        let request = ZintroWidgetHostCommand(
            id: UUID().uuidString,
            command: command,
            args: args
        )
        if let completion {
            pendingHostCommands[request.id] = completion
        }
        guard isReady else {
            pendingCommands.append(.host(request))
            return
        }
        evaluateHost(request)
    }

    /// Tells the widget page to end any active call/share before the host tears
    /// the WebView down. Best effort: the native teardown still proceeds.
    public func notifyClosing() {
        guard !didTearDown, isReady,
              let script = ZintroWidgetJavaScript.command(.close) else {
            return
        }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    /// Graceful close used for user-initiated dismissals so the page can end
    /// the call with a keepalive request and stop capture tracks first.
    public func closeGracefully(completion: (() -> Void)? = nil) {
        guard !didTearDown, !isClosingGracefully else {
            completion?()
            return
        }
        isClosingGracefully = true
        notifyClosing()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            self.isClosingGracefully = false
            self.tearDown()
            completion?()
        }
    }

    public func tearDown() {
        guard !didTearDown else { return }
        didTearDown = true
        audioSession.restore()
        webView.stopLoading()
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: ZintroWidgetBridge.messageHandlerName
        )
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        bridge.onEvent = nil
        bridge.onCommandResult = nil
        pendingCommands.removeAll()
        let pending = pendingHostCommands
        pendingHostCommands.removeAll()
        for completion in pending.values {
            completion(
                nil,
                ZintroWidgetCommandError(
                    code: "destroyed",
                    message: "Widget was closed before the command completed"
                )
            )
        }
        webView.removeFromSuperview()
    }

    /// A new document has started loading: it has not sent `ready` yet, so
    /// commands must queue again until it does.
    private func resetBridgeState() {
        isReady = false
    }

    private func handle(_ event: ZintroWidgetEvent) {
        if event == .ready {
            isReady = true
            let queued = pendingCommands
            pendingCommands.removeAll()
            for command in queued {
                switch command {
                case let .legacy(legacy):
                    evaluate(legacy)
                case let .host(host):
                    evaluateHost(host)
                }
            }
        }
        onEvent?(event)
    }

    private func handle(_ response: ZintroWidgetCommandResponse) {
        guard let completion = pendingHostCommands.removeValue(forKey: response.id) else {
            return
        }
        if response.ok {
            completion(response.result as? [String: Any], nil)
            return
        }
        completion(
            nil,
            response.error
                ?? ZintroWidgetCommandError(
                    code: "widget_error",
                    message: "Widget command failed"
                )
        )
    }

    private func evaluate(_ command: ZintroWidgetCommand) {
        guard let script = ZintroWidgetJavaScript.command(command) else { return }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private func evaluateHost(_ command: ZintroWidgetHostCommand) {
        guard let script = ZintroWidgetJavaScript.hostCommand(command) else { return }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }
}

// MARK: - Navigation policy

extension ZintroWidgetWebView: WKNavigationDelegate {
    public func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation?
    ) {
        resetBridgeState()
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        lockZoom()
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        // Non-web schemes (mailto:, tel:, custom apps) always leave the widget.
        let scheme = url.scheme?.lowercased() ?? ""
        guard scheme == "https" || scheme == "http" else {
            if scheme != "about" && scheme != "data" && scheme != "blob" {
                openExternal(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
            return
        }

        let targetFrame = navigationAction.targetFrame
        let isMainFrame = targetFrame?.isMainFrame ?? true
        let trusted = ZintroWidgetURL.isTrustedHost(url, configuration: configuration)

        // A clicked link to another site is a normal browser action.
        if isMainFrame,
           navigationAction.navigationType == .linkActivated,
           !trusted {
            openExternal(url)
            decisionHandler(.cancel)
            return
        }

        // window.open without a target frame: trusted flows stay in the same
        // WebView, everything else leaves. (When WKUIDelegate returns nil for
        // createWebViewWith, WebKit cancels before this branch is reached; the
        // delegate below performs the same hand-off.)
        if targetFrame == nil {
            if trusted {
                webView.load(URLRequest(url: url))
            } else {
                openExternal(url)
            }
            decisionHandler(.cancel)
            return
        }

        decisionHandler(.allow)
    }

    /// Falls back to the system browser so a link is never silently dropped
    /// when the host did not install an `onExternalLink` handler.
    private func openExternal(_ url: URL) {
        if let onExternalLink {
            onExternalLink(url)
        } else {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Zoom policy

extension ZintroWidgetWebView: UIScrollViewDelegate {
    public func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        nil
    }

    public func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) {
        scrollView.pinchGestureRecognizer?.isEnabled = false
        scrollView.setZoomScale(1, animated: false)
    }
}

// MARK: - UI policy

extension ZintroWidgetWebView: WKUIDelegate {
    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        // WebKit calls this for `target=_blank`/`window.open`. Trusted hosts
        // keep loading in the same WebView; everything else opens outside.
        if let url = navigationAction.request.url {
            if ZintroWidgetURL.isTrustedHost(url, configuration: self.configuration) {
                webView.load(URLRequest(url: url))
            } else {
                openExternal(url)
            }
        }
        return nil
    }

    public func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        let sameHost =
            origin.host.lowercased() == configuration.widgetOrigin.host?.lowercased()
            && origin.protocol.lowercased() == configuration.widgetOrigin.scheme?.lowercased()
        guard sameHost else {
            decisionHandler(.deny)
            return
        }
        // Resolve the app's system microphone/camera permission first. Asking
        // through AVFoundation once makes iOS persist the grant/denial in
        // Settings instead of re-prompting every widget session.
        resolveMediaCaptureAccess(type: type) { [weak self] allowed in
            DispatchQueue.main.async {
                guard let self else {
                    decisionHandler(.deny)
                    return
                }
                if allowed && Self.captureRequestsMicrophone(type) {
                    self.audioSession.activateForVoiceCapture()
                }
                decisionHandler(allowed ? .grant : .deny)
            }
        }
    }

    static func captureRequestsMicrophone(_ type: WKMediaCaptureType) -> Bool {
        switch type {
        case .microphone, .cameraAndMicrophone:
            return true
        case .camera:
            return false
        @unknown default:
            return false
        }
    }

    private func resolveMediaCaptureAccess(
        type: WKMediaCaptureType,
        completion: @escaping (Bool) -> Void
    ) {
        switch type {
        case .microphone:
            requestDeviceAccess(.audio, completion: completion)
        case .camera:
            guard allowCamera else {
                completion(false)
                return
            }
            requestDeviceAccess(.video, completion: completion)
        case .cameraAndMicrophone:
            guard allowCamera else {
                completion(false)
                return
            }
            requestDeviceAccess(.audio) { [weak self] audioGranted in
                guard audioGranted, let self else {
                    completion(false)
                    return
                }
                self.requestDeviceAccess(.video) { videoGranted in
                    completion(audioGranted && videoGranted)
                }
            }
        @unknown default:
            completion(false)
        }
    }

    private func requestDeviceAccess(
        _ mediaType: AVMediaType,
        completion: @escaping (Bool) -> Void
    ) {
        switch AVCaptureDevice.authorizationStatus(for: mediaType) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: mediaType) { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let presenter = parentViewController else {
            completionHandler()
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        presenter.present(alert, animated: true)
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let presenter = parentViewController else {
            completionHandler(false)
            return
        }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        presenter.present(alert, animated: true)
    }
}

private extension UIView {
    var parentViewController: UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }
}
#endif
