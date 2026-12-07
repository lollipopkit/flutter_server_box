import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/sftp.dart';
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
    final groups = buildSftpSettings();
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

  testWidgets('builds SFTP settings group with all four rows and toggles switches', (
    tester,
  ) async {
    final groups = await pumpEntry(tester);

    expect(groups.length, 1);
    expect(groups.single.title, libL10n.general);
    expect(groups.single.rows.length, 4);

    // Toggle rm -r
    final initRmr = Stores.setting.sftpRmrDir.fetch();
    final rmrRow = find.ancestor(
      of: find.text('rm -r'),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: rmrRow, matching: find.byType(Switch)));
    await tester.pump();
    expect(Stores.setting.sftpRmrDir.fetch(), !initRmr);

    // Toggle openLastPath
    final initLast = Stores.setting.sftpOpenLastPath.fetch();
    final lastRow = find.ancestor(
      of: find.text(app_locale.l10n.openLastPath),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: lastRow, matching: find.byType(Switch)));
    await tester.pump();
    expect(Stores.setting.sftpOpenLastPath.fetch(), !initLast);

    // Toggle showFoldersFirst
    final initFolders = Stores.setting.sftpShowFoldersFirst.fetch();
    final foldersRow = find.ancestor(
      of: find.text(app_locale.l10n.sftpShowFoldersFirst),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: foldersRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.sftpShowFoldersFirst.fetch(), !initFolders);
  });

  testWidgets('sftpEditor row shows inner when empty and saves edited value', (
    tester,
  ) async {
    await pumpEntry(tester);

    expect(find.text(libL10n.inner), findsOneWidget);
    await tester.tap(find.text(libL10n.inner));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.enterText(find.byType(TextField), '  nvim  ');
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 4));

    expect(Stores.setting.sftpEditor.fetch(), 'nvim');
    expect(find.text('nvim'), findsOneWidget);
  });
}
