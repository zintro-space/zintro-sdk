import Capacitor
import Foundation
import ZintroWidgetKit

@objc(ZintroWidgetPlugin)
public class ZintroWidgetPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ZintroWidgetPlugin"
    public let jsName = "ZintroWidget"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "open", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "close", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "send", returnType: CAPPluginReturnPromise),
    ]

    private var controller: ZintroWidgetViewController?

    @objc func open(_ call: CAPPluginCall) {
        guard let publicId = call.getString("publicId"), !publicId.isEmpty else {
            call.reject("publicId is required")
            return
        }
        let widgetOrigin =
            nonBlank(call.getString("widgetOrigin")).flatMap(URL.init(string:))
            ?? ZintroWidgetConfiguration.defaultWidgetOrigin
        let apiOrigin = nonBlank(call.getString("apiOrigin")).flatMap(URL.init(string:))
        let rawPrefill = call.getObject("prefill") ?? [:]
        let prefill = rawPrefill.compactMapValues { $0 as? String }

        let configuration: ZintroWidgetConfiguration
        do {
            configuration = try ZintroWidgetConfiguration(
                publicId: publicId,
                widgetOrigin: widgetOrigin,
                apiOrigin: apiOrigin,
                // Capacitor iOS serves the app from capacitor://localhost; the
                // API allow-lists it for every tenant.
                siteOrigin: nonBlank(call.getString("siteOrigin")) ?? "capacitor://localhost",
                hidePrefill: call.getBool("hidePrefill") ?? false,
                prefill: prefill,
                pagePath: call.getString("pagePath"),
                themeColor: call.getString("themeColor"),
                themeColorEnd: call.getString("themeColorEnd"),
                chatLocale: call.getString("chatLocale"),
                panelCorners: ZintroWidgetPanelCorners(raw: call.getString("panelCorners"))
            )
        } catch {
            call.reject("Invalid widget configuration: \(error)")
            return
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            guard let host = self.bridge?.viewController else {
                call.reject("No view controller to present from")
                return
            }
            self.present(configuration, from: host) { error in
                if let error {
                    call.reject(error)
                } else {
                    call.resolve()
                }
            }
        }
    }

    @objc func close(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            guard let self, let controller = self.controller else {
                call.resolve()
                return
            }
            self.controller = nil
            controller.dismiss(animated: true) { call.resolve() }
        }
    }

    @objc func send(_ call: CAPPluginCall) {
        guard let type = call.getString("type") else {
            call.reject("type is required")
            return
        }
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            switch type {
            case "open":
                controller.send(.open)
            case "prefill":
                let rawPrefill = call.getObject("prefill") ?? [:]
                controller.send(
                    .prefill(
                        prefill: rawPrefill.compactMapValues { $0 as? String },
                        themeColor: call.getString("themeColor"),
                        themeColorEnd: call.getString("themeColorEnd"),
                        pagePath: call.getString("pagePath")
                    )
                )
            default:
                call.reject("Unknown command type: \(type)")
                return
            }
            call.resolve()
        }
    }

    /// Dismisses any current sheet first, then presents on the main thread.
    /// Presenting while a dismissal is still in flight fails with "while a
    /// presentation is in progress".
    @MainActor
    private func present(
        _ configuration: ZintroWidgetConfiguration,
        from host: UIViewController,
        completion: @escaping (String?) -> Void
    ) {
        func presentNow() {
            let controller = ZintroWidgetViewController(configuration: configuration)
            controller.onEvent = { [weak self] event in
                self?.forward(event)
            }
            controller.onClose = { [weak self, weak controller] in
                guard let self, let controller else { return }
                if self.controller === controller {
                    self.controller = nil
                }
                controller.dismiss(animated: true)
            }
            controller.onDismiss = { [weak self, weak controller] in
                guard let self, let controller else { return }
                if self.controller === controller {
                    self.controller = nil
                }
            }
            host.topPresenter().present(controller, animated: true) {
                completion(nil)
            }
            self.controller = controller
        }

        if let existing = controller {
            controller = nil
            existing.dismiss(animated: true, completion: presentNow)
        } else {
            presentNow()
        }
    }

    @MainActor
    private func forward(_ event: ZintroWidgetEvent) {
        switch event {
        case .ready:
            notifyListeners("widgetEvent", data: ["type": "ready"])
        case .minimize:
            notifyListeners("widgetEvent", data: ["type": "minimize"])
        case .maximize:
            notifyListeners("widgetEvent", data: ["type": "maximize"])
        case let .configForbidden(publicId):
            var data: [String: Any] = ["type": "configForbidden"]
            if let publicId {
                data["publicId"] = publicId
            }
            notifyListeners("widgetEvent", data: data)
        }
    }
}

private func nonBlank(_ value: String?) -> String? {
    guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
          !trimmed.isEmpty else {
        return nil
    }
    return trimmed
}

private extension UIViewController {
    /// The top-most controller on this chain, so presenting from a bridge
    /// controller never collides with an already presented screen.
    @MainActor
    func topPresenter() -> UIViewController {
        presentedViewController?.topPresenter() ?? self
    }
}
