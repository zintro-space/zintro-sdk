package space.zintro.widget

import java.net.URI

/**
 * Everything a native host needs to render the ZinTro support widget.
 *
 * The widget UI stays in the web bundle; this type only carries the values the
 * web page already reads from its URL and from host messages.
 */
data class ZintroWidgetConfiguration @JvmOverloads constructor(
    val publicId: String,
    val widgetOrigin: String = DEFAULT_WIDGET_ORIGIN,
    val apiOrigin: String? = null,
    val siteOrigin: String = DEFAULT_SITE_ORIGIN,
    val hidePrefill: Boolean = false,
    val prefill: Map<String, String> = emptyMap(),
    val pagePath: String? = null,
    val themeColor: String? = null,
    val themeColorEnd: String? = null,
    val chatLocale: String? = null,
    val panelCorners: String = PANEL_CORNERS_ROUNDED,
    /** Keep the WebView alive (hidden) while minimized so the realtime session stays connected. */
    val keepAliveWhenMinimized: Boolean = false,
    /** Keep monitoring incoming messages while minimized; implies keep-alive. */
    val monitorIncoming: Boolean = false,
    /** Host runtime that opened the widget, sent as `sdk` (android by default). */
    val sdk: String = DEFAULT_SDK,
) {
    init {
        require(publicId.isNotBlank()) { "publicId must not be blank" }
        require(publicId.length <= MAXIMUM_PUBLIC_ID_LENGTH) { "publicId is too long" }
        require(isWebOrigin(widgetOrigin)) { "widgetOrigin must be an http(s) origin" }
        require(apiOrigin == null || isWebOrigin(apiOrigin)) { "apiOrigin must be an http(s) origin" }
        require(siteOrigin.length <= MAXIMUM_SITE_ORIGIN_LENGTH) { "siteOrigin is too long" }
    }

    val normalizedPublicId: String get() = publicId.trim()

    /** Effective keep-alive behavior: enabled by either opt-in flag. */
    val effectiveKeepAlive: Boolean get() = keepAliveWhenMinimized || monitorIncoming

    /**
     * Always set: an explicit value, the production API, or the widget origin.
     * Mirrors the web loader: zintro.space talks to api.zintro.space, every
     * other deployment (self-hosted, LAN dev) is single-origin.
     */
    val resolvedApiOrigin: String
        get() = (apiOrigin ?: defaultApiOriginFor(widgetOrigin)).trimEnd('/')

    /** Prefill reaches the chat transcript, so keep it small and non-empty. */
    val normalizedPrefill: Map<String, String>
        get() = buildMap {
            for ((key, value) in prefill) {
                val trimmedKey = key.trim()
                val trimmedValue = value.trim()
                if (trimmedKey.isEmpty() || trimmedValue.isEmpty()) continue
                if (trimmedKey.length > MAXIMUM_PREFILL_KEY_LENGTH) continue
                if (trimmedValue.length > MAXIMUM_PREFILL_VALUE_LENGTH) continue
                if (size >= MAXIMUM_PREFILL_ENTRIES) break
                put(trimmedKey, trimmedValue)
            }
        }

    val normalizedPagePath: String?
        get() = pagePath?.trim()?.take(MAXIMUM_PAGE_PATH_LENGTH)?.takeIf { it.isNotEmpty() }

    /** Rounded matches the native sheet; flat removes the top corners. */
    val normalizedPanelCorners: String
        get() = if (panelCorners.trim().lowercase() == PANEL_CORNERS_FLAT) {
            PANEL_CORNERS_FLAT
        } else {
            PANEL_CORNERS_ROUNDED
        }

    /** Preferred chat language tag, validated and bounded before becoming a query value. */
    val normalizedChatLocale: String?
        get() = chatLocale
            ?.trim()
            ?.lowercase()
            ?.takeIf { it.isNotEmpty() && it.length <= MAXIMUM_CHAT_LOCALE_LENGTH && CHAT_LOCALE_PATTERN.matches(it) }

    val normalizedSdk: String
        get() = sdk.trim().lowercase().takeIf { it in ALLOWED_SDKS } ?: DEFAULT_SDK

    companion object {
        const val DEFAULT_WIDGET_ORIGIN = "https://zintro.space"
        const val DEFAULT_API_ORIGIN = "https://api.zintro.space"

        /**
         * Native hosts have no web page origin. The API allows these loopback
         * origins for every tenant (see app/Toolkit/Widget/widgetOrigins.ts).
         */
        const val DEFAULT_SITE_ORIGIN = "https://localhost"
        const val PANEL_CORNERS_ROUNDED = "rounded"
        const val PANEL_CORNERS_FLAT = "flat"
        const val DEFAULT_SDK = "android"
        private val ALLOWED_SDKS = setOf("web", "capacitor", "ios", "android", "flutter")
        const val MAXIMUM_PUBLIC_ID_LENGTH = 256
        const val MAXIMUM_SITE_ORIGIN_LENGTH = 2048
        const val MAXIMUM_PREFILL_ENTRIES = 32
        const val MAXIMUM_PREFILL_KEY_LENGTH = 64
        const val MAXIMUM_PREFILL_VALUE_LENGTH = 500
        const val MAXIMUM_PAGE_PATH_LENGTH = 300
        const val MAXIMUM_CHAT_LOCALE_LENGTH = 35
        private val CHAT_LOCALE_PATTERN = Regex("^[a-z0-9-]+$")

        /** Scheme + host + optional port only: no credentials, path or query. */
        fun isWebOrigin(value: String): Boolean {
            val uri = runCatching { URI(value.trim()) }.getOrNull() ?: return false
            val scheme = uri.scheme?.lowercase()
            if (scheme != "https" && scheme != "http") return false
            if (uri.host.isNullOrEmpty()) return false
            if (uri.userInfo != null) return false
            if (uri.query != null || uri.fragment != null) return false
            val path = uri.path.orEmpty()
            return path.isEmpty() || path == "/"
        }

        fun defaultApiOriginFor(widgetOrigin: String): String {
            val host = runCatching { URI(widgetOrigin.trim()).host }.getOrNull()?.lowercase()
            return if (host == "zintro.space" || host == "www.zintro.space") {
                DEFAULT_API_ORIGIN
            } else {
                widgetOrigin.trim().trimEnd('/')
            }
        }
    }
}
