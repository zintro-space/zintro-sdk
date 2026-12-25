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
        XCTAssertEqual(ZintroWidgetCommand.close.payload["type"] as? String, "zintro-widget-close")
        XCTAssertTrue(
            ZintroWidgetJavaScript.command(.close)?.contains("zintro-widget-close") == true
        )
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

    func testAppForegroundCommandPayload() {
        let command = ZintroWidgetCommand.appForeground(false)
        XCTAssertEqual(command.payload["type"] as? String, "zintro-widget-app-foreground")
        XCTAssertEqual(command.payload["foreground"] as? Bool, false)
        XCTAssertTrue(
            ZintroWidgetJavaScript.command(command)?.contains("zintro-widget-app-foreground") == true
        )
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

    func testCatalogNamesAndEnvelopeParsing() {
        let expected = [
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
        ]
        XCTAssertEqual(ZintroWidgetEvent.catalogEventNames, expected)
        let legacy: Set<String> = ["ready", "minimize", "maximize", "configForbidden"]
        for name in expected {
            let event = ZintroWidgetEvent(
                type: ZintroWidgetEvent.eventEnvelopeType,
                event: name,
                payload: [:]
            )
            XCTAssertNotNil(event, "failed to parse \(name)")
            XCTAssertEqual(event?.name, name)
            XCTAssertEqual(event?.catalogName, name)
            XCTAssertEqual(event?.eventName, name)
            XCTAssertEqual(event?.isLegacyWidgetEvent, legacy.contains(name))
        }
        XCTAssertNil(ZintroWidgetEvent(type: "zintro-widget-event", event: "unknown"))
        XCTAssertNil(ZintroWidgetEvent(type: "wrong", event: "ready"))
        XCTAssertNil(ZintroWidgetEvent(event: "unknown"))
    }

    func testParsesTypedCatalogPayloadsWithinBounds() {
        let unread = ZintroWidgetEvent(
            event: "unreadChanged",
            payload: [
                "totalUnreadCount": -4,
                "reason": String(repeating: "r", count: 100),
                "conversationId": "c1",
                "conversations": [
                    [
                        "conversationId": "c1",
                        "unreadCount": 3,
                        "latestMessageId": "m1",
                        "latestMessageAt": "2026-12-23T00:00:00Z",
                        "unreadMessageIds": ["m1", "m2"],
                    ],
                    ["conversationId": "c2", "unreadCount": -2],
                ],
            ]
        )
        guard case let .unreadChanged(unreadPayload)? = unread else {
            return XCTFail("expected unreadChanged")
        }
        XCTAssertEqual(unreadPayload.totalUnreadCount, 0)
        XCTAssertEqual(unreadPayload.reason?.count, 60)
        XCTAssertEqual(unreadPayload.conversations.count, 2)
        XCTAssertEqual(unreadPayload.conversations[0].conversationId, "c1")
        XCTAssertEqual(unreadPayload.conversations[0].unreadCount, 3)
        XCTAssertEqual(unreadPayload.conversations[0].unreadMessageIds, ["m1", "m2"])
        XCTAssertEqual(unreadPayload.conversations[1].unreadCount, 0)
        let unreadJson = unread?.payload ?? [:]
        XCTAssertEqual(unreadJson["totalUnreadCount"] as? Int, 0)
        XCTAssertEqual(unreadJson["reason"] as? String, String(repeating: "r", count: 60))
        XCTAssertEqual(unreadJson["conversationId"] as? String, "c1")
        XCTAssertTrue(unreadJson["updatedAt"] is NSNull)
        let conversations = unreadJson["conversations"] as? [[String: Any]]
        XCTAssertEqual(conversations?.count, 2)
        XCTAssertTrue(conversations?[1]["latestMessageId"] is NSNull)

        let message = ZintroWidgetEvent(
            event: "messageReceived",
            payload: [
                "publicId": "w",
                "conversationId": "c1",
                "messageId": "m1",
                "senderType": "agent",
                "createdAt": "now",
                "unreadCount": -1,
                "totalUnreadCount": 2,
                "preview": String(repeating: "p", count: 5000),
                "previewIncluded": true,
            ]
        )
        guard case let .messageReceived(messagePayload)? = message else {
            return XCTFail("expected messageReceived")
        }
        XCTAssertEqual(messagePayload.unreadCount, 0)
        XCTAssertEqual(messagePayload.totalUnreadCount, 2)
        XCTAssertEqual(messagePayload.preview?.count, 4000)
        XCTAssertTrue(messagePayload.previewIncluded)
        XCTAssertEqual(message?.payload["previewIncluded"] as? Bool, true)

        let locales = (0..<60).map { "l\($0)" + String(repeating: "x", count: 40) }
        let config = ZintroWidgetEvent(
            event: "configLoaded",
            payload: [
                "publicId": "w",
                "name": "Support",
                "panel": "home",
                "description": "desc",
                "enabledLocales": [locales[0], 42, locales[1]],
                "unreadTotal": -9,
            ]
        )
        guard case let .configLoaded(configPayload)? = config else {
            return XCTFail("expected configLoaded")
        }
        XCTAssertEqual(configPayload.enabledLocales.count, 2)
        XCTAssertEqual(configPayload.enabledLocales.first?.count, 35)
        XCTAssertEqual(
            configPayload.enabledLocales.last,
            String(locales[1].prefix(35))
        )
        XCTAssertEqual(configPayload.unreadTotal, 0)

        let bounded = ZintroWidgetEvent(
            event: "configLoaded",
            payload: [
                "enabledLocales": Array(locales),
                "description": String(repeating: "d", count: 4001),
            ]
        )
        guard case let .configLoaded(boundedPayload)? = bounded else {
            return XCTFail("expected bounded configLoaded")
        }
        XCTAssertEqual(boundedPayload.enabledLocales.count, 50)
        XCTAssertEqual(boundedPayload.description?.count, 4000)
    }

    func testParsesRemainingCatalogEvents() {
        let visibility = ZintroWidgetEvent(
            event: "visibilityChanged",
            payload: [
                "visible": true,
                "panelVisible": true,
                "minimized": false,
                "documentVisible": true,
                "appForeground": false,
            ]
        )?.payload ?? [:]
        XCTAssertEqual(visibility["visible"] as? Bool, true)
        XCTAssertEqual(visibility["panelVisible"] as? Bool, true)
        XCTAssertEqual(visibility["minimized"] as? Bool, false)
        XCTAssertEqual(visibility["documentVisible"] as? Bool, true)
        XCTAssertEqual(visibility["appForeground"] as? Bool, false)

        let open = ZintroWidgetEvent(
            event: "open",
            payload: ["reason": "notification", "conversationId": "c1"]
        )
        guard case let .open(openPayload)? = open else { return XCTFail("expected open") }
        XCTAssertEqual(openPayload.reason, "notification")
        XCTAssertEqual(openPayload.conversationId, "c1")

        let close = ZintroWidgetEvent(event: "close", payload: ["reason": "cta"])
        guard case let .close(closePayload)? = close else { return XCTFail("expected close") }
        XCTAssertEqual(closePayload.reason, "cta")

        let changed = ZintroWidgetEvent(
            event: "configChanged",
            payload: ["publicId": "w", "source": "admin", "name": "Support", "panel": "home"]
        )
        guard case let .configChanged(changedPayload)? = changed else {
            return XCTFail("expected configChanged")
        }
        XCTAssertEqual(changedPayload.source, "admin")
        XCTAssertEqual(changed?.publicId, "w")

        let typing = ZintroWidgetEvent(
            event: "typingChanged",
            payload: ["typing": true, "conversationId": "c1"]
        )
        guard case let .typingChanged(typingPayload)? = typing else {
            return XCTFail("expected typingChanged")
        }
        XCTAssertTrue(typingPayload.typing)
        XCTAssertEqual(typingPayload.conversationId, "c1")

        let conversation = ZintroWidgetEvent(
            event: "conversationUpdated",
            payload: [
                "conversationId": "c1",
                "status": "resolved",
                "assignedAgent": "agent-1",
                "assignedTo": "agent-1",
                "reason": "done",
                "resolvedAt": "now",
                "archivedAt": "later",
            ]
        )
        guard case let .conversationUpdated(conversationPayload)? = conversation else {
            return XCTFail("expected conversationUpdated")
        }
        XCTAssertEqual(conversationPayload.status, "resolved")
        XCTAssertEqual(conversationPayload.assignedAgent, "agent-1")

        let call = ZintroWidgetEvent(
            event: "call",
            payload: [
                "callId": "call-1",
                "conversationId": "c1",
                "direction": "inbound",
                "phase": "incoming",
                "previousPhase": "ringing",
                "status": "active",
            ]
        )
        guard case let .call(callPayload)? = call else { return XCTFail("expected call") }
        XCTAssertEqual(callPayload.callId, "call-1")
        XCTAssertEqual(callPayload.phase, "incoming")
        XCTAssertEqual(callPayload.previousPhase, "ringing")

        let link = ZintroWidgetEvent(
            event: "externalLink",
            payload: ["url": "https://example.com", "target": "_blank"]
        )
        guard case let .externalLink(linkPayload)? = link else {
            return XCTFail("expected externalLink")
        }
        XCTAssertEqual(linkPayload.url, "https://example.com")
        XCTAssertEqual(linkPayload.target, "_blank")

        let session = ZintroWidgetEvent(
            event: "sessionChanged",
            payload: ["status": "restored", "publicId": "w", "conversationId": "c1"]
        )
        guard case let .sessionChanged(sessionPayload)? = session else {
            return XCTFail("expected sessionChanged")
        }
        XCTAssertEqual(sessionPayload.status, "restored")
        XCTAssertEqual(sessionPayload.publicId, "w")

        let connection = ZintroWidgetEvent(
            event: "connectionStateChanged",
            payload: ["state": "connected"]
        )
        guard case let .connectionStateChanged(connectionPayload)? = connection else {
            return XCTFail("expected connectionStateChanged")
        }
        XCTAssertEqual(connectionPayload.state, "connected")

        let error = ZintroWidgetEvent(
            event: "error",
            payload: [
                "code": "network",
                "message": "offline",
                "scope": "message",
                "retryable": true,
            ]
        )
        guard case let .error(errorPayload)? = error else { return XCTFail("expected error") }
        XCTAssertEqual(errorPayload.code, "network")
        XCTAssertEqual(errorPayload.scope, "message")
        XCTAssertTrue(errorPayload.retryable)

        let permission = ZintroWidgetEvent(event: "pushPermissionChanged")
        guard case let .pushPermissionChanged(permissionPayload)? = permission else {
            return XCTFail("expected pushPermissionChanged")
        }
        XCTAssertEqual(permissionPayload.status, "unsupported")
        XCTAssertEqual(permission?.payload["status"] as? String, "unsupported")

        let token = ZintroWidgetEvent(
            event: "pushTokenChanged",
            payload: [
                "provider": "apns",
                "platform": "ios",
                "registered": true,
                "environment": "sandbox",
            ]
        )
        guard case let .pushTokenChanged(tokenPayload)? = token else {
            return XCTFail("expected pushTokenChanged")
        }
        XCTAssertEqual(tokenPayload.provider, "apns")
        XCTAssertTrue(tokenPayload.registered)
        XCTAssertEqual(tokenPayload.environment, "sandbox")

        let opened = ZintroWidgetEvent(
            event: "notificationOpened",
            payload: ["publicId": "w", "conversationId": "c1", "messageId": "m1"]
        )
        guard case let .notificationOpened(openedPayload)? = opened else {
            return XCTFail("expected notificationOpened")
        }
        XCTAssertEqual(openedPayload.publicId, "w")
        XCTAssertEqual(opened?.publicId, "w")
        XCTAssertEqual(openedPayload.conversationId, "c1")
        XCTAssertEqual(openedPayload.messageId, "m1")
    }

    func testParsesCommandResponsesAndValidatesEnvelope() throws {
        let success = try XCTUnwrap(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "cmd-1",
                "ok": true,
                "result": ["totalUnreadCount": 3],
            ])
        )
        XCTAssertEqual(success.id, "cmd-1")
        XCTAssertTrue(success.ok)
        XCTAssertNil(success.error)
        let result = try XCTUnwrap(success.result as? [String: Any])
        XCTAssertEqual(result["totalUnreadCount"] as? Int, 3)

        let failure = try XCTUnwrap(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "cmd-2",
                "ok": false,
                "error": [
                    "code": "invalid_provider",
                    "message": "provider must be apns or fcm",
                    "retryable": true,
                    "scope": "push",
                ],
            ])
        )
        XCTAssertFalse(failure.ok)
        XCTAssertNil(failure.result)
        XCTAssertEqual(
            failure.error,
            ZintroWidgetCommandError(
                code: "invalid_provider",
                message: "provider must be apns or fcm",
                retryable: true,
                scope: "push"
            )
        )

        let defaults = try XCTUnwrap(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "cmd-3",
                "ok": false,
            ])
        )
        XCTAssertEqual(
            defaults.error,
            ZintroWidgetCommandError(
                code: "widget_error",
                message: "Widget command failed"
            )
        )

        let long = ZintroWidgetCommandError(
            code: String(repeating: "c", count: 100),
            message: String(repeating: "m", count: 600),
            scope: String(repeating: "s", count: 100)
        )
        XCTAssertEqual(long.code.count, 80)
        XCTAssertEqual(long.message.count, 500)
        XCTAssertEqual(long.scope.count, 60)

        XCTAssertNil(
            ZintroWidgetCommandResponse(data: [
                "type": "wrong",
                "id": "cmd",
                "ok": true,
            ])
        )
        XCTAssertNil(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "",
                "ok": true,
            ])
        )
        XCTAssertNil(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": String(repeating: "i", count: 121),
                "ok": true,
            ])
        )
        XCTAssertNil(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "cmd",
            ])
        )
        XCTAssertNil(
            ZintroWidgetCommandResponse(data: [
                "type": "zintro-widget-command-result",
                "id": "cmd",
                "ok": "yes",
            ])
        )
    }

    func testHostCommandCatalogAndSerialization() throws {
        let names = ZintroWidgetHostCommandName.allCases.map(\.rawValue)
        XCTAssertEqual(
            names,
            [
                "getUnread",
                "markRead",
                "openConversation",
                "getState",
                "requestPushPermission",
                "getPushPermission",
                "registerPushToken",
                "unregisterPushToken",
            ]
        )
        for name in ZintroWidgetHostCommandName.allCases {
            let request = ZintroWidgetHostCommand(
                id: String(repeating: "a", count: 150),
                command: name,
                args: ["publicId": "w"]
            )
            XCTAssertEqual(request.id.count, 120)
            XCTAssertEqual(request.payload["type"] as? String, "zintro-widget-command")
            XCTAssertEqual(request.payload["command"] as? String, name.rawValue)
            let script = try XCTUnwrap(ZintroWidgetJavaScript.hostCommand(request))
            XCTAssertTrue(script.hasPrefix("window.__zintroNativeReceive("))
            XCTAssertTrue(script.contains("\"command\":\"\(name.rawValue)\""))
            XCTAssertTrue(script.contains("\"args\":{\"publicId\":\"w\"}"))
        }
        let direct = try XCTUnwrap(
            ZintroWidgetJavaScript.hostCommand(
                id: "cmd",
                command: .markRead,
                args: ["conversationId": "c1"]
            )
        )
        XCTAssertTrue(direct.contains("\"id\":\"cmd\""))
        XCTAssertNil(
            ZintroWidgetJavaScript.hostCommand(
                id: "cmd",
                command: .getState,
                args: ["invalid": Date()]
            )
        )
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

    func testCoversFullEventCatalogAndCommandEnvelopes() {
        for name in ZintroWidgetEvent.catalogEventNames {
            XCTAssertTrue(script.contains("'\(name)': true"), "missing \(name)")
        }
        XCTAssertTrue(script.contains("'zintro-widget-event'"))
        XCTAssertTrue(script.contains("'zintro-widget-command-result'"))
        XCTAssertTrue(script.contains("sanitizePayload"))
        XCTAssertTrue(script.contains("sanitizeValue"))
    }
}
