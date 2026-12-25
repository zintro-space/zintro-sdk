# ZinTro Widget SDK

Native hosts for the ZinTro support widget on iOS and Android, plus adapters for
the frameworks we ship (Capacitor, Flutter, and a plain Swift/Kotlin API for any
other host).

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk).

## Why the UI stays on the web

The widget is a large, fast-moving product surface (chat, attachments, voice
notes, calls, Turnstile, conversation history, tenant theming). Re-implementing
it natively would drift from the web design and double every feature. The SDKs
therefore own everything the web page cannot own by itself:

- the native WebView and its process lifecycle,
- keyboard/IME inset handling (the composer always sits above the keypad),
- presentation (sheet, full screen, minimize/maximize),
- safe-area and rotation handling,
- the host bridge (legacy notices plus the versioned catalog events,
  host commands and command results),
- opt-in keep-alive while minimized (`keepAliveWhenMinimized` /
  `monitorIncoming`),
- unread snapshots, push permission prompts, push-token registration, and
  notification-tap routing,
- external-link and media-capture policy.

The UI is loaded from the same `/widget/:publicId` page as the browser embed, so
the native widget is pixel-identical to the current design by construction.

## Layout

```text
sdk/
  ios/                Swift package: ZintroWidgetCore (pure Swift) + ZintroWidgetKit (UIKit)
  android/            Gradle library: space.zintro.widget
  capacitor-adapter/  Capacitor plugin wrapping the native SDKs
  flutter/            Flutter plugin wrapping the native SDKs
  scripts/            Bridge parity check
```

## Keyboard strategy

The old web-only workaround shrank the iframe from `visualViewport` events.
That is fragile inside WKWebView/Android WebView because the viewport signal
arrives late and differs per platform. The native SDKs instead resize the
WebView itself:

- **iOS**: the WKWebView's bottom is constrained to `keyboardLayoutGuide.top`.
  The CSS viewport shrinks with the keyboard, so `100dvh`, `env(safe-area-*)`
  and the composer all reflow in the same frame. `contentInsetAdjustmentBehavior`
  is `.never` so WebKit does not add a second keyboard inset.
- **Android**: the WebView receives the IME inset (`WindowInsetsCompat.Type.ime`)
  as bottom padding while the activity is edge-to-edge, with an inset-animation
  callback so the resize follows the keyboard animation. No width, left or
  right value is ever touched.

## Host bridge

See [PROTOCOL.md](PROTOCOL.md). The page keeps its legacy `postMessage` contract for the four original notices
(`ready`, `minimize`, `maximize`, `config-forbidden`) and adds a versioned
`zintro-widget-event` envelope for the full host event catalog
(`ready`, `open`, `minimize`, `close`, `maximize`, `visibilityChanged`,
`configLoaded`, `configChanged`, `configForbidden`, `messageReceived`,
`unreadChanged`, `typingChanged`, `conversationUpdated`, `call`,
`externalLink`, `sessionChanged`, `connectionStateChanged`, `error`,
`pushPermissionChanged`, `pushTokenChanged`, `notificationOpened`). Host
commands (`getUnread`, `markRead`, `openConversation`, `getState`,
`requestPushPermission`, `getPushPermission`, `registerPushToken`,
`unregisterPushToken`) travel in `zintro-widget-command` envelopes and return
one `zintro-widget-command-result`.

The SDK injects a small document-start shim that forwards allow-listed
host-bound messages to native with payload bounds and sanitization, and
delivers host commands back as a `MessageEvent` whose `source` is
`window.parent` and whose `origin` is the `origin` query value the SDK
supplied. The origin check is not weakened. Legacy `widgetEvent` listeners
still receive only the original four events.

`keepAliveWhenMinimized` (or `monitorIncoming`, which implies it) hides but
retains the WebView while minimized so a foreground app keeps its realtime
socket; explicit `close`/`destroy` still tears the WebView down. Hosts own the
native push delegate (APNs/FCM): register tokens with
`registerPushToken(provider:platform:token:environment:locale:device:)` after a
widget session and signed visitor identity exist, request OS permission through
the SDK, and pass notification tap payloads to
`handleNotificationOpened(payload)` to open the panel and exact
conversation/message, emit `notificationOpened`, and focus `messageId`. On a
cold start call `open(...)` before `handleNotificationOpened(payload)`.
`openConversation` opens the panel and restores keep-alive-hidden hosts;
keep-alive Capacitor/Flutter commands also restore hidden hosts automatically.
`getUnread(publicId?)` rejects a mismatched widget id. Background/closed-app
awareness relies on push plus `getUnread()` reconciliation on foreground
(message-ID deduplicated). See [PROTOCOL.md](PROTOCOL.md) for payloads, bounds,
error shapes and credentials.

One small web change is required and is already in `zintro-front/src/views/WidgetView.vue`:
a native host is a top-level WKWebView/Android WebView, so `window.parent === window`.
The page now treats itself as embedded when the SDK's document-start shim set
`window.__zintroNativeBridgeInstalled`, which lets `postToHost` emit
`ready`/`minimize`/`maximize`/`config-forbidden` while keeping `onHostMessage`'s
`source`/`origin` checks intact. `zintro-front/tests/widgetBootstrap.test.ts`
covers this marker.

## Defaults

| Option         | Default                                                                                                           | Notes                                                                                                            |
| -------------- | ----------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `widgetOrigin` | `https://zintro.space`                                                                                            | http(s) origin, no path                                                                                          |
| `apiOrigin`    | `https://api.zintro.space` when the widget host is `zintro.space`/`www.zintro.space`, otherwise the widget origin | Always sent as `api_origin` (mirrors `widget.js`)                                                                |
| `siteOrigin`   | `https://localhost`                                                                                               | Sent as `origin`; the API allow-lists the native loopback origins. Capacitor iOS passes `capacitor://localhost`. |
| `chatLocale`   | unset                                                                                                             | Optional BCP-47 chat language (e.g. `es`, `fr-CA`) sent as `chat_locale` for CIYL; the widget falls back to tenant defaults. |
| `panelCorners` | `rounded`                                                                                                         | Top panel shape from widget settings: `rounded` matches the SDK sheet; `flat` presents edge-to-edge without rounded top corners. |
| `keepAliveWhenMinimized` | `false`                                                                                                  | Hide the WebView on minimize without destroying it, preserving the realtime connection while the app is foreground. |
| `monitorIncoming` | `false`                                                                                                         | Implies `keepAliveWhenMinimized` so incoming replies keep updating the hidden widget. |

## Zoom, prefill and close behavior

- Native WebViews are locked to 1x: iOS disables `WKWebView.pageZoom` and
  `UIScrollView` magnification/pinch/double-tap, and Android disables WebView
  zoom support/controls. The document-start shim also enforces
  `user-scalable=no`, `maximum-scale=1` and `touch-action: pan-x pan-y` inside
  the SDK WebView; browser embeds keep pinch zoom for accessibility.
- `hidePrefill` only adds `hide_prefill=1` to the widget URL. The iOS,
  Android and Capacitor-web hosts always send the supplied `prefill` values on
  `ready`, so hidden identity fields are stored and submitted with the
  conversation instead of being discarded.
- The shared shim exposes `window.__zintroNativeEmit(data)` so allow-listed
  host notices — including close/minimize — go straight to native without
  relying on a self-posted `MessageEvent`; it still accepts self-posted
  messages for backward compatibility and enforces the same allow-lists and
  size bounds for catalog events.

## Microphone quality

Calls and voice notes request the browser's voice-processing constraints through
a shared helper: echo cancellation, noise suppression, automatic gain control,
voice isolation where the engine reports support, mono channel count and a
48 kHz ideal sample rate. Unsupported constraints are omitted so capture never
fails on older browsers.

Native hosts add the platform audio session while the widget captures the
microphone: iOS switches `AVAudioSession` to `.playAndRecord` with `.voiceChat`
mode, speaker/Bluetooth HFP routing, 48 kHz and a 5 ms preferred I/O buffer;
Android switches `AudioManager` to `MODE_IN_COMMUNICATION`. Both restore the
host's previous mode/category when the widget tears down. Voice isolation
availability still depends on the OS/browser and routing hardware.

## Support matrix

| Host                  | iOS     | Android | Notes                    |
| --------------------- | ------- | ------- | ------------------------ |
| Swift / UIKit         | yes     | -       | `ZintroWidgetKit`        |
| Kotlin / Android View | -       | yes     | `space.zintro.widget`    |
| Capacitor             | plugin  | plugin  | thin adapter             |
| Flutter               | plugin  | plugin  | thin adapter             |
| React Native          | planned | planned | use the native view APIs |

## Verification

| Part                 | Check                                                           | Status                               |
| -------------------- | --------------------------------------------------------------- | ------------------------------------ |
| iOS core             | `swift test` (34 tests)                                         | passing                              |
| iOS UIKit            | `xcodebuild -scheme ZintroSDK-Package test` (simulator)         | 19 kit tests passing                 |
| Android              | `./gradlew :zintro-widget:testDebugUnitTest` (40 tests)         | passing                              |
| Android lint         | `./gradlew :zintro-widget:lintDebug`                            | passing                              |
| Bridge parity        | `node scripts/check-bridge-parity.mjs`                          | matching                             |
| Capacitor TS         | `npx tsc --noEmit`                                              | passing                              |
| Capacitor iOS        | `xcodebuild -scheme ZintroSpaceCapacitorWidget` against Capacitor 9.2.0 | builds                               |
| Capacitor Android    | host app `cap sync` + `./gradlew assembleDebug`                 | passing                              |
| Flutter              | `flutter test` + `flutter analyze`                              | passing                              |
| Flutter iOS/Android  | host app builds via Swift Package Manager and Gradle             | passing                              |
| Real device keyboard | iOS simulator + Android emulator                                | not run here; see checklist below    |

### Device test checklist

1. Open the widget with a public id that allows that native origin, confirm
   `ready` fires, prefill/open runs and the chat panel matches the web embed.
   With `hidePrefill: true` and supplied name/email/id, confirm those fields are
   hidden but still stored and sent with the conversation. Tap the header
   close X and confirm the native panel dismisses. Pinch/double-tap the panel
   and confirm the scale stays at 1x.
2. Focus the composer on iOS (hardware/software keyboard) and Android
   (`adb shell input text` / IME switch): the keypad must not cover the
   composer, header is not pushed off-screen, and width does not change.
   `adb shell dumpsys window | grep mImeInsets` or the IME inset logs confirm
   the bottom inset; on iOS use Safari Web Inspector (DEBUG builds set
   `isInspectable`, iOS 16.4+) to check `100dvh`/`env(safe-area-inset-bottom)`.
3. Drag the sheet down on iOS and dismiss via minimize: with keep-alive the
   next `open` must present cleanly and an active call/share keeps running; on
   Android dismiss/reopen and rotate without leaks (`adb shell dumpsys activity`
   / LeakCanary). With keep-alive off, dismissal must end any active call/share
   before teardown.
4. Tap an external link, a `target=_blank` link and a `mailto:` link: each
   leaves the WebView via the system browser/handler.
5. Request a voice note (microphone) and, if `allowCamera`/camera is touched,
   confirm the app does not abort; file chooser, attachments and Turnstile work.
   On a call or voice note confirm echo/noise processing behaves as expected,
   and after closing the widget confirm the previous host audio route/mode is
   restored.
6. Reload the page from the host: commands sent during reload queue until the
   new document reports `ready`.

## License

The SDK packages in this directory are MIT-licensed and intended for public
distribution. See [LICENSE](LICENSE).

## Releasing

From the main repository (or from this SDK repository with
`npm run d:sdk`):

```sh
npm run d:sdk -- --dry-run   # show the plan without changing or publishing
npm run d:sdk                # commit/tag/push zintro-sdk, then publish all packages
```

Targets publish in dependency order: iOS Swift Package Manager (Git tag; no
registry push), Android Maven Central AAR, Capacitor npm package, Flutter
pub.dev package. Use `--only ios,android,npm,flutter` to publish a subset,
`--version x.y.z` to bump the version in `VERSION` and every manifest, and
`--skip-git` when the tag is already pushed.

When `--version` is omitted, if the current `VERSION` tag already exists the
release auto-advances to the next available version (for example
`1.0.2` ... `1.0.9` -> `1.1.0`). An explicit `--version` is never changed.

CocoaPods Trunk became read-only for new pods on December 2, 2026
(https://blog.cocoapods.org/CocoaPods-Specs-Repo/). Public iOS distribution uses
Swift Package Manager at the pushed Git tag; the podspecs remain in this
repository for local `Podfile` installs and custom Specs repos only.

Environment for Maven Central: `MAVEN_CENTRAL_USERNAME`,
`MAVEN_CENTRAL_PASSWORD`, `MAVEN_SIGNING_KEY`, `MAVEN_SIGNING_PASSWORD`
(optionally `MAVEN_RELEASE_URL`).

Local credentials can be saved in a gitignored `.env.release` at the repository
root or inside `zintro-sdk/` (set `chmod 600`; existing shell environment wins):

```sh
MAVEN_CENTRAL_USERNAME=...
MAVEN_CENTRAL_PASSWORD=...
MAVEN_SIGNING_KEY="-----BEGIN PGP PRIVATE KEY BLOCK-----
...
-----END PGP PRIVATE KEY BLOCK-----"
MAVEN_SIGNING_PASSWORD='passphrase'
```

`MAVEN_SIGNING_KEY` accepts real newlines or escaped `\n` sequences. Never
commit this file; `MAVEN_CENTRAL_PASSWORD` is the Central Portal user token
password, not your Sonatype login password, and differs from the GPG
passphrase.

Android publishing is fully automated: Gradle uploads to the OSSRH
compatibility staging API, then `release.mjs` transfers the staging repository
to the Central Portal and triggers the Portal publish API. Maven Central
propagation takes about 15 minutes; monitor it at
https://central.sonatype.com/publishing/deployments.

Account setup links:

- GitHub public repo: https://github.com/organizations/zintro-space/repositories/new (org `zintro-space`)
- npm account/token: https://www.npmjs.com/settings/~/tokens and org
  `@zintro-space` https://www.npmjs.com/org/create
- Maven Central (namespace `space.zintro`): https://central.sonatype.com/ and
  https://central.sonatype.com/publishing/namespaces ; GPG key:
  https://central.sonatype.org/publish/requirements/gpg/
- pub.dev verified publisher: https://pub.dev/publishers and
  https://dart.dev/tools/pub/publishing

## Security posture

- The native bridge only forwards an allow-list of widget message types and
  only scalar, non-secret fields.
- Native payloads are accepted only when the current page is the widget origin
  (scheme, host and port) on the UI thread.
- External links open in the system browser; only widget/API hosts stay in the
  WebView.
- Microphone access is granted only to the widget origin on iOS; camera capture
  is denied unless the host opts in. Android grants audio only when the host
  app already holds `RECORD_AUDIO`, and declares `MODIFY_AUDIO_SETTINGS` for
  voice-capture audio routing.
- No credentials, prefill values or chat content are logged.
- CIYL translation happens in the shared web widget; native hosts only pass the
  optional `chatLocale` preference and inherit the same language picker,
  translation bubbles, disclosures and rating controls.
