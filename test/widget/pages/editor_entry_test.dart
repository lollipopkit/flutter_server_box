import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/editor.dart';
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
    final groups = buildEditorSettings();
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

  testWidgets('builds General, Font, and Theme groups and toggles switches', (
    tester,
  ) async {
    final groups = await pumpEntry(tester);

    expect(groups.length, 3);
    expect(groups[0].title, libL10n.general);
    expect(groups[0].rows.length, 3);
    expect(groups[1].title, libL10n.font);
    expect(groups[1].rows.length, 2);
    expect(groups[2].title, libL10n.theme);
    expect(groups[2].rows.length, 2);

    // Toggle soft wrap
    final initWrap = Stores.setting.editorSoftWrap.fetch();
    final wrapRow = find.ancestor(
      of: find.text(libL10n.softWrap),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: wrapRow, matching: find.byType(Switch)));
    await tester.pump();
    expect(Stores.setting.editorSoftWrap.fetch(), !initWrap);

    // Toggle highlight
    final initHighlight = Stores.setting.editorHighlight.fetch();
    final hlRow = find.ancestor(
      of: find.text(libL10n.highlight),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: hlRow, matching: find.byType(Switch)));
    await tester.pump();
    expect(Stores.setting.editorHighlight.fetch(), !initHighlight);

    // Toggle closeAfterSave
    final initClose = Stores.setting.closeAfterSave.fetch();
    final closeRow = find.ancestor(
      of: find.text(app_locale.l10n.closeAfterSave),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: closeRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.closeAfterSave.fetch(), !initClose);
  });

  testWidgets('font family row shows auto when empty and saves edited font', (
    tester,
  ) async {
    await pumpEntry(tester);

    expect(find.text(libL10n.auto.toLowerCase()), findsOneWidget);
    await tester.tap(find.text(libL10n.auto.toLowerCase()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(find.byType(TextField), '  Fira Code  ');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(Stores.setting.editorFontFamily.fetch(), 'Fira Code');
    expect(find.text('Fira Code'), findsOneWidget);
  });

  testWidgets('light and dark theme rows open picker and persist selection', (
    tester,
  ) async {
    await pumpEntry(tester);

    final brightLabel = '${libL10n.bright} ${libL10n.theme.toLowerCase()}';
    await tester.ensureVisible(find.text(brightLabel));
    await tester.tap(find.text(brightLabel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final altTheme = HighlightTheme.values
        .map((t) => t.themeMapKey)
        .firstWhere((k) => k != Stores.setting.editorTheme.fetch());
    await tester.ensureVisible(find.text(altTheme));
    await tester.tap(find.text(altTheme));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(Stores.setting.editorTheme.fetch(), altTheme);
  });
}
