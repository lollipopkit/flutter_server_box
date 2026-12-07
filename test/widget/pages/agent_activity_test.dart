import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show llmL10n;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/agent/activity.dart';

void main() {

  test('AgentActivity.of returns idle for null or unknown chat id', () {
    expect(AgentActivity.of(null), AgentActivity.idle);
    expect(AgentActivity.of('unknown-chat-id'), AgentActivity.idle);
  });

  testWidgets('AgentActivityMark renders placeholder when idle', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AgentActivityMark(AgentActivity.idle)),
      ),
    );

    expect(find.byType(SizedLoading), findsNothing);
    expect(find.byType(Tooltip), findsNothing);
  });

  testWidgets('AgentActivityMark renders SizedLoading when running', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AgentActivityMark(AgentActivity.running, size: 18),
        ),
      ),
    );

    final loading = tester.widget<SizedLoading>(find.byType(SizedLoading));
    expect(loading.size, 18);
    expect(loading.padding, 0);
  });

  testWidgets('AgentActivityMark renders tooltip dot when waiting', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.indigo);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData.from(colorScheme: scheme),
        home: const Scaffold(
          body: AgentActivityMark(AgentActivity.waiting, size: 20),
        ),
      ),
    );

    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, llmL10n.waitingForYou);

    final dotFinder = find.descendant(
      of: find.byType(Tooltip),
      matching: find.byType(Container),
    );
    expect(dotFinder, findsOneWidget);
    final dot = tester.widget<Container>(dotFinder);
    final decoration = dot.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.circle);
    expect(decoration.color, scheme.tertiary);
    expect(tester.getSize(dotFinder), const Size(12, 12));
  });
}
