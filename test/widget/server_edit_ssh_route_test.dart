import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';

import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
    await Stores.setting.init();
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  Finder verticalScrollable() => find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  Future<void> openEditor(
    WidgetTester tester,
    Spi server, {
    List<Spi> extraServers = const [],
  }) async {
    Stores.server.put(server);
    for (final s in extraServers) {
      Stores.server.put(s);
    }
    final all = [server, ...extraServers];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(() => _StoreServers(all)),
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
                body: Builder(
                  builder: (context) => TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => ServerEditPage.route.go(
                      context,
                      args: ServerEditArgs(server),
                    ),
                    child: const Text('Open editor'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    // Expand SSH Advanced where the unified Route card lives.
    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.tap(sshAdv);
    await tester.pumpAndSettle();
  }

  testWidgets('switches between proxy and jump routes cleanly without conflict', (
    tester,
  ) async {
    const proxy = SshProxy(
      id: 'p1',
      name: 'office-s5',
      type: SshProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
    );
    Stores.sshProxy.put(proxy);

    const bastion = Spi(
      id: 'srv-jump',
      name: 'hk-bastion',
      ssh: SshCredential(ip: '10.0.0.1', pwd: 'pw'),
    );
    const target = Spi(
      id: 'srv-app',
      name: 'prod-app',
      ssh: SshCredential(ip: '10.0.0.2', pwd: 'pw'),
    );

    await openEditor(tester, target, extraServers: const [bastion]);

    // Default route is Direct; tap Proxy segment and pick office-s5.
    final proxySeg = find.text(app_locale.l10n.sshProxy).first;
    await tester.scrollUntilVisible(
      proxySeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(proxySeg);
    await tester.pumpAndSettle();

    final proxyRow = find.text('office-s5');
    expect(proxyRow, findsOneWidget);
    await tester.ensureVisible(proxyRow);
    await tester.tap(proxyRow);
    await tester.pumpAndSettle();

    // Save and confirm proxyId persisted with jumpIds/proxyCommand null.
    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final saved1 = Stores.server.fetchOneRaw('srv-app')!;
    expect(saved1.ssh!.proxyId, 'p1');
    expect(saved1.ssh!.resolvedJumpIds, isEmpty);
    expect(saved1.ssh!.proxyCommand, isNull);

    // Re-open with proxy already configured, switch to Jump, pick hk-bastion, save.
    await openEditor(tester, saved1, extraServers: const [bastion]);
    final jumpSeg = find.text(app_locale.l10n.sshRouteJump).first;
    await tester.scrollUntilVisible(
      jumpSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(jumpSeg);
    await tester.pumpAndSettle();

    final bastionChip = find.text('hk-bastion');
    await tester.ensureVisible(bastionChip);
    await tester.tap(bastionChip);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final saved2 = Stores.server.fetchOneRaw('srv-app')!;
    expect(saved2.ssh!.proxyId, isNull);
    expect(saved2.ssh!.resolvedJumpIds, ['srv-jump']);
    expect(saved2.ssh!.proxyCommand, isNull);
  });

  testWidgets('switches to Tailscale route and persists tailscaleAccountId without conflict', (
    tester,
  ) async {
    const account = TailscaleAccount(
      id: 'ts-work',
      name: 'work-tailnet',
      authMode: TailscaleAuthMode.interactive,
    );
    Stores.tailscaleAccount.put(account);

    const target = Spi(
      id: 'srv-ts',
      name: 'prod-ts',
      ssh: SshCredential(ip: '100.64.0.42', pwd: 'pw'),
    );

    await openEditor(tester, target);

    final tsSeg = find.text(app_locale.l10n.tailscaleAccounts).first;
    await tester.scrollUntilVisible(
      tsSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tsSeg);
    await tester.pumpAndSettle();

    final accountRow = find.text('work-tailnet');
    expect(accountRow, findsOneWidget);
    await tester.ensureVisible(accountRow);
    await tester.tap(accountRow);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    final saved = Stores.server.fetchOneRaw('srv-ts')!;
    expect(saved.ssh!.tailscaleAccountId, 'ts-work');
    expect(saved.ssh!.proxyId, isNull);
    expect(saved.ssh!.resolvedJumpIds, isEmpty);
    expect(saved.ssh!.proxyCommand, isNull);
  });

  testWidgets('Tailscale route with no account blocks save instead of silently saving Direct', (
    tester,
  ) async {
    const account = TailscaleAccount(
      id: 'ts-block',
      name: 'block-tailnet',
      authMode: TailscaleAuthMode.interactive,
    );
    Stores.tailscaleAccount.put(account);
    const target = Spi(
      id: 'srv-ts-empty',
      name: 'prod-ts-empty',
      ssh: SshCredential(ip: '100.64.0.55', pwd: 'pw'),
    );

    await openEditor(tester, target);

    final tsSeg = find.text(app_locale.l10n.tailscaleAccounts).first;
    await tester.scrollUntilVisible(
      tsSeg,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(tsSeg);
    await tester.pumpAndSettle();

    // Tap Save without choosing a Tailscale account: editor must stay open.
    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byType(ServerEditPage), findsOneWidget);
    expect(find.byKey(const ValueKey('open')), findsNothing);
  });

  testWidgets('deleting active Tailscale account inline resets route to Direct and saves cleanly', (
    tester,
  ) async {
    const account = TailscaleAccount(
      id: 'ts-inline-del',
      name: 'temp-tailnet',
      authMode: TailscaleAuthMode.interactive,
    );
    Stores.tailscaleAccount.put(account);
    const server = Spi(
      id: 'srv-ts-del',
      name: 'app-ts-del',
      ssh: SshCredential(
        ip: '100.64.0.99',
        pwd: 'pw',
        tailscaleAccountId: 'ts-inline-del',
      ),
    );

    await openEditor(tester, server);

    // Open TailscaleAccountEditPage via inline edit button and delete it.
    final editIcon = find.byTooltip(libL10n.edit).first;
    await tester.scrollUntilVisible(
      editIcon,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(editIcon);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(libL10n.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, libL10n.ok));
    await tester.pumpAndSettle();

    // Route has reset to Direct so Save succeeds cleanly with no concurrency error.
    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    expect(Stores.tailscaleAccount.fetchOne('ts-inline-del'), isNull);
    expect(
      Stores.server.fetchOneRaw('srv-ts-del')!.ssh!.tailscaleAccountId,
      isNull,
    );
  });

  testWidgets('deleting active proxy inline allows saving the server without concurrency error', (
    tester,
  ) async {
    const proxy = SshProxy(
      id: 'p-del',
      name: 'temp-s5',
      type: SshProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
    );
    Stores.sshProxy.put(proxy);
    const server = Spi(
      id: 'srv-inline-del',
      name: 'app-del',
      ssh: SshCredential(ip: '10.0.0.3', pwd: 'pw', proxyId: 'p-del'),
    );

    await openEditor(tester, server);

    // Route opens on Proxy automatically and shows inline edit icon.
    final editIcon = find.byTooltip(libL10n.edit).first;
    await tester.scrollUntilVisible(
      editIcon,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.tap(editIcon);
    await tester.pumpAndSettle();

    // Delete proxy from SshProxyEditPage and confirm.
    await tester.tap(find.byTooltip(libL10n.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, libL10n.ok));
    await tester.pumpAndSettle();

    // Back in ServerEditPage; saving must succeed (no ServerChangedConcurrently).
    await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open')), findsOneWidget);

    expect(Stores.sshProxy.fetchOne('p-del'), isNull);
    expect(Stores.server.fetchOneRaw('srv-inline-del')!.ssh!.proxyId, isNull);
  });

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

      await tester.pumpWidget(
        ProviderScope(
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
                return const SshProxyEditPage(
                  args: SshProxyEditPageArgs(proxy: existing),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      TextField fieldWithLabel(String label) {
        final input = find.byWidgetPredicate(
          (w) => w is Input && w.label == label,
        );
        return tester.widget<TextField>(
          find.descendant(of: input, matching: find.byType(TextField)),
        );
      }

      // Paste URI with the SAME endpoint and omitted credentials: preserve existing.
      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is Input && w.label == libL10n.host,
          ),
          matching: find.byType(TextField),
        ),
        'socks5://old.example.com:1080',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.host).controller!.text, 'old.example.com');
      expect(fieldWithLabel(libL10n.user).controller!.text, 'alice');
      expect(fieldWithLabel(libL10n.pwd).controller!.text, 'secret');

      // Paste URI with a DIFFERENT endpoint and omitted credentials: clear both.
      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is Input && w.label == libL10n.host,
          ),
          matching: find.byType(TextField),
        ),
        'socks5://new.example.com:1080',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.host).controller!.text, 'new.example.com');
      expect(fieldWithLabel(libL10n.user).controller!.text, isEmpty);
      expect(fieldWithLabel(libL10n.pwd).controller!.text, isEmpty);

      // Populate credentials on new.example.com, then paste a third endpoint
      // URI with only username: verifies old non-empty password is cleared.
      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is Input && w.label == libL10n.pwd,
          ),
          matching: find.byType(TextField),
        ),
        'old-secret',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.pwd).controller!.text, 'old-secret');

      await tester.enterText(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is Input && w.label == libL10n.host,
          ),
          matching: find.byType(TextField),
        ),
        'socks5://bob@third.example.com:1080',
      );
      await tester.pump();
      expect(fieldWithLabel(libL10n.host).controller!.text, 'third.example.com');
      expect(fieldWithLabel(libL10n.user).controller!.text, 'bob');
      expect(fieldWithLabel(libL10n.pwd).controller!.text, isEmpty);
    },
  );

  testWidgets(
    'SshProxyEditPage rejects stale credentials after plain endpoint edits even on username-only edit, and preserves them on same-endpoint edit',
    (tester) async {
      const existing = SshProxy(
        id: 'p-plain-edit',
        name: 'office',
        type: SshProxyType.socks5,
        host: 'old.example.com',
        port: 1080,
        user: 'alice',
        pwd: 'secret',
      );
      Stores.sshProxy.put(existing);

      Future<void> pumpProxyEditor(SshProxy target) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              key: UniqueKey(),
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
                      key: const ValueKey('open-proxy'),
                      onPressed: () => SshProxyEditPage.route.go(
                        context,
                        args: SshProxyEditPageArgs(proxy: target),
                      ),
                      child: const Text('Open proxy'),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-proxy')));
        await tester.pumpAndSettle();
      }

      Finder textFieldFor(String label) => find.descendant(
        of: find.byWidgetPredicate((w) => w is Input && w.label == label),
        matching: find.byType(TextField),
      );

      Future<void> tapSave() async {
        final saveBtn = find.text(libL10n.save);
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();
      }

      await pumpProxyEditor(existing);

      // 1. Plain host change (not a URI) without updating credentials is rejected.
      await tester.enterText(textFieldFor(libL10n.host), 'new.example.com');
      await tester.pump();
      await tapSave();
      // Page stayed open and store was not overwritten with old creds on new host.
      expect(find.byKey(const ValueKey('open-proxy')), findsNothing);
      expect(Stores.sshProxy.fetchOne('p-plain-edit')!.host, 'old.example.com');

      // 2. Editing username ONLY must not make the untouched old password valid
      //    for the new endpoint.
      await tester.enterText(textFieldFor(libL10n.user), 'bob');
      await tester.pump();
      await tapSave();
      expect(find.byKey(const ValueKey('open-proxy')), findsNothing);
      expect(Stores.sshProxy.fetchOne('p-plain-edit')!.host, 'old.example.com');

      // 3. Updating the password as well associates both creds with new.example.com
      //    and allows saving.
      await tester.enterText(textFieldFor(libL10n.pwd), 'new-secret');
      await tester.pump();
      await tapSave();
      expect(find.byKey(const ValueKey('open-proxy')), findsOneWidget);
      final updated = Stores.sshProxy.fetchOne('p-plain-edit')!;
      expect(updated.host, 'new.example.com');
      expect(updated.user, 'bob');
      expect(updated.pwd, 'new-secret');

      // 4. Port-only change on an existing proxy with credentials is rejected.
      await pumpProxyEditor(updated);
      await tester.enterText(textFieldFor(libL10n.port), '1081');
      await tester.pump();
      await tapSave();
      expect(find.byKey(const ValueKey('open-proxy')), findsNothing);
      expect(Stores.sshProxy.fetchOne('p-plain-edit')!.port, 1080);

      // 5. Same-endpoint edit (name change only) preserves existing credentials.
      await pumpProxyEditor(updated);
      await tester.enterText(textFieldFor(libL10n.name), 'office-renamed');
      await tester.pump();
      await tapSave();
      expect(find.byKey(const ValueKey('open-proxy')), findsOneWidget);
      final renamed = Stores.sshProxy.fetchOne('p-plain-edit')!;
      expect(renamed.name, 'office-renamed');
      expect(renamed.host, 'new.example.com');
      expect(renamed.user, 'bob');
      expect(renamed.pwd, 'new-secret');

      // 6. New proxy form: entering host -> user -> pwd, then adjusting default
      //    port saves cleanly without false stale-credential rejection.
      await tester.pumpWidget(
        ProviderScope(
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
                    key: const ValueKey('open-new-proxy'),
                    onPressed: () => SshProxyEditPage.route.go(context),
                    child: const Text('New proxy'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-new-proxy')));
      await tester.pumpAndSettle();
      await tester.enterText(textFieldFor(libL10n.name), 'brand-new');
      await tester.enterText(textFieldFor(libL10n.host), 'fresh.example.com');
      await tester.enterText(textFieldFor(libL10n.user), 'carol');
      await tester.enterText(textFieldFor(libL10n.pwd), 'fresh-pw');
      await tester.enterText(textFieldFor(libL10n.port), '1081');
      await tester.pump();
      await tapSave();
      expect(find.byKey(const ValueKey('open-new-proxy')), findsOneWidget);
      final created = Stores.sshProxy.fetch().firstWhere(
        (p) => p.name == 'brand-new',
      );
      expect(created.host, 'fresh.example.com');
      expect(created.port, 1081);
      expect(created.user, 'carol');
      expect(created.pwd, 'fresh-pw');

      // Drain BakSyncer.syncSoon debounce timers scheduled by SshProxyNotifier.
      await tester.pump(const Duration(seconds: 6));
    },
  );

  testWidgets(
    'ServerEditPage preserves an unresolved pending proxyId on unrelated edits and clears it when switched to Direct',
    (tester) async {
      const pendingServer = Spi(
        id: 'srv-pending-ui',
        name: 'pending-app',
        ssh: SshCredential(
          ip: '10.0.5.1',
          pwd: 'pw',
          proxyId: 'p-missing-remote',
        ),
      );
      // Seed server with an unresolved proxy via the non-strict restore/sync path.
      Stores.server.write(pendingServer);
      Stores.server.writeLinks(pendingServer, strict: false);
      Stores.server.dropCache();
      final hydrated = Stores.server.fetchOneRaw('srv-pending-ui')!;
      expect(hydrated.ssh!.proxyId, 'p-missing-remote');

      Future<void> openFor(Spi server) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              serversProvider.overrideWith(() => _StoreServers([server])),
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
                    body: Builder(
                      builder: (context) => TextButton(
                        key: const ValueKey('open-pending'),
                        onPressed: () => ServerEditPage.route.go(
                          context,
                          args: ServerEditArgs(server),
                        ),
                        child: const Text('Open editor'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-pending')));
        await tester.pumpAndSettle();
      }

      // 1. Unrelated edit (rename server) preserves the unresolved proxyId fail-closed.
      await openFor(hydrated);
      final nameField = find.descendant(
        of: find.byWidgetPredicate((w) => w is Input && w.label == libL10n.name),
        matching: find.byType(TextField),
      );
      await tester.enterText(nameField, 'pending-app-renamed');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open-pending')), findsOneWidget);

      final afterRename = Stores.server.fetchOneRaw('srv-pending-ui')!;
      expect(afterRename.name, 'pending-app-renamed');
      expect(afterRename.ssh!.proxyId, 'p-missing-remote');

      // 2. Explicitly switching route to Direct clears the pending proxyId.
      await openFor(afterRename);
      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final directSeg = find.text(app_locale.l10n.sshRouteDirect).first;
      await tester.scrollUntilVisible(
        directSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(directSeg);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open-pending')), findsOneWidget);

      final afterDirect = Stores.server.fetchOneRaw('srv-pending-ui')!;
      expect(afterDirect.ssh!.proxyId, isNull);
    },
  );

  testWidgets(
    'ServerEditPage rejects saving when a previously resolved proxy is deleted concurrently instead of throwing SQLite FK error',
    (tester) async {
      const liveProxy = SshProxy(
        id: 'p-concurrent-del',
        name: 'live-proxy',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      Stores.sshProxy.put(liveProxy);
      const server = Spi(
        id: 'srv-concurrent-del',
        name: 'app-concurrent',
        ssh: SshCredential(
          ip: '10.0.5.9',
          pwd: 'pw',
          proxyId: 'p-concurrent-del',
        ),
      );
      Stores.server.put(server);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            serversProvider.overrideWith(() => _StoreServers([server])),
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
                container = ProviderScope.containerOf(context);
                app_locale.l10n = AppLocalizations.of(context)!;
                context.setLibL10n();
                return Scaffold(
                  body: TextButton(
                    key: const ValueKey('open-concurrent'),
                    onPressed: () => ServerEditPage.route.go(
                      context,
                      args: const ServerEditArgs(server),
                    ),
                    child: const Text('Open editor'),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-concurrent')));
      await tester.pumpAndSettle();

      // Concurrently delete the proxy while the server editor is open.
      Stores.sshProxy.deleteById(liveProxy.id);
      container.read(sshProxyProvider.notifier).reload();
      await tester.pump();

      // Tapping Save must be rejected cleanly by validation (no FK exception,
      // editor stays open, and server in store was not corrupted).
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('open-concurrent')), findsNothing);
    },
  );

  group('Tailscale peer picker', () {
    late TailscaleManager previousManager;

    setUp(() {
      previousManager = TailscaleManager.shared;
    });

    tearDown(() {
      TailscaleManager.shared = previousManager;
    });

    Finder textFieldFor(String label) => find.descendant(
      of: find.byWidgetPredicate((w) => w is Input && w.label == label),
      matching: find.byType(TextField),
    );

    String statusJson() => jsonEncode({
      'BackendState': 'Running',
      'CurrentTailnet': {
        'Name': 'lab.ts.net',
        'MagicDNSSuffix': 'example.ts.net',
        'MagicDNSEnabled': true,
      },
      'Peer': {
        'a': {
          'ID': 'p-nas',
          'HostName': 'nas',
          'DNSName': 'nas.example.ts.net.',
          'OS': 'linux',
          'Online': true,
          'TailscaleIPs': ['100.64.0.10'],
        },
        'b': {
          'ID': 'p-iphone',
          'HostName': 'iphone',
          'DNSName': 'iphone.example.ts.net.',
          'OS': 'iOS',
          'Online': true,
          'TailscaleIPs': ['100.64.0.11'],
        },
        'c': {
          'ID': 'p-backup',
          'HostName': 'backup',
          'DNSName': 'backup.example.ts.net.',
          'OS': 'windows',
          'Online': false,
          'TailscaleIPs': ['100.64.0.12'],
        },
      },
    });

    testWidgets(
      'SSH Route picks a peer, filters mobile devices by default, toggles MagicDNS, and fills Host + blank Name',
      (tester) async {
        const acc = TailscaleAccount(
          id: 'ts-pick-1',
          name: 'homelab',
          authMode: TailscaleAuthMode.authKey,
          authKey: 'tskey-auth-1',
        );
        Stores.tailscaleAccount.put(acc);
        TailscaleManager.shared = TailscaleManager(
          engine: _FakeTailscaleEngine(statusJson()),
          stateRootResolver: () async => '/fake/ts',
          defaultHostnameResolver: () => 'test-device',
          statusParser: _testParseStatus,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              serversProvider.overrideWith(() => _StoreServers(const [])),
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
                    body: Builder(
                      builder: (context) => TextButton(
                        key: const ValueKey('open-draft'),
                        onPressed: () => ServerEditPage.route.go(
                          context,
                          args: const ServerEditArgs.draft((
                            name: null,
                            host: null,
                            port: null,
                            user: null,
                          )),
                        ),
                        child: const Text('Open draft'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-draft')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final sshAdv = find.text(app_locale.l10n.sshAdvanced);
        await tester.ensureVisible(sshAdv);
        await tester.tap(sshAdv);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final tsSeg = find.text(app_locale.l10n.tailscaleAccounts).first;
        await tester.ensureVisible(tsSeg);
        await tester.tap(tsSeg);
        await tester.pump();

        final accRow = find.text('homelab').last;
        await tester.ensureVisible(accRow);
        await tester.tap(accRow);
        await tester.pump();

        final pickBtn = find.text(app_locale.l10n.tailscalePickPeer);
        await Scrollable.ensureVisible(
          tester.element(pickBtn),
          alignment: 0.5,
        );
        await tester.pump();
        await tester.tap(pickBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('nas'), findsOneWidget);
        expect(find.text('iphone'), findsNothing);
        final showMobileChip = find.text(
          app_locale.l10n.tailscaleShowMobileDevices(1),
        );
        expect(showMobileChip, findsOneWidget);

        await tester.tap(showMobileChip);
        await tester.pump();
        expect(find.text('iphone'), findsOneWidget);

        await tester.tap(find.text('MagicDNS'));
        await tester.pump();
        expect(find.textContaining('nas.example.ts.net'), findsOneWidget);

        await tester.tap(find.text('nas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          tester.widget<TextField>(textFieldFor(libL10n.host)).controller!.text,
          'nas.example.ts.net',
        );
        expect(
          tester.widget<TextField>(textFieldFor(libL10n.name)).controller!.text,
          'nas',
        );
      },
    );

    testWidgets(
      'Monitor HTTP Tailscale picker formats URL with default port and preserves explicit scheme/port',
      (tester) async {
        const acc = TailscaleAccount(
          id: 'ts-mon-1',
          name: 'corp-ts',
          authMode: TailscaleAuthMode.authKey,
          authKey: 'tskey-auth-1',
        );
        Stores.tailscaleAccount.put(acc);
        TailscaleManager.shared = TailscaleManager(
          engine: _FakeTailscaleEngine(statusJson()),
          stateRootResolver: () async => '/fake/ts',
          defaultHostnameResolver: () => 'test-device',
          statusParser: _testParseStatus,
        );

        const server = Spi(
          id: 'srv-mon-pick',
          name: 'mon-srv',
          monitorHttp: MonitorHttpCredential(
            addr: 'http://100.64.0.1:8080',
            tailscaleAccountId: 'ts-mon-1',
          ),
        );
        Stores.server.put(server);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              serversProvider.overrideWith(() => _StoreServers([server])),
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
                    body: Builder(
                      builder: (context) => TextButton(
                        key: const ValueKey('open-mon'),
                        onPressed: () => ServerEditPage.route.go(
                          context,
                          args: const ServerEditArgs(server),
                        ),
                        child: const Text('Open monitor editor'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('open-mon')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final pickBtn = find.text(app_locale.l10n.tailscalePickPeer);
        await Scrollable.ensureVisible(
          tester.element(pickBtn),
          alignment: 0.5,
        );
        await tester.pump();
        await tester.tap(pickBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.tap(find.text('nas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          tester.widget<TextField>(textFieldFor('URL')).controller!.text,
          'http://100.64.0.10:8080',
        );
        expect(
          tester.widget<TextField>(textFieldFor(libL10n.name)).controller!.text,
          'mon-srv',
        );

        await tester.enterText(textFieldFor('URL'), '');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await Scrollable.ensureVisible(
          tester.element(pickBtn),
          alignment: 0.5,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tap(pickBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        await tester.tap(find.text('nas'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          tester.widget<TextField>(textFieldFor('URL')).controller!.text,
          'https://100.64.0.10:3770',
        );
      },
    );
  });
}

final class _StoreServers extends ServersNotifier {
  _StoreServers(this.initial);

  final List<Spi> initial;

  @override
  ServersState build() => ServersState(
    servers: {for (final s in initial) s.id: s},
    serverOrder: [for (final s in initial) s.id],
  );

  @override
  Future<void> reload({bool refreshConnections = true}) async {
    Stores.server.dropCache();
    final all = Stores.server.fetch();
    state = ServersState(
      servers: {for (final s in all) s.id: s},
      serverOrder: [for (final s in all) s.id],
    );
  }

  @override
  Future<void> updateServer(Spi old, Spi newSpi) async {
    final current = state.servers[old.id];
    if (current == null || !current.sameConfigAs(old)) {
      throw StateError('ServerChangedConcurrently');
    }
    Stores.server.update(old, newSpi);
    state = state.copyWith(servers: {...state.servers, newSpi.id: newSpi});
  }
}

ts_ffi.TailscaleStatusItem _testParseStatus(String raw) {
  final map = jsonDecode(raw) as Map<String, dynamic>;
  final tailnetMap = map['CurrentTailnet'] as Map<String, dynamic>?;
  final peerMap = map['Peer'] as Map<String, dynamic>? ?? const {};
  return ts_ffi.TailscaleStatusItem(
    state: map['BackendState'] as String?,
    tailnet: tailnetMap?['Name'] as String?,
    magicDnsEnabled: tailnetMap?['MagicDNSEnabled'] as bool? ?? false,
    magicDnsSuffix: tailnetMap?['MagicDNSSuffix'] as String?,
    peers: [
      for (final entry in peerMap.values.whereType<Map<String, dynamic>>())
        ts_ffi.TailscalePeerItem(
          id: entry['ID'] as String? ?? '',
          name: entry['HostName'] as String? ?? '',
          dnsName: entry['DNSName'] as String?,
          ips: [
            for (final ip in entry['TailscaleIPs'] as List<dynamic>? ?? const [])
              if (ip is String) ip,
          ],
          os: entry['OS'] as String?,
          online: entry['Online'] as bool? ?? false,
        ),
    ],
  );
}

final class _FakeTailscaleEngine implements TailscaleEngine {
  _FakeTailscaleEngine(this.rawStatus);

  final String rawStatus;
  final _handles = <String, int>{};
  int _next = 1;

  @override
  bool get isAvailable => true;

  @override
  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  }) async {
    return _handles.putIfAbsent(account.id, () => _next++);
  }

  @override
  int lookupNode(String accountId) => _handles[accountId] ?? 0;

  @override
  Future<void> startNode(int handle) async {}

  @override
  Future<void> startLoginInteractive(int handle) async {}

  @override
  Future<void> waitUp(int handle, Duration timeout) async {}

  @override
  Future<TailscaleNodeState> getState(int handle) async =>
      const TailscaleNodeState(
        state: TailscaleBackendState.running,
        ips: ['100.64.0.2'],
      );

  @override
  Future<String> statusJson(int handle, Duration timeout) async => rawStatus;

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {}

  @override
  Future<void> closeNode(int handle) async {
    _handles.removeWhere((_, v) => v == handle);
  }

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {}

  @override
  bool validateTailcatAddr(String address) => true;

  @override
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  }) {
    throw UnimplementedError();
  }
}
