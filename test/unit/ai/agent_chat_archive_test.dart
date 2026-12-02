import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show ChatMeta;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/provider/ai/agent_chat_archive.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';

ChatMeta _meta(String id, {String? scope, String? title}) => ChatMeta(
  id: id,
  title: title,
  updatedAt: DateTime.fromMillisecondsSinceEpoch(1_700_000_000_000),
  scope: scope,
);

AgentChatDump _dump(ChatMeta meta, {List<Map<String, Object?>>? entries, String? tip}) =>
    AgentChatDump(meta: meta, entries: entries ?? const [], tip: tip);

void main() {
  test('a file keeps each chat\'s scope and session', () {
    final chats = [
      _dump(_meta('app', title: 'App'), entries: const [{'id': 1, 'uid': 'a'}], tip: 'a'),
      _dump(
        _meta('term', title: 'SSH', scope: AgentScope.terminal('srv-1')),
        entries: const [{'id': 2, 'uid': 'b'}],
      ),
    ];
    final decoded = AgentChatArchive.decode(AgentChatArchive.encodePretty(chats));
    expect(decoded, hasLength(2));
    expect(decoded[0].meta.id, 'app');
    expect(decoded[0].meta.scope, isNull);
    expect(decoded[0].tip, 'a');
    expect(decoded[0].entries, const [{'id': 1, 'uid': 'a'}]);
    expect(decoded[1].meta.id, 'term');
    expect(decoded[1].meta.scope, AgentScope.terminal('srv-1'));
    expect(decoded[1].tip, isNull);
  });

  test('an existing id is skipped, a new one is imported', () {
    final plan = AgentChatArchive.plan(
      [
        _dump(_meta('kept')),
        _dump(_meta('fresh', scope: AgentScope.terminal('srv'))),
      ],
      exists: (id) => id == 'kept',
    );
    expect(plan.skipped.map((c) => c.meta.id), ['kept']);
    expect(plan.toImport.single.meta.id, 'fresh');
    expect(plan.toImport.single.meta.scope, AgentScope.terminal('srv'));
  });

  test('a file that is not this archive is refused', () {
    expect(() => AgentChatArchive.decode('{"hello": true}'), throwsFormatException);
    expect(() => AgentChatArchive.decode('not json'), throwsFormatException);
    expect(
      () => AgentChatArchive.decode({'format': AgentChatArchive.format, 'version': 2, 'chats': []}),
      throwsFormatException,
    );
  });
}
