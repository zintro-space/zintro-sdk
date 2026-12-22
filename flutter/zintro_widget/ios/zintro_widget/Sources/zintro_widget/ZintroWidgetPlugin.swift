import Flutter
import UIKit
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
            Task { @MainActor in
                if let current = controller {
                    controller = nil
                    current.dismiss(animated: true)
                }
                result(nil)
            }
        case "send":
            send(call, result: result)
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
                panelCorners: ZintroWidgetPanelCorners(raw: arguments["panelCorners"] as? String)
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
            let prior = self.controller
            self.controller = nil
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
            let presentNow = {
                host.present(controller, animated: true)
                self.controller = controller
                result(nil)
            }
            if let prior {
                prior.dismiss(animated: false, completion: presentNow)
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

    private func forward(_ event: ZintroWidgetEvent) {
        var payload: [String: Any] = [:]
        switch event {
        case .ready:
            payload["type"] = "ready"
        case .minimize:
            payload["type"] = "minimize"
        case .maximize:
            payload["type"] = "maximize"
        case let .configForbidden(publicId):
            payload["type"] = "configForbidden"
            if let publicId {
                payload["publicId"] = publicId
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
        }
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
