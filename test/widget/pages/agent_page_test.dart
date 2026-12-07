import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/app/float_shell.dart';
import 'package:server_box/data/provider/ai/agent_shell.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/agent/agent.dart';
import 'package:server_box/view/page/agent/history.dart';
import 'package:server_box/view/page/agent/view.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<ProviderContainer> pumpAgentPage(
    WidgetTester tester, {
    required Size size,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: [
            ...app_locale.appLocalizationsDelegates,
            ...LlmLocalizations.localizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const Scaffold(body: AgentPage());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return container;
  }

  testWidgets('narrow layout renders compact AgentConversationView without side history column', (
    tester,
  ) async {
    await pumpAgentPage(tester, size: const Size(420, 800));

    final view = tester.widget<AgentConversationView>(
      find.byType(AgentConversationView),
    );
    expect(view.compact, isTrue);
    expect(find.byType(AgentHistoryPanel), findsNothing);
  });

  testWidgets('wide layout splits into AgentHistoryPanel and non-compact AgentConversationView', (
    tester,
  ) async {
    await pumpAgentPage(tester, size: const Size(1200, 800));

    final view = tester.widget<AgentConversationView>(
      find.byType(AgentConversationView),
    );
    expect(view.compact, isFalse);
    expect(find.byType(AgentHistoryPanel), findsOneWidget);
  });

  testWidgets('float action toggles agentShellProvider mode and icon', (
    tester,
  ) async {
    final container = await pumpAgentPage(tester, size: const Size(1200, 800));

    final initialMode = container.read(agentShellProvider);
    final floatBtn = find.byTooltip(app_locale.l10n.floatOverTabs);
    expect(floatBtn, findsOneWidget);

    await tester.tap(floatBtn);
    await tester.pump();

    final toggledMode = container.read(agentShellProvider);
    expect(toggledMode, isNot(initialMode));
    if (toggledMode == FloatShellMode.hidden) {
      expect(find.byIcon(Icons.picture_in_picture_alt_outlined), findsOneWidget);
    } else {
      expect(find.byIcon(Icons.picture_in_picture_alt), findsOneWidget);
    }
  });
}
