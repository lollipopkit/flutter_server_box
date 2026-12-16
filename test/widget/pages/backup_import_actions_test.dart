import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/backup/import_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboardText;

  setUp(() async {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              clipboardText =
                  (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
              return null;
            case 'Clipboard.getData':
              return clipboardText == null ? null : {'text': clipboardText};
            default:
              return null;
          }
        });
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    await openTestDb();
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await closeTestDb();
  });

  Future<(BuildContext, WidgetRef)> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, widgetRef, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              ctx = context;
              ref = widgetRef;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (ctx, ref);
  }

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> drainComputeSheets(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await pumpSheet(tester);
    }
  }

  testWidgets('importSnippet imports valid snippets from clipboard after confirmation', (
    tester,
  ) async {
    final (ctx, ref) = await pumpHost(tester);
    clipboardText = jsonEncode([
      const Snippet(id: 's1', name: 'uptime', script: 'uptime -p').toJson(),
      const Snippet(id: 's2', name: 'disk', script: 'df -h').toJson(),
    ]);

    final future = BackupImportActions.importSnippet(ctx, ref);
    await pumpSheet(tester);

    expect(find.text('${libL10n.snippet} - ${libL10n.import}'), findsOneWidget);
    await tester.tap(find.text(libL10n.clipboard));
    await drainComputeSheets(tester);

    expect(find.text(libL10n.attention), findsOneWidget);
    expect(find.textContaining('uptime, disk'), findsOneWidget);

    await tester.tap(find.text(libL10n.ok));
    await pumpSheet(tester);
    await future;

    final saved = ref.read(snippetProvider).snippets;
    expect(saved.map((e) => e.name), containsAll(['uptime', 'disk']));
  });

  testWidgets('importSnippet shows error sheet when snippet JSON item is malformed', (
    tester,
  ) async {
    final (ctx, ref) = await pumpHost(tester);
    clipboardText = jsonEncode([
      {'invalid': 123},
    ]);

    final future = BackupImportActions.importSnippet(ctx, ref);
    await pumpSheet(tester);

    await tester.tap(find.text(libL10n.clipboard));
    await drainComputeSheets(tester);

    expect(find.text(libL10n.error), findsOneWidget);
    ctx.popSheet();
    await pumpSheet(tester);
    await future;

    expect(ref.read(snippetProvider).snippets, isEmpty);
  });

  testWidgets('bulkImportServers imports servers with PVE config and resolves duplicate ids', (
    tester,
  ) async {
    final (ctx, ref) = await pumpHost(tester);
    // Warm routeNodesProvider before import to verify bulkImportServers reloads it.
    expect(ref.read(routeNodesProvider), isEmpty);
    const base = LegacySpiData(
      base: Spi(id: 'dup-id', name: 'srv-a'),
      ssh: SshCredential(ip: '10.0.0.1'),
    );
    const dup = LegacySpiData(
      base: Spi(id: 'dup-id', name: 'srv-b'),
      ssh: SshCredential(ip: '10.0.0.2'),
    );
    clipboardText = jsonEncode([
      {...base.toJson(), 'pve': PveConfig.example.toJson()},
      dup.toJson(),
    ]);

    final future = BackupImportActions.bulkImportServers(ctx);
    await pumpSheet(tester);

    expect(find.text('${libL10n.server} - ${libL10n.import}'), findsOneWidget);
    await tester.tap(find.text(libL10n.clipboard));
    await drainComputeSheets(tester);

    expect(
      find.text(libL10n.askContinue('2 ${libL10n.server}')),
      findsOneWidget,
    );

    await tester.tap(find.text(libL10n.ok));
    await drainComputeSheets(tester);
    await future;

    final stored = Stores.server.fetch();
    expect(stored.length, 2);
    expect(stored.map((e) => e.id).toSet().length, 2);
    expect(stored.map((e) => e.id), contains('dup-id'));
    expect(stored.map((e) => e.name), containsAll(['srv-a', 'srv-b']));
    expect(Stores.pve.fetch('dup-id'), isNotNull);
    expect(ref.read(routeNodesProvider).length, 2);
    expect(ref.read(routeCredentialsProvider).length, 2);
  });

  test(
    'persistImportedServers preserves missing proxy and Tailscale hops as pending refs',
    () {
      const missingProxyId = 'missing-proxy-1';
      const missingTsAccId = 'missing-ts-acc';
      const existingTsAccId = 'existing-ts-acc';
      Stores.tailscaleAccount.put(
        const TailscaleAccount(
          id: existingTsAccId,
          name: 'Work Tailnet',
        ),
      );

      BackupImportActions.persistImportedServers([
        (
          data: LegacySpiData(
            base: const Spi(id: 'srv-px', name: 'via-proxy'),
            ssh: const SshCredential(
              ip: '10.0.0.10',
              port: 22,
              user: 'root',
              proxyId: missingProxyId,
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: 'srv-ts-miss', name: 'via-missing-ts'),
            ssh: const SshCredential(
              ip: '100.64.0.10',
              port: 22,
              user: 'root',
              tailscaleAccountId: missingTsAccId,
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: 'srv-ts-ok', name: 'via-existing-ts'),
            ssh: const SshCredential(
              ip: '100.64.0.20',
              port: 22,
              user: 'root',
              tailscaleAccountId: existingTsAccId,
            ),
          ),
          pve: null,
        ),
      ]);

      final proxyServer = Stores.server.fetchOneRaw('srv-px')!;
      final proxySshNodeId = proxyServer.routes.single.nodeId;
      final proxySshNode = Stores.node.fetchOne(proxySshNodeId) as SshNode;
      expect(proxySshNode.via, isNull);
      expect(
        PendingRefs.nodeViaOf(Stores.node.db, proxySshNodeId),
        RouteIds.proxyNode(missingProxyId),
      );

      final missingTsServer = Stores.server.fetchOneRaw('srv-ts-miss')!;
      final missingTsSshNodeId = missingTsServer.routes.single.nodeId;
      final missingTsSshNode =
          Stores.node.fetchOne(missingTsSshNodeId) as SshNode;
      final expectedPendingTsId = RouteIds.tailscaleNode(missingTsAccId);
      expect(missingTsSshNode.via, isNull);
      expect(
        PendingRefs.nodeViaOf(Stores.node.db, missingTsSshNodeId),
        expectedPendingTsId,
      );
      final pendingNodes = PendingRefs.allPendingNodes(Stores.node.db);
      expect(pendingNodes.containsKey(expectedPendingTsId), isTrue);
      expect(pendingNodes[expectedPendingTsId]!.data['accountId'], missingTsAccId);

      final existingTsServer = Stores.server.fetchOneRaw('srv-ts-ok')!;
      final existingTsSshNode =
          Stores.node.fetchOne(existingTsServer.routes.single.nodeId) as SshNode;
      expect(existingTsSshNode.via, isNotNull);
      final tsNode = Stores.node.fetchOne(existingTsSshNode.via!);
      expect(tsNode, isA<TailscaleNode>());
      expect((tsNode! as TailscaleNode).accountId, existingTsAccId);
    },
  );

  test(
    'persistImportedServers remaps derived owned IDs that collide with shared, held, or pending sync rows',
    () {
      // 1. Shared credential & shared node collision (e.g. promoted from a prior lift).
      const serverId = 'srv-promoted';
      final sharedCredId = RouteIds.sshCredential(serverId);
      final sharedNodeId = RouteIds.sshNode(serverId);
      Stores.credential.put(
        route.SshCredential(
          id: sharedCredId,
          name: 'Shared Root',
          user: 'shared-admin',
          pwd: 'shared-password',
        ),
      );
      Stores.node.put(
        SshNode(
          id: sharedNodeId,
          name: 'Shared Bastion',
          host: '10.99.0.1',
          port: 2222,
          credentialId: sharedCredId,
        ),
      );

      // 2. Owned `held = 1` node & credential collision with a pending proxy via ref.
      const heldServerId = 'srv-held-node';
      const missingProxyId = 'missing-px-held';
      final heldNodeId = RouteIds.sshNode(
        heldServerId,
        via: RouteIds.proxyNode(missingProxyId),
      );
      final heldCredId = RouteIds.sshCredential(heldServerId);
      Stores.server.saveWithOwned(
        Spi(
          id: heldServerId,
          name: 'srv-held-node',
          routes: [ServerRoute(nodeId: heldNodeId)],
        ),
        credentials: [
          route.SshCredential(
            id: heldCredId,
            ownerServerId: heldServerId,
            user: 'held-user',
            pwd: 'held-password',
          ),
        ],
        nodes: [
          SshNode(
            id: heldNodeId,
            ownerServerId: heldServerId,
            host: '10.88.0.1',
            port: 2200,
            credentialId: heldCredId,
          ),
        ],
      );
      HeldRows.markHeld(Stores.node.db, 'node', heldNodeId);
      HeldRows.markHeld(Stores.credential.db, 'credential', heldCredId);

      // 3. `held = 1` server row collision + downstream jump in the same batch.
      const heldBastionId = 'srv-held-bastion';
      final heldBastionCredId = RouteIds.sshCredential(heldBastionId);
      final heldBastionNodeId = RouteIds.sshNode(heldBastionId);
      Stores.server.saveWithOwned(
        Spi(
          id: heldBastionId,
          name: 'old-bastion',
          routes: [ServerRoute(nodeId: heldBastionNodeId)],
        ),
        credentials: [
          route.SshCredential(
            id: heldBastionCredId,
            ownerServerId: heldBastionId,
            user: 'old-bastion-user',
          ),
        ],
        nodes: [
          SshNode(
            id: heldBastionNodeId,
            ownerServerId: heldBastionId,
            host: '10.77.0.1',
            port: 22,
            credentialId: heldBastionCredId,
          ),
        ],
      );
      HeldRows.markHeld(Stores.server.db, 'server', heldBastionId);

      // 4. Buffered `pending_record:` collision in `sync_state` + owned CommandNode `via` collision.
      const pendingServerId = 'srv-pending-rec';
      final pendingCredId = RouteIds.sshCredential(pendingServerId);
      final pendingCmdId = RouteIds.commandNode(pendingServerId);
      PendingRefs.setPendingCredential(
        Stores.credential.db,
        pendingCredId,
        {'id': pendingCredId, 'kind': 'ssh', 'name': 'Pending Shared', 'user': 'sync'},
      );
      PendingRefs.setPendingNode(
        Stores.node.db,
        pendingCmdId,
        {'id': pendingCmdId, 'kind': 'command', 'name': 'Pending Cmd', 'command': 'nc %h %p'},
      );

      // 5. Existing live owned server re-imported in place should keep its IDs.
      const liveServerId = 'srv-live-keep';
      final liveCredId = RouteIds.sshCredential(liveServerId);
      final liveNodeId = RouteIds.sshNode(liveServerId);
      Stores.server.saveWithOwned(
        Spi(
          id: liveServerId,
          name: 'live-srv',
          routes: [ServerRoute(nodeId: liveNodeId)],
        ),
        credentials: [
          route.SshCredential(
            id: liveCredId,
            ownerServerId: liveServerId,
            user: 'old-user',
          ),
        ],
        nodes: [
          SshNode(
            id: liveNodeId,
            ownerServerId: liveServerId,
            host: '10.1.0.1',
            port: 22,
            credentialId: liveCredId,
          ),
        ],
      );

      Stores.server.dropCache();
      Stores.node.dropCache();
      Stores.credential.dropCache();

      BackupImportActions.persistImportedServers([
        (
          data: LegacySpiData(
            base: const Spi(id: serverId, name: 'imported-srv'),
            ssh: const SshCredential(
              ip: '10.0.0.5',
              port: 22,
              user: 'import-user',
              pwd: 'import-password',
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: heldServerId, name: 'imported-via-missing-px'),
            ssh: const SshCredential(
              ip: '10.0.0.6',
              port: 22,
              user: 'px-user',
              pwd: 'px-password',
              proxyId: missingProxyId,
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: heldBastionId, name: 'new-bastion'),
            ssh: const SshCredential(
              ip: '10.0.0.7',
              port: 22,
              user: 'bastion-user',
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: 'srv-behind-bastion', name: 'behind-bastion'),
            ssh: const SshCredential(
              ip: '10.0.0.8',
              port: 22,
              user: 'target-user',
              jumpIds: [heldBastionId],
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: pendingServerId, name: 'via-cmd'),
            ssh: const SshCredential(
              ip: '10.0.0.9',
              port: 22,
              user: 'cmd-user',
              proxyCommand: 'ssh -W %h:%p gw',
            ),
          ),
          pve: null,
        ),
        (
          data: LegacySpiData(
            base: const Spi(id: liveServerId, name: 'live-srv'),
            ssh: const SshCredential(
              ip: '10.1.0.2',
              port: 22,
              user: 'updated-user',
            ),
          ),
          pve: null,
        ),
      ]);

      // 1. Shared rows remain intact and shared.
      final sharedCred =
          Stores.credential.fetchOne(sharedCredId) as route.SshCredential;
      expect(sharedCred.isShared, isTrue);
      expect(sharedCred.name, 'Shared Root');
      expect(sharedCred.user, 'shared-admin');
      expect(sharedCred.pwd, 'shared-password');

      final sharedNode = Stores.node.fetchOne(sharedNodeId) as SshNode;
      expect(sharedNode.isShared, isTrue);
      expect(sharedNode.name, 'Shared Bastion');
      expect(sharedNode.host, '10.99.0.1');
      expect(sharedNode.port, 2222);

      final imported = Stores.server.fetchOneRaw(serverId)!;
      final importedNodeId = imported.routes.single.nodeId;
      expect(importedNodeId, isNot(sharedNodeId));
      final importedNode = Stores.node.fetchOne(importedNodeId) as SshNode;
      expect(importedNode.ownerServerId, serverId);
      expect(importedNode.host, '10.0.0.5');
      expect(importedNode.credentialId, isNot(sharedCredId));
      final importedCred =
          Stores.credential.fetchOne(importedNode.credentialId)
              as route.SshCredential;
      expect(importedCred.ownerServerId, serverId);
      expect(importedCred.user, 'import-user');
      expect(importedCred.pwd, 'import-password');

      // 2. Owned held rows remain held & untouched; pending via ref moved to remapped node.
      final heldNodeRow = Stores.node.db
          .select('SELECT host, held FROM node WHERE id = ?;', [heldNodeId])
          .single;
      expect(heldNodeRow['host'], '10.88.0.1');
      expect(heldNodeRow['held'], 1);
      final heldCredRow = Stores.credential.db
          .select('SELECT user, pwd, held FROM credential WHERE id = ?;', [
            heldCredId,
          ])
          .single;
      expect(heldCredRow['user'], 'held-user');
      expect(heldCredRow['pwd'], 'held-password');
      expect(heldCredRow['held'], 1);

      final heldImported = Stores.server.fetchOneRaw(heldServerId)!;
      final remappedNodeId = heldImported.routes.single.nodeId;
      expect(remappedNodeId, isNot(heldNodeId));
      final remappedNode = Stores.node.fetchOne(remappedNodeId) as SshNode;
      expect(remappedNode.credentialId, isNot(heldCredId));
      expect(
        PendingRefs.nodeViaOf(Stores.node.db, remappedNodeId),
        RouteIds.proxyNode(missingProxyId),
      );
      expect(PendingRefs.nodeViaOf(Stores.node.db, heldNodeId), isNull);

      // 3. Held server was not revived; new bastion got a fresh ID and downstream jump resolved to it.
      final heldSrvRow = Stores.server.db
          .select('SELECT name, held FROM server WHERE id = ?;', [heldBastionId])
          .single;
      expect(heldSrvRow['name'], 'old-bastion');
      expect(heldSrvRow['held'], 1);
      final newBastion = Stores.server
          .fetch()
          .singleWhere((s) => s.name == 'new-bastion');
      expect(newBastion.id, isNot(heldBastionId));
      final behind = Stores.server.fetchOneRaw('srv-behind-bastion')!;
      final behindNode = Stores.node.fetchOne(behind.routes.single.nodeId) as SshNode;
      expect(behindNode.via, newBastion.routes.single.nodeId);

      // 4. Buffered pending sync records avoided; owned CommandNode `via` remapped cleanly.
      final pendingImported = Stores.server.fetchOneRaw(pendingServerId)!;
      final cmdTargetNode =
          Stores.node.fetchOne(pendingImported.routes.single.nodeId) as SshNode;
      expect(cmdTargetNode.credentialId, isNot(pendingCredId));
      expect(cmdTargetNode.via, isNotNull);
      expect(cmdTargetNode.via, isNot(pendingCmdId));
      final remappedCmdNode = Stores.node.fetchOne(cmdTargetNode.via!);
      expect(remappedCmdNode, isA<CommandNode>());
      expect((remappedCmdNode! as CommandNode).command, 'ssh -W %h:%p gw');

      // 5. Existing live owned server kept its derived IDs in place.
      final liveUpdated = Stores.server.fetchOneRaw(liveServerId)!;
      expect(liveUpdated.routes.single.nodeId, liveNodeId);
      final liveNode = Stores.node.fetchOne(liveNodeId) as SshNode;
      expect(liveNode.host, '10.1.0.2');
      expect(liveNode.credentialId, liveCredId);
      final liveCred =
          Stores.credential.fetchOne(liveCredId) as route.SshCredential;
      expect(liveCred.user, 'updated-user');
    },
  );
}
