# @zintro-space/capacitor-widget

Capacitor adapter for the native ZinTro widget SDK.

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## API

```ts
import { ZintroWidget } from '@zintro-space/capacitor-widget'

const listener = await ZintroWidget.addListener('widgetEvent', (event) => {
  console.log(event.type, event.publicId)
})

// Catalog listeners receive typed payloads; every event is also available by name.
const unreadListener = await ZintroWidget.addListener('unreadChanged', (payload) => {
  console.log(payload.totalUnreadCount, payload.conversations)
})
const messageListener = await ZintroWidget.addListener('messageReceived', (payload) => {
  console.log(payload.conversationId, payload.messageId, payload.preview)
})

await ZintroWidget.open({
  publicId: 'your-widget-id',
  siteOrigin: 'capacitor://localhost',
  apiOrigin: 'https://api.zintro.space',
  prefill: { email: 'visitor@example.com' },
  pagePath: '/support',
  chatLocale: 'es',
  keepAliveWhenMinimized: true,
  monitorIncoming: true,
})

await ZintroWidget.send({ type: 'open' })
const unread = await ZintroWidget.getUnread()
await ZintroWidget.markRead({ conversationId: unread.conversations[0]?.conversationId })
await ZintroWidget.openConversation({ conversationId: 'conversation-id' })
const state = await ZintroWidget.getState()

const permission = await ZintroWidget.getPushPermission()
await ZintroWidget.requestPushPermission()
await ZintroWidget.registerPushToken({
  provider: 'apns',        // or 'fcm' on Android
  platform: 'ios',
  token: apnsToken,
  environment: 'production',
})
await ZintroWidget.unregisterPushToken({ provider: 'apns', token: apnsToken })
await ZintroWidget.handleNotificationOpened(pushPayload)
await ZintroWidget.close()
await listener.remove()
await unreadListener.remove()
await messageListener.remove()
```

`widgetEvent` remains the legacy four-event listener (`ready`, `minimize`,
`maximize`, `configForbidden`). Named listeners cover the full catalog:
`ready`, `open`, `minimize`, `close`, `maximize`, `visibilityChanged`,
`configLoaded`, `configChanged`, `configForbidden`, `messageReceived`,
`unreadChanged`, `typingChanged`, `conversationUpdated`, `call`,
`externalLink`, `sessionChanged`, `connectionStateChanged`, `error`,
`pushPermissionChanged`, `pushTokenChanged`, `notificationOpened`.

Commands (`getUnread`, `markRead`, `openConversation`, `getState`,
`requestPushPermission`, `getPushPermission`, `registerPushToken`,
`unregisterPushToken`) queue until the widget is ready and reject with a typed
command error (`code`, `message`, `retryable`, `scope`). Keep-alive options
(`keepAliveWhenMinimized` / `monitorIncoming`) keep the native WebView hidden
instead of destroyed while minimized; `close()` still releases it.

Push tokens come from the native push plugin (APNs on iOS, FCM on Android):
the host owns the notification delegate/service and calls
`handleNotificationOpened(payload)` when a notification is tapped to open the
panel and exact conversation/message (call `open(...)` first on a cold start;
keep-alive minimized hosts are restored automatically). Named `maximize` events
include `expanded`. Registration requires an active widget session and
signed visitor identity; tokens are encrypted at rest and never logged. See
[`PROTOCOL.md`](../PROTOCOL.md) for payloads, bounds, errors, and tenant shared
vs BYO push credentials.

`open` presents a native sheet on iOS and a full-screen dialog on Android,
both hosting the same web widget as the browser embed. The native WebView
resizes with the keyboard, so the composer is never covered. Microphone
capture requests browser voice-processing constraints and the native hosts
switch to the iOS voice-chat/Android communication audio session while
capturing, restoring the previous audio mode on close.

`widgetOrigin` defaults to `https://zintro.space`, `apiOrigin` to
`https://api.zintro.space` for that host (otherwise the widget origin), and
`siteOrigin` to `capacitor://localhost` on iOS / `https://localhost` on Android
(Capacitor's native origins are allow-listed by the API). `hidePrefill: true`
hides supplied visitor fields in the panel but still forwards `prefill` so the
values are stored and submitted; native WebView zoom is locked to 1x.

## Installing in a Capacitor app

JavaScript package:

```sh
npm install @zintro-space/capacitor-widget
npx cap sync
```

Use the published npm package, not a local checkout path.

### iOS

Capacitor 9 resolves iOS plugins with Swift Package Manager or CocoaPods.
Swift Package Manager is recommended (CocoaPods Trunk is read-only for new
pods).

- SPM: the plugin package resolves `ZintroWidgetKit` from
  `https://github.com/zintro-space/zintro-sdk.git` at version `1.1.0` or
  newer.

- CocoaPods (local podspec paths only): in the app `Podfile`, add

  ```ruby
  pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk'
  pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk'
  pod 'ZintroSpaceCapacitorWidget', :path => 'path/to/zintro-sdk/capacitor-adapter'
  ```

### Upgrading the plugin (iOS SwiftPM)

After upgrading `@zintro-space/capacitor-widget` (for example to `1.1.0`), run
`npx cap sync` **and explicitly resolve Swift packages** before building in
Xcode:

```sh
xcodebuild -resolvePackageDependencies -project ios/App/App.xcodeproj -scheme App
```

In Xcode this is **File → Packages → Resolve Package Versions** (or **Update to
Latest Package Versions**). Confirm `ios/App/App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`
now resolves `zintro-sdk` to the compatible version (for plugin `1.1.0`, at
least `1.1.0`), not an older checkout such as `1.0.9`.

Plugin `1.1.0` passes the new `sdk: "capacitor"` argument to
`ZintroWidgetConfiguration`. If Xcode still compiles against a stale pinned
`zintro-sdk` checkout, it fails with `Extra argument 'sdk' in call` in
`ZintroWidgetPlugin.swift`. Resolve packages as above; if the stale pin
persists, delete `Package.resolved` (or the derived-data package cache) and run
the resolve command again.

### Android

`minSdk` 24. The plugin resolves `space.zintro:zintro-widget:1.0.0` from Maven Central
(`mavenCentral()` in the app repositories). If linking the local plugin source
manually, add the plugin module only:

```kotlin
// settings.gradle.kts
include(":capacitor-widget")
project(":capacitor-widget").projectDir = file("path/to/zintro-sdk/capacitor-adapter/android")
```

## Web

In a plain browser the plugin falls back to loading `widget.js` and driving
`window.ZinBot`, so the same API works without native code.

## Verify

```sh
npm install
npx tsc --noEmit
xcodebuild -scheme ZintroSpaceCapacitorWidget \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build
```
