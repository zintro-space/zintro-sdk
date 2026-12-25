#if canImport(UIKit)
import UIKit
import UserNotifications
import ZintroWidgetCore

/// A ready-to-present widget panel.
///
/// It orchestrates the same handshake as the browser embed: on `ready` send
/// prefill, then `open`; on `minimize` close or collapse; on `maximize` toggle
/// the sheet detent.
@MainActor
public final class ZintroWidgetViewController: UIViewController {
    public let configuration: ZintroWidgetConfiguration
    public let widgetView: ZintroWidgetWebView

    public var onEvent: ((ZintroWidgetEvent) -> Void)?
    public var onExternalLink: ((URL) -> Void)?
    public var onClose: (() -> Void)?
    /// Called when the visitor swipes the sheet down. Hosts should drop their
    /// reference to this controller here; the WebView is torn down already.
    public var onDismiss: (() -> Void)?

    /// When true (default) `zintro-widget-maximize` toggles medium/large.
    public var expandsOnMaximize = true
    /// When true (default) `zintro-widget-minimize` dismisses the panel.
    public var minimizeDismisses = true
    /// True while the controller/WebView is retained hidden for keep-alive.
    public private(set) var isMinimizedForKeepAlive = false
    /// Current expanded state when the controller owns a sheet.
    public private(set) var isMaximized = false
    private var lastSafeArea: (top: Int, bottom: Int)?
    private var isExplicitlyClosing = false

    public init(configuration: ZintroWidgetConfiguration) {
        self.configuration = configuration
        self.widgetView = ZintroWidgetWebView(configuration: configuration)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = configuration.panelCorners == .flat ? .fullScreen : .pageSheet
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        // The widget panel is always light; matching the footer background
        // avoids a dark strip under the home indicator on the native host.
        view.backgroundColor = .white

        widgetView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(widgetView)
        NSLayoutConstraint.activate([
            widgetView.topAnchor.constraint(equalTo: view.topAnchor),
            widgetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            widgetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            widgetView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        widgetView.onEvent = { [weak self] event in
            self?.handle(event)
        }
        widgetView.onExternalLink = { [weak self] url in
            self?.openExternal(url)
        }
        widgetView.load()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleAppDidEnterBackground() {
        widgetView.send(.appForeground(false))
    }

    @objc private func handleAppWillEnterForeground() {
        widgetView.send(.appForeground(true))
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // `presentationController` only exists once the controller is about
        // to be presented, so wire the swipe-down delegate here.
        presentationController?.delegate = self
        configureSheetIfNeeded()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        sendSafeArea()
    }

    private func sendSafeArea() {
        let insets = view.safeAreaInsets
        let top = Int(insets.top.rounded())
        let bottom = Int(insets.bottom.rounded())
        if let last = lastSafeArea, last.top == top, last.bottom == bottom {
            return
        }
        lastSafeArea = (top, bottom)
        widgetView.send(.safeArea(top: top, bottom: bottom, keyboardOpen: false))
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed || isMovingFromParent else { return }
        if configuration.effectiveKeepAlive && isMinimizedForKeepAlive {
            // Retain the controller/WebView hidden; explicit close/dismiss
            // clears the minimized flag and tears down normally.
            return
        }
        widgetView.closeGracefully()
    }

    /// Applies the panel's medium/large sheet detents when the host presents
    /// this controller directly (Capacitor, Flutter) instead of via
    /// `ZintroWidgetPresenter`.
    private func configureSheetIfNeeded() {
        guard configuration.panelCorners == .rounded else {
            return
        }
        guard let sheet = sheetPresentationController, sheet.detents.count < 2 else {
            return
        }
        sheet.detents = [.medium(), .large()]
        sheet.selectedDetentIdentifier = .large
        sheet.prefersGrabberVisible = false
        sheet.preferredCornerRadius = 26
        sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        sheet.prefersEdgeAttachedInCompactHeight = true
        sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
    }

    /// Sends a command after the widget is ready (commands are queued before).
    public func send(_ command: ZintroWidgetCommand) {
        widgetView.send(command)
    }

    /// Restores a controller/WebView retained hidden by keep-alive. Call this
    /// before re-presenting the controller on the next host `open`.
    public func restore() {
        isMinimizedForKeepAlive = false
        widgetView.isHidden = false
        widgetView.send(.open)
    }

    /// Alias for hosts that prepare a retained controller before presenting.
    public func prepareForPresentation() {
        restore()
    }

    /// Explicitly closes the widget and tears down the WebView, even when
    /// keep-alive is enabled.
    public func close() {
        isExplicitlyClosing = true
        isMinimizedForKeepAlive = false
        widgetView.closeGracefully()
        if let onClose {
            onClose()
        } else {
            dismiss(animated: true)
        }
    }

    /// Explicitly destroys the controller/WebView without invoking
    /// `onClose`/`onDismiss` callbacks. Used by plugin hosts replacing or
    /// closing an instance they own.
    public func destroy(animated: Bool = true, completion: (() -> Void)? = nil) {
        isExplicitlyClosing = true
        isMinimizedForKeepAlive = false
        widgetView.notifyClosing()
        widgetView.tearDown()
        if presentingViewController != nil {
            dismiss(animated: animated, completion: completion)
        } else {
            completion?()
        }
    }

    func handle(_ event: ZintroWidgetEvent) {
        switch event {
        case .ready:
            sendPrefill()
            widgetView.send(.open)
        case .minimize:
            handleMinimize()
        case .maximize:
            handleMaximize()
        default:
            break
        }
        onEvent?(event)
    }

    private func sendPrefill() {
        guard let command = handshakePrefillCommand() else {
            return
        }
        widgetView.send(command)
    }

    /// The prefill command sent on `ready`. `hidePrefill` only controls the
    /// `hide_prefill` URL flag (and therefore which fields are hidden); it
    /// must never erase the values the host supplied for storage and submit.
    func handshakePrefillCommand() -> ZintroWidgetCommand? {
        let hasTheme = configuration.themeColor != nil && configuration.themeColorEnd != nil
        guard !configuration.prefill.isEmpty || hasTheme || configuration.pagePath != nil else {
            return nil
        }
        return .prefill(
            prefill: configuration.prefill,
            themeColor: configuration.themeColor,
            themeColorEnd: configuration.themeColorEnd,
            pagePath: configuration.pagePath
        )
    }

    private func handleMinimize() {
        if configuration.effectiveKeepAlive {
            hideForKeepAlive()
            return
        }
        guard let sheet = sheetPresentationController else {
            close()
            return
        }
        if minimizeDismisses || sheet.detents.count < 2 {
            close()
            return
        }
        sheet.animateChanges {
            sheet.selectedDetentIdentifier = .medium
        }
        isMaximized = false
    }

    private func hideForKeepAlive() {
        isMinimizedForKeepAlive = true
        widgetView.isHidden = true
        if presentingViewController != nil {
            dismiss(animated: true)
        }
    }

    private func handleMaximize() {
        guard expandsOnMaximize, let sheet = sheetPresentationController, sheet.detents.count > 1 else {
            return
        }
        let next: UISheetPresentationController.Detent.Identifier =
            sheet.selectedDetentIdentifier == .large ? .medium : .large
        sheet.animateChanges {
            sheet.selectedDetentIdentifier = next
        }
        isMaximized = next == .large
    }

    private func openExternal(_ url: URL) {
        if let onExternalLink {
            onExternalLink(url)
        } else {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Host commands

    private func hostCommandError(
        _ code: String,
        _ message: String,
        scope: String = "command",
        retryable: Bool = false
    ) -> ZintroWidgetCommandError {
        ZintroWidgetCommandError(
            code: code,
            message: message,
            retryable: retryable,
            scope: scope
        )
    }

    private func normalizedId(_ value: String?, limit: Int) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(limit))
    }

    /// `getUnread` returns the authoritative widget-wide and per-conversation
    /// unread snapshot.
    public func getUnread(
        publicId: String? = nil,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        var args: [String: Any] = [:]
        if let publicId = normalizedId(publicId, limit: 200) {
            args["publicId"] = publicId
        }
        widgetView.sendHostCommand(.getUnread, args: args, completion: completion)
    }

    /// `markRead` clears unread for one conversation (or all when omitted).
    public func markRead(
        conversationId: String? = nil,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        var args: [String: Any] = [:]
        if let conversationId = normalizedId(conversationId, limit: 120) {
            args["conversationId"] = conversationId
        }
        widgetView.sendHostCommand(.markRead, args: args, completion: completion)
    }

    /// Opens an exact conversation (optionally focusing a message).
    public func openConversation(
        publicId: String? = nil,
        conversationId: String,
        messageId: String? = nil,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        openConversation(
            publicId: publicId,
            conversationId: conversationId,
            messageId: messageId,
            notificationOpened: false,
            completion: completion
        )
    }

    private func openConversation(
        publicId: String?,
        conversationId: String,
        messageId: String?,
        notificationOpened: Bool,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        guard let conversationId = normalizedId(conversationId, limit: 120) else {
            completion(
                nil,
                hostCommandError("invalid_arguments", "conversationId is required", scope: "navigation")
            )
            return
        }
        var args: [String: Any] = ["conversationId": conversationId]
        if let publicId = normalizedId(publicId, limit: 200) {
            args["publicId"] = publicId
        }
        if let messageId = normalizedId(messageId, limit: 120) {
            args["messageId"] = messageId
        }
        if notificationOpened {
            args["notificationOpened"] = true
        }
        widgetView.sendHostCommand(.openConversation, args: args, completion: completion)
    }

    /// Current widget state (open/minimized/visible/panel visibility/...).
    public func getState(completion: @escaping ([String: Any]?, Error?) -> Void) {
        widgetView.sendHostCommand(.getState, completion: completion)
    }

    /// Registers an APNs/FCM token with the widget session. The widget page
    /// attaches the signed visitor identity when forwarding to the API.
    public func registerPushToken(
        provider: String,
        platform: String,
        token: String,
        environment: String? = nil,
        locale: String? = nil,
        device: [String: Any]? = nil,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        let provider = provider.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let platform = platform.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider == "apns" || provider == "fcm" else {
            completion(nil, hostCommandError("invalid_provider", "provider must be apns or fcm", scope: "push"))
            return
        }
        guard platform == "ios" || platform == "android" else {
            completion(nil, hostCommandError("invalid_platform", "platform must be ios or android", scope: "push"))
            return
        }
        guard !token.isEmpty, token.count <= 4096 else {
            completion(nil, hostCommandError("invalid_token", "push token is required", scope: "push"))
            return
        }
        var args: [String: Any] = [
            "provider": provider,
            "platform": platform,
            "token": String(token.prefix(4096)),
        ]
        if let environment = normalizedId(environment, limit: 16) {
            args["environment"] = environment
        }
        if let locale = normalizedId(locale, limit: 35) {
            args["locale"] = locale
        }
        if let device = device {
            args["device"] = device
        }
        widgetView.sendHostCommand(.registerPushToken, args: args, completion: completion)
    }

    public func unregisterPushToken(
        provider: String,
        token: String,
        platform: String? = nil,
        completion: @escaping ([String: Any]?, Error?) -> Void
    ) {
        let provider = provider.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider == "apns" || provider == "fcm" else {
            completion(nil, hostCommandError("invalid_provider", "provider must be apns or fcm", scope: "push"))
            return
        }
        guard !token.isEmpty, token.count <= 4096 else {
            completion(nil, hostCommandError("invalid_token", "push token is required", scope: "push"))
            return
        }
        var args: [String: Any] = [
            "provider": provider,
            "token": String(token.prefix(4096)),
        ]
        if let platform = normalizedId(platform, limit: 16) {
            args["platform"] = platform.lowercased()
        }
        widgetView.sendHostCommand(.unregisterPushToken, args: args, completion: completion)
    }

    /// Handles a notification tap from the host app's push delegate and opens
    /// the exact conversation/message, emitting `notificationOpened`.
    public func handleNotificationOpened(
        payload: [String: Any],
        completion: (([String: Any]?, Error?) -> Void)? = nil
    ) {
        let data = Self.notificationPayloadData(payload)
        let publicId = Self.firstString(data, keys: ["publicId", "public_id"])
        let conversationId = Self.firstString(data, keys: ["conversationId", "conversation_id"])
        let messageId = Self.firstString(data, keys: ["messageId", "message_id"])
        guard let conversationId, !conversationId.isEmpty else {
            completion?(
                nil,
                hostCommandError("invalid_arguments", "conversationId is required", scope: "navigation")
            )
            return
        }
        openConversation(
            publicId: publicId,
            conversationId: conversationId,
            messageId: messageId,
            notificationOpened: true,
            completion: completion ?? { _, _ in }
        )
    }

    // MARK: - Push permission (native OS permission)

    public func getPushPermission(completion: @escaping ([String: Any]?, Error?) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let status = Self.pushPermissionStatus(settings.authorizationStatus)
            DispatchQueue.main.async {
                self?.emitPushPermission(status)
                completion(["status": status], nil)
            }
        }
    }

    public func requestPushPermission(completion: @escaping ([String: Any]?, Error?) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .badge, .sound]
        ) { [weak self] _, _ in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let status = Self.pushPermissionStatus(settings.authorizationStatus)
                DispatchQueue.main.async {
                    self?.emitPushPermission(status)
                    completion(["status": status], nil)
                }
            }
        }
    }

    private func emitPushPermission(_ status: String) {
        onEvent?(.pushPermissionChanged(ZintroWidgetPushPermissionPayload(status: status)))
    }

    nonisolated static func pushPermissionStatus(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .authorized, .provisional, .ephemeral:
            return "granted"
        case .denied:
            return "denied"
        case .notDetermined:
            return "prompt"
        @unknown default:
            return "unsupported"
        }
    }

    private static func notificationPayloadData(_ payload: [String: Any]) -> [String: Any] {
        var result = payload
        if let nested = payload["data"] as? [String: Any] {
            for (key, value) in nested where result[key] == nil {
                result[key] = value
            }
        }
        if let nested = payload["payload"] as? [String: Any] {
            for (key, value) in nested where result[key] == nil {
                result[key] = value
            }
        }
        if let raw = payload["payload"] as? String,
           let data = raw.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for (key, value) in parsed where result[key] == nil {
                result[key] = value
            }
        }
        return result
    }

    private static func firstString(_ payload: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = payload[key] as? String, !value.isEmpty {
                return value
            }
        }
        return nil
    }
}

extension ZintroWidgetViewController: UIAdaptivePresentationControllerDelegate {
    public func presentationControllerWillDismiss(
        _ presentationController: UIPresentationController
    ) {
        // Swiping the sheet down is the iOS "hide" gesture: with keep-alive we
        // retain the hidden WebView so active calls/screen shares keep running
        // and the next `open` restores the same widget session.
        guard configuration.effectiveKeepAlive,
              !isExplicitlyClosing,
              !isMinimizedForKeepAlive else {
            return
        }
        isMinimizedForKeepAlive = true
        widgetView.isHidden = true
        onEvent?(.minimize)
    }

    public func presentationControllerDidDismiss(
        _ presentationController: UIPresentationController
    ) {
        if configuration.effectiveKeepAlive && isMinimizedForKeepAlive {
            return
        }
        isExplicitlyClosing = false
        isMinimizedForKeepAlive = false
        widgetView.closeGracefully()
        onDismiss?()
    }
}
#endif
