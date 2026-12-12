import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/view/page/file/server_file.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

/// A server that is this device: what it dials, and what it keeps.
void main() {
  const full = MonitorAccess.granted;

  setUp(openTestDb);
  tearDown(closeTestDb);

  RouteServerFixture localFixture({
    bool parked = false,
    bool localEnabled = true,
  }) {
    if (!parked) return localServerFixture(name: 'me', id: 'id', enabled: localEnabled);
    final mon = monitorServerFixture(
      name: 'me',
      id: 'id',
      url: 'https://agent:3770',
      enabled: !localEnabled,
    );
    final ssh = sshServerFixture(
      name: 'me',
      id: 'id',
      host: 'host',
      port: 22,
      user: 'root',
      pwd: 'p',
      enabled: !localEnabled,
    );
    final loc = localServerFixture(name: 'me', id: 'id', enabled: localEnabled);
    return (
      spi: Spi(
        name: 'me',
        id: 'id',
        routes: [...mon.spi.routes, ...ssh.spi.routes, ...loc.spi.routes],
      ),
      nodes: [...mon.nodes, ...ssh.nodes, ...loc.nodes],
      credentials: [...mon.credentials, ...ssh.credentials],
    );
  }

  RoutePlanner plannerOf(RouteServerFixture f) => RoutePlanner(
    nodesById: f.nodesById,
    credentialsById: f.credentialsById,
    tailscaleAccountsById: const {},
  );

  group('with nothing else configured', () {
    test('is a valid record', () {
      // Neither an address nor an agent, which is otherwise refused.
      final f = localFixture();
      expect(plannerOf(f).validate(f.spi).isValid, isTrue);
      const empty = Spi(name: 'n', id: 'n');
      final emptyResult = const RoutePlanner(
        nodesById: {},
        credentialsById: {},
        tailscaleAccountsById: {},
      ).validate(empty);
      expect(
        emptyResult.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.emptyRoutes),
      );
    });

    test('is reached locally and has no fallback', () {
      final f = localFixture()..save();
      expect(SpiRouteQuery.primaryTransportOf(f.spi), ServerTransport.local);
      expect(SpiRouteQuery.orderedTransportsOf(f.spi), [ServerTransport.local]);
      expect(SpiRouteQuery.fallbackTransportOf(f.spi), isNull);
    });

    test('says localhost rather than an id', () {
      final f = localFixture()..save();
      expect(SpiRouteQuery.displayAddrOf(f.spi), 'localhost');
    });
  });

  group('with SSH and an agent parked', () {
    test('keeps both on file and dials neither', () {
      // The switch hides the methods rather than dropping them, so turning it
      // off is not a retyping exercise.
      final f = localFixture(parked: true)..save();
      expect(f.nodes.whereType<SshNode>(), hasLength(1));
      expect(f.nodes.whereType<MonitorNode>(), hasLength(1));
      expect(SpiRouteQuery.primarySshNodeOf(f.spi), isNull);
      expect(
        SpiRouteQuery.primarySshNodeOf(f.spi, includeDisabled: true),
        isNotNull,
      );
      expect(SpiRouteQuery.enabledMonitorNodesOf(f.spi), isEmpty);
      expect(SpiRouteQuery.enabledKindsOf(f.spi), {NodeKind.local});
      expect(SpiRouteQuery.primaryTransportOf(f.spi), ServerTransport.local);
      expect(SpiRouteQuery.fallbackTransportOf(f.spi), isNull);
    });

    test('never routes the shell or the files to the agent', () {
      final spi = localFixture(parked: true).save();
      expect(serverShellUsesAgent(spi, full), isFalse);
      expect(serverFilesUseAgent(spi, full), isFalse);
    });

    test('rejects enabling a remote route alongside local while allowing parked ones', () {
      final parked = localFixture(parked: true);
      expect(plannerOf(parked).validate(parked.spi).isValid, isTrue);

      // Enabling any remote route while local is still enabled is refused.
      final bothEnabled = Spi(
        id: parked.spi.id,
        name: parked.spi.name,
        routes: [
          for (final r in parked.spi.routes) r.copyWith(enabled: true),
        ],
      );
      expect(
        plannerOf(parked).validate(bothEnabled).errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.localMustBeSoleEnabled),
      );
    });

    test('turning it off brings back the order that was set', () {
      final f = localFixture(parked: true, localEnabled: false)..save();
      expect(SpiRouteQuery.primaryTransportOf(f.spi), ServerTransport.monitorHttp);
      expect(SpiRouteQuery.fallbackTransportOf(f.spi), ServerTransport.ssh);
    });
  });

  test('switching to or from this device changes routes and transports', () {
    final loc = localFixture(parked: true);
    final remote = localFixture(parked: true, localEnabled: false);
    expect(loc.spi.routes, isNot(remote.spi.routes));
    expect(SpiRouteQuery.isLocalServer(loc.spi, nodesById: loc.nodesById), isTrue);
    expect(
      SpiRouteQuery.isLocalServer(remote.spi, nodesById: remote.nodesById),
      isFalse,
    );
    expect(
      SpiRouteQuery.orderedTransportsOf(loc.spi, nodesById: loc.nodesById),
      [ServerTransport.local],
    );
    expect(
      SpiRouteQuery.orderedTransportsOf(remote.spi, nodesById: remote.nodesById),
      [ServerTransport.monitorHttp, ServerTransport.ssh],
    );
  });

  test('survives a JSON round trip', () {
    final f = localFixture(parked: true)..save();
    final read = Spi.fromJson(
      jsonDecode(jsonEncode(f.spi.toRouteJson())) as Map<String, dynamic>,
    );
    expect(read, f.spi);
    expect(SpiRouteQuery.isLocalServer(read), isTrue);

    final remote = sshServerFixture(name: 'n', id: 'n', host: 'host');
    final remoteRead = Spi.fromJson(
      jsonDecode(jsonEncode(remote.spi.toRouteJson())) as Map<String, dynamic>,
    );
    expect(
      SpiRouteQuery.isLocalServer(remoteRead, nodesById: remote.nodesById),
      isFalse,
    );
  });

  group('capabilities', () {
    test('are the shell, the terminal and the files, and no stream', () {
      const caps = LocalCapabilities(supported: true);
      expect(caps.shell, isTrue);
      expect(caps.terminal, isTrue);
      expect(caps.files, isTrue);
      expect(caps.byteStream, isFalse);
      expect(caps.tcpRelay, isFalse);
      expect(caps.storedHistory, isFalse);
      expect(caps.persistentSession, isFalse);
    });

    test('are nothing where this build cannot run a process', () {
      // A local server synced to a phone: buttons that can only fail are not
      // offered.
      const caps = LocalCapabilities(supported: false);
      expect(caps.shell, isFalse);
      expect(caps.terminal, isFalse);
      expect(caps.files, isFalse);
    });

    test('follow this platform', () {
      final spi = localFixture(parked: true).save();
      final caps = ServerCapabilities.ofSpi(spi);
      expect(caps, LocalCapabilities(supported: LocalServer.isSupported));
    });
  });
}
