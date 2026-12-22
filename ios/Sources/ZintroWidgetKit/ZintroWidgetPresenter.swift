#if canImport(UIKit)
import UIKit
import ZintroWidgetCore

public enum ZintroWidgetPresentationStyle: Sendable {
    /// Page sheet with medium/large detents, matching the rounded panel design.
    case sheet
    /// Edge-to-edge, for hosts that want the widget to own the screen.
    case fullScreen
}

@MainActor
public enum ZintroWidgetPresenter {
    /// Presents the widget and returns its controller so the host can keep it,
    /// send commands, or observe events.
    @discardableResult
    public static func present(
        from presenter: UIViewController,
        configuration: ZintroWidgetConfiguration,
        style: ZintroWidgetPresentationStyle = .sheet,
        onEvent: ((ZintroWidgetEvent) -> Void)? = nil,
        onExternalLink: ((URL) -> Void)? = nil
    ) -> ZintroWidgetViewController {
        let controller = ZintroWidgetViewController(configuration: configuration)
        controller.onEvent = onEvent
        controller.onExternalLink = onExternalLink

        switch style {
        case .sheet:
            if configuration.panelCorners == .flat {
                controller.modalPresentationStyle = .fullScreen
                break
            }
            controller.modalPresentationStyle = .pageSheet
            if let sheet = controller.sheetPresentationController {
                sheet.detents = [.medium(), .large()]
                sheet.selectedDetentIdentifier = .large
                sheet.prefersGrabberVisible = false
                // Matches the widget panel's rounded-t-[26px].
                sheet.preferredCornerRadius = 26
                sheet.prefersScrollingExpandsWhenScrolledToEdge = true
                sheet.prefersEdgeAttachedInCompactHeight = true
                sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
            }
        case .fullScreen:
            controller.modalPresentationStyle = .fullScreen
        }

        presenter.present(controller, animated: true)
        return controller
    }
}
#endif
