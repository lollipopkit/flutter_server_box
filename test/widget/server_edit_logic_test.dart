import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  // The editor reads and writes the server's PVE row, which is a table of its
  // own rather than part of the record the overridden provider persists.
  setUp(() async {
    await openTestDb();
  });
  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  group('Server Edit Page Logic Tests', () {
    testWidgets('server editor preserves combined SSH credentials', (
      tester,
    ) async {
      FlutterSecureStorage.setMockInitialValues({});

      Stores.key.put(
        const PrivateKeyInfo(id: 'key-id-1', name: 'prod key', key: 'unused'),
      );
      var server = seedSshServer(
        name: 'combined-auth-server',
        host: '192.168.1.100',
        port: 22,
        user: 'root',
        pwd: 'password123',
        keyId: 'key-id-1',
        id: 'combined-auth-server-id',
      );
      Spi? persisted;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serversProvider.overrideWith(
              () => _PersistingServersNotifier(
                server,
                (value) => persisted = value,
              ),
            ),
            privateKeyProvider.overrideWithValue(
              const PrivateKeyState(
                keys: [PrivateKeyInfo(id: 'key-id-1', name: 'prod key', key: 'unused')],
              ),
            ),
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
                return Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-server-editor'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ServerEditPage(args: ServerEditArgs(server)),
                      ),
                    ),
                    child: const Text('Open editor'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-server-editor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // The name, not the id: an id is not something the user typed.
      expect(find.text('prod key'), findsOneWidget);
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .where((field) => field.controller.text == 'password123'),
        hasLength(1),
      );

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byKey(const ValueKey('open-server-editor')), findsOneWidget);
      expect(persisted, isNotNull);
      final restored = persisted!;
      final restoredCred = SpiRouteQuery.primarySshCredentialOf(restored);
      expect(restoredCred?.pwd, 'password123');
      // The reference is by id, which a rename cannot break.
      expect(restoredCred?.keyIds, ['key-id-1']);

      server = restored;
      await tester.tap(find.byKey(const ValueKey('open-server-editor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // The name, not the id: an id is not something the user typed.
      expect(find.text('prod key'), findsOneWidget);
      expect(
        tester
            .widgetList<EditableText>(find.byType(EditableText))
            .where((field) => field.controller.text == 'password123'),
        hasLength(1),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('an imported server keeps its key file across a save', (
      tester,
    ) async {
      // The regression this guards: `_onSave` rebuilds the credential from the
      // form, and nothing on the form types a path — so opening an imported
      // server and saving it once used to take away the only credential it had.
      FlutterSecureStorage.setMockInitialValues({});

      final server = seedSshServer(
        name: 'imported-server',
        host: '192.168.1.101',
        user: 'me',
        keyPath: '~/.ssh/id_ed25519',
        id: 'imported-server-id',
      );
      Stores.key.put(
        const PrivateKeyInfo(id: 'key-id-1', name: 'prod key', key: 'unused'),
      );
      Spi? persisted;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serversProvider.overrideWith(
              () => _PersistingServersNotifier(
                server,
                (value) => persisted = value,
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
                return Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-server-editor'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ServerEditPage(args: ServerEditArgs(server)),
                      ),
                    ),
                    child: const Text('Open editor'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-server-editor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Shown, rather than an empty key picker saying nothing is configured
      expect(find.text('~/.ssh/id_ed25519'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // No password and no stored key, but there *is* a key — so the
      // "continue without authentication?" dialog must not have appeared, and
      // the save must have gone straight through
      expect(find.byKey(const ValueKey('open-server-editor')), findsOneWidget);
      expect(persisted, isNotNull);
      final persistedCred = SpiRouteQuery.primarySshCredentialOf(persisted!);
      expect(persistedCred?.identityFiles.firstOrNull, '~/.ssh/id_ed25519');
      expect(persistedCred?.keyIds, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    group('ssh-agent', skip: !sshAgentSupported, () {
      /// The editor open on [server]; what it returns saves and answers what
      /// was persisted.
      Future<Future<Spi?> Function()> openEditor(
        WidgetTester tester,
        Spi server,
      ) async {
        Stores.key.put(
        const PrivateKeyInfo(id: 'key-id-1', name: 'prod key', key: 'unused'),
      );
      Spi? persisted;
        FlutterSecureStorage.setMockInitialValues({});
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              serversProvider.overrideWith(
                () => _PersistingServersNotifier(
                  server,
                  (value) => persisted = value,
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
                  return ServerEditPage(args: ServerEditArgs(server));
                },
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        return () async {
          final save = find.widgetWithText(FilledButton, libL10n.save);
          await tester.ensureVisible(save);
          await tester.tap(save);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          return persisted;
        };
      }

      testWidgets('switched on with no socket typed is SSH_AUTH_SOCK, and '
          'counts as a way in', (tester) async {
        final server = seedSshServer(
          name: 'agent-server',
          host: '192.168.1.103',
          user: 'me',
          id: 'agent-server-id',
        );
        final save = await openEditor(tester, server);

        final toggle = find.descendant(
          of: find.widgetWithText(ListTile, app_locale.l10n.sshAgent),
          matching: find.byType(Switch),
        );
        await tester.ensureVisible(toggle);
        await tester.pump();
        await tester.tap(toggle);
        await tester.pump();

        // No password and no key: without the agent counting, the
        // "continue without authentication?" sheet would hold the save.
        final persisted = await save();
        expect(
          SpiRouteQuery.primarySshCredentialOf(persisted!)?.identityAgent,
          rc.SshCredential.authSock,
        );
      });

      testWidgets('a socket of its own is shown and kept', (tester) async {
        const socket = '~/.1password/agent.sock';
        final withAgent = seedSshServer(
          name: 'agent-server',
          host: '192.168.1.104',
          user: 'me',
          id: 'agent-server-id',
          identityAgent: socket,
        );
        final save = await openEditor(tester, withAgent);

        expect(find.text(socket), findsOneWidget);
        final forward = find.descendant(
          of: find.widgetWithText(ListTile, app_locale.l10n.sshAgentForward),
          matching: find.byType(Switch),
        );
        await tester.ensureVisible(forward);
        await tester.pump();
        await tester.tap(forward);
        await tester.pump();

        final persisted = await save();
        final persistedCred = SpiRouteQuery.primarySshCredentialOf(persisted!);
        expect(persistedCred?.identityAgent, socket);
        expect(persistedCred?.forwardAgent, isTrue);
      });
    });

    testWidgets('key auth switched on without a key still saves', (
      tester,
    ) async {
      // Turning the switch on writes `-1` to `_keyIdx`, which stands for "on,
      // nothing picked yet" — not for a key at index -1. A guard added to stop
      // `elementAt` throwing on a key deleted from another pane read it as a
      // missing key and refused the save, so a server authenticating by
      // password could no longer be saved once that switch had been touched.
      FlutterSecureStorage.setMockInitialValues({});

      final server = seedSshServer(
        name: 'pwd-server',
        host: '192.168.1.102',
        user: 'me',
        pwd: 'hunter2',
        id: 'pwd-server-id',
      );
      Stores.key.put(
        const PrivateKeyInfo(id: 'key-id-1', name: 'prod key', key: 'unused'),
      );
      Spi? persisted;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serversProvider.overrideWith(
              () => _PersistingServersNotifier(
                server,
                (value) => persisted = value,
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
                return Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-server-editor'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ServerEditPage(args: ServerEditArgs(server)),
                      ),
                    ),
                    child: const Text('Open editor'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-server-editor')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final keyAuth = find.descendant(
        of: find.widgetWithText(ListTile, app_locale.l10n.keyAuth),
        matching: find.byType(Switch),
      );
      expect(keyAuth, findsOneWidget);
      // Scrolled to first: the form is longer than the test window, and a tap
      // at an off-screen offset lands on whatever is drawn there instead.
      await tester.ensureVisible(keyAuth);
      await tester.pump();
      await tester.tap(keyAuth);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // Asserted, so the save below is known to exercise the `-1` path: a tap
      // that missed would leave the switch off and the test passing for the
      // wrong reason.
      expect(tester.widget<Switch>(keyAuth).value, isTrue);

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Saved and popped, rather than stopped with "invalid: key". The password
      // is what authenticates it, and no stored key was ever chosen.
      expect(find.byKey(const ValueKey('open-server-editor')), findsOneWidget);
      expect(persisted, isNotNull);
      final persistedCred = SpiRouteQuery.primarySshCredentialOf(persisted!);
      expect(persistedCred?.pwd, 'hunter2');
      expect(persistedCred?.keyIds, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

  });
}

final class _PersistingServersNotifier extends ServersNotifier {
  _PersistingServersNotifier(this.initialServer, this.onPersist);

  final Spi initialServer;
  final ValueChanged<Spi> onPersist;

  @override
  ServersState build() {
    return ServersState(
      servers: {initialServer.id: initialServer},
      serverOrder: [initialServer.id],
    );
  }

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
    final Spi projected;
    if (ownedCredentials != null || ownedNodes != null) {
      Stores.server.saveWithOwned(
        spi,
        credentials: ownedCredentials ?? const [],
        nodes: ownedNodes ?? const [],
        pendingTailscaleNodes: pendingTailscaleNodes,
      );
      projected = Stores.server.fetchOne(spi.id) ?? spi;
    } else {
      projected = spi;
    }
    return old == null ? addServer(projected) : updateServer(old, projected);
  }

  @override
  Future<void> updateServer(Spi old, Spi newSpi) async {
    final persisted = Spi.fromJson(
      jsonDecode(jsonEncode(newSpi)) as Map<String, dynamic>,
    );
    onPersist(persisted);
    final servers = Map<String, Spi>.from(state.servers)
      ..remove(old.id)
      ..[persisted.id] = persisted;
    state = state.copyWith(
      servers: servers,
      serverOrder: servers.keys.toList(),
    );
  }
}
