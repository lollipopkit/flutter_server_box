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
  });
}
