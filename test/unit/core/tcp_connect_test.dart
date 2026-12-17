import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/core/utils/tcp_connect.dart';

void main() {
  group('normalizeConnectSocketException', () {
    test('replaces ephemeral local source port with target port', () {
      final addr = InternetAddress('192.168.1.15');
      const osError = OSError('No route to host', 113);
      final original = SocketException(
        'No route to host',
        osError: osError,
        address: addr,
        port: 48404,
      );

      final normalized = normalizeConnectSocketException(
        original,
        targetPort: 22,
      );

      expect(normalized.message, 'No route to host');
      expect(normalized.osError, same(osError));
      expect(normalized.address, same(addr));
      expect(normalized.port, 22);
      expect(
        normalized.toString(),
        'SocketException: No route to host '
        '(OS Error: No route to host, errno = 113), '
        'address = 192.168.1.15, port = 22',
      );
    });

    test('returns original exception when port already matches target', () {
      final original = SocketException(
        'Connection failed',
        osError: const OSError('No route to host', 113),
        address: InternetAddress('192.168.1.15'),
        port: 22,
      );

      final normalized = normalizeConnectSocketException(
        original,
        targetPort: 22,
      );

      expect(normalized, same(original));
    });

    test('leaves DNS lookup and timeout errors without address untouched', () {
      const dnsError = SocketException(
        "Failed host lookup: 'example.invalid'",
        osError: OSError('No address associated with hostname', 7),
      );

      final normalized = normalizeConnectSocketException(
        dnsError,
        targetPort: 22,
      );

      expect(normalized, same(dnsError));
      expect(normalized.port, isNull);
    });

    test('replaces port 0 and preserves IPv6 address on EINPROGRESS fallback', () {
      final addr = InternetAddress('fe80::1');
      const osError = OSError('No route to host', 113);
      final original = SocketException(
        'No route to host',
        osError: osError,
        address: addr,
        port: 0,
      );

      final normalized = normalizeConnectSocketException(
        original,
        targetPort: 2222,
      );

      expect(normalized.message, 'No route to host');
      expect(normalized.osError, same(osError));
      expect(normalized.address, same(addr));
      expect(normalized.port, 2222);
    });

    test('leaves errors without port untouched', () {
      final bindError = SocketException(
        'Bind failed',
        osError: const OSError('Cannot assign requested address', 99),
        address: InternetAddress('192.168.1.10'),
      );

      final normalized = normalizeConnectSocketException(
        bindError,
        targetPort: 22,
      );

      expect(normalized, same(bindError));
      expect(normalized.port, isNull);
    });
  });

  group('connectTcpSocket', () {
    test('reports target port on refused loopback connection', () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = probe.port;
      await probe.close();

      Object? caught;
      try {
        final sock = await connectTcpSocket(
          InternetAddress.loopbackIPv4,
          closedPort,
          timeout: const Duration(seconds: 2),
        );
        sock.destroy();
      } catch (e) {
        caught = e;
      }

      expect(caught, isA<SocketException>());
      final se = caught! as SocketException;
      expect(se.address, InternetAddress.loopbackIPv4);
      expect(se.port, closedPort);
      expect(se.osError, isNotNull);
    });

    test('preserves stack trace, passes options, and rethrows unchanged errors', () async {
      Object? seenHost;
      int? seenPort;
      Object? seenSourceAddress;
      int? seenSourcePort;
      Duration? seenTimeout;

      final asyncErr = SocketException(
        'No route to host',
        osError: const OSError('No route to host', 113),
        address: InternetAddress('192.168.1.15'),
        port: 48404,
      );
      final asyncTrace = StackTrace.fromString('synthetic-async-connect-trace');

      await IOOverrides.runZoned(
        () async {
          Object? caught;
          StackTrace? caughtTrace;
          try {
            await connectTcpSocket(
              '192.168.1.15',
              22,
              sourceAddress: InternetAddress.anyIPv4,
              sourcePort: 12345,
              timeout: const Duration(seconds: 7),
            );
          } catch (e, st) {
            caught = e;
            caughtTrace = st;
          }

          expect(seenHost, '192.168.1.15');
          expect(seenPort, 22);
          expect(seenSourceAddress, InternetAddress.anyIPv4);
          expect(seenSourcePort, 12345);
          expect(seenTimeout, const Duration(seconds: 7));
          expect(caught, isA<SocketException>());
          expect((caught! as SocketException).port, 22);
          expect(caughtTrace.toString(), contains('synthetic-async-connect-trace'));
        },
        socketConnect: (host, port, {sourceAddress, sourcePort = 0, timeout}) {
          seenHost = host;
          seenPort = port;
          seenSourceAddress = sourceAddress;
          seenSourcePort = sourcePort;
          seenTimeout = timeout;
          return Future<Socket>.error(asyncErr, asyncTrace);
        },
      );

      const dnsErr = SocketException(
        "Failed host lookup: 'example.invalid'",
        osError: OSError('No address associated with hostname', 7),
      );
      await IOOverrides.runZoned(
        () async {
          Object? caught;
          try {
            await connectTcpSocket('example.invalid', 22);
          } catch (e) {
            caught = e;
          }
          expect(caught, same(dnsErr));
        },
        socketConnect: (host, port, {sourceAddress, sourcePort = 0, timeout}) =>
            Future<Socket>.error(dnsErr),
      );
    });

    test('connects to listening loopback socket', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final acceptedFuture = server.first;
      final client = await connectTcpSocket(
        InternetAddress.loopbackIPv4,
        server.port,
        timeout: const Duration(seconds: 2),
      );
      addTearDown(client.destroy);
      final accepted = await acceptedFuture;
      addTearDown(accepted.destroy);

      expect(client.remotePort, server.port);
    });
  });

  group('DirectSshSocket.connect', () {
    test('reports target port when connection is refused', () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final closedPort = probe.port;
      await probe.close();

      Object? caught;
      try {
        final sock = await DirectSshSocket.connect(
          InternetAddress.loopbackIPv4.address,
          closedPort,
          timeout: const Duration(seconds: 2),
        );
        sock.destroy();
      } catch (e) {
        caught = e;
      }

      expect(caught, isA<SocketException>());
      final se = caught! as SocketException;
      expect(se.port, closedPort);
    });
  });
}
