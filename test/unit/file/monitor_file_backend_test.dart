import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/file/backend/monitor.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/local_http.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  // `MonitorHttpClient` names its protocol from Rust.
  setUpAll(initRustLibForTest);
  tearDown(RouteDialService.resetPoolsForTesting);

  test('monitor file backends share login and cache roots per backend', () async {
    var logins = 0;
    var roots = 0;
    final server = await _serve((request) async {
      if (request.uri.path == '/api/v1/login') {
        logins++;
        return _json(request.response, {'token': 'token'});
      }
      if (request.uri.path == '/api/v1/fs/roots') {
        roots++;
        return _json(request.response, {
          'roots': ['/srv'],
        });
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final first = _backend(server);
    final second = _backend(server);

    try {
      expect(await first.reachableRoots(), ['/srv']);
      expect(await first.reachableRoots(), ['/srv']);
      expect(await second.reachableRoots(), ['/srv']);
      expect(logins, 1);
      expect(roots, 2);
    } finally {
      await first.close();
      await second.close();
      await server.close(force: true);
    }
  });

  test('monitor upload replays its body after a late 401', () async {
    var logins = 0;
    final uploaded = <List<int>>[];
    final server = await _serve((request) async {
      if (request.uri.path == '/api/v1/login') {
        logins++;
        return _json(request.response, {'token': 'token-$logins'});
      }
      if (request.uri.path == '/api/v1/fs/roots') {
        return _json(request.response, {
          'roots': ['/srv'],
        });
      }
      if (request.uri.path == '/api/v1/fs/write') {
        uploaded.add(
          await request.fold<List<int>>([], (all, chunk) => all..addAll(chunk)),
        );
        if (request.headers.value(HttpHeaders.authorizationHeader) ==
            'Bearer token-1') {
          request.response.statusCode = HttpStatus.unauthorized;
        }
        return request.response.close();
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final client = MonitorHttpClient(_credential(server));
    var opens = 0;

    try {
      await client.fsWrite(
        '/srv/file',
        () {
          opens++;
          return Stream.value(const [1, 2, 3]);
        },
        size: 3,
      );

      expect(logins, 2);
      expect(opens, 2);
      expect(uploaded, [
        [1, 2, 3],
        [1, 2, 3],
      ]);
    } finally {
      client.dispose();
      await server.close(force: true);
    }
  });
  test('closing a backend ends its write, reported as cancelled', () async {
    final reached = Completer<void>();
    final server = await _serve((request) async {
      if (request.uri.path == '/api/v1/login') {
        return _json(request.response, {'token': 'token'});
      }
      if (request.uri.path == '/api/v1/fs/write') {
        reached.complete();
        // Never answers: only the cancel ends the request.
        return;
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final backend = _backend(server);
    try {
      final write = backend.write(
        '/srv/a.txt',
        () => Stream.value(utf8.encode('a')),
        size: 1,
      );
      await reached.future;
      await backend.close();
      await expectLater(
        write,
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.cancelled,
          ),
        ),
      );
    } finally {
      await server.close(force: true);
    }
  });

  test('closing a backend mid-download ends it, reported as cancelled', () async {
    final server = await _serve((request) async {
      if (request.uri.path == '/api/v1/login') {
        return _json(request.response, {'token': 'token'});
      }
      if (request.uri.path == '/api/v1/fs/read') {
        request.response.add(List.filled(1 << 16, 0x61));
        await request.response.flush();
        // The rest never comes: only the cancel ends the body.
        return;
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final backend = _backend(server);
    try {
      final chunks = StreamIterator(backend.read('/srv/a.txt'));
      expect(await chunks.moveNext(), isTrue);
      await backend.close();
      await expectLater(
        chunks.moveNext(),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.cancelled,
          ),
        ),
      );
    } finally {
      await server.close(force: true);
    }
  });

  test('failed roots probes can be retried', () async {
    var probes = 0;
    final server = await _serve((request) async {
      if (request.uri.path.endsWith('/login')) {
        return _json(request.response, {'token': 'token'});
      }
      if (request.uri.path != '/api/v1/fs/roots') {
        request.response.statusCode = HttpStatus.notFound;
        return request.response.close();
      }
      // Not a transport failure, which the route layer would retry on its own.
      if (++probes == 1) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      } else {
        await _json(request.response, {
          'roots': ['/srv'],
        });
      }
    });
    final backend = _backend(server);
    try {
      await expectLater(
        backend.reachableRoots(),
        throwsA(isA<MonitorHttpErr>()),
      );
      expect(await backend.reachableRoots(), ['/srv']);
      expect(probes, 2);
    } finally {
      await backend.close();
      await server.close(force: true);
    }
  });

  test(
    'backends of one server share one HTTP client, closed once by the pool',
    () async {
      final server = await _serve(
        (request) => _json(
          request.response,
          request.uri.path.endsWith('/login')
              ? {'token': 'token'}
              : {
                  'roots': ['/srv'],
                },
        ),
      );
      final http = LocalHttp(server);
      try {
        await HttpOverrides.runWithHttpOverrides(() async {
          final first = _backend(server);
          final second = _backend(server);
          await first.reachableRoots();
          expect(http.created, 1);
          await first.close();
          await first.close();
          expect(http.closed, 0);
          expect(await second.reachableRoots(), ['/srv']);
          await second.close();
          await second.close();
          // Kept idle in the route layer's pool, then closed with it.
          expect(http.closed, 0);
          await RouteDialService.resetPoolsForTesting();
          expect(http.closed, 1);
        }, http);
      } finally {
        await server.close(force: true);
      }
    },
  );

  test(
    'an interrupted download fails instead of accepting a partial file',
    () async {
      final server = await _serve((request) async {
        if (request.uri.path.endsWith('/login')) {
          return _json(request.response, {'token': 'token'});
        }
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write('HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nabc');
        await socket.flush();
        socket.destroy();
      });
      final backend = _backend(server);
      try {
        await expectLater(
          backend.read('/srv/file').drain<void>(),
          throwsA(anything),
        );
      } finally {
        await backend.close();
        await server.close(force: true);
      }
    },
  );

  test('a write based on a stale version is refused as modified', () async {
    var current = 'v1';
    final written = <String?>[];
    final server = await _serve((request) async {
      switch (request.uri.path) {
        case '/api/v1/login':
          return _json(request.response, {'token': 'token'});
        case '/api/v1/fs/roots':
          return _json(request.response, {
            'roots': ['/srv'],
          });
        case '/api/v1/fs/stat':
          return _json(request.response, {
            'name': 'file',
            'kind': 'file',
            'version': current,
          });
        case '/api/v1/fs/write':
          await request.drain<void>();
          final expected = request.uri.queryParameters['if_version'];
          written.add(expected);
          if (expected != null && expected != current) {
            request.response.statusCode = HttpStatus.conflict;
            return _json(request.response, {'error': 'modified'});
          }
          current = 'v${written.length + 1}';
          return _json(request.response, {'bytes': 4, 'version': current});
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    });
    final backend = _backend(server);
    try {
      final opened = await backend.versionOf('/srv/file');
      expect(opened, 'v1');
      // Changed on the server after it was opened.
      current = 'v9';

      await expectLater(
        backend.writeIfUnchanged('/srv/file', utf8.encode('edit'), opened),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.modified,
          ),
        ),
      );
      // Overwriting on purpose names no version, and the write says what it
      // left for the next save to name.
      expect(
        await backend.writeIfUnchanged('/srv/file', utf8.encode('edit'), null),
        'v3',
      );
      expect(written, ['v1', null]);
    } finally {
      await backend.close();
      await server.close(force: true);
    }
  });

  group('writing without replacing', () {
    Future<(HttpServer, List<Map<String, String>>)> agent({
      required bool noReplace,
      required bool taken,
    }) async {
      final writes = <Map<String, String>>[];
      final server = await _serve((request) async {
        switch (request.uri.path) {
          case '/api/v1/login':
            return _json(request.response, {'token': 'token'});
          case '/api/v1/capabilities':
            return _json(request.response, {
              'features': [if (noReplace) 'fs_no_replace'],
            });
          case '/api/v1/fs/list':
            // A dangling link: what a `stat` would resolve to nothing.
            request.response.headers.contentType = ContentType.json;
            request.response.write(
              jsonEncode([
                if (taken) {'name': 'f', 'kind': 'link'},
              ]),
            );
            return request.response.close();
          case '/api/v1/fs/write':
            await request.drain<void>();
            writes.add(request.uri.queryParameters);
            if (taken && request.uri.queryParameters['no_replace'] == 'true') {
              request.response.statusCode = HttpStatus.conflict;
              return _json(request.response, {'error': 'exists'});
            }
            return _json(request.response, {'bytes': 0});
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      return (server, writes);
    }

    Future<void> write(MonitorFileBackend backend) => backend.write(
      '/srv/f',
      () => Stream.value(utf8.encode('x')),
      size: 1,
      replace: false,
    );

    test('an agent that can refuses atomically', () async {
      final (server, writes) = await agent(noReplace: true, taken: true);
      final backend = _backend(server);
      try {
        await expectLater(
          write(backend),
          throwsA(isA<DestinationExistsException>()),
        );
        expect(writes.single['no_replace'], 'true');
      } finally {
        await backend.close();
        await server.close(force: true);
      }
    });

    test('an older agent is asked first, and nothing is sent', () async {
      final (server, writes) = await agent(noReplace: false, taken: true);
      final backend = _backend(server);
      try {
        await expectLater(
          write(backend),
          throwsA(isA<DestinationExistsException>()),
        );
        expect(writes, isEmpty);
      } finally {
        await backend.close();
        await server.close(force: true);
      }
    });

    test('an older agent is not sent a name it hides from listings', () async {
      final (server, writes) = await agent(noReplace: false, taken: false);
      final backend = _backend(server);
      try {
        await expectLater(
          backend.write(
            '/srv/f.sbm-part-1-1',
            () => Stream.value(utf8.encode('x')),
            size: 1,
            replace: false,
          ),
          throwsA(isA<DestinationExistsException>()),
        );
        expect(writes, isEmpty);
      } finally {
        await backend.close();
        await server.close(force: true);
      }
    });

    test('the agent is asked before every commit', () async {
      // An agent replaced by an older one mid-session must not be taken at
      // its earlier word.
      var noReplace = true;
      final writes = <Map<String, String>>[];
      final server = await _serve((request) async {
        switch (request.uri.path) {
          case '/api/v1/login':
            return _json(request.response, {'token': 'token'});
          case '/api/v1/capabilities':
            return _json(request.response, {
              'features': [if (noReplace) 'fs_no_replace'],
            });
          case '/api/v1/fs/list':
            request.response.headers.contentType = ContentType.json;
            request.response.write('[]');
            return request.response.close();
          case '/api/v1/fs/write':
            await request.drain<void>();
            writes.add(request.uri.queryParameters);
            return _json(request.response, {'bytes': 0});
        }
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
      });
      final backend = _backend(server);
      try {
        await write(backend);
        noReplace = false;
        await write(backend);
        expect(writes.map((w) => w['no_replace']), ['true', null]);
      } finally {
        await backend.close();
        await server.close(force: true);
      }
    });

    test('a free name is written on either', () async {
      for (final noReplace in [true, false]) {
        final (server, writes) = await agent(noReplace: noReplace, taken: false);
        final backend = _backend(server);
        try {
          await write(backend);
          expect(writes, hasLength(1));
          expect(writes.single['no_replace'], noReplace ? 'true' : isNull);
        } finally {
          await backend.close();
          await server.close(force: true);
        }
      }
    });
  });
}

Future<HttpServer> _serve(
  FutureOr<void> Function(HttpRequest request) handler,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    if (await answerAgentHealth(request)) return;
    try {
      await handler(request);
    } catch (_) {
      request.response.statusCode = HttpStatus.internalServerError;
      await request.response.close();
    }
  });
  return server;
}

/// A backend on a Monitor route to [server]: backends for one server share its
/// sign-in through the route layer's pool.
MonitorFileBackend _backend(HttpServer server) {
  final fx = monitorServerFixture(
    id: 'srv-${server.port}',
    name: 'srv',
    url: 'http://${server.address.address}:${server.port}',
    pwd: 'password',
  );
  return MonitorFileBackend.forServer(fx.spi, graph: fx.graph);
}

MonitorHttpCredential _credential(HttpServer server) => MonitorHttpCredential(
  addr: 'http://${server.address.address}:${server.port}',
  pwd: 'password',
);

Future<void> _json(HttpResponse response, Map<String, Object?> body) async {
  response.headers.contentType = ContentType.json;
  response.write(jsonEncode(body));
  await response.close();
}
