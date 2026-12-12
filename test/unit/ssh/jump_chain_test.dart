import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/ssh/jump_chain.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';

import '../../helpers/route_fixture.dart';

// TODO(#2107): remove legacy JumpChain fixtures and tests together with
// `lib/core/ssh/jump_chain.dart` in PR 7c.
Spi _legacyJumpSpi({
  required String id,
  required String name,
  String? jumpId,
  List<String>? jumpIds,
}) => Spi(
  id: id,
  name: name,
  ssh: SshCredential(
    ip: '$name.example.com',
    port: 22,
    user: 'root',
    jumpIds: jumpIds ?? (jumpId == null ? null : [jumpId]),
  ),
);

void main() {
  group('JumpChain (legacy, pending PR 7c removal)', () {
    test('wouldCreateJumpCycleForCandidates returns false for valid chain', () {
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a'),
        'B': _legacyJumpSpi(id: 'B', name: 'b', jumpId: 'A'),
      };

      final result = wouldCreateJumpCycleForCandidates(
        currentServerId: 'C',
        candidateJumpIds: ['B'],
        serversById: servers,
      );

      expect(result, isFalse);
    });

    test('wouldCreateJumpCycleForCandidates detects cycle back to current server', () {
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a', jumpId: 'B'),
        'B': _legacyJumpSpi(id: 'B', name: 'b', jumpId: 'C'),
        'C': _legacyJumpSpi(id: 'C', name: 'c'),
      };

      final result = wouldCreateJumpCycleForCandidates(
        currentServerId: 'C',
        candidateJumpIds: ['A'],
        serversById: servers,
      );

      expect(result, isTrue);
    });

    test('wouldCreateJumpCycleForCandidates treats existing malformed loop as invalid', () {
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a', jumpId: 'B'),
        'B': _legacyJumpSpi(id: 'B', name: 'b', jumpId: 'A'),
      };

      final result = wouldCreateJumpCycleForCandidates(
        currentServerId: 'C',
        candidateJumpIds: ['A'],
        serversById: servers,
      );

      expect(result, isTrue);
    });

    test('wouldCreateJumpCycleForCandidates validates new server with null current id', () {
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a', jumpId: 'B'),
        'B': _legacyJumpSpi(id: 'B', name: 'b', jumpId: 'A'),
      };

      final result = wouldCreateJumpCycleForCandidates(
        currentServerId: null,
        candidateJumpIds: ['A'],
        serversById: servers,
      );

      expect(result, isTrue);
    });

    test('collectJumpServers collects reachable jump servers', () {
      final target = _legacyJumpSpi(id: 'T', name: 'target', jumpId: 'A');
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a', jumpId: 'B'),
        'B': _legacyJumpSpi(id: 'B', name: 'b'),
      };

      final chain = collectJumpServers(spi: target, serversById: servers);

      expect(chain.keys.toList(), ['A', 'B']);
    });

    test('collectJumpServers collects both jump candidates', () {
      final target = _legacyJumpSpi(id: 'T', name: 'target', jumpIds: ['A', 'C']);
      final servers = <String, Spi>{
        'A': _legacyJumpSpi(id: 'A', name: 'a', jumpId: 'B'),
        'B': _legacyJumpSpi(id: 'B', name: 'b'),
        'C': _legacyJumpSpi(id: 'C', name: 'c', jumpId: 'D'),
        'D': _legacyJumpSpi(id: 'D', name: 'd'),
      };

      final chain = collectJumpServers(spi: target, serversById: servers);

      expect(chain.keys.toList(), ['A', 'C', 'B', 'D']);
    });

    test(
      'wouldCreateJumpCycleForCandidates detects either candidate cycle',
      () {
        final servers = <String, Spi>{
          'A': _legacyJumpSpi(id: 'A', name: 'a'),
          'B': _legacyJumpSpi(id: 'B', name: 'b', jumpId: 'T'),
        };

        final result = wouldCreateJumpCycleForCandidates(
          currentServerId: 'T',
          candidateJumpIds: ['A', 'B'],
          serversById: servers,
        );

        expect(result, isTrue);
      },
    );
  });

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
  });
}
