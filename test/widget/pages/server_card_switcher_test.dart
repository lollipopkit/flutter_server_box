import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/card/switcher.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

class _StubServerNotifier extends ServerNotifier {
  _StubServerNotifier(this._state);

  final ServerState _state;

  @override
  ServerState build(String id) => _state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  ServerState makeSrv({
    required String id,
    required String name,
    required String ip,
    List<String>? tags,
    ServerConn conn = ServerConn.finished,
  }) {
    return ServerState(
      spi: seedSshServer(id: id, name: name, host: ip, tags: tags),
      conn: conn,
      status: InitStatus.status,
    );
  }

  Future<BuildContext> pumpHost(
    WidgetTester tester,
    List<ServerState> servers,
  ) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          for (final s in servers)
            serverProvider(s.spi.id).overrideWith(() => _StubServerNotifier(s)),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              ctx = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return ctx;
  }

  testWidgets('groups by tag alphabetically, shows current check, and returns tapped id', (
    tester,
  ) async {
    final servers = [
      makeSrv(
        id: 's1',
        name: 'App01',
        ip: '10.0.0.1',
        tags: ['prod', 'eu'],
      ),
      makeSrv(
        id: 's2',
        name: 'Db01',
        ip: '10.0.0.2',
        tags: ['prod'],
        conn: ServerConn.failed,
      ),
      makeSrv(
        id: 's3',
        name: 'Lab01',
        ip: '10.0.0.3',
        conn: ServerConn.disconnected,
      ),
    ];

    final ctx = await pumpHost(tester, servers);
    final future = showServerSwitcher(
      ctx,
      ids: const ['s1', 's2', 's3'],
      current: 's2',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Tag headings sorted alphabetically (#EU before #PROD) and ALL for untagged
    expect(find.text('#EU'), findsOneWidget);
    expect(find.text('#PROD'), findsOneWidget);
    expect(find.text(libL10n.all.toUpperCase()), findsOneWidget);

    // Multi-tag server appears under both #EU and #PROD
    expect(find.text('App01'), findsNWidgets(2));
    expect(find.text('Db01'), findsOneWidget);
    expect(find.text('Lab01'), findsOneWidget);

    // Current server has a check icon
    expect(find.byIcon(Icons.check), findsOneWidget);

    // Tap untagged server to pick it
    await tester.ensureVisible(find.text('Lab01'));
    await tester.pump();
    await tester.tap(find.text('Lab01'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(await future, 's3');
  });

  testWidgets('omits ALL heading when every server is untagged', (tester) async {
    final servers = [
      makeSrv(id: 'u1', name: 'Solo1', ip: '10.0.1.1'),
      makeSrv(id: 'u2', name: 'Solo2', ip: '10.0.1.2'),
    ];

    final ctx = await pumpHost(tester, servers);
    final future = showServerSwitcher(
      ctx,
      ids: const ['u1', 'u2'],
      current: null,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(libL10n.all.toUpperCase()), findsNothing);
    expect(find.text('Solo1'), findsOneWidget);
    expect(find.text('Solo2'), findsOneWidget);

    // Dismissing returns null
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await future, isNull);
  });

  testWidgets('filters by name, address, #tag, and shows needle when empty', (
    tester,
  ) async {
    final servers = [
      makeSrv(id: 'f1', name: 'Alpha', ip: '192.168.1.10', tags: ['gpu']),
      makeSrv(id: 'f2', name: 'Beta', ip: '192.168.2.20', tags: ['web']),
      makeSrv(id: 'f3', name: 'Gamma', ip: '10.9.9.9'),
    ];

    final ctx = await pumpHost(tester, servers);
    final future = showServerSwitcher(
      ctx,
      ids: const ['f1', 'f2', 'f3'],
      current: 'f1',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final field = find.byType(TextField);

    // Filter by name (case-insensitive)
    await tester.enterText(field, 'BETA');
    await tester.pump();
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Gamma'), findsNothing);

    // Filter by address
    await tester.enterText(field, '10.9.9');
    await tester.pump();
    expect(find.text('Gamma'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    // Filter by #tag
    await tester.enterText(field, '#gpu');
    await tester.pump();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    expect(find.text('Gamma'), findsNothing);

    // Bare '#' matches all servers
    await tester.enterText(field, '#');
    await tester.pump();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Gamma'), findsOneWidget);

    // No match displays the trimmed lowercase needle
    await tester.enterText(field, '  NoSuchHost  ');
    await tester.pump();
    expect(find.text('nosuchhost'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);

    // Clean close
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await future, isNull);
  });
}
