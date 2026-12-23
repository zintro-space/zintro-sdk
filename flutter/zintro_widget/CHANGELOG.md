# Changelog

## Unreleased

- Added the full host event catalog as `ZintroWidgetHostEvent` on
  `ZintroWidget.hostEvents` and named `ZintroWidget.on(eventName)` streams,
  keeping the legacy four-event `ZintroWidget.events` stream unchanged.
- Added unread/state and push command methods: `getUnread`, `markRead`,
  `openConversation`, `getState`, `requestPushPermission`,
  `getPushPermission`, `registerPushToken`, `unregisterPushToken`, and
  `handleNotificationOpened`.
- Added `keepAliveWhenMinimized` and `monitorIncoming` options to
  `ZintroWidgetOptions` (keep-alive hides instead of destroying the native
  WebView while minimized).
- Added `getUnread({ publicId })` validation, `unreadMessageIds` in unread
  payloads, `expanded` on maximize events, and automatic restore when a
  keep-alive-minimized controller receives conversation/notification commands.

## 1.0.8

- Preserved supplied `prefill` values when `hidePrefill` is true so hidden
  visitor fields are stored and submitted instead of being dropped.
- Locked native widget WebViews to 1x zoom on iOS and Android.
- Added direct native bridge emit and zoom-lock viewport handling for reliable
  widget close/minimize notices.

## 1.0.7

- Calls and voice notes now use shared microphone constraints for echo
  cancellation, noise suppression, automatic gain control, voice isolation
  where supported, mono 48 kHz capture, plus native iOS voice-chat and Android
  communication audio sessions restored when the widget closes.

## 1.0.6

- Android/Capacitor/Flutter hosts now send status-bar, navigation-bar, and
  keyboard insets through the native bridge so widget headers/footers stay
  clear of system bars and the composer stays above the IME. System bar icons
  stay dark over the light widget chrome.

## 1.0.5

- Added `panelCorners` (`rounded` default or `flat`) to `ZintroWidgetOptions`
  so the native sheet/full-screen presentation matches the widget panel setting.
- Keeps the full-width footer painted through native safe areas.

## 1.0.2

- Moved the iOS plugin to Flutter's Swift Package Manager layout and resolve
  `ZintroWidgetKit` directly from the public `zintro-sdk` Git package, keeping
  the fixed podspec for CocoaPods fallback apps.
- Lowered the Android plugin minimum SDK to 24 to match the native Android SDK
  and migrated the plugin build to Flutter's built-in Kotlin Gradle layout.
- Added optional `chatLocale` to `ZintroWidgetOptions` and exported the public
  models from the package entrypoint.

## 1.0.1

- Initial published release of the native ZinTro widget SDK for Flutter.

## 1.0.0

- Initial release of the native ZinTro widget SDK for Flutter (iOS and Android).
- Hosts the shared `/widget/:publicId` web widget with native keyboard/IME
  handling, sheet/dialog presentation, host bridge events, and media/link
  policy.
- Requires iOS 15+ (`ZintroWidgetKit` 1.0.0) and Android `minSdk 26`
  (`space.zintro:zintro-widget` 1.0.0).
