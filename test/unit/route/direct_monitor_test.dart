/// `withDirectMonitor`: one agent at the addresses a legacy primary/fallback
/// pair gave it, the next tried only when one cannot be connected to.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/src/rust/api/protocol.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  final servers = <HttpServer>[];

  tearDown(() async {
    for (final s in servers) {
      await s.close(force: true);
    }
    servers.clear();
  });

  /// An agent on loopback, recording the paths it was asked.
  Future<(String, List<String>)> agent({int capabilities = 200}) async {
    final paths = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servers.add(server);
    server.listen((req) async {
      await req.drain<void>();
      paths.add(req.uri.path);
      final (code, body) = switch (req.uri.path) {
        '/api/v1/health' => (200, {'protocol': monitorProtocol(), 'min_client_protocol': 1}),
        '/api/v1/login' => (200, {'token': 't'}),
        _ => (capabilities, <String, Object?>{}),
      };
      req.response
        ..statusCode = code
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await req.response.close();
    });
    return ('http://127.0.0.1:${server.port}', paths);
  }

  /// An address nothing listens on: a port bound and given back.
  Future<String> closed() async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = s.port;
    await s.close();
    return 'http://127.0.0.1:$port';
  }

  List<DirectMonitorEndpoint> pair(String primary, String fallback) =>
      DirectMonitorEndpoint(
        nodeId: 'mon',
        url: primary,
        pwd: 'pw',
        legacyPeer: DirectMonitorEndpoint(
          nodeId: 'mon-alt',
          url: fallback,
          pwd: 'pw',
        ),
      ).withLegacyPeer;

  Future<void> capabilities(List<DirectMonitorEndpoint> eps) =>
      withDirectMonitor(eps, (c) => c.capabilities());

  test('an address that cannot be connected to moves to the next', () async {
    final (addr, paths) = await agent();
    await capabilities(pair(await closed(), addr));
    expect(paths, ['/api/v1/health', '/api/v1/login', '/api/v1/capabilities']);
  });

  test('a reachable address is not left for the next', () async {
    final (addr, paths) = await agent();
    final (fallback, fallbackPaths) = await agent();
    await capabilities(pair(addr, fallback));
    expect(paths, isNotEmpty);
    expect(fallbackPaths, isEmpty);
  });

  test('an answer, even an error, is the agent and is not retried elsewhere', () async {
    final (addr, paths) = await agent(capabilities: 500);
    final (fallback, fallbackPaths) = await agent();
    await expectLater(capabilities(pair(addr, fallback)), throwsA(isA<MonitorHttpErr>()));
    expect(paths.last, '/api/v1/capabilities');
    expect(fallbackPaths, isEmpty);
  });

  // The agent answered `/health`, so it may have run what came after: sending
  // that again elsewhere could run it twice.
  test('a connection closed after `/health` answered is not resent elsewhere', () async {
    final dropping = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servers.add(dropping);
    dropping.listen((req) async {
      await req.drain<void>();
      if (req.uri.path == '/api/v1/health') {
        req.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'protocol': monitorProtocol(), 'min_client_protocol': 1}));
        await req.response.close();
        return;
      }
      (await req.response.detachSocket()).destroy();
    });
    final (fallback, fallbackPaths) = await agent();
    await expectLater(
      capabilities(pair('http://127.0.0.1:${dropping.port}', fallback)),
      throwsA(isA<MonitorHttpErr>()),
    );
    expect(fallbackPaths, isEmpty);
  });

  test('neither answering fails as the link it is', () async {
    await expectLater(
      capabilities(pair(await closed(), await closed())),
      throwsA(isA<MonitorHttpErr>().having((e) => e.type, 'type', MonitorHttpErrType.net)),
    );
  });

  test('a node edited since its endpoint was read keeps no device token', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servers.add(server);
    server.listen((req) async {
      await req.drain<void>();
      final body = switch (req.uri.path) {
        '/api/v1/health' => {'protocol': monitorProtocol(), 'min_client_protocol': 1},
        '/api/v1/login' => {'token': 't', 'device': 'sbd_1'},
        _ => <String, Object?>{},
      };
      req.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await req.response.close();
    });
    final previous = MonitorLoginDevices.store;
    MonitorLoginDevices.store = MemoryDeviceTokenStore();
    MonitorLoginDevices.resetForTest();
    addTearDown(() {
      MonitorLoginDevices.store = previous;
      MonitorLoginDevices.resetForTest();
    });

    final url = 'http://127.0.0.1:${server.port}';
    final ep = DirectMonitorEndpoint(nodeId: 'mon', url: url, pwd: 'pw');
    await MonitorLoginDevices.dropForNode('mon');
    await capabilities([ep]);
    expect(await MonitorLoginDevices.of(url, nodeId: 'mon'), isNull);

    await capabilities([DirectMonitorEndpoint(nodeId: 'mon', url: url, pwd: 'pw')]);
    expect(await MonitorLoginDevices.of(url, nodeId: 'mon'), 'sbd_1');
  });

  test('through hops, a request for another address is refused', () async {
    final node = MonitorNode(
      id: 'mon',
      url: Uri.parse('http://100.64.0.1:3770'),
      credentialId: 'cred',
      via: 'hop',
    );
    final opener = buildMonitorClientForNode(
      node,
      context: RouteDialContext(
        spi: const Spi(id: 's', name: 's'),
        nodesById: const {},
        credentialsById: const {},
      ),
    ).transportOpener!;
    await expectLater(
      opener(Uri.parse('https://100.64.0.1/api/v1/health'), const Duration(seconds: 1), null),
      throwsA(isA<RouteConfigurationException>()),
    );
  });

  test('a redirect is the agent\'s answer, not followed', () async {
    final (target, targetPaths) = await agent();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    servers.add(server);
    server.listen((req) async {
      await req.drain<void>();
      if (req.uri.path == '/api/v1/health' || req.uri.path == '/api/v1/login') {
        req.response
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(req.uri.path == '/api/v1/login'
              ? {'token': 't'}
              : {'protocol': monitorProtocol(), 'min_client_protocol': 1}));
        await req.response.close();
        return;
      }
      await req.response.redirect(Uri.parse('$target${req.uri.path}'));
    });
    await expectLater(
      withDirectMonitor(
        [DirectMonitorEndpoint(nodeId: 'mon', url: 'http://127.0.0.1:${server.port}', pwd: 'pw')],
        (c) => c.capabilities(),
      ),
      throwsA(isA<MonitorHttpErr>()),
    );
    expect(targetPaths, isEmpty);
  });

  test('through hops, a request on another scheme is refused', () async {
    final node = MonitorNode(
      id: 'mon',
      url: Uri.parse('https://100.64.0.1:3770'),
      credentialId: 'cred',
      via: 'hop',
    );
    final opener = buildMonitorClientForNode(
      node,
      context: RouteDialContext(
        spi: const Spi(id: 's', name: 's'),
        nodesById: const {},
        credentialsById: const {},
      ),
    ).transportOpener!;
    await expectLater(
      opener(Uri.parse('http://100.64.0.1:3770/api/v1/health'), const Duration(seconds: 1), null),
      throwsA(isA<RouteConfigurationException>()),
    );
  });

  test('no endpoint is an argument error', () {
    expect(
      () => withDirectMonitor(const [], (c) async {}),
      throwsArgumentError,
    );
  });
}
