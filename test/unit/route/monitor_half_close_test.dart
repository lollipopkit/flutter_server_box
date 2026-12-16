import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/tunnel.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/data/model/app/error.dart';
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

    test('post-ready error frame surfaces as stream error rather than clean EOF', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                ws.add(jsonEncode({'type': 'ready'}));
                ws.add(Uint8List.fromList(utf8.encode('partial')));
                ws.add(
                  jsonEncode({
                    'type': 'error',
                    'code': 'closed',
                    'message': 'Upstream target reset',
                  }),
                );
                unawaited(ws.close());
              }
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {'type': 'dial', 'host': '127.0.0.1', 'port': 22, 'halfClose': true},
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);

        final received = <int>[];
        Object? streamError;
        final done = Completer<void>();
        transport.stream.listen(
          received.addAll,
          onError: (Object e) => streamError = e,
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );

        await done.future.timeout(const Duration(seconds: 3));
        expect(utf8.decode(received), 'partial');
        expect(streamError, isA<MonitorHttpErr>());
        expect((streamError! as MonitorHttpErr).message, contains('Upstream target reset'));
        transport.destroy();
      }, _RealHttp());
    });

    test('outbound error after remote EOF surfaces from closeWrite instead of completing cleanly', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                ws.add(jsonEncode({'type': 'ready'}));
                // Target closes its write side first (remote EOF), then fails
                // mid-upload with an error frame while client is still writing.
                ws.add(jsonEncode({'type': 'eof'}));
                ws.add(
                  jsonEncode({
                    'type': 'error',
                    'code': 'closed',
                    'message': 'Upload target reset',
                  }),
                );
                unawaited(ws.close());
              }
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {'type': 'dial', 'host': '127.0.0.1', 'port': 22, 'halfClose': true},
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);

        await transport.stream.drain<void>();
        await channel.done.timeout(const Duration(seconds: 3));

        expect(
          () => transport.sink.add(utf8.encode('late-upload-chunk')),
          throwsA(isA<MonitorHttpErr>()),
        );
        await expectLater(
          transport.closeWrite(),
          throwsA(isA<MonitorHttpErr>()),
        );
      }, _RealHttp());
    });

    test('abrupt socket close after ready without exit or eof surfaces as stream error', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                ws.add(jsonEncode({'type': 'ready'}));
                ws.add(Uint8List.fromList(utf8.encode('truncated')));
                // Close WebSocket without sending `exit` or `eof` to simulate
                // a killed agent or dropped intermediate proxy.
                unawaited(ws.close());
              }
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {'type': 'dial', 'host': '127.0.0.1', 'port': 22, 'halfClose': true},
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);

        final received = <int>[];
        Object? streamError;
        final done = Completer<void>();
        transport.stream.listen(
          received.addAll,
          onError: (Object e) => streamError = e,
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );

        await done.future.timeout(const Duration(seconds: 3));
        expect(utf8.decode(received), 'truncated');
        expect(streamError, isA<MonitorHttpErr>());
        transport.destroy();
      }, _RealHttp());
    });

    test('concurrent closeWrite calls both await the single half-close completion', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        var eofFrames = 0;
        final eofSeen = Completer<void>();
        server.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((msg) {
            if (msg is String) {
              final json = jsonDecode(msg) as Map<String, dynamic>;
              if (json['type'] == 'dial') {
                ws.add(jsonEncode({'type': 'ready'}));
              } else if (json['type'] == 'eof') {
                eofFrames++;
                if (!eofSeen.isCompleted) eofSeen.complete();
                ws.add(jsonEncode({'type': 'eof'}));
                unawaited(ws.close());
              }
            }
          });
        });

        final ws = await WebSocket.connect('ws://127.0.0.1:${server.port}');
        final channel = await MonitorTunnelChannel.attachWebSocket(
          ws,
          const {'type': 'dial', 'host': '127.0.0.1', 'port': 22, 'halfClose': true},
          halfClose: true,
        );
        final transport = MonitorTunnelRouteTransport(channel);
        final done = Completer<void>();
        transport.stream.listen((_) {}, onDone: () {
          if (!done.isCompleted) done.complete();
        });

        transport.sink.add(utf8.encode('payload'));
        final f1 = transport.closeWrite();
        final f2 = transport.closeWrite();
        await Future.wait([f1, f2]);
        await eofSeen.future.timeout(const Duration(seconds: 3));
        await done.future.timeout(const Duration(seconds: 3));
        expect(eofFrames, 1);
      }, _RealHttp());
    });

    test('SocketRouteTransport waits for both read and write close before invoking onDestroy', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final peerCanFinish = Completer<void>();
      server.listen((client) async {
        // Wait for client half-close, then send response before closing.
        await client.drain<void>();
        await peerCanFinish.future;
        client.add(utf8.encode('after-half-close'));
        await client.flush();
        await client.close();
      });

      final socket = await Socket.connect(InternetAddress.loopbackIPv4, server.port);
      var destroyed = 0;
      final released = Completer<void>();
      final transport = SocketRouteTransport(
        socket,
        onDestroy: () {
          destroyed++;
          if (!released.isCompleted) released.complete();
        },
      );
      final received = <int>[];
      final readDone = Completer<void>();
      transport.stream.listen(
        received.addAll,
        onDone: () {
          if (!readDone.isCompleted) readDone.complete();
        },
      );

      await transport.closeWrite();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // Half-close completed write side only; peer has not finished sending.
      expect(destroyed, 0);

      peerCanFinish.complete();
      await readDone.future.timeout(const Duration(seconds: 3));
      await released.future.timeout(const Duration(seconds: 3));
      expect(utf8.decode(received), 'after-half-close');
      expect(destroyed, 1);
      // Explicit destroy afterwards must be idempotent.
      transport.destroy();
      expect(destroyed, 1);
    });
  });
}
