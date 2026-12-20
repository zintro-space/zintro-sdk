package space.zintro.widget

import org.json.JSONObject

/** Commands the native host sends into the widget page. */
sealed class ZintroWidgetCommand {
    data object Open : ZintroWidgetCommand()

    data class Prefill(
        val prefill: Map<String, String>,
        val themeColor: String? = null,
        val themeColorEnd: String? = null,
        val pagePath: String? = null,
    ) : ZintroWidgetCommand()

    fun toJson(): String = when (this) {
        Open -> JSONObject().put("type", "zintro-widget-open").toString()
        is Prefill -> JSONObject().apply {
            put("type", "zintro-widget-prefill")
            put("prefill", JSONObject().apply { sanitizedPrefill(prefill).forEach { (key, value) -> put(key, value) } })
            if (themeColor != null && themeColorEnd != null) {
                put("themeColor", themeColor.take(64))
                put("themeColorEnd", themeColorEnd.take(64))
            }
            if (pagePath != null) put("pagePath", pagePath.take(300))
        }.toString()
    }

    /** Commands can be built directly, so cap values here as well. */
    private fun sanitizedPrefill(prefill: Map<String, String>): Map<String, String> = buildMap {
        for ((key, value) in prefill) {
            val trimmedKey = key.trim()
            val trimmedValue = value.trim()
            if (trimmedKey.isEmpty() || trimmedValue.isEmpty()) continue
            if (trimmedKey.length > 64 || trimmedValue.length > 500) continue
            if (size >= 32) break
            put(trimmedKey, trimmedValue)
        }
    }

    /**
     * JavaScript delivered to the document-start shim. JSON is valid JS except
     * for the two Unicode line separators.
     */
    fun toJavaScript(): String {
        val json = toJson()
            .replace("\u2028", "\\u2028")
            .replace("\u2029", "\\u2029")
        return "window.__zintroNativeReceive($json);"
    }
}
