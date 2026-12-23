package space.zintro.widget

import android.media.AudioManager
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
}

class ZintroWidgetCommandTest {
    @Test
    fun `open command payload`() {
        val json = JSONObject(ZintroWidgetCommand.Open.toJson())
        assertEquals("zintro-widget-open", json.getString("type"))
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
