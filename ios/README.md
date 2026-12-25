# ZintroWidgetKit (iOS)

Native host for the ZinTro support widget. Swift 5.9+, iOS 15+.

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## Install

Swift Package Manager:

```swift
.package(url: "https://github.com/zintro-space/zintro-sdk.git", from: "1.1.0")
// or a local checkout:
// .package(path: "path/to/zintro-sdk")
```

```swift
import ZintroWidgetKit
```

CocoaPods (local podspecs only; Trunk is read-only for new pods):
`pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk'` and
`pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk'`.

## Upgrading across Swift initializer changes

When an upgrade adds new initializer arguments (for example the `sdk:`
argument added in `1.1.0`), resolve Swift packages explicitly before building
so Xcode does not keep compiling against an older pinned checkout:

```sh
xcodebuild -resolvePackageDependencies -project ios/App/App.xcodeproj -scheme App
```

Or use **File → Packages → Resolve Package Versions** in Xcode. Confirm
`Package.resolved` points to the new `zintro-sdk` version; if the old pin
persists, delete `Package.resolved` and resolve again. A missing-argument or
`Extra argument` compiler error after upgrading usually means the resolved
package graph is stale.

## Usage

```swift
let configuration = try ZintroWidgetConfiguration(
    publicId: "your-widget-id",
    siteOrigin: "https://your-app.example",
    prefill: ["email": "visitor@example.com", "name": "Ada"],
    pagePath: "/support",
    chatLocale: "es"
)

let controller = ZintroWidgetPresenter.present(
    from: viewController,
    configuration: configuration,
    style: .sheet
) { event in
    switch event {
    case .ready: break
    case .minimize: break
    case .maximize: break
    case .configForbidden(let publicId): break
    default: break // open, close, unreadChanged, messageReceived, pushTokenChanged, ...
    }
}
```

Present it yourself if you need custom detents:

```swift
let controller = ZintroWidgetViewController(configuration: configuration)
controller.onEvent = { event in /* ... */ }
present(controller, animated: true)
```

## Events, commands and unread state

`onEvent` receives the original four cases (`ready`, `minimize`, `maximize`,
`configForbidden`) plus every catalog event decoded into typed payloads:
`open`, `close`, `visibilityChanged`, `configLoaded`, `configChanged`,
`messageReceived`, `unreadChanged`, `typingChanged`, `conversationUpdated`,
`call`, `externalLink`, `sessionChanged`, `connectionStateChanged`, `error`,
`pushPermissionChanged`, `pushTokenChanged`, and `notificationOpened`.
Payloads are bounded and sanitized across the bridge.

```swift
controller.getUnread { snapshot, error in
    // snapshot: totalUnreadCount, conversations, updatedAt
}
controller.getUnread(publicId: "your-widget-id") { snapshot, error in }
controller.markRead(conversationId: "conversation-id") { snapshot, error in }
controller.openConversation(conversationId: "conversation-id", messageId: nil) { result, error in }
controller.getState { state, error in
    // state: open, minimized, visible, panelVisible, documentVisible,
    //        appForeground, maximized, activePanel, conversationId, unreadCount
}
```

Commands sent before `ready` queue across page reloads; pending commands fail
when the controller is destroyed. Errors carry `code`, `message`, `retryable`,
and `scope`. Hosts can also send raw envelopes with
`ZintroWidgetHostCommand`/`ZintroWidgetCommandResponse`.

## Keep-alive and push notifications

Set `keepAliveWhenMinimized: true` or `monitorIncoming: true` on
`ZintroWidgetConfiguration` to hide instead of destroying the WebView while
minimized, keeping the realtime socket alive while the app is in the foreground.
`close()`/`destroy()` still release the WebView. App background/foreground
transitions update `visibilityChanged.appForeground`. Background/closed-app
awareness relies on APNs/FCM push plus `getUnread()` reconciliation when the
app returns.

The host app owns the APNs delegate and notification presentation. The SDK
provides the rest:

```swift
controller.requestPushPermission { status, error in }
controller.getPushPermission { status, error in }
controller.registerPushToken(
    provider: "apns",
    platform: "ios",
    token: deviceTokenHex,
    environment: "production",
    completion: { device, error in }
)
controller.unregisterPushToken(provider: "apns", token: deviceTokenHex) { result, error in }

// In your UNUserNotificationCenterDelegate when a notification is tapped:
controller.handleNotificationOpened(payload: response.notification.request.content.userInfo)
```

Token registration requires an active widget session plus signed visitor
identity (the widget page attaches the identity and signature when forwarding
to the API). Tokens are encrypted at rest and never logged. The host's push
payload includes `publicId`, `conversationId`, `messageId`, unread counts and a
deep link plus tenant icon metadata; `handleNotificationOpened` opens the
panel and exact conversation/message and emits `notificationOpened`. On a cold
start call `open(...)` / present the controller before handling the tap. See [`PROTOCOL.md`](../PROTOCOL.md) for the full
contract and tenant push credential settings.

## What the SDK handles

- WKWebView lifecycle and the widget page URL.
- Keyboard-safe layout: the WebView is pinned to `keyboardLayoutGuide.top`
  (iOS 15+), so the CSS viewport shrinks with the keyboard and the composer
  stays visible. `contentInsetAdjustmentBehavior` stays `.never`.
- Sheet presentation with the panel's 26pt corner radius, medium/large detents,
  and minimize/maximize messages.
- Host bridge: legacy four notices plus versioned catalog events, allow-lists
  and payload bounds; direct native emit and self-post fallback; `hidePrefill`
  hides supplied fields without dropping their prefill values.
- Unread snapshot/read commands, keep-alive (`keepAliveWhenMinimized` /
  `monitorIncoming`), push permission/token commands, and notification-tap
  routing (`handleNotificationOpened`).
- Zoom locked to 1x (`pageZoom`, scroll-view magnification, pinch and
  double-tap gestures disabled).
- External links open in the system browser; widget/API hosts stay in the
  WebView; nested frames such as Turnstile are never blocked.
- Microphone capture is granted only to the widget origin. Mic capture switches
  `AVAudioSession` to `.playAndRecord`/`.voiceChat` with speaker/Bluetooth HFP
  routing, 48 kHz and a 5 ms preferred I/O buffer, then restores the host's
  previous session configuration on teardown.

## Defaults

`widgetOrigin` defaults to `https://zintro.space`; `apiOrigin` defaults to
`https://api.zintro.space` for that host (otherwise the widget origin); and
`siteOrigin` defaults to `https://localhost`, which the API allow-lists for
native hosts. Pass `apiOrigin`/`siteOrigin` only for custom deployments.

## Info.plist

Add `NSMicrophoneUsageDescription` if you use voice notes or calls. The SDK
resolves the app's system microphone authorization through AVFoundation before
granting WebKit capture, so iOS prompts once and remembers the choice in
Settings instead of re-prompting every session. Camera capture is denied unless
the host opts in with `allowCamera = true` and ships
`NSCameraUsageDescription`.

Local HTTP widget origins need an App Transport Security exception in the host
app; production uses HTTPS.

## Verify

```sh
swift test                                          # core tests, run on macOS
xcodebuild test -scheme ZintroWidgetKit-Package \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'  # core + kit tests
```
