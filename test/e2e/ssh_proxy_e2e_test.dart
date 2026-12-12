/// Self-contained end-to-end tests dialing a real local `sshd` through real
/// bidirectional-forwarding SOCKS5 (no-auth & RFC 1929 user/pass) and HTTP
/// CONNECT (no-auth & Basic auth) proxies using the app's real [RouteDialService.dialSsh] and
/// [probeHostKey] code paths.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/socks5.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';

import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void _putProxy(SshProxy proxy) {
  final lifted = LegacySpi.liftProxy(proxy);
  if (lifted.credential case final cred?) Stores.credential.put(cred);
  Stores.node.put(lifted.node);
}

/// Real bidirectional TCP forwarding proxy supporting SOCKS5 (RFC 1928/1929)
/// and HTTP CONNECT (RFC 9110 §9.3.6).
class _LocalForwardingProxy {
  _LocalForwardingProxy._(this._server);

  final ServerSocket _server;
  int connectionsHandled = 0;
  final List<String> connectedTargets = [];

  int get port => _server.port;

  Future<void> close() => _server.close();

  static Future<_LocalForwardingProxy> startSocks5({
    String? requiredUser,
    String? requiredPwd,
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = _LocalForwardingProxy._(server);
    final requireAuth = requiredUser != null || requiredPwd != null;

    server.listen(
      (client) {
        unawaited(_handleSocks5(
          client: client,
          proxy: proxy,
          requireAuth: requireAuth,
          requiredUser: requiredUser ?? '',
          requiredPwd: requiredPwd ?? '',
        ));
      },
      onError: (_) {},
    );
    return proxy;
  }

  static Future<_LocalForwardingProxy> startHttpConnect({
    String? requiredUser,
    String? requiredPwd,
  }) async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final proxy = _LocalForwardingProxy._(server);
    final expectedToken = (requiredUser != null || requiredPwd != null)
        ? base64Encode(utf8.encode('${requiredUser ?? ''}:${requiredPwd ?? ''}'))
        : null;

    server.listen(
      (client) {
        unawaited(_handleHttpConnect(
          client: client,
          proxy: proxy,
          expectedBasicToken: expectedToken,
        ));
      },
      onError: (_) {},
    );
    return proxy;
  }

  static Future<void> _handleSocks5({
    required Socket client,
    required _LocalForwardingProxy proxy,
    required bool requireAuth,
    required String requiredUser,
    required String requiredPwd,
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
          client.add(const [0x01, 0x01]);
          await client.flush();
          return;
        }
        client.add(const [0x01, 0x00]);
        await client.flush();
      } else {
        if (!methods.contains(0x00)) {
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
      proxy.connectedTargets.add('$host:$port');

      try {
        upstream = await Socket.connect(
          host,
          port,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        client.add(const [0x05, 0x05, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
        await client.flush();
        return;
      }

      client.add(const [0x05, 0x00, 0x00, 0x01, 127, 0, 0, 1, 0, 0]);
      await client.flush();

      await _relay(head.rest(), client, upstream);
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
    required _LocalForwardingProxy proxy,
    required String? expectedBasicToken,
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

      if (expectedBasicToken != null) {
        final authHeader = lines.skip(1).firstWhere(
          (l) => l.toLowerCase().startsWith('proxy-authorization:'),
          orElse: () => '',
        );
        final supplied = authHeader.isEmpty
            ? ''
            : authHeader.substring(authHeader.indexOf(':') + 1).trim();
        if (supplied != 'Basic $expectedBasicToken') {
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
      proxy.connectedTargets.add('$host:$port');

      try {
        upstream = await Socket.connect(
          host,
          port,
          timeout: const Duration(seconds: 3),
        );
      } catch (_) {
        client.add(utf8.encode('HTTP/1.1 502 Bad Gateway\r\n\r\n'));
        await client.flush();
        return;
      }

      client.add(utf8.encode('HTTP/1.1 200 Connection Established\r\n\r\n'));
      await client.flush();

      await _relay(head.rest(), client, upstream);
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

  static Future<void> _relay(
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

/// Manages a real ephemeral local `sshd` process bound to 127.0.0.1.
class _LocalSshd {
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

  static String? _resolveSshUser() {
    final user = Platform.environment['USER'];
    if (user != null && user.isNotEmpty) return user;
    final logname = Platform.environment['LOGNAME'];
    if (logname != null && logname.isNotEmpty) return logname;
    return null;
  }

  static Future<_LocalSshd?> start() async {
    const sshdPath = '/usr/sbin/sshd';
    if (!File(sshdPath).existsSync()) return null;

    final user = _resolveSshUser();
    if (user == null) return null;

    final dir = await Directory.systemTemp.createTemp('sbox-proxy-sshd-');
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

      // Extract expected OpenSSH SHA256 fingerprint of host key.
      final fpRes = await Process.run('ssh-keygen', ['-lf', '$hostKey.pub']);
      if (fpRes.exitCode != 0) {
        throw StateError('ssh-keygen -lf failed: ${fpRes.stderr}');
      }
      final fpParts = (fpRes.stdout as String).trim().split(RegExp(r'\s+'));
      final hostFingerprint = fpParts[1];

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

      final proc = await Process.start(sshdPath, ['-D', '-e', '-f', configFile]);
      // Drain stderr so sshd never blocks on a full pipe buffer.
      final stderrBuf = StringBuffer();
      proc.stderr.transform(utf8.decoder).listen(stderrBuf.write);

      // Wait until sshd accepts TCP connections.
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      var ready = false;
      while (DateTime.now().isBefore(deadline)) {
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
        proc.kill(ProcessSignal.sigkill);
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
      await dir.delete(recursive: true);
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

  final hasSshd = File('/usr/sbin/sshd').existsSync();
  final hasSshUser = _LocalSshd._resolveSshUser() != null;
  final skipReason = !hasSshd
      ? 'no /usr/sbin/sshd'
      : !hasSshUser
      ? 'USER and LOGNAME are unset or empty'
      : null;

  group('SSH over SOCKS5 & HTTP CONNECT real sshd E2E', skip: skipReason, () {
    late _LocalSshd sshd;
    late _LocalForwardingProxy socks5NoAuth;
    late _LocalForwardingProxy socks5Auth;
    late _LocalForwardingProxy httpNoAuth;
    late _LocalForwardingProxy httpAuth;
    late int closedPort;
    final cleanups = <Future<void> Function()>[];

    setUpAll(() async {
      await initRustLibForTest();
      sshd = (await _LocalSshd.start())!;
      cleanups.add(sshd.stop);
      socks5NoAuth = await _LocalForwardingProxy.startSocks5();
      cleanups.add(socks5NoAuth.close);
      socks5Auth = await _LocalForwardingProxy.startSocks5(
        requiredUser: 'proxyuser',
        requiredPwd: 'proxypass!@#',
      );
      cleanups.add(socks5Auth.close);
      httpNoAuth = await _LocalForwardingProxy.startHttpConnect();
      cleanups.add(httpNoAuth.close);
      httpAuth = await _LocalForwardingProxy.startHttpConnect(
        requiredUser: 'httpuser',
        requiredPwd: 'httppass',
      );
      cleanups.add(httpAuth.close);
      // Reserve and release a port so connecting to it fails fast with ECONNREFUSED.
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      closedPort = probe.port;
      await probe.close();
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
      await openTestDb();
      await Stores.setting.init();
      Stores.server.dropCache();
      Stores.key.dropCache();
      Stores.node.dropCache();
      Stores.credential.dropCache();
      Stores.key.put(
        PrivateKeyInfo(
          id: 'k1',
          name: 'e2e-ed25519',
          key: sshd.clientPrivateKeyPem,
        ),
      );
    });

    tearDown(closeTestDb);

    Future<String> runCommandVia({
      required Spi spi,
      Map<String, Spi>? jumpSpisById,
      Map<String, SshProxy>? proxiesById,
      required String command,
    }) async {
      final client = (await RouteDialService.dialSsh(
        spi,
        timeout: const Duration(seconds: 8),
        knownHostFingerprints: const {},
        hostCertAuthorities: const [],
        onHostKeyPrompt: (_) async => true,
        onHostKeyAccepted: (_, _) {},
      )).client;
      try {
        await client.authenticated;
        final out = await client.run(command);
        return utf8.decode(out).trim();
      } finally {
        client.close();
      }
    }

    test('connects, executes command, and opens SFTP over SOCKS5 (no-auth)', () async {
      final proxy = SshProxy(
        id: 'p-s5',
        name: 's5-noauth',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5NoAuth.port,
      );
      _putProxy(proxy);

      final spi = seedSshServer(
        id: 'srv-s5',
        name: 'local-s5',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: proxy.id,
      );

      final before = socks5NoAuth.connectionsHandled;
      final client = (await RouteDialService.dialSsh(
        spi,
        timeout: const Duration(seconds: 8),
        knownHostFingerprints: const {},
        hostCertAuthorities: const [],
        onHostKeyPrompt: (_) async => true,
        onHostKeyAccepted: (_, _) {},
      )).client;
      try {
        await client.authenticated;
        final out = utf8.decode(await client.run('echo socks5-e2e-ok')).trim();
        expect(out, 'socks5-e2e-ok');

        // Verify SFTP subsystem also works cleanly over the proxied socket.
        final sftp = await client.sftp();
        final probeFile = '${sshd.dir.path}/sftp_probe.txt';
        final handle = await sftp.open(
          probeFile,
          mode: SftpFileOpenMode.create |
              SftpFileOpenMode.write |
              SftpFileOpenMode.truncate,
        );
        await handle.writeBytes(Uint8List.fromList(utf8.encode('proxied-sftp')));
        await handle.close();
        await sftp.close();
        expect(await File(probeFile).readAsString(), 'proxied-sftp');
      } finally {
        client.close();
      }
      expect(socks5NoAuth.connectionsHandled, before + 1);
    });

    test('connects over SOCKS5 with RFC 1929 auth and rejects wrong password', () async {
      final badProxy = SshProxy(
        id: 'p-s5-bad',
        name: 's5-bad',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5Auth.port,
        user: 'proxyuser',
        pwd: 'wrong',
      );
      final goodProxy = SshProxy(
        id: 'p-s5-good',
        name: 's5-good',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5Auth.port,
        user: 'proxyuser',
        pwd: 'proxypass!@#',
      );
      _putProxy(badProxy);
      _putProxy(goodProxy);

      final badSpi = seedSshServer(
        id: 'srv-s5-bad',
        name: 's5-bad',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: badProxy.id,
      );
      await expectLater(
        runCommandVia(spi: badSpi, command: 'echo nope'),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.auth)),
      );

      final before = socks5Auth.connectionsHandled;
      final goodSpi = seedSshServer(
        id: 'srv-s5-good',
        name: 's5-good',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: goodProxy.id,
      );
      expect(
        await runCommandVia(spi: goodSpi, command: 'echo socks5-auth-ok'),
        'socks5-auth-ok',
      );
      expect(socks5Auth.connectionsHandled, before + 1);
    });

    test('connects over HTTP CONNECT (no-auth & Basic auth) and rejects 407', () async {
      final pNoAuth = SshProxy(
        id: 'p-http-noauth',
        name: 'http-noauth',
        type: SshProxyType.http,
        host: '127.0.0.1',
        port: httpNoAuth.port,
      );
      final pAuthBad = SshProxy(
        id: 'p-http-bad',
        name: 'http-bad',
        type: SshProxyType.http,
        host: '127.0.0.1',
        port: httpAuth.port,
        user: 'httpuser',
        pwd: 'wrong',
      );
      final pAuthGood = SshProxy(
        id: 'p-http-good',
        name: 'http-good',
        type: SshProxyType.http,
        host: '127.0.0.1',
        port: httpAuth.port,
        user: 'httpuser',
        pwd: 'httppass',
      );
      _putProxy(pNoAuth);
      _putProxy(pAuthBad);
      _putProxy(pAuthGood);

      final beforeNoAuth = httpNoAuth.connectionsHandled;
      final spiNoAuth = seedSshServer(
        id: 'srv-http-1',
        name: 'http-1',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: pNoAuth.id,
      );
      expect(
        await runCommandVia(spi: spiNoAuth, command: 'echo http-noauth-ok'),
        'http-noauth-ok',
      );
      expect(httpNoAuth.connectionsHandled, beforeNoAuth + 1);

      final spiBad = seedSshServer(
        id: 'srv-http-bad',
        name: 'http-bad',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: pAuthBad.id,
      );
      await expectLater(
        runCommandVia(spi: spiBad, command: 'echo nope'),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.auth)),
      );

      final beforeAuth = httpAuth.connectionsHandled;
      final spiGood = seedSshServer(
        id: 'srv-http-good',
        name: 'http-good',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: pAuthGood.id,
      );
      expect(
        await runCommandVia(spi: spiGood, command: 'echo http-auth-ok'),
        'http-auth-ok',
      );
      expect(httpAuth.connectionsHandled, beforeAuth + 1);
    });

    test('alterUrl fallback still dials through the configured proxy', () async {
      final proxy = SshProxy(
        id: 'p-alter',
        name: 's5-alter',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5NoAuth.port,
      );
      _putProxy(proxy);

      final before = socks5NoAuth.connectionsHandled;
      final spi = seedSshServer(
        id: 'srv-alter',
        name: 'alter-via-proxy',
        host: '127.0.0.1',
        port: closedPort,
        user: sshd.user,
        keyId: 'k1',
        via: proxy.id,
        alterHost: '127.0.0.1',
        alterPort: sshd.port,
        alterUser: sshd.user,
        dialMode: DialMode.sequential,
      );

      expect(
        await runCommandVia(spi: spi, command: 'echo alter-via-proxy-ok'),
        'alter-via-proxy-ok',
      );
      // Both primary attempt and alterUrl fallback went through the proxy.
      expect(socks5NoAuth.connectionsHandled, before + 2);
    });

    test('chains proxy -> SSH jump server -> target server end-to-end', () async {
      final proxy = SshProxy(
        id: 'p-chain',
        name: 's5-chain',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5Auth.port,
        user: 'proxyuser',
        pwd: 'proxypass!@#',
      );
      _putProxy(proxy);

      // Jump connects to sshd via SOCKS5; target hops through jump using
      // `localhost` so address-level cycle detection distinguishes hop vs target.
      final jumpSpi = seedSshServer(
        id: 'srv-jump-e2e',
        name: 'bastion',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: proxy.id,
      );
      final targetSpi = seedSshServer(
        id: 'srv-target-e2e',
        name: 'target',
        host: 'localhost',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: '${jumpSpi.id}:ssh',
      );

      final before = socks5Auth.connectionsHandled;
      expect(
        await runCommandVia(
          spi: targetSpi,
          command: 'echo proxy-jump-target-ok',
        ),
        'proxy-jump-target-ok',
      );
      expect(socks5Auth.connectionsHandled, before + 1);
    });

    test('probeHostKey reads real sshd fingerprint through SOCKS5 and HTTP proxies', () async {
      final s5 = SshProxy(
        id: 'p-probe-s5',
        name: 'probe-s5',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5NoAuth.port,
      );
      final http = SshProxy(
        id: 'p-probe-http',
        name: 'probe-http',
        type: SshProxyType.http,
        host: '127.0.0.1',
        port: httpAuth.port,
        user: 'httpuser',
        pwd: 'httppass',
      );
      _putProxy(s5);
      _putProxy(http);

      final s5Before = socks5NoAuth.connectionsHandled;
      final s5Key = await probeHostKey(
        SshCredential(
          ip: '127.0.0.1',
          port: sshd.port,
          user: sshd.user,
          proxyId: s5.id,
        ),
      );
      expect(s5Key, isNotNull);
      expect(s5Key!.type, 'ssh-ed25519');
      expect(s5Key.fingerprint, sshd.hostFingerprint);
      expect(socks5NoAuth.connectionsHandled, s5Before + 1);

      final httpBefore = httpAuth.connectionsHandled;
      final httpKey = await probeHostKey(
        SshCredential(
          ip: '127.0.0.1',
          port: sshd.port,
          user: sshd.user,
          proxyId: http.id,
        ),
      );
      expect(httpKey, isNotNull);
      expect(httpKey!.fingerprint, sshd.hostFingerprint);
      expect(httpAuth.connectionsHandled, httpBefore + 1);

      // Missing proxy returns null instead of bypassing proxy to connect directly.
      final missingKey = await probeHostKey(
        SshCredential(
          ip: '127.0.0.1',
          port: sshd.port,
          user: sshd.user,
          proxyId: 'does-not-exist',
        ),
      );
      expect(missingKey, isNull);
    });

    test('missing jump proxy fails closed, while unreachable jump proxy fails over to healthy jump', () async {
      final goodProxy = SshProxy(
        id: 'p-jump-ok',
        name: 'jump-ok',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: socks5NoAuth.port,
      );
      _putProxy(goodProxy);
      final brokenJump = seedSshServer(
        id: 'j-missing-proxy',
        name: 'broken-jump',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: 'missing-proxy-id',
        strict: false,
      );
      final healthyJump = seedSshServer(
        id: 'j-healthy-proxy',
        name: 'healthy-jump',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: goodProxy.id,
      );
      const pendingTargetId = 't-failover-missing';
      final pendingCred = route.SshCredential(
        id: '$pendingTargetId:ssh-cred',
        ownerServerId: pendingTargetId,
        user: sshd.user,
        keyIds: const ['k1'],
      );
      const pendingTarget = Spi(
        id: pendingTargetId,
        name: 'target-pending',
        routes: [
          ServerRoute(nodeId: '$pendingTargetId:ssh-1'),
          ServerRoute(nodeId: '$pendingTargetId:ssh-2'),
        ],
        dialMode: DialMode.sequential,
      );
      Stores.server.saveWithOwned(
        pendingTarget,
        credentials: [pendingCred],
        nodes: [
          SshNode(
            id: '$pendingTargetId:ssh-1',
            ownerServerId: pendingTargetId,
            host: 'localhost',
            port: sshd.port,
            credentialId: pendingCred.id,
            via: '${brokenJump.id}:ssh',
          ),
          SshNode(
            id: '$pendingTargetId:ssh-2',
            ownerServerId: pendingTargetId,
            host: 'localhost',
            port: sshd.port,
            credentialId: pendingCred.id,
            via: '${healthyJump.id}:ssh',
          ),
        ],
        strict: false,
      );

      // A candidate with an unresolved proxy hop fails closed instead of
      // skipping past it (#2107).
      final beforeMissing = socks5NoAuth.connectionsHandled;
      await expectLater(
        runCommandVia(spi: pendingTarget, command: 'echo should-not-run'),
        throwsA(isA<SSHErr>()),
      );
      expect(socks5NoAuth.connectionsHandled, beforeMissing);

      // An unreachable proxy on jump 1 fails over cleanly to jump 2.
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final deadPort = probe.port;
      await probe.close();
      final deadProxy = SshProxy(
        id: 'p-jump-dead',
        name: 'jump-dead',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: deadPort,
      );
      _putProxy(deadProxy);
      final unreachableJump = seedSshServer(
        id: 'j-dead-proxy',
        name: 'dead-jump',
        host: '127.0.0.1',
        port: sshd.port,
        user: sshd.user,
        keyId: 'k1',
        via: deadProxy.id,
      );
      const failoverTargetId = 't-failover-dead';
      final failoverCred = route.SshCredential(
        id: '$failoverTargetId:ssh-cred',
        ownerServerId: failoverTargetId,
        user: sshd.user,
        keyIds: const ['k1'],
      );
      const failoverTarget = Spi(
        id: failoverTargetId,
        name: 'target-failover',
        routes: [
          ServerRoute(nodeId: '$failoverTargetId:ssh-1'),
          ServerRoute(nodeId: '$failoverTargetId:ssh-2'),
        ],
        dialMode: DialMode.sequential,
      );
      Stores.server.saveWithOwned(
        failoverTarget,
        credentials: [failoverCred],
        nodes: [
          SshNode(
            id: '$failoverTargetId:ssh-1',
            ownerServerId: failoverTargetId,
            host: 'localhost',
            port: sshd.port,
            credentialId: failoverCred.id,
            via: '${unreachableJump.id}:ssh',
          ),
          SshNode(
            id: '$failoverTargetId:ssh-2',
            ownerServerId: failoverTargetId,
            host: 'localhost',
            port: sshd.port,
            credentialId: failoverCred.id,
            via: '${healthyJump.id}:ssh',
          ),
        ],
      );

      final before = socks5NoAuth.connectionsHandled;
      final out = await runCommandVia(
        spi: failoverTarget,
        command: 'echo failover-ok',
      );
      expect(out, 'failover-ok');
      expect(socks5NoAuth.connectionsHandled, before + 1);
    });

    test('a dial does not retry alterUrl on HTTP 401/403/407 proxy denials, but retries on HTTP 502', () async {
      for (final status in const ['401', '403', '407']) {
        var attempts = 0;
        final denyServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final sub = denyServer.listen((client) async {
          attempts++;
          try {
            final head = SocketHead(client);
            await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
            client.add(utf8.encode('HTTP/1.1 $status\r\n\r\n'));
            await client.flush();
            await head.cancel();
          } catch (_) {
          } finally {
            client.destroy();
          }
        });
        try {
          final denyProxy = SshProxy(
            id: 'p-deny-$status',
            name: 'deny-$status',
            type: SshProxyType.http,
            host: '127.0.0.1',
            port: denyServer.port,
          );
          _putProxy(denyProxy);
          final spi = seedSshServer(
            id: 's-deny-$status',
            name: 'deny-srv-$status',
            host: '127.0.0.1',
            port: sshd.port,
            user: sshd.user,
            keyId: 'k1',
            via: denyProxy.id,
            alterHost: 'localhost',
            alterPort: sshd.port,
            alterUser: sshd.user,
            dialMode: DialMode.sequential,
          );
          await expectLater(
            RouteDialService.dialSsh(spi),
            throwsA(isA<SSHErr>()),
          );
          expect(attempts, 1, reason: 'HTTP $status must not retry alterUrl');
        } finally {
          await sub.cancel();
          await denyServer.close();
        }
      }

      // SOCKS5 ruleset denial (0x02) must not retry alterUrl.
      var s5Attempts = 0;
      final rulesetServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final rulesetSub = rulesetServer.listen((client) async {
        s5Attempts++;
        final head = SocketHead(client);
        try {
          final greeting = await head.take(2);
          if (greeting[0] == 0x05) {
            await head.take(greeting[1]);
            client.add(const [0x05, 0x00]);
            await client.flush();
            final req = await head.take(4);
            if (req[3] == 0x01) {
              await head.take(6);
            } else if (req[3] == 0x03) {
              final len = (await head.take(1))[0];
              await head.take(len + 2);
            } else if (req[3] == 0x04) {
              await head.take(18);
            }
            // Reply 0x02: connection not allowed by ruleset.
            client.add(const [0x05, 0x02, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
            await client.flush();
          }
          await head.cancel();
        } catch (_) {
        } finally {
          client.destroy();
        }
      });
      try {
        final rulesetProxy = SshProxy(
          id: 'p-s5-ruleset',
          name: 's5-ruleset',
          type: SshProxyType.socks5,
          host: '127.0.0.1',
          port: rulesetServer.port,
        );
        _putProxy(rulesetProxy);
        final spi = seedSshServer(
          id: 's-s5-ruleset',
          name: 's5-ruleset-srv',
          host: '127.0.0.1',
          port: sshd.port,
          user: sshd.user,
          keyId: 'k1',
          via: rulesetProxy.id,
          alterHost: 'localhost',
          alterPort: sshd.port,
          alterUser: sshd.user,
          dialMode: DialMode.sequential,
        );
        await expectLater(
          RouteDialService.dialSsh(spi),
          throwsA(
            isA<SSHErr>().having(
              (e) => e.message,
              'message',
              contains('connection not allowed by ruleset'),
            ),
          ),
        );
        expect(s5Attempts, 1, reason: 'SOCKS5 ruleset denial must not retry alterUrl');
      } finally {
        await rulesetSub.cancel();
        await rulesetServer.close();
      }

      // HTTP 502 on the primary target retries alterUrl through the proxy.
      final unusedProbe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = unusedProbe.port;
      await unusedProbe.close();

      final httpProxy = SshProxy(
        id: 'p-http-502-retry',
        name: 'http-502-retry',
        type: SshProxyType.http,
        host: '127.0.0.1',
        port: httpNoAuth.port,
      );
      _putProxy(httpProxy);
      final retrySpi = seedSshServer(
        id: 's-http-502-retry',
        name: 'http-502-retry',
        host: '127.0.0.1',
        port: closedPort,
        user: sshd.user,
        keyId: 'k1',
        via: httpProxy.id,
        alterHost: '127.0.0.1',
        alterPort: sshd.port,
        alterUser: sshd.user,
        dialMode: DialMode.sequential,
      );
      final before = httpNoAuth.connectionsHandled;
      final out = await runCommandVia(
        spi: retrySpi,
        command: 'echo alter-url-ok',
      );
      expect(out, 'alter-url-ok');
      expect(httpNoAuth.connectionsHandled, before + 2);
    });
  });
}
