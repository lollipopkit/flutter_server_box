import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/direct_socket.dart';

void main() {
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
