import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_api_token.dart';
import 'package:server_box/data/provider/app_mcp/app_mcp.dart';
import 'package:server_box/data/provider/app_mcp/app_mcp_tokens.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/mcp.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

class _TestMcpHost extends ConsumerStatefulWidget {
  const _TestMcpHost({required this.onGroups});

  final void Function(List<SettingsGroup> groups) onGroups;

  @override
  ConsumerState<_TestMcpHost> createState() => _TestMcpHostState();
}

class _TestMcpHostState extends AppSettingsHost<_TestMcpHost> {
  @override
  String? get savedCrashReport => null;

  @override
  void clearSavedCrashReport() {}

  @override
  bool? get bioAuthAvail => null;

  @override
  final TextEditingController serverLogoCtrl = TextEditingController();

  @override
  final TextEditingController serverMarkCtrl = TextEditingController();

  @override
  void dispose() {
    serverLogoCtrl.dispose();
    serverMarkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = buildMcpSettings();
    widget.onGroups(groups);
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [for (final g in groups) SettingsGroupView(g)],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDoc;

  setUpAll(() async {
    await initRustLibForTest();
    tempDoc = Directory.systemTemp.createTempSync('server_box_mcp_test_');
    Paths.doc = tempDoc.path;
  });

  tearDownAll(() {
    if (tempDoc.existsSync()) {
      tempDoc.deleteSync(recursive: true);
    }
  });

  setUp(() async {
    await openTestDb();
    Stores.setting.useBioAuth.put(false);
    final file = File('${tempDoc.path}/app-mcp.json');
    if (file.existsSync()) file.deleteSync();
    final lock = File('${tempDoc.path}/app-mcp.json.lock');
    if (lock.existsSync()) lock.deleteSync();
  });

  tearDown(() async {
    final server = appMcpListener.value;
    if (server != null) {
      await server.close(force: true);
      appMcpListener.value = null;
    }
    Stores.setting.appMcp.delete();
    await closeTestDb();
  });

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 30; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
  }

  Future<List<SettingsGroup>> pumpMcp(WidgetTester tester) async {
    late List<SettingsGroup> groups;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return _TestMcpHost(onGroups: (g) => groups = g);
            },
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    return groups;
  }

  testWidgets('buildMcpSettings renders connection and tokens groups with empty state', (
    tester,
  ) async {
    final groups = await pumpMcp(tester);

    expect(groups.length, 2);
    expect(groups[0].title, app_locale.l10n.connection);
    expect(groups[0].rows.length, 3);
    expect(groups[1].title, app_locale.l10n.monitorMcpTokens);
    expect(groups[1].rows.length, 1);

    expect(find.text(defaultAppMcpListen), findsOneWidget);
    expect(find.text('http://127.0.0.1:$appMcpPort/mcp'), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorMcpNoTokens), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
  });

  testWidgets('renders existing tokens with localized scope labels and revoke sheet', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await createMcpToken(
        appMcpRegistryFile,
        'ci-bot',
        scopes: [
          MonitorApiToken.scopeRead,
          MonitorApiToken.scopeExec,
          MonitorApiToken.scopeProcess,
          MonitorApiToken.scopeService,
          MonitorApiToken.scopeContainer,
          appMcpScopeSettings,
        ],
      );
      await createMcpToken(appMcpRegistryFile, 'admin-all');
    });

    await pumpMcp(tester);
    await pumpUntilFound(tester, find.text('ci-bot'));

    expect(find.text('ci-bot'), findsOneWidget);
    expect(
      find.text(
        [
          app_locale.l10n.monitorMcpScopeRead,
          app_locale.l10n.monitorMcpScopeExec,
          app_locale.l10n.monitorMcpScopeProcess,
          app_locale.l10n.monitorMcpScopeService,
          app_locale.l10n.monitorMcpScopeContainer,
          libL10n.setting,
        ].join(' · '),
      ),
      findsOneWidget,
    );
    expect(find.text('admin-all'), findsOneWidget);
    expect(find.text(libL10n.all), findsOneWidget);

    // Tap revoke opens confirmation sheet; cancelling keeps token
    final ciRow = find.ancestor(
      of: find.text('ci-bot'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: ciRow, matching: find.byIcon(Icons.delete_outline)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.text(app_locale.l10n.monitorMcpRevokeHint('ci-bot')),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('ci-bot'), findsOneWidget);
    expect(find.text('admin-all'), findsOneWidget);
  });

  testWidgets('shows registry error with retry button when registry file is corrupt', (
    tester,
  ) async {
    appMcpRegistryFile.writeAsStringSync('{not valid json');

    await pumpMcp(tester);
    await pumpUntilFound(tester, find.byIcon(Icons.refresh));

    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.text(app_locale.l10n.monitorMcpNoTokens), findsNothing);
  });

  testWidgets('listen preset sheet updates listen address when local/all preset is picked', (
    tester,
  ) async {
    Stores.setting.appMcp.put((
      enabled: false,
      path: '',
      listen: '127.0.0.1:49762',
    ));
    await pumpMcp(tester);

    await tester.tap(find.text(app_locale.l10n.virtHwListen));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('${libL10n.all} (0.0.0.0)'), findsOneWidget);
    expect(
      find.text('${app_locale.l10n.thisDevice} (127.0.0.1)'),
      findsOneWidget,
    );
    expect(find.text(libL10n.custom), findsOneWidget);

    await tester.tap(find.text('${libL10n.all} (0.0.0.0)'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(appMcpListen, '0.0.0.0:49762');
    expect(find.text('0.0.0.0:49762'), findsOneWidget);
  });

  testWidgets('new token button opens name input sheet and cancels cleanly', (
    tester,
  ) async {
    await pumpMcp(tester);

    await tester.tap(find.text(app_locale.l10n.monitorMcpNewToken));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(app_locale.l10n.monitorMcpNoTokens), findsOneWidget);
  });
}
