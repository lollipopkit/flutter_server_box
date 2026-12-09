import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/tunnel.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  group('Monitor stream_half_close (#2117 / #2107)', () {
    test('MonitorCapabilities parses stream_half_close feature', () {
      final caps = MonitorCapabilities.fromJson({
        'features': ['stream_half_close', 'metrics'],
      });
      expect(caps.features, contains(MonitorFeature.streamHalfClose));
    });

    test('client sends eof on closeWrite and keeps reading response when halfClose is true', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        final serverSawHalfCloseFlag = Completer<bool>();
        final serverSawClientEof = Completer<void>();
        final serverReceivedPayload = <int>[];

        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                serverSawHalfCloseFlag.complete(json['halfClose'] == true);
                ws.add(jsonEncode({'type': 'ready'}));
              } else if (json['type'] == 'eof') {
                if (!serverSawClientEof.isCompleted) {
                  serverSawClientEof.complete();
                }
                // After receiving client EOF, send the full response and then
                // server EOF, proving inbound read stayed open.
                ws.add(Uint8List.fromList(utf8.encode('full-response-after-eof')));
                ws.add(jsonEncode({'type': 'eof'}));
                unawaited(ws.close());
              }
            } else if (msg is List<int>) {
              serverReceivedPayload.addAll(msg);
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {
            'type': 'dial',
            'host': '127.0.0.1',
            'port': 22,
            'halfClose': true,
          },
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);
        expect(transport.halfClose, isTrue);
        expect(await serverSawHalfCloseFlag.future, isTrue);

        final received = <int>[];
        final readDone = Completer<void>();
        transport.stream.listen(
          received.addAll,
          onDone: () {
            if (!readDone.isCompleted) readDone.complete();
          },
        );

        transport.sink.add(utf8.encode('request-body'));
        await transport.closeWrite();

        await serverSawClientEof.future.timeout(const Duration(seconds: 3));
        await readDone.future.timeout(const Duration(seconds: 3));

        expect(utf8.decode(serverReceivedPayload), 'request-body');
        expect(utf8.decode(received), 'full-response-after-eof');
        transport.destroy();
      }, _RealHttp());
    });

    test('server eof closes inbound stream while client can still write', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        final serverSawLateClientBytes = Completer<String>();
        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                ws.add(jsonEncode({'type': 'ready'}));
                ws.add(Uint8List.fromList(utf8.encode('banner')));
                ws.add(jsonEncode({'type': 'eof'}));
              }
            } else if (msg is List<int>) {
              if (!serverSawLateClientBytes.isCompleted) {
                serverSawLateClientBytes.complete(utf8.decode(msg));
              }
              unawaited(ws.close());
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {
            'type': 'dial',
            'host': '127.0.0.1',
            'port': 22,
            'halfClose': true,
          },
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);

        final inbound = <int>[];
        final inboundDone = Completer<void>();
        transport.stream.listen(
          inbound.addAll,
          onDone: () {
            if (!inboundDone.isCompleted) inboundDone.complete();
          },
        );

        await inboundDone.future.timeout(const Duration(seconds: 3));
        expect(utf8.decode(inbound), 'banner');

        // Inbound is closed, but outbound write remains open.
        transport.sink.add(utf8.encode('after-server-eof'));
        expect(
          await serverSawLateClientBytes.future.timeout(
            const Duration(seconds: 3),
          ),
          'after-server-eof',
        );
        transport.destroy();
      }, _RealHttp());
    });

    test('older agent (halfClose: false) closes both directions on closeWrite', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        final serverClosed = Completer<void>();
        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen(
            (msg) {
              if (msg is String) {
                final json = jsonDecode(msg) as Map<String, dynamic>;
                if (json['type'] == 'dial') {
                  expect(json.containsKey('halfClose'), isFalse);
                  ws.add(jsonEncode({'type': 'ready'}));
                }
              }
            },
            onDone: () {
              if (!serverClosed.isCompleted) serverClosed.complete();
            },
          );
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {'type': 'dial', 'host': '127.0.0.1', 'port': 22},
          halfClose: false,
        );
        final transport = MonitorTunnelRouteTransport(channel);
        expect(transport.halfClose, isFalse);

        final inboundDone = Completer<void>();
        transport.stream.listen(
          (_) {},
          onDone: () {
            if (!inboundDone.isCompleted) inboundDone.complete();
          },
        );

        await transport.closeWrite();
        await inboundDone.future.timeout(const Duration(seconds: 3));
        await serverClosed.future.timeout(const Duration(seconds: 3));
      }, _RealHttp());
    });
  });
}
