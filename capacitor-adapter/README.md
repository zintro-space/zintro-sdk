# @zintro/capacitor-widget

Capacitor adapter for the native ZinTro widget SDK.

Documentation: [doc.zintro.space/widget-sdk](https://doc.zintro.space/widget-sdk)

## API

```ts
import { ZintroWidget } from '@zintro/capacitor-widget'

const listener = await ZintroWidget.addListener('widgetEvent', (event) => {
  console.log(event.type, event.publicId)
})

await ZintroWidget.open({
  publicId: 'your-widget-id',
  siteOrigin: 'capacitor://localhost',
  apiOrigin: 'https://api.zintro.space',
  prefill: { email: 'visitor@example.com' },
  pagePath: '/support',
})

await ZintroWidget.send({ type: 'open' })
await ZintroWidget.close()
await listener.remove()
```

`open` presents a native sheet on iOS and a full-screen dialog on Android,
both hosting the same web widget as the browser embed. The native WebView
resizes with the keyboard, so the composer is never covered.

`widgetOrigin` defaults to `https://zintro.space`, `apiOrigin` to
`https://api.zintro.space` for that host (otherwise the widget origin), and
`siteOrigin` to `capacitor://localhost` on iOS / `https://localhost` on Android
(Capacitor's native origins are allow-listed by the API).

## Installing in a Capacitor app

JavaScript package:

```sh
npm install /path/to/zintro-sdk/capacitor-adapter
npx cap sync
```

### iOS

Capacitor 9 resolves iOS plugins with Swift Package Manager or CocoaPods.

- CocoaPods (works with the monorepo paths): in the app `Podfile`, add

  ```ruby
  pod 'ZintroWidgetCore', :path => 'path/to/zintro-sdk/ios'
  pod 'ZintroWidgetKit', :path => 'path/to/zintro-sdk/ios'
  pod 'ZintroWidgetPlugin', :path => 'path/to/zintro-sdk/capacitor-adapter'
  ```

- SPM: when `ZintroWidgetKit` is published, point the plugin dependency at
  its repository URL instead of the local `../ios` path.

### Android

Add both modules to the app project:

```kotlin
// settings.gradle.kts
include(":zintro-widget")
project(":zintro-widget").projectDir = file("path/to/zintro-sdk/android/zintro-widget")
include(":capacitor-widget")
project(":capacitor-widget").projectDir = file("path/to/zintro-sdk/capacitor-adapter/android")
```

`capacitor-widget/android/build.gradle` already depends on
`project(':zintro-widget')` and `project(':capacitor-android')`.

## Web

In a plain browser the plugin falls back to loading `widget.js` and driving
`window.ZinBot`, so the same API works without native code.

## Verify

```sh
npm install
npx tsc --noEmit
xcodebuild -scheme ZintroWidgetPlugin \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build
```
