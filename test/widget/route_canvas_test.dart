import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/route_batch_apply.dart';
import 'package:server_box/view/page/server/edit/route_canvas.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/page/server/edit/route_editor.dart';

import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
  });

  tearDown(() async {
    await closeTestDb();
  });

  Future<void> pumpWidget(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(1100, 760),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (ctx, c) =>
              ResponsivePoints.builder(ctx, ToastHost(child: c!)),
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(body: child);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('RouteTopologyCanvas draws shared hop once and enforces device-only Tailscale node', (
    tester,
  ) async {
    const tsAcc = TailscaleAccount(id: 'ts-1', name: 'CorpNet');
    Stores.tailscaleAccount.put(tsAcc);
    const tsNode = TailscaleNode(
      id: 'ts-node-1',
      name: 'CorpNet',
      accountId: 'ts-1',
    );
    Stores.node.put(tsNode);

    const cred = rc.SshCredential(
      id: 'c-1',
      ownerServerId: 'srv-1',
      user: 'root',
    );
    const monCred = rc.MonitorCredential(
      id: 'c-mon',
      ownerServerId: 'srv-1',
      pwd: 'pw',
    );
    const sshDest = SshNode(
      id: 'n-ssh',
      ownerServerId: 'srv-1',
      host: '100.64.0.10',
      port: 22,
      credentialId: 'c-1',
      via: 'ts-node-1',
    );
    final monDest = MonitorNode(
      id: 'n-mon',
      ownerServerId: 'srv-1',
      url: Uri.parse('https://100.64.0.10:3770'),
      credentialId: 'c-mon',
      via: 'ts-node-1',
    );

    var latestDraft = RouteDraftState(
      routes: const [
        ServerRoute(nodeId: 'n-ssh'),
        ServerRoute(nodeId: 'n-mon'),
      ],
      ownedNodes: {'n-ssh': sshDest, 'n-mon': monDest},
      ownedCredentials: const {'c-1': cred, 'c-mon': monCred},
    );

    await pumpWidget(
      tester,
      SingleChildScrollView(
        child: RouteEditorSection(
          serverId: 'srv-1',
          draft: latestDraft,
          otherIsLocal: false,
          tailcatAvailable: false,
          persistedCredIdsWithPwd: const {},
          onChanged: (next) => latestDraft = next,
          onPromoted: (_, _) {},
        ),
      ),
    );

    // Anchor + single deduplicated Tailscale hop + 2 destination cards.
    expect(find.byKey(const ValueKey('canvas_node_this_device')), findsOneWidget);
    expect(find.byKey(const ValueKey('canvas_node_ts-node-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('canvas_node_n-ssh')), findsOneWidget);
    expect(find.byKey(const ValueKey('canvas_node_n-mon')), findsOneWidget);

    // Tapping Tailscale hop opens actions WITHOUT Change hop (device-only).
    await tester.tap(find.byKey(const ValueKey('canvas_node_ts-node-1')));
    await tester.pumpAndSettle();
    expect(find.text(app_locale.l10n.routeCanvasAddRouteVia), findsOneWidget);
    expect(find.text(app_locale.l10n.routeCanvasChangeHop), findsNothing);
    // Dismiss sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Tapping SSH destination offers Change hop and can rewire to direct.
    await tester.tap(find.byKey(const ValueKey('canvas_node_n-ssh')));
    await tester.pumpAndSettle();
    expect(find.text(app_locale.l10n.routeCanvasChangeHop), findsOneWidget);
    await tester.tap(find.text(app_locale.l10n.routeCanvasChangeHop));
    await tester.pumpAndSettle();
    await tester.tap(find.text(app_locale.l10n.sshRouteDirect));
    await tester.pumpAndSettle();

    expect((latestDraft.ownedNodes['n-ssh'] as SshNode).via, isNull);
  });

  testWidgets('RouteCanvasPage shows docked inspector on wide screens and toggles route on strip', (
    tester,
  ) async {
    const cred = rc.SshCredential(
      id: 'c-1',
      ownerServerId: 'srv-1',
      user: 'root',
    );
    const sshDest = SshNode(
      id: 'n-ssh',
      ownerServerId: 'srv-1',
      host: '10.0.0.5',
      port: 22,
      credentialId: 'c-1',
    );
    const draft = RouteDraftState(
      routes: [ServerRoute(nodeId: 'n-ssh')],
      ownedNodes: {'n-ssh': sshDest},
      ownedCredentials: {'c-1': cred},
    );

    await pumpWidget(
      tester,
      RouteCanvasPage(
        serverId: 'srv-1',
        initialDraft: draft,
        otherIsLocal: false,
        tailcatAvailable: false,
        persistedCredIdsWithPwd: const {},
        onPromoted: (_, _) {},
      ),
      size: const Size(1100, 760),
    );

    expect(find.byKey(const ValueKey('route_canvas_inspector')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('canvas_node_n-ssh')));
    await tester.pumpAndSettle();

    // Docked inspector exposes actions directly without opening a modal sheet.
    expect(find.text(app_locale.l10n.routeCanvasChangeHop), findsOneWidget);
    expect(find.text(app_locale.l10n.disable), findsOneWidget);
  });

  testWidgets('showRouteBatchApplySheet applies S3 routes while preserving target PVE config', (
    tester,
  ) async {
    const tsAcc = TailscaleAccount(id: 'ts-1', name: 'CorpNet');
    Stores.tailscaleAccount.put(tsAcc);
    const tsNode = TailscaleNode(
      id: 'ts-node-1',
      name: 'CorpNet',
      accountId: 'ts-1',
    );
    Stores.node.put(tsNode);

    // Persist web-01 (source) and web-02 (target with existing PVE config).
    Stores.server.saveWithOwned(
      const Spi(
        id: 'web-01',
        name: 'web-01',
        routes: [ServerRoute(nodeId: 'n-w1')],
      ),
      credentials: const [
        rc.SshCredential(id: 'c-w1', ownerServerId: 'web-01', user: 'root'),
      ],
      nodes: const [
        SshNode(
          id: 'n-w1',
          ownerServerId: 'web-01',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c-w1',
        ),
      ],
    );
    Stores.server.saveWithOwned(
      const Spi(
        id: 'web-02',
        name: 'web-02',
        routes: [ServerRoute(nodeId: 'n-w2')],
      ),
      credentials: const [
        rc.SshCredential(id: 'c-w2', ownerServerId: 'web-02', user: 'ops'),
      ],
      nodes: const [
        SshNode(
          id: 'n-w2',
          ownerServerId: 'web-02',
          host: '10.0.0.2',
          port: 22,
          credentialId: 'c-w2',
        ),
      ],
    );
    const pveCfg = PveConfig(addr: 'https://10.0.0.2:8006');
    Stores.pve.put('web-02', pveCfg);

    const draft = RouteDraftState(
      routes: [
        ServerRoute(nodeId: 'n-w1-dir'),
        ServerRoute(nodeId: 'n-w1-ts'),
      ],
      ownedNodes: {
        'n-w1-dir': SshNode(
          id: 'n-w1-dir',
          ownerServerId: 'web-01',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c-w1',
        ),
        'n-w1-ts': SshNode(
          id: 'n-w1-ts',
          ownerServerId: 'web-01',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c-w1',
          via: 'ts-node-1',
        ),
      },
      ownedCredentials: {
        'c-w1': rc.SshCredential(
          id: 'c-w1',
          ownerServerId: 'web-01',
          user: 'root',
        ),
      },
    );

    await pumpWidget(
      tester,
      Consumer(
        builder: (ctx, ref, _) {
          // Ensure providers are initialized against test DB.
          ref.watch(serversProvider);
          ref.watch(routeNodesProvider);
          ref.watch(routeCredentialsProvider);
          ref.watch(tailscaleAccountProvider);
          return Center(
            child: FilledButton(
              onPressed: () => showRouteBatchApplySheet(
                ctx,
                ref: ref,
                sourceServerId: 'web-01',
                sourceDraft: draft,
              ),
              child: const Text('open_batch'),
            ),
          );
        },
      ),
    );

    await tester.tap(find.text('open_batch'));
    await tester.pumpAndSettle();

    // web-02 appears with live substituted route preview.
    expect(find.text('web-02'), findsOneWidget);
    expect(find.textContaining('10.0.0.2:22'), findsOneWidget);

    await tester.tap(find.text('web-02'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('${libL10n.ok} (1)'));
    await tester.pumpAndSettle();

    final savedW2 = Stores.server.fetchOne('web-02')!;
    expect(savedW2.routes, hasLength(2));
    final w2Nodes = [
      for (final r in savedW2.routes) Stores.node.fetchOneRaw(r.nodeId)! as SshNode,
    ];
    expect(w2Nodes.every((n) => n.host == '10.0.0.2'), isTrue);
    expect(w2Nodes.map((n) => n.via).toList(), [null, 'ts-node-1']);
    // Existing PVE config on web-02 must remain intact.
    expect(Stores.pve.fetch('web-02')?.addr, 'https://10.0.0.2:8006');
  });

  testWidgets(
    'RouteTopologyCanvas reports actual fit zoom below 100% and sets boundaryMargin to cover viewport',
    (tester) async {
      const cred = rc.SshCredential(id: 'c-1', ownerServerId: 'srv', user: 'root');
      const h1 = SshNode(
        id: 'h1',
        ownerServerId: 'srv',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-1',
      );
      const h2 = SshNode(
        id: 'h2',
        ownerServerId: 'srv',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c-1',
        via: 'h1',
      );
      const h3 = SshNode(
        id: 'h3',
        ownerServerId: 'srv',
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c-1',
        via: 'h2',
      );
      const dest = SshNode(
        id: 'dest',
        ownerServerId: 'srv',
        host: '10.0.0.4',
        port: 22,
        credentialId: 'c-1',
        via: 'h3',
      );
      const draft = RouteDraftState(
        routes: [ServerRoute(nodeId: 'dest')],
        ownedNodes: {'h1': h1, 'h2': h2, 'h3': h3, 'dest': dest},
        ownedCredentials: {'c-1': cred},
      );

      await pumpWidget(
        tester,
        SizedBox(
          width: 320,
          child: RouteTopologyCanvas(
            serverId: 'srv',
            draft: draft,
            expanded: false,
            otherIsLocal: false,
            tailcatAvailable: false,
            persistedCredIdsWithPwd: const {},
            onChanged: (_) {},
            onPromoted: (_, _) {},
          ),
        ),
        size: const Size(360, 640),
      );

      // Fit scale on a 5-column chain in a 320px viewport is well below 100%.
      expect(find.text('100%'), findsNothing);
      final viewer = tester.widget<InteractiveViewer>(
        find.byKey(const ValueKey('route_topology_canvas_viewer')),
      );
      final scale = viewer.transformationController!.value.getMaxScaleOnAxis();
      expect(scale, lessThan(0.5));
      expect(find.text('${(scale * 100).round()}%'), findsOneWidget);
      // Vertical boundaryMargin must be expanded beyond the base 80px so
      // InteractiveViewer allows zooming out to `minScale`.
      expect(viewer.boundaryMargin.vertical, greaterThan(160.0));
    },
  );

  testWidgets(
    'showRouteItemEditorSheet rejects seeded shared destination whose via changed on sync',
    (tester) async {
      const cred = rc.SshCredential(id: 'c-sh', name: 'Shared', user: 'root');
      const bastionA = SshNode(
        id: 'b-a',
        name: 'Bastion A',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-sh',
      );
      const bastionB = SshNode(
        id: 'b-b',
        name: 'Bastion B',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c-sh',
      );
      const sharedDest = SshNode(
        id: 'd-shared',
        name: 'Shared App',
        host: '10.0.1.5',
        port: 22,
        credentialId: 'c-sh',
        via: 'b-a',
      );
      Stores.credential.put(cred);
      Stores.node.put(bastionA);
      Stores.node.put(bastionB);
      Stores.node.put(sharedDest);

      RouteDraftState? confirmed;
      WidgetRef? capturedRef;
      await pumpWidget(
        tester,
        Consumer(
          builder: (ctx, ref, _) {
            capturedRef = ref;
            ref.watch(routeNodesProvider);
            ref.watch(routeCredentialsProvider);
            return Center(
              child: FilledButton(
                onPressed: () async {
                  confirmed = await showRouteItemEditorSheet(
                    ctx,
                    ref: ref,
                    serverId: 'srv',
                    draft: const RouteDraftState(),
                    routeIndex: null,
                    initialViaNodeId: 'b-a',
                    allowLocal: false,
                    tailcatAvailable: false,
                    persistedCredIdsWithPwd: const {},
                  );
                },
                child: const Text('open_seeded'),
              ),
            );
          },
        ),
      );

      await tester.tap(find.text('open_seeded'));
      await tester.pumpAndSettle();

      // Pick the shared destination currently routed via Bastion A.
      await tester.tap(find.text(app_locale.l10n.routeUseSharedNode));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shared App'));
      await tester.pumpAndSettle();
      expect(find.text('Shared App'), findsOneWidget);

      // Simulate sync rewiring Shared App to Bastion B before confirmation.
      Stores.node.put(sharedDest.copyWith(via: () => 'b-b'));
      capturedRef!.read(routeNodesProvider.notifier).reload();
      await tester.pumpAndSettle();

      // Confirm must fail and keep the editor open.
      await tester.tap(find.text(libL10n.ok));
      await tester.pumpAndSettle();
      expect(confirmed, isNull);
      expect(find.text('?d-shared'), findsOneWidget);
    },
  );

  testWidgets(
    'ServersNotifier.saveRoutes forgets session sudo password when Tailcat peer changes',
    (tester) async {
      SudoPassword.forgetAll();
      addTearDown(SudoPassword.forgetAll);

      const cred = rc.SshCredential(id: 'c-tc', ownerServerId: 'tc-srv', user: 'root');
      const tcA = TailcatNode(
        id: 'tc-a',
        ownerServerId: 'tc-srv',
        address: 'tc-peer-a',
      );
      const sshA = SshNode(
        id: 'ssh-tc',
        ownerServerId: 'tc-srv',
        host: 'tailcat',
        port: 22,
        credentialId: 'c-tc',
        via: 'tc-a',
      );
      const spiA = Spi(
        id: 'tc-srv',
        name: 'tc-srv',
        routes: [ServerRoute(nodeId: 'ssh-tc')],
      );
      Stores.server.saveWithOwned(
        spiA,
        credentials: const [cred],
        nodes: const [tcA, sshA],
      );

      late ProviderContainer container;
      await pumpWidget(
        tester,
        Consumer(
          builder: (ctx, ref, _) {
            container = ProviderScope.containerOf(ctx);
            ref.watch(serversProvider);
            return const SizedBox.shrink();
          },
        ),
      );

      final current = container.read(serversProvider).servers['tc-srv']!;
      SudoPassword.remember('tc-srv', 'session-secret');
      expect(SudoPassword.typed('tc-srv'), 'session-secret');

      // Switch Tailcat peer A -> peer B while keeping SSH host/port/user identical.
      const tcB = TailcatNode(
        id: 'tc-a',
        ownerServerId: 'tc-srv',
        address: 'tc-peer-b',
      );
      await container.read(serversProvider.notifier).saveRoutes(
        current,
        current,
        expectedOwnedCredentials: const {'c-tc': cred},
        expectedOwnedNodes: const {'tc-a': tcA, 'ssh-tc': sshA},
        ownedCredentials: const [cred],
        ownedNodes: const [tcB, sshA],
      );

      expect(SudoPassword.typed('tc-srv'), isNull);

      // Adding a Monitor route without changing the SSH route/path retains
      // the session sudo password.
      final afterSwitch = container.read(serversProvider).servers['tc-srv']!;
      SudoPassword.remember('tc-srv', 'session-secret-2');
      const monCred = rc.MonitorCredential(
        id: 'c-mon',
        ownerServerId: 'tc-srv',
      );
      final monNode = MonitorNode(
        id: 'mon-1',
        ownerServerId: 'tc-srv',
        url: Uri.parse('https://10.0.0.9:3770'),
        credentialId: 'c-mon',
      );
      await container.read(serversProvider.notifier).saveRoutes(
        afterSwitch,
        afterSwitch.copyWith(
          routes: const [
            ServerRoute(nodeId: 'ssh-tc'),
            ServerRoute(nodeId: 'mon-1'),
          ],
        ),
        expectedOwnedCredentials: const {'c-tc': cred},
        expectedOwnedNodes: const {'tc-a': tcB, 'ssh-tc': sshA},
        ownedCredentials: const [cred, monCred],
        ownedNodes: [tcB, sshA, monNode],
      );
      expect(SudoPassword.typed('tc-srv'), 'session-secret-2');
    },
  );

  testWidgets('RouteCanvasPage converges identical destinations and edits individual routes from inspector (#2156)', (
    tester,
  ) async {
    const bastionCred = rc.SshCredential(
      id: 'c-bastion',
      name: 'Bastion Cred',
      user: 'ops',
    );
    Stores.credential.put(bastionCred);
    const bastion = SshNode(
      id: 'hop-bastion',
      name: 'Bastion',
      host: '198.51.100.10',
      port: 22,
      credentialId: 'c-bastion',
    );
    const tsAcc = TailscaleAccount(id: 'ts-1', name: 'CorpNet');
    Stores.tailscaleAccount.put(tsAcc);
    const tsNode = TailscaleNode(
      id: 'hop-ts',
      name: 'CorpNet',
      accountId: 'ts-1',
    );
    Stores.node.put(bastion);
    Stores.node.put(tsNode);

    const cred = rc.SshCredential(
      id: 'c-priv',
      ownerServerId: 'srv-priv',
      user: 'testuser',
    );
    const r1 = SshNode(
      id: 'n-direct',
      ownerServerId: 'srv-priv',
      host: '172.31.20.10',
      port: 22,
      credentialId: 'c-priv',
    );
    const r2 = SshNode(
      id: 'n-via-bastion',
      ownerServerId: 'srv-priv',
      host: '172.31.20.10',
      port: 22,
      credentialId: 'c-priv',
      via: 'hop-bastion',
    );
    const r3 = SshNode(
      id: 'n-via-ts',
      ownerServerId: 'srv-priv',
      host: '172.31.20.10',
      port: 22,
      credentialId: 'c-priv',
      via: 'hop-ts',
    );

    var latestDraft = const RouteDraftState(
      routes: [
        ServerRoute(nodeId: 'n-direct', enabled: true),
        ServerRoute(nodeId: 'n-via-bastion', enabled: true),
        ServerRoute(nodeId: 'n-via-ts', enabled: true),
      ],
      ownedNodes: {
        'n-direct': r1,
        'n-via-bastion': r2,
        'n-via-ts': r3,
      },
      ownedCredentials: {'c-priv': cred},
    );

    await pumpWidget(
      tester,
      RouteCanvasPage(
        serverId: 'srv-priv',
        initialDraft: latestDraft,
        otherIsLocal: false,
        tailcatAvailable: false,
        persistedCredIdsWithPwd: const {},
        onPromoted: (_, _) {},
        onDraftChanged: (next) => latestDraft = next,
      ),
      size: const Size(1100, 760),
    );

    // Only ONE converged destination card is rendered instead of 3 duplicates.
    expect(find.byKey(const ValueKey('canvas_node_n-direct')), findsOneWidget);
    expect(find.byKey(const ValueKey('canvas_node_n-via-bastion')), findsNothing);
    expect(find.byKey(const ValueKey('canvas_node_n-via-ts')), findsNothing);
    expect(find.text('#1–#3'), findsOneWidget);

    // Tapping the converged card shows per-route controls in the inspector.
    await tester.tap(find.byKey(const ValueKey('canvas_node_n-direct')));
    await tester.pumpAndSettle();

    final inspector = find.byKey(const ValueKey('route_canvas_inspector'));
    expect(
      find.descendant(of: inspector, matching: find.text(app_locale.l10n.sshRouteDirect)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: inspector, matching: find.text('→ Bastion')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: inspector, matching: find.text('→ CorpNet')),
      findsOneWidget,
    );

    // Toggling the second route's SwitchX disables ONLY route #2.
    final switches = find.descendant(of: inspector, matching: find.byType(SwitchX));
    expect(switches, findsNWidgets(3));
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();
    expect(latestDraft.routes[0].enabled, isTrue);
    expect(latestDraft.routes[1].enabled, isFalse);
    expect(latestDraft.routes[2].enabled, isTrue);

    // Clicking #1 chip in the bottom strip after selecting the converged card
    // focuses #1 first (does NOT immediately disable it); a second tap toggles.
    final chip1 = find.byKey(const ValueKey('canvas-strip-0-n-direct'));
    await tester.tap(chip1);
    await tester.pumpAndSettle();
    expect(latestDraft.routes[0].enabled, isTrue);
    await tester.tap(chip1);
    await tester.pumpAndSettle();
    expect(latestDraft.routes[0].enabled, isFalse);

    // Tapping an incoming-edge priority badge selects that specific route
    // instead of clearing selection via the canvas background.
    final edgeBadge2 = find.byKey(
      const ValueKey('canvas_edge_badge_hop-bastion_n-direct'),
    );
    expect(edgeBadge2, findsOneWidget);
    await tester.tap(edgeBadge2);
    await tester.pumpAndSettle();
    // Inspector remains open on the converged card and #2 chip is selected.
    expect(
      find.descendant(of: inspector, matching: find.text('→ Bastion')),
      findsOneWidget,
    );
    final chip2Widget = tester.widget<InputChip>(
      find.descendant(
        of: find.byKey(const ValueKey('canvas-strip-1-n-via-bastion')),
        matching: find.byType(InputChip),
      ),
    );
    expect(chip2Widget.selected, isTrue);
  });

  testWidgets('Change hop picker lists eligible converged destination members individually', (
    tester,
  ) async {
    const bastionCred = rc.SshCredential(
      id: 'c-bastion-2',
      name: 'Bastion Cred 2',
      user: 'ops',
    );
    Stores.credential.put(bastionCred);
    const bastion = SshNode(
      id: 'hop-bastion-2',
      name: 'Bastion2',
      host: '198.51.100.20',
      port: 22,
      credentialId: 'c-bastion-2',
    );
    Stores.node.put(bastion);

    const cred = rc.SshCredential(
      id: 'c-1',
      ownerServerId: 'srv-1',
      user: 'root',
    );
    // Two routes converge on 10.0.0.1:22 (direct and via Bastion2).
    const memberA = SshNode(
      id: 'n-a',
      ownerServerId: 'srv-1',
      host: '10.0.0.1',
      port: 22,
      credentialId: 'c-1',
    );
    const memberB = SshNode(
      id: 'n-b',
      ownerServerId: 'srv-1',
      host: '10.0.0.1',
      port: 22,
      credentialId: 'c-1',
      via: 'hop-bastion-2',
    );
    // Separate third route C on 10.0.0.9:22.
    const routeC = SshNode(
      id: 'n-c',
      ownerServerId: 'srv-1',
      host: '10.0.0.9',
      port: 22,
      credentialId: 'c-1',
    );

    var latestDraft = const RouteDraftState(
      routes: [
        ServerRoute(nodeId: 'n-a'),
        ServerRoute(nodeId: 'n-b'),
        ServerRoute(nodeId: 'n-c'),
      ],
      ownedNodes: {'n-a': memberA, 'n-b': memberB, 'n-c': routeC},
      ownedCredentials: {'c-1': cred},
    );

    await pumpWidget(
      tester,
      RouteCanvasPage(
        serverId: 'srv-1',
        initialDraft: latestDraft,
        otherIsLocal: false,
        tailcatAvailable: false,
        persistedCredIdsWithPwd: const {},
        onPromoted: (_, _) {},
        onDraftChanged: (next) => latestDraft = next,
      ),
      size: const Size(1100, 760),
    );

    // Select C and open Change hop picker.
    await tester.tap(find.byKey(const ValueKey('canvas_node_n-c')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(app_locale.l10n.routeCanvasChangeHop));
    await tester.pumpAndSettle();

    // Both converged members (A direct and B via Bastion2) appear as separate
    // hop choices in the picker, and picking B rewires C.via = 'n-b'.
    expect(find.text('SSH · → Bastion2'), findsOneWidget);
    await tester.tap(find.text('SSH · → Bastion2'));
    await tester.pumpAndSettle();
    expect((latestDraft.ownedNodes['n-c'] as SshNode).via, 'n-b');
  });
}
