import Foundation

/// Messages the widget page sends to its host.
public enum ZintroWidgetEvent: Equatable, Sendable {
    public static let readyType = "zintro-widget-ready"
    public static let minimizeType = "zintro-widget-minimize"
    public static let maximizeType = "zintro-widget-maximize"
    public static let configForbiddenType = "zintro-widget-config-forbidden"

    case ready
    case minimize
    case maximize
    case configForbidden(publicId: String?)

    /// Parses the allow-listed types only; anything else is ignored rather
    /// than surfaced as an event.
    public init?(type: String, publicId: String? = nil) {
        switch type {
        case Self.readyType: self = .ready
        case Self.minimizeType: self = .minimize
        case Self.maximizeType: self = .maximize
        case Self.configForbiddenType:
            let trimmed = publicId?.trimmingCharacters(in: .whitespacesAndNewlines)
            self = .configForbidden(publicId: trimmed?.isEmpty == false ? trimmed : nil)
        default: return nil
        }
    }
}

/// Commands the native host sends into the widget page.
public enum ZintroWidgetCommand: Equatable, Sendable {
    case open
    case prefill(
        prefill: [String: String],
        themeColor: String?,
        themeColorEnd: String?,
        pagePath: String?
    )
    case safeArea(top: Int, bottom: Int, keyboardOpen: Bool)

    public var payload: [String: Any] {
        switch self {
        case .open:
            return ["type": "zintro-widget-open"]
        case let .prefill(prefill, themeColor, themeColorEnd, pagePath):
            var payload: [String: Any] = [
                "type": "zintro-widget-prefill",
                "prefill": Self.sanitizedPrefill(prefill),
            ]
            if let themeColor, let themeColorEnd {
                payload["themeColor"] = String(themeColor.prefix(64))
                payload["themeColorEnd"] = String(themeColorEnd.prefix(64))
            }
            if let pagePath {
                payload["pagePath"] = String(pagePath.prefix(300))
            }
            return payload
        case let .safeArea(top, bottom, keyboardOpen):
            return [
                "type": "zintro-widget-safe-area",
                "safeTop": min(500, max(0, top)),
                "safeBottom": min(500, max(0, bottom)),
                "keyboardOpen": keyboardOpen,
            ]
        }
    }

    /// Commands can be built directly, so cap values here as well as in the
    /// configuration: everything lands in a JS string evaluated by the WebView.
    static func sanitizedPrefill(_ prefill: [String: String]) -> [String: String] {
        var sanitized: [String: String] = [:]
        for (key, value) in prefill {
            let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedKey.isEmpty, !trimmedValue.isEmpty else { continue }
            guard trimmedKey.count <= 64, trimmedValue.count <= 500 else { continue }
            guard sanitized.count < 32 else { break }
            sanitized[String(trimmedKey)] = String(trimmedValue)
        }
        return sanitized
    }
}

/// Serializes host commands into JavaScript that the injected shim understands.
public enum ZintroWidgetJavaScript {
    public static func command(_ command: ZintroWidgetCommand) -> String? {
        guard
            JSONSerialization.isValidJSONObject(command.payload),
            let data = try? JSONSerialization.data(withJSONObject: command.payload, options: [.sortedKeys]),
            let json = String(data: data, encoding: .utf8)
        else {
            return nil
        }
        return "window.__zintroNativeReceive(\(escape(json)));"
    }

    /// JSON is valid JavaScript except for the two Unicode line separators.
    static func escape(_ json: String) -> String {
        json
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}
