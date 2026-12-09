import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart'
    show ChatMeta, Chats, Llm, LlmStores, MemoryCredentials;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/provider/ai/agent_scope.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/agent/history.dart';

import '../helpers/llm_lib_helper.dart';
import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    AgentChats.reset();
    AgentHistorySource.shown.value = null;
  });

  tearDown(() async {
    AgentHistorySource.shown.value = null;
    AgentChats.reset();
    await closeTestDb();
  });

  Future<void> pumpPanel(WidgetTester tester, {String? scope}) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          key: UniqueKey(),
          builder: ResponsivePoints.builder,
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return Scaffold(
                body: AgentHistoryPanel(inSheet: false, scope: scope),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'app-wide AgentHistoryPanel unifies local and terminal chats, keeps row menu buttons, and filters SSH-only servers',
    (tester) async {
      Stores.server.put(spiFixture(id: 'srv-1', name: 'prod-web', ip: '10.0.0.1', user: 'root'));

      LlmStores.chat.put(
        ChatMeta(
          id: 'c-global',
          title: 'Global discussion',
          updatedAt: DateTime(2026, 1, 4),
        ),
      );
      LlmStores.chat.put(
        ChatMeta(
          id: 'c-term-known',
          title: 'Nginx logs',
          scope: AgentScope.terminal('srv-1'),
          updatedAt: DateTime(2026, 1, 3),
        ),
      );
      LlmStores.chat.put(
        ChatMeta(
          id: 'c-term-orphan-1',
          title: 'Old box debug',
          scope: AgentScope.terminal('srv-deleted-aaa'),
          updatedAt: DateTime(2026, 1, 2),
        ),
      );
      LlmStores.chat.put(
        ChatMeta(
          id: 'c-term-orphan-2',
          title: 'Other old box',
          scope: AgentScope.terminal('srv-deleted-bbb'),
          updatedAt: DateTime(2026, 1, 1),
        ),
      );

      await pumpPanel(tester);

      expect(find.text('Global discussion'), findsOneWidget);
      expect(find.text('Nginx logs'), findsOneWidget);
      expect(find.text('Old box debug'), findsOneWidget);
      expect(find.text('Other old box'), findsOneWidget);
      // Trailing source labels for terminal chats (known server name and fallback).
      expect(find.text('prod-web'), findsOneWidget);
      expect(find.text(app_locale.l10n.agentSshTerminal), findsNWidgets(2));
      // Every row (including terminal rows) keeps a visible menu button.
      expect(find.byIcon(Icons.more_vert), findsNWidgets(4));
      // Filter button is shown even with no remote Monitor Agent servers.
      expect(find.byIcon(Icons.filter_alt_outlined), findsOneWidget);

      // Filtering by the SSH-only server shows only that server's terminal chat.
      AgentHistorySource.shown.value = 'srv-1';
      await tester.pumpAndSettle();
      expect(find.text('Nginx logs'), findsOneWidget);
      expect(find.text('Global discussion'), findsNothing);
      expect(find.text('Old box debug'), findsNothing);

      // Filtering by This device shows all local chats.
      AgentHistorySource.shown.value = AgentHistorySource.device;
      await tester.pumpAndSettle();
      expect(find.text('Global discussion'), findsOneWidget);
      expect(find.text('Nginx logs'), findsOneWidget);

      // Stale removed server id falls back to All (showing all chats and All checked).
      AgentHistorySource.shown.value = 'srv-gone-forever';
      await tester.pumpAndSettle();
      expect(find.text('Global discussion'), findsOneWidget);
      expect(find.text('Nginx logs'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.filter_alt_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check), findsOneWidget);
      // Multiple unknown deleted servers are disambiguated in the filter menu.
      expect(
        find.text('${app_locale.l10n.agentSshTerminal} (srv-deleted-aaa)'),
        findsOneWidget,
      );
      expect(
        find.text('${app_locale.l10n.agentSshTerminal} (srv-deleted-bbb)'),
        findsOneWidget,
      );
      // Close menu.
      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      // Terminal-scoped panel lists only its server's chats, shows NO redundant
      // server label, and keeps its built-in menu button.
      AgentHistorySource.shown.value = null;
      await pumpPanel(tester, scope: AgentScope.terminal('srv-1'));
      expect(find.text('Nginx logs'), findsOneWidget);
      expect(find.text('Global discussion'), findsNothing);
      expect(find.text('prod-web'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
    },
  );

  test(
    'AgentChats.delete and clearScope update active selection across app-wide and terminal scopes',
    () async {
      // Deleting a chat deletes its session, which the runtime does.
      final dir = Directory.systemTemp.createTempSync('agent_history_test');
      addTearDown(() async {
        await Llm.dispose();
        dir.deleteSync(recursive: true);
      });
      await Llm.init(
        directory: dir.path,
        key: Uint8List(32),
        credentials: MemoryCredentials({}),
        externalLibrary: llmNativeLib(),
      );

      final s1 = AgentScope.terminal('srv-1');
      final s2 = AgentScope.terminal('srv-2');
      LlmStores.chat.put(ChatMeta(id: 'c-global', updatedAt: DateTime(2026, 1, 1)));
      LlmStores.chat.put(ChatMeta(id: 'c-s1-a', scope: s1, updatedAt: DateTime(2026, 1, 3)));
      LlmStores.chat.put(ChatMeta(id: 'c-s1-b', scope: s1, updatedAt: DateTime(2026, 1, 2)));
      LlmStores.chat.put(ChatMeta(id: 'c-s2-a', scope: s2, updatedAt: DateTime(2026, 1, 4)));

      // Both app-wide Agent and srv-1 terminal are showing c-s1-a.
      AgentChats.select(s1, 'c-s1-a');
      AgentChats.select(null, 'c-s1-a');

      await AgentChats.delete(null, 'c-s1-a');
      // srv-1 moves to its remaining chat c-s1-b; app-wide moves to newest across all scopes (c-s2-a).
      expect(AgentChats.of(s1).value, 'c-s1-b');
      expect(AgentChats.of(null).value, 'c-s2-a');
      expect(Chats.current.value, 'c-s2-a');

      // Deleting srv-2 via clearScope also updates app-wide Agent when it was showing c-s2-a.
      await AgentChats.clearScope(s2);
      expect(AgentChats.of(s2).value, isNull);
      expect(AgentChats.of(null).value, 'c-s1-b');
      expect(LlmStores.chat.fetch('c-s2-a'), isNull);
    },
  );

  test('exportFileName guards Windows reserved first dot-segments while keeping ordinary names', () {
    expect(AgentHistoryPanel.exportFileName('NUL', 'md'), 'conversation.md');
    expect(AgentHistoryPanel.exportFileName('NUL.notes', 'md'), 'conversation.md');
    expect(AgentHistoryPanel.exportFileName('con.v2.bak', 'json'), 'conversation.json');
    expect(AgentHistoryPanel.exportFileName('COM1 .notes', 'md'), 'conversation.md');
    expect(AgentHistoryPanel.exportFileName('notes.v2', 'md'), 'notes.v2.md');
    expect(AgentHistoryPanel.exportFileName('notes.NUL', 'md'), 'notes.NUL.md');
    expect(AgentHistoryPanel.exportFileName('   ...  ', 'md'), 'conversation.md');
    expect(AgentHistoryPanel.exportFileName('  ..hello  ', 'json'), 'hello.json');
  });
}
