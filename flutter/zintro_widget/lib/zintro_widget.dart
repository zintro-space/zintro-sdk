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
  static Stream<dynamic>? _rawEvents;
  static Stream<ZintroWidgetEvent>? _eventStream;
  static Stream<ZintroWidgetHostEvent>? _hostEventStream;

  static Stream<dynamic> get _nativeEvents =>
      _rawEvents ??= _events.receiveBroadcastStream();

  /// Legacy host-bound widget events (ready, minimize, maximize,
  /// configForbidden). Kept backward compatible.
  static Stream<ZintroWidgetEvent> get events =>
      _eventStream ??= _nativeEvents.where((event) {
        return event is Map;
      }).map((event) {
        final parsed = ZintroWidgetEvent.fromMap(
          Map<String, Object?>.from(event as Map),
        );
        return parsed;
      }).where((event) => event != null).cast<ZintroWidgetEvent>();

  /// Broadcast stream of every catalog event, including the legacy four.
  static Stream<ZintroWidgetHostEvent> get hostEvents =>
      _hostEventStream ??= _nativeEvents.where((event) {
        return event is Map;
      }).map((event) {
        return ZintroWidgetHostEvent.fromMap(
          Map<String, Object?>.from(event as Map),
        );
      }).where((event) => event != null).cast<ZintroWidgetHostEvent>();

  /// Named catalog event stream (for example `ZintroWidget.on('unreadChanged')`).
  static Stream<ZintroWidgetHostEvent> on(String eventName) {
    return hostEvents.where((event) => event.name == eventName);
  }

  /// Presents the widget if it is not already open.
  static Future<void> open(ZintroWidgetOptions options) {
    return _methods.invokeMethod<void>('open', options.toMap());
  }

  /// Dismisses the widget and releases the WebView.
  static Future<void> close() {
    return _methods.invokeMethod<void>('close');
  }

  /// Sends a command to the open widget.
  static Future<void> send(ZintroWidgetCommand command) {
    return _methods.invokeMethod<void>('send', command.toMap());
  }

  /// Authoritative widget-wide and per-conversation unread snapshot.
  static Future<Map<String, Object?>> getUnread({String? publicId}) {
    return _invokeMap('getUnread', {
      if (publicId != null) 'publicId': publicId,
    });
  }

  /// Clears unread for one conversation, or all when omitted.
  static Future<Map<String, Object?>> markRead({String? conversationId}) {
    return _invokeMap('markRead', {
      if (conversationId != null) 'conversationId': conversationId,
    });
  }

  /// Opens an exact conversation (optionally focusing a message).
  static Future<Map<String, Object?>> openConversation({
    String? publicId,
    required String conversationId,
    String? messageId,
  }) {
    return _invokeMap('openConversation', {
      if (publicId != null) 'publicId': publicId,
      'conversationId': conversationId,
      if (messageId != null) 'messageId': messageId,
    });
  }

  /// Current widget presentation/visibility state.
  static Future<Map<String, Object?>> getState() {
    return _invokeMap('getState');
  }

  /// Requests OS notification permission and resolves with `{status}`.
  static Future<Map<String, Object?>> requestPushPermission() {
    return _invokeMap('requestPushPermission');
  }

  /// Current OS notification permission status `{status}`.
  static Future<Map<String, Object?>> getPushPermission() {
    return _invokeMap('getPushPermission');
  }

  /// Registers an APNs/FCM token with the widget session.
  static Future<Map<String, Object?>> registerPushToken({
    required String provider,
    required String platform,
    required String token,
    String? environment,
    String? locale,
    Map<String, Object?>? device,
  }) {
    return _invokeMap('registerPushToken', {
      'provider': provider,
      'platform': platform,
      'token': token,
      if (environment != null) 'environment': environment,
      if (locale != null) 'locale': locale,
      if (device != null) 'device': device,
    });
  }

  /// Removes a previously registered push token.
  static Future<Map<String, Object?>> unregisterPushToken({
    required String provider,
    required String token,
    String? platform,
  }) {
    return _invokeMap('unregisterPushToken', {
      'provider': provider,
      'token': token,
      if (platform != null) 'platform': platform,
    });
  }

  /// Handles a notification tap and opens the requested conversation/message.
  static Future<Map<String, Object?>> handleNotificationOpened(
    Map<String, Object?> payload,
  ) {
    return _invokeMap('handleNotificationOpened', {
      'payload': payload,
      ...payload,
    });
  }

  static Future<Map<String, Object?>> _invokeMap(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    final result = await _methods.invokeMethod<Object?>(
      method,
      arguments ?? const <String, Object?>{},
    );
    return _stringKeyedMap(result);
  }

  static Map<String, Object?> _stringKeyedMap(Object? value) {
    if (value is Map) {
      final result = <String, Object?>{};
      for (final entry in value.entries) {
        final key = entry.key;
        if (key is String) {
          result[key] = _plainValue(entry.value);
        }
      }
      return result;
    }
    return const {};
  }

  static Object? _plainValue(Object? value) {
    if (value is Map) return _stringKeyedMap(value);
    if (value is List) return value.map(_plainValue).toList();
    return value;
  }
}
