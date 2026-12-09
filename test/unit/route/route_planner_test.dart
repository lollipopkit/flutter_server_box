import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

void main() {
  const sshCred = SshCredential(
    id: 'c-ssh',
    ownerServerId: 's1',
    user: 'root',
    keyIds: ['k1'],
  );
  const monCred = MonitorCredential(
    id: 'c-mon',
    ownerServerId: 's1',
    pwd: 'pw',
  );
  const sharedCred = SshCredential(
    id: 'c-shared',
    name: 'Shared SSH',
    user: 'ops',
  );
  const tsAcc = TailscaleAccount(id: 't1', name: 'homelab');

  RoutePlanner plannerOf({
    List<Node> nodes = const [],
    List<Credential> creds = const [],
    List<TailscaleAccount> accounts = const [],
    Set<String> heldNodes = const {},
    Set<String> heldCreds = const {},
    Set<String> heldAccounts = const {},
    Map<String, String> pendingVias = const {},
    Map<String, Set<String>>? tailscalePeers,
  }) => RoutePlanner(
    nodesById: {for (final n in nodes) n.id: n},
    credentialsById: {for (final c in creds) c.id: c},
    tailscaleAccountsById: {for (final a in accounts) a.id: a},
    heldNodeIds: heldNodes,
    heldCredentialIds: heldCreds,
    heldTailscaleAccountIds: heldAccounts,
    pendingNodeVias: pendingVias,
    tailscalePeersByAccountId: tailscalePeers,
  );

  group('RoutePlanner validation rules', () {
    test('refuses empty routes and no enabled destination on save', () {
      final planner = plannerOf(
        nodes: [
          const SshNode(
            id: 'n1',
            ownerServerId: 's1',
            host: '1.2.3.4',
            credentialId: 'c-ssh',
          ),
        ],
        creds: [sshCred],
      );

      final empty = planner.validate(const Spi(id: 's1', name: 'empty'));
      expect(empty.errors.map((e) => e.kind), [RouteValidationErrorKind.emptyRoutes]);

      final allDisabled = planner.validate(
        const Spi(
          id: 's1',
          name: 'disabled',
          routes: [ServerRoute(nodeId: 'n1', enabled: false)],
        ),
      );
      expect(
        allDisabled.errors.map((e) => e.kind),
        [RouteValidationErrorKind.noEnabledDestination],
      );

      final allowedWhenNotSaving = planner.validate(
        const Spi(
          id: 's1',
          name: 'disabled',
          routes: [ServerRoute(nodeId: 'n1', enabled: false)],
        ),
        requireEnabledDestination: false,
      );
      expect(allowedWhenNotSaving.isValid, isTrue);
    });

    test('refuses non-destination node kinds in Spi.routes', () {
      final planner = plannerOf(
        nodes: const [
          ProxyNode(
            id: 'p1',
            name: 'proxy',
            type: ProxyType.socks5,
            host: '10.0.0.1',
            port: 1080,
          ),
          TailscaleNode(id: 'ts1', name: 'ts', accountId: 't1'),
          TailcatNode(id: 'tc1', ownerServerId: 's1', address: 'tcAAA'),
          CommandNode(id: 'cmd1', ownerServerId: 's1', command: 'nc %h %p'),
        ],
        accounts: [tsAcc],
      );

      for (final id in const ['p1', 'ts1', 'tc1', 'cmd1']) {
        final res = planner.validate(
          Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: id)]),
        );
        expect(
          res.errors.map((e) => e.kind),
          contains(RouteValidationErrorKind.nonDestinationRoute),
          reason: 'node $id must not be accepted as a destination route',
        );
      }
    });

    test('enforces LocalNode sole-enabled and never-a-via rules', () {
      const localNode = LocalNode(id: 'loc', ownerServerId: 's1');
      const sshNode = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: '1.2.3.4',
        credentialId: 'c-ssh',
      );
      const sshViaLocal = SshNode(
        id: 'n2',
        ownerServerId: 's1',
        host: '1.2.3.4',
        credentialId: 'c-ssh',
        via: 'loc',
      );
      final planner = plannerOf(
        nodes: [localNode, sshNode, sshViaLocal],
        creds: [sshCred],
      );

      // Local + disabled SSH is valid.
      final valid = planner.validate(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [
            ServerRoute(nodeId: 'loc', enabled: true),
            ServerRoute(nodeId: 'n1', enabled: false),
          ],
        ),
      );
      expect(valid.isValid, isTrue);

      // Local + enabled SSH is refused.
      final bothEnabled = planner.validate(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [
            ServerRoute(nodeId: 'loc', enabled: true),
            ServerRoute(nodeId: 'n1', enabled: true),
          ],
        ),
      );
      expect(
        bothEnabled.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.localMustBeSoleEnabled),
      );

      // LocalNode as `via` is refused.
      final viaLocal = planner.validate(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [ServerRoute(nodeId: 'n2')],
        ),
      );
      expect(
        viaLocal.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.localAsVia),
      );
    });

    test('refuses TailcatNode and CommandNode as MonitorNode or ProxyNode via', () {
      final planner = plannerOf(
        nodes: [
          const TailcatNode(id: 'tc1', ownerServerId: 's1', address: 'tcAAA'),
          const CommandNode(id: 'cmd1', ownerServerId: 's1', command: 'nc %h %p'),
          MonitorNode(
            id: 'm-tc',
            ownerServerId: 's1',
            url: Uri.parse('https://10.0.0.1:3770'),
            credentialId: 'c-mon',
            via: 'tc1',
          ),
          MonitorNode(
            id: 'm-cmd',
            ownerServerId: 's1',
            url: Uri.parse('https://10.0.0.1:3770'),
            credentialId: 'c-mon',
            via: 'cmd1',
          ),
        ],
        creds: [monCred],
      );

      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'm-tc')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.tailcatOnlyForSsh),
      );
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'm-cmd')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.commandOnlyForSsh),
      );
    });

    test('detects via cycles of length 1, 2, and 3', () {
      final planner = plannerOf(
        nodes: const [
          SshNode(
            id: 'self',
            ownerServerId: 's1',
            host: '10.0.0.1',
            credentialId: 'c-ssh',
            via: 'self',
          ),
          SshNode(
            id: 'a',
            ownerServerId: 's1',
            host: '10.0.0.2',
            credentialId: 'c-ssh',
            via: 'b',
          ),
          SshNode(
            id: 'b',
            ownerServerId: 's1',
            host: '10.0.0.3',
            credentialId: 'c-ssh',
            via: 'c',
          ),
          SshNode(
            id: 'c',
            ownerServerId: 's1',
            host: '10.0.0.4',
            credentialId: 'c-ssh',
            via: 'a',
          ),
        ],
        creds: [sshCred],
      );

      final selfRes = planner.validate(
        const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'self')]),
      );
      expect(
        selfRes.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.viaCycle),
      );

      final triRes = planner.validate(
        const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'a')]),
      );
      final cycleErr = triRes.errors.firstWhere(
        (e) => e.kind == RouteValidationErrorKind.viaCycle,
      );
      expect(cycleErr.cyclePath, ['a', 'b', 'c', 'a']);

      // A synced record with a cycle fails closed on dial: the route stays,
      // blocked, rather than leaving the dial to the next one.
      final dial = planner.candidates(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [ServerRoute(nodeId: 'a'), ServerRoute(nodeId: 'self')],
        ),
      );
      expect(dial.map((c) => c.route.nodeId), ['a', 'self']);
      expect(dial.every((c) => c.isPending), isTrue);

      // A synced route pointing to a hop node fails closed even when filtering
      // by allowedDestinations, and invalid hop kinds (e.g. Monitor via Command)
      // fail closed as pending candidates too.
      final invalidPlanner = plannerOf(
        nodes: [
          const ProxyNode(
            id: 'p-hop',
            name: 'Hop',
            type: ProxyType.socks5,
            host: '10.0.0.9',
            port: 1080,
          ),
          const CommandNode(id: 'cmd', ownerServerId: 's1', command: 'nc %h %p'),
          MonitorNode(
            id: 'm-bad',
            ownerServerId: 's1',
            url: Uri.parse('https://10.0.0.1:3770'),
            credentialId: 'c-mon',
            via: 'cmd',
          ),
        ],
        creds: const [MonitorCredential(id: 'c-mon', ownerServerId: 's1')],
      );
      final sshFiltered = invalidPlanner.candidates(
        const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'p-hop')]),
        allowed: const {NodeKind.ssh},
      );
      expect(sshFiltered, hasLength(1));
      expect(sshFiltered.single.isPending, isTrue);

      final monFiltered = invalidPlanner.candidates(
        const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'm-bad')]),
        allowed: const {NodeKind.monitor},
      );
      expect(monFiltered, hasLength(1));
      expect(monFiltered.single.isPending, isTrue);
    });

    test('detects missing, held, pending, and mismatched-kind references', () {
      final planner = plannerOf(
        nodes: const [
          SshNode(
            id: 'missing-cred',
            ownerServerId: 's1',
            host: '10.0.0.1',
            credentialId: 'no-cred',
          ),
          SshNode(
            id: 'wrong-cred',
            ownerServerId: 's1',
            host: '10.0.0.2',
            credentialId: 'c-mon',
          ),
          SshNode(
            id: 'via-held',
            ownerServerId: 's1',
            host: '10.0.0.3',
            credentialId: 'c-ssh',
            via: 'held-hop',
          ),
          SshNode(
            id: 'pending-via',
            ownerServerId: 's1',
            host: '10.0.0.4',
            credentialId: 'c-ssh',
          ),
          TailscaleNode(id: 'ts-no-acc', name: 'ts', accountId: 'missing-acc'),
          SshNode(
            id: 'via-ts-missing',
            ownerServerId: 's1',
            host: '10.0.0.5',
            credentialId: 'c-ssh',
            via: 'ts-no-acc',
          ),
        ],
        creds: [sshCred, monCred],
        heldNodes: {'held-hop'},
        pendingVias: {'pending-via': 'p-future'},
      );

      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'missing-cred')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.missingCredential),
      );
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'wrong-cred')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.credentialKindMismatch),
      );
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'via-held')],
              ),
            )
            .hasPendingReference,
        isTrue,
      );
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'pending-via')],
              ),
            )
            .hasPendingReference,
        isTrue,
      );
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'via-ts-missing')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.missingTailscaleAccount),
      );
    });

    test('enforces ownership rules (shared never references owned; cross-server only destination nodes)', () {
      const otherSshCred = SshCredential(
        id: 'c-other',
        ownerServerId: 's2',
        user: 'root',
      );
      const otherDest = SshNode(
        id: 'other-dest',
        ownerServerId: 's2',
        host: '10.0.0.2',
        credentialId: 'c-other',
      );
      const otherProxy = ProxyNode(
        id: 'other-proxy',
        ownerServerId: 's2',
        type: ProxyType.socks5,
        host: '10.0.0.9',
        port: 1080,
      );
      const sharedRefOwned = SshNode(
        id: 'shared-bad',
        name: 'Shared Bad',
        host: '10.0.0.5',
        credentialId: 'c-shared',
        via: 'other-dest',
      );
      const ownedViaOtherDest = SshNode(
        id: 'ok-jump',
        ownerServerId: 's1',
        host: '10.0.0.6',
        credentialId: 'c-ssh',
        via: 'other-dest',
      );
      const ownedViaOtherProxy = SshNode(
        id: 'bad-jump',
        ownerServerId: 's1',
        host: '10.0.0.7',
        credentialId: 'c-ssh',
        via: 'other-proxy',
      );
      const ownedUsingOtherCred = SshNode(
        id: 'bad-cred-owner',
        ownerServerId: 's1',
        host: '10.0.0.8',
        credentialId: 'c-other',
      );

      final planner = plannerOf(
        nodes: const [
          otherDest,
          otherProxy,
          sharedRefOwned,
          ownedViaOtherDest,
          ownedViaOtherProxy,
          ownedUsingOtherCred,
        ],
        creds: const [sshCred, sharedCred, otherSshCred],
      );

      // Owned node hopping through another server's owned SSH destination is allowed.
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'ok-jump')],
              ),
            )
            .isValid,
        isTrue,
      );

      // Shared node referencing an owned node is refused.
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'shared-bad')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.invalidOwnership),
      );

      // Owned node referencing another server's owned ProxyNode is refused.
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'bad-jump')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.invalidOwnership),
      );

      // Owned node referencing another server's owned credential is refused.
      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'bad-cred-owner')],
              ),
            )
            .errors
            .map((e) => e.kind),
        contains(RouteValidationErrorKind.invalidOwnership),
      );
    });
  });

  group('RoutePlanner warnings', () {
    test('warns when via depth exceeds 8 without rejecting save', () {
      // 9 hops -> depth 9 > 8
      final nodes = <Node>[
        const SshNode(
          id: 'h0',
          ownerServerId: 's1',
          host: '10.0.0.0',
          credentialId: 'c-ssh',
        ),
        for (var i = 1; i <= 9; i++)
          SshNode(
            id: 'h$i',
            ownerServerId: 's1',
            host: '10.0.0.$i',
            credentialId: 'c-ssh',
            via: 'h${i - 1}',
          ),
      ];
      final planner = plannerOf(nodes: nodes, creds: [sshCred]);

      final res = planner.validate(
        const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'h9')]),
      );
      expect(res.isValid, isTrue);
      expect(res.warnings, hasLength(1));
      expect(res.warnings.single.kind, RouteValidationWarningKind.excessiveViaDepth);
      expect(res.warnings.single.depth, 9);
    });

    test('warns on direct tailnet destination (100.64/10, fd7a:115c:a1e0::/48, *.ts.net)', () {
      final planner = plannerOf(
        nodes: const [
          SshNode(
            id: 'ts-v4',
            ownerServerId: 's1',
            host: '100.100.1.5',
            credentialId: 'c-ssh',
          ),
          SshNode(
            id: 'ts-v6',
            ownerServerId: 's1',
            host: 'fd7a:115c:a1e0::1',
            credentialId: 'c-ssh',
          ),
          SshNode(
            id: 'ts-dns',
            ownerServerId: 's1',
            host: 'pve.example.ts.net',
            credentialId: 'c-ssh',
          ),
          TailscaleNode(id: 'ts-hop', name: 'homelab', accountId: 't1'),
          SshNode(
            id: 'ts-via',
            ownerServerId: 's1',
            host: '100.100.1.5',
            credentialId: 'c-ssh',
            via: 'ts-hop',
          ),
        ],
        creds: [sshCred],
        accounts: [tsAcc],
      );

      for (final id in const ['ts-v4', 'ts-v6', 'ts-dns']) {
        final res = planner.validate(
          Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: id)]),
        );
        expect(res.isValid, isTrue);
        expect(
          res.warnings.map((w) => w.kind),
          contains(RouteValidationWarningKind.tailnetWithoutTailscaleOrHop),
        );
      }

      // With a TailscaleNode hop, no tailnetWithoutTailscaleOrHop warning.
      final withHop = planner.validate(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [ServerRoute(nodeId: 'ts-via')],
        ),
      );
      expect(withHop.warnings, isEmpty);
    });

    test('warns when TailscaleNode next address is not among account peers', () {
      final planner = plannerOf(
        nodes: const [
          TailscaleNode(id: 'ts-hop', name: 'homelab', accountId: 't1'),
          SshNode(
            id: 'in-peers',
            ownerServerId: 's1',
            host: '100.64.0.10',
            credentialId: 'c-ssh',
            via: 'ts-hop',
          ),
          SshNode(
            id: 'not-in-peers',
            ownerServerId: 's1',
            host: '10.0.0.99',
            credentialId: 'c-ssh',
            via: 'ts-hop',
          ),
        ],
        creds: [sshCred],
        accounts: [tsAcc],
        tailscalePeers: {
          't1': {'100.64.0.10', 'box.tail.ts.net'},
        },
      );

      expect(
        planner
            .validate(
              const Spi(
                id: 's1',
                name: 's1',
                routes: [ServerRoute(nodeId: 'in-peers')],
              ),
            )
            .warnings,
        isEmpty,
      );

      final res = planner.validate(
        const Spi(
          id: 's1',
          name: 's1',
          routes: [ServerRoute(nodeId: 'not-in-peers')],
        ),
      );
      expect(res.isValid, isTrue);
      expect(
        res.warnings.map((w) => w.kind),
        [RouteValidationWarningKind.tailscaleTargetNotInPeers],
      );
    });
  });

  group('RoutePlanner candidates and RouteGraph snapshot', () {
    test('orders candidates with preferNodeId and allowed filter, and round-trips RouteGraph JSON', () {
      final monNode = MonitorNode(
        id: 'm1',
        ownerServerId: 's1',
        url: Uri.parse('https://10.0.0.1:3770'),
        credentialId: 'c-mon',
      );
      const ssh1 = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: '10.0.0.1',
        credentialId: 'c-ssh',
        via: 'p1',
      );
      const ssh2 = SshNode(
        id: 'n2',
        ownerServerId: 's1',
        host: 'pub.example.com',
        port: 2222,
        credentialId: 'c-ssh',
      );
      const proxy = ProxyNode(
        id: 'p1',
        name: 'Office SOCKS',
        type: ProxyType.socks5,
        host: '192.0.2.1',
        port: 1080,
      );
      final spi = const Spi(
        id: 's1',
        name: 'srv',
        dialMode: DialMode.race,
        routes: [
          ServerRoute(nodeId: 'm1'),
          ServerRoute(nodeId: 'n1'),
          ServerRoute(nodeId: 'n2'),
        ],
      );

      final planner = plannerOf(
        nodes: [monNode, ssh1, ssh2, proxy],
        creds: [sshCred, monCred],
      );

      final all = planner.candidates(spi);
      expect(all.map((c) => c.destination.id), ['m1', 'n1', 'n2']);
      expect(all[1].chain.map((n) => n.id), ['n1', 'p1']);

      final preferred = planner.candidates(spi, preferNodeId: 'n2');
      expect(preferred.map((c) => c.destination.id), ['n2', 'm1', 'n1']);

      final sshOnly = planner.candidates(spi, allowed: {NodeKind.ssh});
      expect(sshOnly.map((c) => c.destination.id), ['n1', 'n2']);

      final snapshot = planner.snapshot(
        spi,
        privateKeysById: {
          'k1': const PrivateKeyInfo(id: 'k1', name: 'id_ed25519', key: 'PEM'),
        },
        knownHostFingerprints: {
          'n1::ssh-ed25519': 'SHA256:aaa',
          'other::ssh-ed25519': 'SHA256:bbb',
        },
      );
      final decoded = RouteGraph.fromJson(snapshot.toJson());
      expect(decoded.serverId, 's1');
      expect(decoded.dialMode, DialMode.race);
      expect(decoded.nodes.keys, unorderedEquals(['m1', 'n1', 'n2', 'p1']));
      expect(decoded.credentials.keys, unorderedEquals(['c-ssh', 'c-mon']));
      expect(decoded.privateKeys.keys, ['k1']);
      expect(decoded.knownHostFingerprints, {'n1::ssh-ed25519': 'SHA256:aaa'});
    });
  });
}
