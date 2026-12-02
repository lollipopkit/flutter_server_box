// The Agent on the real runtime: fl_pi_llm on QuickJS, a mock
// OpenAI-compatible server standing in for the provider — and for the one
// endpoint the `askAi` settings of an older install pointed at.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/service/in_flight_work.dart';
import 'package:server_box/data/model/ai/ask_ai_models.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/remote_desktop.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/agent/host.dart';

import '../../helpers/llm_lib_helper.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

/// What each request asked for, and the tool calls the mock answers with:
/// `ls` for "list files", `rm -rf /srv` for "wipe it", and a closing line
/// once a tool result is in.
Future<(HttpServer, List<Map<String, Object?>>)> _mockServer() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <Map<String, Object?>>[];
  _keys.clear();
  server.listen((req) async {
    if (req.method == 'GET') {
      req.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'data': [
              {'id': 'echo'},
            ],
          }),
        );
      await req.response.close();
      return;
    }
    final body =
        jsonDecode(await utf8.decodeStream(req)) as Map<String, Object?>;
    seen.add(body);
    _keys.add(req.headers.value('authorization') ?? '');
    final msgs = (body['messages'] as List).cast<Map<String, Object?>>();
    final res = req.response
      ..headers.contentType = ContentType('text', 'event-stream')
      ..bufferOutput = false;
    void send(Map<String, Object?> delta, [String? finish]) => res.write(
      'data: ${jsonEncode({
        'id': 'c',
        'object': 'chat.completion.chunk',
        'created': 1,
        'model': body['model'],
        'choices': [
          {'index': 0, 'delta': delta, 'finish_reason': finish},
        ],
      })}\n\n',
    );
    void call(String name, Map<String, Object?> args) => send({
      'tool_calls': [
        {
          'index': 0,
          'id': 'call_${seen.length}',
          'type': 'function',
          'function': {'name': name, 'arguments': jsonEncode(args)},
        },
      ],
    }, 'tool_calls');

    final last = msgs.last;
    final text = '${msgs.lastWhere((m) => m['role'] == 'user')['content']}';
    final results = msgs.reversed
        .takeWhile((m) => m['role'] != 'user')
        .where((m) => m['role'] == 'tool')
        .length;
    // A model in a loop: the same read-only command, again and again.
    if (text.contains('keep listing') && results < 4) {
      call('terminal_run', {
        'command': 'ls',
        'description': 'List the files.',
        'safe_to_run': true,
        'destructive': false,
      });
    } else if (text.contains('ask me') && last['role'] != 'tool') {
      call('ask_user', {
        'title': 'Sign in',
        'questions': [
          {
            'id': 'how',
            'question': 'How to sign in?',
            'options': [
              {'label': 'Password', 'description': 'Asked below.'},
              {'label': 'Key'},
            ],
          },
        ],
        'fields': [
          {'id': 'user', 'label': 'User', 'type': 'text'},
          {'id': 'pw', 'label': 'Password', 'type': 'secret', 'required': true},
        ],
      });
    } else if (text.contains('think first')) {
      send({'reasoning_content': 'Checking the uptime.'});
      send({'content': 'It has been up a week.'}, 'stop');
    } else if (last['role'] == 'tool') {
      send({'content': 'Done.'}, 'stop');
    } else if (text.contains('list files')) {
      call('terminal_run', {
        'command': 'ls',
        'description': 'List the files.',
        'safe_to_run': true,
        'destructive': false,
      });
    } else if (text.contains('wipe it')) {
      call('terminal_run', {
        'command': 'rm -rf /srv',
        'description': 'Delete everything under /srv.',
        'safe_to_run': false,
        'destructive': true,
      });
    } else {
      send({'content': 'Hello.'}, 'stop');
    }
    res.write('data: [DONE]\n\n');
    await res.close();
  });
  return (server, seen);
}

/// The `Authorization` of each chat request, beside [_mockServer]'s bodies.
final _keys = <String>[];

/// The names of the tools a request offered.
Set<String> _tools(Map<String, Object?> request) => {
  for (final t in (request['tools'] as List? ?? const []).cast<Map<String, Object?>>())
    (t['function'] as Map)['name'] as String,
};

void main() {
  late HttpServer server;
  late List<Map<String, Object?>> seen;
  final ran = <String>[];
  final credentials = MemoryCredentials({});
  final chats = Directory.systemTemp.createTempSync('llm_agent_test');

  setUpAll(() async {
    // Whether a command runs by itself is `sbm_parser::command_risk`, over FFI.
    await initRustLibForTest();
    (server, seen) = await _mockServer();
    await openTestDb();
    getIt.registerSingleton<SettingStore>(SettingStore('setting_test'));
    getIt.registerSingleton<ServerStore>(ServerStore());
    getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    getIt.registerSingleton<SnippetStore>(SnippetStore());
    getIt.registerSingleton<RemoteDesktopStore>(RemoteDesktopStore());
    getIt.registerSingleton<PveStore>(PveStore());
    Stores.setting.serverStatusUpdateInterval.put(0);
    for (final store in LlmStores.all) {
      await store.init();
    }
    // What an install that set the Agent up before fl_pi_llm has stored.
    Stores.setting.set('askAi', {
      'baseUrl': 'http://127.0.0.1:${server.port}/v1',
      'apiKey': 'sk-old',
      'model': 'echo',
      'protocol': 'chatCompletions',
      'autoRunSafeCommands': true,
    });

    final container = ProviderContainer();
    final unbind = AppContainer.bind(container);
    addTearDown(() {
      unbind();
      container.dispose();
    });
    await LlmHost.init(
      directory: chats.path,
      // The chat files' key, which an app reads from the keychain.
      key: Uint8List(32),
      credentials: credentials,
      externalLibrary: llmNativeLib(),
      // An OpenAI-compatible gateway, as a shell exports it.
      environment: () => {
        'OPENAI_BASE_URL': 'http://127.0.0.1:${server.port}/v1',
        'OPENAI_API_KEY': 'sk-gateway',
        'OPENAI_MODEL': 'echo',
      },
    );
    LlmUi.genTitle = () => false;

    TerminalHosts.register(
      'srv-1',
      TerminalHost(
        serverName: 'web',
        run: (command, {cancel}) async {
          ran.add(command.command);
          return AskAiCommandResult(
            command: command.command,
            stdout: 'a.txt b.txt',
            stderr: '',
            exitCode: 0,
            duration: const Duration(milliseconds: 3),
          );
        },
        insert: (_) {},
        screen: () => r'root@web:~# ',
        programStatus: () => '',
      ),
    );
  });

  tearDownAll(() async {
    await Chats.closeAll();
    await Llm.rt.dispose();
    chats.deleteSync(recursive: true);
    await server.close(force: true);
    await getIt.reset();
    await closeTestDb();
  });

  test('OPENAI_BASE_URL is the system provider, and its key goes nowhere else', () async {
    expect(Llm.configured.value, contains(SystemProvider.id));
    expect(Llm.envAuth.value, isNot(contains('openai')), reason: "a gateway's key is not OpenAI's");
    final id = Chats.create();
    LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
    await Chats.send(id, 'hello');
    expect(seen.last['model'], 'echo');
    expect(_keys.last, 'Bearer sk-gateway');
  });

  // What the setting is for: a credential in a prompt is a credential on
  // somebody else's endpoint. The key is the shape a vendor's token has, which
  // is what the built-in rules recognise.
  test('a secret in a prompt does not reach the endpoint', () async {
    expect(Stores.setting.agentRedact.fetch(), isTrue, reason: 'on by default');
    final id = Chats.create();
    LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
    const token = 'ghp_abcdefghijklmnopqrstuvwxyz012345';
    await Chats.send(id, 'my token is $token');

    final sent = jsonEncode(seen.last);
    expect(sent, isNot(contains(token)));
    // The kind and number are readable; the nonce is random, so a
    // placeholder cannot be guessed and asked to be restored.
    expect(sent, contains('__SBM_GITHUB_TOKEN_1_'));

    // And the conversation still shows what the user typed.
    final chat = await Chats.open(id);
    final said = chat.entries.value.firstWhere((e) => e.message?.role == 'user').message!;
    expect(jsonEncode(said.json), contains(token));

    // What is reported is the kind and the count, never the value.
    expect(Llm.rt.redactionCounts, containsPair('github_token', greaterThan(0)));
    expect(Llm.rt.redactionCounts.toString(), isNot(contains(token)));
  });

  // Turned off while a chat is open, without waiting for the next launch.
  test('the redaction switch reaches the running engine', () async {
    final id = Chats.create();
    LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
    const token = 'ghp_abcdefghijklmnopqrstuvwxyz012345';

    await Stores.setting.agentRedact.set(false);
    addTearDown(() => Stores.setting.agentRedact.set(true));
    await Chats.send(id, 'my token is $token');
    expect(jsonEncode(seen.last), contains(token), reason: 'off sends it');

    await Stores.setting.agentRedact.set(true);
    await Chats.send(id, 'and $token');
    final sent = jsonEncode(seen.last);
    expect(sent, isNot(contains(token)), reason: 'on hides it again');
  });

  // A rule saved while the switch is off is stored, and nothing is hidden
  // until it is on; one that does not compile is refused and stores nothing.
  test('saving the rules leaves the switch where it is', () async {
    final source = LocalRedactSource();
    const token = 'ghp_abcdefghijklmnopqrstuvwxyz012345';
    await Stores.setting.agentRedact.set(false);
    addTearDown(() async {
      await Stores.setting.agentRedact.set(true);
      await Stores.setting.agentRedactRules.set(const []);
    });
    final mine = {'pattern': r'\bZZZ[0-9]{4}\b', 'name': 'mine'};
    expect(await source.save(jsonEncode({'custom': [mine]})), isNull);

    final id = Chats.create();
    LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
    await Chats.send(id, 'my token is $token');
    expect(jsonEncode(seen.last), contains(token), reason: 'still off');

    final refused = await source.save(jsonEncode({
      'custom': [mine, {'pattern': '(unclosed', 'name': 'bad'}],
    }));
    expect(refused, contains('bad'));
    expect(Stores.setting.agentRedactRules.fetch(), [mine]);
  });

  // A rule that came in unchecked, by a restore or a sync, costs only itself.
  test('a stored rule that does not compile leaves the rest in force', () async {
    const token = 'ghp_abcdefghijklmnopqrstuvwxyz012345';
    addTearDown(() async {
      await Stores.setting.agentRedact.set(true);
      await Stores.setting.agentRedactRules.set(const []);
    });
    await Stores.setting.agentRedact.set(false);
    await Stores.setting.agentRedactRules.set([
      {'pattern': '(unclosed', 'name': 'bad'},
    ]);
    await Stores.setting.agentRedact.set(true);

    final id = Chats.create();
    LlmStores.chat.put(LlmStores.chat.fetch(id)!.copyWith(model: const LlmModelRef(SystemProvider.id, 'echo')));
    await Chats.send(id, 'my token is $token');
    expect(jsonEncode(seen.last), isNot(contains(token)));
  });

  test("the model's thinking is streamed, and kept with the reply", () async {
    final id = Chats.create();
    final chat = await Chats.open(id);
    final streamed = <String>[];
    void onStream() => streamed.add(chat.streaming.value?.thinking ?? '');
    chat.streaming.addListener(onStream);
    addTearDown(() => chat.streaming.removeListener(onStream));

    await Chats.send(id, 'think first');

    expect(streamed, contains('Checking the uptime.'));
    final reply = chat.entries.value.last.message!;
    expect(reply.thinking, 'Checking the uptime.');
    expect(reply.text, 'It has been up a week.');
  });

  group("the app's own features", () {
    final ctx = ToolCtx('c', LlmCancelToken());
    String text(LlmToolResult r) => r.content.single['text'] as String;
    ToolFunc tool(String name) => Tools.internal(name)!;

    test('are offered to the app-wide Agent, not to a terminal', () async {
      final id = Chats.create();
      await Chats.send(id, 'hello');
      expect(_tools(seen.last), containsAll(['snippet', 'virt_read', 'benchmark', 'remote_desktop']));
      final t = Chats.create(scope: AgentScope.terminal('srv-1'));
      await Chats.send(t, 'hello');
      expect(_tools(seen.last).intersection({'snippet', 'virt_read', 'benchmark', 'remote_desktop'}), isEmpty);
    });

    test('snippets: read freely, changed with a yes, never set to run by themselves', () async {
      final snippet = tool('snippet');
      expect(snippet.effect({'action': 'list'}), LlmEffect.read);
      expect(snippet.effect({'action': 'add'}), LlmEffect.change);

      // One the user set to run on a server when it connects — a server the
      // database has, which the setting points at.
      Stores.server.put(spiFixture(name: 'web', id: 'srv-1', ip: '10.0.0.1'));
      addTearDown(() => Stores.server.deleteById('srv-1'));
      AppContainer.container.read(snippetProvider.notifier).add(
        const Snippet(id: 'sn-1', name: 'uptime', script: 'uptime', autoRunOn: ['srv-1']),
      );
      expect(text(await snippet.run({'action': 'list'}, ctx)), isNot(contains('autoRunOn')));

      await snippet.run({'action': 'update', 'id': 'sn-1', 'script': 'uptime -p'}, ctx);
      final updated = AppContainer.container.read(snippetProvider).snippets.singleWhere((s) => s.id == 'sn-1');
      expect(updated.script, 'uptime -p');
      expect(updated.autoRunOn, ['srv-1'], reason: 'the model does not touch it');

      final added = text(await snippet.run({'action': 'add', 'name': 'df', 'script': 'df -h', 'tags': ['disk']}, ctx));
      // Everything between the parentheses: a `ShortId` can hold `-` and `+`,
      // which `\w` does not match, and the test failed whenever one did.
      final newId = RegExp(r'\(([^()]+)\)\.$').firstMatch(added)![1]!;
      expect(Stores.snippet.fetch().singleWhere((s) => s.id == newId).tags, ['disk']);
      await snippet.run({'action': 'delete', 'id': newId}, ctx);
      await snippet.run({'action': 'delete', 'id': 'sn-1'}, ctx);
      expect(Stores.snippet.fetch(), isEmpty);
    });

    test('virtualization: only what is loaded, never a load', () async {
      expect(text(await tool('virt_read').run({}, ctx)), contains('No virtualization host'));
    });

    test('remote desktop: listed freely; one without a password is left to the user', () async {
      final rd = tool('remote_desktop');
      expect(text(await rd.run({'action': 'list'}, ctx)), 'No remote desktop profiles.');
      Stores.server.put(spiFixture(name: 'web', id: 'srv-1', ip: '10.0.0.1'));
      addTearDown(() => Stores.server.deleteById('srv-1'));
      Stores.remoteDesktop.put(const RemoteDesktopProfile(
        id: 'rd-1',
        serverId: 'srv-1',
        name: 'desk',
        protocol: RemoteDesktopProtocol.vnc,
        port: 5900,
      ));
      addTearDown(() => Stores.remoteDesktop.deleteById('rd-1'));
      expect(text(await rd.run({'action': 'list'}, ctx)), contains('"password_saved":false'));
      expect(rd.effect({'action': 'connect', 'profile_id': 'rd-1'}), LlmEffect.change);
      await expectLater(rd.run({'action': 'connect', 'profile_id': 'rd-1'}, ctx), throwsA(isA<LlmException>()));
      await expectLater(rd.run({'action': 'connect', 'profile_id': 'nope'}, ctx), throwsA(isA<LlmException>()));
    });

    test('benchmark: read freely, a run never allowed for good', () async {
      final bench = tool('benchmark');
      expect(bench.allowAlways, isFalse);
      expect(bench.effect({'action': 'run'}), LlmEffect.change);
      expect(bench.effect({'action': 'read'}), LlmEffect.read);
      await expectLater(bench.run({'action': 'list', 'server_id': 'nope'}, ctx), throwsA(isA<LlmException>()));
    });
  });

  group('a form the model asks for', () {
    Future<(OpenChat, Future<void>)> asked() async {
      final id = Chats.create();
      final chat = await Chats.open(id);
      final sending = Chats.send(id, 'ask me');
      while (chat.pendingInput.value == null) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(Chats.isWaiting(id), isTrue);
      return (chat, sending);
    }

    String toolResult() => '${(seen.last['messages'] as List).last['content']}';

    test('holds background time while the reply runs, not while it waits', () async {
      final holds = <int>[];
      void record() => holds.add(InFlightWork.holds);
      Chats.working.addListener(record);
      addTearDown(() => Chats.working.removeListener(record));
      final (chat, sending) = await asked();
      expect(holds, contains(1));
      expect(InFlightWork.holds, 0);
      Chats.cancelInput(chat.id);
      await sending;
      expect(InFlightWork.holds, 0);
    });

    test('needs no approval, and a secret never reaches the model', () async {
      final (chat, sending) = await asked();
      expect(chat.approvals.value, isEmpty);
      Chats.submitInput(chat.id, answers: {'how': 'Password'}, values: {'user': 'admin', 'pw': 'hunter2'});
      await sending;

      final result = toolResult();
      expect(result, contains('"status":"submitted"'));
      expect(result, contains('"user":"admin"'));
      expect(result, contains('"how":"Password"'));
      expect(result, contains('sec_'));
      expect(jsonEncode(seen), isNot(contains('hunter2')));
      expect(jsonEncode([for (final e in chat.entries.value) e.json]), isNot(contains('hunter2')));
      expect(Chats.isWaiting(chat.id), isFalse);
    });

    test('a message sent instead cancels it, and goes to the model with that', () async {
      final (chat, sending) = await asked();
      Chats.cancelInput(chat.id, message: 'use my key instead');
      await sending;
      expect(toolResult(), contains('"status":"cancelled"'));
      expect(toolResult(), contains('use my key instead'));
    });

    test('stopping the reply takes it away', () async {
      final (chat, sending) = await asked();
      await Chats.abort(chat.id);
      await sending;
      expect(chat.pendingInput.value, isNull);
    });
  });

  test("an app notice is the app's, and the model answers it", () async {
    final id = Chats.create();
    final chat = await Chats.open(id);
    await Chats.notify(id, 'The benchmark ended.');
    final first = chat.entries.value.first.message!;
    expect(Chats.noticeOf(first), 'The benchmark ended.');
    expect(chat.entries.value.last.message!.role, 'assistant');
    expect((seen.last['messages'] as List).first['content'], contains('<app_notice>'));
  });

  group('the settings from before fl_pi_llm', () {
    test('become a provider, its key a credential', () async {
      final provider = LlmStores.llm.customProviders.single;
      expect(provider.id, LegacyAskAiMigration.providerId);
      expect(provider.api, LlmApi.openaiCompletions);
      expect(provider.baseUrl, 'http://127.0.0.1:${server.port}/v1');
      expect(provider.models, ['echo']);
      expect(
        (await credentials.read(LegacyAskAiMigration.providerId))?.key,
        'sk-old',
      );
      expect(
        LlmStores.llm.defaultModel.get(),
        const LlmModelRef(LegacyAskAiMigration.providerId, 'echo'),
      );
    });

    test('and the row, key and all, is gone from the database', () {
      expect(Stores.setting.get<Object>(LegacyAskAiMigration.key), isNull);
    });
  });

  group("a terminal's chat", () {
    final scope = AgentScope.terminal('srv-1');

    test('is offered that terminal and nothing else', () async {
      final id = Chats.create(scope: scope);
      await Chats.send(id, 'hello');
      expect(_tools(seen.last), {'terminal_run', 'terminal_screen', 'ask_user'});
      expect(
        (seen.last['messages'] as List).first['content'],
        contains('"web"'),
        reason: 'the prompt names the server',
      );
    });

    test('asks about a read as about any command, and reads its result', () async {
      ran.clear();
      final id = Chats.create(scope: scope);
      final chat = await Chats.open(id);
      final sending = Chats.send(id, 'list files');

      while (chat.approvals.value.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(ran, isEmpty);
      Chats.answer(id, ApprovalAnswer.once);
      await sending;

      expect(ran, ['ls']);
      expect(chat.approvals.value, isEmpty);
      final roles = [for (final e in chat.entries.value) e.message?.role];
      expect(roles, ['user', 'assistant', 'toolResult', 'assistant']);
      expect(chat.entries.value.last.message!.text, 'Done.');
    });

    test('refuses what a deny rule names, whatever the mode', () async {
      ran.clear();
      LlmApprovals.store(const LlmPermissions(defaultMode: LlmPermissionMode.bypass, deny: ['rm -rf *']));
      addTearDown(() => LlmApprovals.store(const LlmPermissions()));
      final id = Chats.create(scope: scope);
      final chat = await Chats.open(id);
      await Chats.send(id, 'wipe it');

      expect(ran, isEmpty);
      expect(chat.approvals.value, isEmpty);
      final result = chat.entries.value.firstWhere((e) => e.message?.role == 'toolResult').message!.text;
      expect(result, contains('rm -rf *'));
    });

    test('runs a destructive one unasked when all is allowed', () async {
      ran.clear();
      LlmApprovals.pickMode(LlmPermissionMode.bypass);
      addTearDown(() => LlmApprovals.store(const LlmPermissions()));
      final id = Chats.create(scope: scope);
      final chat = await Chats.open(id);
      await Chats.send(id, 'wipe it');

      expect(ran, ['rm -rf /srv']);
      expect(chat.approvals.value, isEmpty);
    });

    test('asks before anything destructive, and a no runs nothing', () async {
      ran.clear();
      final id = Chats.create(scope: scope);
      final chat = await Chats.open(id);
      final sending = Chats.send(id, 'wipe it');

      while (chat.approvals.value.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      final pending = chat.approvals.value.single.call;
      expect(pending.name, 'terminal_run');
      // Every call is its own question for a tool like this one.
      expect(Tools.internal(pending.name)?.allowAlways, isFalse);
      Chats.answer(id, ApprovalAnswer.deny);
      await sending;

      expect(ran, isEmpty);
      expect(chat.entries.value.last.message!.text, 'Done.');
    });
  });

  test('a terminal chat is told of the skills and can load them', () async {
    final root = Directory.systemTemp.createTempSync('skills');
    addTearDown(() {
      Skills.remove('nginx');
      root.deleteSync(recursive: true);
    });
    Skills.root = root.path;
    final md = '---\nname: nginx\ndescription: Checks an nginx config.\n---\nRun nginx -t.\n';
    await Skills.install(
      SkillDiscovery.find({'SKILL.md': Uint8List.fromList(utf8.encode(md))}).single,
      SkillSource.parse('o/r'),
    );

    final id = Chats.create(scope: AgentScope.terminal('srv-1'));
    await Chats.send(id, 'hello');
    expect(_tools(seen.last), {'terminal_run', 'terminal_screen', 'skill', 'ask_user'});
    expect(
      (seen.last['messages'] as List).first['content'],
      contains('- nginx: Checks an nginx config.'),
    );
  });

  test("the app-wide Agent's chat gets the servers, not a terminal", () async {
    final id = Chats.create();
    await Chats.send(id, 'hello');
    final tools = _tools(seen.last);
    expect(tools, containsAll(['run_shell_command', 'read_file', 'serverbox']));
    expect(tools.intersection({'terminal_run', 'terminal_screen'}), isEmpty);
  });

  test('a terminal chat is listed apart from the app-wide ones', () {
    final terminal = LlmStores.chat.all(scope: AgentScope.terminal('srv-1'));
    final global = LlmStores.chat.all();
    expect(terminal, isNotEmpty);
    expect(global, isNotEmpty);
    expect(
      {for (final m in terminal) m.id}.intersection({
        for (final m in global) m.id,
      }),
      isEmpty,
    );
  });
}
