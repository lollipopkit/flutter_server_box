import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show ChatMeta;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/provider/ai/agent_chat_archive.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';

ChatMeta _meta(
  String id, {
  String? scope,
  String? title,
  DateTime? trashedAt,
}) => ChatMeta(
  id: id,
  title: title,
  updatedAt: DateTime.fromMillisecondsSinceEpoch(1_700_000_000_000),
  scope: scope,
  trashedAt: trashedAt,
);

Map<String, Object?> _msgEntry(
  String uid, {
  String? parent,
  String role = 'user',
  String text = 'hello',
}) => {
  'uid': uid,
  'parent': parent,
  'type': 'message',
  'timestamp': 1_700_000_000_000,
  'message': {
    'role': role,
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
};

AgentChatDump _dump(ChatMeta meta, {List<Map<String, Object?>>? entries, String? tip}) =>
    AgentChatDump(meta: meta, entries: entries ?? const [], tip: tip);

void main() {
  test('a file keeps each chat\'s scope and session', () {
    final e1 = _msgEntry('a', text: 'App hi');
    final e2 = _msgEntry('b', text: 'SSH hi');
    final chats = [
      _dump(_meta('app', title: 'App'), entries: [e1], tip: 'a'),
      _dump(
        _meta('term', title: 'SSH', scope: AgentScope.terminal('srv-1')),
        entries: [e2],
      ),
    ];
    final decoded = AgentChatArchive.decode(AgentChatArchive.encodePretty(chats));
    expect(decoded, hasLength(2));
    expect(decoded[0].meta.id, 'app');
    expect(decoded[0].meta.scope, isNull);
    expect(decoded[0].tip, 'a');
    expect(decoded[0].entries, [e1]);
    expect(decoded[1].meta.id, 'term');
    expect(decoded[1].meta.scope, AgentScope.terminal('srv-1'));
    expect(decoded[1].tip, isNull);
  });

  test('an existing id or duplicate archive id is skipped, a new one is imported', () {
    final plan = AgentChatArchive.plan(
      [
        _dump(_meta('kept')),
        _dump(_meta('fresh', title: 'first', scope: AgentScope.terminal('srv'))),
        _dump(_meta('fresh', title: 'duplicate')),
      ],
      exists: (id) => id == 'kept',
    );
    expect(plan.skipped.map((c) => c.meta.id), ['kept', 'fresh']);
    expect(plan.toImport.single.meta.id, 'fresh');
    expect(plan.toImport.single.meta.title, 'first');
    expect(plan.toImport.single.meta.scope, AgentScope.terminal('srv'));
  });

  test('a file that is not this archive or contains malformed chats is refused', () {
    expect(() => AgentChatArchive.decode('{"hello": true}'), throwsFormatException);
    expect(() => AgentChatArchive.decode('not json'), throwsFormatException);
    expect(
      () => AgentChatArchive.decode({'format': AgentChatArchive.format, 'version': 2, 'chats': []}),
      throwsFormatException,
    );
    // Blank chat id is rejected.
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {'meta': _meta('   ').toJson(), 'entries': const []},
        ],
      }),
      throwsFormatException,
    );
    // Empty terminal scope sentinel (`terminal:`) is rejected.
    expect(AgentScope.terminalServerOf(_meta('c1', scope: 'terminal:')), isNull);
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {'meta': _meta('c1', scope: 'terminal:').toJson(), 'entries': const []},
        ],
      }),
      throwsFormatException,
    );
    // Missing entries field is rejected.
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {'meta': _meta('c1').toJson()},
        ],
      }),
      throwsFormatException,
    );
    // Non-map or malformed entry inside entries is rejected.
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {
            'meta': _meta('c1').toJson(),
            'entries': [_msgEntry('u1'), 'corrupt-entry'],
          },
        ],
      }),
      throwsFormatException,
    );
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {
            'meta': _meta('c1').toJson(),
            'entries': [const {'uid': 'u1', 'type': 'unknown'}],
          },
        ],
      }),
      throwsFormatException,
    );
    // Blank tip is rejected.
    expect(
      () => AgentChatArchive.decode({
        'format': AgentChatArchive.format,
        'version': 1,
        'chats': [
          {'meta': _meta('c1').toJson(), 'entries': const [], 'tip': ''},
        ],
      }),
      throwsFormatException,
    );
  });

  test('dump preserves each chat metadata and exported session', () async {
    final chats = [
      _meta('c1', title: 'Global'),
      _meta('c2', title: 'Term', scope: AgentScope.terminal('srv-1')),
    ];
    final dumped = await AgentChatArchive.dump(
      chats,
      exportSession: (id) async => (
        entries: [_msgEntry('$id-e1', text: 'hi $id')],
        tip: '$id-e1',
      ),
    );
    expect(dumped, hasLength(2));
    expect(dumped[0].meta.id, 'c1');
    expect(dumped[0].tip, 'c1-e1');
    expect(dumped[1].meta.scope, AgentScope.terminal('srv-1'));
    expect(dumped[1].entries.single['uid'], 'c2-e1');
  });

  test('markdownOfExport renders active tip branch without requiring an LLM model', () {
    final md = AgentChatArchive.markdownOfExport((
      entries: [
        _msgEntry('u1', role: 'user', text: 'First question'),
        _msgEntry('a1', parent: 'u1', role: 'assistant', text: 'Old answer'),
        _msgEntry('a2', parent: 'u1', role: 'assistant', text: 'Regenerated answer'),
      ],
      tip: 'a2',
    ));
    expect(md, contains('First question'));
    expect(md, contains('Regenerated answer'));
    expect(md, isNot(contains('Old answer')));
  });

  test(
    'import writes session before metadata, restores trashed metadata, skips duplicates, and cleans up session on failure or orphans',
    () async {
      final events = <String>[];
      final stored = <String, ChatMeta>{
        'existing': _meta('existing', title: 'Keep me'),
      };
      final sessions = <String, ({List<Map<String, Object?>> entries, String? tip})>{};

      final res = await AgentChatArchive.import(
        [
          _dump(_meta('existing', title: 'Overwrite attempt')),
          _dump(
            _meta(
              'trashed-new',
              title: 'Restored',
              scope: AgentScope.terminal('srv-1'),
              trashedAt: DateTime.fromMillisecondsSinceEpoch(1_700_000_000_000),
            ),
            entries: [_msgEntry('u1', text: 'restored')],
            tip: 'u1',
          ),
          _dump(_meta('trashed-new', title: 'Duplicate in same file')),
        ],
        exists: stored.containsKey,
        putMeta: (m) {
          events.add('meta:${m.id}');
          stored[m.id] = m;
        },
        importSession: (id, entries, {tip}) async {
          events.add('session:$id');
          sessions[id] = (entries: entries, tip: tip);
          return (added: entries.length, orphans: <String>{});
        },
        deleteSession: (id) async {
          events.add('delete:$id');
          sessions.remove(id);
        },
      );

      expect(res, (imported: 1, skipped: 2));
      // Session is written BEFORE metadata is published to UI.
      expect(events, ['session:trashed-new', 'meta:trashed-new']);
      expect(stored['existing']!.title, 'Keep me');
      expect(stored['trashed-new']!.trashed, isFalse);
      expect(stored['trashed-new']!.scope, AgentScope.terminal('srv-1'));
      expect(sessions['trashed-new']?.tip, 'u1');

      // Orphan entries abort import and clean up the created session DB without writing metadata.
      await expectLater(
        AgentChatArchive.import(
          [
            _dump(
              _meta('orphan-chat', title: 'Orphan'),
              entries: [_msgEntry('u-orphan', parent: 'missing-parent')],
            ),
          ],
          exists: stored.containsKey,
          putMeta: (m) => stored[m.id] = m,
          importSession: (id, entries, {tip}) async {
            sessions[id] = (entries: entries, tip: tip);
            return (added: 0, orphans: {'u-orphan'});
          },
          deleteSession: (id) async => sessions.remove(id),
        ),
        throwsFormatException,
      );
      expect(stored.containsKey('orphan-chat'), isFalse);
      expect(sessions.containsKey('orphan-chat'), isFalse);

      // Session write exception deletes any partial session DB and never writes metadata.
      await expectLater(
        AgentChatArchive.import(
          [_dump(_meta('broken-chat', title: 'Broken'), entries: [_msgEntry('u2')])],
          exists: stored.containsKey,
          putMeta: (m) => stored[m.id] = m,
          importSession: (id, entries, {tip}) async {
            sessions[id] = (entries: entries, tip: tip);
            throw StateError('session write failed');
          },
          deleteSession: (id) async => sessions.remove(id),
        ),
        throwsStateError,
      );
      expect(stored.containsKey('broken-chat'), isFalse);
      expect(sessions.containsKey('broken-chat'), isFalse);
    },
  );

  group('partial import', () {
    test('a chat that lands before the failure stays, and the failure says so', () async {
      final stored = <String, ChatMeta>{};
      final sessions = <String, ({List<Map<String, Object?>> entries, String? tip})>{};
      final originTrace = StackTrace.fromString('session-write-origin');
      var calls = 0;

      Object? caught;
      try {
        await AgentChatArchive.import(
          [
            _dump(_meta('first', title: 'Lands'), entries: [_msgEntry('u1')]),
            _dump(_meta('second', title: 'Breaks'), entries: [_msgEntry('u2')]),
            _dump(_meta('third', title: 'Never reached')),
          ],
          exists: stored.containsKey,
          putMeta: (m) => stored[m.id] = m,
          importSession: (id, entries, {tip}) async {
            calls++;
            if (calls == 2) {
              Error.throwWithStackTrace(
                StateError('session write failed'),
                originTrace,
              );
            }
            sessions[id] = (entries: entries, tip: tip);
            return (added: entries.length, orphans: <String>{});
          },
          deleteSession: (id) async => sessions.remove(id),
        );
      } on AgentChatImportPartial catch (e) {
        caught = e;
      }

      // The failure names what landed, not just what broke.
      final e = caught as AgentChatImportPartial;
      expect(e.imported, 1);
      expect(e.skipped, 0);
      expect(e.cause, isA<StateError>());
      expect(e.stackTrace, same(originTrace));
      // The chat that landed stays written, session and metadata both.
      expect(stored.containsKey('first'), isTrue);
      expect(sessions.containsKey('first'), isTrue);
      // The one that broke rolled back; the third was never reached.
      expect(stored.containsKey('second'), isFalse);
      expect(sessions.containsKey('second'), isFalse);
      expect(stored.containsKey('third'), isFalse);
    });

    test('the first chat failing is the plain error, as before', () async {
      final stored = <String, ChatMeta>{};

      await expectLater(
        AgentChatArchive.import(
          [_dump(_meta('only', title: 'Breaks'), entries: [_msgEntry('u1')])],
          exists: stored.containsKey,
          putMeta: (m) => stored[m.id] = m,
          importSession: (id, entries, {tip}) async =>
              throw StateError('session write failed'),
          deleteSession: (id) async {},
        ),
        throwsStateError,
      );
      expect(stored, isEmpty);
    });

    test('skips are counted even when the first new chat fails', () async {
      final stored = <String, ChatMeta>{
        'existing': _meta('existing', title: 'Keep me'),
      };

      Object? caught;
      try {
        await AgentChatArchive.import(
          [
            _dump(_meta('existing', title: 'Skipped')),
            _dump(_meta('new', title: 'Breaks'), entries: [_msgEntry('u1')]),
          ],
          exists: stored.containsKey,
          putMeta: (m) => stored[m.id] = m,
          importSession: (id, entries, {tip}) async =>
              throw StateError('session write failed'),
          deleteSession: (id) async {},
        );
      } on AgentChatImportPartial catch (e) {
        caught = e;
      }
      expect(caught, isA<AgentChatImportPartial>());
      expect((caught as AgentChatImportPartial).skipped, 1);
    });
  });
}
