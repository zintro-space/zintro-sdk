package space.zintro.widget

import android.media.AudioManager
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class ZintroWidgetConfigurationTest {
    @Test
    fun `rejects blank public id`() {
        assertThrows(IllegalArgumentException::class.java) {
            ZintroWidgetConfiguration(publicId = "   ")
        }
    }

    @Test
    fun `rejects non-origin widget url`() {
        for (origin in listOf("ftp://zintro.space", "https://zintro.space/path", "https://user:pass@zintro.space")) {
            assertThrows("expected $origin to be rejected", IllegalArgumentException::class.java) {
                ZintroWidgetConfiguration(publicId = "w", widgetOrigin = origin)
            }
        }
    }

    @Test
    fun `accepts http origin for local development`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "w",
            widgetOrigin = "http://192.168.100.54:5173",
        )
        assertEquals("http://192.168.100.54:5173", configuration.widgetOrigin)
    }

    @Test
    fun `normalizes prefill`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "w",
            prefill = mapOf(
                " email " to " a@example.com ",
                "empty" to "  ",
                "k".repeat(65) to "value",
            ),
        )
        assertEquals(mapOf("email" to "a@example.com"), configuration.normalizedPrefill)
    }

    @Test
    fun `defaults site origin to allowed native origin`() {
        val configuration = ZintroWidgetConfiguration(publicId = "abc")
        assertEquals("https://localhost", configuration.siteOrigin)
        assertTrue(ZintroWidgetUrl.build(configuration).contains("origin=https%3A%2F%2Flocalhost"))
    }

    @Test
    fun `defaults api origin for production widget`() {
        val configuration = ZintroWidgetConfiguration(publicId = "abc")
        assertEquals("https://api.zintro.space", configuration.resolvedApiOrigin)
        assertTrue(
            ZintroWidgetUrl.build(configuration)
                .contains("api_origin=https%3A%2F%2Fapi.zintro.space"),
        )
    }

    @Test
    fun `defaults api origin to widget origin for other hosts`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "abc",
            widgetOrigin = "http://192.168.100.54:5173",
        )
        assertEquals("http://192.168.100.54:5173", configuration.resolvedApiOrigin)
    }

    @Test
    fun `explicit api origin wins`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "abc",
            apiOrigin = "https://api.example.com",
        )
        assertEquals("https://api.example.com", configuration.resolvedApiOrigin)
    }

    @Test
    fun `canonicalizes api origin without trailing slash`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "abc",
            widgetOrigin = "https://widget.example.com/",
            apiOrigin = "https://api.example.com/",
        )
        assertEquals("https://api.example.com", configuration.resolvedApiOrigin)
        assertTrue(
            ZintroWidgetUrl.build(configuration)
                .contains("api_origin=https%3A%2F%2Fapi.example.com&"),
        )
    }

    @Test
    fun `caps prefill entries`() {
        val prefill = (0 until 40).associate { "field$it" to "value" }
        val configuration = ZintroWidgetConfiguration(publicId = "w", prefill = prefill)
        assertEquals(32, configuration.normalizedPrefill.size)
    }

    @Test
    fun `caps page path`() {
        val configuration = ZintroWidgetConfiguration(publicId = "w", pagePath = "/".repeat(400))
        assertEquals(300, configuration.normalizedPagePath?.length)
    }

    @Test
    fun `normalizes panel corners`() {
        assertEquals("rounded", ZintroWidgetConfiguration(publicId = "w").normalizedPanelCorners)
        assertEquals(
            "flat",
            ZintroWidgetConfiguration(publicId = "w", panelCorners = " FLAT ").normalizedPanelCorners,
        )
        assertEquals(
            "rounded",
            ZintroWidgetConfiguration(publicId = "w", panelCorners = "square").normalizedPanelCorners,
        )
    }

    @Test
    fun `normalizes chat locale`() {
        val configuration = ZintroWidgetConfiguration(publicId = "w", chatLocale = " ES-mx ")
        assertEquals("es-mx", configuration.normalizedChatLocale)
        val invalid = ZintroWidgetConfiguration(publicId = "w", chatLocale = "es;drop")
        assertNull(invalid.normalizedChatLocale)
    }
}

class ZintroWidgetUrlTest {
    private val configuration = ZintroWidgetConfiguration(
        publicId = "abc",
        widgetOrigin = "https://zintro.space",
        apiOrigin = "https://api.zintro.space",
        siteOrigin = "https://example.com",
    )

    @Test
    fun `builds widget url with origin and api origin`() {
        val url = ZintroWidgetUrl.build(configuration)
        assertTrue(url.startsWith("https://zintro.space/widget/abc?"))
        assertTrue(url.contains("origin=https%3A%2F%2Fexample.com"))
        assertTrue(url.contains("api_origin=https%3A%2F%2Fapi.zintro.space"))
        assertTrue(url.contains("hide_prefill=0"))
    }

    @Test
    fun `omits empty origin`() {
        val url = ZintroWidgetUrl.build(
            ZintroWidgetConfiguration(publicId = "abc", siteOrigin = ""),
        )
        assertFalse(url.contains("?origin=") || url.contains("&origin="))
        assertTrue(url.contains("hide_prefill=0"))
        assertTrue(url.contains("api_origin="))
    }

    @Test
    fun `encodes public id as one path segment`() {
        val url = ZintroWidgetUrl.build(ZintroWidgetConfiguration(publicId = "a b/c?d"))
        assertTrue(url.contains("/widget/a%20b%2Fc%3Fd?"))
    }

    @Test
    fun `hide prefill flag`() {
        val url = ZintroWidgetUrl.build(
            ZintroWidgetConfiguration(publicId = "abc", hidePrefill = true),
        )
        assertTrue(url.contains("hide_prefill=1"))
    }

    @Test
    fun `chat locale query`() {
        val url = ZintroWidgetUrl.build(
            ZintroWidgetConfiguration(publicId = "abc", chatLocale = "fr-CA"),
        )
        assertTrue(url.contains("chat_locale=fr-ca"))
        val without = ZintroWidgetUrl.build(ZintroWidgetConfiguration(publicId = "abc"))
        assertFalse(without.contains("chat_locale="))
    }

    @Test
    fun `normalizes origin for WebView`() {
        assertEquals("https://zintro.space", ZintroWidgetUrl.normalizedOrigin("https://ZINTRO.space/"))
        assertEquals(
            "http://192.168.100.54:5173",
            ZintroWidgetUrl.normalizedOrigin("http://192.168.100.54:5173/"),
        )
        assertEquals("https://zintro.space", ZintroWidgetUrl.normalizedOrigin("https://zintro.space:443"))
    }

    @Test
    fun `trusted hosts`() {
        assertTrue(ZintroWidgetUrl.isTrustedHost("https://zintro.space/widget/abc", configuration))
        assertTrue(ZintroWidgetUrl.isTrustedHost("https://api.zintro.space/api/v1/widget", configuration))
        assertFalse(ZintroWidgetUrl.isTrustedHost("https://evil.example", configuration))
    }

    @Test
    fun `trusted hosts reject scheme and port mismatch`() {
        assertFalse(ZintroWidgetUrl.isTrustedHost("http://zintro.space/widget/abc", configuration))
        assertFalse(ZintroWidgetUrl.isTrustedHost("https://zintro.space:8443/widget/abc", configuration))
        assertTrue(ZintroWidgetUrl.isTrustedHost("https://zintro.space:443/widget/abc", configuration))
    }
}

class ZintroWidgetEventTest {
    @Test
    fun `parses allow listed events`() {
        assertEquals(ZintroWidgetEvent.Ready, ZintroWidgetEvent.from("zintro-widget-ready"))
        assertEquals(ZintroWidgetEvent.Minimize, ZintroWidgetEvent.from("zintro-widget-minimize"))
        assertEquals(ZintroWidgetEvent.Maximize, ZintroWidgetEvent.from("zintro-widget-maximize"))
        assertEquals(
            ZintroWidgetEvent.ConfigForbidden("abc"),
            ZintroWidgetEvent.from("zintro-widget-config-forbidden", " abc "),
        )
        assertEquals(
            ZintroWidgetEvent.ConfigForbidden(null),
            ZintroWidgetEvent.from("zintro-widget-config-forbidden", "  "),
        )
    }

    @Test
    fun `ignores unknown events`() {
        assertNull(ZintroWidgetEvent.from("zintro-widget-prefill"))
        assertNull(ZintroWidgetEvent.from(""))
    }

    @Test
    fun `covers the full catalog event names`() {
        assertEquals(
            listOf(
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
            ),
            ZintroWidgetEvent.EVENT_NAMES,
        )
        for (name in ZintroWidgetEvent.EVENT_NAMES) {
            val event = ZintroWidgetEvent.fromEnvelope(name)
            assertEquals("failed to parse $name", name, event?.eventName)
        }
        assertNull(ZintroWidgetEvent.fromEnvelope("unknown"))
        assertNull(ZintroWidgetEvent.from(ZintroWidgetEvent.ENVELOPE_TYPE, "unknown", JSONObject()))
        assertNull(ZintroWidgetEvent.from("wrong", "ready", JSONObject()))
    }

    @Test
    fun `parses typed catalog payloads within bounds`() {
        val unread = JSONObject()
            .put("totalUnreadCount", -3)
            .put("reason", "r".repeat(100))
            .put("conversationId", "c1")
            .put(
                "conversations",
                JSONArray()
                    .put(
                        JSONObject()
                            .put("conversationId", "c1")
                            .put("unreadCount", 2)
                            .put("latestMessageId", "m1")
                            .put("latestMessageAt", "now")
                            .put("unreadMessageIds", JSONArray().put("m1").put("m2")),
                    )
                    .put(JSONObject().put("conversationId", "c2").put("unreadCount", -2)),
            )
        val event = ZintroWidgetEvent.fromEnvelope("unreadChanged", unread)
            as ZintroWidgetEvent.UnreadChanged
        assertEquals(0, event.totalUnreadCount)
        assertEquals(60, event.reason?.length)
        assertEquals(2, event.conversations.size)
        assertEquals(2, event.conversations[0].unreadCount)
        assertEquals(listOf("m1", "m2"), event.conversations[0].unreadMessageIds)
        assertEquals(0, event.conversations[1].unreadCount)
        val unreadPayload = event.payloadMap()
        assertEquals(0, unreadPayload["totalUnreadCount"])
        assertEquals("r".repeat(60), unreadPayload["reason"])
        assertTrue(unreadPayload.containsKey("conversationId"))

        val message = ZintroWidgetEvent.fromEnvelope(
            "messageReceived",
            JSONObject()
                .put("publicId", "w")
                .put("conversationId", "c1")
                .put("messageId", "m1")
                .put("senderType", "agent")
                .put("unreadCount", -1)
                .put("totalUnreadCount", 4)
                .put("preview", "p".repeat(4100))
                .put("previewIncluded", true),
        ) as ZintroWidgetEvent.MessageReceived
        assertEquals(0, message.unreadCount)
        assertEquals(4, message.totalUnreadCount)
        assertEquals(4000, message.preview?.length)
        assertTrue(message.previewIncluded)
        assertEquals(true, message.payloadMap()["previewIncluded"])

        val locales = JSONArray()
        for (index in 0 until 55) locales.put("l$index" + "x".repeat(40))
        val loaded = ZintroWidgetEvent.fromEnvelope(
            "configLoaded",
            JSONObject()
                .put("publicId", "w")
                .put("enabledLocales", locales)
                .put("unreadTotal", -9)
                .put("description", "d".repeat(4100)),
        ) as ZintroWidgetEvent.ConfigLoaded
        assertEquals(50, loaded.enabledLocales.size)
        assertEquals(35, loaded.enabledLocales.first().length)
        assertEquals(0, loaded.unreadTotal)
        assertEquals(4000, loaded.description?.length)
    }

    @Test
    fun `parses remaining catalog events and bridge payloads`() {
        val visibility = ZintroWidgetEvent.fromEnvelope(
            "visibilityChanged",
            JSONObject()
                .put("visible", true)
                .put("panelVisible", true)
                .put("minimized", false)
                .put("documentVisible", true)
                .put("appForeground", false),
        ) as ZintroWidgetEvent.VisibilityChanged
        assertTrue(visibility.visible)
        assertTrue(visibility.panelVisible)
        assertFalse(visibility.minimized)
        assertEquals(true, visibility.payloadMap()["documentVisible"])

        val close = ZintroWidgetEvent.fromEnvelope(
            "close",
            JSONObject().put("reason", "cta"),
        ) as ZintroWidgetEvent.Close
        assertEquals("cta", close.reason)

        val typing = ZintroWidgetEvent.fromBridge(
            JSONObject()
                .put("type", ZintroWidgetEvent.ENVELOPE_TYPE)
                .put("event", "typingChanged")
                .put("payload", JSONObject().put("typing", true).put("conversationId", "c1")),
        ) as ZintroWidgetEvent.TypingChanged
        assertTrue(typing.typing)
        assertEquals("c1", typing.conversationId)

        assertEquals(
            ZintroWidgetEvent.Ready,
            ZintroWidgetEvent.fromBridge(JSONObject().put("type", ZintroWidgetEvent.READY_TYPE)),
        )
        assertNull(ZintroWidgetEvent.fromBridge(JSONObject().put("type", "unknown")))

        val call = ZintroWidgetEvent.fromEnvelope(
            "call",
            JSONObject()
                .put("callId", "call-1")
                .put("direction", "inbound")
                .put("phase", "incoming")
                .put("previousPhase", "ringing")
                .put("status", "active"),
        ) as ZintroWidgetEvent.Call
        assertEquals("call-1", call.callId)
        assertEquals("incoming", call.phase)

        val error = ZintroWidgetEvent.fromEnvelope(
            "error",
            JSONObject()
                .put("code", "network")
                .put("message", "offline")
                .put("scope", "message")
                .put("retryable", true),
        ) as ZintroWidgetEvent.Error
        assertEquals("network", error.code)
        assertTrue(error.retryable)

        val permission = ZintroWidgetEvent.fromEnvelope("pushPermissionChanged")
            as ZintroWidgetEvent.PushPermissionChanged
        assertEquals("unsupported", permission.status)

        val token = ZintroWidgetEvent.fromEnvelope(
            "pushTokenChanged",
            JSONObject()
                .put("provider", "apns")
                .put("platform", "ios")
                .put("registered", true)
                .put("environment", "sandbox"),
        ) as ZintroWidgetEvent.PushTokenChanged
        assertEquals("apns", token.provider)
        assertTrue(token.registered)
        assertEquals("sandbox", token.environment)

        val opened = ZintroWidgetEvent.fromEnvelope(
            "notificationOpened",
            JSONObject()
                .put("publicId", "w")
                .put("conversationId", "c1")
                .put("messageId", "m1"),
        ) as ZintroWidgetEvent.NotificationOpened
        assertEquals("w", opened.publicId)
        assertEquals("c1", opened.conversationId)
        assertEquals("m1", opened.messageId)

        val session = ZintroWidgetEvent.fromEnvelope(
            "sessionChanged",
            JSONObject().put("status", "restored").put("publicId", "w"),
        ) as ZintroWidgetEvent.SessionChanged
        assertEquals("restored", session.status)

        val connection = ZintroWidgetEvent.fromEnvelope(
            "connectionStateChanged",
            JSONObject().put("state", "connected"),
        ) as ZintroWidgetEvent.ConnectionStateChanged
        assertEquals("connected", connection.state)

        val link = ZintroWidgetEvent.fromEnvelope(
            "externalLink",
            JSONObject().put("url", "https://example.com").put("target", "_blank"),
        ) as ZintroWidgetEvent.ExternalLink
        assertEquals("https://example.com", link.url)

        val changed = ZintroWidgetEvent.fromEnvelope(
            "configChanged",
            JSONObject().put("publicId", "w").put("source", "admin"),
        ) as ZintroWidgetEvent.ConfigChanged
        assertEquals("admin", changed.source)

        val conversation = ZintroWidgetEvent.fromEnvelope(
            "conversationUpdated",
            JSONObject().put("conversationId", "c1").put("status", "resolved"),
        ) as ZintroWidgetEvent.ConversationUpdated
        assertEquals("resolved", conversation.status)
    }
}

class ZintroWidgetCommandTest {
    @Test
    fun `open command payload`() {
        val json = JSONObject(ZintroWidgetCommand.Open.toJson())
        assertEquals("zintro-widget-open", json.getString("type"))
    }

    @Test
    fun `close command payload`() {
        val json = JSONObject(ZintroWidgetCommand.Close.toJson())
        assertEquals("zintro-widget-close", json.getString("type"))
        assertTrue(ZintroWidgetCommand.Close.toJavaScript().contains("zintro-widget-close"))
    }

    @Test
    fun `prefill command omits unset fields`() {
        val json = JSONObject(
            ZintroWidgetCommand.Prefill(prefill = mapOf("email" to "a@example.com")).toJson(),
        )
        assertEquals("zintro-widget-prefill", json.getString("type"))
        assertEquals("a@example.com", json.getJSONObject("prefill").getString("email"))
        assertFalse(json.has("themeColor"))
        assertFalse(json.has("pagePath"))
    }

    @Test
    fun `safe area command payload clamps insets`() {
        val json = JSONObject(
            ZintroWidgetCommand.SafeArea(top = 48, bottom = 96, keyboardOpen = true).toJson(),
        )
        assertEquals("zintro-widget-safe-area", json.getString("type"))
        assertEquals(48, json.getInt("safeTop"))
        assertEquals(96, json.getInt("safeBottom"))
        assertTrue(json.getBoolean("keyboardOpen"))
        val clamped = JSONObject(
            ZintroWidgetCommand.SafeArea(top = -4, bottom = 900).toJson(),
        )
        assertEquals(0, clamped.getInt("safeTop"))
        assertEquals(500, clamped.getInt("safeBottom"))
    }

    @Test
    fun `serializes command to javascript`() {
        val script = ZintroWidgetCommand.Open.toJavaScript()
        assertTrue(script.startsWith("window.__zintroNativeReceive("))
        assertTrue(script.endsWith(");"))
        assertTrue(script.contains("zintro-widget-open"))
    }

    @Test
    fun `escapes javascript line separators`() {
        val json = ZintroWidgetCommand.Prefill(prefill = mapOf("bio" to "a\u2028b\u2029c")).toJson()
        assertTrue(json.contains("\\u2028") || json.contains("\\u2029"))
    }

    @Test
    fun `host command serializes catalog envelopes`() {
        val command = ZintroWidgetCommand.HostCommand(
            id = "x".repeat(150),
            command = "markRead",
            args = JSONObject().put("conversationId", "c1"),
        )
        val json = JSONObject(command.toJson())
        assertEquals("zintro-widget-command", json.getString("type"))
        assertEquals(120, json.getString("id").length)
        assertEquals("markRead", json.getString("command"))
        assertEquals("c1", json.getJSONObject("args").getString("conversationId"))
        val script = command.toJavaScript()
        assertTrue(script.startsWith("window.__zintroNativeReceive("))
        assertTrue(script.contains("\"command\":\"markRead\""))

        val escaped = ZintroWidgetCommand.HostCommand(
            id = "cmd-1",
            command = "error",
            args = JSONObject().put("message", "a\u2028b\u2029c"),
        ).toJavaScript()
        assertTrue(escaped.contains("\\u2028"))
        assertTrue(escaped.contains("\\u2029"))
    }
}

class ZintroWidgetCommandResponseTest {
    @Test
    fun `parses success and failure responses`() {
        val success = ZintroWidgetCommandResponse.from(
            JSONObject()
                .put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE)
                .put("id", "cmd-1")
                .put("ok", true)
                .put("result", JSONObject().put("totalUnreadCount", 3)),
        )
        assertNotNull(success)
        assertEquals("cmd-1", success!!.id)
        assertTrue(success.ok)
        assertNull(success.error)
        assertEquals(3, success.result?.getInt("totalUnreadCount"))

        val failure = ZintroWidgetCommandResponse.from(
            JSONObject()
                .put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE)
                .put("id", "cmd-2")
                .put("ok", false)
                .put(
                    "error",
                    JSONObject()
                        .put("code", "invalid_provider")
                        .put("message", "provider must be apns or fcm")
                        .put("retryable", true)
                        .put("scope", "push"),
                ),
        )
        assertNotNull(failure)
        assertFalse(failure!!.ok)
        assertNull(failure.result)
        assertEquals(
            ZintroWidgetCommandError(
                "invalid_provider",
                "provider must be apns or fcm",
                true,
                "push",
            ),
            failure.error,
        )

        val defaults = ZintroWidgetCommandResponse.from(
            JSONObject()
                .put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE)
                .put("id", "cmd-3")
                .put("ok", false),
        )
        assertEquals(
            ZintroWidgetCommandError("widget_error", "Widget command failed"),
            defaults?.error,
        )
    }

    @Test
    fun `rejects malformed command responses`() {
        assertNull(
            ZintroWidgetCommandResponse.from(
                JSONObject().put("type", "wrong").put("id", "cmd").put("ok", true),
            ),
        )
        assertNull(
            ZintroWidgetCommandResponse.from(
                JSONObject().put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE).put("ok", true),
            ),
        )
        assertNull(
            ZintroWidgetCommandResponse.from(
                JSONObject()
                    .put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE)
                    .put("id", "i".repeat(121))
                    .put("ok", true),
            ),
        )
        assertNull(
            ZintroWidgetCommandResponse.from(
                JSONObject().put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE).put("id", "cmd"),
            ),
        )
        assertNull(
            ZintroWidgetCommandResponse.from(
                JSONObject()
                    .put("type", ZintroWidgetEvent.COMMAND_RESULT_TYPE)
                    .put("id", "cmd")
                    .put("ok", "yes"),
            ),
        )
    }

    @Test
    fun `command errors truncate and default`() {
        val error = ZintroWidgetCommandError(
            code = "c".repeat(100),
            message = "m".repeat(600),
            scope = "s".repeat(100),
            retryable = true,
        ).toJson()
        assertEquals(80, error.getString("code").length)
        assertEquals(500, error.getString("message").length)
        assertEquals(60, error.getString("scope").length)
        assertTrue(error.getBoolean("retryable"))

        val defaults = ZintroWidgetCommandError.fromJson(JSONObject())
        assertEquals("widget_error", defaults.code)
        assertEquals("Widget command failed", defaults.message)
        assertEquals("widget", defaults.scope)
        assertFalse(defaults.retryable)
    }
}

class ZintroWidgetHandshakeTest {
    @Test
    fun `hide prefill still sends supplied prefill values on ready`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "w",
            hidePrefill = true,
            prefill = mapOf(
                " id " to " acct-1 ",
                "name" to " Ada ",
                "email" to "ada@example.com",
            ),
        )
        val command = requireNotNull(handshakePrefillCommand(configuration))
        val json = JSONObject(command.toJson())
        assertEquals("zintro-widget-prefill", json.getString("type"))
        val prefill = json.getJSONObject("prefill")
        assertEquals("acct-1", prefill.getString("id"))
        assertEquals("Ada", prefill.getString("name"))
        assertEquals("ada@example.com", prefill.getString("email"))
        assertTrue(
            ZintroWidgetUrl.build(configuration).contains("hide_prefill=1"),
        )
    }

    @Test
    fun `handshake prefill sends theme and path without supplied values`() {
        val configuration = ZintroWidgetConfiguration(
            publicId = "w",
            pagePath = "/support",
            themeColor = "#e8427c",
            themeColorEnd = "#7c3aed",
        )
        val command = requireNotNull(handshakePrefillCommand(configuration))
        assertEquals(0, JSONObject(command.toJson()).getJSONObject("prefill").length())
        assertEquals("/support", command.pagePath)
        assertEquals("#e8427c", command.themeColor)
        assertEquals("#7c3aed", command.themeColorEnd)
        assertNull(
            handshakePrefillCommand(ZintroWidgetConfiguration(publicId = "w")),
        )
    }
}

class ZintroWidgetBridgeTest {
    private val script = ZintroWidgetBridge.documentStartScript

    @Test
    fun `is idempotent`() {
        assertTrue(script.contains("__zintroNativeBridgeInstalled"))
        assertTrue(script.contains("if (window.__zintroNativeBridgeInstalled) { return; }"))
    }

    @Test
    fun `forwards only allow listed types`() {
        for (type in listOf(
            "zintro-widget-ready",
            "zintro-widget-minimize",
            "zintro-widget-maximize",
            "zintro-widget-config-forbidden",
        )) {
            assertTrue("missing $type", script.contains("'$type'"))
        }
        assertFalse(script.contains("'zintro-widget-prefill'"))
        assertFalse(script.contains("'zintro-widget-open'"))
    }

    @Test
    fun `delivers host commands with parent source and site origin`() {
        assertTrue(script.contains("window.__zintroNativeReceive"))
        assertTrue(script.contains("new MessageEvent('message'"))
        assertTrue(script.contains("source: window.parent"))
        assertTrue(script.contains("origin: siteOrigin()"))
        assertTrue(script.contains("new URLSearchParams(window.location.search).get('origin')"))
    }

    @Test
    fun `exports direct native emit and locks zoom`() {
        assertTrue(script.contains("window.__zintroNativeEmit = emitWidgetMessage"))
        assertTrue(script.contains("function emitWidgetMessage(data)"))
        assertTrue(script.contains("touch-action: pan-x pan-y"))
        assertTrue(script.contains("maximum-scale=1, user-scalable=no"))
        assertTrue(script.contains("DOMContentLoaded"))
    }

    @Test
    fun `does not log or eval`() {
        assertFalse(script.contains("console."))
        assertFalse(script.contains("eval("))
    }

    @Test
    fun `covers the full event catalog and command envelopes`() {
        for (name in ZintroWidgetEvent.EVENT_NAMES) {
            assertTrue("missing $name", script.contains("'$name': true"))
        }
        assertTrue(script.contains("'zintro-widget-event'"))
        assertTrue(script.contains("'zintro-widget-command-result'"))
        assertTrue(script.contains("sanitizePayload"))
        assertTrue(script.contains("sanitizeValue"))
    }
}

private class FakeAudioMode(initial: Int) : ZintroWidgetAudioMode {
    var current = initial
    val writes = mutableListOf<Int>()

    override val mode: Int
        get() = current

    override fun setMode(mode: Int) {
        current = mode
        writes += mode
    }
}

class ZintroWidgetAudioTest {
    @Test
    fun `switches to communication mode and restores the previous mode`() {
        val route = FakeAudioMode(AudioManager.MODE_NORMAL)
        val audio = ZintroWidgetAudio(route)

        audio.activateForVoiceCapture()
        assertEquals(AudioManager.MODE_IN_COMMUNICATION, route.current)
        assertEquals(listOf(AudioManager.MODE_IN_COMMUNICATION), route.writes)

        audio.restore()
        assertEquals(AudioManager.MODE_NORMAL, route.current)
        assertEquals(
            listOf(AudioManager.MODE_IN_COMMUNICATION, AudioManager.MODE_NORMAL),
            route.writes,
        )
    }

    @Test
    fun `keeps the original mode across repeated capture requests`() {
        val route = FakeAudioMode(AudioManager.MODE_RINGTONE)
        val audio = ZintroWidgetAudio(route)

        audio.activateForVoiceCapture()
        route.current = AudioManager.MODE_NORMAL
        audio.activateForVoiceCapture()
        assertEquals(AudioManager.MODE_IN_COMMUNICATION, route.current)

        audio.restore()
        assertEquals(AudioManager.MODE_RINGTONE, route.current)
    }

    @Test
    fun `restore is idempotent and ignores null audio route`() {
        val route = FakeAudioMode(AudioManager.MODE_NORMAL)
        val audio = ZintroWidgetAudio(route)
        audio.activateForVoiceCapture()
        audio.restore()
        audio.restore()
        assertEquals(
            listOf(AudioManager.MODE_IN_COMMUNICATION, AudioManager.MODE_NORMAL),
            route.writes,
        )
        ZintroWidgetAudio(null).restore()
    }

    @Test
    fun `leaves an existing communication route untouched`() {
        val route = FakeAudioMode(AudioManager.MODE_IN_COMMUNICATION)
        val audio = ZintroWidgetAudio(route)

        audio.activateForVoiceCapture()
        audio.restore()

        assertEquals(AudioManager.MODE_IN_COMMUNICATION, route.current)
        assertTrue(route.writes.isEmpty())
    }

    @Test
    fun `does not overwrite a mode changed by another owner`() {
        val route = FakeAudioMode(AudioManager.MODE_NORMAL)
        val audio = ZintroWidgetAudio(route)

        audio.activateForVoiceCapture()
        route.current = AudioManager.MODE_RINGTONE
        audio.restore()

        assertEquals(AudioManager.MODE_RINGTONE, route.current)
        assertEquals(listOf(AudioManager.MODE_IN_COMMUNICATION), route.writes)
    }
}
