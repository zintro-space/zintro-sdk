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
}
