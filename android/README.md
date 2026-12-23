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
)
startActivity(ZintroWidgetActivity.intent(context, configuration))
```

Embedded view:

```kotlin
val view = ZintroWidgetView(context)
view.onEvent = { event -> /* ready, minimize, maximize, configForbidden */ }
view.load(configuration)
```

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
./gradlew :zintro-widget:testDebugUnitTest
./gradlew :zintro-widget:lintDebug
```
