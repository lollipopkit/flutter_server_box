import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/connection_stats.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/server/card/card.dart';
import 'package:server_box/view/page/server/card/density.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/card/style_picker.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/tab/tab.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PveStore>(PveStore());
    getIt.registerSingleton<ConnectionStatsStore>(ConnectionStatsStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
    Stores.setting.globeEnabled.put(false);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  ServerState sampledServer() {
    final status = ServerStatus(
      cpu: Cpus(),
      mem: const Memory(total: 1048576, free: 524288, avail: 524288),
      disk: [
        Disk(
          path: '/dev/sda1',
          mount: '/',
          usedPercent: 42,
          used: BigInt.from(4200000),
          size: BigInt.from(10000000),
          avail: BigInt.from(5800000),
        ),
      ],
      tcp: const Conn(maxConn: 0, fail: 0),
      netSpeed: NetSpeed(),
      swap: const Swap(total: 0, free: 0, cached: 0),
      temps: Temperatures()..setAll({'coretemp': 48.5}),
      system: SystemType.linux,
      diskIO: DiskIO(),
    )
      ..diskUsage = DiskUsage(
        used: BigInt.from(4200000),
        size: BigInt.from(10000000),
      );
    status.more[StatusCmdType.uptime] = 'up 5 days';
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < 6; i++) {
      status.history.add(
        StatusHistorySample(
          timeMs: now - (6 - i) * 3000,
          cpu: 24.0 + i * 3,
          mem: 50.0,
        ),
      );
    }
    return ServerState(
      spi: spiFixture(id: 's1', name: 'h13-epyc', ip: '10.0.0.1', user: 'root'),
      status: status,
      conn: ServerConn.finished,
    );
  }

  testWidgets('Bento and Crisp render cleanly across all densities and widths', (
    tester,
  ) async {
    final srv = sampledServer();
    for (final style in StatusLayoutStyle.values) {
      for (final density in const [
        ServerListDensity.cards,
        ServerListDensity.rows,
        ServerListDensity.grid,
      ]) {
        for (final width in const [390.0, 900.0]) {
          tester.view.physicalSize = Size(width, 800);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          ServerMetricKind? promoted;
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                localizationsDelegates: const [...appLocalizationsDelegates],
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: ServerCard(
                    srv: srv,
                    promoted: null,
                    onPromote: (k) => promoted = k,
                    onToggleExpanded: () {},
                    onTap: () {},
                    density: density,
                    style: style,
                    pageWidth: width,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('h13-epyc'), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: '${style.name} / ${density.name} @ $width',
          );
          if (density == ServerListDensity.cards) {
            await tester.tap(find.text(shortMetricName(libL10n.memory)));
            expect(promoted, ServerMetricKind.mem);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      }
    }
  });

  testWidgets('StatusLayoutStylePicker previews both styles and updates store', (
    tester,
  ) async {
    final l10nEn = AppLocalizationsEn();
    var selected = StatusLayoutStyle.bento;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [...appLocalizationsDelegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => StatusLayoutStylePicker(
              current: selected,
              onSelected: (next) {
                StatusLayoutPref.put(next);
                setState(() => selected = next);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(l10nEn.layoutStyleBento), findsOneWidget);
    expect(find.text(l10nEn.layoutStyleCrisp), findsOneWidget);
    expect(find.byType(MiniSparkline), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(l10nEn.layoutStyleCrisp));
    await tester.pump();
    expect(StatusLayoutPref.current, StatusLayoutStyle.crisp);

    // Large system text scaling must never overflow the decorative preview.
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ServerPage updates live when switching style and grid focus', (
    tester,
  ) async {
    Stores.server.put(
      spiFixture(
        id: 'srv-0',
        name: 'web-0',
        ip: 'h0',
        user: 'u',
        autoConnect: false,
      ),
    );
    ServerDensityPref.put(TagSwitcher.kDefaultTag, ServerListDensity.grid);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: const ServerPage(),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Narrow 360px phone Grid focus bar renders without overflow.
    expect(tester.takeException(), isNull);

    // Grid focus bar updates the persisted metric.
    await tester.tap(
      find.descendant(
        of: find.byType(InkWell),
        matching: find.text(shortMetricName(libL10n.memory)),
      ).first,
    );
    await tester.pump();
    expect(ServerGridFocusPref.current, ServerGridFocusKind.mem);
    // The grid follows at once, before anything else rebuilds it.
    expect(
      tester.widget<ServerCard>(find.byType(ServerCard)).gridFocus,
      ServerGridFocusKind.mem,
    );
    final memChip = find.ancestor(
      of: find.text(shortMetricName(libL10n.memory)),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.selected != null,
      ),
    );
    expect(
      tester.widget<Semantics>(memChip.first).properties.selected,
      isTrue,
    );

    // Switching layout style via the store immediately rebuilds ServerPage.
    StatusLayoutPref.put(StatusLayoutStyle.crisp);
    await tester.pump();
    final card = tester.widget<ServerCard>(find.byType(ServerCard));
    expect(card.style, StatusLayoutStyle.crisp);
    expect(card.gridFocus, ServerGridFocusKind.mem);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Crisp card animates expand and collapse with chevron rotation', (
    tester,
  ) async {
    final srv = sampledServer();
    var expanded = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [...appLocalizationsDelegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => Center(
              child: SizedBox(
                width: 390,
                child: ServerCard(
                  srv: srv,
                  promoted: null,
                  expanded: expanded,
                  density: ServerListDensity.cards,
                  style: StatusLayoutStyle.crisp,
                  pageWidth: 390,
                  onPromote: (_) {},
                  onToggleExpanded: () => setState(() => expanded = !expanded),
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final foldedHeight = tester.getSize(find.byType(ServerCard)).height;
    final chevron = find.byIcon(Icons.expand_more);
    expect(chevron, findsOneWidget);
    // Crisp card reuses MetricChart and fills the right half flush to the edge.
    expect(find.byType(MetricChart), findsOneWidget);
    expect(find.byType(MiniSparkline), findsNothing);
    final cardRight = tester.getRect(find.byType(ServerCard)).right;
    final chartRight = tester.getRect(find.byType(MetricChart)).right;
    expect(cardRight - chartRight, lessThanOrEqualTo(24));
    // Folded footer shows non-focus compact chips (MEM/DISK/NET), not CPU or full rows.
    expect(find.text(shortMetricName(libL10n.memory)), findsOneWidget);
    expect(find.text(libL10n.memory), findsNothing);

    await tester.tap(chevron);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 80));
    final midHeight = tester.getSize(find.byType(ServerCard)).height;
    await tester.pumpAndSettle();
    final expandedHeight = tester.getSize(find.byType(ServerCard)).height;

    expect(midHeight, greaterThan(foldedHeight));
    expect(midHeight, lessThan(expandedHeight));
    // Expanded hides the compact footer chips so MEM/DISK/NET aren't duplicated.
    expect(find.text(shortMetricName(libL10n.memory)), findsNothing);
    expect(find.text(libL10n.memory), findsOneWidget);
    final chevronRot = tester.widget<RotationTransition>(
      find.ancestor(of: chevron, matching: find.byType(RotationTransition)),
    );
    expect(chevronRot.turns.value, closeTo(0.5, 0.01));

    await tester.tap(chevron);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 80));
    final closingHeight = tester.getSize(find.byType(ServerCard)).height;
    await tester.pumpAndSettle();

    expect(closingHeight, lessThan(expandedHeight));
    expect(closingHeight, greaterThan(foldedHeight));
    expect(find.text(shortMetricName(libL10n.memory)), findsOneWidget);
    expect(find.text(libL10n.memory), findsNothing);
    expect(
      tester.getSize(find.byType(ServerCard)).height,
      moreOrLessEquals(foldedHeight, epsilon: 0.5),
    );
  });

  testWidgets('Grid tiles collapse without telemetry and show Connect/Retry/Power On actions', (
    tester,
  ) async {
    final l10nEn = AppLocalizationsEn();
    final online = sampledServer();
    final disconnected = ServerState(
      spi: spiFixture(id: 's-off', name: 'lkd', ip: '10.0.0.2', user: 'root'),
      status: ServerStatus(
        cpu: Cpus(),
        mem: const Memory(total: 1, free: 1, avail: 1),
        disk: const [],
        tcp: const Conn(maxConn: 0, fail: 0),
        netSpeed: NetSpeed(),
        swap: const Swap(total: 0, free: 0, cached: 0),
        temps: Temperatures(),
        system: SystemType.linux,
        diskIO: DiskIO(),
      ),
      conn: ServerConn.disconnected,
    );
    final failed = disconnected.copyWith(
      spi: spiFixture(id: 's-fail', name: 'lkd-wsl', ip: '10.0.0.3', user: 'root'),
      conn: ServerConn.failed,
    );
    final bmcOff = disconnected.copyWith(
      spi: spiFixture(id: 's-bmc', name: 'lkd-win', ip: '10.0.0.4', user: 'root'),
      conn: ServerConn.failed,
    );

    for (final style in StatusLayoutStyle.values) {
      final tileWidth = style == StatusLayoutStyle.crisp ? 150.0 : 172.0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            localizationsDelegates: const [...appLocalizationsDelegates],
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 800),
                textScaler: TextScaler.linear(1.25),
              ),
              child: Scaffold(
                body: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: ServerCard(
                        srv: online,
                        promoted: null,
                        density: ServerListDensity.grid,
                        style: style,
                        pageWidth: tileWidth,
                        onPromote: (_) {},
                        onToggleExpanded: () {},
                        onTap: () {},
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: ServerCard(
                        srv: disconnected,
                        promoted: null,
                        density: ServerListDensity.grid,
                        style: style,
                        pageWidth: tileWidth,
                        onPromote: (_) {},
                        onToggleExpanded: () {},
                        onTap: () {},
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: ServerCard(
                        srv: failed,
                        promoted: null,
                        density: ServerListDensity.grid,
                        style: style,
                        pageWidth: tileWidth,
                        onPromote: (_) {},
                        onToggleExpanded: () {},
                        onTap: () {},
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: ServerCard(
                        srv: bmcOff,
                        promoted: null,
                        density: ServerListDensity.grid,
                        style: style,
                        pageWidth: tileWidth,
                        bmcPower: PowerState.off,
                        onBmcPowerOn: () {},
                        onPromote: (_) {},
                        onToggleExpanded: () {},
                        onTap: () {},
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: ServerCard(
                        srv: disconnected,
                        promoted: null,
                        density: ServerListDensity.grid,
                        style: style,
                        selected: true,
                        pageWidth: tileWidth,
                        onPromote: (_) {},
                        onToggleExpanded: () {},
                        onTap: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final cards = find.byType(ServerCard);
      final onlineHeight = tester.getSize(cards.at(0)).height;
      final discHeight = tester.getSize(cards.at(1)).height;
      final failHeight = tester.getSize(cards.at(2)).height;
      final bmcOffHeight = tester.getSize(cards.at(3)).height;

      expect(discHeight, lessThan(onlineHeight), reason: style.name);
      expect(failHeight, lessThan(onlineHeight), reason: style.name);
      expect(bmcOffHeight, lessThan(onlineHeight), reason: style.name);
      // Multi-select hides the tile action icon so only the unselected tile shows Connect.
      expect(find.bySemanticsLabel(l10nEn.connect), findsOneWidget);
      expect(find.bySemanticsLabel(libL10n.retry), findsOneWidget);
      expect(find.bySemanticsLabel(l10nEn.bmcPowerOnAction), findsOneWidget);
      expect(tester.takeException(), isNull, reason: style.name);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
