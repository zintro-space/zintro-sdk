# Changelog

## Unreleased

- Add optional `chatLocale` to `ZintroWidgetOptions` so hosts can pass the
  visitor's preferred CIYL chat language (`chat_locale`) to the shared widget.
- Export the public models from the package entrypoint so consumers and tests
  can reference `ZintroWidgetOptions`, `ZintroWidgetCommand` and events.

## 1.0.0

- Initial release of the native ZinTro widget SDK for Flutter (iOS and Android).
- Hosts the shared `/widget/:publicId` web widget with native keyboard/IME
  handling, sheet/dialog presentation, host bridge events, and media/link
  policy.
- Requires iOS 15+ (`ZintroWidgetKit` 1.0.0) and Android `minSdk 26`
  (`space.zintro:zintro-widget` 1.0.0).
