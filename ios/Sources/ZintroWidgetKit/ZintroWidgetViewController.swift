#if canImport(UIKit)
import UIKit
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
    private var lastSafeArea: (top: Int, bottom: Int)?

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
        if isBeingDismissed || isMovingFromParent {
            widgetView.tearDown()
        }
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

    public func close() {
        if let onClose {
            onClose()
        } else {
            dismiss(animated: true)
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
        case .configForbidden:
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
    }

    private func openExternal(_ url: URL) {
        if let onExternalLink {
            onExternalLink(url)
        } else {
            UIApplication.shared.open(url)
        }
    }
}

extension ZintroWidgetViewController: UIAdaptivePresentationControllerDelegate {
    public func presentationControllerDidDismiss(
        _ presentationController: UIPresentationController
    ) {
        onDismiss?()
    }
}
#endif
