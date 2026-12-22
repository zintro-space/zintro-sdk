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
    };
  }
}

enum ZintroWidgetEventType { ready, minimize, maximize, configForbidden }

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
