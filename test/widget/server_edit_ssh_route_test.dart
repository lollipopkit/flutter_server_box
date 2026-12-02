import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/secret.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';

import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PveStore>(PveStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    getIt.registerSingleton<SshProxyStore>(SshProxyStore());
    getIt.registerSingleton<SudoPasswordStore>(SudoPasswordStore());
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
    if (current != old) {
      throw StateError('ServerChangedConcurrently');
    }
    Stores.server.update(old, newSpi);
    state = state.copyWith(servers: {...state.servers, newSpi.id: newSpi});
  }
}
