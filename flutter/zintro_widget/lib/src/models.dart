/// Dart models for the ZinTro widget bridge.
///
/// The widget UI itself is the shared web bundle hosted by the native SDK; this
/// package only carries configuration, commands and events.
library;

/// Values the native widget host needs.
class ZintroWidgetOptions {
  const ZintroWidgetOptions({
    required this.publicId,
    this.widgetOrigin,
    this.apiOrigin,
    this.siteOrigin,
    this.hidePrefill = false,
    this.prefill = const {},
    this.pagePath,
    this.themeColor,
    this.themeColorEnd,
    this.chatLocale,
    this.panelCorners,
    this.keepAliveWhenMinimized = false,
    this.monitorIncoming = false,
  });

  final String publicId;
  final String? widgetOrigin;
  final String? apiOrigin;
  final String? siteOrigin;
  final bool hidePrefill;
  final Map<String, String> prefill;
  final String? pagePath;
  final String? themeColor;
  final String? themeColorEnd;
  final String? chatLocale;
  final String? panelCorners;
  final bool keepAliveWhenMinimized;
  final bool monitorIncoming;

  /// Effective keep-alive behavior: enabled by either opt-in flag.
  bool get effectiveKeepAlive => keepAliveWhenMinimized || monitorIncoming;

  Map<String, Object?> toMap() {
    if (publicId.trim().isEmpty) {
      throw ArgumentError.value(publicId, 'publicId', 'must not be blank');
    }
    return {
      'publicId': publicId.trim(),
      if (widgetOrigin != null) 'widgetOrigin': widgetOrigin,
      if (apiOrigin != null) 'apiOrigin': apiOrigin,
      if (siteOrigin != null) 'siteOrigin': siteOrigin,
      'hidePrefill': hidePrefill,
      'prefill': prefill,
      if (pagePath != null) 'pagePath': pagePath,
      if (themeColor != null) 'themeColor': themeColor,
      if (themeColorEnd != null) 'themeColorEnd': themeColorEnd,
      if (chatLocale != null) 'chatLocale': chatLocale,
      if (panelCorners != null) 'panelCorners': panelCorners,
      'keepAliveWhenMinimized': keepAliveWhenMinimized,
      'monitorIncoming': monitorIncoming,
    };
  }
}

/// All catalog event names accepted by the widget host.
class ZintroWidgetHostEventNames {
  static const List<String> all = [
    'ready',
    'open',
    'minimize',
    'close',
    'maximize',
    'visibilityChanged',
    'configLoaded',
    'configChanged',
    'configForbidden',
    'messageReceived',
    'unreadChanged',
    'typingChanged',
    'conversationUpdated',
    'call',
    'externalLink',
    'sessionChanged',
    'connectionStateChanged',
    'error',
    'pushPermissionChanged',
    'pushTokenChanged',
    'notificationOpened',
  ];

  static const List<String> legacy = [
    'ready',
    'minimize',
    'maximize',
    'configForbidden',
  ];

  static bool isCatalogEvent(String name) => all.contains(name);
  static bool isLegacyEvent(String name) => legacy.contains(name);
}

enum ZintroWidgetEventType {
  ready,
  open,
  minimize,
  close,
  maximize,
  visibilityChanged,
  configLoaded,
  configChanged,
  configForbidden,
  messageReceived,
  unreadChanged,
  typingChanged,
  conversationUpdated,
  call,
  externalLink,
  sessionChanged,
  connectionStateChanged,
  error,
  pushPermissionChanged,
  pushTokenChanged,
  notificationOpened,
}

String _eventTypeName(ZintroWidgetEventType type) {
  final name = type.name;
  return name;
}

class ZintroWidgetEvent {
  const ZintroWidgetEvent(this.type, {this.publicId});

  final ZintroWidgetEventType type;
  final String? publicId;

  static ZintroWidgetEvent? fromMap(Map<String, Object?> map) {
    final publicId = map['publicId'] is String ? map['publicId']! as String : null;
    switch (map['type']) {
      case 'ready':
        return const ZintroWidgetEvent(ZintroWidgetEventType.ready);
      case 'minimize':
        return const ZintroWidgetEvent(ZintroWidgetEventType.minimize);
      case 'maximize':
        return const ZintroWidgetEvent(ZintroWidgetEventType.maximize);
      case 'configForbidden':
        return ZintroWidgetEvent(
          ZintroWidgetEventType.configForbidden,
          publicId: publicId,
        );
      default:
        return null;
    }
  }

  @override
  String toString() => 'ZintroWidgetEvent($type, publicId: $publicId)';
}

Map<String, Object?> _asStringKeyedMap(Object? value) {
  if (value is Map) {
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is String) {
        result[key] = _asPlainValue(entry.value);
      }
    }
    return result;
  }
  return const {};
}

Object? _asPlainValue(Object? value) {
  if (value is Map) {
    return _asStringKeyedMap(value);
  }
  if (value is List) {
    return value.map(_asPlainValue).toList();
  }
  return value;
}

/// Canonical host event: `{name, payload}` for every catalog event, including
/// the legacy four (`ready`, `minimize`, `maximize`, `configForbidden`).
class ZintroWidgetHostEvent {
  const ZintroWidgetHostEvent(this.name, [this.payload = const {}]);

  final String name;
  final Map<String, Object?> payload;

  static ZintroWidgetHostEvent? fromMap(Map<String, Object?> map) {
    final eventName = map['event'];
    if (eventName is String) {
      if (!ZintroWidgetHostEventNames.isCatalogEvent(eventName)) return null;
      return ZintroWidgetHostEvent(
        eventName,
        _asStringKeyedMap(map['payload']),
      );
    }
    final legacy = ZintroWidgetEvent.fromMap(map);
    if (legacy == null) return null;
    switch (legacy.type) {
      case ZintroWidgetEventType.ready:
        return const ZintroWidgetHostEvent('ready');
      case ZintroWidgetEventType.minimize:
        return const ZintroWidgetHostEvent('minimize');
      case ZintroWidgetEventType.maximize:
        final expanded = map['expanded'];
        return ZintroWidgetHostEvent(
          'maximize',
          expanded is bool ? {'expanded': expanded} : const {},
        );
      case ZintroWidgetEventType.configForbidden:
        return ZintroWidgetHostEvent(
          'configForbidden',
          legacy.publicId == null ? const {} : {'publicId': legacy.publicId},
        );
      default:
        return null;
    }
  }

  Map<String, Object?> toMap() => {
        'event': name,
        'payload': payload,
      };

  @override
  String toString() => 'ZintroWidgetHostEvent($name, $payload)';
}

// MARK: - Typed catalog payload models

class ZintroWidgetUnreadConversation {
  const ZintroWidgetUnreadConversation({
    this.conversationId,
    this.unreadCount = 0,
    this.latestMessageId,
    this.latestMessageAt,
    this.unreadMessageIds = const [],
  });

  final String? conversationId;
  final int unreadCount;
  final String? latestMessageId;
  final String? latestMessageAt;
  final List<String> unreadMessageIds;

  factory ZintroWidgetUnreadConversation.fromMap(Map<String, Object?> map) {
    final rawIds = map['unreadMessageIds'];
    final ids = <String>[];
    if (rawIds is List) {
      for (final raw in rawIds) {
        if (raw is String && raw.isNotEmpty && ids.length < 100) {
          ids.add(raw);
        }
      }
    }
    return ZintroWidgetUnreadConversation(
      conversationId: map['conversationId'] is String ? map['conversationId']! as String : null,
      unreadCount: map['unreadCount'] is num ? (map['unreadCount']! as num).toInt() : 0,
      latestMessageId: map['latestMessageId'] is String ? map['latestMessageId']! as String : null,
      latestMessageAt: map['latestMessageAt'] is String ? map['latestMessageAt']! as String : null,
      unreadMessageIds: ids,
    );
  }

  Map<String, Object?> toMap() => {
        'conversationId': conversationId,
        'unreadCount': unreadCount,
        'latestMessageId': latestMessageId,
        'latestMessageAt': latestMessageAt,
        'unreadMessageIds': unreadMessageIds,
      };
}

class ZintroWidgetUnreadSnapshot {
  const ZintroWidgetUnreadSnapshot({
    this.totalUnreadCount = 0,
    this.conversations = const [],
    this.updatedAt,
  });

  final int totalUnreadCount;
  final List<ZintroWidgetUnreadConversation> conversations;
  final String? updatedAt;

  factory ZintroWidgetUnreadSnapshot.fromMap(Map<String, Object?> map) {
    final rawConversations = map['conversations'];
    final conversations = <ZintroWidgetUnreadConversation>[];
    if (rawConversations is List) {
      for (final raw in rawConversations) {
        if (raw is Map) {
          conversations.add(
            ZintroWidgetUnreadConversation.fromMap(_asStringKeyedMap(raw)),
          );
        }
      }
    }
    return ZintroWidgetUnreadSnapshot(
      totalUnreadCount: map['totalUnreadCount'] is num
          ? (map['totalUnreadCount']! as num).toInt()
          : 0,
      conversations: conversations,
      updatedAt: map['updatedAt'] is String ? map['updatedAt']! as String : null,
    );
  }

  Map<String, Object?> toMap() => {
        'totalUnreadCount': totalUnreadCount,
        'conversations': conversations.map((entry) => entry.toMap()).toList(),
        'updatedAt': updatedAt,
      };
}

class ZintroWidgetVisibilityPayload {
  const ZintroWidgetVisibilityPayload({
    this.visible = false,
    this.panelVisible = false,
    this.minimized = false,
    this.documentVisible = false,
    this.appForeground = false,
  });

  final bool visible;
  final bool panelVisible;
  final bool minimized;
  final bool documentVisible;
  final bool appForeground;

  factory ZintroWidgetVisibilityPayload.fromMap(Map<String, Object?> map) {
    bool readBool(String key) => map[key] is bool ? map[key]! as bool : false;
    return ZintroWidgetVisibilityPayload(
      visible: readBool('visible'),
      panelVisible: readBool('panelVisible'),
      minimized: readBool('minimized'),
      documentVisible: readBool('documentVisible'),
      appForeground: readBool('appForeground'),
    );
  }
}

class ZintroWidgetMessageReceivedPayload {
  const ZintroWidgetMessageReceivedPayload({
    this.publicId,
    this.conversationId,
    this.messageId,
    this.senderType,
    this.createdAt,
    this.unreadCount = 0,
    this.totalUnreadCount = 0,
    this.preview,
    this.previewIncluded = false,
  });

  final String? publicId;
  final String? conversationId;
  final String? messageId;
  final String? senderType;
  final String? createdAt;
  final int unreadCount;
  final int totalUnreadCount;
  final String? preview;
  final bool previewIncluded;

  factory ZintroWidgetMessageReceivedPayload.fromMap(Map<String, Object?> map) {
    String? readString(String key) => map[key] is String ? map[key]! as String : null;
    int readInt(String key) => map[key] is num ? (map[key]! as num).toInt() : 0;
    return ZintroWidgetMessageReceivedPayload(
      publicId: readString('publicId'),
      conversationId: readString('conversationId'),
      messageId: readString('messageId'),
      senderType: readString('senderType'),
      createdAt: readString('createdAt'),
      unreadCount: readInt('unreadCount'),
      totalUnreadCount: readInt('totalUnreadCount'),
      preview: readString('preview'),
      previewIncluded: map['previewIncluded'] is bool && map['previewIncluded']! as bool,
    );
  }
}

class ZintroWidgetCallPayload {
  const ZintroWidgetCallPayload({
    this.callId,
    this.conversationId,
    this.direction,
    this.phase = '',
    this.reason,
    this.previousPhase,
    this.status,
  });

  final String? callId;
  final String? conversationId;
  final String? direction;
  final String phase;
  final String? reason;
  final String? previousPhase;
  final String? status;

  factory ZintroWidgetCallPayload.fromMap(Map<String, Object?> map) {
    String? readString(String key) => map[key] is String ? map[key]! as String : null;
    return ZintroWidgetCallPayload(
      callId: readString('callId'),
      conversationId: readString('conversationId'),
      direction: readString('direction'),
      phase: readString('phase') ?? '',
      reason: readString('reason'),
      previousPhase: readString('previousPhase'),
      status: readString('status'),
    );
  }
}

class ZintroWidgetErrorPayload {
  const ZintroWidgetErrorPayload({
    this.code = '',
    this.message = '',
    this.scope = 'widget',
    this.retryable = false,
  });

  final String code;
  final String message;
  final String scope;
  final bool retryable;

  factory ZintroWidgetErrorPayload.fromMap(Map<String, Object?> map) {
    return ZintroWidgetErrorPayload(
      code: map['code'] is String ? map['code']! as String : '',
      message: map['message'] is String ? map['message']! as String : '',
      scope: map['scope'] is String ? map['scope']! as String : 'widget',
      retryable: map['retryable'] is bool && map['retryable']! as bool,
    );
  }
}

class ZintroWidgetPushPermissionPayload {
  const ZintroWidgetPushPermissionPayload(this.status);

  final String status;

  factory ZintroWidgetPushPermissionPayload.fromMap(Map<String, Object?> map) {
    return ZintroWidgetPushPermissionPayload(
      map['status'] is String ? map['status']! as String : 'unsupported',
    );
  }
}

class ZintroWidgetPushTokenPayload {
  const ZintroWidgetPushTokenPayload({
    this.provider,
    this.platform,
    this.registered = false,
    this.environment,
  });

  final String? provider;
  final String? platform;
  final bool registered;
  final String? environment;

  factory ZintroWidgetPushTokenPayload.fromMap(Map<String, Object?> map) {
    String? readString(String key) => map[key] is String ? map[key]! as String : null;
    return ZintroWidgetPushTokenPayload(
      provider: readString('provider'),
      platform: readString('platform'),
      registered: map['registered'] is bool && map['registered']! as bool,
      environment: readString('environment'),
    );
  }
}

class ZintroWidgetNotificationOpenedPayload {
  const ZintroWidgetNotificationOpenedPayload({
    this.publicId,
    this.conversationId,
    this.messageId,
  });

  final String? publicId;
  final String? conversationId;
  final String? messageId;

  factory ZintroWidgetNotificationOpenedPayload.fromMap(Map<String, Object?> map) {
    String? readString(String key) => map[key] is String ? map[key]! as String : null;
    return ZintroWidgetNotificationOpenedPayload(
      publicId: readString('publicId'),
      conversationId: readString('conversationId'),
      messageId: readString('messageId'),
    );
  }
}

/// A command sent to the already-open widget.
class ZintroWidgetCommand {
  const ZintroWidgetCommand.open()
      : type = 'open',
        prefill = const {},
        themeColor = null,
        themeColorEnd = null,
        pagePath = null;

  const ZintroWidgetCommand.prefill({
    this.prefill = const {},
    this.themeColor,
    this.themeColorEnd,
    this.pagePath,
  }) : type = 'prefill';

  final String type;
  final Map<String, String> prefill;
  final String? themeColor;
  final String? themeColorEnd;
  final String? pagePath;

  Map<String, Object?> toMap() => {
        'type': type,
        if (type == 'prefill') 'prefill': prefill,
        if (themeColor != null) 'themeColor': themeColor,
        if (themeColorEnd != null) 'themeColorEnd': themeColorEnd,
        if (pagePath != null) 'pagePath': pagePath,
      };
}

/// Helper used by tests/consumers that inspect an event's catalog name.
String zintroWidgetEventTypeName(ZintroWidgetEventType type) => _eventTypeName(type);
