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
  ),
);

await ZintroWidget.send(const ZintroWidgetCommand.open());
await ZintroWidget.close();
await subscription.cancel();
```

`open` presents a native sheet on iOS and a full-screen dialog on Android.
The widget UI is the shared web bundle, and the native WebView resizes with
the keyboard, so the composer stays above the keypad.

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

CocoaPods Trunk is read-only for new pods, so add the SDK's local podspecs in
the app `Podfile`:

```ruby
pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk'
pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk'
```

### Android

The plugin resolves `space.zintro:zintro-widget:1.0.0` from Maven Central
(ensure the app repositories include `mavenCentral()`). No manual module
include is needed.

## Verification status

The Dart API and native glue are written, but Flutter is not installed in this
repository's build environment, so `flutter analyze` / `flutter test` have not
been run here. The iOS/Android SDKs they wrap are verified separately.

## Verify

```sh
flutter test
flutter analyze
```
