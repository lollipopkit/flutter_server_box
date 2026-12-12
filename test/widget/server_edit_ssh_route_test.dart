import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/route/credentials_page.dart';
import 'package:server_box/view/page/route/nodes_page.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/page/server/edit/route_editor.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void main() {
  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
  });

  tearDown(() async {
    await closeTestDb();
  });

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          builder: (context, child) =>
              ResponsivePoints.builder(context, ToastHost(child: child!)),
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return home;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder textFieldFor(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Input && w.label == label),
    matching: find.byType(TextField),
  );

  testWidgets(
    'ServerEditPage opens multi-route/hop servers in Advanced mode and preserves dialMode',
    (tester) async {
      Stores.tailscaleAccount.put(
        const TailscaleAccount(id: 'ts-1', name: 'Work'),
      );
      final tsNode = Stores.node.ensureTailscaleNode(
        'ts-1',
        accountName: 'Work',
      );
      Stores.server.saveWithOwned(
        const Spi(
          id: 'srv-adv',
          name: 'AdvBox',
          dialMode: DialMode.race,
          routes: [ServerRoute(nodeId: 'n-ssh')],
        ),
        credentials: const [
          rc.SshCredential(id: 'c-ssh', ownerServerId: 'srv-adv', user: 'ops'),
        ],
        nodes: [
          SshNode(
            id: 'n-ssh',
            ownerServerId: 'srv-adv',
            host: '100.64.0.9',
            port: 22,
            credentialId: 'c-ssh',
            via: tsNode.id,
          ),
        ],
      );
      final stored = Stores.server.fetchOne('srv-adv')!;

      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open'),
              onPressed: () =>
                  ServerEditPage.route.go(context, args: ServerEditArgs(stored)),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();

      // Opens directly in Advanced mode showing the route & hop summary.
      expect(find.textContaining('100.64.0.9'), findsWidgets);
      expect(find.textContaining('Work'), findsWidgets);
      expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
      expect(find.text(app_locale.l10n.routeDialModeRace), findsOneWidget);

      // Save without modifying preserves route, owned objects, and dialMode.
      final revBefore =
          Stores.server.db
                  .select("SELECT rev FROM server WHERE id = 'srv-adv';")
                  .single['rev']
              as int;
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('open')), findsOneWidget);
      final revAfter =
          Stores.server.db
                  .select("SELECT rev FROM server WHERE id = 'srv-adv';")
                  .single['rev']
              as int;
      expect(revAfter, greaterThan(revBefore));
      final after = Stores.server.fetchOne('srv-adv')!;
      expect(after.dialMode, DialMode.race);
      expect(after.routes.map((r) => r.nodeId), ['n-ssh']);
      expect((Stores.node.fetchOneRaw('n-ssh') as SshNode).via, tsNode.id);
      expect(Stores.credential.fetchOneRaw('c-ssh'), isNotNull);
    },
  );

  testWidgets(
    'ServerEditPage shows save-time warning for direct tailnet address without Tailscale or hop',
    (tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-new'),
              onPressed: () => ServerEditPage.route.go(context),
              child: const Text('New'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-new')));
      await tester.pumpAndSettle();

      await tester.enterText(textFieldFor(libL10n.name), 'TailnetDirect');
      await tester.enterText(textFieldFor(libL10n.host), '100.64.1.20');
      await tester.enterText(textFieldFor(libL10n.pwd), 'secret');
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();

      // Save-time warning sheet appears with "Check routes before saving".
      expect(find.text(app_locale.l10n.routeWarnTitle), findsOneWidget);
      expect(
        find.textContaining('100.64.1.20'),
        findsWidgets,
      );

      // Confirming "Save anyway" persists the route-backed server.
      await tester.tap(find.text(app_locale.l10n.routeWarnSaveAnyway));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('open-new')), findsOneWidget);
      final saved = Stores.server
          .fetch()
          .where((s) => s.name == 'TailnetDirect')
          .single;
      expect(saved.routes, hasLength(1));
      final node = Stores.node.fetchOneRaw(saved.routes.single.nodeId);
      expect(node, isA<SshNode>());
      expect((node! as SshNode).host, '100.64.1.20');
    },
  );

  testWidgets(
    'ServerEditPage delete confirmation lists affected servers and servers left without enabled route',
    (tester) async {
      Stores.server.saveWithOwned(
        const Spi(id: 'bastion', name: 'Bastion', routes: [ServerRoute(nodeId: 'n-b')]),
        credentials: const [
          rc.SshCredential(id: 'c-b', ownerServerId: 'bastion', user: 'root'),
        ],
        nodes: const [
          SshNode(
            id: 'n-b',
            ownerServerId: 'bastion',
            host: '1.2.3.4',
            port: 22,
            credentialId: 'c-b',
          ),
        ],
      );
      Stores.server.saveWithOwned(
        const Spi(id: 'target', name: 'PrivateDB', routes: [ServerRoute(nodeId: 'n-t')]),
        credentials: const [
          rc.SshCredential(id: 'c-t', ownerServerId: 'target', user: 'root'),
        ],
        nodes: const [
          SshNode(
            id: 'n-t',
            ownerServerId: 'target',
            host: '10.0.0.9',
            port: 22,
            credentialId: 'c-t',
            via: 'n-b',
          ),
        ],
      );
      final bastion = Stores.server.fetchOne('bastion')!;

      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-bastion'),
              onPressed: () =>
                  ServerEditPage.route.go(context, args: ServerEditArgs(bastion)),
              child: const Text('Open Bastion'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-bastion')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete));
      await tester.pumpAndSettle();

      // Must list PrivateDB both as affected and as left without an enabled route.
      expect(find.text('PrivateDB'), findsNWidgets(2));
      expect(
        find.text(app_locale.l10n.routeDeleteServerAffected(1)),
        findsOneWidget,
      );
      expect(
        find.text(app_locale.l10n.routeDeleteServerLeftEmpty(1)),
        findsOneWidget,
      );

      // Confirm deletion: bastion deleted, PrivateDB's route through bastion removed.
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();

      expect(Stores.server.fetchOneRaw('bastion'), isNull);
      expect(Stores.server.fetchOneRaw('target')!.routes, isEmpty);
    },
  );

  testWidgets(
    'SharedCredentialsPage and SharedNodesPage create items and refuse deleting referenced shared objects',
    (tester) async {
      Stores.credential.put(
        const rc.SshCredential(id: 'c-sh', name: 'TeamOps', user: 'ops'),
      );
      Stores.node.put(
        const SshNode(
          id: 'n-sh',
          name: 'OfficeJump',
          host: '1.2.3.4',
          port: 22,
          credentialId: 'c-sh',
        ),
      );
      Stores.server.saveWithOwned(
        const Spi(id: 's1', name: 'ProdWeb', routes: [ServerRoute(nodeId: 'n-sh')]),
      );

      // 1. Editing SharedCredential shows affected server count and refuses delete.
      await pumpApp(
        tester,
        SharedCredentialEditPage(
          args: SharedCredentialEditArgs(
            credential: Stores.credential.fetchOneRaw('c-sh')!,
          ),
        ),
      );
      expect(find.text(app_locale.l10n.routeAffectedServers(1)), findsOneWidget);
      expect(find.text('ProdWeb'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(
        find.text(app_locale.l10n.routeDeleteSharedInUseTitle),
        findsOneWidget,
      );
      expect(Stores.credential.fetchOneRaw('c-sh'), isNotNull);
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();

      // 2. Editing SharedNode shows affected server count and refuses delete.
      await pumpApp(
        tester,
        SharedNodeEditPage(
          key: UniqueKey(),
          args: SharedNodeEditArgs(node: Stores.node.fetchOneRaw('n-sh')!),
        ),
      );
      expect(find.text(app_locale.l10n.routeAffectedServers(1)), findsOneWidget);
      expect(find.text('ProdWeb'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(
        find.text(app_locale.l10n.routeDeleteSharedInUseTitle),
        findsOneWidget,
      );
      expect(Stores.node.fetchOneRaw('n-sh'), isNotNull);
    },
  );

  testWidgets(
    'confirmRouteSaveWarnings returns switch action only when node is switchable',
    (tester) async {
      RouteSaveWarningAction? result;
      const tsAcc = TailscaleAccount(id: 'ts1', name: 'Personal');
      const node = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: '10.99.0.5',
        port: 22,
        credentialId: 'c1',
        via: 'n-ts',
      );
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () async {
                    result = await confirmRouteSaveWarnings(
                      context,
                      const [
                        RouteValidationWarning(
                          kind: RouteValidationWarningKind
                              .tailscaleTargetNotInPeers,
                          nodeId: 'n1',
                          relatedId: 'ts1',
                        ),
                      ],
                      nodesById: const {'n1': node},
                      tailscaleAccountsById: const {'ts1': tsAcc},
                      canSwitchThroughServer: (id) => id == 'n1',
                    );
                  },
                  child: const Text('TriggerSwitchable'),
                ),
                TextButton(
                  onPressed: () async {
                    result = await confirmRouteSaveWarnings(
                      context,
                      const [
                        RouteValidationWarning(
                          kind: RouteValidationWarningKind
                              .tailscaleTargetNotInPeers,
                          nodeId: 'n1',
                          relatedId: 'ts1',
                        ),
                      ],
                      nodesById: const {'n1': node},
                      tailscaleAccountsById: const {'ts1': tsAcc},
                      canSwitchThroughServer: (_) => false,
                    );
                  },
                  child: const Text('TriggerNonSwitchable'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('TriggerSwitchable'));
      await tester.pumpAndSettle();

      expect(find.text(app_locale.l10n.routeWarnTitle), findsOneWidget);
      expect(find.text(app_locale.l10n.routeHopThroughServer), findsOneWidget);
      await tester.tap(find.text(app_locale.l10n.routeHopThroughServer));
      await tester.pumpAndSettle();
      expect(
        result,
        isA<RouteSaveWarningSwitchThroughServer>().having(
          (a) => a.nodeId,
          'nodeId',
          'n1',
        ),
      );

      // Non-switchable (e.g. shared node) must hide the button.
      await tester.tap(find.text('TriggerNonSwitchable'));
      await tester.pumpAndSettle();
      expect(find.text(app_locale.l10n.routeHopThroughServer), findsNothing);
      await tester.tap(find.text(libL10n.cancel));
      await tester.pumpAndSettle();
      expect(result, isA<RouteSaveWarningCancel>());
    },
  );

  testWidgets(
    'ServerEditPage Simple <-> Advanced preserves parked disabled SSH route and owned IDs',
    (tester) async {
      Stores.server.saveWithOwned(
        const Spi(
          id: 'srv-parked',
          name: 'Parked',
          routes: [
            ServerRoute(nodeId: 'n-ssh', enabled: false),
            ServerRoute(nodeId: 'n-mon', enabled: true),
          ],
        ),
        credentials: const [
          rc.SshCredential(
            id: 'c-ssh',
            ownerServerId: 'srv-parked',
            user: 'root',
            pwd: 'ssh-secret',
          ),
          rc.MonitorCredential(
            id: 'c-mon',
            ownerServerId: 'srv-parked',
            pwd: 'mon-secret',
          ),
        ],
        nodes: [
          const SshNode(
            id: 'n-ssh',
            ownerServerId: 'srv-parked',
            host: '10.0.0.5',
            port: 22,
            credentialId: 'c-ssh',
          ),
          MonitorNode(
            id: 'n-mon',
            ownerServerId: 'srv-parked',
            url: Uri.parse('https://monitor.example.com:3770'),
            credentialId: 'c-mon',
          ),
        ],
      );
      final spi = Stores.server.fetchOne('srv-parked')!;

      await pumpApp(tester, ServerEditPage(args: ServerEditArgs(spi)));

      // Opens in Simple mode; switch to Advanced -> disabled SSH route must remain.
      await tester.tap(find.text(app_locale.l10n.routeEditorAdvanced));
      await tester.pumpAndSettle();
      expect(find.textContaining('root@10.0.0.5'), findsWidgets);
      expect(find.textContaining('monitor.example.com'), findsWidgets);

      // Tap SSH route row -> password Input must have onReveal auth guard.
      await tester.tap(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.textContaining('root@10.0.0.5'),
        ),
      );
      await tester.pumpAndSettle();
      final pwdInput = tester.widget<Input>(
        find.byWidgetPredicate((w) => w is Input && w.label == libL10n.pwd),
      );
      expect(pwdInput.onReveal, isNotNull);

      // Dismiss route editor sheet, switch back to Simple mode, and save ->
      // existing owned node/credential IDs and disabled SSH route must persist.
      await tester.tap(find.text(libL10n.cancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(app_locale.l10n.routeEditorSimple));
      await tester.pumpAndSettle();
      final revBefore =
          Stores.server.db
              .select('SELECT rev FROM server WHERE id = ?;', ['srv-parked'])
              .single['rev'] as int;
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();

      final revAfter =
          Stores.server.db
              .select('SELECT rev FROM server WHERE id = ?;', ['srv-parked'])
              .single['rev'] as int;
      expect(revAfter, greaterThan(revBefore));
      final saved = Stores.server.fetchOne('srv-parked')!;
      expect(
        saved.routes,
        const [
          ServerRoute(nodeId: 'n-ssh', enabled: false),
          ServerRoute(nodeId: 'n-mon', enabled: true),
        ],
      );
      expect(
        (Stores.node.fetchOneRaw('n-ssh') as SshNode?)?.credentialId,
        'c-ssh',
      );
      expect(
        (Stores.node.fetchOneRaw('n-mon') as MonitorNode?)?.credentialId,
        'c-mon',
      );
    },
  );

  testWidgets(
    'ServerEditPage Tailscale draft does not write TailscaleNode to DB before save',
    (tester) async {
      Stores.tailscaleAccount.put(
        const TailscaleAccount(id: 'ts-lazy', name: 'LazyNet'),
      );
      expect(Stores.node.fetchShared(kind: NodeKind.tailscale), isEmpty);

      await pumpApp(
        tester,
        const ServerEditPage(
          args: ServerEditArgs.draft(
            (name: 'TsBox', host: '100.64.0.9', port: 22, user: 'ops'),
            tailscaleAccountId: 'ts-lazy',
          ),
        ),
      );

      // Opening the page with a Tailscale draft must not mutate Stores.node yet.
      expect(Stores.node.fetchShared(kind: NodeKind.tailscale), isEmpty);
      expect(find.textContaining('ops@100.64.0.9'), findsWidgets);
    },
  );

  testWidgets(
    'ServerEditPage draft with missing Tailscale account stays in Advanced mode instead of direct Simple fallback',
    (tester) async {
      await pumpApp(
        tester,
        const ServerEditPage(
          args: ServerEditArgs.draft(
            (name: 'MissingTsBox', host: '100.64.0.12', port: 22, user: 'ops'),
            tailscaleAccountId: 'ts-deleted',
          ),
        ),
      );

      // Must open in Advanced mode with the missing hop visible, not direct Simple form.
      expect(find.text(app_locale.l10n.routeAddRoute), findsOneWidget);
      expect(find.textContaining('ops@100.64.0.12'), findsWidgets);
      expect(
        find.text('→ ?${RouteIds.tailscaleNode('ts-deleted')}'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'confirmDeletePrivateKey lists affected servers and shared credentials',
    (tester) async {
      const pki = PrivateKeyInfo(id: 'k1', name: 'ProdKey', key: 'pem');
      Stores.key.put(pki);
      Stores.credential.put(
        const rc.SshCredential(
          id: 'c-sh',
          name: 'TeamKeyCred',
          user: 'ops',
          keyIds: ['k1'],
        ),
      );
      Stores.server.saveWithOwned(
        const Spi(id: 's1', name: 'ApiBox', routes: [ServerRoute(nodeId: 'n1')]),
        nodes: const [
          SshNode(
            id: 'n1',
            ownerServerId: 's1',
            host: '10.0.0.8',
            port: 22,
            credentialId: 'c-sh',
          ),
        ],
      );

      bool? confirmed;
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                confirmed = await confirmDeletePrivateKey(context, pki);
              },
              child: const Text('DelKey'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('DelKey'));
      await tester.pumpAndSettle();

      expect(find.text('ApiBox'), findsOneWidget);
      expect(find.text('TeamKeyCred'), findsOneWidget);
      await tester.tap(find.text(libL10n.cancel));
      await tester.pumpAndSettle();
      expect(confirmed, isFalse);
    },
  );

  testWidgets(
    'SshProxyEditPage clears credentials when pasted URI changes endpoint and preserves them when unchanged',
    (tester) async {
      const existing = SshProxy(
        id: 'p-cred',
        name: 'corp',
        type: SshProxyType.socks5,
        host: 'old.example.com',
        port: 1080,
        user: 'alice',
        pwd: 'secret',
      );
      Stores.sshProxy.put(existing);

      await pumpApp(
        tester,
        const SshProxyEditPage(args: SshProxyEditPageArgs(proxy: existing)),
      );

      TextField fieldWithLabel(String label) {
        final input = find.byWidgetPredicate(
          (w) => w is Input && w.label == label,
        );
        return tester.widget<TextField>(
          find.descendant(of: input, matching: find.byType(TextField)),
        );
      }

      await tester.enterText(
        textFieldFor(libL10n.host),
        'socks5://old.example.com:1080',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.host).controller!.text, 'old.example.com');
      expect(fieldWithLabel(libL10n.user).controller!.text, 'alice');
      expect(fieldWithLabel(libL10n.pwd).controller!.text, 'secret');

      await tester.enterText(
        textFieldFor(libL10n.host),
        'socks5://new.example.com:1080',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.host).controller!.text, 'new.example.com');
      expect(fieldWithLabel(libL10n.user).controller!.text, isEmpty);
      expect(fieldWithLabel(libL10n.pwd).controller!.text, isEmpty);
    },
  );

  testWidgets(
    'SharedNodeEditPage and RouteItemEditor build without throwing for credential-less node kinds',
    (tester) async {
      await pumpApp(
        tester,
        const SharedNodeEditPage(
          key: ValueKey('tc-node-edit'),
          args: SharedNodeEditArgs(initialKind: NodeKind.tailcat),
        ),
      );
      expect(find.text(app_locale.l10n.tailcatAddress), findsOneWidget);

      await pumpApp(
        tester,
        const SharedNodeEditPage(
          key: ValueKey('cmd-node-edit'),
          args: SharedNodeEditArgs(initialKind: NodeKind.command),
        ),
      );
      expect(find.text('ProxyCommand'), findsOneWidget);

      await pumpApp(
        tester,
        Consumer(
          builder: (context, ref, _) => Scaffold(
            body: TextButton(
              onPressed: () => showRouteItemEditorSheet(
                context,
                ref: ref,
                serverId: 'srv-local',
                draft: const RouteDraftState(),
                routeIndex: null,
                allowLocal: true,
                tailcatAvailable: false,
              ),
              child: const Text('OpenEditor'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OpenEditor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(app_locale.l10n.thisDevice));
      await tester.pumpAndSettle();
      expect(find.text(libL10n.ok), findsOneWidget);
    },
  );

  test(
    'RouteDraftState.fromStored lifts legacy Tailscale hops, alterUrl, and Monitor fallbackAddr',
    () {
      const tsAcc = TailscaleAccount(id: 'ts-1', name: 'CorpNet');
      const spi = Spi(
        id: 'srv-legacy',
        name: 'LegacyBox',
        ssh: legacy.SshCredential(
          ip: '100.64.0.10',
          port: 22,
          user: 'root',
          alterUrl: 'ops@198.51.100.10:2222',
          tailscaleAccountId: 'ts-1',
        ),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.10:3770',
          fallbackAddr: 'https://198.51.100.10:3770',
          tailscaleAccountId: 'ts-1',
        ),
      );

      final draft = RouteDraftState.fromStored(
        spi,
        allNodes: const {},
        allCreds: const {},
        tailscaleAccounts: const {'ts-1': tsAcc},
      );

      expect(draft.routes, hasLength(4));
      expect(draft.pendingTailscaleNodes.values.single.accountId, 'ts-1');
      final sshNodes = draft.ownedNodes.values.whereType<SshNode>().toList();
      expect(sshNodes, hasLength(2));
      expect(sshNodes.map((n) => n.host), ['100.64.0.10', '198.51.100.10']);
      expect(sshNodes.every((n) => n.via != null), isTrue);
      final monNodes = draft.ownedNodes.values.whereType<MonitorNode>().toList();
      expect(monNodes, hasLength(2));
      expect(
        monNodes.map((n) => n.url.toString()),
        ['https://100.64.0.10:3770', 'https://198.51.100.10:3770'],
      );
      expect(monNodes.every((n) => n.via != null), isTrue);
    },
  );

  test(
    'RouteDraftState.rekeyCollidingPendingTailscale keeps pending hop intact across pruned and mergedMaps',
    () {
      const foreignCollision = SshNode(
        id: '__pending_ts_ts-1',
        name: 'ForeignBastion',
        host: '198.51.100.5',
        port: 22,
        credentialId: 'c-foreign',
      );
      const pendingTs = TailscaleNode(
        id: '__pending_ts_ts-1',
        name: 'CorpNet',
        accountId: 'ts-1',
      );
      const ownedSsh = SshNode(
        id: 'n-owned',
        ownerServerId: 'srv-1',
        host: '100.64.0.20',
        port: 22,
        credentialId: 'c-owned',
        via: '__pending_ts_ts-1',
      );
      const draft = RouteDraftState(
        routes: [ServerRoute(nodeId: 'n-owned')],
        ownedNodes: {'n-owned': ownedSsh},
        ownedCredentials: {
          'c-owned': rc.SshCredential(
            id: 'c-owned',
            ownerServerId: 'srv-1',
            user: 'root',
          ),
        },
        pendingTailscaleNodes: {'__pending_ts_ts-1': pendingTs},
      );
      final storeNodes = {'__pending_ts_ts-1': foreignCollision};

      final rekeyed = draft.rekeyCollidingPendingTailscale(storeNodes);
      final newKey = rekeyed.keyRemap['__pending_ts_ts-1'];
      expect(newKey, isNotNull);
      expect(newKey, isNot('__pending_ts_ts-1'));
      expect(rekeyed.draft.ownedNodes['n-owned']?.via, newKey);
      expect(rekeyed.draft.pendingTailscaleNodes[newKey]?.accountId, 'ts-1');

      final pruned = rekeyed.draft.pruned(storeNodes);
      expect(pruned.pendingTailscaleNodes.keys, [newKey]);
      expect(pruned.ownedNodes['n-owned']?.via, newKey);

      final merged = pruned.mergedMaps(
        serverId: 'srv-1',
        storeNodes: storeNodes,
        storeCreds: const {},
      );
      expect(merged.nodesById['__pending_ts_ts-1'], foreignCollision);
      expect(merged.nodesById[newKey], isA<TailscaleNode>());
      expect(merged.nodesById['n-owned']?.via, newKey);
    },
  );
}
