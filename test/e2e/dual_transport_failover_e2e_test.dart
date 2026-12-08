/// Self-contained dual-transport failover end-to-end tests against a real local
/// `sshd` and a real local `server_box_monitor` process, bridged through
/// fault-injecting loopback TCP proxies (pass / refuse / blackhole / halfOpen).
///
/// Exercises the real production code paths without mocking `genClient` or
/// `MonitorHttpClient`:
///   1. Status polling (`ServerNotifier.refresh`) bidirectional failover,
///      primary retry cooldown, and automatic recovery to the lead transport.
///   2. Command execution (`ServerNotifier.ensureExec`) keep-alive probing on
///      a half-open SSH TCP connection and failing over to the live agent.
///   3. Interactive terminal (`TerminalSession`) bidirectional failover with
///      real command echo over both Monitor PTY and OpenSSH PTY.
///   4. Port forwarding (`PortForwardNotifier`) bidirectional failover carrying
///      real TCP echo payloads over Monitor `/stream/ws` and SSH `direct-tcpip`.
///   5. Background file transfer (`FileTransferStatus`) main-isolate failover
///      from unreachable SSH to real Monitor `/api/v1/fs/*`.
///   6. Jump-host `genClient` reusing the authenticated jump session to fail
///      over to `alterUrl`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_status.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/port_forward.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/provider/port_forward.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

enum _ProxyMode {
  /// Forward bytes normally in both directions.
  pass,

  /// Reject incoming TCP connections immediately.
  refuse,

  /// Accept connections but never forward bytes (simulates firewall drop).
  blackhole,

  /// Stop forwarding bytes on existing and new connections without closing
  /// sockets (simulates a half-open TCP link after sleep / network switch).
  halfOpen,
}

final class _FaultProxy {
  _FaultProxy._(this._server, this.upstreamPort);

  final ServerSocket _server;
  final int upstreamPort;
  _ProxyMode mode = _ProxyMode.pass;
  int accepted = 0;
  int _generation = 0;
  bool _closed = false;

  final List<({Socket client, Socket? upstream})> _conns = [];

  int get port => _server.port;

  static Future<_FaultProxy> start(int upstreamPort) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = _FaultProxy._(server, upstreamPort);
    server.listen(proxy._handleClient, onError: (_) {});
    return proxy;
  }

  void _handleClient(Socket client) {
    accepted++;
    if (_closed || mode == _ProxyMode.refuse) {
      client.destroy();
      return;
    }
    if (mode == _ProxyMode.blackhole || mode == _ProxyMode.halfOpen) {
      final entry = (client: client, upstream: null);
      _conns.add(entry);
      client.listen(
        (_) {},
        onError: (_) {},
        onDone: () => _conns.remove(entry),
      );
      return;
    }

    final gen = _generation;
    unawaited(() async {
      Socket? upstream;
      try {
        upstream = await Socket.connect(
          InternetAddress.loopbackIPv4,
          upstreamPort,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        client.destroy();
        return;
      }
      if (_closed || gen != _generation || mode == _ProxyMode.refuse) {
        client.destroy();
        upstream.destroy();
        return;
      }
      final entry = (client: client, upstream: upstream);
      _conns.add(entry);
      final target = upstream;

      void closeBoth() {
        _conns.remove(entry);
        client.destroy();
        target.destroy();
      }

      client.listen(
        (data) {
          if (mode == _ProxyMode.halfOpen || mode == _ProxyMode.blackhole) {
            return;
          }
          try {
            target.add(data);
          } catch (_) {
            closeBoth();
          }
        },
        onError: (_) => closeBoth(),
        onDone: () {
          if (mode != _ProxyMode.halfOpen) closeBoth();
        },
      );
      target.listen(
        (data) {
          if (mode == _ProxyMode.halfOpen || mode == _ProxyMode.blackhole) {
            return;
          }
          try {
            client.add(data);
          } catch (_) {
            closeBoth();
          }
        },
        onError: (_) => closeBoth(),
        onDone: () {
          if (mode != _ProxyMode.halfOpen) closeBoth();
        },
      );
    }());
  }

  void setMode(_ProxyMode next) {
    mode = next;
    if (next == _ProxyMode.refuse || next == _ProxyMode.blackhole) {
      _generation++;
      dropActive();
    }
  }

  void reset({_ProxyMode to = _ProxyMode.pass}) {
    mode = to;
    accepted = 0;
    _generation++;
    dropActive();
  }

  void dropActive() {
    final active = List.of(_conns);
    _conns.clear();
    for (final c in active) {
      try {
        c.client.destroy();
      } catch (_) {}
      try {
        c.upstream?.destroy();
      } catch (_) {}
    }
  }

  Future<void> close() async {
    _closed = true;
    _generation++;
    dropActive();
    await _server.close();
  }
}

final class _LocalSshd {
  _LocalSshd._({
    required this.dir,
    required this.process,
    required this.port,
    required this.user,
    required this.clientPrivateKeyPem,
    required this.hostFingerprint,
  });

  final Directory dir;
  final Process process;
  final int port;
  final String user;
  final String clientPrivateKeyPem;
  final String hostFingerprint;

  static Future<int> _pickFreePort() async {
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = probe.port;
    await probe.close();
    return port;
  }

  static String? resolveSshdPath() {
    for (final candidate in const ['/usr/sbin/sshd', '/sbin/sshd']) {
      if (File(candidate).existsSync()) return candidate;
    }
    return null;
  }

  static String? resolveSshUser() {
    final user = Platform.environment['USER'];
    if (user != null && user.isNotEmpty) return user;
    final logname = Platform.environment['LOGNAME'];
    if (logname != null && logname.isNotEmpty) return logname;
    try {
      final res = Process.runSync('id', ['-un']);
      if (res.exitCode == 0) {
        final name = (res.stdout as String).trim();
        if (name.isNotEmpty) return name;
      }
    } catch (_) {}
    return null;
  }

  static Future<_LocalSshd> start() async {
    final sshdPath = resolveSshdPath()!;
    final user = resolveSshUser()!;
    final dir = await Directory.systemTemp.createTemp('sbox-dual-sshd-');
    Process? proc;
    try {
      final hostKey = '${dir.path}/host_ed25519';
      final clientKey = '${dir.path}/client_ed25519';
      final authKeys = '${dir.path}/authorized_keys';
      final configFile = '${dir.path}/sshd_config';

      for (final keyPath in [hostKey, clientKey]) {
        final r = await Process.run('ssh-keygen', [
          '-t',
          'ed25519',
          '-N',
          '',
          '-f',
          keyPath,
          '-q',
        ]);
        if (r.exitCode != 0) {
          throw StateError('ssh-keygen failed: ${r.stderr}');
        }
      }
      await File('$clientKey.pub').copy(authKeys);

      final fpRes = await Process.run('ssh-keygen', ['-lf', '$hostKey.pub']);
      if (fpRes.exitCode != 0) {
        throw StateError('ssh-keygen -lf failed: ${fpRes.stderr}');
      }
      final hostFingerprint = (fpRes.stdout as String)
          .trim()
          .split(RegExp(r'\s+'))[1];

      final port = await _pickFreePort();
      await File(configFile).writeAsString('''
Port $port
ListenAddress 127.0.0.1
HostKey $hostKey
AuthorizedKeysFile $authKeys
StrictModes no
UsePAM no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowTcpForwarding yes
Subsystem sftp internal-sftp
PidFile ${dir.path}/sshd.pid
''');

      proc = await Process.start(sshdPath, ['-D', '-e', '-f', configFile]);
      final stderrBuf = StringBuffer();
      unawaited(proc.stdout.drain<void>());
      proc.stderr.transform(utf8.decoder).listen(stderrBuf.write);
      int? earlyExit;
      unawaited(proc.exitCode.then((code) => earlyExit = code));

      final deadline = DateTime.now().add(const Duration(seconds: 6));
      var ready = false;
      while (DateTime.now().isBefore(deadline)) {
        if (earlyExit != null) {
          throw StateError(
            'sshd exited early ($earlyExit) on port $port:\n$stderrBuf',
          );
        }
        try {
          final s = await Socket.connect(
            InternetAddress.loopbackIPv4,
            port,
            timeout: const Duration(milliseconds: 200),
          );
          s.destroy();
          ready = true;
          break;
        } catch (_) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
      if (!ready) {
        throw StateError('sshd failed to start on port $port:\n$stderrBuf');
      }

      return _LocalSshd._(
        dir: dir,
        process: proc,
        port: port,
        user: user,
        clientPrivateKeyPem: await File(clientKey).readAsString(),
        hostFingerprint: hostFingerprint,
      );
    } catch (_) {
      if (proc != null) {
        proc.kill(ProcessSignal.sigkill);
        await proc.exitCode.timeout(
          const Duration(seconds: 2),
          onTimeout: () => -1,
        );
      }
      if (dir.existsSync()) await dir.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> stop() async {
    process.kill(ProcessSignal.sigterm);
    await process.exitCode.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

final class _LocalMonitor {
  _LocalMonitor._({
    required this.dir,
    required this.process,
    required this.port,
    required this.password,
  });

  final Directory dir;
  final Process process;
  final int port;
  final String password;

  static String? resolveBinaryPath() {
    final fromEnv = Platform.environment['SBM_E2E_MONITOR_BIN'];
    if (fromEnv != null && fromEnv.isNotEmpty && File(fromEnv).existsSync()) {
      return File(fromEnv).absolute.path;
    }
    for (final rel in const [
      'target/debug/server_box_monitor',
      'target/release/server_box_monitor',
      'target/monitor-test/server_box_monitor',
    ]) {
      final f = File(rel);
      if (f.existsSync()) return f.absolute.path;
    }
    return null;
  }

  static Future<_LocalMonitor> start() async {
    final bin = resolveBinaryPath()!;
    final dir = await Directory.systemTemp.createTemp('sbox-dual-monitor-');
    const password = 'DualFailoverE2ePass!2026';
    const jwtSecret =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    // Strip inherited SBM_* variables (such as SBM_TLS_CERT/SBM_TLS_KEY) so
    // host environment settings cannot alter the loopback test agent.
    final env = <String, String>{
      for (final e in Platform.environment.entries)
        if (!e.key.startsWith('SBM_')) e.key: e.value,
      'DATABASE_URL': 'sqlite://${dir.path}/monitor.db',
      'JWT_SECRET': jwtSecret,
      'SBM_E2E_PASS': password,
      'RUST_LOG': 'warn',
    };

    Process? proc;
    try {
      final setPwd = await Process.run(
        bin,
        ['password', '--password-env', 'SBM_E2E_PASS'],
        workingDirectory: dir.path,
        environment: env,
      );
      if (setPwd.exitCode != 0) {
        throw StateError(
          'server_box_monitor password failed (${setPwd.exitCode}): '
          '${setPwd.stderr}\n${setPwd.stdout}',
        );
      }

      final port = await _LocalSshd._pickFreePort();
      proc = await Process.start(
        bin,
        ['serve', '--addr', '127.0.0.1:$port'],
        workingDirectory: dir.path,
        environment: env,
      );
      final logs = StringBuffer();
      proc.stdout.transform(utf8.decoder).listen(logs.write);
      proc.stderr.transform(utf8.decoder).listen(logs.write);
      int? earlyExit;
      unawaited(proc.exitCode.then((code) => earlyExit = code));

      final httpClient = HttpClient();
      try {
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        var ready = false;
        while (DateTime.now().isBefore(deadline)) {
          if (earlyExit != null) {
            throw StateError(
              'server_box_monitor exited early ($earlyExit) on port $port:\n$logs',
            );
          }
          try {
            final req = await httpClient
                .getUrl(Uri.parse('http://127.0.0.1:$port/api/v1/health'))
                .timeout(const Duration(milliseconds: 500));
            final res = await req.close().timeout(
              const Duration(milliseconds: 500),
            );
            await res.drain<void>();
            if (res.statusCode == HttpStatus.ok) {
              ready = true;
              break;
            }
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 150));
          }
        }
        if (!ready) {
          throw StateError(
            'server_box_monitor failed to become healthy on port $port:\n$logs',
          );
        }
      } finally {
        httpClient.close(force: true);
      }

      return _LocalMonitor._(
        dir: dir,
        process: proc,
        port: port,
        password: password,
      );
    } catch (_) {
      if (proc != null) {
        proc.kill(ProcessSignal.sigkill);
        await proc.exitCode.timeout(
          const Duration(seconds: 2),
          onTimeout: () => -1,
        );
      }
      if (dir.existsSync()) await dir.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> stop() async {
    process.kill(ProcessSignal.sigterm);
    await process.exitCode.timeout(
      const Duration(seconds: 3),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sshdPath = _LocalSshd.resolveSshdPath();
  final sshUser = _LocalSshd.resolveSshUser();
  final monitorBin = _LocalMonitor.resolveBinaryPath();

  final skipReason = sshdPath == null
      ? 'no local sshd binary (/usr/sbin/sshd)'
      : sshUser == null
      ? 'USER and LOGNAME are unset'
      : monitorBin == null
      ? 'no server_box_monitor binary (build with `cargo build -p server_box_monitor` '
            'or set SBM_E2E_MONITOR_BIN)'
      : null;

  final requireE2e =
      Platform.environment['SBM_E2E_REQUIRED'] == '1' ||
      Platform.environment['CI'] == 'true';

  if (skipReason != null && requireE2e) {
    test('dual-transport e2e prerequisites are available', () {
      fail('Required dual-transport E2E cannot run: $skipReason');
    });
    return;
  }

  group('Dual-transport real sshd + server_box_monitor E2E', skip: skipReason, () {
    late _LocalSshd sshd;
    late _LocalMonitor monitor;
    late _FaultProxy sshProxy;
    late _FaultProxy monitorProxy;
    late Directory workDir;
    final cleanups = <Future<void> Function()>[];

    setUpAll(() async {
      // TestWidgetsFlutterBinding installs a mock HttpOverrides that answers
      // every real HTTP request with 400; clear it for real loopback traffic.
      final prevHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      cleanups.add(() async => HttpOverrides.global = prevHttpOverrides);

      await initRustLibForTest();
      workDir = await Directory.systemTemp.createTemp('sbox-dual-e2e-work-');
      cleanups.add(() async {
        if (workDir.existsSync()) await workDir.delete(recursive: true);
      });
      sshd = await _LocalSshd.start();
      cleanups.add(sshd.stop);
      monitor = await _LocalMonitor.start();
      cleanups.add(monitor.stop);
      sshProxy = await _FaultProxy.start(sshd.port);
      cleanups.add(sshProxy.close);
      monitorProxy = await _FaultProxy.start(monitor.port);
      cleanups.add(monitorProxy.close);
    });

    tearDownAll(() async {
      for (final cleanup in cleanups.reversed) {
        try {
          await cleanup();
        } catch (_) {}
      }
      cleanups.clear();
    });

    setUp(() async {
      sshProxy.reset();
      monitorProxy.reset();
      await openTestDb();
      await Stores.setting.init();
      Stores.setting.timeout.put(2);
      Stores.setting.maxRetryCount.put(3);
      Stores.server.dropCache();
      Stores.key.dropCache();
      Stores.portForward.dropCache();
      Stores.key.put(
        PrivateKeyInfo(
          id: 'e2e-key',
          name: 'e2e-ed25519',
          key: sshd.clientPrivateKeyPem,
        ),
      );
    });

    tearDown(() async {
      sshProxy.dropActive();
      monitorProxy.dropActive();
      await closeTestDb();
    });

    Spi buildDualSpi({
      required String id,
      required ServerTransport preferredTransport,
    }) {
      final spi = Spi(
        name: 'dual-$id',
        id: id,
        ssh: SshCredential(
          ip: '127.0.0.1',
          port: sshProxy.port,
          user: sshd.user,
          keyId: 'e2e-key',
        ),
        monitorHttp: MonitorHttpCredential(
          addr: 'http://127.0.0.1:${monitorProxy.port}',
          pwd: monitor.password,
        ),
        preferredTransport: preferredTransport,
      );
      Stores.server.put(spi);
      final known = Map<String, String>.from(
        Stores.setting.sshKnownHostFingerprints.get(),
      );
      known[hostKeyStorageKey(spi, 'ssh-ed25519')] = sshd.hostFingerprint;
      Stores.setting.sshKnownHostFingerprints.put(known);
      TryLimiter.reset(spi.id);
      TryLimiter.reset('${spi.id}#shell');
      return spi;
    }

    test(
      'status polling fails over in both directions, honors cooldown, and recovers',
      () async {
        var now = DateTime(2026, 12, 8, 12, 0, 0);
        final spi = buildDualSpi(
          id: 'poll-ssh-first',
          preferredTransport: ServerTransport.ssh,
        );
        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(clock: () => now),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final notifier = container.read(serverProvider(spi.id).notifier);

        // 1. SSH refused -> status poll falls back to real Monitor agent.
        sshProxy.setMode(_ProxyMode.refuse);
        await notifier.refresh();
        var s = container.read(serverProvider(spi.id));
        expect(s.conn, ServerConn.finished);
        expect(s.activeTransport, ServerTransport.monitorHttp);
        expect(s.agentAccess?.ok, isTrue);
        expect(s.agentVersion, isNotNull);

        // 2. Inside 60s cooldown -> SSH proxy is not dialled again.
        final dialsBeforeCooldown = sshProxy.accepted;
        now = now.add(const Duration(seconds: 20));
        await notifier.refresh();
        expect(sshProxy.accepted, dialsBeforeCooldown);
        expect(
          container.read(serverProvider(spi.id)).activeTransport,
          ServerTransport.monitorHttp,
        );

        // 3. SSH recovers and cooldown expires -> automatically switches back to SSH.
        sshProxy.mode = _ProxyMode.pass;
        now = now.add(const Duration(seconds: 65));
        await notifier.refresh();
        s = container.read(serverProvider(spi.id));
        expect(s.conn, ServerConn.finished);
        expect(s.activeTransport, ServerTransport.ssh);

        // 4. Reverse direction: Monitor-first falls back to real sshd when Monitor is refused.
        final monitorFirst = buildDualSpi(
          id: 'poll-mon-first',
          preferredTransport: ServerTransport.monitorHttp,
        );
        final monContainer = ProviderContainer(
          overrides: [
            serverProvider(monitorFirst.id).overrideWith(
              () => ServerNotifier(clock: () => now),
            ),
          ],
        );
        addTearDown(monContainer.dispose);
        monContainer.read(serversProvider);
        monitorProxy.setMode(_ProxyMode.refuse);
        await monContainer
            .read(serverProvider(monitorFirst.id).notifier)
            .refresh();
        final ms = monContainer.read(serverProvider(monitorFirst.id));
        expect(ms.conn, ServerConn.finished);
        expect(ms.activeTransport, ServerTransport.ssh);
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'ensureExec detects a half-open SSH link via keep-alive ping and fails over to Monitor',
      () async {
        var now = DateTime(2026, 12, 8, 12, 10, 0);
        final spi = buildDualSpi(
          id: 'exec-half-open',
          preferredTransport: ServerTransport.ssh,
        );
        final container = ProviderContainer(
          overrides: [
            serverProvider(spi.id).overrideWith(
              () => ServerNotifier(clock: () => now),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.read(serversProvider);

        final notifier = container.read(serverProvider(spi.id).notifier);

        // Open a real SSH client and run a command.
        final sshExec = await notifier.ensureExec();
        final firstOut = await sshExec.run('echo real-ssh-exec');
        expect(firstOut.succeeded, isTrue);
        expect(firstOut.stdout, contains('real-ssh-exec'));
        expect(
          container.read(serverProvider(spi.id)).client?.isClosed,
          isFalse,
        );

        // Freeze the existing SSH TCP pipe without closing sockets (half-open)
        // and advance past sshLivenessWindow so ensureExec probes it.
        sshProxy.mode = _ProxyMode.halfOpen;
        now = now.add(const Duration(seconds: 10));

        final fallbackExec = await notifier.ensureExec();
        final secondOut = await fallbackExec.run('echo real-monitor-exec');
        expect(secondOut.succeeded, isTrue);
        expect(secondOut.stdout, contains('real-monitor-exec'));
        expect(
          container.read(serverProvider(spi.id)).activeTransport,
          ServerTransport.monitorHttp,
        );
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'TerminalSession opens real shells across SSH -> Monitor and Monitor -> SSH failover',
      () async {
        Future<void> verifyShell(
          ShellBackend backend,
          String left,
          String right,
        ) async {
          final expected = '${left}_$right';
          final shell = await backend.openShell(width: 80, height: 24);
          final out = StringBuffer();
          final sub = shell.stdout?.listen(
            (data) => out.write(utf8.decode(data, allowMalformed: true)),
          );
          try {
            // Print a computed string so local PTY echo of the typed command
            // cannot satisfy the assertion before the shell actually runs it.
            shell.write(utf8.encode("printf '%s_%s\\n' $left $right\n"));
            await Future.doWhile(() async {
              if (out.toString().contains(expected)) return false;
              await Future<void>.delayed(const Duration(milliseconds: 100));
              return true;
            }).timeout(
              const Duration(seconds: 15),
              onTimeout: () =>
                  fail('Expected "$expected" in PTY output; got: $out'),
            );
          } finally {
            await sub?.cancel();
            shell.close();
          }
        }

        // SSH-first with SSH down -> falls back to real Monitor PTY.
        sshProxy.setMode(_ProxyMode.refuse);
        final sshFirst = buildDualSpi(
          id: 'term-ssh-first',
          preferredTransport: ServerTransport.ssh,
        );
        final reported1 = <ServerTransport>[];
        final sess1 = TerminalSession(source: ServerSource(sshFirst));
        addTearDown(sess1.close);
        final backend1 = await sess1.connect(
          onTransportConnected: reported1.add,
        );
        expect(backend1, isA<MonitorShellBackend>());
        expect(reported1, [ServerTransport.monitorHttp]);
        await verifyShell(backend1, 'E2E_TERM', 'VIA_MONITOR');

        // Monitor-first with Monitor down -> falls back to real OpenSSH PTY.
        sshProxy.setMode(_ProxyMode.pass);
        monitorProxy.setMode(_ProxyMode.refuse);
        final monFirst = buildDualSpi(
          id: 'term-mon-first',
          preferredTransport: ServerTransport.monitorHttp,
        );
        final reported2 = <ServerTransport>[];
        final sess2 = TerminalSession(source: ServerSource(monFirst));
        addTearDown(sess2.close);
        final backend2 = await sess2.connect(
          onTransportConnected: reported2.add,
        );
        expect(backend2, isA<SshShellBackend>());
        expect(reported2, [ServerTransport.ssh]);
        await verifyShell(backend2, 'E2E_TERM', 'VIA_SSH');
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'TerminalSession refuses silent failover to Monitor when real sshd host key mismatches',
      () async {
        final spi = buildDualSpi(
          id: 'term-hostkey-mismatch',
          preferredTransport: ServerTransport.ssh,
        );
        // Pin an intentionally wrong fingerprint for the real sshd.
        final known = Map<String, String>.from(
          Stores.setting.sshKnownHostFingerprints.get(),
        );
        known[hostKeyStorageKey(spi, 'ssh-ed25519')] =
            'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
        Stores.setting.sshKnownHostFingerprints.put(known);

        monitorProxy.reset();
        final session = TerminalSession(source: ServerSource(spi));
        addTearDown(session.close);

        await expectLater(
          session.connect(),
          throwsA(
            isA<SSHAuthAbortError>().having(
              (e) => e.reason,
              'reason',
              isA<SSHHostkeyError>(),
            ),
          ),
        );
        expect(
          monitorProxy.accepted,
          0,
          reason: 'host-key rejection must never silently fail over to Monitor',
        );
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test(
      'PortForwardNotifier local forward relays real TCP traffic across bidirectional failover',
      () async {
        // Real loopback echo target reached from the server side.
        final echoServer = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(echoServer.close);
        echoServer.listen((sock) {
          sock.listen(
            sock.add,
            onError: (_) => sock.destroy(),
            onDone: sock.destroy,
          );
        });

        Future<void> verifyEcho(int localPort, String payload) async {
          final client = await Socket.connect(
            InternetAddress.loopbackIPv4,
            localPort,
            timeout: const Duration(seconds: 5),
          );
          try {
            final received = Completer<String>();
            final buf = BytesBuilder();
            client.listen(
              (chunk) {
                buf.add(chunk);
                final text = utf8.decode(buf.toBytes(), allowMalformed: true);
                if (text.contains(payload) && !received.isCompleted) {
                  received.complete(text);
                }
              },
              onError: (Object e) {
                if (!received.isCompleted) received.completeError(e);
              },
              onDone: () {
                if (!received.isCompleted) {
                  received.completeError(
                    StateError('Echo socket closed before receiving payload'),
                  );
                }
              },
            );
            client.add(utf8.encode(payload));
            await client.flush();
            expect(
              await received.future.timeout(const Duration(seconds: 10)),
              contains(payload),
            );
          } finally {
            client.destroy();
          }
        }

        // Case A: SSH-first, SSH down -> relays through real Monitor `/stream/ws`.
        sshProxy.setMode(_ProxyMode.refuse);
        final spiA = buildDualSpi(
          id: 'pf-ssh-first',
          preferredTransport: ServerTransport.ssh,
        );
        final localPortA = await _LocalSshd._pickFreePort();
        final cfgA = PortForwardConfig(
          id: 'fwd-a',
          serverId: spiA.id,
          name: 'echo-via-monitor',
          type: PortForwardType.local,
          localHost: '127.0.0.1',
          localPort: localPortA,
          remoteHost: '127.0.0.1',
          remotePort: echoServer.port,
        );
        Stores.portForward.put(cfgA);
        final containerA = ProviderContainer();
        addTearDown(containerA.dispose);
        containerA.read(serversProvider);
        final pfA = containerA.read(portForwardProvider(spiA.id).notifier);
        addTearDown(() => pfA.stopForward(cfgA.id));
        await pfA.startForward(cfgA.id);
        expect(
          containerA.read(portForwardProvider(spiA.id)).activeForwards[cfgA.id]?.isActive,
          isTrue,
        );
        await verifyEcho(localPortA, 'ECHO_OVER_MONITOR_RELAY');
        await pfA.stopForward(cfgA.id);

        // Case B: Monitor-first, Monitor down -> relays through real OpenSSH `direct-tcpip`.
        sshProxy.setMode(_ProxyMode.pass);
        monitorProxy.setMode(_ProxyMode.refuse);
        final spiB = buildDualSpi(
          id: 'pf-mon-first',
          preferredTransport: ServerTransport.monitorHttp,
        );
        final localPortB = await _LocalSshd._pickFreePort();
        final cfgB = PortForwardConfig(
          id: 'fwd-b',
          serverId: spiB.id,
          name: 'echo-via-ssh',
          type: PortForwardType.local,
          localHost: '127.0.0.1',
          localPort: localPortB,
          remoteHost: '127.0.0.1',
          remotePort: echoServer.port,
        );
        Stores.portForward.put(cfgB);
        final containerB = ProviderContainer();
        addTearDown(containerB.dispose);
        containerB.read(serversProvider);
        final pfB = containerB.read(portForwardProvider(spiB.id).notifier);
        addTearDown(() => pfB.stopForward(cfgB.id));
        await pfB.startForward(cfgB.id);
        expect(
          containerB.read(portForwardProvider(spiB.id)).activeForwards[cfgB.id]?.isActive,
          isTrue,
        );
        await verifyEcho(localPortB, 'ECHO_OVER_SSH_DIRECT_TCPIP');
        await pfB.stopForward(cfgB.id);
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'FileTransferStatus fails over on main isolate from unreachable SSH to real Monitor /fs',
      () async {
        sshProxy.setMode(_ProxyMode.refuse);
        final spi = buildDualSpi(
          id: 'xfer-ssh-to-mon',
          preferredTransport: ServerTransport.ssh,
        );
        final srcFile = File('${workDir.path}/real-src.txt')
          ..writeAsStringSync('downloaded-over-real-monitor-fs-api');
        final dstPath = '${workDir.path}/real-dst.txt';
        if (File(dstPath).existsSync()) File(dstPath).deleteSync();

        final done = Completer<bool>();
        final status = FileTransferStatus(
          job: FileTransfer(
            from: SshFileRef.forServer(spi, srcFile.path),
            to: LocalFileRef(dstPath),
          ),
          completer: done,
          notifyListeners: () {},
        );
        addTearDown(status.dispose);

        expect(
          await done.future.timeout(const Duration(seconds: 20)),
          isTrue,
          reason: 'transfer error: ${status.error}',
        );
        expect(status.activeJob.from, isA<MonitorFileRef>());
        expect(
          File(dstPath).readAsStringSync(),
          'downloaded-over-real-monitor-fs-api',
        );
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'genClient jump-host path reuses the authenticated jump session to fall back to alterUrl',
      () async {
        final targetSshd = await _LocalSshd.start();
        addTearDown(targetSshd.stop);
        final deadPort = await _LocalSshd._pickFreePort();

        Stores.key.put(
          PrivateKeyInfo(
            id: 'target-key',
            name: 'target-ed25519',
            key: targetSshd.clientPrivateKeyPem,
          ),
        );

        final jumpSpi = Spi(
          name: 'jump-box',
          id: 'jump-box',
          ssh: SshCredential(
            ip: '127.0.0.1',
            port: sshProxy.port,
            user: sshd.user,
            keyId: 'e2e-key',
          ),
        );
        final targetSpi = Spi(
          name: 'lan-target',
          id: 'lan-target',
          ssh: SshCredential(
            ip: '127.0.0.1',
            port: deadPort,
            user: targetSshd.user,
            keyId: 'target-key',
            jumpIds: [jumpSpi.id],
            alterUrl: '${targetSshd.user}@127.0.0.1:${targetSshd.port}',
          ),
        );
        Stores.server.put(jumpSpi);
        Stores.server.put(targetSpi);

        sshProxy.reset();
        final client = await genClient(
          targetSpi,
          jumpSpisById: {jumpSpi.id: jumpSpi},
          timeout: const Duration(seconds: 5),
          knownHostFingerprints: {
            hostKeyStorageKey(jumpSpi, 'ssh-ed25519'): sshd.hostFingerprint,
            hostKeyStorageKey(targetSpi, 'ssh-ed25519'):
                targetSshd.hostFingerprint,
          },
          hostCertAuthorities: const [],
        );
        addTearDown(client.close);

        await client.authenticated;
        final out = utf8.decode(await client.run('echo JUMP_ALTER_OK'));
        expect(out, contains('JUMP_ALTER_OK'));
        expect(
          sshProxy.accepted,
          1,
          reason: 'must reuse the already-authenticated jump client for alterUrl',
        );
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );
  });
}
