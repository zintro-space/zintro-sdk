#if canImport(UIKit)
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
}
#endif
