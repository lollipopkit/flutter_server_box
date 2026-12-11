import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/local/server.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';

import '../helpers/test_db.dart';

/// The connection half of the server editor: two switches, an order, and what
/// happens to a method's configuration when it is switched off.
///
/// Off used to mean the fields were dropped on save, so turning a method back
/// on meant typing the host, the account and the key again. The whole point of
/// these tests is that the record keeps what the form is hiding.
void main() {
  // The editor reads and writes the server's PVE row, which is a table of its
  // own rather than part of the record the overridden provider persists.
  setUp(() async {
    await openTestDb();
    // A new server's save checks its id against the stored ones.
  });
  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  const both = Spi(
    name: 'lkd',
    id: 'lkd-id',
    ssh: SshCredential(ip: '10.0.0.4', port: 22, user: 'root', pwd: 'pw'),
    monitorHttp: MonitorHttpCredential(addr: 'https://agent:3770'),
    preferredTransport: ServerTransport.monitorHttp,
  );

  /// Opens the editor on [server] and hands back what a save would persist,
  /// read through JSON the way storage reads it.
  Future<Spi? Function()> pumpEditor(
    WidgetTester tester,
    Spi server, {
    List<Spi> others = const [],
    ServerEditArgs? args,
  }) async {
    FlutterSecureStorage.setMockInitialValues({});
    Spi? persisted;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(
            () => _PersistingServersNotifier(
              server,
              (v) => persisted = v,
              others: others,
            ),
          ),
          privateKeyProvider.overrideWithValue(const PrivateKeyState()),
        ],
        child: MaterialApp(
          builder: ResponsivePoints.builder,
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return ServerEditPage(args: args ?? ServerEditArgs(server));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return () => persisted;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('both methods are listed, the leading one numbered 1', (
    tester,
  ) async {
    await pumpEditor(tester, both);

    expect(find.text(app_locale.l10n.monitorAgent), findsOneWidget);
    expect(find.text('SSH'), findsWidgets);
    expect(find.text(app_locale.l10n.connection.toUpperCase()), findsOneWidget);
    // Order and addresses remain visible without redundant role labels: the
    // number says when a method is dialled, the row says where.
    final agentRow = find.ancestor(
      of: find.text('https://agent:3770'),
      matching: find.byType(Row),
    );
    final sshRow = find.ancestor(
      of: find.text('root@10.0.0.4:22'),
      matching: find.byType(Row),
    );
    expect(
      find.descendant(of: agentRow.first, matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sshRow.first, matching: find.text('2')),
      findsOneWidget,
    );
  });

  testWidgets('switching a method off keeps its configuration', (tester) async {
    final persisted = await pumpEditor(tester, both);

    // The agent's switch. Both rows carry one, so it is found by its row.
    final agentRow = find.ancestor(
      of: find.text(app_locale.l10n.monitorAgent),
      matching: find.byType(CardX),
    );
    await tester.tap(
      find.descendant(of: agentRow.first, matching: find.byType(Switch)).first,
    );
    await settle(tester);

    expect(find.text(app_locale.l10n.transportSectionOff), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await settle(tester);

    final saved = persisted();
    expect(saved, isNotNull);
    expect(saved!.monitorEnabled, isFalse);
    expect(
      saved.monitorHttp?.addr,
      'https://agent:3770',
      reason: 'off keeps the settings — that is the whole of what off means',
    );
    expect(saved.monitorOn, isNull, reason: 'and nothing dials them');
    // The order survives too: turning SSH back on must not have to re-decide
    // which of the two leads.
    expect(saved.preferredTransport, ServerTransport.monitorHttp);
  });

  testWidgets('a server with both switched off is not saved', (tester) async {
    final persisted = await pumpEditor(tester, both);

    for (final label in [app_locale.l10n.monitorAgent, 'SSH']) {
      final row = find
          .ancestor(of: find.text(label), matching: find.byType(CardX))
          .first;
      await tester.tap(
        find.descendant(of: row, matching: find.byType(Switch)).first,
      );
      await settle(tester);
    }

    // Said in the form rather than refused as a gesture: which of the two the
    // app objected to is not something a switch that will not move can say.
    expect(find.text(app_locale.l10n.transportNoneOn), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await settle(tester);

    expect(persisted(), isNull);
  });

  group('a draft from a link', () {
    const draft = (
      name: null,
      host: 'example.com',
      port: 2222,
      user: 'deploy',
    );

    testWidgets('fills the form of a new server', (tester) async {
      await pumpEditor(tester, both, args: const ServerEditArgs.draft(draft));

      expect(find.widgetWithText(TextField, 'example.com'), findsWidgets);
      expect(find.widgetWithText(TextField, '2222'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'deploy'), findsOneWidget);
      // New, not the server the notifier happens to hold: nothing to delete.
      expect(find.byIcon(Icons.delete), findsNothing);
    });

    testWidgets('is saved as a new server, never over another', (
      tester,
    ) async {
      final persisted = await pumpEditor(
        tester,
        both,
        args: const ServerEditArgs.draft(draft),
      );
      // What a link never carries, and the user types.
      await tester.enterText(find.widgetWithText(TextField, libL10n.pwd), 'pw');
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await settle(tester);

      final saved = persisted();
      expect(saved, isNotNull);
      expect(saved!.id, isNot(both.id));
      expect(saved.ssh?.ip, 'example.com');
      expect(saved.ssh?.port, 2222);
      expect(saved.ssh?.user, 'deploy');
      // No name in the link: the host stands in, as for a discovered server.
      expect(saved.name, 'example.com');
    });
  });

  group('this device', () {
    const me = Spi(name: 'me', id: 'me-id', local: true);
    // Nothing to offer where this build cannot read this device.
    final unsupported = !LocalServer.isSupported;

    testWidgets('is offered while no server is it', (tester) async {
      await pumpEditor(tester, both);
      expect(find.text(app_locale.l10n.thisDevice), findsOneWidget);
    }, skip: unsupported);

    testWidgets('is not offered once another server is it', (tester) async {
      // Two would be one machine polled twice under two names.
      await pumpEditor(tester, both, others: [me]);
      expect(find.text(app_locale.l10n.thisDevice), findsNothing);
    }, skip: unsupported);

    testWidgets('stays on the server that is it', (tester) async {
      // Its own switch, or it could never be turned back into a remote one.
      await pumpEditor(tester, me);
      expect(find.text(app_locale.l10n.thisDevice), findsWidgets);
    }, skip: unsupported);
  });
}

final class _PersistingServersNotifier extends ServersNotifier {
  _PersistingServersNotifier(
    this.initialServer,
    this.onPersist, {
    this.others = const [],
  });

  final Spi initialServer;
  final ValueChanged<Spi> onPersist;
  final List<Spi> others;

  @override
  ServersState build() => ServersState(
    servers: {
      for (final s in [initialServer, ...others]) s.id: s,
    },
    serverOrder: [initialServer.id, for (final s in others) s.id],
  );

  @override
  Future<void> save(
    Spi? old,
    Spi spi, {
    Map<String, rc.Credential>? expectedOwnedCredentials,
    Map<String, Node>? expectedOwnedNodes,
    List<rc.Credential>? ownedCredentials,
    List<Node>? ownedNodes,
    Map<String, TailscaleNode> pendingTailscaleNodes = const {},
    Set<String> clearedPendingViaNodeIds = const {},
    PveConfig? pve,
    BmcCfg? bmc,
    String? sudoPassword,
    bool updateSudoPassword = false,
  }) {
    final projected = ownedCredentials != null || ownedNodes != null
        ? LegacySpi.project(
            base: spi,
            nodesById: {
              for (final n in Stores.node.fetch()) n.id: n,
              for (final n in ownedNodes ?? const <Node>[]) n.id: n,
            },
            credentialsById: {
              for (final c in Stores.credential.fetch()) c.id: c,
              for (final c in ownedCredentials ?? const <rc.Credential>[])
                c.id: c,
            },
          )
        : spi;
    return old == null ? addServer(projected) : updateServer(old, projected);
  }

  @override
  Future<void> addServer(Spi spi) async {
    onPersist(Spi.fromJson(jsonDecode(jsonEncode(spi)) as Map<String, dynamic>));
  }

  @override
  Future<void> updateServer(Spi old, Spi newSpi) async {
    // Through JSON, because that is what the record goes through on its way to
    // storage: a field the model carries and the wire drops would pass a test
    // that only looked at the object.
    onPersist(
      Spi.fromJson(jsonDecode(jsonEncode(newSpi)) as Map<String, dynamic>),
    );
  }
}
