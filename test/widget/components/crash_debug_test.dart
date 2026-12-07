import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/crash_debug.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> openMenu(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => CrashDebugMenu.show(context),
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('lists all three debug actions and closes on cancel', (
    tester,
  ) async {
    await openMenu(tester);

    expect(find.text('Crash diagnostics (debug)'), findsOneWidget);
    expect(find.text('Throw an unhandled error'), findsOneWidget);
    expect(find.text('Preview the report'), findsOneWidget);
    expect(find.text('Clear the logs'), findsOneWidget);

    await tester.tap(find.text(libL10n.cancel));
    await settle(tester);

    expect(find.text('Crash diagnostics (debug)'), findsNothing);
  });

  testWidgets('throwUnhandled reports a FlutterError through FlutterError.onError', (
    tester,
  ) async {
    final originalHandler = FlutterError.onError;
    final reported = <FlutterErrorDetails>[];
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = originalHandler);

    await openMenu(tester);
    await tester.tap(find.text('Throw an unhandled error'));
    await settle(tester);

    expect(reported, hasLength(1));
    expect(reported.single.exception, isA<StateError>());
    expect(reported.single.library, 'crash diagnostics');
  });

  testWidgets('previewReport opens preview sheet and copies report', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await openMenu(tester);
    await tester.tap(find.text('Preview the report'));
    await settle(tester);
    await settle(tester);

    expect(find.text('Report preview'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);

    await tester.tap(find.text(libL10n.copy));
    await settle(tester);

    expect(copiedText, isNotNull);
    expect(copiedText, isNotEmpty);
    expect(find.text('Report preview'), findsNothing);
  });

  testWidgets('clear logs closes sheet cleanly', (tester) async {
    await openMenu(tester);
    await tester.tap(find.text('Clear the logs'));
    await settle(tester);

    expect(find.text('Crash diagnostics (debug)'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
