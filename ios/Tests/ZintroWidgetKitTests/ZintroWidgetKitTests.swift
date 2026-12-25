#if canImport(UIKit)
import AVFoundation
import WebKit
import XCTest
@testable import ZintroWidgetKit

@MainActor
final class ZintroWidgetWebViewTests: XCTestCase {
    private func makeView(
        configuration: ZintroWidgetConfiguration
    ) -> ZintroWidgetWebView {
        let view = ZintroWidgetWebView(configuration: configuration)
        view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        view.layoutIfNeeded()
        return view
    }

    func testBottomIsPinnedToKeyboardLayoutGuide() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        let keyboardPinned = view.constraints.contains { constraint in
            (constraint.secondItem as AnyObject?) === view.keyboardLayoutGuide
                && constraint.secondAttribute == .top
                && constraint.firstAttribute == .bottom
        }
        XCTAssertTrue(keyboardPinned, "webview must follow keyboardLayoutGuide.top")
    }

    func testFooterUsesFullHeightBelowKeyboardGuide() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        if #available(iOS 17.0, *) {
            XCTAssertFalse(view.keyboardLayoutGuide.usesBottomSafeArea)
        }
        XCTAssertEqual(view.webView.backgroundColor, .white)
    }

    func testPanelCornersSwitchPresentationStyle() throws {
        let rounded = ZintroWidgetViewController(
            configuration: try ZintroWidgetConfiguration(publicId: "abc")
        )
        XCTAssertEqual(rounded.modalPresentationStyle, .pageSheet)
        let flat = ZintroWidgetViewController(
            configuration: try ZintroWidgetConfiguration(publicId: "abc", panelCorners: .flat)
        )
        XCTAssertEqual(flat.modalPresentationStyle, .fullScreen)
    }

    func testKeyboardDoesNotAddASecondContentInset() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        XCTAssertEqual(view.webView.scrollView.contentInsetAdjustmentBehavior, .never)
        XCTAssertEqual(view.webView.scrollView.keyboardDismissMode, .interactive)
    }

    func testZoomIsLockedToDefaultScale() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        XCTAssertEqual(view.webView.pageZoom, 1)
        XCTAssertEqual(view.webView.scrollView.minimumZoomScale, 1)
        XCTAssertEqual(view.webView.scrollView.maximumZoomScale, 1)
        XCTAssertFalse(view.webView.scrollView.bouncesZoom)
        XCTAssertFalse(
            view.webView.scrollView.pinchGestureRecognizer?.isEnabled ?? false
        )
        XCTAssertTrue(view.webView.scrollView.delegate === view)
        XCTAssertNil(view.viewForZooming(in: view.webView.scrollView))
    }

    func testInstallsDocumentStartBridgeScript() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        let scripts = view.webView.configuration.userContentController.userScripts
        XCTAssertTrue(
            scripts.contains { $0.source.contains("__zintroNativeBridgeInstalled") }
        )
        XCTAssertTrue(
            scripts.allSatisfy { $0.injectionTime == .atDocumentStart }
        )
    }

    func testLoadsWidgetUrlWithDefaultOrigins() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let url = try XCTUnwrap(ZintroWidgetURL.make(configuration))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "https")
        XCTAssertEqual(components.host, "zintro.space")
        XCTAssertEqual(components.path, "/widget/abc")
        let query = try XCTUnwrap(components.queryItems)
        XCTAssertEqual(query.first { $0.name == "origin" }?.value, "https://localhost")
        XCTAssertEqual(query.first { $0.name == "api_origin" }?.value, "https://api.zintro.space")
        XCTAssertEqual(query.first { $0.name == "hide_prefill" }?.value, "0")
    }

    func testCameraCaptureIsDeniedByDefault() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        XCTAssertFalse(view.allowCamera)
    }

    func testTearDownIsIdempotent() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = makeView(configuration: configuration)
        view.tearDown()
        view.tearDown()
        XCTAssertNil(view.webView.navigationDelegate)
        XCTAssertNil(view.webView.uiDelegate)
    }

    func testControllerWiresCloseAndDismissCallbacks() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let controller = ZintroWidgetViewController(configuration: configuration)
        var closed = false
        var dismissed = false
        controller.onClose = { closed = true }
        controller.onDismiss = { dismissed = true }
        controller.close()
        XCTAssertTrue(closed)
        XCTAssertFalse(dismissed, "programmatic close is not an interactive dismissal")
    }
    func testHidePrefillStillSendsPrefillValues() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            hidePrefill: true,
            prefill: [
                "id": "acct-1",
                "name": "Ada",
                "email": "ada@example.com",
            ]
        )
        let controller = ZintroWidgetViewController(configuration: configuration)
        let command = try XCTUnwrap(controller.handshakePrefillCommand())
        XCTAssertEqual(
            command,
            .prefill(
                prefill: [
                    "id": "acct-1",
                    "name": "Ada",
                    "email": "ada@example.com",
                ],
                themeColor: nil,
                themeColorEnd: nil,
                pagePath: nil
            )
        )
        XCTAssertEqual(
            command.payload["prefill"] as? [String: String],
            ["id": "acct-1", "name": "Ada", "email": "ada@example.com"]
        )
    }

    func testHandshakePrefillIncludesPagePathAndThemeWithoutPrefill() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            pagePath: "/support",
            themeColor: "#e8427c",
            themeColorEnd: "#7c3aed"
        )
        let controller = ZintroWidgetViewController(configuration: configuration)
        let command = try XCTUnwrap(controller.handshakePrefillCommand())
        XCTAssertEqual(
            command,
            .prefill(
                prefill: [:],
                themeColor: "#e8427c",
                themeColorEnd: "#7c3aed",
                pagePath: "/support"
            )
        )
        let empty = ZintroWidgetViewController(
            configuration: try ZintroWidgetConfiguration(publicId: "abc")
        )
        XCTAssertNil(empty.handshakePrefillCommand())
    }

    func testControllerMinimizeDismissesAndForwardsEvent() throws {
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let controller = ZintroWidgetViewController(configuration: configuration)
        var closed = false
        var events: [ZintroWidgetEvent] = []
        controller.onClose = { closed = true }
        controller.onEvent = { events.append($0) }

        controller.handle(.minimize)

        XCTAssertTrue(closed)
        XCTAssertEqual(events, [.minimize])
    }

    func testMinimizeHidesForKeepAliveAndRestoreShowsWidget() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            keepAliveWhenMinimized: true
        )
        let controller = ZintroWidgetViewController(configuration: configuration)
        var closed = false
        var events: [ZintroWidgetEvent] = []
        controller.onClose = { closed = true }
        controller.onEvent = { events.append($0) }

        controller.handle(.minimize)

        XCTAssertTrue(controller.isMinimizedForKeepAlive)
        XCTAssertTrue(controller.widgetView.isHidden)
        XCTAssertFalse(closed)
        XCTAssertEqual(events.count, 1)
        if case .minimize = events[0] {
        } else {
            XCTFail("expected minimize event")
        }

        controller.restore()

        XCTAssertFalse(controller.isMinimizedForKeepAlive)
        XCTAssertFalse(controller.widgetView.isHidden)
    }

    func testMonitorIncomingTurnsOnKeepAlive() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            monitorIncoming: true
        )
        XCTAssertTrue(configuration.effectiveKeepAlive)
        let controller = ZintroWidgetViewController(configuration: configuration)
        var closed = false
        controller.onClose = { closed = true }

        controller.handle(.minimize)

        XCTAssertTrue(controller.isMinimizedForKeepAlive)
        XCTAssertTrue(controller.widgetView.isHidden)
        XCTAssertFalse(closed)
    }

    func testCloseClearsKeepAliveAndTearsDown() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            keepAliveWhenMinimized: true
        )
        let controller = ZintroWidgetViewController(configuration: configuration)
        var closed = false
        var dismissed = false
        controller.onClose = { closed = true }
        controller.onDismiss = { dismissed = true }
        controller.handle(.minimize)
        XCTAssertTrue(controller.isMinimizedForKeepAlive)

        controller.close()

        XCTAssertFalse(controller.isMinimizedForKeepAlive)
        XCTAssertTrue(closed)
        XCTAssertFalse(dismissed)
    }

    func testSwipeDismissWithKeepAliveBehavesLikeMinimize() throws {
        let configuration = try ZintroWidgetConfiguration(
            publicId: "abc",
            keepAliveWhenMinimized: true
        )
        let controller = ZintroWidgetViewController(configuration: configuration)
        var events: [ZintroWidgetEvent] = []
        var dismissed = false
        controller.onEvent = { events.append($0) }
        controller.onDismiss = { dismissed = true }
        let presentation = UIPresentationController(
            presentedViewController: UIViewController(),
            presenting: nil
        )

        controller.presentationControllerWillDismiss(presentation)

        XCTAssertTrue(controller.isMinimizedForKeepAlive)
        XCTAssertTrue(controller.widgetView.isHidden)
        XCTAssertEqual(events, [.minimize])
        XCTAssertFalse(dismissed)

        controller.presentationControllerDidDismiss(presentation)
        XCTAssertFalse(dismissed)
        XCTAssertTrue(controller.isMinimizedForKeepAlive)

        controller.restore()
        XCTAssertFalse(controller.isMinimizedForKeepAlive)
        XCTAssertFalse(controller.widgetView.isHidden)
    }

    func testPushPermissionStatusMapping() {
        XCTAssertEqual(ZintroWidgetViewController.pushPermissionStatus(.authorized), "granted")
        XCTAssertEqual(ZintroWidgetViewController.pushPermissionStatus(.provisional), "granted")
        XCTAssertEqual(ZintroWidgetViewController.pushPermissionStatus(.ephemeral), "granted")
        XCTAssertEqual(ZintroWidgetViewController.pushPermissionStatus(.denied), "denied")
        XCTAssertEqual(ZintroWidgetViewController.pushPermissionStatus(.notDetermined), "prompt")
    }

    func testPushTokenAndConversationArgumentsAreValidated() throws {
        let controller = ZintroWidgetViewController(
            configuration: try ZintroWidgetConfiguration(publicId: "abc")
        )
        var errors: [ZintroWidgetCommandError] = []
        controller.registerPushToken(provider: "web", platform: "ios", token: "t") { data, error in
            XCTAssertNil(data)
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.registerPushToken(provider: "apns", platform: "web", token: "t") { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.registerPushToken(provider: "apns", platform: "ios", token: "   ") { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.unregisterPushToken(provider: "web", token: "t") { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.unregisterPushToken(provider: "apns", token: "   ") { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.openConversation(conversationId: "   ") { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }
        controller.handleNotificationOpened(payload: [:]) { _, error in
            errors.append(error as! ZintroWidgetCommandError)
        }

        XCTAssertEqual(
            errors.map(\.code),
            [
                "invalid_provider",
                "invalid_platform",
                "invalid_token",
                "invalid_provider",
                "invalid_token",
                "invalid_arguments",
                "invalid_arguments",
            ]
        )
    }

    func testPendingHostCommandsFailWhenWidgetIsDestroyed() throws {
        let controller = ZintroWidgetViewController(
            configuration: try ZintroWidgetConfiguration(publicId: "abc")
        )
        let unread = expectation(description: "getUnread")
        let opened = expectation(description: "notificationOpened")
        let registered = expectation(description: "registerPushToken")
        var destroyedCodes: [String] = []

        controller.getUnread { data, error in
            XCTAssertNil(data)
            destroyedCodes.append((error as? ZintroWidgetCommandError)?.code ?? "missing")
            unread.fulfill()
        }
        controller.handleNotificationOpened(payload: [
            "data": [
                "conversation_id": "c1",
                "public_id": "abc",
                "message_id": "m1",
            ]
        ]) { data, error in
            XCTAssertNil(data)
            destroyedCodes.append((error as? ZintroWidgetCommandError)?.code ?? "missing")
            opened.fulfill()
        }
        controller.registerPushToken(
            provider: " APNS ",
            platform: " iOS ",
            token: " token-1 ",
            environment: "sandbox"
        ) { data, error in
            XCTAssertNil(data)
            destroyedCodes.append((error as? ZintroWidgetCommandError)?.code ?? "missing")
            registered.fulfill()
        }

        controller.destroy(animated: false)

        wait(for: [unread, opened, registered], timeout: 2)
        XCTAssertEqual(destroyedCodes, ["destroyed", "destroyed", "destroyed"])
    }
}

@MainActor
private final class FakeAudioSession: ZintroWidgetAudioSessionControlling {
    var category: AVAudioSession.Category = .ambient
    var mode: AVAudioSession.Mode = .default
    var categoryOptions: AVAudioSession.CategoryOptions = [.mixWithOthers]
    var preferredSampleRate: Double = 44_100
    var preferredIOBufferDuration: TimeInterval = 0.02
    var categoryFailures = false
    var activeCalls: [(Bool, AVAudioSession.SetActiveOptions)] = []

    var savedCategory = AVAudioSession.Category.ambient
    var savedMode = AVAudioSession.Mode.default
    var savedOptions: AVAudioSession.CategoryOptions = [.mixWithOthers]

    func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    ) throws {
        if categoryFailures {
            throw NSError(domain: "test", code: 1)
        }
        self.category = category
        self.mode = mode
        categoryOptions = options
    }

    func setPreferredSampleRate(_ sampleRate: Double) throws {
        preferredSampleRate = sampleRate
    }

    func setPreferredIOBufferDuration(_ duration: TimeInterval) throws {
        preferredIOBufferDuration = duration
    }

    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws {
        activeCalls.append((active, options))
    }
}

@MainActor
final class ZintroWidgetAudioSessionTests: XCTestCase {
    func testActivatesVoiceChatProcessingAndRestoresHostSession() {
        let fake = FakeAudioSession()
        let session = ZintroWidgetAudioSession(session: fake)

        session.activateForVoiceCapture()

        XCTAssertEqual(fake.category, .playAndRecord)
        XCTAssertEqual(fake.mode, .voiceChat)
        XCTAssertTrue(fake.categoryOptions.contains(.defaultToSpeaker))
        XCTAssertTrue(fake.categoryOptions.contains(.allowBluetoothHFP))
        XCTAssertEqual(fake.preferredSampleRate, 48_000)
        XCTAssertEqual(fake.preferredIOBufferDuration, 0.005, accuracy: 0.0001)
        XCTAssertEqual(fake.activeCalls.count, 1)
        XCTAssertTrue(fake.activeCalls.first?.0 == true)

        session.restore()

        XCTAssertEqual(fake.category, .ambient)
        XCTAssertEqual(fake.mode, .default)
        XCTAssertEqual(fake.categoryOptions, [.mixWithOthers])
        XCTAssertEqual(fake.preferredSampleRate, 44_100)
        XCTAssertEqual(fake.preferredIOBufferDuration, 0.02, accuracy: 0.0001)
        XCTAssertEqual(fake.activeCalls.count, 2)
        XCTAssertFalse(fake.activeCalls.last?.0 ?? true)
        XCTAssertTrue(fake.activeCalls.last?.1.contains(.notifyOthersOnDeactivation) ?? false)
    }

    func testRepeatedCaptureRequestsKeepOriginalSessionState() {
        let fake = FakeAudioSession()
        let session = ZintroWidgetAudioSession(session: fake)

        session.activateForVoiceCapture()
        session.activateForVoiceCapture()
        session.restore()

        XCTAssertEqual(fake.category, .ambient)
        XCTAssertEqual(fake.mode, .default)
        XCTAssertEqual(fake.categoryOptions, [.mixWithOthers])
        XCTAssertEqual(fake.preferredSampleRate, 44_100)
        XCTAssertEqual(fake.preferredIOBufferDuration, 0.02, accuracy: 0.0001)
    }

    func testRejectedCategoryLeavesSessionUndisrupted() {
        let fake = FakeAudioSession()
        fake.categoryFailures = true
        let session = ZintroWidgetAudioSession(session: fake)

        session.activateForVoiceCapture()
        session.restore()

        XCTAssertEqual(fake.category, .ambient)
        XCTAssertTrue(fake.activeCalls.isEmpty)
    }

    func testRestoreWithoutActivationIsNoOp() {
        let fake = FakeAudioSession()
        let session = ZintroWidgetAudioSession(session: fake)

        session.restore()

        XCTAssertTrue(fake.activeCalls.isEmpty)
        XCTAssertEqual(fake.category, .ambient)
    }

    func testWebViewTearDownRestoresAudioSession() throws {
        let fake = FakeAudioSession()
        let session = ZintroWidgetAudioSession(session: fake)
        let configuration = try ZintroWidgetConfiguration(publicId: "abc")
        let view = ZintroWidgetWebView(
            configuration: configuration,
            audioSession: session
        )

        session.activateForVoiceCapture()
        view.tearDown()

        XCTAssertEqual(fake.category, .ambient)
        XCTAssertEqual(fake.mode, .default)
        XCTAssertEqual(fake.activeCalls.last?.0, false)
    }

    func testCaptureRequestsMicrophoneOnlyForAudioKinds() {
        XCTAssertFalse(ZintroWidgetWebView.captureRequestsMicrophone(.camera))
        XCTAssertTrue(ZintroWidgetWebView.captureRequestsMicrophone(.microphone))
        XCTAssertTrue(ZintroWidgetWebView.captureRequestsMicrophone(.cameraAndMicrophone))
    }
}
#endif
