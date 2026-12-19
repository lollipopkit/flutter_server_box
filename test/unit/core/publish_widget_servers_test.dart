import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/chan.dart';
import 'package:server_box/data/res/misc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('${Miscs.pkgName}/main_chan');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('WIDGET_REFRESH with details == true returns committed', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(
            code: 'WIDGET_REFRESH',
            message: 'broadcast failed',
            details: true,
          );
        });

    expect(await MethodChans.publishWidgetServersOn(channel, '{}'), isTrue);
  });

  test('WIDGET_REFRESH with details == false returns false for retry', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(
            code: 'WIDGET_REFRESH',
            message: 'broadcast failed',
            details: false,
          );
        });

    expect(await MethodChans.publishWidgetServersOn(channel, '{}'), isFalse);
  });

  test('WIDGET_REFRESH without boolean details rethrows', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(
            code: 'WIDGET_REFRESH',
            message: 'broadcast failed',
          );
        });

    await expectLater(
      MethodChans.publishWidgetServersOn(channel, '{}'),
      throwsA(isA<PlatformException>()),
    );
  });

  test('WIDGET_PUBLISH error rethrows', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'WIDGET_PUBLISH', message: 'save failed');
        });

    await expectLater(
      MethodChans.publishWidgetServersOn(channel, '{}'),
      throwsA(isA<PlatformException>()),
    );
  });
}
