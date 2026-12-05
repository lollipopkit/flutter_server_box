/// `MonitorHttpClient` transport contracts against a real loopback HTTP server:
/// - `_openWs` maps WebSocket/HTTP/socket errors to `MonitorHttpErr(net)` and
///   names the endpoint's purpose on timeout.
/// - `_authed` avoids redundant re-logins when concurrent requests fail with
///   401 for the same expired token.
/// - `fsRoots` does not cache across calls on the shared client.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  group('_openWs error contract', () {
    late HttpServer server;
    late void Function(HttpRequest req) onWs;

    setUp(() async {
      onWs = (req) async {
        req.response.statusCode = 200;
        await req.response.close();
      };
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        if (await answerAgentHealth(req)) return;
        if (req.uri.path.endsWith('/ws')) {
          onWs(req);
          return;
        }
        await req.drain<void>();
        final data = switch (req.uri.path) {
          '/api/v1/login' => {'token': 't1'},
          '/api/v1/ws-ticket' => {'ticket': 'k1'},
          _ => null,
        };
        req.response
          ..statusCode = data == null ? 404 : 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(data ?? {'error': 'not_found'}));
        await req.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    MonitorHttpClient client() {
      final c = MonitorHttpClient(
        MonitorHttpCredential(
          addr: 'http://127.0.0.1:${server.port}',
          pwd: 'pw',
        ),
      );
      addTearDown(c.dispose);
      return c;
    }

    test('maps WebSocketException (non-upgrade response) to MonitorHttpErr(net)', () async {
      onWs = (req) async {
        req.response
          ..statusCode = 200
          ..write('not a websocket');
        await req.response.close();
      };
      final c = client();

      await expectLater(
        c.openStream(timeout: const Duration(seconds: 5)),
        throwsA(
          isA<MonitorHttpErr>().having((e) => e.type, 'type', MonitorHttpErrType.net),
        ),
      );
    });

    test('maps abrupt socket close during upgrade to MonitorHttpErr(net)', () async {
      onWs = (req) async {
        final socket = await req.response.detachSocket(writeHeaders: false);
        socket.destroy();
      };
      final c = client();

      await expectLater(
        c.openTerminal(timeout: const Duration(seconds: 5)),
        throwsA(
          isA<MonitorHttpErr>().having((e) => e.type, 'type', MonitorHttpErrType.net),
        ),
      );
    });

    test('timeout message includes purpose for stream and listen', () async {
      final hold = Completer<void>();
      addTearDown(() {
        if (!hold.isCompleted) hold.complete();
      });
      onWs = (req) async {
        await hold.future;
        try {
          await req.response.close();
        } catch (_) {}
      };
      final c = client();

      await expectLater(
        c.openStream(timeout: const Duration(milliseconds: 120)),
        throwsA(
          isA<MonitorHttpErr>()
              .having((e) => e.type, 'type', MonitorHttpErrType.net)
              .having((e) => e.message, 'message', 'Timed out opening the monitor stream'),
        ),
      );

      await expectLater(
        c.openListen(timeout: const Duration(milliseconds: 120)),
        throwsA(
          isA<MonitorHttpErr>()
              .having((e) => e.type, 'type', MonitorHttpErrType.net)
              .having((e) => e.message, 'message', 'Timed out opening the monitor listen'),
        ),
      );
    });
  });

  group('_authed 401 concurrent relogin race', () {
    test('second 401 arriving after refresh reuses fresh token without re-logging in', () async {
      var logins = 0;
      var activeToken = 't1';
      var expiredHits = 0;
      final second401Gate = Completer<void>();
      final bothHitExpired = Completer<void>();

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        if (req.uri.path == '/api/v1/login') {
          logins++;
          activeToken = 't$logins';
          if (logins == 2 && !second401Gate.isCompleted) {
            second401Gate.complete();
          }
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'token': activeToken}));
          await req.response.close();
          return;
        }
        if (req.uri.path == '/api/v1/fs/roots') {
          final auth = req.headers.value(HttpHeaders.authorizationHeader);
          if (auth != 'Bearer $activeToken') {
            expiredHits++;
            final hit = expiredHits;
            if (hit == 2 && !bothHitExpired.isCompleted) {
              bothHitExpired.complete();
            }
            // Delay the second 401 until after the first request has already
            // completed its re-login and updated the shared token.
            if (hit == 2) {
              await second401Gate.future;
              await Future<void>.delayed(const Duration(milliseconds: 30));
            } else {
              await bothHitExpired.future;
            }
            req.response
              ..statusCode = 401
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'error': 'unauthorized'}));
            await req.response.close();
            return;
          }
          req.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'roots': ['/']}));
          await req.response.close();
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final c = MonitorHttpClient(
        MonitorHttpCredential(addr: 'http://127.0.0.1:${server.port}', pwd: 'pw'),
      );
      addTearDown(c.dispose);

      // Prime initial login (t1).
      expect(await c.fsRoots(), ['/']);
      expect(logins, 1);

      // Expire t1 on the server side; both concurrent requests carry t1.
      activeToken = 'expired';
      final results = await Future.wait([c.fsRoots(), c.fsRoots()]);
      expect(results, [
        ['/'],
        ['/'],
      ]);
      // Only one re-login should have occurred despite both failing with 401.
      expect(logins, 2);
    });
  });

  group('fsRoots uncached', () {
    test('queries the agent on every call', () async {
      var rootsCalls = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        final data = switch (req.uri.path) {
          '/api/v1/login' => {'token': 't1'},
          '/api/v1/fs/roots' => {'roots': ['/${++rootsCalls}']},
          _ => null,
        };
        req.response
          ..statusCode = data == null ? 404 : 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(data ?? {'error': 'not_found'}));
        await req.response.close();
      });

      final c = MonitorHttpClient(
        MonitorHttpCredential(addr: 'http://127.0.0.1:${server.port}', pwd: 'pw'),
      );
      addTearDown(c.dispose);

      expect(await c.fsRoots(), ['/1']);
      expect(await c.fsRoots(), ['/2']);
      expect(rootsCalls, 2);
    });
  });
}
