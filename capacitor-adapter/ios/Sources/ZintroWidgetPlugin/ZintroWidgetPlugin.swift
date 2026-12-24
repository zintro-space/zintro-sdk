import Capacitor
import Foundation
import UserNotifications
import ZintroWidgetKit

@objc(ZintroWidgetPlugin)
public class ZintroWidgetPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ZintroWidgetPlugin"
    public let jsName = "ZintroWidget"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "open", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "close", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "send", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getUnread", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "markRead", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openConversation", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getPushPermission", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestPushPermission", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "registerPushToken", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "unregisterPushToken", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "handleNotificationOpened", returnType: CAPPluginReturnPromise),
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
                panelCorners: ZintroWidgetPanelCorners(raw: call.getString("panelCorners")),
                keepAliveWhenMinimized: call.getBool("keepAliveWhenMinimized") ?? false,
                monitorIncoming: call.getBool("monitorIncoming") ?? false,
                sdk: "capacitor"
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
            if let existing = self.controller,
               existing.configuration.publicId == configuration.publicId,
               existing.configuration.effectiveKeepAlive,
               existing.presentingViewController == nil {
                existing.restore()
                host.topPresenter().present(existing, animated: true) {
                    call.resolve()
                }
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
            controller.destroy(animated: true) {
                call.resolve()
            }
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

    @objc func getUnread(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            controller.getUnread(publicId: call.getString("publicId")) { result, error in
                self?.finish(call, result: result, error: error)
            }
        }
    }

    @objc func markRead(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            controller.markRead(conversationId: call.getString("conversationId")) { result, error in
                self?.finish(call, result: result, error: error)
            }
        }
    }

    @objc func openConversation(_ call: CAPPluginCall) {
        guard let conversationId = call.getString("conversationId"), !conversationId.isEmpty else {
            call.reject("conversationId is required")
            return
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.withPresentedController(call) { [weak self] controller in
                controller.openConversation(
                    publicId: call.getString("publicId"),
                    conversationId: conversationId,
                    messageId: call.getString("messageId")
                ) { result, error in
                    self?.finish(call, result: result, error: error)
                }
            }
        }
    }

    @objc func getState(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            controller.getState { result, error in
                self?.finish(call, result: result, error: error)
            }
        }
    }

    @objc func getPushPermission(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            if let controller = self?.controller {
                controller.getPushPermission { result, error in
                    self?.finish(call, result: result, error: error)
                }
                return
            }
            self?.nativeGetPushPermission(call)
        }
    }

    @objc func requestPushPermission(_ call: CAPPluginCall) {
        Task { @MainActor [weak self] in
            if let controller = self?.controller {
                controller.requestPushPermission { result, error in
                    self?.finish(call, result: result, error: error)
                }
                return
            }
            self?.nativeRequestPushPermission(call)
        }
    }

    @objc func registerPushToken(_ call: CAPPluginCall) {
        guard let provider = call.getString("provider"),
              let platform = call.getString("platform"),
              let token = call.getString("token") else {
            call.reject("provider, platform and token are required")
            return
        }
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            controller.registerPushToken(
                provider: provider,
                platform: platform,
                token: token,
                environment: call.getString("environment"),
                locale: call.getString("locale"),
                device: call.getObject("device")
            ) { result, error in
                self?.finish(call, result: result, error: error)
            }
        }
    }

    @objc func unregisterPushToken(_ call: CAPPluginCall) {
        guard let provider = call.getString("provider"),
              let token = call.getString("token") else {
            call.reject("provider and token are required")
            return
        }
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                call.reject("Widget is not open")
                return
            }
            controller.unregisterPushToken(
                provider: provider,
                token: token,
                platform: call.getString("platform")
            ) { result, error in
                self?.finish(call, result: result, error: error)
            }
        }
    }

    @objc func handleNotificationOpened(_ call: CAPPluginCall) {
        let explicit = call.getObject("payload") ?? call.getObject("data")
        let payload = explicit ?? ((call.options as? [String: Any]) ?? [:])
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.withPresentedController(call) { [weak self] controller in
                controller.handleNotificationOpened(payload: payload) { result, error in
                    self?.finish(call, result: result, error: error)
                }
            }
        }
    }

    @MainActor
    private func withPresentedController(
        _ call: CAPPluginCall,
        _ run: @escaping @MainActor (ZintroWidgetViewController) -> Void
    ) {
        Task { @MainActor [weak self] in
            guard let self, let controller = self.controller else {
                call.reject("Widget is not open")
                return
            }
            if controller.presentingViewController == nil,
               controller.configuration.effectiveKeepAlive,
               let host = self.bridge?.viewController {
                controller.restore()
                host.topPresenter().present(controller, animated: true) {
                    run(controller)
                }
                return
            }
            run(controller)
        }
    }

    @MainActor
    private func finish(
        _ call: CAPPluginCall,
        result: [String: Any]?,
        error: Error?
    ) {
        if let error {
            let commandError = error as? ZintroWidgetCommandError
            call.reject(
                commandError?.message ?? error.localizedDescription,
                commandError?.code ?? "WIDGET_ERROR"
            )
            return
        }
        call.resolve(result ?? [:])
    }

    @MainActor
    private func nativeGetPushPermission(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let status = Self.permissionStatus(settings.authorizationStatus)
            DispatchQueue.main.async {
                call.resolve(["status": status])
            }
        }
    }

    @MainActor
    private func nativeRequestPushPermission(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().requestAuthorization(
            options: [.alert, .badge, .sound]
        ) { _, _ in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let status = Self.permissionStatus(settings.authorizationStatus)
                DispatchQueue.main.async {
                    call.resolve(["status": status])
                }
            }
        }
    }

    private static func permissionStatus(_ status: UNAuthorizationStatus) -> String {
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
            controller.onEvent = { [weak self, weak controller] event in
                self?.forward(event, controller: controller)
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
            existing.onClose = nil
            existing.onDismiss = nil
            existing.destroy(animated: true, completion: presentNow)
        } else {
            presentNow()
        }
    }

    @MainActor
    private func forward(_ event: ZintroWidgetEvent, controller: ZintroWidgetViewController?) {
        var payload = event.payload
        if event == .maximize, let controller {
            payload["expanded"] = controller.isMaximized
        }
        if case let .configForbidden(publicId) = event, publicId == nil {
            payload = [:]
        }
        notifyListeners(event.name, data: payload)

        switch event {
        case .ready:
            notifyListeners("widgetEvent", data: ["type": "ready"])
        case .minimize:
            notifyListeners("widgetEvent", data: ["type": "minimize"])
        case .maximize:
            var data: [String: Any] = ["type": "maximize"]
            if let controller {
                data["expanded"] = controller.isMaximized
            }
            notifyListeners("widgetEvent", data: data)
        case let .configForbidden(publicId):
            var data: [String: Any] = ["type": "configForbidden"]
            if let publicId {
                data["publicId"] = publicId
            }
            notifyListeners("widgetEvent", data: data)
        default:
            break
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
