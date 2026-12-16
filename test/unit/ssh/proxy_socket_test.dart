import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/proxy_socket.dart';
import 'package:server_box/core/ssh/socks5.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart' show ProxyType;
import 'package:server_box/data/model/server/ssh_proxy.dart';

Future<Uint8List> _readExact(StreamIterator<Uint8List> it, List<int> buf, int n) async {
  while (buf.length < n) {
    if (!await it.moveNext()) {
      throw StateError('Unexpected EOF while waiting for $n bytes');
    }
    buf.addAll(it.current);
  }
  final out = Uint8List.fromList(buf.sublist(0, n));
  buf.removeRange(0, n);
  return out;
}

Future<String> _readBanner(Stream<Uint8List> stream, String expected) async {
  final targetLen = utf8.encode(expected).length;
  final it = StreamIterator(stream);
  final buf = <int>[];
  try {
    final bytes = await _readExact(it, buf, targetLen).timeout(
      const Duration(seconds: 5),
    );
    return utf8.decode(bytes);
  } finally {
    await it.cancel();
  }
}

void main() {
  group('SshProxy.tryParseUri', () {
    test('parses socks5, socks5h and http URIs with optional credentials and IPv6', () {
      final s5 = SshProxy.tryParseUri('socks5://alice:s%3Acret@proxy.example.com:1081');
      expect(s5, isNotNull);
      expect(s5!.type, SshProxyType.socks5);
      expect(s5.host, 'proxy.example.com');
      expect(s5.port, 1081);
      expect(s5.user, 'alice');
      expect(s5.pwd, 's:cret');

      final s5h = SshProxy.tryParseUri('socks5h://[::1]');
      expect(s5h, isNotNull);
      expect(s5h!.type, SshProxyType.socks5);
      expect(s5h.host, '::1');
      expect(s5h.port, 1080);
      expect(s5h.user, isNull);
      expect(s5h.pwd, isNull);

      final scopedS5 = SshProxy.tryParseUri('socks5://[fe80::1%25En0]:1080');
      expect(scopedS5, isNotNull);
      expect(scopedS5!.type, SshProxyType.socks5);
      expect(scopedS5.host, 'fe80::1%En0');
      expect(scopedS5.port, 1080);

      final scopedPct = SshProxy.tryParseUri('socks5://[fe80::1%25Vlan%41]:1080');
      expect(scopedPct, isNotNull);
      expect(scopedPct!.host, 'fe80::1%VlanA');

      final scopedHttp = SshProxy.tryParseUri('http://[fe80::1%25eth0]');
      expect(scopedHttp, isNotNull);
      expect(scopedHttp!.type, SshProxyType.http);
      expect(scopedHttp.host, 'fe80::1%eth0');
      expect(scopedHttp.port, 8080);

      final unscopedUpper = SshProxy.tryParseUri('socks5://[2001:DB8::1]:1080');
      expect(unscopedUpper, isNotNull);
      expect(unscopedUpper!.host, '2001:db8::1');

      expect(SshProxy.tryParseUri('socks5://[fe80::1%25]:1080'), isNull);
      expect(SshProxy.tryParseUri('socks5://[fe80::1%25En0%20]:1080'), isNull);
      expect(SshProxy.tryParseUri('socks5://[fe80::1%25En0%0D%0A]:1080'), isNull);

      final http = SshProxy.tryParseUri('http://10.0.0.2');
      expect(http, isNotNull);
      expect(http!.type, SshProxyType.http);
      expect(http.host, '10.0.0.2');
      expect(http.port, 8080);

      expect(SshProxy.tryParseUri('ftp://10.0.0.2:21'), isNull);
      expect(SshProxy.tryParseUri('127.0.0.1:1080'), isNull);
      expect(
        SshProxy.tryParseUri('socks5://alice:100%@127.0.0.1:1080')?.pwd,
        '100%',
      );
      expect(
        SshProxy.tryParseUri('socks5://alice:%ZZ@127.0.0.1:1080')?.pwd,
        '%ZZ',
      );
      expect(SshProxy.tryParseUri('socks5://127.0.0.1:70000'), isNull);

      expect(SshProxy.isValidHost('127.0.0.1'), isTrue);
      expect(SshProxy.isValidHost('::1'), isTrue);
      expect(SshProxy.isValidHost('[2001:db8::1]'), isTrue);
      expect(SshProxy.isValidHost('proxy.example.com'), isTrue);
      expect(SshProxy.isValidHost('foo:8080'), isFalse);
      expect(SshProxy.isValidHost('[::1]:80'), isFalse);
      expect(SshProxy.isValidHost('host/path'), isFalse);
      expect(SshProxy.isValidHost('host\r\nX: 1'), isFalse);
    });
  });

  group('SocketHead.takeUntil', () {
    test('matches delimiter split across chunks without consuming trailing bytes', () async {
      final controller = StreamController<List<int>>();
      final head = SocketHead(controller.stream);

      final future = head.takeUntil(const [0x0D, 0x0A, 0x0D, 0x0A], maxBytes: 1024);
      controller.add(utf8.encode('HTTP/1.1 200 OK\r\n'));
      controller.add(utf8.encode('X-Test: 1\r'));
      controller.add(utf8.encode('\n\r\nSSH-2.0-OpenSSH_9.9\r\n'));
      unawaited(controller.close());

      final header = await future;
      expect(utf8.decode(header), 'HTTP/1.1 200 OK\r\nX-Test: 1\r\n\r\n');

      final remaining = await head.rest().expand((e) => e).toList();
      expect(utf8.decode(remaining), 'SSH-2.0-OpenSSH_9.9\r\n');
    });

    test('fails when maxBytes is exceeded without finding delimiter', () async {
      final controller = StreamController<List<int>>();
      final head = SocketHead(controller.stream);

      final future = head.takeUntil(const [0x0D, 0x0A], maxBytes: 8);
      controller.add(utf8.encode('1234567890'));
      await expectLater(future, throwsA(isA<FormatException>()));
      await head.cancel();
      await controller.close();
    });
  });

  group('ProxySocket SOCKS5', () {
    test('completes no-auth domain CONNECT and preserves trailing SSH banner', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final received = Completer<({int atyp, String host, int port, String payload})>();
      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final it = StreamIterator(client);
        final buf = <int>[];
        try {
          final greeting = await _readExact(it, buf, 3);
          expect(greeting, [0x05, 0x01, 0x00]);
          client.add(const [0x05, 0x00]);
          await client.flush();

          final reqHead = await _readExact(it, buf, 4);
          expect(reqHead.sublist(0, 3), [0x05, 0x01, 0x00]);
          final atyp = reqHead[3];
          expect(atyp, 0x03);
          final len = (await _readExact(it, buf, 1))[0];
          final hostBytes = await _readExact(it, buf, len);
          final portBytes = await _readExact(it, buf, 2);
          final port = (portBytes[0] << 8) | portBytes[1];

          // Reply with domain BND.ADDR and immediately append SSH banner bytes
          // in the same write to verify exact framing.
          final bndDomain = utf8.encode('gw.local');
          client.add([
            0x05,
            0x00,
            0x00,
            0x03,
            bndDomain.length,
            ...bndDomain,
            0x00,
            0x16,
            ...utf8.encode('SSH-2.0-OpenSSH_9.9\r\n'),
          ]);
          await client.flush();

          final clientMsg = await _readExact(it, buf, 5);
          received.complete((
            atyp: atyp,
            host: utf8.decode(hostBytes),
            port: port,
            payload: utf8.decode(clientMsg),
          ));
        } finally {
          await it.cancel();
          client.destroy();
        }
      }());

      final sock = await _connect(
        proxy: SshProxy(
          id: 'p1',
          name: 's5',
          type: SshProxyType.socks5,
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
        ),
        host: 'internal.example.test',
        port: 2222,
        timeout: const Duration(seconds: 5),
      );
      addTearDown(sock.destroy);

      final banner = await _readBanner(sock.stream, 'SSH-2.0-OpenSSH_9.9\r\n');
      expect(banner, 'SSH-2.0-OpenSSH_9.9\r\n');

      sock.sink.add(utf8.encode('hello'));
      await sock.flush();

      final r = await received.future;
      expect(r.atyp, 0x03);
      expect(r.host, 'internal.example.test');
      expect(r.port, 2222);
      expect(r.payload, 'hello');
    });

    test('completes RFC 1929 username/password auth and IPv6 target CONNECT', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final it = StreamIterator(client);
        final buf = <int>[];
        try {
          final greeting = await _readExact(it, buf, 4);
          expect(greeting, [0x05, 0x02, 0x00, 0x02]);
          client.add(const [0x05, 0x02]);
          await client.flush();

          final authVer = (await _readExact(it, buf, 1))[0];
          expect(authVer, 0x01);
          final uLen = (await _readExact(it, buf, 1))[0];
          final user = utf8.decode(await _readExact(it, buf, uLen));
          final pLen = (await _readExact(it, buf, 1))[0];
          final pwd = utf8.decode(await _readExact(it, buf, pLen));
          expect(user, 'bob');
          expect(pwd, 's3cr3t');

          client.add(const [0x01, 0x00]);
          await client.flush();

          final reqHead = await _readExact(it, buf, 4);
          expect(reqHead, [0x05, 0x01, 0x00, 0x04]);
          final ip6 = await _readExact(it, buf, 16);
          expect(ip6, InternetAddress('2001:db8::1').rawAddress);
          final portBytes = await _readExact(it, buf, 2);
          expect((portBytes[0] << 8) | portBytes[1], 22);

          // IPv6 BND.ADDR reply + banner
          client.add([
            0x05,
            0x00,
            0x00,
            0x04,
            ...List<int>.filled(16, 0),
            0x00,
            0x00,
            ...utf8.encode('BANNER'),
          ]);
          await client.flush();
        } finally {
          await it.cancel();
          client.destroy();
        }
      }());

      final sock = await _connect(
        proxy: SshProxy(
          id: 'p1',
          name: 's5-auth',
          type: SshProxyType.socks5,
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          user: 'bob',
          pwd: 's3cr3t',
        ),
        host: '[2001:db8::1]',
        port: 22,
      );
      addTearDown(sock.destroy);

      final data = await _readBanner(sock.stream, 'BANNER');
      expect(data, 'BANNER');
    });

    test('rejects failed RFC 1929 auth with SSHErrType.auth', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final it = StreamIterator(client);
        final buf = <int>[];
        try {
          await _readExact(it, buf, 4);
          client.add(const [0x05, 0x02]);
          await client.flush();
          await _readExact(it, buf, 1);
          final uLen = (await _readExact(it, buf, 1))[0];
          await _readExact(it, buf, uLen);
          final pLen = (await _readExact(it, buf, 1))[0];
          await _readExact(it, buf, pLen);
          client.add(const [0x01, 0x01]);
          await client.flush();
        } finally {
          await it.cancel();
          client.destroy();
        }
      }());

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p1',
            name: 's5',
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
            user: 'bob',
            pwd: 'wrong',
          ),
          host: '10.0.0.1',
          port: 22,
        ),
        throwsA(
          isA<ProxyDenialException>(),
        ),
      );
    });

    test('maps SOCKS5 error reply code to descriptive SSHErr', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final it = StreamIterator(client);
        final buf = <int>[];
        try {
          await _readExact(it, buf, 3);
          client.add(const [0x05, 0x00]);
          await client.flush();
          await _readExact(it, buf, 4 + 4 + 2);
          client.add(const [0x05, 0x05, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
          await client.flush();
        } finally {
          await it.cancel();
          client.destroy();
        }
      }());

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p1',
            name: 's5',
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
          ),
          host: '10.0.0.1',
          port: 22,
        ),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message,
            'message',
            contains('connection refused'),
          ),
        ),
      );
    });

    test('rejects 0xFF, unrequested 0x02 auth, and >255 byte credentials', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final replies = [
        const [0x05, 0xFF],
        const [0x05, 0x02],
      ];
      var idx = 0;
      final sub = server.listen((client) async {
        final it = StreamIterator(client);
        final buf = <int>[];
        try {
          await _readExact(it, buf, 3);
          client.add(replies[idx++]);
          await client.flush();
        } on StateError {
          // A dial refused before its greeting: nothing to answer.
        } finally {
          await it.cancel();
          client.destroy();
        }
      });
      addTearDown(sub.cancel);

      final proxy = SshProxy(
        id: 'p1',
        name: 's5',
        host: InternetAddress.loopbackIPv4.address,
        port: server.port,
      );

      await expectLater(
        _connect(proxy: proxy, host: '10.0.0.1', port: 22),
        throwsA(isA<ProxyDenialException>()),
      );
      await expectLater(
        _connect(proxy: proxy, host: '10.0.0.1', port: 22),
        throwsA(isA<SSHErr>().having((e) => e.type, 'type', SSHErrType.connect)),
      );
      await expectLater(
        _connect(
          proxy: proxy.copyWith(user: () => 'a' * 256),
          host: '10.0.0.1',
          port: 22,
        ),
        throwsA(isA<ProxyDenialException>()),
      );
    });
  });

  group('ProxySocket HTTP CONNECT', () {
    test('sends Basic auth, parses 200 response and preserves trailing banner', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final reqCompleter = Completer<String>();
      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final head = SocketHead(client);
        try {
          final raw = await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
          reqCompleter.complete(utf8.decode(raw));
          client.add(
            utf8.encode(
              'HTTP/1.1 200 Connection Established\r\n'
              'Proxy-Agent: test\r\n'
              '\r\n'
              'SSH-2.0-test\r\n',
            ),
          );
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      }());

      final sock = await _connect(
        proxy: SshProxy(
          id: 'p2',
          name: 'corp',
          type: SshProxyType.http,
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
          user: 'alice',
          pwd: 'pw',
        ),
        host: '2001:db8::2',
        port: 2200,
      );
      addTearDown(sock.destroy);

      final req = await reqCompleter.future;
      expect(req, contains('CONNECT [2001:db8::2]:2200 HTTP/1.1\r\n'));
      expect(req, contains('Host: [2001:db8::2]:2200\r\n'));
      expect(
        req,
        contains(
          'Proxy-Authorization: Basic ${base64Encode(utf8.encode('alice:pw'))}\r\n',
        ),
      );

      final banner = await _readBanner(sock.stream, 'SSH-2.0-test\r\n');
      expect(banner, 'SSH-2.0-test\r\n');
    });

    test('maps 407 to SSHErrType.auth and rejects header injection', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final head = SocketHead(client);
        try {
          await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
          client.add(
            utf8.encode('HTTP/1.1 407 Proxy Authentication Required\r\n\r\n'),
          );
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      }());

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p2',
            name: 'corp',
            type: SshProxyType.http,
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
          ),
          host: '10.0.0.1',
          port: 22,
        ),
        throwsA(
          isA<ProxyDenialException>(),
        ),
      );

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p2',
            name: 'corp',
            type: SshProxyType.http,
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
          ),
          host: 'evil\r\nX-Injected: 1',
          port: 22,
        ),
        throwsA(isA<SSHErr>()),
      );

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p2',
            name: 'corp',
            type: SshProxyType.http,
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
            user: 'bad:user',
            pwd: 'pw',
          ),
          host: '10.0.0.1',
          port: 22,
        ),
        throwsA(isA<ProxyDenialException>()),
      );
    });

    test('accepts HTTP/1.0 200 and maps 502 with truncated status line', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      var count = 0;
      final sub = server.listen((client) async {
        final head = SocketHead(client);
        try {
          await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
          if (count++ == 0) {
            client.add(utf8.encode('HTTP/1.0 200 OK\r\n\r\nSSH-2.0-ok\r\n'));
          } else {
            client.add(utf8.encode('HTTP/1.1 502 ${'X' * 300}\r\n\r\n'));
          }
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      });
      addTearDown(sub.cancel);

      final proxy = SshProxy(
        id: 'p-http',
        name: 'http',
        type: SshProxyType.http,
        host: InternetAddress.loopbackIPv4.address,
        port: server.port,
      );

      final sock = await _connect(
        proxy: proxy,
        host: '10.0.0.1',
        port: 22,
      );
      addTearDown(sock.destroy);
      expect(
        await _readBanner(sock.stream, 'SSH-2.0-ok\r\n'),
        'SSH-2.0-ok\r\n',
      );

      await expectLater(
        _connect(proxy: proxy, host: '10.0.0.1', port: 22),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message?.length,
            'message length',
            lessThan(180),
          ),
        ),
      );
    });

    test('enforces overall timeout when proxy stalls', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final sockets = <Socket>[];
      final sub = server.listen(sockets.add);
      addTearDown(() async {
        await sub.cancel();
        for (final s in sockets) {
          s.destroy();
        }
      });

      await expectLater(
        _connect(
          proxy: SshProxy(
            id: 'p3',
            name: 'stall',
            type: SshProxyType.socks5,
            host: InternetAddress.loopbackIPv4.address,
            port: server.port,
          ),
          host: '10.0.0.1',
          port: 22,
          timeout: const Duration(milliseconds: 150),
        ),
        throwsA(isA<TimeoutException>()),
      );
    });

    test('rejects CRLF/header injection in IPv6 zone and strips valid zone in HTTP CONNECT', () async {
      expect(SshProxy.isValidHost('::1%\r\nX-Injected: 1\r\n'), isFalse);
      expect(SshProxy.isValidHost('127.0.0.1%eth0'), isFalse);
      expect(SshProxy.isValidHost('fe80::1%'), isFalse);
      expect(SshProxy.isValidHost('fe80::1%en0'), isTrue);

      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final reqCompleter = Completer<String>();
      unawaited(() async {
        final client = await server.firstKeepingOpen();
        final head = SocketHead(client);
        try {
          final raw = await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
          reqCompleter.complete(utf8.decode(raw));
          client.add(utf8.encode('HTTP/1.1 200 OK\r\n\r\n'));
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      }());

      final sock = await _connect(
        proxy: SshProxy(
          id: 'p4',
          name: 'http',
          type: SshProxyType.http,
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
        ),
        host: 'fe80::1%en0',
        port: 22,
      );
      addTearDown(sock.destroy);

      final req = await reqCompleter.future;
      expect(req, contains('CONNECT [fe80::1]:22 HTTP/1.1\r\n'));
      expect(req, contains('Host: [fe80::1]:22\r\n'));
      expect(req, isNot(contains('%en0')));
    });

    test(
      'SshProxy.tryParseUri preserves explicit ports (including :80 and rejects :0) and malformed UTF-8 credentials',
      () {
        final explicitHttp80 = SshProxy.tryParseUri('http://proxy.example.com:80');
        expect(explicitHttp80, isNotNull);
        expect(explicitHttp80!.port, 80);

        final explicitIpv6Http80 = SshProxy.tryParseUri('http://[::1]:80');
        expect(explicitIpv6Http80, isNotNull);
        expect(explicitIpv6Http80!.port, 80);

        final omittedHttpPort = SshProxy.tryParseUri('http://proxy.example.com');
        expect(omittedHttpPort, isNotNull);
        expect(omittedHttpPort!.port, 8080);

        // Authority scan stops at backslash just like Uri.tryParse.
        final backslashOmitted = SshProxy.tryParseUri(
          r'http://proxy.example.com\path:9999',
        );
        expect(backslashOmitted, isNotNull);
        expect(backslashOmitted!.host, 'proxy.example.com');
        expect(backslashOmitted.port, 8080);

        final backslashExplicit80 = SshProxy.tryParseUri(
          r'http://proxy.example.com:80\path:9999',
        );
        expect(backslashExplicit80, isNotNull);
        expect(backslashExplicit80!.host, 'proxy.example.com');
        expect(backslashExplicit80.port, 80);

        expect(SshProxy.tryParseUri('socks5://proxy.example.com:0'), isNull);
        expect(SshProxy.tryParseUri('http://proxy.example.com:0'), isNull);
        expect(SshProxy.tryParseUri('socks5://[::1]:0'), isNull);
        expect(SshProxy.tryParseUri('http://proxy.example.com:'), isNull);

        // Malformed UTF-8 percent-encoding throws FormatException from decodeComponent.
        expect(SshProxy.tryParseUri('socks5://%FF:pass@proxy.example.com:1080'), isNull);
        expect(SshProxy.tryParseUri('socks5://user:%C3%28@proxy.example.com:1080'), isNull);

        // Valid UTF-8 percent-encoded credentials still parse.
        final validUtf8 = SshProxy.tryParseUri(
          'socks5://%E7%94%A8%E6%88%B7:p%40ss@proxy.example.com:1080',
        );
        expect(validUtf8, isNotNull);
        expect(validUtf8!.user, '用户');
        expect(validUtf8.pwd, 'p@ss');
      },
    );

    test(
      'SOCKS5 rejects partial credentials before dialing while allowing both absent',
      () async {
        expect(SshProxy.isValidSocks5Auth(null, null), isTrue);
        expect(SshProxy.isValidSocks5Auth('', ''), isTrue);
        expect(SshProxy.isValidSocks5Auth('bob', null), isFalse);
        expect(SshProxy.isValidSocks5Auth(null, 'secret'), isFalse);
        expect(SshProxy.isValidSocks5Auth('a' * 256, 'secret'), isFalse);
        expect(SshProxy.isValidSocks5Auth('bob', 'p' * 256), isFalse);
        expect(SshProxy.isValidSocks5Auth('bob', 'secret'), isTrue);

        // Refused before the handshake: the proxy reads nothing.
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);
        final received = <int>[];
        server.listen((c) => c.listen(received.addAll, onError: (_) {}));
        for (final (user, pwd) in [('only-user', null), (null, 'only-pwd')]) {
          await expectLater(
            _connect(
              proxy: SshProxy(
                id: 'p-partial',
                name: 'partial',
                type: SshProxyType.socks5,
                host: InternetAddress.loopbackIPv4.address,
                port: server.port,
                user: user,
                pwd: pwd,
              ),
              host: '10.0.0.1',
              port: 22,
            ),
            throwsA(isA<ProxyDenialException>()),
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(received, isEmpty);
      },
    );

    test(
      'HTTP CONNECT skips 1xx informational responses and preserves trailing SSH bytes',
      () async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);

        var connNum = 0;
        final sub = server.listen((client) async {
          connNum++;
          final n = connNum;
          final head = SocketHead(client);
          try {
            await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
            if (n == 1) {
              // 103 Early Hints followed by final 200 and immediate SSH banner.
              client.add(
                utf8.encode(
                  'HTTP/1.1 103 Early Hints\r\n'
                  'Link: </style.css>; rel=preload\r\n\r\n'
                  'HTTP/1.1 200 Connection Established\r\n\r\n'
                  'SSH-2.0-after-103\r\n',
                ),
              );
            } else if (n == 2) {
              // 103 followed by 407 auth failure.
              client.add(
                utf8.encode(
                  'HTTP/1.1 103 Early Hints\r\n\r\n'
                  'HTTP/1.1 407 Proxy Authentication Required\r\n\r\n',
                ),
              );
            } else if (n == 3) {
              // A single 9 KiB interim header + short final 200 stays within 16 KiB.
              final bigHeader = 'X-Pad: ${'a' * 9000}\r\n';
              client.add(
                utf8.encode(
                  'HTTP/1.1 103 Early Hints\r\n$bigHeader\r\n'
                  'HTTP/1.1 200 OK\r\n\r\n'
                  'SSH-2.0-single-9k\r\n',
                ),
              );
            } else {
              // Two 9 KiB interim headers exceed the shared 16 KiB budget.
              final bigHeader = 'X-Pad: ${'a' * 9000}\r\n';
              client.add(
                utf8.encode(
                  'HTTP/1.1 103 Early Hints\r\n$bigHeader\r\n'
                  'HTTP/1.1 103 Early Hints\r\n$bigHeader\r\n'
                  'HTTP/1.1 200 OK\r\n\r\n',
                ),
              );
            }
            await client.flush();
            await Future<void>.delayed(const Duration(milliseconds: 50));
          } finally {
            await head.cancel();
            client.destroy();
          }
        });
        addTearDown(sub.cancel);

        final proxy = SshProxy(
          id: 'p-1xx',
          name: 'http-1xx',
          type: SshProxyType.http,
          host: InternetAddress.loopbackIPv4.address,
          port: server.port,
        );

        final sock = await _connect(
          proxy: proxy,
          host: '10.0.0.1',
          port: 22,
        );
        addTearDown(sock.destroy);
        expect(
          await _readBanner(sock.stream, 'SSH-2.0-after-103\r\n'),
          'SSH-2.0-after-103\r\n',
        );

        await expectLater(
          _connect(proxy: proxy, host: '10.0.0.1', port: 22),
          throwsA(isA<ProxyDenialException>()),
        );

        final sockSingle9k = await _connect(
          proxy: proxy,
          host: '10.0.0.1',
          port: 22,
        );
        addTearDown(sockSingle9k.destroy);
        expect(
          await _readBanner(sockSingle9k.stream, 'SSH-2.0-single-9k\r\n'),
          'SSH-2.0-single-9k\r\n',
        );

        await expectLater(
          _connect(proxy: proxy, host: '10.0.0.1', port: 22),
          throwsA(
            isA<SSHErr>()
                .having((e) => e.type, 'type', SSHErrType.connect)
                .having(
                  (e) => e.message,
                  'message',
                  contains('response header exceeded'),
                ),
          ),
        );
      },
    );

    test('maps HTTP 401/403 and SOCKS5 ruleset denial (0x02) to SSHErrType.auth', () async {
      final httpServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(httpServer.close);
      final statuses = ['HTTP/1.1 401 Unauthorized', 'HTTP/1.1 403 Forbidden'];
      var httpIdx = 0;
      final httpSub = httpServer.listen((client) async {
        final head = SocketHead(client);
        try {
          await head.takeUntil(const [13, 10, 13, 10], maxBytes: 4096);
          client.add(utf8.encode('${statuses[httpIdx++]}\r\n\r\n'));
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      });
      addTearDown(httpSub.cancel);

      final httpProxy = SshProxy(
        id: 'p-http-deny',
        name: 'http-deny',
        type: SshProxyType.http,
        host: InternetAddress.loopbackIPv4.address,
        port: httpServer.port,
      );
      for (final _ in statuses) {
        await expectLater(
          _connect(proxy: httpProxy, host: '10.0.0.1', port: 22),
          throwsA(isA<ProxyDenialException>()),
        );
      }

      final socksServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(socksServer.close);
      final socksSub = socksServer.listen((client) async {
        final head = SocketHead(client);
        try {
          await head.take(3);
          client.add(const [0x05, 0x00]);
          await client.flush();
          final req = await head.take(4);
          if (req[3] == 0x01) {
            await head.take(6);
          }
          client.add(const [0x05, 0x02, 0x00, 0x01, 0, 0, 0, 0, 0, 0]);
          await client.flush();
        } finally {
          await head.cancel();
          client.destroy();
        }
      });
      addTearDown(socksSub.cancel);

      final socksProxy = SshProxy(
        id: 'p-s5-deny',
        name: 's5-deny',
        type: SshProxyType.socks5,
        host: InternetAddress.loopbackIPv4.address,
        port: socksServer.port,
      );
      await expectLater(
        _connect(proxy: socksProxy, host: '10.0.0.1', port: 22),
        throwsA(isA<ProxyDenialException>()),
      );
    });
  });
}

/// [proxy] dialled directly, then its handshake to [host]:[port]: what a
/// route with a proxy hop does over its own transport.
Future<RouteTransport> _connect({
  required SshProxy proxy,
  required String host,
  required int port,
  Duration? timeout,
}) async {
  final socket = await Socket.connect(proxy.host, proxy.port);
  return ProxySocket.connectOverTransport(
    SocketRouteTransport(socket),
    type: ProxyType.fromLegacy(proxy.type),
    user: proxy.user,
    pwd: proxy.pwd,
    host: host,
    port: port,
    timeout: timeout,
  );
}

extension on ServerSocket {
  /// The first connection, the socket still accepting: `first` closes it, and
  /// a later dial in the same test would be refused before its own check ran.
  /// Later connections are closed at once.
  Future<Socket> firstKeepingOpen() {
    final first = Completer<Socket>();
    listen((client) {
      if (first.isCompleted) {
        client.destroy();
      } else {
        first.complete(client);
      }
    });
    return first.future;
  }
}
