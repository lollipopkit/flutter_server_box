import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show CommandPreview;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/ai/agent_command.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/agent/tool_preview.dart';

import '../../helpers/llm_lib_helper.dart';

void main() {
  setUpAll(loadLlmLibForTest);

  Future<void> pumpPreview(
    WidgetTester tester, {
    required AgentCommand command,
    VoidCallback? onInsert,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            return Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: AgentToolPreview(command: command, onInsert: onInsert),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('riskInfo maps every AgentCommandRisk to distinct label, icon, and color', (tester) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            captured = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pump();

    final scheme = Theme.of(captured).colorScheme;
    final l10n = app_locale.l10n;

    final readOnly = AgentToolPreview.riskInfo(captured, AgentCommandRisk.readOnly);
    expect(readOnly.label, l10n.askAiRiskReadOnly);
    expect(readOnly.icon, Icons.visibility_outlined);
    expect(readOnly.color, scheme.primary);

    final unknown = AgentToolPreview.riskInfo(captured, AgentCommandRisk.unknown);
    expect(unknown.label, l10n.askAiRiskUnknown);
    expect(unknown.icon, Icons.help_outline);
    expect(unknown.color, scheme.tertiary);

    final unvetted = AgentToolPreview.riskInfo(captured, AgentCommandRisk.unvettedHost);
    expect(unvetted.label, l10n.askAiRiskUnvetted);
    expect(unvetted.icon, Icons.shield_outlined);
    expect(unvetted.color, scheme.tertiary);

    final caution = AgentToolPreview.riskInfo(captured, AgentCommandRisk.caution);
    expect(caution.label, l10n.askAiRiskCaution);
    expect(caution.icon, Icons.warning_amber_rounded);
    expect(caution.color, scheme.tertiary);

    final destructive = AgentToolPreview.riskInfo(captured, AgentCommandRisk.destructive);
    expect(destructive.label, l10n.askAiRiskDestructive);
    expect(destructive.icon, Icons.dangerous_outlined);
    expect(destructive.color, scheme.error);
  });

  testWidgets('renders shell command with description, risk badge, and insert button', (tester) async {
    var inserted = 0;
    final cmd = AgentCommand(
      command: 'ls -la /var/log',
      description: 'Inspect log directory',
      kind: AgentToolKind.shell,
    );

    await pumpPreview(tester, command: cmd, onInsert: () => inserted++);

    expect(find.text('Inspect log directory'), findsOneWidget);
    expect(find.text(app_locale.l10n.askAiRiskReadOnly), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    expect(find.text(app_locale.l10n.askAiInsertTerminal), findsOneWidget);

    final previews = tester.widgetList<CommandPreview>(find.byType(CommandPreview)).toList();
    expect(previews.length, 1);
    expect(previews.single.text, 'ls -la /var/log');
    expect(previews.single.language, 'shell');

    await tester.tap(find.text(app_locale.l10n.askAiInsertTerminal));
    await tester.pump();
    expect(inserted, 1);
  });

  testWidgets('omits insert button and description when not provided', (tester) async {
    final cmd = AgentCommand(
      command: 'rm -rf /tmp/test',
      kind: AgentToolKind.shell,
      modelDestructive: true,
    );

    await pumpPreview(tester, command: cmd);

    expect(find.text(app_locale.l10n.askAiInsertTerminal), findsNothing);
    expect(find.text(app_locale.l10n.askAiRiskDestructive), findsOneWidget);
    expect(find.byIcon(Icons.dangerous_outlined), findsOneWidget);
  });

  testWidgets('writeFile shows content in a second text CommandPreview', (tester) async {
    final cmd = AgentCommand.forTool(
      kind: AgentToolKind.writeFile,
      args: const {
        'path': '/etc/example.conf',
        'content': 'port=8080\nworkers=4',
        'description': 'Write config file',
      },
    );

    await pumpPreview(tester, command: cmd);

    expect(find.text('Write config file'), findsOneWidget);
    final previews = tester.widgetList<CommandPreview>(find.byType(CommandPreview)).toList();
    expect(previews.length, 2);
    expect(previews[0].language, 'text');
    expect(previews[0].text, contains('/etc/example.conf'));
    expect(previews[1].language, 'text');
    expect(previews[1].text, 'port=8080\nworkers=4');
  });

  testWidgets('readFile uses text language and single CommandPreview', (tester) async {
    final cmd = AgentCommand.forTool(
      kind: AgentToolKind.readFile,
      args: const {'path': '/etc/hosts'},
    );

    await pumpPreview(tester, command: cmd);

    final previews = tester.widgetList<CommandPreview>(find.byType(CommandPreview)).toList();
    expect(previews.length, 1);
    expect(previews.single.language, 'text');
    expect(previews.single.text, contains('/etc/hosts'));
  });
}
