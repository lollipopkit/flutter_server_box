import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/server.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/test_db.dart';

class _TestHost extends ConsumerStatefulWidget {
  const _TestHost({required this.onGroups});

  final void Function(List<SettingsGroup> groups) onGroups;

  @override
  ConsumerState<_TestHost> createState() => _TestHostState();
}

class _TestHostState extends AppSettingsHost<_TestHost> {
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
    final groups = buildServerSettings();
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

  setUpAll(() {
    Paths.doc = Directory.systemTemp.path;
  });

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<List<SettingsGroup>> pumpEntry(WidgetTester tester) async {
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
              return _TestHost(onGroups: (g) => groups = g);
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return groups;
  }

  testWidgets('builds all six server settings groups and toggles behaviour switches', (
    tester,
  ) async {
    final groups = await pumpEntry(tester);

    expect(groups.length, 6);
    expect(groups[0].title, libL10n.view);
    expect(groups[1].title, app_locale.l10n.distIcon);
    expect(groups[2].title, app_locale.l10n.behaviour);
    expect(groups[5].title, libL10n.servers);

    // Toggle serverOverview
    final initOverview = Stores.setting.serverOverview.fetch();
    final overviewRow = find.ancestor(
      of: find.text(app_locale.l10n.serverOverview),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(overviewRow);
    await tester.tap(
      find.descendant(of: overviewRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.serverOverview.fetch(), !initOverview);

    // Toggle keepStatusWhenErr
    final initKeep = Stores.setting.keepStatusWhenErr.fetch();
    final keepRow = find.ancestor(
      of: find.text(app_locale.l10n.keepStatusWhenErr),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(keepRow);
    await tester.tap(
      find.descendant(of: keepRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.keepStatusWhenErr.fetch(), !initKeep);

    // Toggle rememberPwdInMem
    final initPwd = Stores.setting.rememberPwdInMem.fetch();
    final pwdRow = find.ancestor(
      of: find.text(app_locale.l10n.rememberPwdInMem),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(pwdRow);
    await tester.tap(find.descendant(of: pwdRow, matching: find.byType(Switch)));
    await tester.pump();
    expect(Stores.setting.rememberPwdInMem.fetch(), !initPwd);
  });

  testWidgets('serverLogoUrl validates URL, saves valid HTTPS URL, and clears on empty', (
    tester,
  ) async {
    await pumpEntry(tester);

    final logoTile = find.ancestor(
      of: find.text(app_locale.l10n.logoUrl),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(logoTile);
    await tester.tap(logoTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Invalid URL shows invalidUrl sheet
    await tester.enterText(find.byType(TextField), 'ftp://bad.example/logo.png');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(libL10n.invalidUrl), findsOneWidget);
    await tester.tap(find.text(libL10n.ok).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Valid HTTPS URL saves and closes sheet
    await tester.enterText(
      find.byType(TextField),
      'https://cdn.example.com/logo.png',
    );
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      Stores.setting.serverLogoUrl.fetch(),
      'https://cdn.example.com/logo.png',
    );

    // Empty clears back to ''
    await tester.ensureVisible(logoTile);
    await tester.tap(logoTile);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(Stores.setting.serverLogoUrl.fetch(), '');
  });
}
