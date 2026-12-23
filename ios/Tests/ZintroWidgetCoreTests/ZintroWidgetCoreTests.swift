import XCTest
@testable import ZintroWidgetCore

final class ZintroWidgetConfigurationTests: XCTestCase {
    func testTrimsPublicId() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "  widget-1 \n")
        XCTAssertEqual(configuration.publicId, "widget-1")
    }

    func testRejectsEmptyPublicId() {
        XCTAssertThrowsError(try ZintroWidgetConfiguration(publicId: "   ")) { error in
            XCTAssertEqual(error as? ZintroWidgetConfigurationError, .emptyPublicId)
        }
    }

    func testRejectsOversizedPublicId() {
        let id = String(repeating: "a", count: ZintroWidgetConfiguration.maximumPublicIdLength + 1)
        XCTAssertThrowsError(try ZintroWidgetConfiguration(publicId: id)) { error in
            XCTAssertEqual(error as? ZintroWidgetConfigurationError, .publicIdTooLong)
        }
    }

    func testRejectsNonOriginWidgetURL() {
        for raw in ["ftp://zintro.space", "https://zintro.space/path", "https://user:pass@zintro.space"] {
            XCTAssertThrowsError(
                try ZintroWidgetConfiguration(publicId: "w", widgetOrigin: URL(string: raw)!),
                "expected \(raw) to be rejected"
            )
        }
    }

    func testAcceptsHTTPOriginForLocalDevelopment() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "w",
            widgetOrigin: URL(string: "http://192.168.100.54:5173")!
        )
        XCTAssertEqual(configuration.widgetOrigin.port, 5173)
    }

    func testNormalizesPrefill() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "w",
            prefill: [
                " email ": " a@example.com ",
                "empty": "  ",
                String(repeating: "k", count: 65): "value",
            ]
        )
        XCTAssertEqual(configuration.prefill, ["email": "a@example.com"])
    }

    func testCapsPrefillEntries() throws {
        var prefill: [String: String] = [:]
        for index in 0..<40 {
            prefill["field\(index)"] = "value"
        }
        let configuration = try ZintroWidgetConfiguration(publicId: "w", prefill: prefill)
        XCTAssertEqual(configuration.prefill.count, 32)
    }

    func testCapsPagePath() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "w",
            pagePath: String(repeating: "/", count: 400)
        )
        XCTAssertEqual(configuration.pagePath?.count, 300)
    }

    func testPanelCornersDefaultToRoundedAndAcceptFlat() throws {
        XCTAssertEqual(try ZintroWidgetConfiguration(publicId: "w").panelCorners, .rounded)
        XCTAssertEqual(
            try ZintroWidgetConfiguration(publicId: "w", panelCorners: .flat).panelCorners,
            .flat
        )
        XCTAssertEqual(ZintroWidgetPanelCorners(raw: " FLAT "), .flat)
        XCTAssertEqual(ZintroWidgetPanelCorners(raw: "square"), .rounded)
    }

    func testNormalizesChatLocale() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "w",
            chatLocale: "  ES-mx  "
        )
        XCTAssertEqual(configuration.chatLocale, "es-mx")
        let invalid = try ZintroWidgetConfiguration(publicId: "w", chatLocale: "es;drop")
        XCTAssertNil(invalid.chatLocale)
    }
}

final class ZintroWidgetURLTests: XCTestCase {
    func testBuildsWidgetUrlWithOriginAndAPIOrigin() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            widgetOrigin: URL(string: "https://zintro.space")!,
            apiOrigin: URL(string: "https://api.zintro.space")!,
            siteOrigin: "https://example.com"
        )
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "zintro.space")
        XCTAssertEqual(url.path, "/widget/abc")
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(query.first { $0.name == "origin" }?.value, "https://example.com")
        XCTAssertEqual(query.first { $0.name == "api_origin" }?.value, "https://api.zintro.space")
        XCTAssertEqual(query.first { $0.name == "hide_prefill" }?.value, "0")
    }

    func testOmitsEmptyOrigin() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc", siteOrigin: "")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertNil(query.first { $0.name == "origin" })
        XCTAssertEqual(query.first { $0.name == "hide_prefill" }?.value, "0")
    }

    func testDefaultsSiteOriginToAllowedNativeOrigin() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        XCTAssertEqual(configuration.siteOrigin, "https://localhost")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(query.first { $0.name == "origin" }?.value, "https://localhost")
    }

    func testDefaultsAPIOriginForProductionWidget() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        XCTAssertEqual(configuration.apiOrigin.absoluteString, "https://api.zintro.space")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(
            query.first { $0.name == "api_origin" }?.value,
            "https://api.zintro.space"
        )
    }

    func testDefaultsAPIOriginToWidgetOriginForOtherHosts() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            widgetOrigin: URL(string: "http://192.168.100.54:5173")!
        )
        XCTAssertEqual(configuration.apiOrigin.absoluteString, "http://192.168.100.54:5173")
    }

    func testExplicitAPIOriginWins() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            apiOrigin: URL(string: "https://api.example.com")!
        )
        XCTAssertEqual(configuration.apiOrigin.absoluteString, "https://api.example.com")
    }

    func testCanonicalizesAPIOriginWithoutTrailingSlash() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            widgetOrigin: URL(string: "https://widget.example.com/")!,
            apiOrigin: URL(string: "https://api.example.com/")!
        )
        XCTAssertEqual(configuration.apiOrigin.absoluteString, "https://api.example.com")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(query.first { $0.name == "api_origin" }?.value, "https://api.example.com")
        XCTAssertNil(url.absoluteString.range(of: "api.example.com%2F"))
    }

    func testEncodesPublicIdAsOnePathSegment() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "a b/c?d")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        XCTAssertEqual(url.path, "/widget/a b/c?d")
        let encodedPath = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath
        XCTAssertEqual(encodedPath, "/widget/a%20b%2Fc%3Fd")
    }

    func testHidePrefillFlag() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc", hidePrefill: true)
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(query.first { $0.name == "hide_prefill" }?.value, "1")
    }

    func testChatLocaleQuery() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc", chatLocale: "fr-CA")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let query = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(query.first { $0.name == "chat_locale" }?.value, "fr-ca")
        let without = try ZintroWidgetConfiguration(publicId: "abc")
        let noLocaleUrl = try XCTUnwrap(ZintroWidgetURL.make(without))
        let noLocaleQuery = try XCTUnwrap(URLComponents(url: noLocaleUrl, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertNil(noLocaleQuery.first { $0.name == "chat_locale" })
    }

    func testTrustedHost() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            apiOrigin: URL(string: "https://api.zintro.space")!
        )
        XCTAssertTrue(
            ZintroWidgetURL.isTrustedHost(URL(string: "https://zintro.space/widget/abc")!, configuration: configuration)
        )
        XCTAssertTrue(
            ZintroWidgetURL.isTrustedHost(URL(string: "https://api.zintro.space/api/v1/widget")!, configuration: configuration)
        )
        XCTAssertFalse(
            ZintroWidgetURL.isTrustedHost(URL(string: "https://evil.example")!, configuration: configuration)
        )
    }

    func testTrustedHostRejectsSchemeAndPortMismatch() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        XCTAssertFalse(
            ZintroWidgetURL.isTrustedHost(URL(string: "http://zintro.space/widget/abc")!, configuration: configuration)
        )
        XCTAssertFalse(
            ZintroWidgetURL.isTrustedHost(URL(string: "https://zintro.space:8443/widget/abc")!, configuration: configuration)
        )
        XCTAssertTrue(
            ZintroWidgetURL.isTrustedHost(URL(string: "https://zintro.space:443/widget/abc")!, configuration: configuration)
        )
    }
}

final class ZintroWidgetMessageTests: XCTestCase {
    func testParsesAllowListedEvents() {
        XCTAssertEqual(ZintroWidgetEvent(type: "zintro-widget-ready"), .ready)
        XCTAssertEqual(ZintroWidgetEvent(type: "zintro-widget-minimize"), .minimize)
        XCTAssertEqual(ZintroWidgetEvent(type: "zintro-widget-maximize"), .maximize)
        XCTAssertEqual(
            ZintroWidgetEvent(type: "zintro-widget-config-forbidden", publicId: " abc "),
            .configForbidden(publicId: "abc")
        )
        XCTAssertEqual(
            ZintroWidgetEvent(type: "zintro-widget-config-forbidden", publicId: "  "),
            .configForbidden(publicId: nil)
        )
    }

    func testIgnoresUnknownEvents() {
        XCTAssertNil(ZintroWidgetEvent(type: "zintro-widget-prefill"))
        XCTAssertNil(ZintroWidgetEvent(type: ""))
    }

    func testOpenCommandPayload() {
        XCTAssertEqual(ZintroWidgetCommand.open.payload["type"] as? String, "zintro-widget-open")
    }

    func testPrefillCommandOmitsUnsetFields() {
        let payload = ZintroWidgetCommand
            .prefill(prefill: ["email": "a@example.com"], themeColor: nil, themeColorEnd: nil, pagePath: nil)
            .payload
        XCTAssertEqual(payload["type"] as? String, "zintro-widget-prefill")
        XCTAssertEqual(payload["prefill"] as? [String: String], ["email": "a@example.com"])
        XCTAssertNil(payload["themeColor"])
        XCTAssertNil(payload["pagePath"])
    }

    func testSafeAreaCommandPayloadClampsInsets() {
        let payload = ZintroWidgetCommand.safeArea(top: 59, bottom: 34, keyboardOpen: true).payload
        XCTAssertEqual(payload["type"] as? String, "zintro-widget-safe-area")
        XCTAssertEqual(payload["safeTop"] as? Int, 59)
        XCTAssertEqual(payload["safeBottom"] as? Int, 34)
        XCTAssertEqual(payload["keyboardOpen"] as? Bool, true)
        let clamped = ZintroWidgetCommand.safeArea(top: -5, bottom: 900, keyboardOpen: false).payload
        XCTAssertEqual(clamped["safeTop"] as? Int, 0)
        XCTAssertEqual(clamped["safeBottom"] as? Int, 500)
    }

    func testSerializesCommandToJavaScript() throws {
        let script = try XCTUnwrap(ZintroWidgetJavaScript.command(.open))
        XCTAssertTrue(script.hasPrefix("window.__zintroNativeReceive("))
        XCTAssertTrue(script.hasSuffix(");"))
        XCTAssertTrue(script.contains("zintro-widget-open"))
    }

    func testEscapesJavaScriptLineSeparators() {
        let escaped = ZintroWidgetJavaScript.escape("a\u{2028}b\u{2029}c")
        XCTAssertEqual(escaped, "a\\u2028b\\u2029c")
    }
}

final class ZintroWidgetBridgeTests: XCTestCase {
    private let script = ZintroWidgetBridge.documentStartScript()

    func testIsIdempotent() {
        XCTAssertTrue(script.contains("__zintroNativeBridgeInstalled"))
        XCTAssertTrue(script.contains("if (window.__zintroNativeBridgeInstalled) { return; }"))
    }

    func testForwardsOnlyAllowListedTypes() {
        for type in [
            "zintro-widget-ready",
            "zintro-widget-minimize",
            "zintro-widget-maximize",
            "zintro-widget-config-forbidden",
        ] {
            XCTAssertTrue(script.contains("'\(type)'"), "missing \(type)")
        }
        XCTAssertFalse(script.contains("'zintro-widget-prefill'"))
        XCTAssertFalse(script.contains("'zintro-widget-open'"))
    }

    func testDeliversHostCommandsWithParentSourceAndSiteOrigin() {
        XCTAssertTrue(script.contains("window.__zintroNativeReceive"))
        XCTAssertTrue(script.contains("new MessageEvent('message'"))
        XCTAssertTrue(script.contains("source: window.parent"))
        XCTAssertTrue(script.contains("origin: siteOrigin()"))
        XCTAssertTrue(script.contains("new URLSearchParams(window.location.search).get('origin')"))
    }

    func testExportsDirectNativeEmitAndLocksZoom() {
        XCTAssertTrue(script.contains("window.__zintroNativeEmit = emitWidgetMessage"))
        XCTAssertTrue(script.contains("function emitWidgetMessage(data)"))
        XCTAssertTrue(script.contains("touch-action: pan-x pan-y"))
        XCTAssertTrue(script.contains("maximum-scale=1, user-scalable=no"))
        XCTAssertTrue(script.contains("DOMContentLoaded"))
    }

    func testDoesNotLogOrEval() {
        XCTAssertFalse(script.contains("console."))
        XCTAssertFalse(script.contains("eval("))
    }
}
