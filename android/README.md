# zintro-widget (Android)

Native host for the ZinTro support widget. Kotlin, `minSdk 24`, `compileSdk 36`.

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## Install

From Maven Central (`mavenCentral()` in the app repositories):

```kotlin
// app/build.gradle.kts
implementation("space.zintro:zintro-widget:1.0.0")
```

Or include the module from a checkout:

```kotlin
// settings.gradle.kts
include(":zintro-widget")
project(":zintro-widget").projectDir = file("path/to/zintro-sdk/android/zintro-widget")
```

```kotlin
// app/build.gradle.kts
implementation(project(":zintro-widget"))
```

## Usage

Full-screen host (handles edge-to-edge and the IME inset for you):

```kotlin
val configuration = ZintroWidgetConfiguration(
    publicId = "your-widget-id",
    siteOrigin = "https://your-app.example",
    prefill = mapOf("email" to "visitor@example.com"),
    chatLocale = "es",
    keepAliveWhenMinimized = true,
)
startActivity(ZintroWidgetActivity.intent(context, configuration))
```

Embedded view:

```kotlin
val view = ZintroWidgetView(context)
view.onEvent = { event -> /* legacy four + typed catalog events */ }
view.load(configuration)
```

## Events, commands and unread state

`ZintroWidgetEvent` is a sealed class with the original four cases (`Ready`,
`Minimize`, `Maximize`, `ConfigForbidden`) plus typed catalog events (`Open`,
`Close`, `VisibilityChanged`, `ConfigLoaded`, `ConfigChanged`,
`MessageReceived`, `UnreadChanged`, `TypingChanged`, `ConversationUpdated`,
`Call`, `ExternalLink`, `SessionChanged`, `ConnectionStateChanged`, `Error`,
`PushPermissionChanged`, `PushTokenChanged`, `NotificationOpened`). Each event
exposes `payloadMap()` with bounded fields.

```kotlin
view.getUnread { snapshot, error ->
    // snapshot: totalUnreadCount, conversations, updatedAt
}
view.getUnread(publicId = "your-widget-id") { snapshot, error -> }
view.markRead(conversationId = "conversation-id") { snapshot, error -> }
view.openConversation(conversationId = "conversation-id", messageId = null) { result, error -> }
view.getState { state, error ->
    // open, minimized, visible, panelVisible, documentVisible, appForeground,
    // maximized, activePanel, conversationId, unreadCount
}
```

Commands sent before `ready` queue across page reloads. Host command errors
are `ZintroWidgetCommandError` (`code`, `message`, `retryable`, `scope`); use
`ZintroWidgetCommand.HostCommand` and `ZintroWidgetCommandResponse` to send or
parse raw envelopes.

## Keep-alive and push notifications

`keepAliveWhenMinimized = true` or `monitorIncoming = true` hides the view on
minimize without destroying it, preserving the realtime connection while the
app is in the foreground. `destroy()` still releases the WebView.
`view.setAppForeground(boolean)` forwards embedded host background/foreground
changes (the full-screen Activity does this automatically). Background/closed-app
awareness relies on FCM push plus `getUnread()` reconciliation when the app
returns.

The host app owns the Firebase messaging service and notification display. The
SDK provides permission prompts, token registration, and notification routing:

```kotlin
view.requestPushPermission { status -> /* granted, denied, prompt, unsupported */ }
val status = view.getPushPermission()
view.registerPushToken(
    provider = "fcm",
    platform = "android",
    token = fcmToken,
    callback = { device, error -> },
)
view.unregisterPushToken(
    provider = "fcm",
    token = fcmToken,
    callback = { result, error -> },
)

// On notification tap:
view.handleNotificationOpened(payloadJsonObject) { result, error -> }
```

Token registration requires an active widget session plus signed visitor
identity (attached by the widget page when forwarding to the API). Tokens are
encrypted at rest and never logged. Push payloads include `publicId`,
`conversationId`, `messageId`, unread counts, tenant icon metadata and a deep
link; `handleNotificationOpened` opens the panel and exact conversation/message
and emits `NotificationOpened`. On a cold start call `open(...)` / present the
view before handling the tap. See [`PROTOCOL.md`](../PROTOCOL.md) for the full contract
and tenant push credential settings.

If you embed the view, make your activity edge-to-edge and keep
`android:windowSoftInputMode="adjustResize"`:

```kotlin
WindowCompat.setDecorFitsSystemWindows(window, false)
```

Then set `view.applyImeInsets = true` (default) and
`view.applySystemBarInsets = true` when the view owns the whole window.
The WebView receives the IME inset as bottom padding, so the CSS viewport
shrinks with the keyboard and the composer stays above it. Width is never
changed.

By default the view sends the configuration prefill and `open` as soon as the
page reports `ready`; set `view.autoHandshake = false` to drive that
handshake yourself with `view.send(...)`. Commands sent before `ready` queue,
including across page reloads. The view always sends supplied prefill values
even when `hidePrefill = true` (the flag only hides those fields in the panel),
and its WebView zoom support/controls are disabled so pinch and double-tap
cannot scale the widget.

## Defaults

`widgetOrigin` defaults to `https://zintro.space`; `apiOrigin` defaults to
`https://api.zintro.space` for that host (otherwise the widget origin); and
`siteOrigin` defaults to `https://localhost`, which the API allow-lists for
native hosts (Capacitor's Android bridge falls back to the same value).

## Permissions

- `INTERNET`, `RECORD_AUDIO` and `MODIFY_AUDIO_SETTINGS` are declared by the
  library manifest.
- When the widget asks for microphone capture, the SDK requests the Android
  runtime `RECORD_AUDIO` permission once from the host activity and grants or
  denies the WebView request from the user's answer. `ZintroWidgetActivity`
  forwards the result automatically; embedded/custom hosts must forward
  `Activity.onRequestPermissionsResult` to
  `ZintroWidgetView.onRequestPermissionsResult(requestCode, permissions, grantResults)`.
- While microphone capture is active the SDK switches `AudioManager` to
  `MODE_IN_COMMUNICATION` for the platform voice-processing path, then restores
  the previous mode when the view detaches or is destroyed.
- Camera capture is not requested by the widget; only audio is granted.
- Local HTTP widget origins need `android:usesCleartextTraffic="true"` (debug
  only); production uses HTTPS.

## File inputs

`ZintroWidgetActivity` wires the system picker through the modern activity
result API. Embedded hosts can provide `view.onFileChooser` or forward
`onActivityResult`.

## Verify

```sh
JAVA_HOME=/Library/Java/JavaVirtualMachines/jdk-22.jdk/Contents/Home \
  ./gradlew :zintro-widget:testDebugUnitTest
./gradlew :zintro-widget:lintDebug
```

Use JDK 17–22 for the Gradle Kotlin DSL; JDK 27 currently fails script
compilation.
