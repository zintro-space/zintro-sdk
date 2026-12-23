import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zintro_widget/zintro_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('zintro_widget');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('open sends the configuration map', () async {
    await ZintroWidget.open(
      const ZintroWidgetOptions(
        publicId: 'abc',
        apiOrigin: 'https://api.zintro.space',
        prefill: {'email': 'a@example.com'},
        hidePrefill: true,
        chatLocale: 'es',
        panelCorners: 'flat',
      ),
    );
    expect(calls.single.method, 'open');
    final arguments = calls.single.arguments as Map<Object?, Object?>;
    expect(arguments['publicId'], 'abc');
    expect(arguments['apiOrigin'], 'https://api.zintro.space');
    expect(arguments['hidePrefill'], true);
    expect(arguments['prefill'], {'email': 'a@example.com'});
    expect(arguments['chatLocale'], 'es');
    expect(arguments['panelCorners'], 'flat');
  });

  test('close and send use the same channel', () async {
    await ZintroWidget.close();
    await ZintroWidget.send(const ZintroWidgetCommand.open());
    expect(calls.map((call) => call.method), ['close', 'send']);
    expect((calls.last.arguments as Map<Object?, Object?>)['type'], 'open');
  });

  test('blank public id is rejected before the channel', () {
    expect(
      () => const ZintroWidgetOptions(publicId: '  ').toMap(),
      throwsArgumentError,
    );
  });

  test('prefill command carries optional fields', () {
    final command = const ZintroWidgetCommand.prefill(
      prefill: {'plan': 'pro'},
      themeColor: '#e8427c',
      themeColorEnd: '#7c3aed',
      pagePath: '/pricing',
    ).toMap();
    expect(command['type'], 'prefill');
    expect(command['prefill'], {'plan': 'pro'});
    expect(command['themeColor'], '#e8427c');
    expect(command['pagePath'], '/pricing');
  });

  test('parses native events', () {
    expect(
      ZintroWidgetEvent.fromMap({'type': 'ready'})?.type,
      ZintroWidgetEventType.ready,
    );
    expect(
      ZintroWidgetEvent.fromMap({'type': 'configForbidden', 'publicId': 'abc'})?.publicId,
      'abc',
    );
    expect(ZintroWidgetEvent.fromMap({'type': 'unknown'}), isNull);
  });

  test('options expose keep-alive flags and defaults', () {
    final mapped = const ZintroWidgetOptions(
      publicId: 'abc',
      monitorIncoming: true,
      panelCorners: 'flat',
    ).toMap();
    expect(mapped['monitorIncoming'], true);
    expect(mapped['keepAliveWhenMinimized'], false);
    expect(mapped['panelCorners'], 'flat');
    expect(
      const ZintroWidgetOptions(publicId: 'abc', keepAliveWhenMinimized: true)
          .effectiveKeepAlive,
      isTrue,
    );
    expect(const ZintroWidgetOptions(publicId: 'abc').effectiveKeepAlive, isFalse);
  });

  test('host event catalog and legacy parsing', () {
    expect(ZintroWidgetHostEventNames.all.length, 21);
    expect(ZintroWidgetHostEventNames.isLegacyEvent('ready'), isTrue);
    expect(ZintroWidgetHostEventNames.isLegacyEvent('open'), isFalse);
    expect(ZintroWidgetHostEventNames.isCatalogEvent('notificationOpened'), isTrue);
    expect(ZintroWidgetHostEventNames.isCatalogEvent('missing'), isFalse);

    for (final name in ZintroWidgetHostEventNames.all) {
      final event = ZintroWidgetHostEvent.fromMap({
        'event': name,
        'payload': {'value': 1},
      });
      expect(event?.name, name);
      expect(event?.payload['value'], 1);
      expect(event?.toMap(), {
        'event': name,
        'payload': {'value': 1},
      });
    }

    expect(ZintroWidgetHostEvent.fromMap({'type': 'ready'})?.name, 'ready');
    expect(
      ZintroWidgetHostEvent.fromMap({
        'type': 'configForbidden',
        'publicId': 'w',
      })?.payload,
      {'publicId': 'w'},
    );
    expect(
      ZintroWidgetHostEvent.fromMap({'type': 'maximize', 'expanded': true})?.payload,
      {'expanded': true},
    );
    expect(
      ZintroWidgetHostEvent.fromMap({'type': 'configForbidden'})?.payload,
      isEmpty,
    );
    expect(ZintroWidgetHostEvent.fromMap({'event': 'unknown'}), isNull);
    expect(ZintroWidgetHostEvent.fromMap({'type': 'unknown'}), isNull);
  });

  test('parses typed payload models with fallbacks', () {
    final unread = ZintroWidgetUnreadSnapshot.fromMap({
      'totalUnreadCount': 5,
      'updatedAt': 'now',
      'conversations': [
        {
          'conversationId': 'c1',
          'unreadCount': 2,
          'latestMessageId': 'm1',
          'latestMessageAt': 't',
          'unreadMessageIds': ['m1', 'm2'],
        },
        3,
      ],
    });
    expect(unread.totalUnreadCount, 5);
    expect(unread.updatedAt, 'now');
    expect(unread.conversations.length, 1);
    expect(unread.conversations.single.conversationId, 'c1');
    expect(unread.conversations.single.unreadCount, 2);
    expect(unread.conversations.single.latestMessageId, 'm1');
    expect(unread.conversations.single.unreadMessageIds, ['m1', 'm2']);
    expect(unread.toMap()['conversations'], isA<List<Object?>>());

    final visibility = ZintroWidgetVisibilityPayload.fromMap({
      'visible': true,
      'panelVisible': 'yes',
    });
    expect(visibility.visible, isTrue);
    expect(visibility.panelVisible, isFalse);

    final message = ZintroWidgetMessageReceivedPayload.fromMap({
      'publicId': 'w',
      'unreadCount': 3,
      'previewIncluded': true,
      'preview': 'hi',
    });
    expect(message.publicId, 'w');
    expect(message.unreadCount, 3);
    expect(message.previewIncluded, isTrue);
    expect(message.preview, 'hi');
    expect(message.conversationId, isNull);

    final call = ZintroWidgetCallPayload.fromMap({
      'callId': 'call-1',
      'phase': 'incoming',
      'status': 'active',
    });
    expect(call.callId, 'call-1');
    expect(call.phase, 'incoming');
    expect(ZintroWidgetCallPayload.fromMap({}).phase, '');

    final error = ZintroWidgetErrorPayload.fromMap({
      'code': 'bad',
      'retryable': true,
    });
    expect(error.code, 'bad');
    expect(error.scope, 'widget');
    expect(error.retryable, isTrue);

    expect(ZintroWidgetPushPermissionPayload.fromMap({}).status, 'unsupported');
    expect(
      ZintroWidgetPushPermissionPayload.fromMap({'status': 'granted'}).status,
      'granted',
    );

    final token = ZintroWidgetPushTokenPayload.fromMap({
      'provider': 'apns',
      'registered': true,
    });
    expect(token.provider, 'apns');
    expect(token.registered, isTrue);
    expect(token.platform, isNull);

    final opened = ZintroWidgetNotificationOpenedPayload.fromMap({
      'publicId': 'w',
      'conversationId': 'c1',
    });
    expect(opened.publicId, 'w');
    expect(opened.conversationId, 'c1');
    expect(opened.messageId, isNull);

    expect(
      zintroWidgetEventTypeName(ZintroWidgetEventType.notificationOpened),
      'notificationOpened',
    );
  });

  test('command methods forward arguments and normalize results', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getUnread':
          return {
            'totalUnreadCount': 2,
            'conversations': [],
          };
        case 'requestPushPermission':
          return {'status': 'granted'};
        case 'registerPushToken':
          return {
            'device': {'id': 'dev-1', 'provider': 'apns'},
          };
        case 'unregisterPushToken':
          return {'removed': true, 'extra': 'ignored'};
        default:
          return null;
      }
    });

    final unread = await ZintroWidget.getUnread(publicId: 'abc');
    expect(unread['totalUnreadCount'], 2);
    expect(unread['conversations'], isA<List<Object?>>());

    await ZintroWidget.markRead(conversationId: 'c1');
    await ZintroWidget.openConversation(
      publicId: 'abc',
      conversationId: 'c1',
      messageId: 'm1',
    );
    await ZintroWidget.getState();
    expect(await ZintroWidget.requestPushPermission(), {'status': 'granted'});
    expect(await ZintroWidget.getPushPermission(), isEmpty);

    final registered = await ZintroWidget.registerPushToken(
      provider: 'apns',
      platform: 'ios',
      token: 'tok',
      environment: 'sandbox',
      locale: 'en',
      device: {'model': 'iPhone'},
    );
    expect(
      registered['device'],
      {'id': 'dev-1', 'provider': 'apns'},
    );

    final unregistered = await ZintroWidget.unregisterPushToken(
      provider: 'fcm',
      token: 'tok',
      platform: 'android',
    );
    expect(unregistered['removed'], isTrue);

    await ZintroWidget.handleNotificationOpened({
      'conversationId': 'c1',
      'publicId': 'abc',
    });

    expect(calls.map((call) => call.method).toList(), [
      'getUnread',
      'markRead',
      'openConversation',
      'getState',
      'requestPushPermission',
      'getPushPermission',
      'registerPushToken',
      'unregisterPushToken',
      'handleNotificationOpened',
    ]);

    Map<Object?, Object?> argsOf(String method) {
      final call = calls.firstWhere((call) => call.method == method);
      return call.arguments as Map<Object?, Object?>;
    }

    expect(argsOf('getUnread')['publicId'], 'abc');
    expect(argsOf('markRead')['conversationId'], 'c1');
    expect(argsOf('openConversation'), {
      'publicId': 'abc',
      'conversationId': 'c1',
      'messageId': 'm1',
    });
    expect(argsOf('registerPushToken'), {
      'provider': 'apns',
      'platform': 'ios',
      'token': 'tok',
      'environment': 'sandbox',
      'locale': 'en',
      'device': {'model': 'iPhone'},
    });
    expect(argsOf('unregisterPushToken'), {
      'provider': 'fcm',
      'token': 'tok',
      'platform': 'android',
    });
    expect(argsOf('handleNotificationOpened'), {
      'payload': {'conversationId': 'c1', 'publicId': 'abc'},
      'conversationId': 'c1',
      'publicId': 'abc',
    });
  });

  test('streams legacy and catalog events from the native channel', () async {
    const eventChannel = MethodChannel('zintro_widget/events');
    final eventCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(eventChannel, (call) async {
      eventCalls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(eventChannel, null);
    });

    final legacy = <ZintroWidgetEvent>[];
    final catalog = <ZintroWidgetHostEvent>[];
    final named = <ZintroWidgetHostEvent>[];
    final legacySub = ZintroWidget.events.listen(legacy.add);
    final catalogSub = ZintroWidget.hostEvents.listen(catalog.add);
    final namedSub = ZintroWidget.on('unreadChanged').listen(named.add);
    await Future<void>.delayed(Duration.zero);

    Future<void> emit(Object? message) async {
      final data = const StandardMethodCodec().encodeSuccessEnvelope(message);
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage('zintro_widget/events', data, (_) {});
      await Future<void>.delayed(Duration.zero);
    }

    await emit({'type': 'ready'});
    await emit({
      'event': 'unreadChanged',
      'payload': {'totalUnreadCount': 3},
    });
    await emit({'type': 'configForbidden', 'publicId': 'abc'});
    await emit({'event': 'unknown', 'payload': {}});

    expect(
      legacy.map((event) => event.type).toList(),
      [
        ZintroWidgetEventType.ready,
        ZintroWidgetEventType.configForbidden,
      ],
    );
    expect(legacy.last.publicId, 'abc');
    expect(
      catalog.map((event) => event.name).toList(),
      ['ready', 'unreadChanged', 'configForbidden'],
    );
    expect(catalog[1].payload['totalUnreadCount'], 3);
    expect(catalog[2].payload, {'publicId': 'abc'});
    expect(named.single.name, 'unreadChanged');
    expect(eventCalls.first.method, 'listen');

    await namedSub.cancel();
    await catalogSub.cancel();
    await legacySub.cancel();
  });
}
