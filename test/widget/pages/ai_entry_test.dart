import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show llmL10n;
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/setting/entries/ai.dart';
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
    final groups = buildAgentConfig();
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

  testWidgets('builds General and Agent Permissions groups with expected rows', (
    tester,
  ) async {
    final groups = await pumpEntry(tester);

    expect(groups.length, 2);
    expect(groups[0].title, libL10n.general);
    expect(groups[0].rows.map((r) => r.label), [
      app_locale.l10n.agentProviders,
      app_locale.l10n.appMcpClient,
      app_locale.l10n.agentSkills,
    ]);

    expect(groups[1].title, app_locale.l10n.agentPermissions);
    final local = LocalExec.forThisDevice();
    final expectLocalRow =
        local != null && (!local.inRootfs || Rootfs.isAvailable);
    expect(groups[1].rows.map((r) => r.label), [
      llmL10n.permTitle,
      if (expectLocalRow) app_locale.l10n.agentLocalExec,
      app_locale.l10n.agentRedact,
    ]);

    // Check rendered tiles
    expect(find.text(app_locale.l10n.agentProviders), findsOneWidget);
    expect(find.text(app_locale.l10n.appMcpClient), findsOneWidget);
    expect(find.text(app_locale.l10n.agentSkills), findsOneWidget);
    expect(find.text(llmL10n.permTitle), findsOneWidget);
    expect(find.text(app_locale.l10n.agentRedact), findsOneWidget);

    // Search keywords are populated
    expect(groups[0].rows[0].keywords, contains('API'));
    expect(groups[0].rows[1].keywords, contains('MCP'));
    expect(groups[0].rows[2].keywords, contains('SKILL.md'));
    expect(groups[1].rows[0].keywords, contains(llmL10n.permModeAuto));
  });

  testWidgets('toggles agentLocalExec switch when local exec is available', (
    tester,
  ) async {
    await pumpEntry(tester);

    final local = LocalExec.forThisDevice();
    final hasLocalRow =
        local != null && (!local.inRootfs || Rootfs.isAvailable);
    if (!hasLocalRow) return;

    final init = Stores.setting.agentLocalExec.fetch();
    final row = find.ancestor(
      of: find.text(app_locale.l10n.agentLocalExec),
      matching: find.byType(ListTile),
    );
    await tester.tap(find.descendant(of: row, matching: find.byType(Switch)));
    await tester.pump();

    expect(Stores.setting.agentLocalExec.fetch(), !init);
  });
}
