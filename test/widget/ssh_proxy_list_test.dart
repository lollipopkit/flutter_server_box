import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';
import 'package:server_box/view/page/ssh/proxy/list.dart';

final class _FakeSshProxyNotifier extends SshProxyNotifier {
  _FakeSshProxyNotifier({this.initialProxies = const []});

  final List<SshProxy> initialProxies;

  @override
  SshProxyState build() => SshProxyState(proxies: initialProxies);

  @override
  void update(SshProxy old, SshProxy fresh) => state = state.copyWith(
    proxies: [
      for (final p in state.proxies) p.id == fresh.id ? fresh : p,
    ],
  );
}

void main() {
  Future<void> pumpList(
    WidgetTester tester, {
    List<SshProxy> proxies = const [],
    List<Spi> servers = const [],
    Size? size,
  }) async {
    if (size != null) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWithValue(
            ServersState(
              servers: {for (final s in servers) s.id: s},
              serverOrder: [for (final s in servers) s.id],
            ),
          ),
          sshProxyProvider.overrideWith(
            () => _FakeSshProxyNotifier(initialProxies: proxies),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const SshProxiesListPage();
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'wide mode shows master-detail list with protocol badges, server count, and search',
    (tester) async {
      const office = SshProxy(
        id: 'p1',
        name: 'Office SOCKS',
        type: SshProxyType.socks5,
        host: '10.0.0.10',
        port: 1080,
        user: 'alice',
        pwd: 'secret',
      );
      const corp = SshProxy(
        id: 'p2',
        name: 'Corp HTTP',
        type: SshProxyType.http,
        host: 'proxy.corp.local',
        port: 8080,
      );
      const servers = [
        Spi(
          id: 's1',
          name: 'Prod Web',
          ssh: SshCredential(ip: '10.1.0.1', proxyId: 'p1'),
        ),
        Spi(
          id: 's2',
          name: 'Prod DB',
          ssh: SshCredential(ip: '10.1.0.2', proxyId: 'p1'),
        ),
      ];

      await pumpList(
        tester,
        proxies: const [office, corp],
        servers: servers,
        size: const Size(960, 720),
      );

      expect(find.text('Office SOCKS'), findsWidgets);
      expect(find.text('SOCKS5'), findsWidgets);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Prod Web'), findsOneWidget);
      expect(find.text('Prod DB'), findsOneWidget);

      await tester.tap(find.text('Corp HTTP'));
      await tester.pump();

      final editPage = tester.widget<SshProxyEditPage>(
        find.byType(SshProxyEditPage),
      );
      expect(editPage.args?.proxy?.id, 'p2');
      expect(editPage.args?.embedded, isTrue);

      // Search miss keeps an explicitly selected editor mounted so unsaved
      // drafts are never discarded by filtering the rail.
      await tester.enterText(find.byType(TextField).first, 'not-found');
      await tester.pump();
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      expect(find.byType(SshProxyEditPage), findsOneWidget);
      expect(
        tester
            .widget<SshProxyEditPage>(find.byType(SshProxyEditPage))
            .args
            ?.proxy
            ?.id,
        'p2',
      );
    },
  );

  testWidgets('narrow mode distinguishes search-empty and opens edit/create', (
    tester,
  ) async {
    const office = SshProxy(
      id: 'p1',
      name: 'Office SOCKS',
      type: SshProxyType.socks5,
      host: '10.0.0.10',
      port: 1080,
    );
    await pumpList(
      tester,
      proxies: const [office],
      size: const Size(500, 800),
    );

    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'nope');
    await tester.pump();
    expect(find.byIcon(Icons.search_off), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();

    await tester.tap(find.text('Office SOCKS'));
    await tester.pumpAndSettle();

    final editPage = tester.widget<SshProxyEditPage>(
      find.byType(SshProxyEditPage),
    );
    expect(editPage.args?.proxy?.id, 'p1');
    expect(editPage.args?.embedded, isFalse);

    Navigator.of(tester.element(find.byType(SshProxyEditPage))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(libL10n.add));
    await tester.pumpAndSettle();

    final createPage = tester.widget<SshProxyEditPage>(
      find.byType(SshProxyEditPage),
    );
    expect(createPage.args?.proxy, isNull);
  });

  testWidgets('a save over a change stored since asks before overwriting it', (
    tester,
  ) async {
    const office = SshProxy(
      id: 'p1',
      name: 'Office SOCKS',
      host: '10.0.0.10',
      port: 1080,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1000);
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        serversProvider.overrideWithValue(const ServersState()),
        sshProxyProvider.overrideWith(
          () => _FakeSshProxyNotifier(initialProxies: const [office]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const SshProxyEditPage(
                args: SshProxyEditPageArgs(proxy: office, embedded: true),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextField, 'Office SOCKS'),
      'Mine',
    );
    // Another editor of the same proxy saves first.
    container
        .read(sshProxyProvider.notifier)
        .update(office, office.copyWith(port: 2080));
    SshProxy stored() => container.read(sshProxyProvider).proxies.single;

    Future<void> save() async {
      await tester.tap(find.text(libL10n.save));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.text(app_locale.l10n.changedElsewhereOverwrite('Office SOCKS')),
        findsOneWidget,
      );
    }

    await save();
    await tester.tap(find.text(libL10n.cancel));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(stored().name, 'Office SOCKS');
    expect(stored().port, 2080);

    await save();
    await tester.tap(find.text(libL10n.ok));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(stored().name, 'Mine');
    expect(stored().port, 1080);
  });
}
