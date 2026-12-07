import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/transport.dart';

void main() {
  group('ServerTransport', () {
    test('fromName resolves every declared transport by exact name', () {
      for (final transport in ServerTransport.values) {
        expect(ServerTransport.fromName(transport.name), transport);
      }
      expect(ServerTransport.fromName('ssh'), ServerTransport.ssh);
      expect(
        ServerTransport.fromName('monitorHttp'),
        ServerTransport.monitorHttp,
      );
      expect(ServerTransport.fromName('local'), ServerTransport.local);
    });

    test('fromName returns null for unknown, mismatched case, or non-string values', () {
      expect(ServerTransport.fromName(null), isNull);
      expect(ServerTransport.fromName(''), isNull);
      expect(ServerTransport.fromName('SSH'), isNull);
      expect(ServerTransport.fromName('monitor_http'), isNull);
      expect(ServerTransport.fromName('grpc'), isNull);
      expect(ServerTransport.fromName(0), isNull);
      expect(ServerTransport.fromName(true), isNull);
    });
  });
}
