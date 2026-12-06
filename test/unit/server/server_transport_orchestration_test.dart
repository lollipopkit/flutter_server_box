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
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/lifecycle.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/script.dart' as ffi;

import '../../helpers/fake_agent_health.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/spi_fixture.dart';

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
    await getIt.reset();
    await SqliteDb.close();
  });

  group('ServerNotifier _ensureExec failover', () {
    late HttpServer agent;
    late bool capabilitiesFails;

    setUp(() async {
      capabilitiesFails = false;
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
              res.write(jsonEncode({'features': <String>[]}));
            }
          default:
            res.statusCode = HttpStatus.notFound;
            res.write(jsonEncode({'error': 'not_found'}));
        }
        await res.close();
      });
    });

    tearDown(() async => agent.close(force: true));

    Spi dualSpi({required ServerTransport preferred}) => Spi(
      name: 'dual',
      id: 'dual',
      ssh: const SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
      monitorHttp: MonitorHttpCredential(
        addr: 'http://127.0.0.1:${agent.port}',
        pwd: 'pw',
      ),
      preferredTransport: preferred,
    );

    test('falls back from Monitor HTTP lead to SSH and invokes onSshDial', () async {
      capabilitiesFails = true;
      final spi = dualSpi(preferred: ServerTransport.monitorHttp);
      Stores.server.put(spi);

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
      final spi = dualSpi(preferred: ServerTransport.ssh);
      Stores.server.put(spi);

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

    test('rethrows when single-transport SSH server fails without fallback', () async {
      final spi = spiFixture(name: 'ssh-only', id: 'ssh-only', ip: '10.0.0.2');
      Stores.server.put(spi);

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
      final spi = spiFixture(name: 'edit-race', id: 'edit-race', ip: '10.0.0.3');
      Stores.server.put(spi);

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
      final spi = spiFixture(name: 'edit-fail', id: 'edit-fail', ip: '10.0.0.4');
      Stores.server.put(spi);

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
        final spi = spiFixture(
          name: 'retry-box',
          id: 'retry-box',
          ip: '10.0.0.10',
        ).copyWith(customSystemType: SystemType.linux);
        Stores.server.put(spi);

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
      final spi = spiFixture(
        name: 'bsd-box',
        id: 'bsd-box',
        ip: '10.0.0.12',
      ).copyWith(customSystemType: SystemType.bsd);
      Stores.server.put(spi);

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
      final linux = spi.copyWith(customSystemType: SystemType.linux);
      Stores.server.put(linux);
      notifier.updateSpi(linux);
      await pumpEventQueue();
      expect(client.installCount, 2);
      await notifier.refresh();
      expect(container.read(serverProvider(spi.id)).status.system, SystemType.linux);
      expect(client.installCount, 2);
    });

    test('non-interactive keyboard-interactive refusal preserves cause and skips TryLimiter', () async {
      Stores.setting.maxRetryCount.put(1);
      final spi = spiFixture(name: 'ki-box', id: 'ki-box', ip: '10.0.0.11');
      Stores.server.put(spi);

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
      final spi = spiFixture(name: 'stale-box', id: 'stale-box', ip: '10.0.0.12');
      Stores.server.put(spi);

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
      notifier.updateSpi(
        spi.copyWith(ssh: spi.ssh!.copyWith(ip: '10.0.0.99')),
      );
      gate.complete();
      await oldRefresh;

      final s = container.read(serverProvider(spi.id));
      expect(s.conn, ServerConn.disconnected);
      expect(s.status.err, isNull);
      expect(TryLimiter.canTry(spi.id), isTrue);
    });
  });

  group('ServerConnections', () {
    test('filters manualDisconnected, interactiveAuth, passwordChangeRequired, !autoConnect, and onlyFailed', () async {
      final sAuto = spiFixture(name: 'auto', id: 's-auto', ip: '10.0.0.1');
      final sManual = spiFixture(name: 'manual', id: 's-manual', ip: '10.0.0.2');
      final sNoAuto = spiFixture(name: 'noauto', id: 's-noauto', ip: '10.0.0.3')
          .copyWith(autoConnect: false);
      final sInter = spiFixture(name: 'inter', id: 's-inter', ip: '10.0.0.4');
      final sPwChg = spiFixture(name: 'pwchg', id: 's-pwchg', ip: '10.0.0.5');
      final sFailed = spiFixture(name: 'failed', id: 's-failed', ip: '10.0.0.6');
      for (final s in [sAuto, sManual, sNoAuto, sInter, sPwChg, sFailed]) {
        Stores.server.put(s);
      }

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
      fakeAsync((async) {
        Stores.setting.serverStatusUpdateInterval.put(3);
        final spi = spiFixture(name: 'poll', id: 'poll', ip: '10.0.0.20');
        Stores.server.put(spi);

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
  _FakeSshClient({List<String> statusOutputs = const []})
      : _statusOutputs = List<String>.of(statusOutputs);

  final List<String> _statusOutputs;
  int installCount = 0;
  int statusCount = 0;
  bool _closed = false;

  @override
  bool get isClosed => _closed;

  @override
  Future<void> get authenticated => Future.value();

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
