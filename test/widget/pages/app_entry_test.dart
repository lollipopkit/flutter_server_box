import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/app.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

import '../../helpers/test_db.dart';

enum _Section { app, appearance, privacy }

class _TestHost extends ConsumerStatefulWidget {
  const _TestHost({
    super.key,
    required this.section,
    required this.onGroups,
    this.bioAuthAvail,
    this.crashReport,
  });

  final _Section section;
  final void Function(List<SettingsGroup> groups) onGroups;
  final bool? bioAuthAvail;
  final String? crashReport;

  @override
  ConsumerState<_TestHost> createState() => _TestHostState();
}

class _TestHostState extends AppSettingsHost<_TestHost> {
  late String? _crash = widget.crashReport;

  @override
  String? get savedCrashReport => _crash;

  @override
  void clearSavedCrashReport() => setState(() => _crash = null);

  @override
  bool? get bioAuthAvail => widget.bioAuthAvail;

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
    final groups = switch (widget.section) {
      _Section.app => buildAppSettings(),
      _Section.appearance => buildAppearanceSettings(),
      _Section.privacy => buildPrivacySettings(),
    };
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

  Future<List<SettingsGroup>> pumpSection(
    WidgetTester tester,
    _Section section, {
    bool? bioAuthAvail,
    String? crashReport,
  }) async {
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
              return _TestHost(
                key: ValueKey((section, bioAuthAvail, crashReport)),
                section: section,
                bioAuthAvail: bioAuthAvail,
                crashReport: crashReport,
                onGroups: (g) => groups = g,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return groups;
  }

  testWidgets('buildAppSettings creates four groups and toggles switches', (
    tester,
  ) async {
    final groups = await pumpSection(tester, _Section.app);

    expect(groups.length, 4);
    expect(groups.map((g) => g.title), [
      libL10n.general,
      libL10n.update,
      libL10n.system,
      libL10n.reset,
    ]);

    if (!kReleaseMode) {
      expect(
        groups[2].rows.any((r) => r.label == '(Dev) Edit raw json'),
        isTrue,
      );
    }

    // Toggle collapseUI
    final initCollapse = Stores.setting.collapseUIDefault.fetch();
    final collapseRow = find.ancestor(
      of: find.text('UI ${libL10n.fold}'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: collapseRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.collapseUIDefault.fetch(), !initCollapse);

    // Toggle betaTest
    final initBeta = Stores.setting.betaTest.fetch();
    final betaRow = find.ancestor(
      of: find.text(app_locale.l10n.preReleaseUpdates),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(of: betaRow, matching: find.byType(Switch)),
    );
    await tester.pump();
    expect(Stores.setting.betaTest.fetch(), !initBeta);
  });

  testWidgets('buildAppSettings includes bioAuth rows only when bioAuthAvail is true', (
    tester,
  ) async {
    final withoutBio = await pumpSection(
      tester,
      _Section.app,
      bioAuthAvail: false,
    );
    expect(withoutBio[2].rows.any((r) => r.label == libL10n.bioAuth), isFalse);

    final withBio = await pumpSection(
      tester,
      _Section.app,
      bioAuthAvail: true,
    );
    expect(withBio[2].rows.any((r) => r.label == libL10n.bioAuth), isTrue);
  });

  testWidgets('buildAppearanceSettings returns Theme, Font, and FullScreen groups', (
    tester,
  ) async {
    final groups = await pumpSection(tester, _Section.appearance);

    expect(groups.length, 3);
    expect(groups[0].title, libL10n.theme);
    expect(groups[1].title, libL10n.font);
  });

  testWidgets('buildPrivacySettings conditionally includes saved crash report group', (
    tester,
  ) async {
    final withoutCrash = await pumpSection(tester, _Section.privacy);
    expect(withoutCrash.any((g) => g.title == libL10n.log), isFalse);
    expect(
      withoutCrash.any((g) => g.title == app_locale.l10n.privacy),
      isTrue,
    );

    final withCrash = await pumpSection(
      tester,
      _Section.privacy,
      crashReport: 'Null check operator used on a null value',
    );
    expect(withCrash.any((g) => g.title == libL10n.log), isTrue);
    expect(find.text(app_locale.l10n.crashReportTitle), findsOneWidget);
  });

  testWidgets('tapping clearAllSettings opens confirmation sheet with countdown', (
    tester,
  ) async {
    await pumpSection(tester, _Section.app);

    await tester.ensureVisible(find.text(app_locale.l10n.clearAllSettings));
    await tester.tap(find.text(app_locale.l10n.clearAllSettings));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(libL10n.attention), findsOneWidget);
    expect(find.byType(CountDownBtn), findsOneWidget);
  });
}
