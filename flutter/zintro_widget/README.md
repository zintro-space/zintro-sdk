# zintro_widget (Flutter)

Flutter adapter for the native ZinTro widget SDK (iOS + Android).

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## Usage

```dart
import 'package:zintro_widget/zintro_widget.dart';

final subscription = ZintroWidget.events.listen((event) {
  debugPrint('${event.type} ${event.publicId}');
});

// Typed catalog events: every event name (ready, open, messageReceived,
// unreadChanged, pushTokenChanged, notificationOpened, ...) is also available
// from the hostEvents stream or the named on() stream.
final unreadSubscription = ZintroWidget.on('unreadChanged').listen((event) {
  debugPrint('${event.payload['totalUnreadCount']}');
});

await ZintroWidget.open(
  const ZintroWidgetOptions(
    publicId: 'your-widget-id',
    siteOrigin: 'https://your-app.example',
    prefill: {'email': 'visitor@example.com'},
    pagePath: '/support',
    chatLocale: 'es',
    keepAliveWhenMinimized: true,
    monitorIncoming: true,
  ),
);

await ZintroWidget.send(const ZintroWidgetCommand.open());
final unread = await ZintroWidget.getUnread();
await ZintroWidget.markRead(conversationId: 'conversation-id');
await ZintroWidget.openConversation(conversationId: 'conversation-id');
final state = await ZintroWidget.getState();

final permission = await ZintroWidget.getPushPermission();
await ZintroWidget.requestPushPermission();
await ZintroWidget.registerPushToken(
  provider: 'fcm',
  platform: 'android',
  token: fcmToken,
);
await ZintroWidget.unregisterPushToken(provider: 'fcm', token: fcmToken);
await ZintroWidget.handleNotificationOpened(pushPayload);
await ZintroWidget.close();
await subscription.cancel();
await unreadSubscription.cancel();
```

`ZintroWidget.events` preserves the legacy four-event stream (`ready`,
`minimize`, `maximize`, `configForbidden`). `ZintroWidget.hostEvents` exposes
the full catalog (`ready`, `open`, `minimize`, `close`, `maximize`,
`visibilityChanged`, `configLoaded`, `configChanged`, `configForbidden`,
`messageReceived`, `unreadChanged`, `typingChanged`, `conversationUpdated`,
`call`, `externalLink`, `sessionChanged`, `connectionStateChanged`, `error`,
`pushPermissionChanged`, `pushTokenChanged`, `notificationOpened`) as
`ZintroWidgetHostEvent(name, payload)`, and `ZintroWidget.on(name)` filters it.

`keepAliveWhenMinimized` and `monitorIncoming` hide instead of destroying the
native WebView on minimize so the realtime connection stays alive while the
app is foreground; `close()` still releases it. Host apps own the native push
delegate/service and notification display, pass the APNs/FCM token to
`registerPushToken`, and call `handleNotificationOpened(payload)` from the
notification tap handler (call `open(...)` first on a cold start; keep-alive
minimized hosts are restored automatically). Named `maximize` events include
`expanded`. Registration requires an active widget session and
signed visitor identity; tokens are encrypted at rest and never logged. See
[`PROTOCOL.md`](../../PROTOCOL.md) for payload schemas, errors, and shared/BYO
push credentials.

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
