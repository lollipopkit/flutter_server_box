import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/view/page/server/edit/route_batch_apply.dart';
import 'package:server_box/view/page/server/edit/route_canvas_layout.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';

void main() {
  group('RouteCanvasLayout', () {
    test('empty routes draws only This device anchor at column 0', () {
      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [],
        nodesById: const {},
      );
      expect(layout.vertices, hasLength(1));
      expect(layout.vertices.single.isDeviceAnchor, isTrue);
      expect(layout.vertices.single.column, 0);
      expect(layout.edges, isEmpty);
    });

    test('converging routes draw shared hops once and align destinations in priority order', () {
      const proxy = ProxyNode(
        id: 'proxy-1',
        name: 'CorpSOCKS',
        type: ProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      const bastionA = SshNode(
        id: 'bastion-a',
        name: 'Bastion A',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-shared',
        via: 'proxy-1',
      );
      const bastionB = SshNode(
        id: 'bastion-b',
        ownerServerId: 'srv-1',
        host: '10.20.0.5',
        port: 22,
        credentialId: 'c-owned',
        via: 'bastion-a',
      );
      final destMon = MonitorNode(
        id: 'dest-mon',
        ownerServerId: 'srv-1',
        url: Uri.parse('https://10.30.0.9:3770'),
        credentialId: 'c-mon',
        via: 'bastion-a',
      );
      const destSsh = SshNode(
        id: 'dest-ssh',
        ownerServerId: 'srv-1',
        host: '10.30.0.9',
        port: 22,
        credentialId: 'c-owned',
        via: 'bastion-b',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [
          ServerRoute(nodeId: 'dest-mon', enabled: true),
          ServerRoute(nodeId: 'dest-ssh', enabled: true),
        ],
        nodesById: {
          'proxy-1': proxy,
          'bastion-a': bastionA,
          'bastion-b': bastionB,
          'dest-mon': destMon,
          'dest-ssh': destSsh,
        },
      );

      // Shared hops appear once each.
      expect(layout.vertices.where((v) => v.id == 'proxy-1'), hasLength(1));
      expect(layout.vertices.where((v) => v.id == 'bastion-a'), hasLength(1));

      // Shared edge (proxy-1 -> bastion-a) appears once and carries both routes.
      final sharedEdge = layout.edges.singleWhere(
        (e) => e.fromId == 'proxy-1' && e.toId == 'bastion-a',
      );
      expect(sharedEdge.routeIndices, [0, 1]);

      // Columns increase left-to-right, and pure destinations align at rightmost column.
      final dev = layout.vertexOf(RouteCanvasLayout.deviceNodeId)!;
      final pV = layout.vertexOf('proxy-1')!;
      final aV = layout.vertexOf('bastion-a')!;
      final bV = layout.vertexOf('bastion-b')!;
      final monV = layout.vertexOf('dest-mon')!;
      final sshV = layout.vertexOf('dest-ssh')!;

      expect(dev.column, 0);
      expect(pV.column, 1);
      expect(aV.column, 2);
      expect(bV.column, 3);
      expect(monV.column, 4);
      expect(sshV.column, 4);
      expect(monV.rect.top, lessThan(sshV.rect.top));
    });

    test('Tailscale, Tailcat, and Command nodes are device-only and non-rewireable', () {
      const ts = TailscaleNode(id: 'ts-1', name: 'Corp', accountId: 'acc-1');
      const tc = TailcatNode(
        id: 'tc-1',
        ownerServerId: 'srv-1',
        address: 'tc123',
      );
      const cmd = CommandNode(
        id: 'cmd-1',
        ownerServerId: 'srv-1',
        command: 'nc %h %p',
      );
      const d1 = SshNode(
        id: 'd1',
        ownerServerId: 'srv-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        via: 'ts-1',
      );
      const d2 = SshNode(
        id: 'd2',
        ownerServerId: 'srv-1',
        host: 'tailcat',
        port: 22,
        credentialId: 'c1',
        via: 'tc-1',
      );
      const d3 = SshNode(
        id: 'd3',
        ownerServerId: 'srv-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        via: 'cmd-1',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [
          ServerRoute(nodeId: 'd1'),
          ServerRoute(nodeId: 'd2'),
          ServerRoute(nodeId: 'd3'),
        ],
        nodesById: {
          'ts-1': ts,
          'tc-1': tc,
          'cmd-1': cmd,
          'd1': d1,
          'd2': d2,
          'd3': d3,
        },
      );

      for (final id in ['ts-1', 'tc-1', 'cmd-1']) {
        final v = layout.vertexOf(id)!;
        expect(v.column, 1);
        expect(v.isDeviceOnly, isTrue);
        expect(v.canRewireVia, isFalse);
      }
      expect(layout.vertexOf('d1')!.canRewireVia, isTrue);
      expect(RouteCanvasLayout.canHopCarry(NodeKind.tailcat, NodeKind.monitor), isFalse);
      expect(RouteCanvasLayout.canHopCarry(NodeKind.command, NodeKind.monitor), isFalse);
      expect(RouteCanvasLayout.canHopCarry(NodeKind.tailcat, NodeKind.ssh), isTrue);
      expect(RouteCanvasLayout.canHopCarry(NodeKind.tailscale, NodeKind.monitor), isTrue);
    });

    test('handles pending via, pending proxy cred, missing nodes, and cycles without hanging', () {
      const cyclicA = SshNode(
        id: 'cyc-a',
        ownerServerId: 'srv-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-b',
      );
      const cyclicB = SshNode(
        id: 'cyc-b',
        ownerServerId: 'srv-1',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-a',
      );
      const pendProxy = ProxyNode(
        id: 'p-pend',
        name: 'P',
        type: ProxyType.http,
        host: 'proxy.local',
        port: 8080,
      );
      const viaPend = SshNode(
        id: 'd-pend',
        ownerServerId: 'srv-1',
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c1',
        via: 'p-pend',
      );
      const viaPendingSync = SshNode(
        id: 'd-sync',
        ownerServerId: 'srv-1',
        host: '10.0.0.4',
        port: 22,
        credentialId: 'c1',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [
          ServerRoute(nodeId: 'cyc-a'),
          ServerRoute(nodeId: 'd-pend'),
          ServerRoute(nodeId: 'd-sync'),
        ],
        nodesById: const {
          'cyc-a': cyclicA,
          'cyc-b': cyclicB,
          'p-pend': pendProxy,
          'd-pend': viaPend,
          'd-sync': viaPendingSync,
        },
        pendingNodeVias: const {'d-sync': 'ghost-hop'},
        pendingNodeCreds: const {'p-pend': 'ghost-cred'},
      );

      expect(layout.vertexOf('cyc-a')!.hasCycle, isTrue);
      expect(layout.vertexOf('p-pend')!.isPending, isTrue);
      expect(layout.vertexOf('ghost-hop')!.isMissing, isTrue);
      expect(layout.vertexOf('ghost-hop')!.isPending, isTrue);
    });

    test('forbids rewiring foreign-owned hops and spawning from foreign private proxies, and distinguishes missing vs pending via', () {
      const foreignProxy = ProxyNode(
        id: 'p-foreign',
        ownerServerId: 'bastion-a',
        type: ProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      const foreignBastion = SshNode(
        id: 'n-bastion',
        ownerServerId: 'bastion-a',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-bastion',
        via: 'p-foreign',
      );
      const ownedDest = SshNode(
        id: 'n-dest',
        ownerServerId: 'srv-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-1',
        via: 'n-bastion',
      );
      const missingViaDest = SshNode(
        id: 'n-missing-via',
        ownerServerId: 'srv-1',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c-1',
        via: 'deleted-hop',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [
          ServerRoute(nodeId: 'n-dest'),
          ServerRoute(nodeId: 'n-missing-via'),
        ],
        nodesById: const {
          'p-foreign': foreignProxy,
          'n-bastion': foreignBastion,
          'n-dest': ownedDest,
          'n-missing-via': missingViaDest,
        },
      );

      expect(layout.vertexOf('n-bastion')!.canRewireVia, isFalse);
      expect(layout.vertexOf('n-bastion')!.canSpawnDownstreamRoute, isTrue);
      expect(layout.vertexOf('p-foreign')!.canRewireVia, isFalse);
      expect(layout.vertexOf('p-foreign')!.canSpawnDownstreamRoute, isFalse);
      expect(layout.vertexOf('deleted-hop')!.isMissing, isTrue);
      expect(layout.vertexOf('deleted-hop')!.isPending, isFalse);
    });

    test('marks every vertex in a multi-node cycle, excludes lead-in, and blocks spawning from cycle nodes', () {
      const a = SshNode(
        id: 'cyc-a',
        ownerServerId: 'srv-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-b',
      );
      const b = SshNode(
        id: 'cyc-b',
        ownerServerId: 'srv-1',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-c',
      );
      const c = SshNode(
        id: 'cyc-c',
        ownerServerId: 'srv-1',
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-a',
      );
      const leadIn = SshNode(
        id: 'lead-d',
        ownerServerId: 'srv-1',
        host: '10.0.0.4',
        port: 22,
        credentialId: 'c1',
        via: 'cyc-a',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-1',
        routes: const [ServerRoute(nodeId: 'lead-d')],
        nodesById: const {
          'lead-d': leadIn,
          'cyc-a': a,
          'cyc-b': b,
          'cyc-c': c,
        },
      );

      expect(layout.vertexOf('lead-d')!.hasCycle, isFalse);
      expect(layout.vertexOf('lead-d')!.inCyclicChain, isTrue);
      expect(layout.vertexOf('lead-d')!.canSpawnDownstreamRoute, isFalse);
      expect(layout.vertexOf('lead-d')!.canRewireVia, isTrue);
      for (final id in ['cyc-a', 'cyc-b', 'cyc-c']) {
        final v = layout.vertexOf(id)!;
        expect(v.hasCycle, isTrue, reason: '$id is on the cycle');
        expect(v.canSpawnDownstreamRoute, isFalse);
        expect(v.canRewireVia, isTrue);
      }
    });

    test('converges identical pure destinations into one card with distributed incoming ports (#2156)', () {
      const bastion = SshNode(
        id: 'hop-bastion',
        name: 'Bastion',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-bastion',
      );
      const httpProxy = ProxyNode(
        id: 'hop-http',
        name: 'test-http',
        type: ProxyType.http,
        host: '127.0.0.1',
        port: 18081,
      );
      const tsNode = TailscaleNode(
        id: 'hop-ts',
        name: 'test-a',
        accountId: 'acc-a',
      );
      const tsJump = SshNode(
        id: 'hop-ts-jump',
        ownerServerId: 'peer-a',
        host: '100.64.0.2',
        port: 22,
        credentialId: 'c-peer-a',
        via: 'hop-ts',
      );

      // Four routes all targeting the same SSH endpoint + credential via
      // different hop chains.
      const d1 = SshNode(
        id: 'd-direct',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
      );
      const d2 = SshNode(
        id: 'd-bastion',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-bastion',
      );
      const d3 = SshNode(
        id: 'd-proxy',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-http',
      );
      const d4 = SshNode(
        id: 'd-ts-jump',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-ts-jump',
      );
      // Distinct credential on the same host must NOT merge.
      const dOtherCred = SshNode(
        id: 'd-other-cred',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-other',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-priv',
        routes: const [
          ServerRoute(nodeId: 'd-direct', enabled: true),
          ServerRoute(nodeId: 'd-bastion', enabled: true),
          ServerRoute(nodeId: 'd-proxy', enabled: false),
          ServerRoute(nodeId: 'd-ts-jump', enabled: true),
          ServerRoute(nodeId: 'd-other-cred', enabled: true),
        ],
        nodesById: const {
          'hop-bastion': bastion,
          'hop-http': httpProxy,
          'hop-ts': tsNode,
          'hop-ts-jump': tsJump,
          'd-direct': d1,
          'd-bastion': d2,
          'd-proxy': d3,
          'd-ts-jump': d4,
          'd-other-cred': dOtherCred,
        },
      );

      final destVertices = layout.vertices.where((v) => v.isDestination).toList();
      expect(destVertices, hasLength(2));

      final converged = layout.vertexOf('d-direct')!;
      expect(converged.isConverged, isTrue);
      expect(
        converged.memberNodeIds,
        ['d-direct', 'd-bastion', 'd-proxy', 'd-ts-jump'],
      );
      expect(converged.routeIndicesAtDestination, [0, 1, 2, 3]);
      expect(converged.canSpawnDownstreamRoute, isFalse);
      // Lookup by any converged member node ID resolves to the converged card.
      for (final memberId in converged.memberNodeIds) {
        expect(layout.vertexOf(memberId)?.id, converged.id);
      }

      // Separate credential stays on its own card.
      final other = layout.vertexOf('d-other-cred')!;
      expect(other.id, isNot(converged.id));

      // Identical owned credentials with distinct UUIDs still converge when
      // credsById is provided, while differing credentials stay separate.
      final uuidCredLayout = RouteCanvasLayout.compute(
        serverId: 'srv-priv',
        routes: const [
          ServerRoute(nodeId: 'd-1'),
          ServerRoute(nodeId: 'd-2'),
          ServerRoute(nodeId: 'd-diff'),
        ],
        nodesById: const {
          'd-1': SshNode(
            id: 'd-1',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-uuid-1',
          ),
          'd-2': SshNode(
            id: 'd-2',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-uuid-2',
            via: 'hop-bastion',
          ),
          'd-diff': SshNode(
            id: 'd-diff',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-uuid-3',
          ),
          'hop-bastion': bastion,
        },
        credsById: const {
          'c-uuid-1': rc.SshCredential(
            id: 'c-uuid-1',
            ownerServerId: 'srv-priv',
            user: 'testuser',
            pwd: 'pw',
          ),
          'c-uuid-2': rc.SshCredential(
            id: 'c-uuid-2',
            ownerServerId: 'srv-priv',
            user: 'testuser',
            pwd: 'pw',
          ),
          'c-uuid-3': rc.SshCredential(
            id: 'c-uuid-3',
            ownerServerId: 'srv-priv',
            user: 'testuser',
            pwd: 'other',
          ),
        },
      );
      expect(uuidCredLayout.vertexOf('d-1')?.id, uuidCredLayout.vertexOf('d-2')?.id);
      expect(
        uuidCredLayout.vertexOf('d-diff')?.id,
        isNot(uuidCredLayout.vertexOf('d-1')?.id),
      );

      // Distinct certSha256, controlPath, alias, or foreign credential owner
      // must never converge.
      final guardedLayout = RouteCanvasLayout.compute(
        serverId: 'srv-priv',
        routes: const [
          ServerRoute(nodeId: 'm-1'),
          ServerRoute(nodeId: 'm-2'),
          ServerRoute(nodeId: 's-cp-1'),
          ServerRoute(nodeId: 's-cp-2'),
          ServerRoute(nodeId: 's-alias-1'),
          ServerRoute(nodeId: 's-alias-2'),
          ServerRoute(nodeId: 's-owned-cred'),
          ServerRoute(nodeId: 's-foreign-cred'),
        ],
        nodesById: {
          'm-1': MonitorNode(
            id: 'm-1',
            ownerServerId: 'srv-priv',
            url: Uri.parse('https://172.31.20.10:3770'),
            credentialId: 'cm-1',
            certSha256: 'aa:bb',
          ),
          'm-2': MonitorNode(
            id: 'm-2',
            ownerServerId: 'srv-priv',
            url: Uri.parse('https://172.31.20.10:3770'),
            credentialId: 'cm-2',
            certSha256: 'cc:dd',
          ),
          's-cp-1': const SshNode(
            id: 's-cp-1',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-same',
            controlPath: '/tmp/a.sock',
          ),
          's-cp-2': const SshNode(
            id: 's-cp-2',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-same',
            controlPath: '/tmp/b.sock',
          ),
          's-alias-1': const SshNode(
            id: 's-alias-1',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-same',
            alias: 'host-a',
          ),
          's-alias-2': const SshNode(
            id: 's-alias-2',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-same',
            alias: 'host-b',
          ),
          's-owned-cred': const SshNode(
            id: 's-owned-cred',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-same',
          ),
          's-foreign-cred': const SshNode(
            id: 's-foreign-cred',
            ownerServerId: 'srv-priv',
            host: '172.31.20.10',
            port: 22,
            credentialId: 'c-foreign',
          ),
        },
        credsById: const {
          'cm-1': rc.MonitorCredential(
            id: 'cm-1',
            ownerServerId: 'srv-priv',
            pwd: 'pw',
          ),
          'cm-2': rc.MonitorCredential(
            id: 'cm-2',
            ownerServerId: 'srv-priv',
            pwd: 'pw',
          ),
          'c-same': rc.SshCredential(
            id: 'c-same',
            ownerServerId: 'srv-priv',
            user: 'u',
            pwd: 'pw',
          ),
          'c-foreign': rc.SshCredential(
            id: 'c-foreign',
            ownerServerId: 'srv-other',
            user: 'u',
            pwd: 'pw',
          ),
        },
      );
      expect(guardedLayout.vertexOf('m-1')?.id, isNot(guardedLayout.vertexOf('m-2')?.id));
      expect(
        guardedLayout.vertexOf('s-cp-1')?.id,
        isNot(guardedLayout.vertexOf('s-cp-2')?.id),
      );
      expect(
        guardedLayout.vertexOf('s-alias-1')?.id,
        isNot(guardedLayout.vertexOf('s-alias-2')?.id),
      );
      expect(
        guardedLayout.vertexOf('s-foreign-cred')?.id,
        isNot(guardedLayout.vertexOf('s-owned-cred')?.id),
      );
      expect(other.isConverged, isFalse);

      // Shared node and Monitor URLs with distinct queries must never converge.
      const sharedSameAddr = SshNode(
        id: 'shared-priv',
        name: 'Shared Priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
      );
      final monQ1 = MonitorNode(
        id: 'mon-q1',
        ownerServerId: 'srv-priv',
        url: Uri.parse('https://172.31.20.10:3770?a=1'),
        credentialId: 'c-mon',
      );
      final monQ2 = MonitorNode(
        id: 'mon-q2',
        ownerServerId: 'srv-priv',
        url: Uri.parse('https://172.31.20.10:3770?a=2'),
        credentialId: 'c-mon',
      );
      final guardLayout = RouteCanvasLayout.compute(
        serverId: 'srv-priv',
        routes: const [
          ServerRoute(nodeId: 'd-direct'),
          ServerRoute(nodeId: 'shared-priv'),
          ServerRoute(nodeId: 'mon-q1'),
          ServerRoute(nodeId: 'mon-q2'),
        ],
        nodesById: {
          'd-direct': d1,
          'shared-priv': sharedSameAddr,
          'mon-q1': monQ1,
          'mon-q2': monQ2,
        },
      );
      expect(guardLayout.vertices.where((v) => v.isDestination), hasLength(4));

      // Four distinct incoming edges arrive at spread Y ports on the left edge.
      final incoming = layout.edges
          .where((e) => e.toId == converged.id)
          .toList()
        ..sort((a, b) => a.end.dy.compareTo(b.end.dy));
      expect(incoming, hasLength(4));
      for (var i = 0; i < incoming.length; i++) {
        expect(incoming[i].end.dx, closeTo(converged.rect.left, 0.01));
        expect(incoming[i].end.dy, greaterThan(converged.rect.top));
        expect(incoming[i].end.dy, lessThan(converged.rect.bottom));
        if (i > 0) {
          expect(incoming[i].end.dy, greaterThan(incoming[i - 1].end.dy));
        }
      }
      // Disabled route #3 keeps enabled == false on its incoming edge while the
      // converged card stays enabled because routes #1/#2/#4 are enabled.
      final proxyEdge = incoming.singleWhere((e) => e.fromId == 'hop-http');
      expect(proxyEdge.enabled, isFalse);
      expect(proxyEdge.routeIndices, [2]);
      expect(converged.enabled, isTrue);
    });

    test('routes cross-column edges through dedicated bypass lanes without intersecting intermediate cards (#2155)', () {
      const bastion = SshNode(
        id: 'hop-bastion',
        name: 'Bastion',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-bastion',
      );
      const httpProxy = ProxyNode(
        id: 'hop-http',
        name: 'test-http',
        type: ProxyType.http,
        host: '127.0.0.1',
        port: 18081,
      );
      const tsNode = TailscaleNode(
        id: 'hop-ts',
        name: 'test-a',
        accountId: 'acc-a',
      );
      const tsJump = SshNode(
        id: 'hop-ts-jump',
        ownerServerId: 'peer-a',
        host: '100.64.0.2',
        port: 22,
        credentialId: 'c-peer-a',
        via: 'hop-ts',
      );
      const d1 = SshNode(
        id: 'd-direct',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
      );
      const d2 = SshNode(
        id: 'd-bastion',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-bastion',
      );
      const d3 = SshNode(
        id: 'd-proxy',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-http',
      );
      const d4 = SshNode(
        id: 'd-ts-jump',
        ownerServerId: 'srv-priv',
        host: '172.31.20.10',
        port: 22,
        credentialId: 'c-priv',
        via: 'hop-ts-jump',
      );

      final layout = RouteCanvasLayout.compute(
        serverId: 'srv-priv',
        routes: const [
          ServerRoute(nodeId: 'd-direct'),
          ServerRoute(nodeId: 'd-bastion'),
          ServerRoute(nodeId: 'd-proxy'),
          ServerRoute(nodeId: 'd-ts-jump'),
        ],
        nodesById: const {
          'hop-bastion': bastion,
          'hop-http': httpProxy,
          'hop-ts': tsNode,
          'hop-ts-jump': tsJump,
          'd-direct': d1,
          'd-bastion': d2,
          'd-proxy': d3,
          'd-ts-jump': d4,
        },
      );

      final dest = layout.vertexOf('d-direct')!;
      expect(dest.column, 3);

      // Direct edge skips columns 1 and 2 -> 2 pairs (4 waypoints).
      final directEdge = layout.edges.singleWhere(
        (e) => e.fromId == RouteCanvasLayout.deviceNodeId && e.toId == dest.id,
      );
      expect(directEdge.waypoints, hasLength(4));

      // Bastion & proxy edges skip column 2 -> 1 pair (2 waypoints) each.
      final bastionEdge = layout.edges.singleWhere(
        (e) => e.fromId == 'hop-bastion' && e.toId == dest.id,
      );
      expect(bastionEdge.waypoints, hasLength(2));

      // Dense path sampling: NO point along ANY edge may enter any
      // intermediate vertex card's bounding rect, and all points stay in bounds.
      for (final edge in layout.edges) {
        final path = RouteCanvasLayout.buildEdgePath(edge);
        final otherCards = [
          for (final v in layout.vertices)
            if (v.id != edge.fromId && v.id != edge.toId) v,
        ];
        for (final metric in path.computeMetrics()) {
          for (var d = 0.0; d <= metric.length; d += 4.0) {
            final pt = metric.getTangentForOffset(d)!.position;
            expect(pt.dx, inInclusiveRange(0.0, layout.size.width));
            expect(pt.dy, inInclusiveRange(0.0, layout.size.height));
            for (final card in otherCards) {
              expect(
                card.rect.contains(pt),
                isFalse,
                reason:
                    'edge ${edge.fromId}->${edge.toId} crossed card ${card.id} '
                    '(${card.rect}) at $pt',
              );
            }
          }
        }
      }
    });
  });

  group('buildRouteBatchPlans (Scenario S3)', () {
    test('substitutes target endpoints and credentials while sharing hops, and skips cycles/mismatches', () {
      const tsAcc = TailscaleAccount(id: 'ts-1', name: 'CorpNet');
      const pendingTs = TailscaleNode(
        id: '__pending_ts_ts-1',
        name: 'CorpNet',
        accountId: 'ts-1',
      );
      const bastionCred = rc.SshCredential(
        id: 'c-bastion',
        ownerServerId: 'bastion-a',
        user: 'ops',
      );
      const bastionNode = SshNode(
        id: 'n-bastion',
        ownerServerId: 'bastion-a',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-bastion',
      );

      // Source web-01: direct + via bastion-a + via Tailscale(ts-1) to 10.0.0.1:22
      const srcCred = rc.SshCredential(
        id: 'c-web1',
        ownerServerId: 'web-01',
        user: 'root',
      );
      const srcDirect = SshNode(
        id: 'n-web1-direct',
        ownerServerId: 'web-01',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-web1',
      );
      const srcBastion = SshNode(
        id: 'n-web1-bastion',
        ownerServerId: 'web-01',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-web1',
        via: 'n-bastion',
      );
      const srcTs = SshNode(
        id: 'n-web1-ts',
        ownerServerId: 'web-01',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-web1',
        via: '__pending_ts_ts-1',
      );
      const sourceDraft = RouteDraftState(
        routes: [
          ServerRoute(nodeId: 'n-web1-direct'),
          ServerRoute(nodeId: 'n-web1-bastion'),
          ServerRoute(nodeId: 'n-web1-ts'),
        ],
        ownedNodes: {
          'n-web1-direct': srcDirect,
          'n-web1-bastion': srcBastion,
          'n-web1-ts': srcTs,
        },
        ownedCredentials: {'c-web1': srcCred},
        pendingTailscaleNodes: {'__pending_ts_ts-1': pendingTs},
        dialMode: DialMode.race,
      );

      // Target web-02 (10.0.0.2:2222, custom user deploy)
      const web2Cred = rc.SshCredential(
        id: 'c-web2',
        ownerServerId: 'web-02',
        user: 'deploy',
      );
      const web2Node = SshNode(
        id: 'n-web2',
        ownerServerId: 'web-02',
        host: '10.0.0.2',
        port: 2222,
        credentialId: 'c-web2',
      );
      const web2 = Spi(
        id: 'web-02',
        name: 'web-02',
        routes: [ServerRoute(nodeId: 'n-web2')],
      );

      // Target bastion-a (owns n-bastion -> would self-cycle)
      const bastionSrv = Spi(
        id: 'bastion-a',
        name: 'bastion-a',
        routes: [ServerRoute(nodeId: 'n-bastion')],
      );

      // Target mon-only (Monitor only -> no SSH address to preserve)
      const monCred = rc.MonitorCredential(
        id: 'c-mon',
        ownerServerId: 'mon-only',
        pwd: 'pw',
      );
      final monNode = MonitorNode(
        id: 'n-mon',
        ownerServerId: 'mon-only',
        url: Uri.parse('https://10.0.0.80:3770'),
        credentialId: 'c-mon',
      );
      const monSrv = Spi(
        id: 'mon-only',
        name: 'mon-only',
        routes: [ServerRoute(nodeId: 'n-mon')],
      );

      final storeNodes = <String, Node>{
        'n-bastion': bastionNode,
        'n-web2': web2Node,
        'n-mon': monNode,
      };
      final storeCreds = <String, rc.Credential>{
        'c-bastion': bastionCred,
        'c-web2': web2Cred,
        'c-mon': monCred,
      };
      final basePlanner = RoutePlanner(
        nodesById: storeNodes,
        credentialsById: storeCreds,
        tailscaleAccountsById: const {'ts-1': tsAcc},
      );

      var seq = 0;
      final plans = buildRouteBatchPlans(
        sourceServerId: 'web-01',
        sourceDraft: sourceDraft,
        targetServers: const [web2, bastionSrv, monSrv],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: basePlanner,
        mode: RouteBatchApplyMode.replace,
        preserveTargetEndpoints: true,
        idGenerator: () => 'gen-${++seq}',
      );

      final byId = {for (final p in plans) p.target.id: p};

      // web-02 gets all 3 routes adapted to 10.0.0.2:2222 + c-web2, reusing
      // its existing direct node ID `n-web2` to preserve host keys.
      final p2 = byId['web-02']!;
      expect(p2.canApply, isTrue);
      expect(p2.nextSpi!.dialMode, DialMode.race);
      expect(p2.nextSpi!.routes, hasLength(3));
      expect(p2.nextSpi!.routes.first.nodeId, 'n-web2');
      final p2Nodes = {for (final n in p2.ownedNodes) n.id: n};
      final sshNodes = [
        for (final r in p2.nextSpi!.routes) p2Nodes[r.nodeId]! as SshNode,
      ];
      expect(sshNodes.every((n) => n.host == '10.0.0.2'), isTrue);
      expect(sshNodes.every((n) => n.port == 2222), isTrue);
      expect(sshNodes.every((n) => n.credentialId == 'c-web2'), isTrue);
      expect(sshNodes.map((n) => n.via).toList(), [
        null,
        'n-bastion',
        '__pending_ts_ts-1',
      ]);
      expect(p2.pendingTailscaleNodes.keys, ['__pending_ts_ts-1']);

      // bastion-a owns n-bastion -> entire target must be skipped as selfCycle
      // so n-bastion is never orphaned or deleted.
      final pBastion = byId['bastion-a']!;
      expect(pBastion.canApply, isFalse);
      expect(pBastion.skipReason, RouteBatchSkipReason.selfCycle);

      // mon-only has no SSH endpoint to preserve -> skipped.
      final pMon = byId['mon-only']!;
      expect(pMon.canApply, isFalse);
      expect(pMon.skipReason, RouteBatchSkipReason.noMatchingEndpoint);

      // Append mode deduplicates web-02's existing direct route.
      final appendPlans = buildRouteBatchPlans(
        sourceServerId: 'web-01',
        sourceDraft: sourceDraft,
        targetServers: const [web2],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: basePlanner,
        mode: RouteBatchApplyMode.append,
        preserveTargetEndpoints: true,
        idGenerator: () => 'app-${++seq}',
      );
      final app2 = appendPlans.single;
      expect(app2.canApply, isTrue);
      // Original direct route kept + bastion + tailscale appended (no dup direct).
      expect(app2.nextSpi!.routes, hasLength(3));
      expect(app2.nextSpi!.routes.first.nodeId, 'n-web2');
    });

    test('a template whose every route waits on a Cloudflare token says so', () {
      const cfHop = CloudflareNode(id: 'cf-src', ownerServerId: 'src');
      const srcCred = rc.SshCredential(
        id: 'c-src',
        ownerServerId: 'src',
        user: 'root',
      );
      const srcRoute = SshNode(
        id: 'n-src',
        ownerServerId: 'src',
        host: 'ssh.example.com',
        port: 22,
        credentialId: 'c-src',
        via: 'cf-src',
      );
      const draft = RouteDraftState(
        routes: [ServerRoute(nodeId: 'n-src')],
        ownedNodes: {'cf-src': cfHop, 'n-src': srcRoute},
        ownedCredentials: {'c-src': srcCred},
      );
      const dstCred = rc.SshCredential(
        id: 'c-dst',
        ownerServerId: 'dst',
        user: 'admin',
      );
      const dstNode = SshNode(
        id: 'n-dst',
        ownerServerId: 'dst',
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c-dst',
      );
      const dst = Spi(
        id: 'dst',
        name: 'dst',
        routes: [ServerRoute(nodeId: 'n-dst')],
      );
      final storeNodes = {'n-dst': dstNode};
      final storeCreds = {'c-dst': dstCred};
      var seq = 0;
      final plan = buildRouteBatchPlans(
        sourceServerId: 'src',
        sourceDraft: draft,
        targetServers: const [dst],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: RoutePlanner(
          nodesById: storeNodes,
          credentialsById: storeCreds,
          tailscaleAccountsById: const {},
          pendingNodeCreds: const {'cf-src': 'cf-tok'},
        ),
        idGenerator: () => 'cl-${++seq}',
      ).single;

      expect(plan.canApply, isFalse);
      expect(plan.skipReason, RouteBatchSkipReason.pendingReference);
    });

    test('clones source-owned private hops per target and skips pending-via source routes', () {
      const cmdHop = CommandNode(
        id: 'cmd-src',
        ownerServerId: 'src',
        command: 'nc %h %p',
      );
      const srcCred = rc.SshCredential(
        id: 'c-src',
        ownerServerId: 'src',
        user: 'root',
      );
      const srcRoute1 = SshNode(
        id: 'n-src-1',
        ownerServerId: 'src',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-src',
        via: 'cmd-src',
      );
      const srcRoutePend = SshNode(
        id: 'n-src-pend',
        ownerServerId: 'src',
        host: '10.0.0.1',
        port: 2222,
        credentialId: 'c-src',
      );
      const draft = RouteDraftState(
        routes: [
          ServerRoute(nodeId: 'n-src-1'),
          ServerRoute(nodeId: 'n-src-pend'),
        ],
        ownedNodes: {
          'cmd-src': cmdHop,
          'n-src-1': srcRoute1,
          'n-src-pend': srcRoutePend,
        },
        ownedCredentials: {'c-src': srcCred},
      );

      const dstCred = rc.SshCredential(
        id: 'c-dst',
        ownerServerId: 'dst',
        user: 'admin',
      );
      const dstNode = SshNode(
        id: 'n-dst',
        ownerServerId: 'dst',
        host: '10.0.0.9',
        port: 22,
        credentialId: 'c-dst',
      );
      const dst = Spi(
        id: 'dst',
        name: 'dst',
        routes: [ServerRoute(nodeId: 'n-dst')],
      );

      final storeNodes = {'n-dst': dstNode};
      final storeCreds = {'c-dst': dstCred};
      final basePlanner = RoutePlanner(
        nodesById: storeNodes,
        credentialsById: storeCreds,
        tailscaleAccountsById: const {},
        pendingNodeVias: const {'n-src-pend': 'unsynced-hop'},
      );

      var seq = 0;
      final plan = buildRouteBatchPlans(
        sourceServerId: 'src',
        sourceDraft: draft,
        targetServers: const [dst],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: basePlanner,
        idGenerator: () => 'cl-${++seq}',
      ).single;

      expect(plan.canApply, isTrue);
      // Pending-via route was skipped rather than downgraded to direct.
      expect(plan.nextSpi!.routes, hasLength(1));
      final dstNodes = {for (final n in plan.ownedNodes) n.id: n};
      final appliedDest = dstNodes[plan.nextSpi!.routes.single.nodeId]! as SshNode;
      expect(appliedDest.host, '10.0.0.9');
      expect(appliedDest.via, isNotNull);
      expect(appliedDest.via, isNot('cmd-src'));
      final clonedCmd = dstNodes[appliedDest.via] as CommandNode;
      expect(clonedCmd.ownerServerId, 'dst');
      expect(clonedCmd.command, 'nc %h %p');
    });

    test('prefers target credential when adapting primary, drops Monitor pin across hop changes, and handles disabled/pending append dedup', () {
      const sharedSshCred = rc.SshCredential(
        id: 'c-shared',
        name: 'TeamOps',
        user: 'teamops',
      );
      const bastionNode = SshNode(
        id: 'n-bastion',
        name: 'Bastion',
        host: '198.51.100.10',
        port: 22,
        credentialId: 'c-shared',
      );
      const srcSsh = SshNode(
        id: 'n-src-ssh',
        ownerServerId: 'src',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-shared',
      );
      final srcMonViaBastion = MonitorNode(
        id: 'n-src-mon',
        ownerServerId: 'src',
        url: Uri.parse('https://10.0.0.1:3770'),
        credentialId: 'c-src-mon',
        via: 'n-bastion',
      );
      final draft = RouteDraftState(
        routes: const [
          ServerRoute(nodeId: 'n-src-ssh', enabled: true),
          ServerRoute(nodeId: 'n-src-mon', enabled: true),
        ],
        ownedNodes: {'n-src-ssh': srcSsh, 'n-src-mon': srcMonViaBastion},
        ownedCredentials: const {
          'c-src-mon': rc.MonitorCredential(
            id: 'c-src-mon',
            ownerServerId: 'src',
            pwd: 'srcpw',
          ),
        },
      );

      const dstSshCred = rc.SshCredential(
        id: 'c-dst-ssh',
        ownerServerId: 'dst',
        user: 'deploy',
      );
      const dstMonCred = rc.MonitorCredential(
        id: 'c-dst-mon',
        ownerServerId: 'dst',
        pwd: 'dstpw',
      );
      // Target has a disabled direct SSH route and a pinned direct Monitor route.
      const dstDisabledSsh = SshNode(
        id: 'n-dst-ssh',
        ownerServerId: 'dst',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c-dst-ssh',
      );
      final dstDirectMon = MonitorNode(
        id: 'n-dst-mon',
        ownerServerId: 'dst',
        url: Uri.parse('https://10.0.0.2:3770'),
        credentialId: 'c-dst-mon',
        certSha256: 'sha256-direct-pin',
      );
      const dst = Spi(
        id: 'dst',
        name: 'dst',
        routes: [
          ServerRoute(nodeId: 'n-dst-ssh', enabled: false),
          ServerRoute(nodeId: 'n-dst-mon', enabled: true),
        ],
      );

      // SSH-only target cannot accept an SSH+Monitor replace template.
      const sshOnlyCred = rc.SshCredential(
        id: 'c-only',
        ownerServerId: 'ssh-only',
        user: 'root',
      );
      const sshOnlyNode = SshNode(
        id: 'n-only',
        ownerServerId: 'ssh-only',
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c-only',
      );
      const sshOnly = Spi(
        id: 'ssh-only',
        name: 'ssh-only',
        routes: [ServerRoute(nodeId: 'n-only')],
      );

      final storeNodes = <String, Node>{
        'n-bastion': bastionNode,
        'n-dst-ssh': dstDisabledSsh,
        'n-dst-mon': dstDirectMon,
        'n-only': sshOnlyNode,
      };
      final storeCreds = <String, rc.Credential>{
        'c-shared': sharedSshCred,
        'c-dst-ssh': dstSshCred,
        'c-dst-mon': dstMonCred,
        'c-only': sshOnlyCred,
      };
      final basePlanner = RoutePlanner(
        nodesById: storeNodes,
        credentialsById: storeCreds,
        tailscaleAccountsById: const {},
      );

      var seq = 0;
      final replacePlans = buildRouteBatchPlans(
        sourceServerId: 'src',
        sourceDraft: draft,
        targetServers: const [dst, sshOnly],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: basePlanner,
        mode: RouteBatchApplyMode.replace,
        preserveTargetEndpoints: true,
        idGenerator: () => 'r-${++seq}',
      );
      final dstReplace = replacePlans.firstWhere((p) => p.target.id == 'dst');
      expect(dstReplace.canApply, isTrue);
      final dstNodes = {for (final n in dstReplace.ownedNodes) n.id: n};
      final adaptedSsh = dstNodes[dstReplace.nextSpi!.routes[0].nodeId]! as SshNode;
      final adaptedMon = dstNodes[dstReplace.nextSpi!.routes[1].nodeId]! as MonitorNode;
      // Preserves target credential even though source used shared TeamOps.
      expect(adaptedSsh.credentialId, 'c-dst-ssh');
      // Drops direct-path TLS pin when Monitor route moves behind Bastion.
      expect(adaptedMon.via, 'n-bastion');
      expect(adaptedMon.certSha256, isNull);

      final sshOnlyReplace = replacePlans.firstWhere((p) => p.target.id == 'ssh-only');
      expect(sshOnlyReplace.canApply, isFalse);
      expect(sshOnlyReplace.skipReason, RouteBatchSkipReason.noMatchingEndpoint);

      // Append mode retains enabled direct SSH even though target has disabled direct SSH.
      final appendPlan = buildRouteBatchPlans(
        sourceServerId: 'src',
        sourceDraft: draft,
        targetServers: const [dst],
        storeNodes: storeNodes,
        storeCreds: storeCreds,
        basePlanner: basePlanner,
        mode: RouteBatchApplyMode.append,
        preserveTargetEndpoints: true,
        idGenerator: () => 'a-${++seq}',
      ).single;
      expect(appendPlan.canApply, isTrue);
      // Keeps 2 existing + appends 2 new (enabled SSH + bastion Monitor).
      expect(appendPlan.nextSpi!.routes, hasLength(4));
      expect(appendPlan.nextSpi!.routes[0].enabled, isFalse);
      expect(appendPlan.nextSpi!.routes[2].enabled, isTrue);
    });

    test(
      'append deduplication distinguishes credentials on the same host/port',
      () {
        const opsCred = rc.SshCredential(
          id: 'c-ops',
          name: 'Ops',
          user: 'ops',
        );
        const deployCred = rc.SshCredential(
          id: 'c-deploy',
          name: 'Deploy',
          user: 'deploy',
        );
        const dstNode = SshNode(
          id: 'n-dst-ops',
          ownerServerId: 'dst',
          host: '10.0.0.5',
          port: 22,
          credentialId: 'c-ops',
        );
        const srcDeploy = SshNode(
          id: 'n-src-deploy',
          ownerServerId: 'src',
          host: '10.0.0.5',
          port: 22,
          credentialId: 'c-deploy',
        );
        const srcOps = SshNode(
          id: 'n-src-ops',
          ownerServerId: 'src',
          host: '10.0.0.5',
          port: 22,
          credentialId: 'c-ops',
        );
        const dst = Spi(
          id: 'dst',
          name: 'dst',
          routes: [ServerRoute(nodeId: 'n-dst-ops')],
        );
        final storeNodes = <String, Node>{dstNode.id: dstNode};
        final storeCreds = <String, rc.Credential>{
          opsCred.id: opsCred,
          deployCred.id: deployCred,
        };
        final basePlanner = RoutePlanner(
          nodesById: storeNodes,
          credentialsById: storeCreds,
          tailscaleAccountsById: const {},
        );

        const draft = RouteDraftState(
          routes: [
            ServerRoute(nodeId: 'n-src-deploy'),
            ServerRoute(nodeId: 'n-src-ops'),
          ],
          ownedNodes: {'n-src-deploy': srcDeploy, 'n-src-ops': srcOps},
        );

        var seq = 0;
        final plan = buildRouteBatchPlans(
          sourceServerId: 'src',
          sourceDraft: draft,
          targetServers: const [dst],
          storeNodes: storeNodes,
          storeCreds: storeCreds,
          basePlanner: basePlanner,
          mode: RouteBatchApplyMode.append,
          preserveTargetEndpoints: false,
          idGenerator: () => 'c-${++seq}',
        ).single;

        expect(plan.canApply, isTrue);
        // Existing ops route stays; deploy route is appended; duplicate ops route is skipped.
        expect(plan.nextSpi!.routes, hasLength(2));
        final nodesById = {for (final n in plan.ownedNodes) n.id: n};
        final appended = nodesById[plan.nextSpi!.routes[1].nodeId]! as SshNode;
        expect(appended.credentialId, 'c-deploy');

        // Owned credentials with identical content still deduplicate, while
        // different owned users are preserved as alternatives.
        const ownedOpsDst = rc.SshCredential(
          id: 'c-dst-owned',
          ownerServerId: 'dst2',
          user: 'ops',
        );
        const ownedOpsSrc = rc.SshCredential(
          id: 'c-src-owned-ops',
          ownerServerId: 'src',
          user: 'ops',
        );
        const ownedDeploySrc = rc.SshCredential(
          id: 'c-src-owned-deploy',
          ownerServerId: 'src',
          user: 'deploy',
        );
        const dst2Node = SshNode(
          id: 'n-dst2',
          ownerServerId: 'dst2',
          host: '10.0.0.6',
          port: 22,
          credentialId: 'c-dst-owned',
        );
        const dst2 = Spi(
          id: 'dst2',
          name: 'dst2',
          routes: [ServerRoute(nodeId: 'n-dst2')],
        );
        const ownedDraft = RouteDraftState(
          routes: [
            ServerRoute(nodeId: 'n-s-ops'),
            ServerRoute(nodeId: 'n-s-deploy'),
          ],
          ownedNodes: {
            'n-s-ops': SshNode(
              id: 'n-s-ops',
              ownerServerId: 'src',
              host: '10.0.0.6',
              port: 22,
              credentialId: 'c-src-owned-ops',
            ),
            'n-s-deploy': SshNode(
              id: 'n-s-deploy',
              ownerServerId: 'src',
              host: '10.0.0.6',
              port: 22,
              credentialId: 'c-src-owned-deploy',
            ),
          },
          ownedCredentials: {
            'c-src-owned-ops': ownedOpsSrc,
            'c-src-owned-deploy': ownedDeploySrc,
          },
        );
        final ownedPlan = buildRouteBatchPlans(
          sourceServerId: 'src',
          sourceDraft: ownedDraft,
          targetServers: const [dst2],
          storeNodes: {dst2Node.id: dst2Node},
          storeCreds: {ownedOpsDst.id: ownedOpsDst},
          basePlanner: RoutePlanner(
            nodesById: {dst2Node.id: dst2Node},
            credentialsById: {ownedOpsDst.id: ownedOpsDst},
            tailscaleAccountsById: const {},
          ),
          mode: RouteBatchApplyMode.append,
          preserveTargetEndpoints: false,
          idGenerator: () => 'o-${++seq}',
        ).single;
        expect(ownedPlan.canApply, isTrue);
        expect(ownedPlan.nextSpi!.routes, hasLength(2));
        final ownedNodesById = {for (final n in ownedPlan.ownedNodes) n.id: n};
        final ownedCredsById = {
          for (final c in ownedPlan.ownedCredentials) c.id: c,
        };
        final appendedOwned =
            ownedNodesById[ownedPlan.nextSpi!.routes[1].nodeId]! as SshNode;
        expect(
          (ownedCredsById[appendedOwned.credentialId]! as rc.SshCredential)
              .user,
          'deploy',
        );
      },
    );

    test(
      'cloning source-owned intermediate SSH hop preserves explicit alias or sourceServerName (#2145)',
      () {
        const hopWithAliasCred = rc.SshCredential(
          id: 'c-hop-alias',
          ownerServerId: 'src',
          user: 'ops',
        );
        const hopWithoutAliasCred = rc.SshCredential(
          id: 'c-hop-plain',
          ownerServerId: 'src',
          user: 'ops',
        );
        const destCred = rc.SshCredential(
          id: 'c-dest',
          ownerServerId: 'src',
          user: 'root',
        );
        const dstCred = rc.SshCredential(
          id: 'c-dst',
          ownerServerId: 'dst',
          user: 'root',
        );
        const hopWithAlias = SshNode(
          id: 'n-hop-alias',
          ownerServerId: 'src',
          host: '10.0.0.20',
          port: 2200,
          credentialId: 'c-hop-alias',
          alias: 'bastion-explicit',
        );
        const hopWithoutAlias = SshNode(
          id: 'n-hop-plain',
          ownerServerId: 'src',
          host: '10.0.0.21',
          port: 22,
          credentialId: 'c-hop-plain',
          via: 'n-hop-alias',
        );
        const srcDest = SshNode(
          id: 'n-src-dest',
          ownerServerId: 'src',
          host: '10.0.0.30',
          port: 22,
          credentialId: 'c-dest',
          via: 'n-hop-plain',
        );
        const dstDest = SshNode(
          id: 'n-dst-dest',
          ownerServerId: 'dst',
          host: '10.0.0.31',
          port: 22,
          credentialId: 'c-dst',
          alias: 'dst-alias',
        );
        const dst = Spi(
          id: 'dst',
          name: 'target-app',
          routes: [ServerRoute(nodeId: 'n-dst-dest')],
        );
        const draft = RouteDraftState(
          routes: [ServerRoute(nodeId: 'n-src-dest')],
          ownedNodes: {
            'n-hop-alias': hopWithAlias,
            'n-hop-plain': hopWithoutAlias,
            'n-src-dest': srcDest,
          },
          ownedCredentials: {
            'c-hop-alias': hopWithAliasCred,
            'c-hop-plain': hopWithoutAliasCred,
            'c-dest': destCred,
          },
        );
        var seq = 0;
        final plan = buildRouteBatchPlans(
          sourceServerId: 'src',
          sourceServerName: 'source-template',
          sourceDraft: draft,
          targetServers: const [dst],
          storeNodes: {dstDest.id: dstDest},
          storeCreds: {dstCred.id: dstCred},
          basePlanner: RoutePlanner(
            nodesById: {dstDest.id: dstDest},
            credentialsById: {dstCred.id: dstCred},
            tailscaleAccountsById: const {},
          ),
          idGenerator: () => 'cl-${++seq}',
        ).single;

        expect(plan.canApply, isTrue);
        final nodesById = {for (final n in plan.ownedNodes) n.id: n};
        final clonedDest = nodesById[plan.nextSpi!.routes.single.nodeId]! as SshNode;
        final clonedHopPlain = nodesById[clonedDest.via!]! as SshNode;
        final clonedHopAlias = nodesById[clonedHopPlain.via!]! as SshNode;
        expect(clonedDest.alias, 'dst-alias');
        expect(clonedHopAlias.alias, 'bastion-explicit');
        expect(clonedHopPlain.alias, 'source-template');
      },
    );
  });
}
