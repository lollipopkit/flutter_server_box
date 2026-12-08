import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/file/file_browser.dart';
import 'package:server_box/view/page/file/send_to.dart';
import 'package:server_box/view/page/file/server_file.dart';
import 'package:server_box/view/page/file/sftp.dart';

import '../helpers/fake_agent_health.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

class _TestServerNotifier extends ServerNotifier {
  _TestServerNotifier(this._initial);

  final ServerState _initial;
  int shellDials = 0;

  @override
  ServerState build(String serverId) => _initial;

  @override
  Future<SSHClient> ensureShellClient({VoidCallback? onSshDial}) {
    shellDials++;
    return Future.error(const SocketException('ssh unreachable'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);

  late HttpServer agent;
  late bool agentUp;
  late bool agentGranted;

  setUp(() async {
    await openTestDb();
    final prevHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prevHttp);
    MonitorLoginDevices.store = MemoryDeviceTokenStore();
    MonitorLoginDevices.resetForTest();

    agentUp = true;
    agentGranted = true;
    agent = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    agent.listen((req) async {
      if (!agentUp) {
        await req.drain<void>();
        req.response
          ..statusCode = HttpStatus.serviceUnavailable
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'error': 'down'}));
        await req.response.close();
        return;
      }
      if (await answerAgentHealth(req)) return;
      await req.drain<void>();
      final res = req.response..headers.contentType = ContentType.json;
      switch (req.uri.path) {
        case '/api/v1/login':
          res.write(jsonEncode({'token': 'tok', 'device': 'd1'}));
        case '/api/v1/capabilities':
          res.write(jsonEncode({
            'platform': 'linux',
            'version': '2.0.0',
            'access': agentGranted
                ? {'ok': true}
                : {'ok': false, 'why': 'insecure_transport'},
            'features': ['metrics', 'exec'],
          }));
        case '/api/v1/fs/list':
          res.write(jsonEncode({'entries': const []}));
        case '/api/v1/fs/roots':
          res.write(jsonEncode({'roots': const ['/']}));
        default:
          res.statusCode = HttpStatus.notFound;
          res.write(jsonEncode({'error': 'not_found'}));
      }
      await res.close();
    });
  });

  tearDown(() async {
    await agent.close(force: true);
    await closeTestDb();
  });

  Spi dualSpi({required ServerTransport preferred, String id = 'dual-file'}) =>
      Spi(
        name: 'Dual',
        id: id,
        ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
        monitorHttp: MonitorHttpCredential(
          addr: 'http://127.0.0.1:${agent.port}',
          pwd: 'pw',
        ),
        preferredTransport: preferred,
      );

  Future<ProviderContainer> pumpPage(
    WidgetTester tester, {
    required ServerState initialState,
    required _TestServerNotifier notifier,
    MonitorFileCapabilitiesProbe? probe,
  }) async {
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(initialState.spi.id).overrideWith(() => notifier),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              container = ProviderScope.containerOf(context);
              return ServerFilePage(
                args: ServerFilePageArgs(spi: initialState.spi),
                probeMonitorCapabilities: probe,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets(
    'SSH lead falls back to Monitor file browser when SSH open fails',
    (tester) async {
      final spi = dualSpi(preferred: ServerTransport.ssh);
      final initial = ServerState(spi: spi, status: InitStatus.status);
      final notifier = _TestServerNotifier(initial);

      final container = await pumpPage(
        tester,
        initialState: initial,
        notifier: notifier,
        probe: (_) async => const MonitorCapabilities(
          version: '2.0.0',
          access: MonitorAccess.granted,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(notifier.shellDials, 1);
      expect(find.byType(SftpPage), findsNothing);
      expect(find.byType(FileBrowserPage), findsOneWidget);
      final updated = container.read(serverProvider(spi.id));
      expect(updated.agentAccess?.ok, isTrue);
      expect(updated.activeTransport, ServerTransport.monitorHttp);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'SSH lead opens Monitor directly without dialling SSH when activeTransport is monitorHttp',
    (tester) async {
      final spi = dualSpi(preferred: ServerTransport.ssh, id: 'dual-file-2');
      final initial = ServerState(
        spi: spi,
        status: InitStatus.status,
        conn: ServerConn.finished,
        agentAccess: MonitorAccess.granted,
        activeTransport: ServerTransport.monitorHttp,
      );
      final notifier = _TestServerNotifier(initial);

      await pumpPage(tester, initialState: initial, notifier: notifier);
      await tester.pump(const Duration(milliseconds: 200));

      expect(notifier.shellDials, 0);
      expect(find.byType(SftpPage), findsNothing);
      expect(find.byType(FileBrowserPage), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'SSH lead stays on SftpPage error view when fallback Monitor denies access',
    (tester) async {
      final spi = dualSpi(preferred: ServerTransport.ssh, id: 'dual-file-3');
      final initial = ServerState(spi: spi, status: InitStatus.status);
      final notifier = _TestServerNotifier(initial);

      await pumpPage(
        tester,
        initialState: initial,
        notifier: notifier,
        probe: (_) async => const MonitorCapabilities(
          access: MonitorAccess.none,
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(notifier.shellDials, 1);
      expect(find.byType(SftpPage), findsOneWidget);
      expect(find.text(app_locale.l10n.serverUnreachable), findsOneWidget);
    },
  );

  testWidgets(
    'Monitor lead falls back to SftpPage when agent probe fails',
    (tester) async {
      final spi = dualSpi(
        preferred: ServerTransport.monitorHttp,
        id: 'dual-file-4',
      );
      final initial = ServerState(spi: spi, status: InitStatus.status);
      final notifier = _TestServerNotifier(initial);

      await pumpPage(
        tester,
        initialState: initial,
        notifier: notifier,
        probe: (_) async => throw const SocketException('agent down'),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(SftpPage), findsOneWidget);
      expect(notifier.shellDials, 1);
    },
  );

  testWidgets(
    'cached activeTransport=monitorHttp falls back to SftpPage when initial Monitor listing fails with transport error',
    (tester) async {
      agentUp = false;
      final spi = dualSpi(
        preferred: ServerTransport.ssh,
        id: 'dual-file-stale-monitor',
      );
      final initial = ServerState(
        spi: spi,
        status: InitStatus.status,
        conn: ServerConn.finished,
        agentAccess: MonitorAccess.granted,
        activeTransport: ServerTransport.monitorHttp,
      );
      final notifier = _TestServerNotifier(initial);

      await pumpPage(tester, initialState: initial, notifier: notifier);
      for (var i = 0; i < 10 && find.byType(SftpPage).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byType(SftpPage), findsOneWidget);
      expect(notifier.shellDials, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'serverFileRef selects MonitorFileRef when Monitor leads or activeTransport failed over to Monitor',
    (tester) async {
      final sshLead = dualSpi(
        preferred: ServerTransport.ssh,
        id: 'dual-ref-1',
      );
      final monitorLead = dualSpi(
        preferred: ServerTransport.monitorHttp,
        id: 'dual-ref-2',
      );
      final stateFailedOver = ServerState(
        spi: sshLead,
        status: InitStatus.status,
        agentAccess: MonitorAccess.granted,
        activeTransport: ServerTransport.monitorHttp,
      );
      final stateMonitorLead = ServerState(
        spi: monitorLead,
        status: InitStatus.status,
        agentAccess: MonitorAccess.granted,
      );
      final stateSshOk = ServerState(
        spi: sshLead,
        status: InitStatus.status,
        agentAccess: MonitorAccess.granted,
        activeTransport: ServerTransport.ssh,
      );

      late FileRef refFailedOver;
      late FileRef refMonitorLead;
      late FileRef refSshOk;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serverProvider(sshLead.id).overrideWith(
              () => _TestServerNotifier(stateFailedOver),
            ),
            serverProvider(monitorLead.id).overrideWith(
              () => _TestServerNotifier(stateMonitorLead),
            ),
          ],
          child: Consumer(
            builder: (_, ref, _) {
              refFailedOver = serverFileRef(ref, sshLead, '/tmp/a');
              refMonitorLead = serverFileRef(ref, monitorLead, '/tmp/b');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('ssh-ok'),
          overrides: [
            serverProvider(sshLead.id).overrideWith(
              () => _TestServerNotifier(stateSshOk),
            ),
          ],
          child: Consumer(
            builder: (_, ref, _) {
              refSshOk = serverFileRef(ref, sshLead, '/tmp/c');
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(refFailedOver, isA<MonitorFileRef>());
      expect(refMonitorLead, isA<MonitorFileRef>());
      expect(refSshOk, isA<SshFileRef>());
    },
  );
}
