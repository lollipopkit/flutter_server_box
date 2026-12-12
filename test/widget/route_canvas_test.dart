import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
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
}
