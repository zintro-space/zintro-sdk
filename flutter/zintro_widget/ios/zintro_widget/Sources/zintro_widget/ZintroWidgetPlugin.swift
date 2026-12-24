import Flutter
import UIKit
import UserNotifications
import ZintroWidgetKit

public class ZintroWidgetPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?
    private var controller: ZintroWidgetViewController?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = ZintroWidgetPlugin()
        let methods = FlutterMethodChannel(
            name: "zintro_widget",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(instance, channel: methods)
        let events = FlutterEventChannel(
            name: "zintro_widget/events",
            binaryMessenger: registrar.messenger()
        )
        events.setStreamHandler(instance)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "open":
            open(call, result: result)
        case "close":
            Task { @MainActor [weak self] in
                let current = self?.controller
                self?.controller = nil
                if let current {
                    current.destroy(animated: true) { result(nil) }
                } else {
                    result(nil)
                }
            }
        case "send":
            send(call, result: result)
        case "getUnread":
            let arguments = call.arguments as? [String: Any]
            withController(result) { controller, completion in
                controller.getUnread(
                    publicId: arguments?["publicId"] as? String,
                    completion: completion
                )
            }
        case "markRead":
            let arguments = call.arguments as? [String: Any]
            withController(result) { controller, completion in
                controller.markRead(
                    conversationId: arguments?["conversationId"] as? String,
                    completion: completion
                )
            }
        case "openConversation":
            openConversation(call, result: result)
        case "getState":
            withController(result) { controller, completion in
                controller.getState(completion: completion)
            }
        case "requestPushPermission":
            requestPushPermission(result)
        case "getPushPermission":
            getPushPermission(result)
        case "registerPushToken":
            registerPushToken(call, result: result)
        case "unregisterPushToken":
            unregisterPushToken(call, result: result)
        case "handleNotificationOpened":
            handleNotificationOpened(call, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func open(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard
            let arguments = call.arguments as? [String: Any],
            let publicId = arguments["publicId"] as? String,
            !publicId.isEmpty
        else {
            result(FlutterError(code: "bad-arguments", message: "publicId is required", details: nil))
            return
        }
        let widgetOrigin =
            Self.nonBlank(arguments["widgetOrigin"] as? String).flatMap(URL.init(string:))
            ?? ZintroWidgetConfiguration.defaultWidgetOrigin
        let apiOrigin = Self.nonBlank(arguments["apiOrigin"] as? String).flatMap(URL.init(string:))
        let prefill = (arguments["prefill"] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]

        let configuration: ZintroWidgetConfiguration
        do {
            configuration = try ZintroWidgetConfiguration(
                publicId: publicId,
                widgetOrigin: widgetOrigin,
                apiOrigin: apiOrigin,
                siteOrigin: Self.nonBlank(arguments["siteOrigin"] as? String)
                    ?? ZintroWidgetConfiguration.defaultSiteOrigin,
                hidePrefill: arguments["hidePrefill"] as? Bool ?? false,
                prefill: prefill,
                pagePath: arguments["pagePath"] as? String,
                themeColor: arguments["themeColor"] as? String,
                themeColorEnd: arguments["themeColorEnd"] as? String,
                chatLocale: arguments["chatLocale"] as? String,
                panelCorners: ZintroWidgetPanelCorners(raw: arguments["panelCorners"] as? String),
                keepAliveWhenMinimized: arguments["keepAliveWhenMinimized"] as? Bool ?? false,
                monitorIncoming: arguments["monitorIncoming"] as? Bool ?? false,
                sdk: "flutter"
            )
        } catch {
            result(FlutterError(code: "bad-configuration", message: "\(error)", details: nil))
            return
        }

        Task { @MainActor [weak self] in
            guard let self else { return }
            guard let host = Self.topViewController() else {
                result(FlutterError(code: "no-view-controller", message: "No view controller to present from", details: nil))
                return
            }
            if let existing = self.controller,
               existing.configuration.publicId == configuration.publicId,
               existing.configuration.effectiveKeepAlive,
               existing.presentingViewController == nil {
                existing.restore()
                host.present(existing, animated: true)
                result(nil)
                return
            }
            let prior = self.controller
            self.controller = nil
            let controller = ZintroWidgetViewController(configuration: configuration)
            controller.onEvent = { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.forward(event)
                }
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
            let presentNow = {
                host.present(controller, animated: true)
                self.controller = controller
                result(nil)
            }
            if let prior {
                prior.onClose = nil
                prior.onDismiss = nil
                prior.destroy(animated: false, completion: presentNow)
            } else {
                presentNow()
            }
        }
    }

    private func send(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let arguments = call.arguments as? [String: Any] else {
            result(FlutterError(code: "bad-arguments", message: "command is required", details: nil))
            return
        }
        Task { @MainActor in
            guard let controller = controller else {
                result(FlutterError(code: "not-open", message: "Widget is not open", details: nil))
                return
            }
            switch arguments["type"] as? String {
            case "open":
                controller.send(.open)
            case "prefill":
                let prefill = (arguments["prefill"] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]
                controller.send(
                    .prefill(
                        prefill: prefill,
                        themeColor: arguments["themeColor"] as? String,
                        themeColorEnd: arguments["themeColorEnd"] as? String,
                        pagePath: arguments["pagePath"] as? String
                    )
                )
            default:
                result(FlutterError(code: "bad-arguments", message: "Unknown command type", details: nil))
                return
            }
            result(nil)
        }
    }

    private func openConversation(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard
            let arguments = call.arguments as? [String: Any],
            let conversationId = arguments["conversationId"] as? String,
            !conversationId.isEmpty
        else {
            result(FlutterError(code: "bad-arguments", message: "conversationId is required", details: nil))
            return
        }
        withController(result, presentIfMinimized: true) { controller, completion in
            controller.openConversation(
                publicId: arguments["publicId"] as? String,
                conversationId: conversationId,
                messageId: arguments["messageId"] as? String,
                completion: completion
            )
        }
    }

    private func registerPushToken(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard
            let arguments = call.arguments as? [String: Any],
            let provider = arguments["provider"] as? String,
            let platform = arguments["platform"] as? String,
            let token = arguments["token"] as? String
        else {
            result(FlutterError(code: "bad-arguments", message: "provider, platform and token are required", details: nil))
            return
        }
        withController(result) { controller, completion in
            controller.registerPushToken(
                provider: provider,
                platform: platform,
                token: token,
                environment: arguments["environment"] as? String,
                locale: arguments["locale"] as? String,
                device: arguments["device"] as? [String: Any],
                completion: completion
            )
        }
    }

    private func unregisterPushToken(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard
            let arguments = call.arguments as? [String: Any],
            let provider = arguments["provider"] as? String,
            let token = arguments["token"] as? String
        else {
            result(FlutterError(code: "bad-arguments", message: "provider and token are required", details: nil))
            return
        }
        withController(result) { controller, completion in
            controller.unregisterPushToken(
                provider: provider,
                token: token,
                platform: arguments["platform"] as? String,
                completion: completion
            )
        }
    }

    private func handleNotificationOpened(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        var payload = arguments
        if let nested = arguments["payload"] as? [String: Any] {
            payload = nested
            for (key, value) in arguments where key != "payload" && payload[key] == nil {
                payload[key] = value
            }
        }
        withController(result, presentIfMinimized: true) { controller, completion in
            controller.handleNotificationOpened(payload: payload, completion: completion)
        }
    }

    private func requestPushPermission(_ result: @escaping FlutterResult) {
        Task { @MainActor [weak self] in
            if let controller = self?.controller {
                controller.requestPushPermission { data, error in
                    self?.finishFlutter(result, data: data, error: error)
                }
                return
            }
            UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .badge, .sound]
            ) { _, _ in
                UNUserNotificationCenter.current().getNotificationSettings { settings in
                    let status = Self.permissionStatus(settings.authorizationStatus)
                    DispatchQueue.main.async {
                        result(["status": status])
                    }
                }
            }
        }
    }

    private func getPushPermission(_ result: @escaping FlutterResult) {
        Task { @MainActor [weak self] in
            if let controller = self?.controller {
                controller.getPushPermission { data, error in
                    self?.finishFlutter(result, data: data, error: error)
                }
                return
            }
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let status = Self.permissionStatus(settings.authorizationStatus)
                DispatchQueue.main.async {
                    result(["status": status])
                }
            }
        }
    }

    private func withController(
        _ result: @escaping FlutterResult,
        presentIfMinimized: Bool = false,
        _ run: @escaping @MainActor (
            ZintroWidgetViewController,
            @escaping ([String: Any]?, Error?) -> Void
        ) -> Void
    ) {
        Task { @MainActor [weak self] in
            guard let controller = self?.controller else {
                result(FlutterError(code: "not-open", message: "Widget is not open", details: nil))
                return
            }
            let invoke = {
                run(controller) { [weak self] data, error in
                    self?.finishFlutter(result, data: data, error: error)
                }
            }
            if presentIfMinimized,
               controller.presentingViewController == nil,
               controller.configuration.effectiveKeepAlive,
               let host = Self.topViewController() {
                controller.restore()
                host.present(controller, animated: true, completion: invoke)
                return
            }
            invoke()
        }
    }

    private func finishFlutter(
        _ result: @escaping FlutterResult,
        data: [String: Any]?,
        error: Error?
    ) {
        if let error {
            let commandError = error as? ZintroWidgetCommandError
            result(
                FlutterError(
                    code: commandError?.code ?? "widget-error",
                    message: commandError?.message ?? error.localizedDescription,
                    details: nil
                )
            )
            return
        }
        let cleaned = Self.cleanPayload(data ?? [:])
        result(cleaned is [String: Any] ? cleaned : [String: Any]())
    }

    @MainActor
    private func forward(_ event: ZintroWidgetEvent) {
        var payload: [String: Any] = [:]
        switch event {
        case .ready:
            payload["type"] = "ready"
        case .minimize:
            payload["type"] = "minimize"
        case .maximize:
            payload["type"] = "maximize"
            payload["expanded"] = controller?.isMaximized ?? false
        case let .configForbidden(publicId):
            payload["type"] = "configForbidden"
            if let publicId {
                payload["publicId"] = publicId
            }
        default:
            payload = [
                "event": event.name,
                "payload": Self.cleanPayload(event.payload) as? [String: Any] ?? [:],
            ]
        }
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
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

    private static func cleanPayload(_ value: Any) -> Any {
        if value is NSNull {
            return NSNull()
        }
        if let dictionary = value as? [String: Any] {
            var cleaned: [String: Any] = [:]
            for (key, entry) in dictionary {
                let cleanedEntry = cleanPayload(entry)
                if !(cleanedEntry is NSNull) {
                    cleaned[key] = cleanedEntry
                }
            }
            return cleaned
        }
        if let array = value as? [Any] {
            return array.map { cleanPayload($0) }.filter { !($0 is NSNull) }
        }
        return value
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var controller = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = controller?.presentedViewController {
            controller = presented
        }
        return controller
    }

    private static func nonBlank(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    // MARK: - FlutterStreamHandler

    public func onListen(
        withArguments arguments: Any?,
        eventSink events: @escaping FlutterEventSink
    ) -> FlutterError? {
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }
}
