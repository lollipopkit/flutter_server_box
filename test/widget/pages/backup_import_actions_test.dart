import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/backup/import_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/spi_fixture.dart';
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
    final (ctx, _) = await pumpHost(tester);
    final base = spiFixture(id: 'dup-id', name: 'srv-a', ip: '10.0.0.1');
    final dup = spiFixture(id: 'dup-id', name: 'srv-b', ip: '10.0.0.2');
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
}
