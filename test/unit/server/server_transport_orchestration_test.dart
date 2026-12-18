import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fake_async/fake_async.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/lifecycle.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/script.dart' as ffi;
import 'package:server_box/view/page/server/detail/info_card.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    await initRustLibForTest();
    tempDir = await Directory.systemTemp.createTemp('sbm-transport-orch-');
    Paths.doc = tempDir.path;
  });

  tearDownAll(() async => tempDir.delete(recursive: true));

  setUp(() async {
    final prevHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prevHttp);
    MonitorLoginDevices.store = MemoryDeviceTokenStore();
    MonitorLoginDevices.resetForTest();
    SqliteDb.openInMemory();
    await Stores.init();
    TryLimiter.clear();
  });

  tearDown(() async {
    await RouteDialService.resetPoolsForTesting();
    await getIt.reset();
    await SqliteDb.close();
  });

  group('ServerNotifier _ensureExec failover', () {
    late HttpServer agent;
    late bool capabilitiesFails;
    late bool capabilitiesGranted;

    setUp(() async {
      capabilitiesFails = false;
      capabilitiesGranted = true;
      agent = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      agent.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        final res = req.response..headers.contentType = ContentType.json;
        switch (req.uri.path) {
          case '/api/v1/login':
            res.write(jsonEncode({'token': 'tok', 'device': 'd1'}));
          case '/api/v1/capabilities':
            if (capabilitiesFails) {
              res.statusCode = HttpStatus.serviceUnavailable;
              res.write(jsonEncode({'error': 'unavailable'}));
            } else {
              res.write(jsonEncode({
                'features': <String>[],
                'access': capabilitiesGranted
                    ? {'ok': true}
                    : {'ok': false, 'why': 'insecure_transport'},
              }));
            }
          default:
            res.statusCode = HttpStatus.notFound;
            res.write(jsonEncode({'error': 'not_found'}));
        }
        await res.close();
      });
    });

    tearDown(() async => agent.close(force: true));

    Spi seedDual({required ServerTransport preferred}) => seedDualServer(
      name: 'dual',
      id: 'dual',
      host: '10.0.0.1',
      port: 22,
      user: 'root',
      monitorUrl: 'http://127.0.0.1:${agent.port}',
      monitorPwd: 'pw',
      monitorFirst: preferred == ServerTransport.monitorHttp,
    );

    test('falls back from Monitor HTTP lead to SSH and invokes onSshDial', () async {
      capabilitiesFails = true;
      final spi = seedDual(preferred: ServerTransport.monitorHttp);

      final fakeClient = _FakeSshClient();
      var dialCalls = 0;
      var onSshDialCalls = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                dialCalls++;
                return fakeClient;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final exec = await container
          .read(serverProvider(spi.id).notifier)
          .ensureExec(onSshDial: () => onSshDialCalls++);

      expect(exec, isA<SshExec>());
      expect((exec as SshExec).client, same(fakeClient));
      expect(dialCalls, 1);
      expect(onSshDialCalls, 1);
    });

    test('falls back from SSH lead to Monitor HTTP when SSH dial fails', () async {
      capabilitiesFails = false;
      final spi = seedDual(preferred: ServerTransport.ssh);

      var onSshDialCalls = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                throw const SocketException('ssh refused');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final exec = await container
          .read(serverProvider(spi.id).notifier)
          .ensureExec(onSshDial: () => onSshDialCalls++);

      expect(exec, isA<MonitorExec>());
      expect(onSshDialCalls, 1);
    });

    test('falls back from Monitor HTTP lead to SSH when agent refuses remote access', () async {
      capabilitiesGranted = false;
      final spi = seedDual(preferred: ServerTransport.monitorHttp);

      final fakeClient = _FakeSshClient();
      var dialCalls = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                dialCalls++;
                return fakeClient;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final exec = await container
          .read(serverProvider(spi.id).notifier)
          .ensureExec();

      expect(exec, isA<SshExec>());
      expect(dialCalls, 1);
      expect(container.read(serverProvider(spi.id)).agentAccess?.ok, isFalse);
    });

    test('ensureExec throws ServerChangedConcurrently instead of falling back when superseded', () async {
      final spi = seedDual(preferred: ServerTransport.ssh);

      final gate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                await gate.future;
                throw const SocketException('stale ssh failed');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      final pending = notifier.ensureExec();
      notifier.closeConnection();
      gate.complete();

      await expectLater(pending, throwsA(isA<ServerChangedConcurrently>()));
    });

    test('SpiRouteQuery.routeSignatureOf detects toggling fallback route enable flags', () {
      final both = dualServerFixture(
        name: 'dual',
        id: 'dual',
        host: '10.0.0.1',
        port: 22,
        user: 'root',
        monitorUrl: 'http://127.0.0.1:${agent.port}',
        monitorPwd: 'pw',
      );
      final monOff = dualServerFixture(
        name: 'dual',
        id: 'dual',
        host: '10.0.0.1',
        port: 22,
        user: 'root',
        monitorUrl: 'http://127.0.0.1:${agent.port}',
        monitorPwd: 'pw',
        monitorEnabled: false,
      );
      final sshOff = dualServerFixture(
        name: 'dual',
        id: 'dual',
        host: '10.0.0.1',
        port: 22,
        user: 'root',
        monitorUrl: 'http://127.0.0.1:${agent.port}',
        monitorPwd: 'pw',
        sshEnabled: false,
      );
      final sigBoth = SpiRouteQuery.routeSignatureOf(
        both.spi,
        nodesById: both.nodesById,
        credentialsById: both.credentialsById,
      );
      expect(
        SpiRouteQuery.routeSignatureOf(
          monOff.spi,
          nodesById: monOff.nodesById,
          credentialsById: monOff.credentialsById,
        ),
        isNot(sigBoth),
      );
      expect(
        SpiRouteQuery.routeSignatureOf(
          sshOff.spi,
          nodesById: sshOff.nodesById,
          credentialsById: sshOff.credentialsById,
        ),
        isNot(sigBoth),
      );
    });

    test('ensureExec probes half-open SSH client past liveness window and falls back to Monitor', () async {
      final spi = seedDual(preferred: ServerTransport.ssh);

      var now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      final staleClient = _FakeSshClient();
      var dialCount = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              clock: () => now,
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                dialCount++;
                if (dialCount == 1) return staleClient;
                throw const SocketException('ssh unreachable after half-open');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      // First call connects SSH and marks it freshly verified.
      expect(await notifier.ensureExec(), isA<SshExec>());
      expect(dialCount, 1);
      expect(staleClient.pingCalls, 0);

      // Within the liveness window, reusing the client skips ping.
      now = now.add(const Duration(seconds: 1));
      expect(await notifier.ensureExec(), isA<SshExec>());
      expect(staleClient.pingCalls, 0);

      // Past the liveness window, a half-open client failing ping is closed,
      // reconnect fails, and ensureExec falls back to MonitorExec.
      staleClient.pingFails = true;
      now = now.add(ServerNotifier.sshLivenessWindow + const Duration(seconds: 1));
      final exec = await notifier.ensureExec();
      expect(staleClient.pingCalls, 1);
      expect(staleClient.isClosed, isTrue);
      expect(dialCount, 2);
      expect(exec, isA<MonitorExec>());
      expect(
        container.read(serverProvider(spi.id)).activeTransport,
        ServerTransport.monitorHttp,
      );
    });

    test('ServerState transportLabel and transportBadge reflect effectiveTransport without SSH vX.Y', () {
      final spi = seedDual(preferred: ServerTransport.ssh);
      final onMonitor = ServerState(
        spi: spi,
        status: InitStatus.status,
        agentVersion: '2.0.0',
        activeTransport: ServerTransport.monitorHttp,
      );
      expect(onMonitor.effectiveTransport, ServerTransport.monitorHttp);
      expect(onMonitor.transportLabel, 'monitor');
      expect(onMonitor.transportBadge, 'monitor v2.0.0');

      final onSsh = onMonitor.copyWith(activeTransport: ServerTransport.ssh);
      expect(onSsh.effectiveTransport, ServerTransport.ssh);
      expect(onSsh.transportLabel, 'SSH');
      expect(onSsh.transportBadge, 'SSH');
    });

    test('rethrows when single-transport SSH server fails without fallback', () async {
      final spi = seedSshServer(name: 'ssh-only', id: 'ssh-only', host: '10.0.0.2');

      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                throw const SocketException('unreachable');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      await expectLater(
        container.read(serverProvider(spi.id).notifier).ensureExec(),
        throwsA(isA<SocketException>()),
      );
    });

    test('ensureShellClient throws ServerChangedConcurrently when superseded', () async {
      final spi = seedSshServer(name: 'edit-race', id: 'edit-race', host: '10.0.0.3');

      final gate = Completer<void>();
      final fakeClient = _FakeSshClient();
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                await gate.future;
                return fakeClient;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      Stores.setting.maxRetryCount.put(1);
      final notifier = container.read(serverProvider(spi.id).notifier);
      final pending = notifier.ensureShellClient();
      // Disconnect bumps _operationGeneration while the dial is in flight.
      notifier.closeConnection();
      gate.complete();

      await expectLater(pending, throwsA(isA<ServerChangedConcurrently>()));
      expect(fakeClient.isClosed, isTrue);
      expect(TryLimiter.canTry('${spi.id}#shell'), isTrue);
    });

    test('a superseded dial that fails throws ServerChangedConcurrently', () async {
      final spi = seedSshServer(name: 'edit-fail', id: 'edit-fail', host: '10.0.0.4');

      final gate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                await gate.future;
                throw const SocketException('unreachable');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      Stores.setting.maxRetryCount.put(1);
      final notifier = container.read(serverProvider(spi.id).notifier);
      final pending = notifier.ensureShellClient();
      notifier.closeConnection();
      gate.complete();

      await expectLater(pending, throwsA(isA<ServerChangedConcurrently>()));
      expect(TryLimiter.canTry('${spi.id}#shell'), isTrue);
    });
  });

  group('ServerNotifier _refreshStatusSsh', () {
    test(
      'interactive Retry after segments failure reuses open client and reinstalls script',
      () async {
        final spi = seedSshServer(
          name: 'retry-box',
          id: 'retry-box',
          host: '10.0.0.10',
          customSystemType: SystemType.linux,
        );

        final client = _FakeSshClient(statusOutputs: ['', _segment('time', '1710000000')]);
        var dialCount = 0;
        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(
                sshClientFactory: (
                  spi, {
                  required timeout,
                  onKeyboardInteractive,
                  unattended,
                }) async {
                  dialCount++;
                  return client;
                },
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final notifier = container.read(serverProvider(spi.id).notifier);

        // First poll connects, installs script, and fails on empty segments
        // while leaving the SSH client open (closeClient: false).
        await notifier.refresh();
        final afterFail = container.read(serverProvider(spi.id));
        expect(dialCount, 1);
        expect(client.installCount, 1);
        expect(afterFail.conn, ServerConn.failed);
        expect(afterFail.client, same(client));
        expect(afterFail.client!.isClosed, isFalse);
        expect(
          afterFail.status.err,
          isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.segments),
        );

        // Interactive Retry raises conn to connecting before _refreshStatusSsh.
        // It must still reinstall the script and reach finished without wedging
        // or opening a second SSH client.
        final retryFuture = notifier.refresh(interactive: true);
        // Pump a single frame so `SchedulerBinding.instance.endOfFrame` completes.
        SchedulerBinding.instance.handleBeginFrame(Duration.zero);
        SchedulerBinding.instance.handleDrawFrame();
        await retryFuture;

        final afterRetry = container.read(serverProvider(spi.id));
        expect(dialCount, 1, reason: 'reuses the open SSH client');
        expect(client.installCount, 2, reason: 'reinstalls because _scriptWritten was cleared');
        expect(afterRetry.conn, ServerConn.finished);
        expect(afterRetry.status.err, isNull);
      },
    );

    test('the first poll detects the platform even after the script was written', () async {
      final spi = seedSshServer(
        name: 'bsd-box',
        id: 'bsd-box',
        host: '10.0.0.12',
        customSystemType: SystemType.bsd,
      );

      final client = _FakeSshClient(statusOutputs: [_segment('time', '1710000000')]);
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async => client,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      // Written before any poll, which has not yet detected the platform.
      await notifier.ensureScriptExec();
      expect(client.installCount, 1);
      expect(container.read(serverProvider(spi.id)).status.system, isNot(SystemType.bsd));

      await notifier.refresh();
      expect(container.read(serverProvider(spi.id)).status.system, SystemType.bsd);
      expect(client.installCount, 1, reason: 'already written for the override');

      // An override edited on the open connection is written and detected again.
      final current = container.read(serversProvider).servers[spi.id]!;
      final linux = sshServerFixture(
        name: 'bsd-box',
        id: 'bsd-box',
        host: '10.0.0.12',
        customSystemType: SystemType.linux,
      );
      await container.read(serversProvider.notifier).save(
        current,
        linux.spi,
        ownedCredentials: linux.credentials,
        ownedNodes: linux.nodes,
      );
      await pumpEventQueue();
      expect(client.installCount, 2);
      await notifier.refresh();
      expect(container.read(serverProvider(spi.id)).status.system, SystemType.linux);
      expect(client.installCount, 2);
    });

    test('non-interactive keyboard-interactive refusal preserves cause and skips TryLimiter', () async {
      Stores.setting.maxRetryCount.put(1);
      final spi = seedSshServer(name: 'ki-box', id: 'ki-box', host: '10.0.0.11');

      final authErr = SSHAuthFailError('keyboard-interactive required');
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                await onKeyboardInteractive?.call(
                  spi,
                  SSHUserInfoRequest('2FA', '', const []),
                  DialCancel(),
                );
                throw authErr;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      await container.read(serverProvider(spi.id).notifier).refresh();
      final s = container.read(serverProvider(spi.id));
      expect(s.conn, ServerConn.failed);
      expect(
        s.status.err,
        isA<SSHErr>()
            .having((e) => e.type, 'type', SSHErrType.interactiveAuth)
            .having((e) => e.cause, 'cause', same(authErr)),
      );
      expect(TryLimiter.canTry(spi.id), isTrue);
    });

    test('stale generation connect failure is discarded after server edit', () async {
      Stores.setting.maxRetryCount.put(1);
      final spi = seedSshServer(name: 'stale-box', id: 'stale-box', host: '10.0.0.12');

      final gate = Completer<void>();
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                await gate.future;
                throw const SocketException('old host failed');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      final oldRefresh = notifier.refresh();
      // Edit address -> bumps _operationGeneration and disconnects.
      final current = container.read(serversProvider).servers[spi.id]!;
      final edited = sshServerFixture(
        name: 'stale-box',
        id: 'stale-box',
        host: '10.0.0.99',
      );
      await container.read(serversProvider.notifier).save(
        current,
        edited.spi,
        ownedCredentials: edited.credentials,
        ownedNodes: edited.nodes,
      );
      gate.complete();
      await oldRefresh;

      final s = container.read(serverProvider(spi.id));
      expect(s.conn, ServerConn.disconnected);
      expect(s.status.err, isNull);
      expect(TryLimiter.canTry(spi.id), isTrue);
    });
  });

  group('ServerNotifier status failover and primary cooldown', () {
    late HttpServer agent;
    late bool metricsFails;
    late int metricsCalls;
    late int capabilitiesCalls;

    setUp(() async {
      metricsFails = false;
      metricsCalls = 0;
      capabilitiesCalls = 0;
      agent = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      agent.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        final res = req.response..headers.contentType = ContentType.json;
        switch (req.uri.path) {
          case '/api/v1/login':
            res.write(jsonEncode({'token': 'tok', 'device': 'd1'}));
          case '/api/v1/metrics':
            metricsCalls++;
            if (metricsFails) {
              res.statusCode = HttpStatus.serviceUnavailable;
              res.write(jsonEncode({'error': 'unavailable'}));
            } else {
              res.write(jsonEncode({
                'timestamp': '2026-06-01T12:00:00Z',
                'server_name': 'dual-host',
                'cpu_usage': 12.5,
                'memory': {
                  'total': 1024,
                  'used': 256,
                  'free': 768,
                  'usage_percent': 25.0,
                },
                'swap': {'total': 0, 'used': 0, 'usage_percent': 0.0},
                'disk': {
                  'total': 1024,
                  'used': 512,
                  'free': 512,
                  'usage_percent': 50.0,
                },
                'network': {'rx_bytes': 100, 'tx_bytes': 200},
              }));
            }
          case '/api/v1/capabilities':
            capabilitiesCalls++;
            if (metricsFails) {
              res.statusCode = HttpStatus.serviceUnavailable;
              res.write(jsonEncode({'error': 'unavailable'}));
            } else {
              res.write(jsonEncode({
                'platform': 'linux',
                'version': '2.0.0',
                'access': {'ok': true},
                'features': ['metrics', 'exec'],
              }));
            }
          case '/api/v1/metrics/history':
            res.write('[]');
          default:
            res.statusCode = HttpStatus.notFound;
            res.write(jsonEncode({'error': 'not_found'}));
        }
        await res.close();
      });
    });

    tearDown(() async => agent.close(force: true));

    Spi seedDualStatus({required ServerTransport preferred}) => seedDualServer(
      name: 'dual-status',
      id: 'dual-status',
      host: '10.0.0.1',
      port: 22,
      user: 'root',
      monitorUrl: 'http://127.0.0.1:${agent.port}',
      monitorPwd: 'pw',
      monitorFirst: preferred == ServerTransport.monitorHttp,
      customSystemType: SystemType.linux,
    );

    test(
      'SSH lead falls back to Monitor, populates agentAccess, respects cooldown, and re-probes after cooldown or interactive retry',
      () async {
        Stores.setting.maxRetryCount.put(1);
        final spi = seedDualStatus(preferred: ServerTransport.ssh);

        var now = DateTime.utc(2026, 6, 1, 12, 0, 0);
        var sshFails = true;
        var sshDialCalls = 0;
        final sshClient = _FakeSshClient(
          statusOutputs: [_segment('time', '1710000000')],
        );
        final observedConns = <ServerConn>[];

        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(
                clock: () => now,
                sshClientFactory: (
                  spi, {
                  required timeout,
                  onKeyboardInteractive,
                  unattended,
                }) async {
                  sshDialCalls++;
                  if (sshFails) {
                    throw const SocketException('jump host unreachable');
                  }
                  return sshClient;
                },
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);
        container.listen(
          serverProvider(spi.id).select((s) => s.conn),
          (_, next) => observedConns.add(next),
        );

        final notifier = container.read(serverProvider(spi.id).notifier);

        // 1. Primary SSH fails -> falls back to Monitor without tripping TryLimiter.
        await notifier.refresh();
        var state = container.read(serverProvider(spi.id));
        expect(sshDialCalls, 1);
        expect(metricsCalls, 1);
        expect(capabilitiesCalls, 1);
        expect(state.conn, ServerConn.finished);
        expect(state.canViewDetails, isTrue);
        expect(state.activeTransport, ServerTransport.monitorHttp);
        expect(state.agentAccess?.ok, isTrue);
        expect(state.agentVersion, '2.0.0');
        expect(TryLimiter.canTry(spi.id), isTrue);

        // 2. Within cooldown, background polls and ensureExec stay on Monitor without dialling SSH.
        now = now.add(const Duration(seconds: 30));
        await notifier.refresh();
        expect(sshDialCalls, 1, reason: 'cooldown skips dead SSH primary');
        expect(metricsCalls, 2);

        final execDuringCooldown = await notifier.ensureExec();
        expect(execDuringCooldown, isA<MonitorExec>());
        expect(sshDialCalls, 1, reason: 'ensureExec follows active cooldown');

        // 3. After cooldown expires, SSH is re-probed without flickering finished -> connecting.
        observedConns.clear();
        now = now.add(ServerNotifier.primaryRetryCooldown);
        await notifier.refresh();
        state = container.read(serverProvider(spi.id));
        expect(sshDialCalls, 2);
        expect(state.conn, ServerConn.finished);
        expect(state.activeTransport, ServerTransport.monitorHttp);
        expect(
          observedConns,
          isNot(contains(ServerConn.connecting)),
          reason: 'background primary re-probe keeps card in finished state',
        );

        // 4. Interactive Retry immediately resets cooldown and recovers SSH primary.
        sshFails = false;
        final retry = notifier.refresh(interactive: true);
        SchedulerBinding.instance.handleBeginFrame(Duration.zero);
        SchedulerBinding.instance.handleDrawFrame();
        await retry;
        state = container.read(serverProvider(spi.id));
        expect(sshDialCalls, 3);
        expect(state.conn, ServerConn.finished);
        expect(state.activeTransport, ServerTransport.ssh);
        expect(state.client, same(sshClient));
      },
    );

    test('Monitor lead falls back to SSH when agent is unreachable', () async {
      Stores.setting.maxRetryCount.put(1);
      metricsFails = true;
      final spi = seedDualStatus(preferred: ServerTransport.monitorHttp);

      var sshDialCalls = 0;
      final sshClient = _FakeSshClient(
        statusOutputs: [_segment('time', '1710000000')],
      );
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                sshDialCalls++;
                return sshClient;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      await notifier.refresh();

      final state = container.read(serverProvider(spi.id));
      expect(metricsCalls, greaterThanOrEqualTo(1));
      expect(sshDialCalls, 1);
      expect(state.conn, ServerConn.finished);
      expect(state.activeTransport, ServerTransport.ssh);
      expect(state.client, same(sshClient));
      expect(TryLimiter.canTry(spi.id), isTrue);
    });

    test('falling back during cooldown switches back to primary if fallback fails', () async {
      final spi = seedDualStatus(preferred: ServerTransport.ssh);

      var now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      var sshFails = true;
      var sshDialCalls = 0;
      final sshClient = _FakeSshClient(
        statusOutputs: [_segment('time', '1710000000')],
      );

      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              clock: () => now,
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                sshDialCalls++;
                if (sshFails) throw const SocketException('ssh down');
                return sshClient;
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      await notifier.refresh();
      expect(container.read(serverProvider(spi.id)).activeTransport, ServerTransport.monitorHttp);
      expect(sshDialCalls, 1);

      // Inside cooldown, Monitor goes down and SSH is back up -> recovers immediately.
      now = now.add(const Duration(seconds: 10));
      metricsFails = true;
      sshFails = false;
      await notifier.refresh();

      final state = container.read(serverProvider(spi.id));
      expect(sshDialCalls, 2);
      expect(state.conn, ServerConn.finished);
      expect(state.activeTransport, ServerTransport.ssh);
    });

    test('recordActiveTransport clears latencyMs only when activeTransport changes', () async {
      final spi = seedDualStatus(preferred: ServerTransport.ssh);

      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async => throw const SocketException('ssh down'),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      // No state may show the fallback's sample under the primary's badge,
      // not even between the sample and the end of the refresh.
      final published = <(int?, ServerTransport)>[];
      container.listen(
        serverProvider(spi.id),
        (_, next) => published.add((next.latencyMs, next.effectiveTransport)),
      );
      // Primary SSH fails -> Monitor fallback records activeTransport + latencyMs.
      await notifier.refresh();
      expect(
        published.where((p) => p.$1 != null).map((p) => p.$2).toSet(),
        {ServerTransport.monitorHttp},
      );
      final onMonitor = container.read(serverProvider(spi.id));
      expect(onMonitor.activeTransport, ServerTransport.monitorHttp);
      expect(onMonitor.latencyMs, isNotNull);
      final monitorLatency = onMonitor.latencyMs;

      // Reporting the same active transport keeps existing latencyMs intact.
      notifier.recordActiveTransport(spi, ServerTransport.monitorHttp);
      expect(container.read(serverProvider(spi.id)).latencyMs, monitorLatency);

      // Switching active transport clears the previous transport's latencyMs.
      notifier.recordActiveTransport(spi, ServerTransport.ssh);
      final switched = container.read(serverProvider(spi.id));
      expect(switched.activeTransport, ServerTransport.ssh);
      expect(switched.latencyMs, isNull);
    });

    test(
      'failed _connectSsh in _refreshStatus does not close a newer client installed by ensureShellClient',
      () async {
        final spi = seedSshServer(name: 'race-client', id: 'race-client', host: '10.0.0.15');

        final refreshGate = Completer<void>();
        final healthyClient = _FakeSshClient();
        var dialCall = 0;

        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(
                sshClientFactory: (
                  spi, {
                  required timeout,
                  onKeyboardInteractive,
                  unattended,
                }) async {
                  dialCall++;
                  if (dialCall == 1) {
                    await refreshGate.future;
                    throw const SocketException('stale refresh dial failed');
                  }
                  return healthyClient;
                },
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final notifier = container.read(serverProvider(spi.id).notifier);
        final pendingRefresh = notifier.refresh();
        // While refresh's SSH dial is in flight, ensureShellClient dials and adopts a healthy client.
        final adopted = await notifier.ensureShellClient();
        expect(adopted, same(healthyClient));
        expect(container.read(serverProvider(spi.id)).client, same(healthyClient));

        refreshGate.complete();
        await pendingRefresh;

        expect(
          healthyClient.isClosed,
          isFalse,
          reason: 'a failed refresh dial that never adopted a client must not close an unrelated live client',
        );
        expect(container.read(serverProvider(spi.id)).client, same(healthyClient));
      },
    );

    test(
      'failed reconnect in _refreshStatus clears a closed pre-dial client from state',
      () async {
        final spi = seedSshServer(
          name: 'closed-pre-dial',
          id: 'closed-pre-dial',
          host: '10.0.0.16',
        );

        final oldClient = _FakeSshClient();
        var dialCall = 0;

        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(
                sshClientFactory: (
                  spi, {
                  required timeout,
                  onKeyboardInteractive,
                  unattended,
                }) async {
                  dialCall++;
                  if (dialCall == 1) return oldClient;
                  throw const SocketException('reconnect failed');
                },
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final notifier = container.read(serverProvider(spi.id).notifier);
        expect(await notifier.ensureShellClient(), same(oldClient));
        expect(container.read(serverProvider(spi.id)).client, same(oldClient));

        // Simulate the connection dropping underneath without clearing state.client.
        oldClient.close();
        expect(container.read(serverProvider(spi.id)).client?.isClosed, isTrue);

        await notifier.refresh();

        expect(dialCall, 2);
        expect(container.read(serverProvider(spi.id)).conn, ServerConn.failed);
        expect(
          container.read(serverProvider(spi.id)).client,
          isNull,
          reason: 'a closed pre-dial client must be cleared so listeners such as port forwards tear down',
        );
      },
    );

    test('a dismissed SSH prompt neither fails over nor counts an attempt', () async {
      Stores.setting.maxRetryCount.put(1);
      final spi = seedDualStatus(preferred: ServerTransport.ssh);
      const cancelled = SSHErr(
        type: SSHErrType.noPrivateKey,
        cause: SshAuthCancelled(),
      );

      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async => throw cancelled,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);
      final notifier = container.read(serverProvider(spi.id).notifier);

      await notifier.refresh();
      final state = container.read(serverProvider(spi.id));
      expect(metricsCalls, 0);
      expect(state.conn, ServerConn.failed);
      expect(state.activeTransport, isNull);
      expect(state.status.err, same(cancelled));
      expect(isSshAuthCancelled(state.status.err!), isTrue);
      expect(TryLimiter.canTry(spi.id), isTrue);

      await expectLater(
        notifier.ensureShellClient(),
        throwsA(predicate(isSshAuthCancelled)),
      );
      expect(TryLimiter.canTry('${spi.id}#shell'), isTrue);
    });

    test('TryLimiter counts only once when both primary and fallback fail', () async {
      Stores.setting.maxRetryCount.put(2);
      metricsFails = true;
      final spi = seedDualStatus(preferred: ServerTransport.ssh);

      var sshDialCalls = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                sshDialCalls++;
                throw const SocketException('ssh down');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);

      // First dual failure consumes 1 attempt, leaving 1 remaining.
      await notifier.refresh();
      expect(sshDialCalls, 1);
      expect(container.read(serverProvider(spi.id)).conn, ServerConn.failed);
      expect(container.read(serverProvider(spi.id)).status.err, isA<SSHErr>());
      expect(TryLimiter.canTry(spi.id), isTrue);

      // Second dual failure consumes the 2nd attempt and trips TryLimiter.
      await notifier.refresh();
      expect(sshDialCalls, 2);
      expect(TryLimiter.canTry(spi.id), isFalse);

      // Third poll is blocked by TryLimiter.
      await notifier.refresh();
      expect(sshDialCalls, 2);
    });

    test(
      'non-interactive SSH keyboard-interactive failure with failed Monitor preserves interactiveAuth and skips TryLimiter',
      () async {
        Stores.setting.maxRetryCount.put(1);
        metricsFails = true;
        final spi = seedDualStatus(preferred: ServerTransport.ssh);

        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(
                sshClientFactory: (
                  spi, {
                  required timeout,
                  onKeyboardInteractive,
                  unattended,
                }) async {
                  await onKeyboardInteractive?.call(
                    spi,
                    SSHUserInfoRequest('2FA', '', const []),
                    DialCancel(),
                  );
                  throw SSHAuthFailError('2FA required');
                },
              ),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        await container.read(serverProvider(spi.id).notifier).refresh();
        final state = container.read(serverProvider(spi.id));
        expect(state.conn, ServerConn.failed);
        expect(
          state.status.err,
          isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.interactiveAuth),
        );
        expect(TryLimiter.canTry(spi.id), isTrue);
      },
    );
  });

  group('ServerConnections', () {
    test('filters manualDisconnected, interactiveAuth, passwordChangeRequired, !autoConnect, and onlyFailed', () async {
      final sAuto = seedSshServer(name: 'auto', id: 's-auto', host: '10.0.0.1');
      final sManual = seedSshServer(name: 'manual', id: 's-manual', host: '10.0.0.2');
      final sNoAuto = seedSshServer(
        name: 'noauto',
        id: 's-noauto',
        host: '10.0.0.3',
        autoConnect: false,
      );
      final sInter = seedSshServer(name: 'inter', id: 's-inter', host: '10.0.0.4');
      final sPwChg = seedSshServer(name: 'pwchg', id: 's-pwchg', host: '10.0.0.5');
      final sFailed = seedSshServer(name: 'failed', id: 's-failed', host: '10.0.0.6');

      final calls = <(String, bool)>[];
      final notifiers = <String, _RecordingServerNotifier>{};
      final container = ProviderContainer(
        overrides: [
          for (final id in [
            sAuto.id,
            sManual.id,
            sNoAuto.id,
            sInter.id,
            sPwChg.id,
            sFailed.id,
          ])
            serverProvider(id).overrideWith(() {
              final n = _RecordingServerNotifier(id, calls);
              notifiers[id] = n;
              return n;
            }),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      // Seed per-server states (touch each family provider so overrides instantiate).
      for (final id in [sInter.id, sPwChg.id, sFailed.id]) {
        container.read(serverProvider(id));
      }
      container.read(serversProvider.notifier).markManualDisconnected(sManual.id);
      notifiers[sInter.id]!.seed(
        conn: ServerConn.failed,
        err: const SSHErr(type: SSHErrType.interactiveAuth, message: 'ki'),
      );
      notifiers[sPwChg.id]!.seed(
        conn: ServerConn.failed,
        err: const SSHErr(type: SSHErrType.passwordChangeRequired, message: 'pw'),
      );
      notifiers[sFailed.id]!.seed(
        conn: ServerConn.failed,
        err: const SSHErr(type: SSHErrType.connect, message: 'down'),
      );
      Stores.setting.maxRetryCount.put(1);
      TryLimiter.inc(sFailed.id);
      expect(TryLimiter.canTry(sFailed.id), isFalse);

      final conns = container.read(serverConnectionsProvider);

      // Full refresh: only sAuto and sFailed should run.
      await conns.refresh();
      expect(
        calls.map((e) => e.$1).toSet(),
        {sAuto.id, sFailed.id},
      );
      expect(calls.every((e) => e.$2 == false), isTrue);

      // onlyFailed: only sFailed runs, and its TryLimiter is reset.
      calls.clear();
      await conns.refresh(onlyFailed: true);
      expect(calls, [(sFailed.id, false)]);
      expect(TryLimiter.canTry(sFailed.id), isTrue);

      // Single-server interactive refresh clears manualDisconnectedIds.
      calls.clear();
      await conns.refresh(spi: sManual);
      expect(calls, [(sManual.id, true)]);
      expect(
        container.read(serversProvider).manualDisconnectedIds,
        isNot(contains(sManual.id)),
      );

      // connectAll refreshes every server and clears manualDisconnectedIds.
      calls.clear();
      container.read(serversProvider.notifier).markManualDisconnected(sManual.id);
      await conns.connectAll();
      expect(
        calls.map((e) => e.$1).toSet(),
        {sAuto.id, sManual.id, sNoAuto.id, sInter.id, sPwChg.id, sFailed.id},
      );
      expect(container.read(serversProvider).manualDisconnectedIds, isEmpty);
    });

    test('startAutoRefresh and stopAutoRefresh honour timer generation guards', () {
      final listInterfaces = ServerConnections.listInterfaces;
      addTearDown(() => ServerConnections.listInterfaces = listInterfaces);
      // A real interface list is I/O fake time never completes.
      ServerConnections.listInterfaces = () async => const [];
      fakeAsync((async) {
        Stores.setting.serverStatusUpdateInterval.put(3);
        final spi = seedSshServer(name: 'poll', id: 'poll', host: '10.0.0.20');

        final calls = <(String, bool)>[];
        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => _RecordingServerNotifier(spi.id, calls),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final conns = container.read(serverConnectionsProvider);
        conns.startAutoRefresh();
        async.elapse(const Duration(seconds: 3));
        expect(calls, hasLength(1));

        async.elapse(const Duration(seconds: 3));
        expect(calls, hasLength(2));

        // Stopping cancels the pending timer and bumps generation.
        conns.stopAutoRefresh();
        async.elapse(const Duration(seconds: 10));
        expect(calls, hasLength(2));
      });
    });

    test('startAutoRefresh keeps polling connected servers while slow offline dials are in flight', () {
      final listInterfaces = ServerConnections.listInterfaces;
      addTearDown(() => ServerConnections.listInterfaces = listInterfaces);
      ServerConnections.listInterfaces = () async => const [];
      fakeAsync((async) {
        Stores.setting.serverStatusUpdateInterval.put(3);
        final fastSpi = seedSshServer(name: 'pve', id: 'pve', host: '10.0.0.21');
        final slowSpi = seedSshServer(name: 'offline', id: 'offline', host: '10.0.0.22');
        final hang = Completer<void>();
        final fastCalls = <int>[];
        final slowCalls = <int>[];

        final container = ProviderContainer(
          overrides: [
            serverProvider(fastSpi.id).overrideWith(
              () => _ConnectedPollNotifier(fastSpi.id, fastCalls),
            ),
            serverProvider(slowSpi.id).overrideWith(
              () => _HangingDialNotifier(slowSpi.id, slowCalls, hang.future),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final conns = container.read(serverConnectionsProvider);
        conns.startAutoRefresh();

        async.elapse(const Duration(seconds: 3));
        expect(fastCalls, hasLength(1));
        expect(slowCalls, hasLength(1));

        // Next 3s ticks still poll the connected fast server on cadence while
        // the hanging offline dial is coalesced with zero duplicate dials.
        async.elapse(const Duration(seconds: 3));
        expect(fastCalls, hasLength(2));
        expect(slowCalls, hasLength(1));

        async.elapse(const Duration(seconds: 3));
        expect(fastCalls, hasLength(3));
        expect(slowCalls, hasLength(1));

        conns.stopAutoRefresh();
        hang.complete();
        async.flushMicrotasks();
      });
    });
  });

  group('ServerLifecycle', () {
    test('beforeDelete drains re-entrantly registered hooks and skips unregistered ones', () async {
      final lifecycle = ServerLifecycle();
      final order = <String>[];
      late void Function() unregisterThird;

      lifecycle.onBeforeDelete((id) async {
        order.add('first:$id');
        // Register a new hook while draining and unregister a pending one.
        lifecycle.onBeforeDelete((id) async {
          order.add('dynamic:$id');
        });
        unregisterThird();
      });
      unregisterThird = lifecycle.onBeforeDelete((id) async {
        order.add('removed:$id');
      });

      await lifecycle.beforeDelete('srv-1');
      expect(order, ['first:srv-1', 'dynamic:srv-1']);
    });

    test('beginDelete reference-counts concurrent deletes with idempotent disposer', () {
      final lifecycle = ServerLifecycle();
      expect(lifecycle.isDeleting('a'), isFalse);

      final done1 = lifecycle.beginDelete('a');
      final done2 = lifecycle.beginDelete('a');
      expect(lifecycle.isDeleting('a'), isTrue);

      done1();
      done1(); // idempotent
      expect(lifecycle.isDeleting('a'), isTrue);

      done2();
      expect(lifecycle.isDeleting('a'), isFalse);
    });

    test('requestRefresh no-ops before registration and respects unregister identity', () async {
      final lifecycle = ServerLifecycle();
      // Should not throw when no handler is registered.
      await lifecycle.requestRefresh();

      final seen = <String>[];
      final unreg1 = lifecycle.onRefresh(({spi, onlyFailed = false}) async {
        seen.add('h1:$onlyFailed');
      });
      final unreg2 = lifecycle.onRefresh(({spi, onlyFailed = false}) async {
        seen.add('h2:$onlyFailed');
      });

      // Unregistering h1 must not clear h2.
      unreg1();
      await lifecycle.requestRefresh(onlyFailed: true);
      expect(seen, ['h2:true']);

      unreg2();
      await lifecycle.requestRefresh();
      expect(seen, ['h2:true']);
    });
  });

  group('failover hardening regressions', () {
    test('recordActiveTransport does not endlessly extend primary cooldown', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (await answerAgentHealth(request)) return;
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(
            request.uri.path == '/api/v1/login'
                ? '{"token":"test"}'
                : '{"access":{"ok":true}}',
          );
        await request.response.close();
      });

      final spi = seedDualServer(
        name: 'cooldown-box',
        id: 'cooldown-box',
        host: '10.0.0.1',
        port: 22,
        user: 'root',
        monitorUrl: 'http://127.0.0.1:${server.port}',
      );

      var now = DateTime(2026, 1, 1, 12, 0, 0);
      var sshDials = 0;
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              clock: () => now,
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async {
                sshDials++;
                throw const SocketException('ssh down');
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      // Starts cooldown at T+0 (expires at T+60s).
      notifier.recordActiveTransport(spi, ServerTransport.monitorHttp);
      // Repeated fallback operations at T+30s and T+50s must not push deadline past T+60s.
      now = now.add(const Duration(seconds: 30));
      notifier.recordActiveTransport(spi, ServerTransport.monitorHttp);
      now = now.add(const Duration(seconds: 20));
      notifier.recordActiveTransport(spi, ServerTransport.monitorHttp);

      // Still inside T+60s: ensureExec prefers Monitor without dialling SSH.
      await notifier.ensureExec();
      expect(sshDials, 0);

      // Past T+60s: a fallback success without retrying primary does not renew
      // the expired cooldown, so primary SSH is probed on the next call.
      now = now.add(const Duration(seconds: 15));
      notifier.recordActiveTransport(spi, ServerTransport.monitorHttp);
      await notifier.ensureExec();
      expect(sshDials, 1);
    });

    test('ensureExec probes final Monitor fallback and does not publish offline Monitor as active', () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = probe.port;
      await probe.close();

      final spi = seedDualServer(
        name: 'both-dead-exec',
        id: 'both-dead-exec',
        host: '10.0.0.1',
        port: 22,
        user: 'root',
        monitorUrl: 'http://127.0.0.1:$deadPort',
      );

      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async => throw const SocketException('ssh offline'),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      final notifier = container.read(serverProvider(spi.id).notifier);
      await expectLater(notifier.ensureExec(), throwsA(anything));
      expect(container.read(serverProvider(spi.id)).activeTransport, isNull);
    });

    test('_connectSsh closes unadopted client when authenticated throws', () async {
      final spi = seedSshServer(name: 'auth-fail', id: 'auth-fail', host: '10.0.0.44');

      final failingClient = _FakeSshClient(
        authError: SSHAuthFailError('bad key'),
      );
      final container = ProviderContainer(
        overrides: [
          serverProvider(spi.id).overrideWith(
            () => ServerNotifier(
              sshClientFactory: (
                spi, {
                required timeout,
                onKeyboardInteractive,
                unattended,
              }) async => failingClient,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(serversProvider);

      await container.read(serverProvider(spi.id).notifier).refresh();
      expect(failingClient.isClosed, isTrue);
      expect(container.read(serverProvider(spi.id)).client, isNull);
    });

    test('ServerDetailInfoCard uses transportBadge and never renders SSH with agentVersion', () {
      final spi = seedDualServer(
        name: 'dual-info',
        id: 'dual-info',
        host: '10.0.0.5',
        port: 22,
        user: 'root',
        monitorUrl: 'https://10.0.0.5:3770',
      );
      final sshState = ServerState(
        spi: spi,
        status: InitStatus.status,
        conn: ServerConn.finished,
        activeTransport: ServerTransport.ssh,
        agentVersion: '0.9.5',
      );
      final monitorState = sshState.copyWith(
        activeTransport: ServerTransport.monitorHttp,
      );

      expect(ServerDetailInfoCard.aboutRows(sshState).first.v, 'SSH');
      expect(
        ServerDetailInfoCard.combinedRows(sshState, includeAbout: true)
            .where((r) => r.v.contains('0.9.5')),
        isEmpty,
      );
      expect(
        ServerDetailInfoCard.aboutRows(monitorState).first.v,
        '${monitorState.transportLabel} v0.9.5',
      );
    });
  });
}

String _segment(String key, String body) =>
    '${ffi.scriptSegmentMarker(key: key, custom: false)}\n$body';

final class _RecordingServerNotifier extends ServerNotifier {
  _RecordingServerNotifier(this.id, this.calls);

  final String id;
  final List<(String, bool)> calls;

  void seed({required ServerConn conn, Err? err}) {
    state = state.copyWith(
      conn: conn,
      status: ServerStatus(
        cpu: state.status.cpu,
        mem: state.status.mem,
        disk: state.status.disk,
        tcp: state.status.tcp,
        netSpeed: state.status.netSpeed,
        swap: state.status.swap,
        temps: state.status.temps,
        system: state.status.system,
        diskIO: state.status.diskIO,
        err: err,
      ),
    );
  }

  @override
  Future<void> refresh({bool interactive = false}) async {
    calls.add((id, interactive));
  }
}

final class _FakeSshClient implements SSHClient {
  _FakeSshClient({
    List<String> statusOutputs = const [],
    this.authError,
  }) : _statusOutputs = List<String>.of(statusOutputs);

  final List<String> _statusOutputs;
  final Object? authError;
  int installCount = 0;
  int statusCount = 0;
  int pingCalls = 0;
  bool pingFails = false;
  bool _closed = false;

  @override
  bool get isClosed => _closed;

  @override
  Future<void> get authenticated => authError == null
      ? Future.value()
      : Future<void>.error(authError!);

  @override
  Future<void> ping() async {
    pingCalls++;
    if (pingFails) throw TimeoutException('half-open');
  }

  @override
  void close() => _closed = true;

  @override
  Future<SSHSession> execute(
    String command, {
    SSHPtyConfig? pty,
    SSHX11Config? x11,
    Map<String, String>? environment,
    bool forwardAgent = false,
  }) async {
    if (command == 'sh') {
      return _FakePersistentSession(() {
        final idx = statusCount.clamp(0, _statusOutputs.length - 1);
        statusCount++;
        return _statusOutputs.isEmpty ? '' : _statusOutputs[idx];
      });
    }
    // Script install command.
    installCount++;
    return _ImmediateSession(exitCode: 0);
  }

  @override
  Future<Uint8List> run(
    String command, {
    bool runInPty = false,
    bool stdout = true,
    bool stderr = true,
    Map<String, String>? environment,
    bool forwardAgent = false,
  }) async {
    return Uint8List(0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ImmediateSession implements SSHSession {
  _ImmediateSession({required this.exitCode}) {
    stdin.stream.drain<void>();
  }

  @override
  final int? exitCode;

  @override
  final Stream<Uint8List> stdout = const Stream.empty();

  @override
  final Stream<Uint8List> stderr = const Stream.empty();

  @override
  final StreamController<Uint8List> stdin = StreamController();

  @override
  Future<void> get done => Future.value();

  @override
  Future<int?> waitForExit({Duration? timeout}) async => exitCode;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakePersistentSession implements SSHSession {
  _FakePersistentSession(this._nextOutput) {
    stdin.stream.listen((chunk) {
      final text = utf8.decode(chunk, allowMalformed: true);
      final match = RegExp(r'__SERVER_BOX_DONE__(\d+)').firstMatch(text);
      if (match != null) {
        final id = match.group(1)!;
        final body = _nextOutput();
        _stdout.add(Uint8List.fromList(utf8.encode('$body\n__SERVER_BOX_DONE__$id:0\n')));
      }
    });
  }

  final String Function() _nextOutput;
  final _stdout = StreamController<Uint8List>();
  final _stderr = StreamController<Uint8List>();
  final _done = Completer<void>();

  @override
  Stream<Uint8List> get stdout => _stdout.stream;

  @override
  Stream<Uint8List> get stderr => _stderr.stream;

  @override
  final StreamController<Uint8List> stdin = StreamController();

  @override
  Future<void> get done => _done.future;

  @override
  void close() {
    if (!_done.isCompleted) _done.complete();
    if (!_stdout.isClosed) _stdout.close();
    if (!_stderr.isClosed) _stderr.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ConnectedPollNotifier extends ServerNotifier {
  _ConnectedPollNotifier(this.id, this.calls);

  final String id;
  final List<int> calls;

  @override
  ServerState build(String serverId) {
    final s = super.build(serverId);
    return s.copyWith(conn: ServerConn.finished);
  }

  @override
  Future<void> refresh({bool interactive = false}) async {
    calls.add(calls.length + 1);
  }
}

final class _HangingDialNotifier extends ServerNotifier {
  _HangingDialNotifier(this.id, this.calls, this.hang);

  final String id;
  final List<int> calls;
  final Future<void> hang;

  @override
  Future<void> refresh({bool interactive = false}) async {
    calls.add(calls.length + 1);
    await hang;
  }
}
