import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/tab/func_bar.dart';
import 'package:server_box/view/page/server/widget/server_func_btns.dart';

import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._state);

  final ServerState _state;

  @override
  ServerState build(String id) => _state;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<void> pumpBar(
    WidgetTester tester, {
    required ServerState state,
    double openValue = 1.0,
    bool visible = true,
    bool topStrip = false,
  }) async {
    final openAnim = AlwaysStoppedAnimation<double>(openValue);
    final visNotifier = ValueNotifier<bool>(visible);
    addTearDown(visNotifier.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverProvider(state.spi.id).overrideWith(
            () => _FakeServerNotifier(state),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: ServerOpenFuncBar(
                  id: state.spi.id,
                  open: openAnim,
                  visible: visNotifier,
                  topStrip: topStrip,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('renders ServerFuncBar with open animation opacity', (
    tester,
  ) async {
    final spi = spiFixture(id: 'fb-1', name: 'Web1', ip: '198.51.100.10');
    final state = ServerState(
      spi: spi,
      conn: ServerConn.finished,
      status: InitStatus.status,
    );

    await pumpBar(tester, state: state, openValue: 0.5);

    expect(find.byType(ServerFuncBar), findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.ancestor(
        of: find.byType(ServerFuncBar),
        matching: find.byType(Opacity),
      ).first,
    );
    expect(opacity.opacity, 0.5);
  });

  testWidgets('topStrip renders masked public IP pill and toggles visibility on tap', (
    tester,
  ) async {
    final spi = spiFixture(id: 'fb-2', name: 'Edge', ip: '10.0.0.5');
    final status = InitStatus.status
      ..ips = ['127.0.0.1', '169.254.1.2', '203.0.113.42/24'];
    final state = ServerState(
      spi: spi,
      conn: ServerConn.finished,
      status: status,
    );

    await pumpBar(tester, state: state, topStrip: true);

    // Masked initially (203.0.113.42 -> •••.•.•••.••)
    expect(find.text('•••.•.•••.••'), findsOneWidget);
    expect(find.text('203.0.113.42'), findsNothing);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    // Tap reveals the IP
    await tester.tap(find.text('•••.•.•••.••'));
    await tester.pump();
    expect(find.text('203.0.113.42'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    // Long press copies IP to clipboard
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.longPress(find.text('203.0.113.42'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(copied, '203.0.113.42');
  });

  testWidgets('topStrip falls back to SSH IP when status ips has only loopback/unspecified', (
    tester,
  ) async {
    const serverId = 'fb-3';
    const credId = 'fb-3-cred';
    const nodeId = 'fb-3-ssh';
    Stores.server.saveWithOwned(
      const Spi(
        id: serverId,
        name: 'LanBox',
        routes: [ServerRoute(nodeId: nodeId, enabled: true)],
      ),
      credentials: const [
        route.SshCredential(id: credId, ownerServerId: serverId, user: 'root'),
      ],
      nodes: const [
        SshNode(
          id: nodeId,
          ownerServerId: serverId,
          host: '192.168.1.9',
          port: 22,
          credentialId: credId,
        ),
      ],
    );
    final spi = Stores.server.fetchOneRaw(serverId)!;
    final status = InitStatus.status
      ..ips = ['127.0.0.1', '0.0.0.0', '255.255.255.0', '::'];
    final state = ServerState(
      spi: spi,
      conn: ServerConn.finished,
      status: status,
    );

    await pumpBar(tester, state: state, topStrip: true);

    // Tap masked pill to reveal fallback SSH IP
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.text('192.168.1.9'), findsOneWidget);
  });
}
