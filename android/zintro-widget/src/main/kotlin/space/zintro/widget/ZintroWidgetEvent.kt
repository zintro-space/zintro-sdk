package space.zintro.widget

import org.json.JSONArray
import org.json.JSONObject

/** Messages the widget page sends to its host. */
sealed class ZintroWidgetEvent {
    abstract val eventName: String

    open fun payloadMap(): Map<String, Any?> = emptyMap()

    data object Ready : ZintroWidgetEvent() {
        override val eventName: String get() = "ready"
    }

    data object Minimize : ZintroWidgetEvent() {
        override val eventName: String get() = "minimize"
    }

    data object Maximize : ZintroWidgetEvent() {
        override val eventName: String get() = "maximize"
    }

    data class ConfigForbidden(val publicId: String?) : ZintroWidgetEvent() {
        override val eventName: String get() = "configForbidden"
        override fun payloadMap(): Map<String, Any?> = mapOf("publicId" to publicId)
    }

    data class Open(
        val reason: String? = null,
        val conversationId: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "open"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "reason" to reason,
            "conversationId" to conversationId,
        )
    }

    data class Close(val reason: String? = null) : ZintroWidgetEvent() {
        override val eventName: String get() = "close"
        override fun payloadMap(): Map<String, Any?> = mapOf("reason" to reason)
    }

    data class VisibilityChanged(
        val visible: Boolean = false,
        val panelVisible: Boolean = false,
        val minimized: Boolean = false,
        val documentVisible: Boolean = false,
        val appForeground: Boolean = false,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "visibilityChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "visible" to visible,
            "panelVisible" to panelVisible,
            "minimized" to minimized,
            "documentVisible" to documentVisible,
            "appForeground" to appForeground,
        )
    }

    data class ConfigLoaded(
        val publicId: String? = null,
        val name: String? = null,
        val panel: String? = null,
        val description: String? = null,
        val enabledLocales: List<String> = emptyList(),
        val unreadTotal: Int = 0,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "configLoaded"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "publicId" to publicId,
            "name" to name,
            "panel" to panel,
            "description" to description,
            "enabledLocales" to enabledLocales,
            "unreadTotal" to unreadTotal,
        )
    }

    data class ConfigChanged(
        val publicId: String? = null,
        val source: String? = null,
        val name: String? = null,
        val panel: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "configChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "publicId" to publicId,
            "source" to source,
            "name" to name,
            "panel" to panel,
        )
    }

    data class MessageReceived(
        val publicId: String? = null,
        val conversationId: String? = null,
        val messageId: String? = null,
        val senderType: String? = null,
        val createdAt: String? = null,
        val unreadCount: Int = 0,
        val totalUnreadCount: Int = 0,
        val preview: String? = null,
        val previewIncluded: Boolean = false,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "messageReceived"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "publicId" to publicId,
            "conversationId" to conversationId,
            "messageId" to messageId,
            "senderType" to senderType,
            "createdAt" to createdAt,
            "unreadCount" to unreadCount,
            "totalUnreadCount" to totalUnreadCount,
            "preview" to preview,
            "previewIncluded" to previewIncluded,
        )
    }

    data class UnreadConversation(
        val conversationId: String? = null,
        val unreadCount: Int = 0,
        val latestMessageId: String? = null,
        val latestMessageAt: String? = null,
        val unreadMessageIds: List<String> = emptyList(),
    ) {
        fun payloadMap(): Map<String, Any?> = mapOf(
            "conversationId" to conversationId,
            "unreadCount" to unreadCount,
            "latestMessageId" to latestMessageId,
            "latestMessageAt" to latestMessageAt,
            "unreadMessageIds" to unreadMessageIds,
        )
    }

    data class UnreadChanged(
        val totalUnreadCount: Int = 0,
        val conversations: List<UnreadConversation> = emptyList(),
        val reason: String? = null,
        val conversationId: String? = null,
        val updatedAt: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "unreadChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "totalUnreadCount" to totalUnreadCount,
            "conversations" to conversations.map { it.payloadMap() },
            "reason" to reason,
            "conversationId" to conversationId,
            "updatedAt" to updatedAt,
        )
    }

    data class TypingChanged(
        val typing: Boolean = false,
        val conversationId: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "typingChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "typing" to typing,
            "conversationId" to conversationId,
        )
    }

    data class ConversationUpdated(
        val conversationId: String? = null,
        val status: String? = null,
        val assignedAgent: String? = null,
        val assignedTo: String? = null,
        val reason: String? = null,
        val resolvedAt: String? = null,
        val archivedAt: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "conversationUpdated"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "conversationId" to conversationId,
            "status" to status,
            "assignedAgent" to assignedAgent,
            "assignedTo" to assignedTo,
            "reason" to reason,
            "resolvedAt" to resolvedAt,
            "archivedAt" to archivedAt,
        )
    }

    data class Call(
        val callId: String? = null,
        val conversationId: String? = null,
        val direction: String? = null,
        val phase: String = "",
        val reason: String? = null,
        val previousPhase: String? = null,
        val status: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "call"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "callId" to callId,
            "conversationId" to conversationId,
            "direction" to direction,
            "phase" to phase,
            "reason" to reason,
            "previousPhase" to previousPhase,
            "status" to status,
        )
    }

    data class ExternalLink(
        val url: String? = null,
        val target: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "externalLink"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "url" to url,
            "target" to target,
        )
    }

    data class SessionChanged(
        val status: String = "",
        val publicId: String? = null,
        val conversationId: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "sessionChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "status" to status,
            "publicId" to publicId,
            "conversationId" to conversationId,
        )
    }

    data class ConnectionStateChanged(val state: String = "") : ZintroWidgetEvent() {
        override val eventName: String get() = "connectionStateChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf("state" to state)
    }

    data class Error(
        val code: String = "",
        val message: String = "",
        val scope: String = "widget",
        val retryable: Boolean = false,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "error"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "code" to code,
            "message" to message,
            "scope" to scope,
            "retryable" to retryable,
        )
    }

    data class PushPermissionChanged(val status: String) : ZintroWidgetEvent() {
        override val eventName: String get() = "pushPermissionChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf("status" to status)
    }

    data class PushTokenChanged(
        val provider: String? = null,
        val platform: String? = null,
        val registered: Boolean = false,
        val environment: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "pushTokenChanged"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "provider" to provider,
            "platform" to platform,
            "registered" to registered,
            "environment" to environment,
        )
    }

    data class NotificationOpened(
        val publicId: String? = null,
        val conversationId: String? = null,
        val messageId: String? = null,
    ) : ZintroWidgetEvent() {
        override val eventName: String get() = "notificationOpened"
        override fun payloadMap(): Map<String, Any?> = mapOf(
            "publicId" to publicId,
            "conversationId" to conversationId,
            "messageId" to messageId,
        )
    }

    companion object {
        const val READY_TYPE = "zintro-widget-ready"
        const val MINIMIZE_TYPE = "zintro-widget-minimize"
        const val MAXIMIZE_TYPE = "zintro-widget-maximize"
        const val CONFIG_FORBIDDEN_TYPE = "zintro-widget-config-forbidden"
        const val ENVELOPE_TYPE = "zintro-widget-event"
        const val COMMAND_RESULT_TYPE = "zintro-widget-command-result"

        private const val MAXIMUM_PUBLIC_ID_LENGTH = 200
        private const val MAXIMUM_ID_LENGTH = 120
        private const val MAXIMUM_STRING_LENGTH = 4000
        private const val MAXIMUM_ARRAY_LENGTH = 50

        val EVENT_NAMES: List<String> = listOf(
            "ready",
            "open",
            "minimize",
            "close",
            "maximize",
            "visibilityChanged",
            "configLoaded",
            "configChanged",
            "configForbidden",
            "messageReceived",
            "unreadChanged",
            "typingChanged",
            "conversationUpdated",
            "call",
            "externalLink",
            "sessionChanged",
            "connectionStateChanged",
            "error",
            "pushPermissionChanged",
            "pushTokenChanged",
            "notificationOpened",
        )

        /** Parses the legacy allow-listed types only; anything else is ignored. */
        fun from(type: String, publicId: String? = null): ZintroWidgetEvent? = when (type) {
            READY_TYPE -> Ready
            MINIMIZE_TYPE -> Minimize
            MAXIMIZE_TYPE -> Maximize
            CONFIG_FORBIDDEN_TYPE -> ConfigForbidden(
                publicId?.trim()?.takeIf { it.isNotEmpty() }?.take(MAXIMUM_PUBLIC_ID_LENGTH),
            )
            else -> null
        }

        /** Parses a versioned `zintro-widget-event` envelope. */
        fun fromEnvelope(event: String, payload: JSONObject? = null): ZintroWidgetEvent? {
            val data = payload ?: JSONObject()
            return when (event) {
                "ready" -> Ready
                "minimize" -> Minimize
                "maximize" -> Maximize
                "configForbidden" -> ConfigForbidden(string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH))
                "open" -> Open(
                    reason = string(data, "reason", 120),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                )
                "close" -> Close(reason = string(data, "reason", 120))
                "visibilityChanged" -> VisibilityChanged(
                    visible = bool(data, "visible") ?: false,
                    panelVisible = bool(data, "panelVisible") ?: false,
                    minimized = bool(data, "minimized") ?: false,
                    documentVisible = bool(data, "documentVisible") ?: false,
                    appForeground = bool(data, "appForeground") ?: false,
                )
                "configLoaded" -> ConfigLoaded(
                    publicId = string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH),
                    name = string(data, "name", 200),
                    panel = string(data, "panel", 60),
                    description = string(data, "description", MAXIMUM_STRING_LENGTH),
                    enabledLocales = stringArray(data, "enabledLocales", 50, 35),
                    unreadTotal = maxOf(0, integer(data, "unreadTotal") ?: 0),
                )
                "configChanged" -> ConfigChanged(
                    publicId = string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH),
                    source = string(data, "source", 60),
                    name = string(data, "name", 200),
                    panel = string(data, "panel", 60),
                )
                "messageReceived" -> MessageReceived(
                    publicId = string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                    messageId = string(data, "messageId", MAXIMUM_ID_LENGTH),
                    senderType = string(data, "senderType", 40),
                    createdAt = string(data, "createdAt", 120),
                    unreadCount = maxOf(0, integer(data, "unreadCount") ?: 0),
                    totalUnreadCount = maxOf(0, integer(data, "totalUnreadCount") ?: 0),
                    preview = string(data, "preview", MAXIMUM_STRING_LENGTH),
                    previewIncluded = bool(data, "previewIncluded") ?: false,
                )
                "unreadChanged" -> UnreadChanged(
                    totalUnreadCount = maxOf(0, integer(data, "totalUnreadCount") ?: 0),
                    conversations = unreadConversations(data),
                    reason = string(data, "reason", 60),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                    updatedAt = string(data, "updatedAt", 120),
                )
                "typingChanged" -> TypingChanged(
                    typing = bool(data, "typing") ?: false,
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                )
                "conversationUpdated" -> ConversationUpdated(
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                    status = string(data, "status", 60),
                    assignedAgent = string(data, "assignedAgent", 120),
                    assignedTo = string(data, "assignedTo", 120),
                    reason = string(data, "reason", 120),
                    resolvedAt = string(data, "resolvedAt", 120),
                    archivedAt = string(data, "archivedAt", 120),
                )
                "call" -> Call(
                    callId = string(data, "callId", MAXIMUM_ID_LENGTH),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                    direction = string(data, "direction", 40),
                    phase = string(data, "phase", 40) ?: "",
                    reason = string(data, "reason", 120),
                    previousPhase = string(data, "previousPhase", 40),
                    status = string(data, "status", 60),
                )
                "externalLink" -> ExternalLink(
                    url = string(data, "url", MAXIMUM_STRING_LENGTH),
                    target = string(data, "target", 60),
                )
                "sessionChanged" -> SessionChanged(
                    status = string(data, "status", 40) ?: "",
                    publicId = string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                )
                "connectionStateChanged" -> ConnectionStateChanged(
                    state = string(data, "state", 40) ?: "",
                )
                "error" -> Error(
                    code = string(data, "code", 80) ?: "",
                    message = string(data, "message", 500) ?: "",
                    scope = string(data, "scope", 60) ?: "widget",
                    retryable = bool(data, "retryable") ?: false,
                )
                "pushPermissionChanged" -> PushPermissionChanged(
                    status = string(data, "status", 40) ?: "unsupported",
                )
                "pushTokenChanged" -> PushTokenChanged(
                    provider = string(data, "provider", 32),
                    platform = string(data, "platform", 32),
                    registered = bool(data, "registered") ?: false,
                    environment = string(data, "environment", 32),
                )
                "notificationOpened" -> NotificationOpened(
                    publicId = string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH),
                    conversationId = string(data, "conversationId", MAXIMUM_ID_LENGTH),
                    messageId = string(data, "messageId", MAXIMUM_ID_LENGTH),
                )
                else -> null
            }
        }

        /** Parses an envelope by explicit type/event/payload. */
        fun from(type: String, event: String, payload: JSONObject?): ZintroWidgetEvent? =
            if (type == ENVELOPE_TYPE) fromEnvelope(event, payload) else null

        /** Parses bridge `data` containing either a legacy type or an envelope. */
        fun fromBridge(data: JSONObject): ZintroWidgetEvent? {
            val type = data.optString("type")
            if (type == ENVELOPE_TYPE) {
                return fromEnvelope(
                    data.optString("event"),
                    data.optJSONObject("payload") ?: JSONObject(),
                )
            }
            return from(type, string(data, "publicId", MAXIMUM_PUBLIC_ID_LENGTH))
        }

        private fun string(data: JSONObject, key: String, limit: Int): String? {
            if (!data.has(key) || data.isNull(key)) return null
            val value = data.opt(key)
            return when (value) {
                is String -> value.take(limit)
                is Number -> value.toString().take(limit)
                is Boolean -> value.toString()
                else -> null
            }
        }

        private fun integer(data: JSONObject, key: String): Int? {
            if (!data.has(key) || data.isNull(key)) return null
            return when (val value = data.opt(key)) {
                is Number -> value.toInt()
                is String -> value.toIntOrNull()
                else -> null
            }
        }

        private fun bool(data: JSONObject, key: String): Boolean? {
            if (!data.has(key) || data.isNull(key)) return null
            return when (val value = data.opt(key)) {
                is Boolean -> value
                is String -> when (value.lowercase()) {
                    "true", "1" -> true
                    "false", "0" -> false
                    else -> null
                }
                else -> null
            }
        }

        private fun stringArray(
            data: JSONObject,
            key: String,
            limit: Int,
            itemLimit: Int,
        ): List<String> {
            val array = data.optJSONArray(key) ?: return emptyList()
            val values = mutableListOf<String>()
            for (index in 0 until minOf(array.length(), limit)) {
                val value = array.opt(index) as? String ?: continue
                values += value.take(itemLimit)
            }
            return values
        }

        private fun unreadConversations(data: JSONObject): List<UnreadConversation> {
            val array: JSONArray = data.optJSONArray("conversations") ?: return emptyList()
            val values = mutableListOf<UnreadConversation>()
            for (index in 0 until minOf(array.length(), MAXIMUM_ARRAY_LENGTH)) {
                val item = array.optJSONObject(index) ?: continue
                values += UnreadConversation(
                    conversationId = string(item, "conversationId", MAXIMUM_ID_LENGTH),
                    unreadCount = maxOf(0, integer(item, "unreadCount") ?: 0),
                    latestMessageId = string(item, "latestMessageId", MAXIMUM_ID_LENGTH),
                    latestMessageAt = string(item, "latestMessageAt", MAXIMUM_ID_LENGTH),
                    unreadMessageIds = stringArray(
                        item,
                        "unreadMessageIds",
                        MAXIMUM_ARRAY_LENGTH,
                        MAXIMUM_ID_LENGTH,
                    ),
                )
            }
            return values
        }
    }
}
