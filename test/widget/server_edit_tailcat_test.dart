import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/widget/server_share.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void main() {
  const sampleTailcatAddr =
      'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';

  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
    ServerEditPage.tailcatAvailableOverride = true;
    ServerEditPage.tailcatQrScannerOverride = null;
  });

  tearDown(() async {
    ServerEditPage.tailcatAvailableOverride = null;
    ServerEditPage.tailcatQrScannerOverride = null;
    await closeTestDb();
  });

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          builder: (context, child) =>
              ResponsivePoints.builder(context, ToastHost(child: child!)),
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return home;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder textFieldFor(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Input && w.label == label),
    matching: find.byType(TextField),
  );

  testWidgets(
    'ServerEditArgs.tailcat opens in Advanced mode with a Tailcat route and saves cleanly',
    (tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-tailcat'),
              onPressed: () => ServerEditPage.route.go(
                context,
                args: const ServerEditArgs.tailcat(sampleTailcatAddr),
              ),
              child: const Text('Open Tailcat'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-tailcat')));
      await tester.pumpAndSettle();

      expect(find.byType(ServerEditPage), findsOneWidget);
      expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
      expect(find.textContaining('tailcat'), findsWidgets);

      await tester.enterText(textFieldFor(libL10n.name), 'HomeTailcat');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('open-tailcat')), findsOneWidget);
      final saved = Stores.server
          .fetch()
          .where((s) => s.name == 'HomeTailcat')
          .single;
      expect(saved.routes, hasLength(1));
      final sshNode = Stores.node.fetchOneRaw(saved.routes.single.nodeId);
      expect(sshNode, isA<SshNode>());
      final viaNode = Stores.node.fetchOneRaw((sshNode! as SshNode).via!);
      expect(viaNode, isA<TailcatNode>());
      expect((viaNode! as TailcatNode).address, sampleTailcatAddr);
    },
  );

  testWidgets(
    'top-right Scan QR flow opens ServerEditPage in Advanced mode for tailcat:// and bare tc... codes',
    (tester) async {
      String scannedPayload = 'tailcat://$sampleTailcatAddr/';
      await pumpApp(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              key: const ValueKey('scan-qr'),
              onPressed: () => ServerShareUi.consume(
                context,
                ref,
                scannedPayload,
                digitsOnly: true,
              ),
              child: const Text('Scan QR'),
            ),
          ),
        ),
      );

      // 1. tailcat:// URI opens ServerEditPage in Advanced mode with a Tailcat route.
      await tester.tap(find.byKey(const ValueKey('scan-qr')));
      await tester.pumpAndSettle();
      expect(find.byType(ServerEditPage), findsOneWidget);
      expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ServerEditPage), findsNothing);

      // 2. Bare tc... token also opens ServerEditPage in Advanced mode.
      scannedPayload = sampleTailcatAddr;
      await tester.tap(find.byKey(const ValueKey('scan-qr')));
      await tester.pumpAndSettle();
      expect(find.byType(ServerEditPage), findsOneWidget);
      expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
    },
  );

  testWidgets(
    'Tailcat hop category is hidden when native library is unavailable',
    (tester) async {
      ServerEditPage.tailcatAvailableOverride = false;
      await pumpApp(
        tester,
        const ServerEditPage(),
      );

      // Switch to Advanced mode -> Add route -> scroll to Hop -> open Hop chooser.
      await tester.tap(find.text(app_locale.l10n.routeEditorAdvanced));
      await tester.pumpAndSettle();
      await tester.tap(find.text(app_locale.l10n.routeAddRoute));
      await tester.pumpAndSettle();
      final hopFinder = find.text(app_locale.l10n.routeHop);
      await tester.ensureVisible(hopFinder);
      await tester.pumpAndSettle();
      await tester.tap(hopFinder);
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.routeHopThroughServer), findsOneWidget);
      expect(
        find.text(app_locale.l10n.routeHopThisDeviceTailscale),
        findsOneWidget,
      );
      expect(find.text(app_locale.l10n.sshRouteTailcat), findsNothing);
    },
  );
}
