import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/tailscale/edit.dart';
import 'package:server_box/view/page/tailscale/list.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/tailscale_peers_sheet.dart';

import '../helpers/test_db.dart';

void main() {
  late TailscaleManager previousManager;

  setUp(() async {
    previousManager = TailscaleManager.shared;
    await openTestDb();
    await Stores.setting.init();
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() async {
    TailscaleManager.shared = previousManager;
    await getIt.reset();
    await closeTestDb();
  });

  Widget wrap(Widget child, {List<Spi> servers = const []}) {
    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        serversProvider.overrideWith(() => _StaticServers(servers)),
        privateKeyProvider.overrideWithValue(const PrivateKeyState()),
      ],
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
    expect(find.text(libL10n.empty), findsAtLeastNWidgets(1));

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

    expect(find.text('personal'), findsAtLeastNWidgets(1));
    expect(find.textContaining('hs.example.com'), findsAtLeastNWidgets(1));
    // Usage count pill in sidebar and linked server chip in detail pane.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('box'), findsOneWidget);
    // Live login status and manual sign-in button are visible in detail pane.
    expect(
      find.text(app_locale.l10n.tailscaleStateDisconnected),
      findsAtLeastNWidgets(1),
    );
    expect(find.text(app_locale.l10n.tailscaleSignIn), findsOneWidget);
  });

  testWidgets('TailscaleAccountEditPage validates fields, saves in place, and reveals manual login', (
    tester,
  ) async {
    TailscaleAccount? savedCallback;
    await tester.pumpWidget(
      wrap(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-new-ts'),
              onPressed: () => TailscaleAccountEditPage.route.go(
                context,
                args: TailscaleAccountEditPageArgs(
                  onSaved: (acc) => savedCallback = acc,
                ),
              ),
              child: const Text('New account'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-new-ts')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Invalid control URL is rejected and keeps the editor open.
    await tester.enterText(textFieldFor(libL10n.name), 'homelab');
    await tester.enterText(
      textFieldFor(app_locale.l10n.tailscaleControlUrl),
      'ftp://invalid.example.com',
    );
    await tester.pump();
    await tester.tap(find.text(libL10n.save));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('open-new-ts')), findsNothing);
    expect(Stores.tailscaleAccount.fetch(), isEmpty);

    // Valid Headscale URL + hostname saves in place and reveals status + login.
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final created = Stores.tailscaleAccount.fetchByName('homelab');
    expect(created, isNotNull);
    expect(savedCallback?.id, created!.id);
    expect(created.controlUrl, 'https://hs.homelab.test');
    expect(created.hostname, 'serverbox-lab');
    expect(created.authMode, TailscaleAuthMode.interactive);

    // Stays on the saved account so user sees current status and can sign in.
    expect(find.byKey(const ValueKey('open-new-ts')), findsNothing);
    expect(find.text(app_locale.l10n.tailscaleStateDisconnected), findsOneWidget);
    expect(find.text(app_locale.l10n.tailscaleSignIn), findsOneWidget);

    // Drain BakSyncer.syncSoon debounce timer.
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('TailscaleAccountEditPage opens existing auth-key account cleanly', (
    tester,
  ) async {
    const acc = TailscaleAccount(
      id: 'ts-auth-edit',
      name: 'auth-acc',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-secret',
    );
    Stores.tailscaleAccount.put(acc);

    await tester.pumpWidget(
      wrap(
        const TailscaleAccountEditPage(
          args: TailscaleAccountEditPageArgs(account: acc),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);

    final authKeyInput = tester.widget<Input>(
      find.byWidgetPredicate(
        (w) => w is Input && w.label == app_locale.l10n.tailscaleAuthKey,
      ),
    );
    expect(authKeyInput.onReveal, isNotNull);
  });

  testWidgets('TailscaleAccountEditPage shows inline peers when running, toggles MagicDNS, and drafts ServerEditPage', (
    tester,
  ) async {
    final rawStatus = jsonEncode({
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
    final mgr = TailscaleManager(
      engine: _FakeTailscaleEngine(rawStatus),
      stateRootResolver: () async => '/fake/ts',
      defaultHostnameResolver: () => 'test-device',
      statusParser: _testParseStatus,
    );
    TailscaleManager.shared = mgr;

    const acc = TailscaleAccount(
      id: 'ts-peers-inline',
      name: 'homelab',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-1',
    );
    Stores.tailscaleAccount.put(acc);
    await mgr.ensureRunning(acc);

    await tester.pumpWidget(
      wrap(
        const TailscaleAccountEditPage(
          args: TailscaleAccountEditPageArgs(account: acc),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text(app_locale.l10n.tailscalePeers), findsOneWidget);
    expect(find.text(app_locale.l10n.tailscalePeersOnline(2, 3)), findsOneWidget);
    expect(find.text(app_locale.l10n.tailscaleViewAllPeers(3)), findsNothing);
    expect(find.byType(TailscalePeerTile), findsNWidgets(3));
    expect(find.byIcon(Icons.add), findsNWidgets(2));
    expect(find.textContaining('100.64.0.10'), findsOneWidget);
    expect(find.textContaining('nas.example.ts.net'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('MagicDNS'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('MagicDNS'));
    await tester.pump();
    expect(find.textContaining('nas.example.ts.net'), findsOneWidget);
    expect(find.textContaining('100.64.0.10'), findsNothing);

    await tester.tap(find.text('IPv4'));
    await tester.pump();
    expect(find.textContaining('100.64.0.10'), findsOneWidget);

    final nasTile = find.ancestor(
      of: find.text('nas'),
      matching: find.byType(TailscalePeerTile),
    );
    final nasAdd = find.descendant(
      of: nasTile,
      matching: find.byIcon(Icons.add),
    );
    await tester.scrollUntilVisible(
      nasAdd,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(nasAdd);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(ServerEditPage), findsOneWidget);
    final serverEdit = find.byType(ServerEditPage);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: serverEdit,
              matching: textFieldFor(libL10n.name),
            ),
          )
          .controller!
          .text,
      'nas',
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: serverEdit,
              matching: textFieldFor(libL10n.host),
            ),
          )
          .controller!
          .text,
      '100.64.0.10',
    );

    final sshAdv = find.text(app_locale.l10n.sshAdvanced);
    await tester.scrollUntilVisible(
      sshAdv,
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.tap(sshAdv);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('homelab'), findsWidgets);
  });

  testWidgets('TailscaleAccountEditPage collapses >5 peers and opens searchable peer sheet', (
    tester,
  ) async {
    final peerMap = <String, Object?>{
      for (var i = 1; i <= 7; i++)
        'p$i': {
          'ID': 'id-$i',
          'HostName': 'peer-$i',
          'DNSName': 'peer-$i.example.ts.net.',
          'OS': 'linux',
          'Online': true,
          'TailscaleIPs': ['100.64.0.$i'],
        },
    };
    final rawStatus = jsonEncode({
      'BackendState': 'Running',
      'CurrentTailnet': {
        'Name': 'big.ts.net',
        'MagicDNSSuffix': 'example.ts.net',
        'MagicDNSEnabled': true,
      },
      'Peer': peerMap,
    });
    final mgr = TailscaleManager(
      engine: _FakeTailscaleEngine(rawStatus),
      stateRootResolver: () async => '/fake/ts',
      defaultHostnameResolver: () => 'test-device',
      statusParser: _testParseStatus,
    );
    TailscaleManager.shared = mgr;

    const acc = TailscaleAccount(
      id: 'ts-peers-many',
      name: 'fleet',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-2',
    );
    Stores.tailscaleAccount.put(acc);
    await mgr.ensureRunning(acc);

    await tester.pumpWidget(
      wrap(
        const TailscaleAccountEditPage(
          args: TailscaleAccountEditPageArgs(account: acc),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(TailscalePeerTile), findsNWidgets(5));
    final viewAll = find.text(app_locale.l10n.tailscaleViewAllPeers(7));
    await tester.scrollUntilVisible(
      viewAll,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(viewAll),
      alignment: 0.5,
    );
    await tester.pump();
    expect(viewAll, findsOneWidget);
    await tester.tap(viewAll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(SearchPill), findsOneWidget);
    final searchField = find.descendant(
      of: find.byType(SearchPill),
      matching: find.byType(TextField),
    );
    await tester.enterText(searchField, 'peer-6');
    await tester.pump();

    final sheetTiles = find.descendant(
      of: find.byType(SheetScaffold),
      matching: find.byType(TailscalePeerTile),
    );
    expect(sheetTiles, findsOneWidget);
    expect(
      find.descendant(of: sheetTiles, matching: find.text('peer-6')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheetTiles, matching: find.text('peer-1')),
      findsNothing,
    );
  });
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
        tailnet: 'example.ts.net',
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

final class _StaticServers extends ServersNotifier {
  _StaticServers(this.initial);

  final List<Spi> initial;

  @override
  ServersState build() => ServersState(
    servers: {for (final s in initial) s.id: s},
    serverOrder: [for (final s in initial) s.id],
  );
}
