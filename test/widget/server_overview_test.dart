import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/overview.dart';
import 'package:server_box/view/page/server/card/style.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  const id = 'srv-0';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-overview-');
    await openTestDb();
    Stores.setting.serverStatusUpdateInterval.put(0);
    seedSshServer(id: id, name: 'web', host: 'h', user: 'u', autoConnect: false);
  });

  tearDown(() async {
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  ServerStatus sampled({
    double diskPercent = 40,
    Memory mem = const Memory(total: 1048576, free: 524288, avail: 524288),
  }) {
    final status = ServerStatus(
      cpu: Cpus(),
      mem: mem,
      disk: [
        Disk(
          path: '/dev/sda1',
          mount: '/',
          usedPercent: diskPercent.round(),
          used: BigInt.from(diskPercent * 100000),
          size: BigInt.from(10000000),
          avail: BigInt.from((100 - diskPercent) * 100000),
        ),
      ],
      tcp: const Conn(maxConn: 0, fail: 0),
      netSpeed: NetSpeed(),
      swap: const Swap(total: 0, free: 0, cached: 0),
      temps: Temperatures(),
      system: SystemType.linux,
      diskIO: DiskIO(),
    )
      ..diskUsage = DiskUsage(
        used: BigInt.from(diskPercent * 100000),
        size: BigInt.from(10000000),
      );
    status.more[StatusCmdType.uptime] = 'up 3 days';
    return status;
  }

  void record({required bool ok, DateTime? timestamp}) =>
      Stores.connectionStats.recordConnection(
        ConnectionStat(
          serverId: id,
          serverName: 'web',
          timestamp: timestamp ?? DateTime.now(),
          result: ok ? ConnectionResult.success : ConnectionResult.timeout,
          errorMessage: ok ? '' : 'Connection timed out',
          durationMs: 120,
        ),
      );

  Future<void> pump(
    WidgetTester tester, {
    required double width,
    ServerStatus? status,
    StatusLayoutStyle? style,
    ServerConn conn = ServerConn.finished,
  }) async {
    tester.view.physicalSize = Size(width, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: ServerOverview(ids: const [id], style: style),
            ),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerOverview)),
    );
    final notifier = container.read(serverProvider(id).notifier);
    notifier.updateStatus(status ?? sampled());
    notifier.updateConnection(conn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Color? eventDot(WidgetTester tester) {
    final dots = find.descendant(
      of: find.ancestor(
        of: find.byIcon(Icons.expand_more),
        matching: find.byType(InkWell),
      ),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    if (dots.evaluate().isEmpty) return null;
    return (tester.widget<Container>(dots.first).decoration! as BoxDecoration)
        .color;
  }

  testWidgets('memory in use is what is not available, as on the card', (
    tester,
  ) async {
    await pump(
      tester,
      width: 1200,
      status: sampled(
        mem: const Memory(total: 2000000, free: 200000, avail: 800000),
      ),
    );
    expect(find.text('60.0%'), findsOneWidget);
    expect(find.text('90.0%'), findsNothing);
  });

  testWidgets('Bento renders three independent meters at both wide and phone widths', (
    tester,
  ) async {
    for (final width in [1000.0, 390.0]) {
      await pump(tester, width: width, style: StatusLayoutStyle.bento);

      expect(find.byType(MiniProgressBar), findsNWidgets(3));
      expect(find.text('CPU'), findsOneWidget);
      expect(find.text(shortMetricName(libL10n.memory)), findsOneWidget);
      expect(find.text(shortMetricName(libL10n.disk)), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Crisp renders flat typographic metrics without overflow', (
    tester,
  ) async {
    for (final width in [1000.0, 390.0]) {
      await pump(tester, width: width, style: StatusLayoutStyle.crisp);

      expect(find.byType(MiniProgressBar), findsNothing);
      expect(find.text('1/1'), findsOneWidget);
      expect(find.text('50.0%'), findsOneWidget);
      expect(find.text('40.0%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('recent connection event expands cleanly from the event pill', (
    tester,
  ) async {
    record(ok: true);
    await pump(tester, width: 390);

    expect(eventDot(tester), StatePalette.running);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('120 ms'), findsWidgets);
  });

  testWidgets('active failed event tints the indicator red', (tester) async {
    record(ok: false);
    await pump(tester, width: 390, conn: ServerConn.failed);

    expect(eventDot(tester), StatePalette.failed);
  });

  testWidgets('resolved failure is marked resolved when server is healthy', (
    tester,
  ) async {
    record(ok: false);
    await pump(tester, width: 900, conn: ServerConn.finished);

    // Pill is no longer tinted red and shows resolved indicator.
    expect(eventDot(tester), isNull);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.textContaining(l10n.resolved), findsOneWidget);

    // Expanding drawer shows the historical error with a resolved badge.
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Connection timed out'), findsOneWidget);
    expect(find.text(l10n.resolved), findsOneWidget);
  });

  testWidgets('failure followed by newer success is marked resolved even when disconnected', (
    tester,
  ) async {
    final t1 = DateTime.now().subtract(const Duration(minutes: 5));
    final t2 = DateTime.now().subtract(const Duration(minutes: 1));
    record(ok: false, timestamp: t1);
    record(ok: true, timestamp: t2);
    await pump(tester, width: 900, conn: ServerConn.disconnected);

    // Pill shows latest successful connection (green), not active red failure.
    expect(eventDot(tester), StatePalette.running);
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(l10n.resolved), findsOneWidget);
  });

  testWidgets('an alert reading outranks a normal connection and marks its meter', (
    tester,
  ) async {
    record(ok: true);
    await pump(tester, width: 390, status: sampled(diskPercent: 95));

    expect(eventDot(tester), StatePalette.warn);
    final bars = tester
        .widgetList<MiniProgressBar>(find.byType(MiniProgressBar))
        .toList();
    expect(bars.last.over, isTrue);

    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(libL10n.disk), findsWidgets);
    expect(find.textContaining('120 ms'), findsOneWidget);
  });
}
