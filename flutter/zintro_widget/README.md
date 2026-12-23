# zintro_widget (Flutter)

Flutter adapter for the native ZinTro widget SDK (iOS + Android).

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## Usage

```dart
import 'package:zintro_widget/zintro_widget.dart';

final subscription = ZintroWidget.events.listen((event) {
  debugPrint('${event.type} ${event.publicId}');
});

await ZintroWidget.open(
  const ZintroWidgetOptions(
    publicId: 'your-widget-id',
    siteOrigin: 'https://your-app.example',
    prefill: {'email': 'visitor@example.com'},
    pagePath: '/support',
    chatLocale: 'es',
  ),
);

await ZintroWidget.send(const ZintroWidgetCommand.open());
await ZintroWidget.close();
await subscription.cancel();
```

`open` presents a native sheet on iOS and a full-screen dialog on Android.
The widget UI is the shared web bundle, and the native WebView resizes with
the keyboard, so the composer stays above the keypad. Android requires
`minSdk 24`. Calls and voice notes request the shared browser voice-processing
constraints, and the native hosts move the audio session into iOS voice-chat /
Android communication mode while capturing and restore it when the widget
closes. Native WebView zoom is locked to 1x. `hidePrefill: true` only hides
supplied fields; their prefill values are still stored and submitted.

`widgetOrigin` defaults to `https://zintro.space`, `apiOrigin` to
`https://api.zintro.space` for that host (otherwise the widget origin), and
`siteOrigin` to `https://localhost` (allow-listed by the API for native hosts).

## Installing

```yaml
dependencies:
  zintro_widget: ^1.0.0
```

For a local checkout:

```yaml
dependencies:
  zintro_widget:
    path: /path/to/zintro-sdk/flutter/zintro_widget
```

### iOS

The plugin ships a Swift Package Manager manifest and resolves
`ZintroWidgetKit` from `https://github.com/zintro-space/zintro-sdk.git`.
Flutter's Swift Package Manager integration is enabled by default in current
releases, so no extra Podfile setup is needed.

If your app still uses CocoaPods, CocoaPods Trunk is read-only for new pods, so
add the SDK's local podspecs in the app `Podfile`:

```ruby
pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk'
pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk'
```

### Android

The plugin resolves `space.zintro:zintro-widget:1.0.0` from Maven Central
(ensure the app repositories include `mavenCentral()`). No manual module
include is needed.

## Verification status

`flutter test` and `flutter analyze` pass for the Dart API and tests. The
iOS/Android SDKs they wrap are verified separately.

## Verify

```sh
flutter test
flutter analyze
```
