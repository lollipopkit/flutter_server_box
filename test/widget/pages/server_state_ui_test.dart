import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/sensors.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/src/rust/api/bmc.dart' show CertInfo;
import 'package:server_box/view/page/server/state_ui.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    app_locale.l10n = AppLocalizationsEn();
  });

  tearDown(closeTestDb);

  Future<BuildContext> pumpThemedContext(
    WidgetTester tester, {
    required Brightness brightness,
  }) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(brightness: brightness),
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return captured;
  }

  ServerState makeState({
    ServerConn conn = ServerConn.finished,
    ServerCustom? custom,
    ServerStatus? status,
  }) {
    return ServerState(
      spi: seedSshServer(
        id: 'srv-ui',
        name: 'UiHost',
        host: '10.0.0.1',
        custom: custom,
      ),
      conn: conn,
      status: status ?? InitStatus.status,
    );
  }

  testWidgets('getLogoUrl resolves templates, GitHub links, and rejects unsafe schemes', (
    tester,
  ) async {
    final lightCtx = await pumpThemedContext(
      tester,
      brightness: Brightness.light,
    );

    // Neither per-server nor global logo configured
    expect(makeState().getLogoUrl(lightCtx), isNull);

    // Global URL with {DIST} and {BRIGHT}
    Stores.setting.serverLogoUrl.put(
      'https://github.com/org/repo/blob/main/{DIST}/{DIST}-{BRIGHT}.png',
    );
    final noDist = makeState();
    expect(noDist.getLogoUrl(lightCtx), isNull);

    final withDistStatus = InitStatus.status..more[StatusCmdType.sys] = 'ubuntu';
    final withDist = makeState(status: withDistStatus);
    expect(
      withDist.getLogoUrl(lightCtx),
      'https://raw.githubusercontent.com/org/repo/main/ubuntu/ubuntu-light.png',
    );

    // Per-server logoUrl takes precedence over global
    final customServer = makeState(
      custom: const ServerCustom(logoUrl: 'https://cdn.example.com/{BRIGHT}.svg'),
    );
    expect(
      customServer.getLogoUrl(lightCtx),
      'https://cdn.example.com/light.svg',
    );

    // Dark theme substitutes 'dark'
    final darkCtx = await pumpThemedContext(tester, brightness: Brightness.dark);
    expect(
      customServer.getLogoUrl(darkCtx),
      'https://cdn.example.com/dark.svg',
    );

    // Non-http(s) scheme is rejected
    final unsafe = makeState(
      custom: const ServerCustom(logoUrl: 'file:///etc/passwd'),
    );
    expect(unsafe.getLogoUrl(darkCtx), isNull);
  });

  test('auth, password change, and certRefusal getters match typed errors', () {
    final interactive = makeState(
      status: InitStatus.status
        ..err = const SSHErr(type: SSHErrType.interactiveAuth),
    );
    expect(interactive.needsInteractiveAuth, isTrue);
    expect(interactive.needsPasswordChange, isFalse);
    expect(interactive.certRefusal, isNull);

    final pwdChange = makeState(
      status: InitStatus.status
        ..err = const SSHErr(type: SSHErrType.passwordChangeRequired),
    );
    expect(pwdChange.needsPasswordChange, isTrue);
    expect(pwdChange.needsInteractiveAuth, isFalse);

    const cert = CertInfo(
      fingerprint: 'abcd',
      subject: 'CN=a',
      issuer: 'CN=a',
      notBefore: 0,
      notAfter: 1,
    );
    final unconfirmed = makeState(
      status: InitStatus.status
        ..err = const MonitorHttpErr(
          type: MonitorHttpErrType.certUnconfirmed,
          cert: cert,
        ),
    );
    expect(unconfirmed.certRefusal?.type, MonitorHttpErrType.certUnconfirmed);

    final changedNoCert = makeState(
      status: InitStatus.status
        ..err = const MonitorHttpErr(type: MonitorHttpErrType.certChanged),
    );
    expect(changedNoCert.certRefusal, isNull);
  });

  test('cardTopRight returns trimmed last line or null when blank', () {
    expect(makeState().cardTopRight, isNull);

    final blank = makeState(
      status: InitStatus.status..customCmds['server_card_top_right'] = ' \n  ',
    );
    expect(blank.cardTopRight, isNull);

    final multi = makeState(
      status: InitStatus.status
        ..customCmds['server_card_top_right'] = 'line1\n  42W  ',
    );
    expect(multi.cardTopRight, '42W');
  });

  testWidgets('listLine formats state, errors, custom cmd, preferred sensor, temp, and uptime', (
    tester,
  ) async {
    await pumpThemedContext(tester, brightness: Brightness.light);
    // Error overrides everything
    final withErr = makeState(
      conn: ServerConn.finished,
      status: InitStatus.status..err = const SSHErr(type: SSHErrType.auth),
    );
    expect(withErr.listLine, libL10n.viewErr);

    // Non-terminal states return null
    for (final c in [
      ServerConn.disconnected,
      ServerConn.loading,
      ServerConn.connected,
      ServerConn.connecting,
    ]) {
      expect(makeState(conn: c).listLine, isNull);
    }

    // Failed without status.err returns fail
    expect(makeState(conn: ServerConn.failed).listLine, libL10n.fail);

    // Finished with nothing returns empty
    expect(makeState(conn: ServerConn.finished).listLine, libL10n.empty);

    // Finished with temp and uptime
    final tempStatus = InitStatus.status
      ..temps.setAll({'coretemp': 51.25})
      ..more[StatusCmdType.uptime] = '3d 4h';
    expect(makeState(status: tempStatus).listLine, '51.3°C | 3d 4h');

    // Preferred sensor device overrides temps.first
    final sensorStatus = InitStatus.status
      ..temps.setAll({'coretemp': 51.25})
      ..sensors.add(
        const SensorItem(
          device: 'nvme-pci',
          adapter: SensorAdaptor(SensorAdaptor.pciRaw),
          details: {'Composite': '38.5°C (high = +80°C)'},
        ),
      )
      ..more[StatusCmdType.uptime] = '1d';
    final withPrefer = makeState(
      custom: const ServerCustom(preferTempDev: 'nvme-pci'),
      status: sensorStatus,
    );
    expect(withPrefer.listLine, '38.5°C | 1d');

    // Custom cardTopRight overrides temperature
    final withCustomCmd = makeState(
      status: InitStatus.status
        ..temps.setAll({'coretemp': 60.0})
        ..customCmds['server_card_top_right'] = 'OK'
        ..more[StatusCmdType.uptime] = '2h',
    );
    expect(withCustomCmd.listLine, 'OK | 2h');
  });
}
