#if canImport(UIKit)
import Foundation
import WebKit
import ZintroWidgetCore

/// Receives shim messages from the page and parses them into typed events.
///
/// The coordinator is retained by the WKUserContentController; the controller
/// closure below captures only the owner weakly, so there is no retain cycle.
@MainActor
final class ZintroWidgetBridgeCoordinator: NSObject, WKScriptMessageHandler {
    var onEvent: ((ZintroWidgetEvent) -> Void)?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == ZintroWidgetBridge.messageHandlerName else { return }
        guard let body = message.body as? [String: Any] else { return }
        guard body["kind"] as? String == "widget" else { return }
        guard let data = body["data"] as? [String: Any] else { return }
        guard let type = data["type"] as? String else { return }
        guard let event = ZintroWidgetEvent(type: type, publicId: data["publicId"] as? String) else {
            return
        }
        onEvent?(event)
    }
}
#endif
