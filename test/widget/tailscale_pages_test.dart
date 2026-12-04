import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/secret.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/tailscale/edit.dart';
import 'package:server_box/view/page/tailscale/list.dart';

import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PveStore>(PveStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    getIt.registerSingleton<SshProxyStore>(SshProxyStore());
    getIt.registerSingleton<TailscaleAccountStore>(TailscaleAccountStore());
    getIt.registerSingleton<SudoPasswordStore>(SudoPasswordStore());
    await Stores.setting.init();
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() async {
    await getIt.reset();
    await closeTestDb();
  });

  Widget wrap(Widget child, {List<Spi> servers = const []}) {
    return ProviderScope(
      key: UniqueKey(),
      overrides: [serversProvider.overrideWith(() => _StaticServers(servers))],
      child: MaterialApp(
        builder: ResponsivePoints.builder,
        locale: const Locale('en'),
        localizationsDelegates: const [...app_locale.appLocalizationsDelegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return child;
          },
        ),
      ),
    );
  }

  Finder textFieldFor(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is Input && w.label == label),
    matching: find.byType(TextField),
  );

  testWidgets('TailscaleAccountsListPage shows empty state and lists accounts with usage count', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const TailscaleAccountsListPage()));
    await tester.pumpAndSettle();
    expect(find.text(libL10n.empty), findsOneWidget);

    const acc = TailscaleAccount(
      id: 'ts-list-1',
      name: 'personal',
      controlUrl: 'https://hs.example.com',
      authMode: TailscaleAuthMode.interactive,
    );
    const srv = Spi(
      id: 'srv-list-1',
      name: 'box',
      ssh: SshCredential(ip: '100.64.0.1', tailscaleAccountId: 'ts-list-1'),
    );
    Stores.tailscaleAccount.put(acc);
    Stores.server.put(srv);

    await tester.pumpWidget(
      wrap(const TailscaleAccountsListPage(), servers: const [srv]),
    );
    await tester.pumpAndSettle();

    expect(find.text('personal'), findsOneWidget);
    expect(find.textContaining('hs.example.com'), findsOneWidget);
    expect(find.textContaining(app_locale.l10n.bmcAccountShared(1)), findsOneWidget);
  });

  testWidgets('TailscaleAccountEditPage validates fields and saves new account', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-new-ts'),
              onPressed: () => TailscaleAccountEditPage.route.go(context),
              child: const Text('New account'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-new-ts')));
    await tester.pumpAndSettle();

    // Invalid control URL is rejected and keeps the editor open.
    await tester.enterText(textFieldFor(libL10n.name), 'homelab');
    await tester.enterText(
      textFieldFor(app_locale.l10n.tailscaleControlUrl),
      'ftp://invalid.example.com',
    );
    await tester.pump();
    await tester.tap(find.text(libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-new-ts')), findsNothing);
    expect(Stores.tailscaleAccount.fetch(), isEmpty);

    // Valid Headscale URL + hostname saves cleanly and pops back.
    await tester.enterText(
      textFieldFor(app_locale.l10n.tailscaleControlUrl),
      'https://hs.homelab.test',
    );
    await tester.enterText(
      textFieldFor(app_locale.l10n.tailscaleHostname),
      'serverbox-lab',
    );
    await tester.pump();
    await tester.tap(find.text(libL10n.save));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-new-ts')), findsOneWidget);

    final created = Stores.tailscaleAccount.fetchByName('homelab');
    expect(created, isNotNull);
    expect(created!.controlUrl, 'https://hs.homelab.test');
    expect(created.hostname, 'serverbox-lab');
    expect(created.authMode, TailscaleAuthMode.interactive);

    // Drain BakSyncer.syncSoon debounce timer.
    await tester.pump(const Duration(seconds: 6));
  });
}

final class _StaticServers extends ServersNotifier {
  _StaticServers(this.initial);

  final List<Spi> initial;

  @override
  ServersState build() => ServersState(
    servers: {for (final s in initial) s.id: s},
    serverOrder: [for (final s in initial) s.id],
  );
}
