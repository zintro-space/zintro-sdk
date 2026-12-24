import Foundation

/// Builds the widget page URL the native host loads.
public enum ZintroWidgetURL {
    /// RFC 3986 unreserved characters. Everything else is percent-encoded, so
    /// a public id containing a slash cannot escape its path segment.
    private static let pathSegmentAllowed = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"
    )

    public static func make(_ configuration: ZintroWidgetConfiguration) -> URL? {
        guard ZintroWidgetConfiguration.isWebOrigin(configuration.widgetOrigin) else {
            return nil
        }
        guard
            let encodedId = configuration.publicId.addingPercentEncoding(
                withAllowedCharacters: pathSegmentAllowed
            )
        else {
            return nil
        }

        var components = URLComponents()
        components.scheme = configuration.widgetOrigin.scheme
        components.host = configuration.widgetOrigin.host
        components.port = configuration.widgetOrigin.port
        components.percentEncodedPath = "/widget/\(encodedId)"

        var queryItems: [URLQueryItem] = []
        if !configuration.siteOrigin.isEmpty {
            queryItems.append(URLQueryItem(name: "origin", value: configuration.siteOrigin))
        }
        // Always sent: the panel calls the API from the widget origin, so it
        // must be told which backend to use (same as the web loader).
        queryItems.append(
            URLQueryItem(name: "api_origin", value: configuration.apiOrigin.absoluteString)
        )
        queryItems.append(
            URLQueryItem(name: "hide_prefill", value: configuration.hidePrefill ? "1" : "0")
        )
        queryItems.append(URLQueryItem(name: "sdk", value: configuration.sdk))
        if let chatLocale = configuration.chatLocale, !chatLocale.isEmpty {
            queryItems.append(URLQueryItem(name: "chat_locale", value: chatLocale))
        }
        components.queryItems = queryItems

        return components.url
    }

    /// True when a navigation stays on the widget origin.
    public static func isWidgetOrigin(
        _ url: URL,
        configuration: ZintroWidgetConfiguration
    ) -> Bool {
        ZintroWidgetConfiguration.normalizedOrigin(url)
            == ZintroWidgetConfiguration.normalizedOrigin(configuration.widgetOrigin)
    }

    /// Hosts that may keep navigating inside the WebView (widget and API).
    /// Scheme and port are compared, so an insecure or different-port URL on
    /// the same host never counts as trusted.
    public static func isTrustedHost(
        _ url: URL,
        configuration: ZintroWidgetConfiguration
    ) -> Bool {
        guard let origin = ZintroWidgetConfiguration.normalizedOrigin(url) else {
            return false
        }
        return origin == ZintroWidgetConfiguration.normalizedOrigin(configuration.widgetOrigin)
            || origin == ZintroWidgetConfiguration.normalizedOrigin(configuration.apiOrigin)
    }
}
