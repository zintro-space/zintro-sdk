# ZintroWidgetKit (iOS)

Native host for the ZinTro support widget. Swift 5.9+, iOS 15+.

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## Install

Swift Package Manager:

```swift
.package(url: "https://github.com/zintro-space/zintro-sdk.git", from: "1.0.0")
// or a local checkout:
// .package(path: "path/to/zintro-sdk")
```

```swift
import ZintroWidgetKit
```

CocoaPods (local podspecs only; Trunk is read-only for new pods):
`pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk'` and
`pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk'`.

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
    }
}
```

Present it yourself if you need custom detents:

```swift
let controller = ZintroWidgetViewController(configuration: configuration)
controller.onEvent = { event in /* ... */ }
present(controller, animated: true)
```

## What the SDK handles

- WKWebView lifecycle and the widget page URL.
- Keyboard-safe layout: the WebView is pinned to `keyboardLayoutGuide.top`
  (iOS 15+), so the CSS viewport shrinks with the keyboard and the composer
  stays visible. `contentInsetAdjustmentBehavior` stays `.never`.
- Sheet presentation with the panel's 26pt corner radius, medium/large detents,
  and minimize/maximize messages.
- Host bridge (ready/open/prefill/minimize/maximize/config-forbidden) with
  direct native emit and self-post fallback; `hidePrefill` hides supplied
  fields without dropping their prefill values.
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
swift test                                          # core, runs on macOS
xcodebuild test -scheme ZintroSDK-Package \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'  # core + kit tests
```
