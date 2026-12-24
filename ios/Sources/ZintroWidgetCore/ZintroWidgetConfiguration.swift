import Foundation

/// Shape of the top of the widget panel. Rounded matches the native sheet;
/// flat removes the top rounding on both the SDK and embedded widget.
public enum ZintroWidgetPanelCorners: String, Equatable, Sendable {
    case rounded
    case flat

    public init(raw: String?) {
        self = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "flat"
            ? .flat
            : .rounded
    }
}

/// Everything a native host needs to render the ZinTro support widget.
///
/// The widget UI stays in the web bundle; this type only carries the values
/// the web page already reads from its URL and from host messages.
public struct ZintroWidgetConfiguration: Equatable, Sendable {
    /// The production widget origin. Kept as an origin (no path) on purpose.
    public static let defaultWidgetOrigin = URL(string: "https://zintro.space")!

    /// API origin the web embed derives for the production widget origin
    /// (`widget.js` → `defaultApiOrigin`). The panel calls the API from the
    /// widget origin, so without this the requests would hit the static site.
    public static let defaultAPIOrigin = URL(string: "https://api.zintro.space")!

    /// Native hosts have no web page origin. The API allows these loopback
    /// origins for every tenant (see `app/Toolkit/Widget/widgetOrigins.ts`).
    public static let defaultSiteOrigin = "https://localhost"

    /// Maximum accepted public id length, in characters.
    public static let maximumPublicIdLength = 256

    public let publicId: String
    public let widgetOrigin: URL
    /// Always set: an explicit value, the production API, or the widget origin.
    public let apiOrigin: URL
    /// Origin of the embedding host, sent as the `origin` query value.
    public let siteOrigin: String
    public let hidePrefill: Bool
    public let prefill: [String: String]
    public let pagePath: String?
    public let themeColor: String?
    public let themeColorEnd: String?
    /// Preferred chat language (BCP-47 tag, e.g. "es" or "fr-CA"), sent as `chat_locale`.
    public let chatLocale: String?
    /// Top panel shape controlled by the tenant widget settings (default rounded).
    public let panelCorners: ZintroWidgetPanelCorners
    /// Keep the WebView alive (hidden) while minimized so the realtime session
    /// stays connected while the host app is in the foreground.
    public let keepAliveWhenMinimized: Bool
    /// Keep monitoring incoming messages while minimized. Implies keep-alive.
    public let monitorIncoming: Bool
    /// Host runtime that opened the widget, sent as `sdk` (ios by default).
    public let sdk: String

    /// Effective keep-alive behavior: enabled by either opt-in flag.
    public var effectiveKeepAlive: Bool {
        keepAliveWhenMinimized || monitorIncoming
    }

    public init(
        publicId: String,
        widgetOrigin: URL = ZintroWidgetConfiguration.defaultWidgetOrigin,
        apiOrigin: URL? = nil,
        siteOrigin: String = ZintroWidgetConfiguration.defaultSiteOrigin,
        hidePrefill: Bool = false,
        prefill: [String: String] = [:],
        pagePath: String? = nil,
        themeColor: String? = nil,
        themeColorEnd: String? = nil,
        chatLocale: String? = nil,
        panelCorners: ZintroWidgetPanelCorners = .rounded,
        keepAliveWhenMinimized: Bool = false,
        monitorIncoming: Bool = false,
        sdk: String = "ios"
    ) throws {
        let trimmedId = publicId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty else {
            throw ZintroWidgetConfigurationError.emptyPublicId
        }
        guard trimmedId.count <= Self.maximumPublicIdLength else {
            throw ZintroWidgetConfigurationError.publicIdTooLong
        }
        guard Self.isWebOrigin(widgetOrigin) else {
            throw ZintroWidgetConfigurationError.invalidWidgetOrigin
        }
        if let apiOrigin, !Self.isWebOrigin(apiOrigin) {
            throw ZintroWidgetConfigurationError.invalidAPIOrigin
        }
        let trimmedSiteOrigin = siteOrigin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedSiteOrigin.count <= 2048 else {
            throw ZintroWidgetConfigurationError.siteOriginTooLong
        }

        self.publicId = trimmedId
        self.widgetOrigin = widgetOrigin
        self.apiOrigin = Self.resolvedAPIOrigin(widgetOrigin: widgetOrigin, apiOrigin: apiOrigin)
        self.siteOrigin = trimmedSiteOrigin
        self.hidePrefill = hidePrefill
        self.prefill = Self.normalizedPrefill(prefill)
        self.pagePath = Self.normalizedPagePath(pagePath)
        self.themeColor = themeColor
        self.themeColorEnd = themeColorEnd
        self.chatLocale = Self.normalizedChatLocale(chatLocale)
        self.panelCorners = panelCorners
        self.keepAliveWhenMinimized = keepAliveWhenMinimized
        self.monitorIncoming = monitorIncoming
        self.sdk = Self.normalizedSdk(sdk)
    }

    static func normalizedSdk(_ sdk: String) -> String {
        let value = sdk.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed: Set<String> = ["web", "capacitor", "ios", "android", "flutter"]
        return allowed.contains(value) ? value : "ios"
    }

    /// Mirrors the web loader: the production site talks to `api.zintro.space`,
    /// every other deployment (self-hosted, LAN dev) is single-origin.
    public static func resolvedAPIOrigin(widgetOrigin: URL, apiOrigin: URL?) -> URL {
        if let apiOrigin {
            return canonicalOrigin(apiOrigin)
        }
        let host = widgetOrigin.host?.lowercased() ?? ""
        if host == "zintro.space" || host == "www.zintro.space" {
            return defaultAPIOrigin
        }
        return canonicalOrigin(widgetOrigin)
    }

    /// `scheme://host[:port]`, so a trailing slash never reaches `api_origin`.
    static func canonicalOrigin(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.path = ""
        components.query = nil
        components.fragment = nil
        return components.url ?? url
    }

    /// An origin is scheme + host + optional port: no credentials, path, query
    /// or fragment. A path here would silently change every widget URL.
    public static func isWebOrigin(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return false
        }
        guard url.host?.isEmpty == false else { return false }
        guard url.user == nil, url.password == nil else { return false }
        guard url.query == nil, url.fragment == nil else { return false }
        let path = url.path
        return path.isEmpty || path == "/"
    }

    /// `scheme://host[:port]` with default ports removed, so `https://a` and
    /// `https://a:443` compare equal and a scheme swap never matches.
    public static func normalizedOrigin(_ url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return nil
        }
        guard let host = url.host?.lowercased(), !host.isEmpty else { return nil }
        let port = url.port ?? (scheme == "https" ? 443 : 80)
        let isDefaultPort = (scheme == "https" && port == 443) || (scheme == "http" && port == 80)
        return isDefaultPort ? "\(scheme)://\(host)" : "\(scheme)://\(host):\(port)"
    }

    /// Prefill reaches the chat transcript, so keep it small and non-empty.
    static func normalizedPrefill(_ prefill: [String: String]) -> [String: String] {
        var normalized: [String: String] = [:]
        for (key, value) in prefill {
            let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedKey.isEmpty, !trimmedValue.isEmpty else { continue }
            guard trimmedKey.count <= 64, trimmedValue.count <= 500 else { continue }
            guard normalized.count < 32 else { break }
            normalized[trimmedKey] = trimmedValue
        }
        return normalized
    }

    static func normalizedPagePath(_ pagePath: String?) -> String? {
        guard let pagePath else { return nil }
        let trimmed = pagePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(300))
    }

    /// Keep a bounded language tag; the web panel validates it against tenant locales.
    static func normalizedChatLocale(_ chatLocale: String?) -> String? {
        guard let chatLocale else { return nil }
        let trimmed = chatLocale.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, trimmed.count <= 35 else { return nil }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        guard trimmed.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        return trimmed
    }
}

public enum ZintroWidgetConfigurationError: Error, Equatable, Sendable {
    case emptyPublicId
    case publicIdTooLong
    case invalidWidgetOrigin
    case invalidAPIOrigin
    case siteOriginTooLong
}
