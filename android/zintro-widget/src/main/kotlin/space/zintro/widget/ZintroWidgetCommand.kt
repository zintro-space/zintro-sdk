package space.zintro.widget

import org.json.JSONObject

/** Structured host command error returned by the widget page. */
data class ZintroWidgetCommandError(
    val code: String,
    val message: String,
    val retryable: Boolean = false,
    val scope: String = "widget",
) {
    fun toJson(): JSONObject = JSONObject()
        .put("code", code.take(80))
        .put("message", message.take(500))
        .put("retryable", retryable)
        .put("scope", scope.take(60))

    companion object {
        fun fromJson(data: JSONObject?): ZintroWidgetCommandError = ZintroWidgetCommandError(
            code = data?.optString("code")?.takeIf { it.isNotBlank() }?.take(80) ?: "widget_error",
            message = data?.optString("message")?.takeIf { it.isNotBlank() }?.take(500)
                ?: "Widget command failed",
            retryable = data?.optBoolean("retryable", false) == true,
            scope = data?.optString("scope")?.takeIf { it.isNotBlank() }?.take(60) ?: "widget",
        )
    }
}

typealias ZintroWidgetCommandCallback = (result: JSONObject?, error: ZintroWidgetCommandError?) -> Unit

/** Parsed `zintro-widget-command-result` message. */
data class ZintroWidgetCommandResponse(
    val id: String,
    val ok: Boolean,
    val result: JSONObject?,
    val error: ZintroWidgetCommandError?,
) {
    companion object {
        fun from(data: JSONObject): ZintroWidgetCommandResponse? {
            if (data.optString("type") != ZintroWidgetEvent.COMMAND_RESULT_TYPE) return null
            val id = data.optString("id")
            if (id.isEmpty() || id.length > MAXIMUM_ID_LENGTH) return null
            if (!data.has("ok") || data.isNull("ok")) return null
            val ok = data.opt("ok") as? Boolean ?: return null
            if (ok) {
                return ZintroWidgetCommandResponse(
                    id = id,
                    ok = true,
                    result = data.optJSONObject("result"),
                    error = null,
                )
            }
            return ZintroWidgetCommandResponse(
                id = id,
                ok = false,
                result = null,
                error = ZintroWidgetCommandError.fromJson(data.optJSONObject("error")),
            )
        }

        private const val MAXIMUM_ID_LENGTH = 120
    }
}

/** Commands the native host sends into the widget page. */
sealed class ZintroWidgetCommand {
    data object Open : ZintroWidgetCommand()
    data object Close : ZintroWidgetCommand()

    data class Prefill(
        val prefill: Map<String, String>,
        val themeColor: String? = null,
        val themeColorEnd: String? = null,
        val pagePath: String? = null,
    ) : ZintroWidgetCommand()

    data class SafeArea(
        val top: Int = 0,
        val bottom: Int = 0,
        val keyboardOpen: Boolean = false,
    ) : ZintroWidgetCommand()

    /** Host catalog command envelope: `{type:'zintro-widget-command',id,command,args}`. */
    data class HostCommand(
        val id: String,
        val command: String,
        val args: JSONObject = JSONObject(),
    ) : ZintroWidgetCommand()

    data class AppForeground(val foreground: Boolean) : ZintroWidgetCommand()

    fun toJson(): String = when (this) {
        Open -> JSONObject().put("type", "zintro-widget-open").toString()
        Close -> JSONObject().put("type", "zintro-widget-close").toString()
        is Prefill -> JSONObject().apply {
            put("type", "zintro-widget-prefill")
            put("prefill", JSONObject().apply { sanitizedPrefill(prefill).forEach { (key, value) -> put(key, value) } })
            if (themeColor != null && themeColorEnd != null) {
                put("themeColor", themeColor.take(64))
                put("themeColorEnd", themeColorEnd.take(64))
            }
            if (pagePath != null) put("pagePath", pagePath.take(300))
        }.toString()
        is SafeArea -> JSONObject()
            .put("type", "zintro-widget-safe-area")
            .put("safeTop", top.coerceIn(0, 500))
            .put("safeBottom", bottom.coerceIn(0, 500))
            .put("keyboardOpen", keyboardOpen)
            .toString()
        is HostCommand -> JSONObject()
            .put("type", "zintro-widget-command")
            .put("id", id.take(120))
            .put("command", command)
            .put("args", args)
            .toString()
        is AppForeground -> JSONObject()
            .put("type", "zintro-widget-app-foreground")
            .put("foreground", foreground)
            .toString()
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
