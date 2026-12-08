import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/tailcat_ffi.dart';
import 'package:server_box/core/ssh/tailcat_socket.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';

void main() {
  group('TailcatAddress validation', () {
    test('accepts plausible tc-prefixed base64url addresses', () {
      expect(TailcatAddress.isPlausible('tcAQIDBAUGBwgJCgsMDQ4PEA'), isTrue);
      expect(
        TailcatAddress.isPlausible('  tcAQIDBAUGBwgJCgsMDQ4PEA  '),
        isTrue,
      );
    });

    test('rejects empty, wrong-prefix, too-short, or non-base64url inputs', () {
      expect(TailcatAddress.isPlausible(''), isFalse);
      expect(TailcatAddress.isPlausible('tcshort'), isFalse);
      expect(TailcatAddress.isPlausible('10.0.0.1'), isFalse);
      expect(TailcatAddress.isPlausible('tc!!!not-base64-url!!!'), isFalse);
      expect(TailcatAddress.isPlausible('tcAQIDBAUGBwgJCgsMDQ4PEA=='), isFalse);
    });

    test('validates optional DERP map URLs', () {
      expect(TailcatAddress.isValidDerpMapUrl(''), isTrue);
      expect(
        TailcatAddress.isValidDerpMapUrl('https://tailcat.dev/derpmap.json'),
        isTrue,
      );
      expect(
        TailcatAddress.isValidDerpMapUrl('http://127.0.0.1:8080/derp.json'),
        isTrue,
      );
      expect(TailcatAddress.isValidDerpMapUrl('ftp://example.com/a'), isFalse);
      expect(TailcatAddress.isValidDerpMapUrl('not a url'), isFalse);
    });

    test('extractFromQr accepts bare tokens and tailcat:// URIs', () {
      const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
      expect(TailcatAddress.extractFromQr(addr), addr);
      expect(TailcatAddress.extractFromQr('  \n$addr\t '), addr);
      expect(TailcatAddress.extractFromQr('tailcat://$addr'), addr);
      expect(TailcatAddress.extractFromQr('TAILCAT://$addr/'), addr);
      expect(TailcatAddress.extractFromQr(''), isNull);
      expect(TailcatAddress.extractFromQr('   '), isNull);
      expect(TailcatAddress.extractFromQr('tailcat://not-valid'), isNull);
      expect(TailcatAddress.extractFromQr('https://example.com/$addr'), isNull);
    });
  });

  group('SshCredential & Spi Tailcat rules', () {
    const validAddr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';

    test('Tailcat conflicts with jump, proxy, and ProxyCommand', () {
      const withJump = Spi(
        id: 's1',
        name: 'tc-jump',
        ssh: SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          tailcatAddress: validAddr,
          jumpIds: ['j1'],
        ),
      );
      expect(withJump.validate(), SpiValidationError.tailcatConflict);

      const withProxy = Spi(
        id: 's2',
        name: 'tc-proxy',
        ssh: SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          tailcatAddress: validAddr,
          proxyId: 'p1',
        ),
      );
      expect(withProxy.validate(), SpiValidationError.tailcatConflict);

      const withCmd = Spi(
        id: 's3',
        name: 'tc-cmd',
        ssh: SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          tailcatAddress: validAddr,
          proxyCommand: 'nc %h %p',
        ),
      );
      expect(withCmd.validate(), SpiValidationError.tailcatConflict);

      const clean = Spi(
        id: 's4',
        name: 'tc-ok',
        ssh: SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          port: 2222,
          user: 'alice',
          tailcatAddress: validAddr,
        ),
      );
      expect(clean.validate(), isNull);
      expect(clean.displayAddr, 'alice@tailcat:2222');
      expect(clean.displayAddr, isNot(contains(validAddr)));
      expect(clean.ssh!.canUseMosh, isFalse);
    });

    test('changing tailcatAddress or derpMapUrl forces reconnect', () {
      const a = SshCredential(
        ip: SshCredential.tailcatPlaceholderHost,
        tailcatAddress: validAddr,
      );
      final b = a.copyWith(tailcatAddress: () => 'tcBBBBBBBBBBBBBBBBBBBBBB');
      final c = a.copyWith(
        tailcatDerpMapUrl: () => 'https://relay.example.com/map.json',
      );
      expect(a.isSameAs(b), isFalse);
      expect(a.isSameAs(c), isFalse);
      expect(a == b, isFalse);
      expect(a.hashCode == b.hashCode, isFalse);
    });
  });

  group('TailcatSocket error handling & redaction', () {
    const fakeSecret = 'tcAQIDBAUGBwgJCgsMDQ4PEA';

    test('rejects bad format, bad port, bad DERP URL without leaking address', () async {
      await expectLater(
        TailcatSocket.connect(address: 'not-a-tc-addr', port: 22),
        throwsA(
          isA<SSHErr>()
              .having((e) => e.type, 'type', SSHErrType.connect)
              .having((e) => e.retryable, 'retryable', isFalse)
              .having((e) => e.message, 'message', isNot(contains('not-a-tc-addr'))),
        ),
      );

      await expectLater(
        TailcatSocket.connect(address: fakeSecret, port: 0),
        throwsA(
          isA<SSHErr>()
              .having((e) => e.retryable, 'retryable', isFalse)
              .having((e) => e.message, 'message', isNot(contains(fakeSecret))),
        ),
      );

      await expectLater(
        TailcatSocket.connect(
          address: fakeSecret,
          port: 22,
          derpMapUrl: 'ftp://invalid.example.com',
        ),
        throwsA(
          isA<SSHErr>()
              .having((e) => e.retryable, 'retryable', isFalse)
              .having((e) => e.message, 'message', isNot(contains(fakeSecret))),
        ),
      );
    });

    test('surfaces clean error when libtailcat cannot be loaded', () async {
      await expectLater(
        TailcatSocket.connect(
          address: fakeSecret,
          port: 22,
          libraryPath: '/nonexistent/path/libtailcat_missing.dylib',
        ),
        throwsA(
          isA<SSHErr>()
              .having((e) => e.type, 'type', SSHErrType.connect)
              .having((e) => e.retryable, 'retryable', isFalse)
              .having((e) => e.message, 'message', contains('Failed to load libtailcat'))
              .having((e) => e.message, 'message', isNot(contains(fakeSecret))),
        ),
      );
    });

    test(
      'TailcatLibrary.open wraps missing symbols as TailcatUnavailableException',
      () {
        const systemLib = '/usr/lib/libSystem.B.dylib';
        if (!Platform.isMacOS || !File(systemLib).existsSync()) {
          return;
        }
        addTearDown(TailcatLibrary.resetCacheForTesting);
        TailcatLibrary.resetCacheForTesting();

        expect(
          () => TailcatLibrary.open(libraryPath: systemLib),
          throwsA(isA<TailcatUnavailableException>()),
        );
        expect(TailcatLibrary.isAvailable(libraryPath: systemLib), isFalse);
      },
    );
  });

  group('TailcatSocket sink, flush, close, destroy lifecycle', () {
    test('sink.add followed immediately by close() delivers bytes before close_write once', () async {
      final events = <String>[];
      final incoming = StreamController<Uint8List>();
      addTearDown(incoming.close);

      final socket = TailcatSocket.forTesting(
        incoming: incoming.stream,
        onWrite: (bytes) async {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          events.add('write:${utf8.decode(bytes)}');
          return null;
        },
        onCloseWrite: () async {
          events.add('close_write');
          return null;
        },
        onCloseHandles: (drain) async {
          events.add('close_handles:$drain');
        },
      );

      socket.sink.add(utf8.encode('hello'));
      await socket.close();
      await socket.done;

      expect(events, [
        'write:hello',
        'close_write',
        'close_handles:true',
      ]);
    });

    test('sink.close() followed by socket.close() sends close_write only once', () async {
      var closeWriteCalls = 0;
      final incoming = StreamController<Uint8List>();
      addTearDown(incoming.close);

      final socket = TailcatSocket.forTesting(
        incoming: incoming.stream,
        onCloseWrite: () async {
          closeWriteCalls++;
          return null;
        },
        onCloseHandles: (_) async {},
      );

      await socket.sink.close();
      await socket.close();
      await socket.done;

      expect(closeWriteCalls, 1);
    });

    test('flush() waits until synchronously queued write finishes', () async {
      final writeGate = Completer<String?>();
      final incoming = StreamController<Uint8List>();
      addTearDown(incoming.close);

      final socket = TailcatSocket.forTesting(
        incoming: incoming.stream,
        onWrite: (_) => writeGate.future,
        onCloseHandles: (_) async {},
      );

      socket.sink.add([1, 2, 3]);
      var flushed = false;
      final flushFuture = socket.flush().then((_) => flushed = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(flushed, isFalse);

      writeGate.complete(null);
      await flushFuture;
      expect(flushed, isTrue);

      await socket.close();
    });

    test('destroy() during hung close() retires handles immediately with drain: false', () async {
      final drainGate = Completer<void>();
      final calls = <bool>[];
      final incoming = StreamController<Uint8List>();
      addTearDown(incoming.close);

      final socket = TailcatSocket.forTesting(
        incoming: incoming.stream,
        onCloseHandles: (drain) async {
          calls.add(drain);
          if (drain) {
            await drainGate.future;
          }
        },
      );

      final closeFuture = socket.close();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, [true]);

      socket.destroy();
      await closeFuture.timeout(const Duration(seconds: 2));
      await socket.done.timeout(const Duration(seconds: 2));

      expect(calls, [true, false]);
      if (!drainGate.isCompleted) drainGate.complete();
    });

    test('unexpected writer exit rejects flush(), emits error on stream, and finishes done', () async {
      final writeGate = Completer<String?>();
      final writerExit = Completer<void>();
      final incoming = StreamController<Uint8List>();
      addTearDown(incoming.close);

      final socket = TailcatSocket.forTesting(
        incoming: incoming.stream,
        onWrite: (_) => writeGate.future,
        onCloseHandles: (_) async {},
        writerExit: writerExit.future,
      );

      final streamErrors = <Object>[];
      final sub = socket.stream.listen((_) {}, onError: streamErrors.add);
      addTearDown(sub.cancel);

      socket.sink.add([9, 8, 7]);
      final flushFuture = socket.flush();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      writerExit.complete();

      await expectLater(flushFuture, throwsA(isA<SSHErr>()));
      await socket.done.timeout(const Duration(seconds: 2));
      expect(streamErrors, hasLength(1));
      expect(streamErrors.single, isA<SSHErr>());
      if (!writeGate.isCompleted) writeGate.complete(null);
    });
  });

  group('BackupV2.withoutSecrets Tailcat redaction', () {
    test('strips tailcatAddress from both Spi instances and raw JSON maps', () {
      const secretAddr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
      const derpUrl = 'https://derp.example.com/derpmap.json';
      const inMemSpi = Spi(
        id: 'tc-obj',
        name: 'tc-in-memory',
        ssh: SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          port: 2222,
          user: 'ops',
          tailcatAddress: secretAddr,
          tailcatDerpMapUrl: derpUrl,
        ),
      );
      final rawSpiMap = <String, Object?>{
        'id': 'tc-map',
        'name': 'tc-raw-map',
        'ssh': <String, Object?>{
          'ip': SshCredential.tailcatPlaceholderHost,
          'port': 22,
          'user': 'root',
          'tailcatAddress': secretAddr,
          'tailcatDerpMapUrl': derpUrl,
        },
      };
      final bak = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {'tc-obj': inMemSpi, 'tc-map': rawSpiMap},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
      );

      final stripped = bak.withoutSecrets();
      final strippedJson = stripped.toJsonString();
      expect(strippedJson, isNot(contains(secretAddr)));

      final decoded = BackupV2.fromJsonString(strippedJson);
      final objMap = decoded.spis['tc-obj'] as Map<String, dynamic>;
      final objSsh = objMap['ssh'] as Map<String, dynamic>;
      expect(objSsh['tailcatAddress'], isNull);
      expect(objSsh['tailcatDerpMapUrl'], derpUrl);
      expect(objSsh['port'], 2222);

      final rawMap = decoded.spis['tc-map'] as Map<String, dynamic>;
      final rawSsh = rawMap['ssh'] as Map<String, dynamic>;
      expect(rawSsh['tailcatAddress'], isNull);
      expect(rawSsh['tailcatDerpMapUrl'], derpUrl);
      expect(rawSsh['user'], 'root');
    });
  });

  // Real end-to-end integration tests against compiled libtailcat + local DERP
  // fixture. Activated when SERVERBOX_TAILCAT_LIB and TAILCAT_TEST_REGION are set.
  final libPath = Platform.environment[TailcatLibrary.envLibPath];
  final regionJson = Platform.environment['TAILCAT_TEST_REGION'];
  final hasLiveFixture =
      libPath != null &&
      libPath.isNotEmpty &&
      regionJson != null &&
      regionJson.isNotEmpty;

  group(
    'TailcatSocket live libtailcat integration',
    () {
      late TailcatLibrary lib;
      late Map<String, dynamic> region;
      late HttpServer derpMapServer;
      late String derpMapUrl;

      setUp(() async {
        lib = TailcatLibrary.open(libraryPath: libPath);
        expect(lib.abiVersion(), TailcatLibrary.supportedAbiVersion);
        region = json.decode(regionJson!) as Map<String, dynamic>;
        final regionId = '${region['RegionID'] ?? 1}';
        final derpMapBody = json.encode({
          'Regions': {regionId: region},
        });
        derpMapServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        derpMapServer.listen((req) {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(derpMapBody);
          unawaited(req.response.close());
        });
        derpMapUrl = 'http://127.0.0.1:${derpMapServer.port}/derpmap.json';
      });

      tearDown(() async {
        await derpMapServer.close(force: true);
      });

      test('streams bytes bidirectionally and redacts secret address', () async {
        final serverHandle = lib.serverNew({'region': region});
        final listenerHandle = await _listenTcpInIsolate(
          libPath!,
          serverHandle,
          2222,
        );
        try {
          final info = lib.info(serverHandle);
          final address = info['address'] as String;
          expect(TailcatAddress.isPlausible(address), isTrue);

          final parsed = lib.parseAddress(address);
          expect(parsed['public_key'], isA<String>());
          expect(parsed.containsKey('preshared_key'), isFalse);

          // Accept one connection and echo everything back in a worker isolate.
          final serverEchoDone = _echoOneInIsolate(libPath, listenerHandle);

          final socket = await TailcatSocket.connect(
            address: address,
            port: 2222,
            derpMapUrl: derpMapUrl,
            timeout: const Duration(seconds: 15),
            libraryPath: libPath,
          );
          expect(socket.toString(), 'TailcatSocket(port: 2222)');
          expect(socket.toString(), isNot(contains(address)));

          final received = BytesBuilder();
          final doneReading = Completer<void>();
          socket.stream.listen(
            received.add,
            onDone: () {
              if (!doneReading.isCompleted) doneReading.complete();
            },
            onError: (Object e) {
              if (!doneReading.isCompleted) doneReading.completeError(e);
            },
          );

          final payload = utf8.encode('SSH-2.0-ServerBoxTailcatTest\r\n');
          socket.sink.add(payload);
          await socket.flush();
          await socket.sink.close();

          await doneReading.future.timeout(const Duration(seconds: 15));
          await serverEchoDone.timeout(const Duration(seconds: 15));
          expect(received.toBytes(), equals(payload));

          await socket.close();
          await socket.done.timeout(const Duration(seconds: 5));
        } finally {
          await _closeHandlesInIsolate(libPath, listenerHandle, serverHandle);
        }
      });

      test('probeHostKey dials through TailcatSocket and verifies SSH host key', () async {
        // Optional end-to-end check when a local OpenSSH/Go SSH fixture target
        // port is provided by the harness via TAILCAT_TEST_SSH_PORT.
        final sshPortStr = Platform.environment['TAILCAT_TEST_SSH_PORT'];
        if (sshPortStr == null || sshPortStr.isEmpty) return;
        final sshPort = int.parse(sshPortStr);

        final serverHandle = lib.serverNew({'region': region});
        final listenerHandle = await _listenTcpInIsolate(
          libPath!,
          serverHandle,
          2223,
        );
        try {
          final address = lib.info(serverHandle)['address'] as String;

          // Proxy one accepted Tailcat connection to local 127.0.0.1:sshPort.
          final bridgeFuture = _bridgeOneTailcatConnToTcp(
            libPath: libPath,
            listenerHandle: listenerHandle,
            targetPort: sshPort,
          );

          final cred = SshCredential(
            ip: SshCredential.tailcatPlaceholderHost,
            port: 2223,
            user: 'test',
            tailcatAddress: address,
            tailcatDerpMapUrl: derpMapUrl,
          );
          final hostKey = await probeHostKey(
            cred,
            timeout: const Duration(seconds: 15),
          );
          expect(hostKey, isNotNull);
          expect(hostKey!.fingerprint, startsWith('SHA256:'));
          await bridgeFuture.timeout(const Duration(seconds: 15));

          // Now run a full genClient() SSH handshake + HostKeyVerifier over Tailcat.
          final bridgeFuture2 = _bridgeOneTailcatConnToTcp(
            libPath: libPath,
            listenerHandle: listenerHandle,
            targetPort: sshPort,
          );
          final accepted = <String, String>{};
          final spi = Spi(
            id: 'srv-tc-e2e',
            name: 'tailcat-e2e',
            ssh: cred,
          );
          final client = await genClient(
            spi,
            timeout: const Duration(seconds: 15),
            knownHostFingerprints: <String, String>{},
            hostCertAuthorities: const [],
            onHostKeyPrompt: (info) async => true,
            onHostKeyAccepted: (key, fp) => accepted[key] = fp,
          );
          try {
            await client.authenticated.timeout(const Duration(seconds: 15));
            expect(accepted.values, contains(hostKey.fingerprint));
          } finally {
            client.close();
            await client.done.timeout(
              const Duration(seconds: 5),
              onTimeout: () {},
            );
          }
          await bridgeFuture2.timeout(const Duration(seconds: 15));
        } finally {
          await _closeHandlesInIsolate(libPath, listenerHandle, serverHandle);
        }
      });
    },
    skip: !hasLiveFixture
        ? 'Set SERVERBOX_TAILCAT_LIB and TAILCAT_TEST_REGION to run live libtailcat E2E tests'
        : false,
  );
}

Future<int> _listenTcpInIsolate(String libPath, int serverHandle, int port) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libPath);
    return isoLib.serverListenTcp(serverHandle, port);
  });
}

Future<void> _echoOneInIsolate(String libPath, int listenerHandle) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libPath);
    final tok = isoLib.tokenNew(timeout: const Duration(seconds: 15));
    final buf = isoLib.allocateBuffer(4096);
    var conn = 0;
    try {
      conn = isoLib.listenerAccept(listenerHandle, token: tok);
      while (true) {
        final r = isoLib.connRead(
          connection: conn,
          nativeBuffer: buf,
          capacity: 4096,
          token: tok,
        );
        if (r.bytes.isNotEmpty) {
          isoLib.connWriteAll(connection: conn, data: r.bytes, token: tok);
        }
        if (r.status == TailcatStatus.eof) {
          isoLib.connCloseWrite(conn, token: tok);
          return;
        }
        if (r.status != TailcatStatus.ok) {
          throw StateError('server read status ${r.status}: ${r.error}');
        }
      }
    } finally {
      isoLib.freeBuffer(buf);
      if (conn != 0) isoLib.closeHandle(conn);
      isoLib.closeHandle(tok);
    }
  });
}

Future<void> _closeHandlesInIsolate(
  String libPath,
  int listenerHandle,
  int serverHandle,
) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libPath);
    isoLib.closeHandle(listenerHandle);
    isoLib.closeHandle(serverHandle);
  });
}

Future<int> _acceptOneInIsolate(String libPath, int listenerHandle) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libPath);
    final tok = isoLib.tokenNew(timeout: const Duration(seconds: 15));
    try {
      return isoLib.listenerAccept(listenerHandle, token: tok);
    } finally {
      isoLib.closeHandle(tok);
    }
  });
}

Future<void> _closeOneHandleInIsolate(String libPath, int handle) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libPath);
    isoLib.closeHandle(handle);
  });
}

Future<void> _bridgeOneTailcatConnToTcp({
  required String libPath,
  required int listenerHandle,
  required int targetPort,
}) async {
  final connHandle = await _acceptOneInIsolate(libPath, listenerHandle);
  final tcp = await Socket.connect(InternetAddress.loopbackIPv4, targetPort);
  final readerPort = ReceivePort();
  await Isolate.spawn(_pumpTailcatToPort, (connHandle, libPath, readerPort.sendPort));
  final sub = readerPort.listen((msg) {
    if (msg is TransferableTypedData) {
      tcp.add(msg.materialize().asUint8List());
    } else {
      unawaited(tcp.close());
    }
  });
  final tcpDone = Completer<void>();
  tcp.listen(
    (data) {
      final lib = TailcatLibrary.open(libraryPath: libPath);
      try {
        lib.connWriteAll(connection: connHandle, data: Uint8List.fromList(data));
      } catch (_) {}
    },
    onDone: () {
      if (!tcpDone.isCompleted) tcpDone.complete();
    },
    onError: (_) {
      if (!tcpDone.isCompleted) tcpDone.complete();
    },
  );
  await tcpDone.future;
  await sub.cancel();
  readerPort.close();
  tcp.destroy();
  await _closeOneHandleInIsolate(libPath, connHandle);
}

void _pumpTailcatToPort((int, String, SendPort) args) {
  final (conn, libPath, out) = args;
  final lib = TailcatLibrary.open(libraryPath: libPath);
  final buf = lib.allocateBuffer(16384);
  try {
    while (true) {
      final r = lib.connRead(connection: conn, nativeBuffer: buf, capacity: 16384);
      if (r.bytes.isNotEmpty) {
        out.send(TransferableTypedData.fromList([r.bytes]));
      }
      if (r.status != TailcatStatus.ok) {
        out.send(null);
        return;
      }
    }
  } finally {
    lib.freeBuffer(buf);
  }
}
