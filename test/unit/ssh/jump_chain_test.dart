import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

import '../../helpers/route_fixture.dart';

void main() {
  group('RoutePlanner hop chain & cycle detection', () {
    test('validates acyclic via chain and collects reachable hops in snapshot', () {
      final a = sshServerFixture(id: 'A', name: 'a', host: 'a.example.com');
      final b = sshServerFixture(
        id: 'B',
        name: 'b',
        host: 'b.example.com',
        via: a.spi.routes.single.nodeId,
      );
      final target = sshServerFixture(
        id: 'T',
        name: 'target',
        host: 't.example.com',
        via: b.spi.routes.single.nodeId,
      );
      final planner = RoutePlanner(
        nodesById: {...a.nodesById, ...b.nodesById, ...target.nodesById},
        credentialsById: {
          ...a.credentialsById,
          ...b.credentialsById,
          ...target.credentialsById,
        },
        tailscaleAccountsById: const {},
      );

      expect(planner.validate(target.spi).isValid, isTrue);
      final graph = planner.snapshot(target.spi);
      expect(
        graph.nodes.keys,
        unorderedEquals([
          target.spi.routes.single.nodeId,
          b.spi.routes.single.nodeId,
          a.spi.routes.single.nodeId,
        ]),
      );
    });

    test('collects reachable hops across multiple candidate jump chains', () {
      final b = sshServerFixture(id: 'B', name: 'b', host: 'b.example.com');
      final a = sshServerFixture(
        id: 'A',
        name: 'a',
        host: 'a.example.com',
        via: b.spi.routes.single.nodeId,
      );
      final d = sshServerFixture(id: 'D', name: 'd', host: 'd.example.com');
      final c = sshServerFixture(
        id: 'C',
        name: 'c',
        host: 'c.example.com',
        via: d.spi.routes.single.nodeId,
      );
      const targetCred = route.SshCredential(
        id: 'T:ssh-cred',
        ownerServerId: 'T',
        user: 'root',
      );
      final routeA = SshNode(
        id: 'T:ssh-via-a',
        ownerServerId: 'T',
        host: 't.example.com',
        port: 22,
        credentialId: targetCred.id,
        via: a.spi.routes.single.nodeId,
      );
      final routeC = SshNode(
        id: 'T:ssh-via-c',
        ownerServerId: 'T',
        host: 't.example.com',
        port: 22,
        credentialId: targetCred.id,
        via: c.spi.routes.single.nodeId,
      );
      final targetSpi = Spi(
        id: 'T',
        name: 'target',
        routes: [
          ServerRoute(nodeId: routeA.id),
          ServerRoute(nodeId: routeC.id),
        ],
      );
      final planner = RoutePlanner(
        nodesById: {
          ...a.nodesById,
          ...b.nodesById,
          ...c.nodesById,
          ...d.nodesById,
          routeA.id: routeA,
          routeC.id: routeC,
        },
        credentialsById: {
          ...a.credentialsById,
          ...b.credentialsById,
          ...c.credentialsById,
          ...d.credentialsById,
          targetCred.id: targetCred,
        },
        tailscaleAccountsById: const {},
      );

      expect(planner.validate(targetSpi).isValid, isTrue);
      final graph = planner.snapshot(targetSpi);
      expect(
        graph.nodes.keys,
        unorderedEquals([
          routeA.id,
          routeC.id,
          a.spi.routes.single.nodeId,
          b.spi.routes.single.nodeId,
          c.spi.routes.single.nodeId,
          d.spi.routes.single.nodeId,
        ]),
      );
    });

    test('detects via cycle across hop nodes', () {
      final a = sshServerFixture(id: 'A', name: 'a', host: 'a.example.com', via: 'B:ssh');
      final b = sshServerFixture(id: 'B', name: 'b', host: 'b.example.com', via: 'A:ssh');
      final planner = RoutePlanner(
        nodesById: {...a.nodesById, ...b.nodesById},
        credentialsById: {...a.credentialsById, ...b.credentialsById},
        tailscaleAccountsById: const {},
      );

      final result = planner.validate(a.spi);
      expect(
        result.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.viaCycle),
      );
    });

    test('detects transitive 3-hop via cycle', () {
      final a = sshServerFixture(id: 'A', name: 'a', host: 'a.example.com', via: 'B:ssh');
      final b = sshServerFixture(id: 'B', name: 'b', host: 'b.example.com', via: 'C:ssh');
      final c = sshServerFixture(id: 'C', name: 'c', host: 'c.example.com', via: 'A:ssh');
      final planner = RoutePlanner(
        nodesById: {...a.nodesById, ...b.nodesById, ...c.nodesById},
        credentialsById: {
          ...a.credentialsById,
          ...b.credentialsById,
          ...c.credentialsById,
        },
        tailscaleAccountsById: const {},
      );

      final result = planner.validate(c.spi);
      expect(
        result.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.viaCycle),
      );
    });
  });
}
