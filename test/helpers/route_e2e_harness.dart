/// Reusable headless local fixtures for end-to-end route tests (#2146):
/// - [EphemeralSshd]: real local `sshd` with auth-attempt / username tracking
///   and optional SSH host-certificate signing.
/// - [EphemeralMonitor]: real local `server_box_monitor` (HTTP, self-signed
///   HTTPS with `certSha256`, or `[server] trusted_proxies`).
/// - [LocalForwardingProxy]: in-process SOCKS5 (no-auth / RFC 1929), HTTP
///   CONNECT (no-auth / Basic), and HTTP reverse proxy (`X-Forwarded-Proto`).
/// - [FaultTcpProxy]: pass / refuse / blackhole / halfOpen / delay TCP bridge
///   with optional HTTP request-line counting.
/// - [HalfCloseEchoServer]: responds ONLY after receiving client EOF (FIN).
/// - [EphemeralControlMaster]: real OpenSSH ControlMaster over a short socket
///   path for testing ControlMaster reuse & bypass rules.
/// - [ProxyCommandRelayScript]: portable Python3 stdio-to-TCP relay that also
///   records expanded ProxyCommand arguments.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:server_box/core/ssh/socks5.dart';

Future<int> pickFreeLoopbackPort() async {
  final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = probe.port;
  await probe.close();
  return port;
}

String? findFirstExecutable(List<String> candidates) {
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  return null;
}

String? resolveLocalSshdPath() => findFirstExecutable(const [
  '/usr/sbin/sshd',
  '/opt/homebrew/sbin/sshd',
  '/sbin/sshd',
  '/usr/local/sbin/sshd',
]);

String? resolveLocalSshPath() => findFirstExecutable(const [
  '/usr/bin/ssh',
  '/opt/homebrew/bin/ssh',
  '/usr/local/bin/ssh',
]);

String? resolveLocalSshKeygenPath() => findFirstExecutable(const [
  '/usr/bin/ssh-keygen',
  '/opt/homebrew/bin/ssh-keygen',
  '/usr/local/bin/ssh-keygen',
]);

String? resolveLocalOpensslPath() => findFirstExecutable(const [
  '/usr/bin/openssl',
  '/opt/homebrew/bin/openssl',
  '/usr/local/bin/openssl',
]);

String? resolveLocalPython3Path() => findFirstExecutable(const [
  '/usr/bin/python3',
  '/opt/homebrew/bin/python3',
  '/usr/local/bin/python3',
]);

String? resolveLocalSshUser() {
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

String? resolveLocalMonitorBinaryPath() {
  final fromEnv = Platform.environment['SBM_E2E_MONITOR_BIN'];
  if (fromEnv != null && fromEnv.isNotEmpty) {
    final envFile = File(fromEnv);
    return envFile.existsSync() ? envFile.absolute.path : null;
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

Future<void> waitForTcpListening(
  int port, {
  String host = '127.0.0.1',
  Duration timeout = const Duration(seconds: 6),
  String Function()? diagnostic,
  bool Function()? exitedEarly,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (exitedEarly?.call() == true) {
      throw StateError(
        'Process exited before listening on $host:$port'
        '${diagnostic != null ? ':\n${diagnostic()}' : ''}',
      );
    }
    try {
      final s = await Socket.connect(
        host,
        port,
        timeout: const Duration(milliseconds: 200),
      );
      s.destroy();
      return;
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }
  }
  throw TimeoutException(
    'Timed out waiting for $host:$port'
    '${diagnostic != null ? ':\n${diagnostic()}' : ''}',
  );
}

Future<void> waitUntilCondition(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
  Duration interval = const Duration(milliseconds: 50),
  String? reason,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await Future<void>.delayed(interval);
  }
  throw TimeoutException(reason ?? 'Condition not met', timeout);
}

Future<String> generateEncryptedEd25519KeyPem(String passphrase) async {
  final keygen = resolveLocalSshKeygenPath();
  if (keygen == null) {
    throw StateError('ssh-keygen not found');
  }
  final dir = await Directory.systemTemp.createTemp('sbox-enckey-');
  try {
    final keyPath = '${dir.path}/id_ed25519';
    final res = await Process.run(keygen, [
      '-t',
      'ed25519',
      '-N',
      passphrase,
      '-f',
      keyPath,
      '-q',
    ]);
    if (res.exitCode != 0) {
      throw StateError('ssh-keygen encrypted key failed: ${res.stderr}');
    }
    return await File(keyPath).readAsString();
  } finally {
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

/// Real ephemeral OpenSSH daemon bound to `127.0.0.1` with server-side
/// connection/auth log inspection.
final class EphemeralSshd {
  EphemeralSshd._({
    required this.dir,
    required this.process,
    required this.port,
    required this.user,
    required this.clientPrivateKeyPem,
    required this.clientKeyPath,
    required this.hostFingerprint,
    required this.hostKeyType,
    this.hostCertCaPublicLine,
    required this.stderrLines,
  });

  final Directory dir;
  final Process process;
  final int port;
  final String user;
  final String clientPrivateKeyPem;
  final String clientKeyPath;
  final String hostFingerprint;
  final String hostKeyType;
  final String? hostCertCaPublicLine;
  final List<String> stderrLines;

  int _logOffset = 0;

  static final _authLineRe = RegExp(
    r'(Accepted|Failed)\s+\S+\s+for\s+(?:invalid user\s+)?(\S+)|Invalid user\s+(\S+)',
  );
  static final _authEntryLineRe = RegExp(
    r'(Postponed|Accepted|Failed)\s+\S+\s+for\s+(?:invalid user\s+)?(\S+)|Invalid user\s+(\S+)',
  );
  static final _acceptedUserRe = RegExp(r'Accepted\s+\S+\s+for\s+(\S+)');

  void resetCounters() {
    _logOffset = stderrLines.length;
  }

  List<String> get recentLogs => stderrLines.sublist(_logOffset);

  /// Completed authentication outcomes (`Accepted`, `Failed`, `Invalid user`).
  int get authAttemptCount =>
      recentLogs.where((l) => _authLineRe.hasMatch(l)).length;

  /// Any authentication entry, including `Postponed publickey` offers.
  int get authEntryCount =>
      recentLogs.where((l) => _authEntryLineRe.hasMatch(l)).length;

  /// Successful logins only (`Accepted ...`).
  int get acceptedLoginCount =>
      recentLogs.where((l) => _acceptedUserRe.hasMatch(l)).length;

  List<String> get attemptedUsers {
    final out = <String>[];
    for (final line in recentLogs) {
      final m = _authLineRe.firstMatch(line);
      if (m == null) continue;
      final u = m.group(2) ?? m.group(3);
      if (u != null && u.isNotEmpty) out.add(u);
    }
    return out;
  }

  List<String> get acceptedUsers {
    final out = <String>[];
    for (final line in recentLogs) {
      final m = _acceptedUserRe.firstMatch(line);
      if (m != null) out.add(m.group(1)!);
    }
    return out;
  }

  static Future<EphemeralSshd> start({
    String? sharedClientPrivateKeyPem,
    String? sharedClientPublicKeyLine,
    bool allowTcpForwarding = true,
    bool signHostCert = false,
    List<String> hostCertPrincipals = const ['127.0.0.1', 'localhost'],
    String? extraConfig,
  }) async {
    final sshdPath = resolveLocalSshdPath();
    final keygenPath = resolveLocalSshKeygenPath();
    final user = resolveLocalSshUser();
    if (sshdPath == null || keygenPath == null || user == null) {
      throw StateError('sshd/ssh-keygen/USER unavailable on this host');
    }

    final dir = await Directory.systemTemp.createTemp('sbox-route-sshd-');
    Process? proc;
    try {
      final hostKey = '${dir.path}/host_ed25519';
      final clientKey = '${dir.path}/client_ed25519';
      final authKeys = '${dir.path}/authorized_keys';
      final configFile = '${dir.path}/sshd_config';

      Future<void> runKeygen(List<String> args) async {
        final r = await Process.run(keygenPath, args);
        if (r.exitCode != 0) {
          throw StateError('ssh-keygen ${args.join(' ')} failed: ${r.stderr}');
        }
      }

      await runKeygen(['-t', 'ed25519', '-N', '', '-f', hostKey, '-q']);

      late final String clientPem;
      if (sharedClientPrivateKeyPem != null &&
          sharedClientPublicKeyLine != null) {
        await File(clientKey).writeAsString(sharedClientPrivateKeyPem);
        await Process.run('chmod', ['600', clientKey]);
        await File('$clientKey.pub').writeAsString('$sharedClientPublicKeyLine\n');
        await File(authKeys).writeAsString('$sharedClientPublicKeyLine\n');
        clientPem = sharedClientPrivateKeyPem;
      } else {
        await runKeygen(['-t', 'ed25519', '-N', '', '-f', clientKey, '-q']);
        await File('$clientKey.pub').copy(authKeys);
        clientPem = await File(clientKey).readAsString();
      }

      final fpRes = await Process.run(keygenPath, ['-lf', '$hostKey.pub']);
      if (fpRes.exitCode != 0) {
        throw StateError('ssh-keygen -lf failed: ${fpRes.stderr}');
      }
      final hostFingerprint = (fpRes.stdout as String)
          .trim()
          .split(RegExp(r'\s+'))[1];

      String? caPubLine;
      String certLine = '';
      if (signHostCert) {
        final caKey = '${dir.path}/host_ca_ed25519';
        await runKeygen(['-t', 'ed25519', '-N', '', '-f', caKey, '-q']);
        await runKeygen([
          '-s',
          caKey,
          '-I',
          'route-e2e-host-cert',
          '-h',
          '-n',
          hostCertPrincipals.join(','),
          '$hostKey.pub',
        ]);
        caPubLine = (await File('$caKey.pub').readAsString()).trim();
        certLine = 'HostCertificate $hostKey-cert.pub\n';
      }

      final port = await pickFreeLoopbackPort();
      await File(configFile).writeAsString('''
Port $port
ListenAddress 127.0.0.1
HostKey $hostKey
${certLine}AuthorizedKeysFile $authKeys
StrictModes no
UsePAM no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowTcpForwarding ${allowTcpForwarding ? 'yes' : 'no'}
LogLevel VERBOSE
Subsystem sftp internal-sftp
PidFile ${dir.path}/sshd.pid
${extraConfig ?? ''}
''');

      proc = await Process.start(sshdPath, ['-D', '-e', '-f', configFile]);
      final stderrLines = <String>[];
      unawaited(proc.stdout.drain<void>());
      proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(stderrLines.add);
      int? earlyExit;
      unawaited(proc.exitCode.then((code) => earlyExit = code));

      await waitForTcpListening(
        port,
        exitedEarly: () => earlyExit != null,
        diagnostic: () => stderrLines.join('\n'),
      );

      return EphemeralSshd._(
        dir: dir,
        process: proc,
        port: port,
        user: user,
        clientPrivateKeyPem: clientPem,
        clientKeyPath: clientKey,
        hostFingerprint: hostFingerprint,
        hostKeyType: 'ssh-ed25519',
        hostCertCaPublicLine: caPubLine,
        stderrLines: stderrLines,
      );
    } catch (_) {
      proc?.kill(ProcessSignal.sigkill);
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
      rethrow;
    }
  }

  Future<String> get clientPublicKeyLine async =>
      (await File('$clientKeyPath.pub').readAsString()).trim();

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

/// Real ephemeral `server_box_monitor` process supporting plain HTTP,
/// self-signed HTTPS (`certSha256`), and `[server] trusted_proxies`.
final class EphemeralMonitor {
  EphemeralMonitor._({
    required this.dir,
    required this.process,
    required this.port,
    required this.password,
    required this.useTls,
    required this.certSha256,
    required this.logs,
  });

  final Directory dir;
  final Process process;
  final int port;
  final String password;
  final bool useTls;
  final String? certSha256;
  final StringBuffer logs;

  String get url => '${useTls ? 'https' : 'http'}://127.0.0.1:$port';

  static Future<EphemeralMonitor> start({
    String password = 'RouteE2eMonitorPass!2026',
    bool useTls = false,
    List<String> trustedProxies = const [],
    String? serverName,
  }) async {
    final bin = resolveLocalMonitorBinaryPath();
    if (bin == null) {
      throw StateError('server_box_monitor binary not found');
    }
    final dir = await Directory.systemTemp.createTemp('sbox-route-mon-');
    const jwtSecret =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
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
      String? certSha256;
      String tlsSection = '';
      if (useTls) {
        final openssl = resolveLocalOpensslPath();
        if (openssl == null) {
          throw StateError('openssl not found for self-signed Monitor TLS');
        }
        final keyPath = '${dir.path}/tls.key';
        final certPath = '${dir.path}/tls.crt';
        final gen = await Process.run(openssl, [
          'req',
          '-x509',
          '-newkey',
          'rsa:2048',
          '-nodes',
          '-keyout',
          keyPath,
          '-out',
          certPath,
          '-days',
          '30',
          '-subj',
          '/CN=127.0.0.1',
          '-addext',
          'subjectAltName=IP:127.0.0.1,DNS:localhost',
        ]);
        if (gen.exitCode != 0) {
          throw StateError('openssl req failed: ${gen.stderr}');
        }
        final derRes = await Process.run(
          openssl,
          ['x509', '-in', certPath, '-outform', 'DER'],
          stdoutEncoding: null,
        );
        if (derRes.exitCode != 0) {
          throw StateError('openssl x509 DER failed: ${derRes.stderr}');
        }
        certSha256 = sha256.convert(derRes.stdout as List<int>).toString();
        tlsSection = '''
[server.tls]
cert_path = "$certPath"
key_path = "$keyPath"
''';
      }

      final port = await pickFreeLoopbackPort();
      final trustedLine = trustedProxies.isEmpty
          ? ''
          : 'trusted_proxies = [${trustedProxies.map((e) => '"$e"').join(', ')}]\n';
      final nameLine = serverName == null ? '' : 'name = "$serverName"\n';
      final configPath = '${dir.path}/config.toml';
      await File(configPath).writeAsString('''
database_url = "sqlite:${dir.path}/monitor.db"
jwt_secret = "$jwtSecret"

[server]
host = "127.0.0.1"
port = $port
$nameLine$trustedLine
$tlsSection
''');

      final setPwd = await Process.run(
        bin,
        ['password', '--password-env', 'SBM_E2E_PASS'],
        workingDirectory: dir.path,
        environment: env,
        includeParentEnvironment: false,
      );
      if (setPwd.exitCode != 0) {
        throw StateError(
          'server_box_monitor password failed (${setPwd.exitCode}): '
          '${setPwd.stderr}\n${setPwd.stdout}',
        );
      }

      proc = await Process.start(
        bin,
        ['serve', '--addr', '127.0.0.1:$port'],
        workingDirectory: dir.path,
        environment: env,
        includeParentEnvironment: false,
      );
      final logs = StringBuffer();
      proc.stdout.transform(utf8.decoder).listen(logs.write);
      proc.stderr.transform(utf8.decoder).listen(logs.write);
      int? earlyExit;
      unawaited(proc.exitCode.then((code) => earlyExit = code));

      // Wait for /api/v1/health to return 200, bounding the entire probe
      // (connect + response headers + body drain) by the remaining deadline.
      final deadline = DateTime.now().add(const Duration(seconds: 12));
      var ready = false;
      while (DateTime.now().isBefore(deadline)) {
        if (earlyExit != null) {
          throw StateError(
            'server_box_monitor exited early ($earlyExit):\n$logs',
          );
        }
        final remaining = deadline.difference(DateTime.now());
        if (remaining <= Duration.zero) break;
        final attemptTimeout = remaining < const Duration(seconds: 2)
            ? remaining
            : const Duration(seconds: 2);
        final client = HttpClient()
          ..connectionTimeout = attemptTimeout
          ..findProxy = ((_) => 'DIRECT')
          ..badCertificateCallback = (_, _, _) => true;
        try {
          final statusCode = await () async {
            final req = await client.getUrl(
              Uri.parse(
                '${useTls ? 'https' : 'http'}://127.0.0.1:$port/api/v1/health',
              ),
            );
            final resp = await req.close();
            await resp.drain<void>();
            return resp.statusCode;
          }().timeout(attemptTimeout);
          if (statusCode == 200) {
            ready = true;
          }
        } catch (_) {
          // Retry until deadline.
        } finally {
          client.close(force: true);
        }
        if (ready) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!ready) {
        throw StateError(
          'server_box_monitor not healthy on 127.0.0.1:$port:\n$logs',
        );
      }

      return EphemeralMonitor._(
        dir: dir,
        process: proc,
        port: port,
        password: password,
        useTls: useTls,
        certSha256: certSha256,
        logs: logs,
      );
    } catch (_) {
      proc?.kill(ProcessSignal.sigkill);
      if (dir.existsSync()) {
        await dir.delete(recursive: true);
      }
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

enum FaultProxyMode { pass, refuse, blackhole, halfOpen }

/// Fault-injecting loopback TCP proxy with configurable delay and optional
/// plaintext HTTP request-line inspection (for exact `/health` & `/login`
/// counting in race tests).
final class FaultTcpProxy {
  FaultTcpProxy._(this._server, this.upstreamPort, {this.inspectHttp = false});

  final ServerSocket _server;
  final int upstreamPort;
  final bool inspectHttp;

  FaultProxyMode mode = FaultProxyMode.pass;
  Duration connectDelay = Duration.zero;
  int accepted = 0;
  final List<String> observedHttpRequests = [];

  int _generation = 0;
  bool _closed = false;
  final List<({Socket client, Socket? upstream})> _conns = [];

  int get port => _server.port;

  void resetCounters() {
    accepted = 0;
    observedHttpRequests.clear();
  }

  int countHttpPath(String exactPath) => observedHttpRequests.where((r) {
    final sp = r.indexOf(' ');
    if (sp < 0) return false;
    final rawTarget = r.substring(sp + 1);
    final q = rawTarget.indexOf('?');
    final path = q >= 0 ? rawTarget.substring(0, q) : rawTarget;
    return path == exactPath;
  }).length;

  static Future<FaultTcpProxy> start(
    int upstreamPort, {
    bool inspectHttp = false,
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = FaultTcpProxy._(
      server,
      upstreamPort,
      inspectHttp: inspectHttp,
    );
    server.listen(proxy._handleClient, onError: (_) {});
    return proxy;
  }

  void _handleClient(Socket client) {
    accepted++;
    if (_closed || mode == FaultProxyMode.refuse) {
      client.destroy();
      return;
    }
    if (mode == FaultProxyMode.blackhole || mode == FaultProxyMode.halfOpen) {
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
    final delay = connectDelay;
    unawaited(() async {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
        if (_closed || gen != _generation || mode == FaultProxyMode.refuse) {
          client.destroy();
          return;
        }
        if (mode == FaultProxyMode.blackhole ||
            mode == FaultProxyMode.halfOpen) {
          final entry = (client: client, upstream: null);
          _conns.add(entry);
          client.listen(
            (_) {},
            onError: (_) {},
            onDone: () => _conns.remove(entry),
          );
          return;
        }
      }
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
      if (_closed || gen != _generation || mode == FaultProxyMode.refuse) {
        client.destroy();
        upstream.destroy();
        return;
      }

      final entry = (client: client, upstream: upstream);
      _conns.add(entry);
      unawaited(client.done.catchError((_) {}));
      unawaited(upstream.done.catchError((_) {}));

      void cleanup() {
        _conns.remove(entry);
        client.destroy();
        upstream?.destroy();
      }

      var cDone = false;
      var uDone = false;
      final httpParser = inspectHttp
          ? _HttpRequestFramer(observedHttpRequests.add)
          : null;
      void maybeRemove() {
        if (cDone && uDone) {
          _conns.remove(entry);
        }
      }
      client.listen(
        (data) {
          if (mode == FaultProxyMode.pass && gen == _generation) {
            httpParser?.add(data);
            try {
              upstream!.add(data);
            } catch (_) {
              cleanup();
            }
          }
        },
        onError: (_) => cleanup(),
        onDone: () {
          cDone = true;
          if (mode == FaultProxyMode.pass && gen == _generation) {
            unawaited(upstream!.close().catchError((_) {}));
          }
          maybeRemove();
        },
      );
      upstream.listen(
        (data) {
          if (mode == FaultProxyMode.pass && gen == _generation) {
            try {
              client.add(data);
            } catch (_) {
              cleanup();
            }
          }
        },
        onError: (_) => cleanup(),
        onDone: () {
          uDone = true;
          if (mode == FaultProxyMode.pass && gen == _generation) {
            unawaited(client.close().catchError((_) {}));
          }
          maybeRemove();
        },
      );
    }());
  }

  void setMode(FaultProxyMode next) {
    mode = next;
    _generation++;
    if (next == FaultProxyMode.refuse) {
      for (final c in List.of(_conns)) {
        c.client.destroy();
        c.upstream?.destroy();
      }
      _conns.clear();
    } else if (next == FaultProxyMode.halfOpen) {
      for (final c in List.of(_conns)) {
        c.upstream?.destroy();
      }
    }
  }

  Future<void> close() async {
    _closed = true;
    setMode(FaultProxyMode.refuse);
    await _server.close();
  }
}

/// Real in-process bidirectional SOCKS5 (RFC 1928/1929) and HTTP CONNECT
/// (RFC 9110) forwarding proxy.
final class LocalForwardingProxy {
  LocalForwardingProxy._(this._server);

  final ServerSocket _server;
  final Set<Socket> _activeSockets = {};
  int connectionsHandled = 0;
  int authFailures = 0;
  final List<String> connectedTargets = [];

  int get port => _server.port;

  void resetCounters() {
    connectionsHandled = 0;
    authFailures = 0;
    connectedTargets.clear();
  }

  Future<void> close() async {
    for (final s in List.of(_activeSockets)) {
      s.destroy();
    }
    _activeSockets.clear();
    await _server.close();
  }

  static Future<LocalForwardingProxy> startSocks5({
    String? requiredUser,
    String? requiredPwd,
    Map<String, ({String host, int port})> targetRewrites = const {},
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = LocalForwardingProxy._(server);
    final requireAuth = requiredUser != null || requiredPwd != null;
    server.listen((client) {
      proxy._activeSockets.add(client);
      unawaited(
        _handleSocks5(
          client: client,
          proxy: proxy,
          requireAuth: requireAuth,
          requiredUser: requiredUser ?? '',
          requiredPwd: requiredPwd ?? '',
          targetRewrites: targetRewrites,
        ).whenComplete(() => proxy._activeSockets.remove(client)),
      );
    }, onError: (_) {});
    return proxy;
  }

  static Future<LocalForwardingProxy> startHttpConnect({
    String? requiredUser,
    String? requiredPwd,
    int? rejectAllWithStatus,
    Map<String, ({String host, int port})> targetRewrites = const {},
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = LocalForwardingProxy._(server);
    final expectedToken = (requiredUser != null || requiredPwd != null)
        ? base64Encode(utf8.encode('${requiredUser ?? ''}:${requiredPwd ?? ''}'))
        : null;
    server.listen((client) {
      proxy._activeSockets.add(client);
      unawaited(
        _handleHttpConnect(
          client: client,
          proxy: proxy,
          expectedBasicToken: expectedToken,
          rejectAllWithStatus: rejectAllWithStatus,
          targetRewrites: targetRewrites,
        ).whenComplete(() => proxy._activeSockets.remove(client)),
      );
    }, onError: (_) {});
    return proxy;
  }

  static Future<void> _handleSocks5({
    required Socket client,
    required LocalForwardingProxy proxy,
    required bool requireAuth,
    required String requiredUser,
    required String requiredPwd,
    Map<String, ({String host, int port})> targetRewrites = const {},
  }) async {
    final head = SocketHead(client);
    unawaited(client.done.catchError((_) {}));
    Socket? upstream;
    try {
      final header = await head.take(2);
      if (header[0] != 0x05) return;
      final methods = await head.take(header[1]);

      if (requireAuth) {
        if (!methods.contains(0x02)) {
          proxy.authFailures++;
          client.add(const [0x05, 0xFF]);
          await client.flush();
          return;
        }
        client.add(const [0x05, 0x02]);
        await client.flush();

        final authVer = (await head.take(1))[0];
        final uLen = (await head.take(1))[0];
        final user = utf8.decode(await head.take(uLen));
        final pLen = (await head.take(1))[0];
        final pwd = utf8.decode(await head.take(pLen));
        if (authVer != 0x01 || user != requiredUser || pwd != requiredPwd) {
          proxy.authFailures++;
          client.add(const [0x01, 0x01]);
          await client.flush();
          return;
        }
        client.add(const [0x01, 0x00]);
        await client.flush();
      } else {
        if (!methods.contains(0x00)) {
          proxy.authFailures++;
          client.add(const [0x05, 0xFF]);
          await client.flush();
          return;
        }
        client.add(const [0x05, 0x00]);
        await client.flush();
      }

      final req = await head.take(4);
      if (req[0] != 0x05 || req[1] != 0x01) {
        client.add(const [0x05, 0x07, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
        await client.flush();
        return;
      }

      final String host;
      switch (req[3]) {
        case 0x01:
          final raw = await head.take(4);
          host = InternetAddress.fromRawAddress(
            raw,
            type: InternetAddressType.IPv4,
          ).address;
        case 0x04:
          final raw = await head.take(16);
          host = InternetAddress.fromRawAddress(
            raw,
            type: InternetAddressType.IPv6,
          ).address;
        case 0x03:
          final len = (await head.take(1))[0];
          host = utf8.decode(await head.take(len));
        default:
          client.add(const [0x05, 0x08, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
          await client.flush();
          return;
      }
      final portBytes = await head.take(2);
      final port = (portBytes[0] << 8) | portBytes[1];

      proxy.connectionsHandled++;
      final targetKey = '$host:$port';
      proxy.connectedTargets.add(targetKey);
      final rewrite = targetRewrites[targetKey];
      final dialHost = rewrite?.host ?? host;
      final dialPort = rewrite?.port ?? port;

      try {
        upstream = await Socket.connect(
          dialHost,
          dialPort,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        client.add(const [0x05, 0x05, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
        await client.flush();
        return;
      }

      client.add(const [0x05, 0x00, 0x00, 0x01, 127, 0, 0, 1, 0, 0]);
      await client.flush();

      await _relayBidirectional(head.rest(), client, upstream);
    } catch (_) {
      // Closed by peer or aborted during handshake.
    } finally {
      try {
        await head.cancel();
      } catch (_) {}
      upstream?.destroy();
      client.destroy();
    }
  }

  static Future<void> _handleHttpConnect({
    required Socket client,
    required LocalForwardingProxy proxy,
    required String? expectedBasicToken,
    int? rejectAllWithStatus,
    Map<String, ({String host, int port})> targetRewrites = const {},
  }) async {
    final head = SocketHead(client);
    unawaited(client.done.catchError((_) {}));
    Socket? upstream;
    try {
      final raw = await head.takeUntil(const [13, 10, 13, 10], maxBytes: 8192);
      final lines = latin1.decode(raw).split('\r\n');
      final parts = lines.first.split(' ');
      if (parts.length < 3 || parts[0] != 'CONNECT') {
        client.add(utf8.encode('HTTP/1.1 405 Method Not Allowed\r\n\r\n'));
        await client.flush();
        return;
      }

      if (rejectAllWithStatus != null) {
        proxy.authFailures++;
        final reason = rejectAllWithStatus == 403
            ? 'Forbidden'
            : 'Proxy Authentication Required';
        client.add(
          utf8.encode('HTTP/1.1 $rejectAllWithStatus $reason\r\n\r\n'),
        );
        await client.flush();
        return;
      }

      if (expectedBasicToken != null) {
        final authHeader = lines.skip(1).firstWhere(
          (l) => l.toLowerCase().startsWith('proxy-authorization:'),
          orElse: () => '',
        );
        final supplied = authHeader.isEmpty
            ? ''
            : authHeader.substring(authHeader.indexOf(':') + 1).trim();
        if (supplied != 'Basic $expectedBasicToken') {
          proxy.authFailures++;
          client.add(
            utf8.encode('HTTP/1.1 407 Proxy Authentication Required\r\n\r\n'),
          );
          await client.flush();
          return;
        }
      }

      final authority = parts[1];
      final String host;
      final int port;
      if (authority.startsWith('[')) {
        final close = authority.indexOf(']');
        host = authority.substring(1, close);
        port = int.parse(authority.substring(close + 2));
      } else {
        final colon = authority.lastIndexOf(':');
        host = authority.substring(0, colon);
        port = int.parse(authority.substring(colon + 1));
      }

      proxy.connectionsHandled++;
      final targetKey = '$host:$port';
      proxy.connectedTargets.add(targetKey);
      final rewrite = targetRewrites[targetKey];
      final dialHost = rewrite?.host ?? host;
      final dialPort = rewrite?.port ?? port;

      try {
        upstream = await Socket.connect(
          dialHost,
          dialPort,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        client.add(utf8.encode('HTTP/1.1 502 Bad Gateway\r\n\r\n'));
        await client.flush();
        return;
      }

      client.add(utf8.encode('HTTP/1.1 200 Connection Established\r\n\r\n'));
      await client.flush();

      await _relayBidirectional(head.rest(), client, upstream);
    } catch (_) {
      // Closed by peer.
    } finally {
      try {
        await head.cancel();
      } catch (_) {}
      upstream?.destroy();
      client.destroy();
    }
  }

  static Future<void> _relayBidirectional(
    Stream<List<int>> clientToUpstream,
    Socket client,
    Socket upstream,
  ) async {
    unawaited(client.done.catchError((_) {}));
    unawaited(upstream.done.catchError((_) {}));
    final c2uDone = Completer<void>();
    final u2cDone = Completer<void>();
    void finish(Completer<void> c) {
      if (!c.isCompleted) c.complete();
    }

    Future<void> flushAndClose(Socket sink) async {
      try {
        await sink.flush().timeout(const Duration(seconds: 2));
        await sink.close().timeout(const Duration(seconds: 2));
      } catch (_) {
        sink.destroy();
      }
    }

    final c2u = clientToUpstream.listen(
      upstream.add,
      onError: (_) {
        upstream.destroy();
        finish(c2uDone);
      },
      onDone: () {
        unawaited(flushAndClose(upstream).whenComplete(() => finish(c2uDone)));
      },
    );
    final u2c = upstream.listen(
      client.add,
      onError: (_) {
        client.destroy();
        finish(u2cDone);
      },
      onDone: () {
        unawaited(flushAndClose(client).whenComplete(() => finish(u2cDone)));
      },
    );
    try {
      await Future.wait([c2uDone.future, u2cDone.future]);
    } finally {
      await c2u.cancel();
      await u2c.cancel();
    }
  }
}

/// HTTPS-terminating local reverse proxy forwarding to a plaintext local
/// Monitor while injecting `X-Forwarded-Proto: https` (for testing Monitor's
/// `[server] trusted_proxies` and reverse-proxy path handling).
final class LocalTlsReverseProxy {
  LocalTlsReverseProxy._(this._server, this._dir, this.certSha256);

  final HttpServer _server;
  final Directory _dir;
  final String certSha256;
  int requestsForwarded = 0;

  int get port => _server.port;
  String get url => 'https://127.0.0.1:$port';

  static Future<LocalTlsReverseProxy> start({
    required int upstreamPort,
    String forwardedProtoHeader = 'https',
  }) async {
    final openssl = resolveLocalOpensslPath();
    if (openssl == null) {
      throw StateError('openssl not found');
    }
    final dir = await Directory.systemTemp.createTemp('sbox-revproxy-');
    try {
      final keyPath = '${dir.path}/tls.key';
      final certPath = '${dir.path}/tls.crt';
      final gen = await Process.run(openssl, [
        'req',
        '-x509',
        '-newkey',
        'rsa:2048',
        '-nodes',
        '-keyout',
        keyPath,
        '-out',
        certPath,
        '-days',
        '30',
        '-subj',
        '/CN=127.0.0.1',
        '-addext',
        'subjectAltName=IP:127.0.0.1,DNS:localhost',
      ]);
      if (gen.exitCode != 0) {
        throw StateError('openssl req failed: ${gen.stderr}');
      }
      final derRes = await Process.run(
        openssl,
        ['x509', '-in', certPath, '-outform', 'DER'],
        stdoutEncoding: null,
      );
      if (derRes.exitCode != 0) {
        throw StateError('openssl x509 DER failed: ${derRes.stderr}');
      }
      final certSha256 = sha256.convert(derRes.stdout as List<int>).toString();

      final ctx = SecurityContext()
        ..useCertificateChain(certPath)
        ..usePrivateKey(keyPath);
      final server = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        ctx,
      );
      final proxy = LocalTlsReverseProxy._(server, dir, certSha256);
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);

      server.listen((req) async {
        proxy.requestsForwarded++;
        try {
          final targetUri = Uri(
            scheme: 'http',
            host: '127.0.0.1',
            port: upstreamPort,
            path: req.uri.path,
            query: req.uri.hasQuery ? req.uri.query : null,
          );
          final outReq = await client.openUrl(req.method, targetUri);
          req.headers.forEach((name, values) {
            final lower = name.toLowerCase();
            if (lower == 'host' ||
                lower == 'connection' ||
                lower == 'transfer-encoding') {
              return;
            }
            for (final v in values) {
              outReq.headers.add(name, v);
            }
          });
          outReq.headers.set('X-Forwarded-Proto', forwardedProtoHeader);
          await outReq.addStream(req);
          final outResp = await outReq.close();
          req.response.statusCode = outResp.statusCode;
          outResp.headers.forEach((name, values) {
            final lower = name.toLowerCase();
            if (lower == 'transfer-encoding' || lower == 'connection') return;
            for (final v in values) {
              req.response.headers.add(name, v);
            }
          });
          await outResp.pipe(req.response);
        } catch (e) {
          try {
            req.response.statusCode = HttpStatus.badGateway;
            req.response.write('proxy error: $e');
            await req.response.close();
          } catch (_) {}
        }
      }, onError: (_) {}, onDone: () => client.close(force: true));

      return proxy;
    } catch (_) {
      if (dir.existsSync()) await dir.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> close() async {
    await _server.close(force: true);
    if (_dir.existsSync()) await _dir.delete(recursive: true);
  }
}

/// TCP server that reads all client data until EOF (FIN), and ONLY AFTER client
/// EOF writes back `REPLY:<payload>` and closes. Proves true half-close across
/// Monitor `/api/v1/stream/ws` relays (an echo test cannot).
final class HalfCloseEchoServer {
  HalfCloseEchoServer._(this._server);

  final ServerSocket _server;
  final Set<Socket> _activeSockets = {};
  int completedRequests = 0;

  int get port => _server.port;

  static Future<HalfCloseEchoServer> start() async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final instance = HalfCloseEchoServer._(server);
    server.listen((socket) {
      instance._activeSockets.add(socket);
      unawaited(() async {
        final buf = BytesBuilder(copy: false);
        try {
          await for (final chunk in socket) {
            buf.add(chunk);
          }
          // Only reached after the client half-closes (sends FIN / EOF).
          final received = utf8.decode(buf.takeBytes());
          socket.add(utf8.encode('AFTER-EOF:$received'));
          await socket.flush();
          await socket.close();
          instance.completedRequests++;
        } catch (_) {
          socket.destroy();
        } finally {
          instance._activeSockets.remove(socket);
        }
      }());
    }, onError: (_) {});
    return instance;
  }

  Future<void> close() async {
    for (final s in List.of(_activeSockets)) {
      s.destroy();
    }
    _activeSockets.clear();
    await _server.close();
  }
}

/// Real local OpenSSH `ControlMaster` attached to an [EphemeralSshd] using a
/// short Unix domain socket path (staying well under macOS's 104-byte `sun_path`
/// limit).
final class EphemeralControlMaster {
  EphemeralControlMaster._({
    required this.dir,
    required this.controlPathTemplate,
    required this.host,
    required this.port,
    required this.user,
    required this.sshPath,
    required this.pid,
  });

  final Directory dir;
  final String controlPathTemplate;
  final String host;
  final int port;
  final String user;
  final String sshPath;
  final int? pid;

  static final _masterPidRe = RegExp(r'pid=(\d+)');

  static Future<EphemeralControlMaster> start(EphemeralSshd sshd) =>
      startForEndpoint(
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        privateKeyPath: sshd.clientKeyPath,
      );

  static Future<EphemeralControlMaster> startForEndpoint({
    required String host,
    required int port,
    required String user,
    required String privateKeyPath,
    bool literalSocketName = false,
  }) async {
    final sshPath = resolveLocalSshPath();
    if (sshPath == null) {
      throw StateError('ssh binary not found');
    }
    // Keep path short for macOS sockaddr_un.sun_path (104 bytes max).
    final dir = await Directory('/tmp').createTemp('sbmcm-');
    final controlPath = literalSocketName ? '${dir.path}/m.sock' : '${dir.path}/m-%C';
    Process? launchProc;
    try {
      launchProc = await Process.start(sshPath, [
        '-F',
        '/dev/null',
        '-o',
        'ControlMaster=yes',
        '-o',
        'ControlPath=$controlPath',
        '-o',
        'ControlPersist=no',
        '-o',
        'StrictHostKeyChecking=no',
        '-o',
        'UserKnownHostsFile=/dev/null',
        '-o',
        'IdentitiesOnly=yes',
        '-o',
        'BatchMode=yes',
        '-i',
        privateKeyPath,
        '-p',
        '$port',
        '-fN',
        '$user@$host',
      ]);
      final stderrBuf = StringBuffer();
      unawaited(launchProc.stdout.drain<void>().catchError((_) {}));
      final stderrDone = launchProc.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .forEach(stderrBuf.write);
      unawaited(stderrDone.catchError((_) {}));
      final exitCode = await launchProc.exitCode.timeout(
        const Duration(seconds: 10),
      );
      await stderrDone
          .timeout(const Duration(seconds: 2), onTimeout: () {})
          .catchError((_) {});
      launchProc = null;
      if (exitCode != 0) {
        throw StateError(
          'ssh ControlMaster start failed ($exitCode): $stderrBuf',
        );
      }
      final check = await Process.run(sshPath, [
        '-F',
        '/dev/null',
        '-O',
        'check',
        '-o',
        'ControlPath=$controlPath',
        '-p',
        '$port',
        '$user@$host',
      ]).timeout(const Duration(seconds: 5));
      if (check.exitCode != 0) {
        throw StateError(
          'ssh ControlMaster check failed (${check.exitCode}): ${check.stderr}',
        );
      }
      int? parsedPid;
      final pidMatch = _masterPidRe.firstMatch('${check.stderr}\n${check.stdout}');
      if (pidMatch != null) {
        parsedPid = int.tryParse(pidMatch.group(1)!);
      }
      return EphemeralControlMaster._(
        dir: dir,
        controlPathTemplate: controlPath,
        host: host,
        port: port,
        user: user,
        sshPath: sshPath,
        pid: parsedPid,
      );
    } catch (_) {
      if (launchProc != null) {
        launchProc.kill(ProcessSignal.sigterm);
        await launchProc.exitCode.timeout(
          const Duration(seconds: 3),
          onTimeout: () {
            launchProc!.kill(ProcessSignal.sigkill);
            return -1;
          },
        );
      }
      // Attempt -O exit even if launch timed out after daemonizing.
      try {
        await Process.run(sshPath, [
          '-F',
          '/dev/null',
          '-O',
          'exit',
          '-o',
          'ControlPath=$controlPath',
          '-p',
          '$port',
          '$user@$host',
        ]).timeout(const Duration(seconds: 3));
      } catch (_) {}
      if (dir.existsSync()) await dir.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> stop() async {
    var exited = false;
    try {
      final exitRes = await Process.run(sshPath, [
        '-F',
        '/dev/null',
        '-O',
        'exit',
        '-o',
        'ControlPath=$controlPathTemplate',
        '-p',
        '$port',
        '$user@$host',
      ]).timeout(const Duration(seconds: 3));
      exited = exitRes.exitCode == 0;
    } catch (_) {}
    if (!exited && pid != null) {
      Process.killPid(pid!, ProcessSignal.sigterm);
    }
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

/// Portable Python3 stdio-to-TCP relay script for testing real `CommandNode`
/// (`ProxyCommand`) execution and exact token expansion (`%h`, `%p`, `%r`,
/// `%n`, `%j`, `%%`).
final class ProxyCommandRelayScript {
  ProxyCommandRelayScript._(this.dir, this.scriptPath, this.argsLogPath);

  final Directory dir;
  final String scriptPath;
  final String argsLogPath;

  String commandTemplate({String extraArgs = ''}) {
    final suffix = extraArgs.isEmpty ? '' : ' $extraArgs';
    return '$scriptPath %h %p$suffix';
  }

  Future<List<List<String>>> readLoggedInvocations() async {
    final f = File(argsLogPath);
    if (!f.existsSync()) return const [];
    final lines = await f.readAsLines();
    return [
      for (final l in lines)
        if (l.trim().isNotEmpty)
          (jsonDecode(l) as List<dynamic>).cast<String>(),
    ];
  }

  Future<void> clearLog() async {
    final f = File(argsLogPath);
    if (f.existsSync()) await f.writeAsString('');
  }

  static Future<ProxyCommandRelayScript> create() async {
    final py = resolveLocalPython3Path();
    if (py == null) {
      throw StateError('python3 not found');
    }
    final dir = await Directory.systemTemp.createTemp('sbox-pcmd-');
    try {
      final scriptPath = '${dir.path}/relay.py';
      final argsLogPath = '${dir.path}/args.jsonl';
      await File(scriptPath).writeAsString('''#!$py
import json, os, selectors, socket, sys

with open(${jsonEncode(argsLogPath)}, "a", encoding="utf-8") as f:
    f.write(json.dumps(sys.argv[1:]) + "\\n")

host = sys.argv[1]
port = int(sys.argv[2])
sock = socket.create_connection((host, port), timeout=5)
sock.setblocking(False)
stdin_fd = sys.stdin.fileno()
stdout_fd = sys.stdout.fileno()
os.set_blocking(stdin_fd, False)

sel = selectors.DefaultSelector()
sel.register(sock, selectors.EVENT_READ, "sock")
sel.register(stdin_fd, selectors.EVENT_READ, "stdin")

stdin_open = True
sock_open = True
try:
    while sock_open:
        events = sel.select(timeout=5.0)
        for key, _ in events:
            if key.data == "stdin":
                try:
                    data = os.read(stdin_fd, 16384)
                except BlockingIOError:
                    continue
                if not data:
                    stdin_open = False
                    sel.unregister(stdin_fd)
                    try:
                        sock.shutdown(socket.SHUT_WR)
                    except OSError:
                        pass
                else:
                    sock.setblocking(True)
                    sock.sendall(data)
                    sock.setblocking(False)
            else:
                try:
                    data = sock.recv(16384)
                except BlockingIOError:
                    continue
                if not data:
                    sock_open = False
                    break
                view = memoryview(data)
                while view:
                    written = os.write(stdout_fd, view)
                    view = view[written:]
finally:
    try:
        sock.close()
    except OSError:
        pass
''');
      final chmod = await Process.run('chmod', ['755', scriptPath]);
      if (chmod.exitCode != 0) {
        throw StateError('chmod failed: ${chmod.stderr}');
      }
      return ProxyCommandRelayScript._(dir, scriptPath, argsLogPath);
    } catch (_) {
      if (dir.existsSync()) await dir.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> dispose() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  }
}

/// Per-connection HTTP/1.1 request framer that accurately extracts request
/// lines across arbitrary TCP chunk boundaries without misinterpreting headers
/// or request bodies as new requests.
final class _HttpRequestFramer {
  _HttpRequestFramer(this.onRequest);

  final void Function(String methodAndTarget) onRequest;

  final List<int> _buf = <int>[];
  bool _upgraded = false;
  bool _readingBody = false;
  bool _chunked = false;
  int _remainingBody = 0;
  bool _readingChunkSize = true;
  bool _readingChunkTrailers = false;

  void add(List<int> bytes) {
    if (_upgraded) return;
    _buf.addAll(bytes);
    _drain();
  }

  int _indexOfBytes(List<int> pattern) {
    final limit = _buf.length - pattern.length;
    for (var i = 0; i <= limit; i++) {
      var matched = true;
      for (var j = 0; j < pattern.length; j++) {
        if (_buf[i + j] != pattern[j]) {
          matched = false;
          break;
        }
      }
      if (matched) return i;
    }
    return -1;
  }

  void _drain() {
    while (true) {
      if (!_readingBody) {
        final headerEnd = _indexOfBytes(const [13, 10, 13, 10]);
        if (headerEnd < 0) return;
        final headerBytes = _buf.sublist(0, headerEnd);
        _buf.removeRange(0, headerEnd + 4);

        final lines = latin1.decode(headerBytes, allowInvalid: true).split('\r\n');
        if (lines.isEmpty) continue;
        final parts = lines.first.trim().split(' ');
        if (parts.length >= 2) {
          onRequest('${parts[0]} ${parts[1]}');
        }

        var contentLength = 0;
        var chunked = false;
        var upgraded = false;
        for (final line in lines.skip(1)) {
          final colon = line.indexOf(':');
          if (colon <= 0) continue;
          final key = line.substring(0, colon).trim().toLowerCase();
          final val = line.substring(colon + 1).trim();
          if (key == 'upgrade' && val.isNotEmpty) {
            upgraded = true;
          } else if (key == 'transfer-encoding' &&
              val.toLowerCase().contains('chunked')) {
            chunked = true;
          } else if (key == 'content-length') {
            contentLength = int.tryParse(val) ?? 0;
          }
        }
        if (upgraded) {
          _upgraded = true;
          _buf.clear();
          return;
        }
        if (chunked) {
          _readingBody = true;
          _chunked = true;
          _readingChunkSize = true;
          _readingChunkTrailers = false;
          _remainingBody = 0;
        } else if (contentLength > 0) {
          _readingBody = true;
          _chunked = false;
          _remainingBody = contentLength;
        }
      } else if (!_chunked) {
        if (_buf.length < _remainingBody) {
          _remainingBody -= _buf.length;
          _buf.clear();
          return;
        }
        _buf.removeRange(0, _remainingBody);
        _remainingBody = 0;
        _readingBody = false;
      } else if (_readingChunkTrailers) {
        final lineEnd = _indexOfBytes(const [13, 10]);
        if (lineEnd < 0) return;
        final isEmpty = lineEnd == 0;
        _buf.removeRange(0, lineEnd + 2);
        if (isEmpty) {
          _readingChunkTrailers = false;
          _readingBody = false;
          _chunked = false;
        }
      } else if (_readingChunkSize) {
        final lineEnd = _indexOfBytes(const [13, 10]);
        if (lineEnd < 0) return;
        final sizeLine = latin1
            .decode(_buf.sublist(0, lineEnd), allowInvalid: true)
            .split(';')
            .first
            .trim();
        _buf.removeRange(0, lineEnd + 2);
        final chunkSize = int.tryParse(sizeLine, radix: 16) ?? 0;
        if (chunkSize <= 0) {
          _readingChunkTrailers = true;
        } else {
          // Chunk payload + trailing CRLF.
          _remainingBody = chunkSize + 2;
          _readingChunkSize = false;
        }
      } else {
        if (_buf.length < _remainingBody) {
          _remainingBody -= _buf.length;
          _buf.clear();
          return;
        }
        _buf.removeRange(0, _remainingBody);
        _remainingBody = 0;
        _readingChunkSize = true;
      }
    }
  }
}
