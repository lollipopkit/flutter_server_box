/// Where the benchmark configuration's rows start on the left, and how
/// sensitive and advanced options behave.
library;

import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/benchmark/tab.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  setUpAll(initRustLibForTest);

  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-bench-1';
  final spi = spiFixture(
    id: sid,
    name: 'web',
    ip: 'h',
    user: 'u',
    autoConnect: false,
  );
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-bench-');
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<BenchmarkStore>(BenchmarkStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
    Stores.server.put(spi);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
    await tempDir.delete(recursive: true);
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: const BenchmarkTabPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  double leftEdgeOf(WidgetTester tester, String text) {
    final finder = find.text(text);
    expect(finder, findsWidgets, reason: 'no row rendered "$text"');
    return tester
        .widgetList<Text>(finder)
        .map((w) => tester.getTopLeft(find.byWidget(w)).dx)
        .reduce((a, b) => a < b ? a : b);
  }

  testWidgets('every option starts on one left edge', (tester) async {
    await pumpPage(tester);

    // Enable CPU so the Geekbench version sub-row appears, and expand Advanced
    // so every row in both cards is measured together.
    await tester.tap(find.text('CPU'));
    await tester.tap(find.byKey(const ValueKey('benchmark-advanced-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final rows = {
      'disk': libL10n.disk,
      'network': libL10n.network,
      'cpu': 'CPU',
      'ipInfo': l10n.benchmarkIpInfo,
      'preferBin': l10n.benchmarkPreferBin,
      'workDir': l10n.benchmarkWorkDir,
      'reducedNetwork': l10n.benchmarkReducedNetwork,
      'geekbenchVersion': 'Geekbench 6',
    };

    final edges = {
      for (final entry in rows.entries)
        entry.key: leftEdgeOf(tester, entry.value),
    };

    final expected = edges['disk']!;
    for (final entry in edges.entries) {
      expect(
        entry.value,
        moreOrLessEquals(expected, epsilon: 0.5),
        reason:
            '"${rows[entry.key]}" starts at ${entry.value}, but the first row '
            'starts at $expected. Every row in this column shares one text edge.',
      );
    }
  });

  testWidgets(
    'sensitive options are off by default and surface inline badges when on',
    (tester) async {
      await pumpPage(tester);

      // Advanced starts collapsed on default options.
      expect(find.text(l10n.benchmarkIpInfo), findsNothing);
      expect(find.text(l10n.benchmarkPublicBadge), findsNothing);
      expect(find.text('Geekbench 6'), findsNothing);

      // Turning CPU on reveals the public-disclosure badge and segmented
      // Geekbench version picker.
      await tester.tap(find.text('CPU'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(l10n.benchmarkPublicBadge), findsOneWidget);
      expect(
        find.byType(SegmentedTabs<GeekbenchVersion>),
        findsOneWidget,
      );

      // Expanding Advanced shows IP owner and precompiled binary toggles, both
      // off by default.
      await tester.tap(find.byKey(const ValueKey('benchmark-advanced-toggle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      for (final title in [l10n.benchmarkIpInfo, l10n.benchmarkPreferBin]) {
        final option = find.ancestor(
          of: find.text(title),
          matching: find.byType(SwitchListTile),
        );
        expect(tester.widget<SwitchListTile>(option).value, isFalse);
      }

      await tester.tap(find.text(l10n.benchmarkIpInfo));
      await tester.pump();
      expect(find.text(l10n.benchmarkPlainHttpBadge), findsOneWidget);
    },
  );

  testWidgets('an icon sits left of the text, in its own column', (
    tester,
  ) async {
    await pumpPage(tester);

    final textEdge = leftEdgeOf(tester, libL10n.disk);
    final iconEdge = tester.getTopLeft(find.byIcon(Icons.storage)).dx;

    expect(
      iconEdge,
      lessThan(textEdge),
      reason: 'the icon column is to the left of the text column',
    );
    expect(textEdge - iconEdge, moreOrLessEquals(40, epsilon: 0.5));
  });

  testWidgets('the working-directory field has a visible input boundary', (
    tester,
  ) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const ValueKey('benchmark-advanced-toggle')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final field = find.byKey(const ValueKey('benchmark-work-dir-input'));
    expect(field, findsOneWidget);
    final decoration = tester.widget<TextField>(field).decoration;
    expect(
      decoration?.border,
      isA<OutlineInputBorder>(),
      reason: 'an empty field needs a visible area to show that it is editable',
    );
  });
}
