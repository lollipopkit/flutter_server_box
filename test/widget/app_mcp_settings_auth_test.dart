import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/provider/app_mcp/app_mcp.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/app_page.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  var authCalls = 0;

  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    await openTestDb();
    tempDir = await Directory.systemTemp.createTemp('app_mcp_settings_test_');
    Stores.setting.useBioAuth.put(true);
    Stores.setting.appMcp.putSync((
      enabled: false,
      path: '${tempDir.path}/app-mcp.json',
      listen: defaultAppMcpListen,
    ));
    authCalls = 0;
    LocalAuth.isAvailForTest = () async => true;
    LocalAuth.goWithResultForTest = ({bool onlyBio = false}) async {
      authCalls++;
      return AuthResult.cancel;
    };
  });

  tearDown(() async {
    LocalAuth.isAvailForTest = null;
    LocalAuth.goWithResultForTest = null;
    await appMcpListener.value?.close(force: true);
    appMcpListener.value = null;
    await getIt.reset();
    await SqliteDb.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpMcpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [
            ...app_locale.appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return SettingsSectionPage.route.toWidget(
                args: SettingsSection.mcp,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('enabling MCP server requires AppAuth confirmation', (
    tester,
  ) async {
    await pumpMcpSettings(tester);

    await tester.tap(find.byType(Switch));
    await tester.pump(const Duration(milliseconds: 200));

    expect(authCalls, 1);
    expect(appMcpListener.value, isNull);
    expect(Stores.setting.appMcp.get()?.enabled, isFalse);
  });

  testWidgets('adding an MCP token requires AppAuth confirmation', (
    tester,
  ) async {
    await pumpMcpSettings(tester);

    await tester.tap(find.text(app_locale.l10n.monitorMcpNewToken));
    await tester.pump(const Duration(milliseconds: 200));

    expect(authCalls, 1);
    expect(find.text(libL10n.name), findsNothing);
  });

  testWidgets('changing MCP listen address requires AppAuth confirmation', (
    tester,
  ) async {
    await pumpMcpSettings(tester);

    await tester.tap(find.text(app_locale.l10n.virtHwListen));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final allOption = find.textContaining(libL10n.all);
    expect(allOption, findsOneWidget);
    await tester.tap(allOption);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(authCalls, 1);
    expect(appMcpListen, defaultAppMcpListen);
  });
}
