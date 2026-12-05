import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/conn.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/model/server/status/memory.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/focus_parts.dart';
import 'package:server_box/view/page/server/detail/view.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const sid = 'srv-detail-style';
  final spi = spiFixture(
    id: sid,
    name: 'gpu01',
    ip: '10.0.0.10',
    user: 'root',
    autoConnect: false,
  );

  setUpAll(initRustLibForTest);

  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PveStore>(PveStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
    Stores.server.put(spi);
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  ServerStatus richStatus() {
    final status = InitStatus.status;
    status.more[StatusCmdType.host] = 'gpu01.lan';
    status.more[StatusCmdType.sys] = 'Ubuntu 24.04';
    status.more[StatusCmdType.uptime] = '42 days';
    status.system = SystemType.linux;
    SingleCpuCore core(String id, int u, int s, int io, int idle) =>
        SingleCpuCore(id, u, s, 0, idle, io, 0, 0);
    status.cpu
      ..update([
        core('cpu', 0, 0, 0, 0),
        for (var i = 0; i < 4; i++) core('cpu$i', 0, 0, 0, 0),
      ])
      ..update([
        core('cpu', 480, 120, 40, 360),
        for (var i = 0; i < 4; i++) core('cpu$i', 120 + i * 20, 20, 10, 80),
      ]);
    status.mem = const Memory(
      total: 268435456,
      free: 41943040,
      avail: 83886080,
    );
    status.disk = [
      Disk(
        path: '/dev/nvme0n1p2',
        mount: '/',
        usedPercent: 32,
        used: BigInt.from(140 << 20),
        size: BigInt.from(460 << 20),
        avail: BigInt.from(320 << 20),
      ),
      Disk(
        path: '/dev/nvme1n1',
        mount: '/mnt/models',
        usedPercent: 84,
        used: BigInt.from(3000 << 20),
        size: BigInt.from(3600 << 20),
        avail: BigInt.from(600 << 20),
      ),
    ];
    status.diskUsage = DiskUsage(
      used: BigInt.from(3140 << 20),
      size: BigInt.from(4060 << 20),
    );
    status.netSpeed
      ..update([
        NetSpeedPart('eth0', BigInt.from(1000), BigInt.from(500), 1),
        NetSpeedPart('tailscale0', BigInt.from(200), BigInt.from(100), 1),
      ])
      ..update([
        NetSpeedPart('eth0', BigInt.from(10485760), BigInt.from(2097152), 2),
        NetSpeedPart('tailscale0', BigInt.from(524288), BigInt.from(262144), 2),
      ]);
    status.tcp = const Conn(maxConn: 248, fail: 0);
    status.loadAvg = const [14.28, 12.84, 11.42];
    status.cpuFreqMhz = 3620.0;
    status.kernel = '6.8.0-51-generic';
    status.arch = 'x86_64';
    status.topProcs = const [
      TopProcessEntry(
        pid: 41822,
        command: 'python3 -m vllm.entrypoints',
        cpuPercent: 412.0,
        memPercent: 28.4,
      ),
      TopProcessEntry(
        pid: 902,
        command: 'server_box_monitor',
        cpuPercent: 1.2,
        memPercent: 0.2,
      ),
    ];
    status.tcpStates = const [
      (state: 'ESTAB', count: 248),
      (state: 'LISTEN', count: 22),
      (state: 'TIME_WAIT', count: 19),
      (state: 'CLOSE_WAIT', count: 2),
    ];
    status.ifaceAddrs = const {
      'eth0': '10.24.0.12/24',
      'tailscale0': '100.88.14.9/32',
    };
    status.gpus = const [
      GpuItem(
        id: '0',
        vendor: 'nvidia',
        name: 'NVIDIA H100',
        utilization: 92,
        temperature: 68,
        power: '468 W',
        memory: GpuSmiMem(81920, 71680, 'MiB', [
          GpuSmiMemProcess(41822, 'vllm-worker', 66000),
        ]),
      ),
    ];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < 8; i++) {
      status.history.add(
        StatusHistorySample(
          timeMs: now - (8 - i) * 2000,
          cpu: 55.0 + i * 2,
          mem: 68.0 + i * 0.5,
          netRx: 1024.0 * (i + 1),
          netTx: 512.0 * (i + 1),
          gpu: 82.0 + i,
        ),
      );
    }
    return status;
  }

  Future<void> pump(
    WidgetTester tester, {
    required Size size,
    StatusLayoutStyle style = StatusLayoutStyle.bento,
  }) async {
    StatusLayoutPref.put(style);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerDetailPage(args: SpiRequiredArgs(spi));
            },
          ),
        ),
      ),
    );
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ServerDetailPage)),
    );
    container
        .read(serverProvider(sid).notifier)
        .updateStatus(richStatus(), latencyMs: 14);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('follows layout style setting live between Bento and Crisp', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900), style: StatusLayoutStyle.bento);

    expect(tester.takeException(), isNull);
    expect(find.byType(DetailHostStrip), findsOneWidget);
    expect(find.byType(BentoKpiStrip), findsOneWidget);
    expect(find.byType(ServerCpuCoreBars), findsOneWidget);
    expect(find.byType(DetailFocusBreakdownBar), findsOneWidget);
    expect(find.byType(DetailTopProcsTable), findsOneWidget);
    expect(find.byType(CrispHeroTelemetryStrip), findsNothing);
    expect(find.text('3.62 GHz'), findsOneWidget);
    expect(find.textContaining('Load 14.28'), findsWidgets);
    expect(find.text('python3 -m vllm.entrypoints'), findsOneWidget);
    expect(find.text('10.24.0.12/24'), findsOneWidget);
    expect(find.text('ESTAB 248'), findsOneWidget);
    expect(find.text('LISTEN 22'), findsOneWidget);
    expect(find.text('6.8.0-51-generic'), findsWidgets);
    expect(find.text('x86_64'), findsOneWidget);
    expect(find.text('/mnt/models'), findsOneWidget);
    expect(find.text('eth0'), findsOneWidget);
    expect(find.textContaining('vllm-worker'), findsOneWidget);

    // Switch to Crisp live via StatusLayoutPref.
    StatusLayoutPref.put(StatusLayoutStyle.crisp);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.byType(CrispHeroTelemetryStrip), findsOneWidget);
    expect(find.byType(CrispMetricList), findsOneWidget);
    expect(find.byType(CrispSubsystemFilterBar), findsOneWidget);
    expect(find.byType(ServerCpuCoreBars), findsOneWidget);

    final chart = tester.widget<MetricChart>(find.byType(MetricChart).first);
    expect(chart.spec.areaFill, isFalse);
    expect(chart.spec.showEndDot, isTrue);
  });

  testWidgets('Bento and Crisp both toggle between Focus and 2x2 matrix charts', (
    tester,
  ) async {
    for (final style in StatusLayoutStyle.values) {
      await pump(tester, size: const Size(1200, 900), style: style);

      expect(find.byType(DetailMatrixCharts), findsNothing);
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      expect(find.byType(DetailMatrixCharts), findsOneWidget);
      expect(find.byType(MetricChart), findsNWidgets(4));

      // Switch back to Focus via the single-chart toggle.
      await tester.tap(find.byIcon(Icons.show_chart_rounded));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DetailMatrixCharts), findsNothing);
      expect(find.byType(MetricChart), findsOneWidget);

      // Re-enter Matrix and verify tapping a tile returns to Focus.
      await tester.tap(find.byIcon(Icons.grid_view_rounded));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DetailMatrixCharts), findsOneWidget);
      await tester.tap(find.byIcon(Icons.open_in_full_rounded).first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DetailMatrixCharts), findsNothing);
    }
  });

  testWidgets('Crisp subsystem filter tabs filter subsystem cards cleanly', (
    tester,
  ) async {
    await pump(tester, size: const Size(1200, 900), style: StatusLayoutStyle.crisp);

    expect(find.text('/mnt/models'), findsOneWidget);
    expect(find.text('eth0'), findsOneWidget);

    final filterBar = find.byType(CrispSubsystemFilterBar);
    await tester.tap(
      find.descendant(of: filterBar, matching: find.text(libL10n.network)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    expect(find.text('eth0'), findsOneWidget);
    expect(find.text('/mnt/models'), findsNothing);
  });

  testWidgets(
    'Bento and Crisp at 390px phone & 800px breakpoint with 1.5x text scale '
    'and expanded core bars render without overflow',
    (tester) async {
      Stores.setting.textFactor.put(1.5);
      for (final size in const [Size(390, 844), Size(800, 900)]) {
        for (final style in StatusLayoutStyle.values) {
          await pump(tester, size: size, style: style);
          expect(tester.takeException(), isNull);

          // Core bars are rendered persistently; verify zero overflow.
          expect(find.byType(ServerCpuCoreBars), findsOneWidget);

          // Toggle 2x2 Matrix mode and verify zero overflow. At 1.5x the
          // toggle can sit past the end of its scrolling header row.
          await tester.ensureVisible(find.byIcon(Icons.grid_view_rounded));
          await tester.pump();
          await tester.tap(find.byIcon(Icons.grid_view_rounded));
          await tester.pump(const Duration(milliseconds: 200));
          expect(tester.takeException(), isNull);
          expect(find.byType(DetailMatrixCharts), findsOneWidget);

          // The next case pumps into the same page and its mode: back to
          // Focus, so its own tap enters the matrix rather than missing.
          await tester.ensureVisible(find.byIcon(Icons.show_chart_rounded));
          await tester.pump();
          await tester.tap(find.byIcon(Icons.show_chart_rounded));
          await tester.pump(const Duration(milliseconds: 200));
          expect(find.byType(DetailMatrixCharts), findsNothing);
        }
      }
    },
  );
}
