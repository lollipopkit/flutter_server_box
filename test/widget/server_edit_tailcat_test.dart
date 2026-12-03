import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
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

  Future<void> openEditor(WidgetTester tester, {Spi? server}) async {
    if (server != null) {
      Stores.server.put(server);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(
            () => _StoreServers(server == null ? const [] : [server]),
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
                body: Builder(
                  builder: (context) => TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => ServerEditPage.route.go(
                      context,
                      args: server == null ? null : ServerEditArgs(server),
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
  }

  testWidgets(
    'creates and saves a Tailcat SSH server without requiring a host IP',
    (tester) async {
      const addr = 'tcAQIDBAUGBwgJCgsMDQ4PEA';
      const derp = 'https://derp.example.com/derpmap.json';

      await openEditor(tester);

      // Fill Name, Port, User, and Password (leaving Host empty).
      await tester.enterText(
        find.widgetWithText(Input, libL10n.name),
        'my-tailcat-box',
      );
      await tester.enterText(find.widgetWithText(Input, libL10n.port), '2222');
      await tester.enterText(find.widgetWithText(Input, libL10n.user), 'ops');
      await tester.enterText(
        find.widgetWithText(Input, libL10n.pwd),
        'pass123',
      );

      // Expand SSH Advanced and select the Tailcat route.
      final sshAdv = find.text(app_locale.l10n.sshAdvanced);
      await tester.scrollUntilVisible(
        sshAdv,
        300,
        scrollable: verticalScrollable(),
      );
      await tester.tap(sshAdv);
      await tester.pumpAndSettle();

      final tcSeg = find.text(app_locale.l10n.sshRouteTailcat).first;
      await tester.scrollUntilVisible(
        tcSeg,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.tap(tcSeg);
      await tester.pumpAndSettle();

      // Tailcat address input is obscured by default (secret capability token).
      final addrInput = find.widgetWithText(Input, app_locale.l10n.tailcatAddress);
      expect(addrInput, findsOneWidget);
      expect(tester.widget<Input>(addrInput).obscureText, isTrue);

      await tester.enterText(addrInput, addr);
      await tester.enterText(
        find.widgetWithText(Input, app_locale.l10n.tailcatDerpMapUrl),
        derp,
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Save without ever filling in a Host/IP.
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open')), findsOneWidget);

      final saved = Stores.server.fetch().single;
      expect(saved.name, 'my-tailcat-box');
      expect(saved.ssh, isNotNull);
      expect(saved.ssh!.ip, SshCredential.tailcatPlaceholderHost);
      expect(saved.ssh!.port, 2222);
      expect(saved.ssh!.user, 'ops');
      expect(saved.ssh!.tailcatAddress, addr);
      expect(saved.ssh!.tailcatDerpMapUrl, derp);
      expect(saved.ssh!.proxyId, isNull);
      expect(saved.ssh!.proxyCommand, isNull);
      expect(saved.ssh!.resolvedJumpIds, isEmpty);
      expect(saved.displayAddr, 'ops@tailcat:2222');
      expect(saved.displayAddr, isNot(contains(addr)));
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
  Future<void> addServer(Spi spi) async {
    Stores.server.put(spi);
    state = state.copyWith(
      servers: {...state.servers, spi.id: spi},
      serverOrder: [...state.serverOrder, spi.id],
    );
  }

  @override
  Future<void> updateServer(Spi old, Spi newSpi) async {
    Stores.server.update(old, newSpi);
    state = state.copyWith(servers: {...state.servers, newSpi.id: newSpi});
  }
}
