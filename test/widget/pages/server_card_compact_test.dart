import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/server/card/compact.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/status/status_shell.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  ServerMetric makeMetric({
    required ServerMetricKind kind,
    required String label,
    required String value,
    double? percent,
    List<double?> samples = const [10.0, 25.0, 40.0],
  }) {
    return ServerMetric(
      kind: kind,
      label: label,
      icon: Icons.memory,
      value: value,
      note: '',
      bigNote: '',
      samples: samples,
      times: const [1000, 2000, 3000],
      format: ReadingFmt.pct,
      percent: percent,
    );
  }

  ServerCardReadings makeReadings() {
    final cpu = makeMetric(
      kind: ServerMetricKind.cpu,
      label: 'CPU',
      value: '32%',
      percent: 0.32,
    );
    final mem = makeMetric(
      kind: ServerMetricKind.mem,
      label: 'Memory',
      value: '64%',
      percent: 0.64,
    );
    final disk = makeMetric(
      kind: ServerMetricKind.disk,
      label: 'Disk',
      value: '90%',
      percent: 0.90,
    );
    final net = makeMetric(
      kind: ServerMetricKind.netSpeed,
      label: 'Net',
      value: '12 MB/s',
      percent: null,
    );
    final temp = makeMetric(
      kind: ServerMetricKind.temp,
      label: 'Temp',
      value: '48°C',
      percent: null,
    );
    return (shown: [cpu, mem, disk], all: [cpu, mem, disk, net, temp]);
  }

  ServerState makeSrv({
    String id = 'srv-c',
    String name = 'Node01',
    ServerConn conn = ServerConn.finished,
    ServerStatus? status,
  }) {
    return ServerState(
      spi: seedSshServer(id: id, name: name, host: '10.0.0.5'),
      conn: conn,
      status: status ?? InitStatus.status,
    );
  }

  Future<void> pumpBox(
    WidgetTester tester,
    Widget child, {
    double width = 760,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: SizedBox(width: width, child: child),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  test('ServerCardLine.compactUptime extracts days, hours, hh:mm, minutes, and fallback', () {
    expect(ServerCardLine.compactUptime(null), '');
    expect(ServerCardLine.compactUptime('   '), '');
    expect(ServerCardLine.compactUptime('up 21 days, 4 hours'), '21d');
    expect(ServerCardLine.compactUptime('3d 5h'), '3d');
    expect(ServerCardLine.compactUptime('5 hours, 10 min'), '5h');
    expect(ServerCardLine.compactUptime('2 hrs'), '2h');
    expect(ServerCardLine.compactUptime('04:30'), '4h');
    expect(ServerCardLine.compactUptime('0:42'), '42m');
    expect(ServerCardLine.compactUptime('15 mins'), '15m');
    expect(ServerCardLine.compactUptime('1 minute'), '1m');
    expect(ServerCardLine.compactUptime('custom-raw'), 'custom-raw');
  });

  testWidgets('ServerCardLine renders wide bento and crisp rows with meters and subtitle', (
    tester,
  ) async {
    final readings = makeReadings();
    final status = InitStatus.status
      ..more[StatusCmdType.uptime] = '12 days, 3 hours'
      ..customCmds['server_card_top_right'] = '55W';
    final srv = makeSrv(status: status);

    await pumpBox(
      tester,
      ServerCardLine(
        srv: srv,
        readings: readings,
        focus: readings.all.first,
        style: StatusLayoutStyle.bento,
        rowPosition: RowCardPosition.middle,
        selected: true,
      ),
      width: 780,
    );

    expect(find.text('Node01'), findsOneWidget);
    expect(find.text('55W · 48°C'), findsOneWidget);
    expect(find.text('32%'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
    expect(find.text('12d'), findsOneWidget);
    expect(find.byType(ServerCardCheck), findsOneWidget);
    expect(find.byType(MiniProgressBar), findsNWidgets(3));

    // Crisp wide layout adds MiniSparkline and metric labels
    await pumpBox(
      tester,
      ServerCardLine(
        srv: srv,
        readings: readings,
        focus: readings.all.first,
        style: StatusLayoutStyle.crisp,
        rowPosition: RowCardPosition.first,
      ),
      width: 780,
    );

    expect(find.byType(MiniSparkline), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text('55W'), findsOneWidget);
  });

  testWidgets('ServerCardLine switches to two-line narrow layout below breakpoint', (
    tester,
  ) async {
    final readings = makeReadings();
    final status = InitStatus.status
      ..more[StatusCmdType.uptime] = '4 hours'
      ..customCmds['server_card_top_right'] = '30W';
    final srv = makeSrv(status: status);

    await pumpBox(
      tester,
      ServerCardLine(
        srv: srv,
        readings: readings,
        focus: readings.all.first,
      ),
      width: 360,
    );

    expect(find.text('Node01'), findsOneWidget);
    expect(find.text('30W · 4h'), findsOneWidget);
    expect(find.text('CPU'), findsOneWidget);
    expect(find.text('32%'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
    expect(find.byType(MiniProgressBar), findsNWidgets(3));
  });

  testWidgets('ServerCardLine renders connecting, failed, bmcOff, auth, disconnected, and stale states', (
    tester,
  ) async {
    // Connecting -> LinearProgressIndicator + connecting label
    await pumpBox(
      tester,
      ServerCardLine(
        srv: makeSrv(conn: ServerConn.connecting),
        readings: null,
        focus: null,
      ),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text(app_locale.l10n.connecting), findsOneWidget);

    // Failed with BMC off -> bmcPowerOff
    await pumpBox(
      tester,
      ServerCardLine(
        srv: makeSrv(conn: ServerConn.failed),
        readings: null,
        focus: null,
        bmcPower: PowerState.off,
      ),
    );
    expect(find.text(app_locale.l10n.bmcPowerOff), findsNWidgets(2));

    // Interactive auth required -> tapToAuth
    final authSrv = makeSrv(
      conn: ServerConn.failed,
      status: InitStatus.status
        ..err = const SSHErr(type: SSHErrType.interactiveAuth),
    );
    await pumpBox(
      tester,
      ServerCardLine(srv: authSrv, readings: null, focus: null),
    );
    expect(find.text(libL10n.tapToAuth), findsOneWidget);

    // Generic failure with custom error message
    final errSrv = makeSrv(
      conn: ServerConn.failed,
      status: InitStatus.status
        ..err = const SSHErr(type: SSHErrType.connect, message: 'refused'),
    );
    await pumpBox(
      tester,
      ServerCardLine(srv: errSrv, readings: null, focus: null),
    );
    expect(find.text('refused'), findsOneWidget);
    expect(find.text(libL10n.retry), findsOneWidget);

    // Disconnected
    await pumpBox(
      tester,
      ServerCardLine(
        srv: makeSrv(conn: ServerConn.disconnected),
        readings: null,
        focus: null,
      ),
    );
    expect(find.text(libL10n.disconnected), findsOneWidget);

    // Stale suppresses custom cardTopRight and shows stale ago string
    final staleTime = DateTime.now().subtract(const Duration(minutes: 5));
    final staleSrv = makeSrv(
      conn: ServerConn.finished,
      status: InitStatus.status..customCmds['server_card_top_right'] = '99W',
    );
    final readings = makeReadings();
    await pumpBox(
      tester,
      ServerCardLine(
        srv: staleSrv,
        readings: readings,
        focus: readings.all.first,
        stale: staleTime,
      ),
      width: 360,
    );
    expect(find.textContaining('99W'), findsNothing);
    expect(find.text(staleTime.toAgoStr()), findsOneWidget);
  });

  testWidgets('ServerCardTile renders bento, crisp gridFocus, and collapsed states', (
    tester,
  ) async {
    final readings = makeReadings();
    final srv = makeSrv();

    // Bento with readings
    await pumpBox(
      tester,
      ServerCardTile(
        srv: srv,
        readings: readings,
        focus: readings.all.first,
        gridFocus: ServerGridFocusKind.cpu,
        style: StatusLayoutStyle.bento,
      ),
      width: 220,
    );
    expect(find.text('Node01'), findsOneWidget);
    expect(find.text('32%'), findsOneWidget);
    expect(find.byType(MiniSparkline), findsOneWidget);
    expect(find.byType(MiniProgressBar), findsNWidgets(3));

    // Crisp with mem focus shows mem value and other sub-metrics
    await pumpBox(
      tester,
      ServerCardTile(
        srv: srv,
        readings: readings,
        focus: readings.all.first,
        gridFocus: ServerGridFocusKind.mem,
        style: StatusLayoutStyle.crisp,
      ),
      width: 220,
    );
    expect(find.text('64%'), findsOneWidget);
    expect(find.textContaining('CPU 32%'), findsOneWidget);

    // Collapsed states (no readings)
    await pumpBox(
      tester,
      ServerCardTile(
        srv: makeSrv(conn: ServerConn.failed),
        readings: null,
        focus: null,
        bmcPower: PowerState.off,
      ),
      width: 220,
    );
    expect(find.text(app_locale.l10n.bmcPowerOff), findsOneWidget);

    await pumpBox(
      tester,
      ServerCardTile(
        srv: makeSrv(
          conn: ServerConn.failed,
          status: InitStatus.status
            ..err = const SSHErr(type: SSHErrType.interactiveAuth),
        ),
        readings: null,
        focus: null,
      ),
      width: 220,
    );
    expect(find.text(app_locale.l10n.authShort), findsOneWidget);

    await pumpBox(
      tester,
      ServerCardTile(
        srv: makeSrv(conn: ServerConn.connecting),
        readings: null,
        focus: null,
      ),
      width: 220,
    );
    expect(find.text(app_locale.l10n.connecting), findsOneWidget);

    await pumpBox(
      tester,
      ServerCardTile(
        srv: makeSrv(conn: ServerConn.disconnected),
        readings: null,
        focus: null,
      ),
      width: 220,
    );
    expect(find.text(libL10n.disconnected), findsOneWidget);
  });
}
