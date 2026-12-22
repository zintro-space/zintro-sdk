import 'package:flutter/services.dart';

import 'src/models.dart';

export 'src/models.dart';

/// Native ZinTro support widget.
///
/// On iOS the widget is presented as a sheet; on Android as a full-screen
/// dialog. Both use the native SDK, so the keyboard never covers the composer
/// and the UI stays the shared web design.
class ZintroWidget {
  ZintroWidget._();

  static const MethodChannel _methods = MethodChannel('zintro_widget');
  static const EventChannel _events = EventChannel('zintro_widget/events');
  static Stream<ZintroWidgetEvent>? _eventStream;

  /// Host-bound widget events (ready, minimize, maximize, configForbidden).
  static Stream<ZintroWidgetEvent> get events =>
      _eventStream ??= _events.receiveBroadcastStream().where((event) {
        return event is Map;
      }).map((event) {
        final parsed = ZintroWidgetEvent.fromMap(
          Map<String, Object?>.from(event as Map),
        );
        return parsed;
      }).where((event) => event != null).cast<ZintroWidgetEvent>();

  /// Presents the widget if it is not already open.
  static Future<void> open(ZintroWidgetOptions options) {
    return _methods.invokeMethod<void>('open', options.toMap());
  }

  /// Dismisses the widget.
  static Future<void> close() {
    return _methods.invokeMethod<void>('close');
  }

  /// Sends a command to the open widget.
  static Future<void> send(ZintroWidgetCommand command) {
    return _methods.invokeMethod<void>('send', command.toMap());
  }
}
