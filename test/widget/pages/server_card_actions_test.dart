import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/actions.dart';
import 'package:server_box/view/page/server/widget/server_power.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._state);

  final ServerState _state;
  int refreshCalls = 0;
  int closeCalls = 0;

  @override
  ServerState build(String id) => _state;

  @override
  Future<void> refresh({bool interactive = false}) async {
    refreshCalls++;
  }

  @override
  void closeConnection() {
    closeCalls++;
  }
}

class _FakeServersNotifier extends ServersNotifier {
  _FakeServersNotifier({
    this.throwOnDelete = false,
    this.initialServers = const {},
  });

  final bool throwOnDelete;
  final Map<String, Spi> initialServers;
  final List<String> deletedIds = [];

  @override
  ServersState build() => ServersState(servers: initialServers);

  @override
  void clearManualDisconnected(String id) {}

  @override
  void markManualDisconnected(String id) {}

  @override
  Future<void> delServer(
    String id, {
    Set<String>? confirmedAffectedServerIds,
    Set<String>? confirmedServersLeftWithoutEnabledRoute,
  }) async {
    if (throwOnDelete) throw StateError('delete failed');
    deletedIds.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final listInterfaces = ServerConnections.listInterfaces;
  setUp(() async {
    await openTestDb();
    // A real interface list is I/O the widget test's fake time never completes.
    ServerConnections.listInterfaces = () async => const [];
  });
  tearDown(() async {
    ServerConnections.listInterfaces = listInterfaces;
    await closeTestDb();
  });

  Future<(BuildContext, WidgetRef)> pumpHost(
    WidgetTester tester, {
    _FakeServerNotifier? serverNotifier,
    String? serverId,
    _FakeServersNotifier? servers,
  }) async {
    late BuildContext ctx;
    late WidgetRef ref;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (serverNotifier != null && serverId != null)
            serverProvider(serverId).overrideWith(() => serverNotifier),
          if (servers != null) serversProvider.overrideWith(() => servers),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, r, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              ctx = context;
              ref = r;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (ctx, ref);
  }

  ServerState makeSrv({
    String id = 'srv-1',
    String name = 'Web01',
    String ip = '10.0.0.10',
    ServerConn conn = ServerConn.disconnected,
  }) {
    return ServerState(
      spi: seedSshServer(id: id, name: name, host: ip),
      conn: conn,
      status: InitStatus.status,
    );
  }

  testWidgets('serverActions varies by connection state and onSelect', (
    tester,
  ) async {
    final disconnected = makeSrv(conn: ServerConn.disconnected);
    final serverNotifier = _FakeServerNotifier(disconnected);
    final servers = _FakeServersNotifier(
      initialServers: {disconnected.spi.id: disconnected.spi},
    );
    final (ctx, ref) = await pumpHost(
      tester,
      serverNotifier: serverNotifier,
      serverId: disconnected.spi.id,
      servers: servers,
    );

    final disActions = serverActions(ctx, ref, disconnected);
    final disLabels = disActions.map((a) => a.text).toList();

    expect(disLabels, isNot(contains(libL10n.select)));
    expect(disLabels, contains(libL10n.edit));
    expect(disLabels, contains(libL10n.copy));
    expect(disLabels, contains(app_locale.l10n.copyLink));
    expect(disLabels, contains(libL10n.share));
    expect(disLabels, contains(app_locale.l10n.connect));
    expect(disLabels, isNot(contains(app_locale.l10n.disconnect)));
    expect(disLabels, contains(libL10n.delete));
    for (final f in ServerPower.funcs) {
      expect(disLabels, isNot(contains(ServerPower.label(f))));
    }

    // Copy action includes displayAddr note
    final copyAction = disActions.firstWhere((a) => a.text == libL10n.copy);
    expect(copyAction.note, SpiRouteQuery.displayAddrOf(disconnected.spi));

    // Connect action refreshes via serverConnectionsProvider
    final connectAction = disActions.firstWhere(
      (a) => a.text == app_locale.l10n.connect,
    );
    connectAction.onTap();
    await tester.pump();
    expect(serverNotifier.refreshCalls, 1);

    // Connected server with onSelect includes select, disconnect, and power controls
    var selected = 0;
    final connected = makeSrv(conn: ServerConn.finished);
    final connActions = serverActions(
      ctx,
      ref,
      connected,
      onSelect: () => selected++,
    );
    final connLabels = connActions.map((a) => a.text).toList();

    expect(connActions.first.text, libL10n.select);
    connActions.first.onTap();
    expect(selected, 1);

    expect(connLabels, contains(app_locale.l10n.disconnect));
    expect(connLabels, isNot(contains(app_locale.l10n.connect)));
    for (final f in ServerPower.funcs) {
      final act = connActions.firstWhere((a) => a.text == ServerPower.label(f));
      expect(act.destructive, isTrue);
    }

    // Disconnect action closes server via serverConnectionsProvider
    final disconnectAction = connActions.firstWhere(
      (a) => a.text == app_locale.l10n.disconnect,
    );
    disconnectAction.onTap();
    await tester.pump();
    expect(serverNotifier.closeCalls, 1);
  });

  testWidgets('delete action confirms before deleting and handles cancel', (
    tester,
  ) async {
    final servers = _FakeServersNotifier();
    final (ctx, ref) = await pumpHost(tester, servers: servers);
    final srv = makeSrv(id: 'del-1', name: 'OldBox');

    final deleteAction = serverActions(ctx, ref, srv).last;
    expect(deleteAction.text, libL10n.delete);
    expect(deleteAction.destructive, isTrue);

    // Dismiss sheet without confirming
    deleteAction.onTap();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.text(libL10n.askContinue('${libL10n.delete} ${libL10n.server}(OldBox)')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(servers.deletedIds, isEmpty);

    // Confirm deletion
    deleteAction.onTap();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(servers.deletedIds, ['del-1']);
  });

  testWidgets('delete action shows error sheet when delServer throws', (
    tester,
  ) async {
    final servers = _FakeServersNotifier(throwOnDelete: true);
    final (ctx, ref) = await pumpHost(tester, servers: servers);
    final srv = makeSrv(id: 'del-err', name: 'ErrBox');

    serverActions(ctx, ref, srv).last.onTap();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('delete failed'), findsOneWidget);
  });

  testWidgets('serverMenuHead renders name and listLine or displayAddr fallback', (
    tester,
  ) async {
    final disconnected = makeSrv(
      id: 'srv-alpha',
      name: 'Alpha',
      ip: '10.1.2.3',
      conn: ServerConn.disconnected,
    );
    final failed = makeSrv(
      id: 'srv-beta',
      name: 'Beta',
      ip: '10.1.2.4',
      conn: ServerConn.failed,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: Column(
                children: [
                  serverMenuHead(disconnected),
                  serverMenuHead(failed),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text(SpiRouteQuery.displayAddrOf(disconnected.spi)), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text(libL10n.fail), findsOneWidget);
  });

  testWidgets('showServerActions opens sheet without at and popup with at', (
    tester,
  ) async {
    final (ctx, ref) = await pumpHost(tester);
    final srv = makeSrv(name: 'Edge01');

    // Sheet mode (at == null)
    final sheetFuture = showServerActions(ctx, ref, srv);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Edge01'), findsOneWidget);
    expect(find.text(libL10n.edit), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await sheetFuture;

    // Popup mode (at != null with header)
    final popupFuture = showServerActions(
      ctx,
      ref,
      srv,
      at: const Offset(100, 100),
      header: serverMenuHead(srv),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Edge01'), findsOneWidget);
    expect(find.text(libL10n.delete), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await popupFuture;
  });
}
