package space.zintro.widget

import java.net.URI

/** Builds the widget page URL the native host loads. */
object ZintroWidgetUrl {
    /**
     * RFC 3986 unreserved characters. Everything else is percent-encoded, so a
     * public id containing a slash cannot escape its path segment.
     */
    private const val UNRESERVED =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"

    fun encode(value: String): String {
        val builder = StringBuilder()
        for (byte in value.toByteArray(Charsets.UTF_8)) {
            val code = byte.toInt() and 0xFF
            val character = code.toChar()
            if (character in UNRESERVED) {
                builder.append(character)
            } else {
                builder.append('%')
                builder.append(HEX[code shr 4])
                builder.append(HEX[code and 0x0F])
            }
        }
        return builder.toString()
    }

    fun build(configuration: ZintroWidgetConfiguration): String {
        val origin = configuration.widgetOrigin.trimEnd('/')
        val query = buildList {
            if (configuration.siteOrigin.isNotEmpty()) {
                add("origin=${encode(configuration.siteOrigin)}")
            }
            // Always sent: the panel calls the API from the widget origin, so it
            // must be told which backend to use (same as the web loader).
            add("api_origin=${encode(configuration.resolvedApiOrigin)}")
            add("hide_prefill=${if (configuration.hidePrefill) "1" else "0"}")
            add("sdk=${encode(configuration.normalizedSdk)}")
            configuration.normalizedChatLocale?.let { add("chat_locale=${encode(it)}") }
        }
        return "$origin/widget/${encode(configuration.normalizedPublicId)}?${query.joinToString("&")}"
    }

    /**
     * `scheme://host[:port]` with default ports removed, so `https://a` and
     * `https://a:443` compare equal and a scheme swap never matches.
     */
    fun normalizedOrigin(origin: String): String? {
        val uri = runCatching { URI(origin.trim()) }.getOrNull() ?: return null
        val scheme = uri.scheme?.lowercase() ?: return null
        if (scheme != "https" && scheme != "http") return null
        val host = uri.host?.lowercase()?.takeIf { it.isNotEmpty() } ?: return null
        val port = uri.port
        val effectivePort = if (port == -1) (if (scheme == "https") 443 else 80) else port
        val isDefaultPort = (scheme == "https" && effectivePort == 443) ||
            (scheme == "http" && effectivePort == 80)
        return if (isDefaultPort) "$scheme://$host" else "$scheme://$host:$effectivePort"
    }

    /**
     * String form for `WebViewCompat` origin rules. Keeps the URL's own
     * spelling for WebView-valid origins rather than the normalized form.
     */
    fun allowedOrigin(origin: String): String = origin.trim().trimEnd('/')

    /**
     * Hosts that may keep navigating inside the WebView (widget and API).
     * Scheme and port are compared, so an insecure or different-port URL on
     * the same host never counts as trusted.
     */
    fun isTrustedHost(url: String, configuration: ZintroWidgetConfiguration): Boolean {
        val origin = normalizedOrigin(url) ?: return false
        return origin == normalizedOrigin(configuration.widgetOrigin) ||
            origin == normalizedOrigin(configuration.resolvedApiOrigin)
    }

    private val HEX = "0123456789ABCDEF".toCharArray()
}
