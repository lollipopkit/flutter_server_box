import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/server/edit/edit.dart';

import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
  });

  tearDown(() async {
    await closeTestDb();
  });

  Future<void> pumpEditor(
    WidgetTester tester, {
    required Size size,
    Spi? customServer,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);

    final server =
        customServer ??
        spiFixture(
          id: 'layout-server',
          name: 'prod-web-01',
          ip: '10.0.0.12',
          port: 2222,
          user: 'root',
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(() => _SingleServerNotifier(server)),
          privateKeyProvider.overrideWithValue(const PrivateKeyState(keys: [])),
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
              return ServerEditPage(
                key: ValueKey(server.id),
                args: ServerEditArgs(server),
              );
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  testWidgets('wide viewport uses two columns and pairs SSH host and port', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(1200, 900));

    final nameRect = tester.getRect(find.text('prod-web-01'));
    final behaviourRect = tester.getRect(
      find.text(app_locale.l10n.autoConnect),
    );
    expect(behaviourRect.left, greaterThan(nameRect.right));

    final hostRect = tester.getRect(find.text('10.0.0.12'));
    final portRect = tester.getRect(find.text('2222'));
    expect((hostRect.center.dy - portRect.center.dy).abs(), lessThan(4));
    expect(portRect.left, greaterThan(hostRect.right));
  });

  testWidgets('narrow phone viewport stacks columns and host/port vertically', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(390, 844));

    final hostRect = tester.getRect(find.text('10.0.0.12'));
    final portRect = tester.getRect(find.text('2222'));
    expect(portRect.top, greaterThan(hostRect.bottom));
  });

  testWidgets('resizing across two-column breakpoint preserves edited state', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(1200, 900));

    final nameField = find.ancestor(
      of: find.text('prod-web-01'),
      matching: find.byType(TextField),
    );
    await tester.enterText(nameField, 'prod-web-resized');
    await tester.pump();

    tester.view.physicalSize = const Size(500, 900);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('prod-web-resized'), findsOneWidget);

    tester.view.physicalSize = const Size(1200, 900);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('prod-web-resized'), findsOneWidget);
    final behaviourRect = tester.getRect(
      find.text(app_locale.l10n.autoConnect),
    );
    final nameRect = tester.getRect(find.text('prod-web-resized'));
    expect(behaviourRect.left, greaterThan(nameRect.right));
  });

  testWidgets('write-script attention tip hides when SSH is not configured', (
    tester,
  ) async {
    await pumpEditor(tester, size: const Size(1200, 900));
    expect(find.byIcon(Icons.tips_and_updates), findsOneWidget);
    expect(app_locale.l10n.writeScriptTip, contains('SSH'));

    final monitorOnly = Spi(
      id: 'monitor-only-server',
      name: 'agent-01',
      monitorHttp: const MonitorHttpCredential(
        addr: 'https://agent.example.com',
      ),
      sshEnabled: false,
      monitorEnabled: true,
    );
    await pumpEditor(
      tester,
      size: const Size(1200, 900),
      customServer: monitorOnly,
    );
    expect(find.byIcon(Icons.tips_and_updates), findsNothing);

    final localOnly = Spi(
      id: 'local-server',
      name: 'this-device',
      local: true,
    );
    await pumpEditor(
      tester,
      size: const Size(1200, 900),
      customServer: localOnly,
    );
    expect(find.byIcon(Icons.tips_and_updates), findsNothing);
  });
}

class _SingleServerNotifier extends ServersNotifier {
  _SingleServerNotifier(this._server);

  final Spi _server;

  @override
  ServersState build() => ServersState(
    servers: {_server.id: _server},
    serverOrder: [_server.id],
  );
}
