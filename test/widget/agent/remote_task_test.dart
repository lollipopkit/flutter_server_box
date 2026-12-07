import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show ComposerButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/ai/remote_agent.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/agent/remote_composer.dart';
import 'package:server_box/view/page/agent/remote_task.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

class _RealHttp extends HttpOverrides {}

class _FakeAgent {
  _FakeAgent._(this._server);
  final HttpServer _server;

  Map<String, Object?>? flowDetail;
  int flowStatusCode = 200;
  int flowReads = 0;
  final List<Map<String, dynamic>> answers = [];
  final List<Map<String, dynamic>> replies = [];
  int stopCalls = 0;

  String get addr => 'http://127.0.0.1:${_server.port}';

  static Future<_FakeAgent> start() async {
    final agent = _FakeAgent._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    agent._server.listen(agent._serve);
    return agent;
  }

  Future<void> _serve(HttpRequest req) async {
    if (await answerAgentHealth(req)) return;
    final bodyStr = await utf8.decoder.bind(req).join();
    final res = req.response..headers.contentType = ContentType.json;
    final path = req.uri.path;
    if (path == '/api/v1/login') {
      res.write(jsonEncode({'token': 'tok'}));
    } else if (path == '/api/v1/agent/flows') {
      res.write(jsonEncode({
        'flows': const <Object?>[],
        'configured': true,
        'defaultMode': 'auto',
        'bypassAllowed': false,
      }));
    } else if (path == '/api/v1/agent/choices') {
      res.write(jsonEncode({
        'models': const <Object?>[],
        'thinkingLevels': const <String>[],
        'thinkingLevel': 'off',
      }));
    } else if (path == '/api/v1/agent/events') {
      res.headers
        ..contentType = ContentType('text', 'event-stream')
        ..chunkedTransferEncoding = false;
      final socket = await res.detachSocket();
      socket.write(': ping\n\n');
      await socket.drain<void>().catchError((_) {});
      socket.destroy();
      return;
    } else if (path == '/api/v1/agent/flows/f1') {
      flowReads++;
      res.statusCode = flowStatusCode;
      if (flowStatusCode == 200 && flowDetail != null) {
        res.write(jsonEncode(flowDetail));
      } else {
        res.write(jsonEncode({'error': 'not found'}));
      }
    } else if (path == '/api/v1/agent/flows/f1/answer') {
      answers.add(jsonDecode(bodyStr) as Map<String, dynamic>);
      res.write(jsonEncode({'ok': true}));
    } else if (path == '/api/v1/agent/flows/f1/reply') {
      replies.add(jsonDecode(bodyStr) as Map<String, dynamic>);
      res.write(jsonEncode({
        'id': 'f1',
        'title': 'Check logs',
        'status': 'running',
        'line': '',
        'mode': 'auto',
      }));
    } else if (path == '/api/v1/agent/flows/f1/stop') {
      stopCalls++;
      res.write(jsonEncode({'ok': true}));
    } else {
      res.statusCode = 404;
    }
    await res.close();
  }

  Future<void> close() => _server.close(force: true);
}

final _servers = <String, Spi>{};

class _FakeServersNotifier extends ServersNotifier {
  @override
  ServersState build() => ServersState(servers: {..._servers}, serverOrder: [..._servers.keys]);
}

class _FakeServerNotifier extends ServerNotifier {
  @override
  ServerState build(String id) => ServerState(
    spi: _servers[id]!,
    status: InitStatus.status,
    conn: ServerConn.finished,
    agentCapabilities: const MonitorCapabilities(
      access: MonitorAccess.granted,
      features: {MonitorFeature.agentMode},
      version: '0.4.0',
    ),
  );
}

void main() {
  late ProviderContainer container;
  late _FakeAgent agent;
  late HttpOverrides? prevHttp;

  setUpAll(() async {
    await initRustLibForTest();
    container = ProviderContainer(
      overrides: [
        serversProvider.overrideWith(_FakeServersNotifier.new),
        serverProvider.overrideWith2((_) => _FakeServerNotifier()),
      ],
    );
    final unbind = AppContainer.bind(container);
    addTearDown(() {
      unbind();
      container.dispose();
    });
  });

  setUp(() async {
    prevHttp = HttpOverrides.current;
    HttpOverrides.global = _RealHttp();
    await openTestDb();
    agent = await _FakeAgent.start();
    _servers
      ..clear()
      ..['s1'] = Spi(
        id: 's1',
        name: 'Alpha',
        monitorHttp: MonitorHttpCredential(addr: agent.addr, pwd: 'pw'),
      );
    container.invalidate(serversProvider);
    container.invalidate(serverProvider('s1'));
  });

  tearDown(() async {
    RemoteAgentTasks.reset();
    await agent.close();
    await closeTestDb();
    HttpOverrides.global = prevHttp;
  });

  Future<void> pumpTask(
    WidgetTester tester, {
    String flowId = 'f1',
    List<String>? capturedTitles,
  }) async {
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
              return Scaffold(
                body: RemoteTaskView(
                  task: (serverId: 's1', flowId: flowId),
                  header: (title, actions) {
                    capturedTitles?.add(title);
                    return Text(title);
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 60 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<void> waitForLoad(WidgetTester tester) => pumpUntil(
    tester,
    () =>
        agent.flowReads > 0 &&
        find.byType(CircularProgressIndicator).evaluate().isEmpty,
  );

  Future<void> finishTest(WidgetTester tester) async {
    RemoteAgentTasks.reset();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 15));
  }

  testWidgets('shows agentRemoteGone when flow returns 404', (tester) async {
    agent.flowStatusCode = 404;
    await pumpTask(tester);
    await waitForLoad(tester);

    expect(find.text(app_locale.l10n.agentRemoteGone), findsOneWidget);
    await finishTest(tester);
  });

  testWidgets('renders loaded flow, live output, failed error line, and supports reply & stop', (tester) async {
    agent.flowDetail = {
      'flow': {
        'id': 'f1',
        'title': 'Check logs',
        'status': 'failed',
        'line': 'Command exited with 1',
        'mode': 'auto',
      },
      'entries': const <Object?>[],
      'output': {
        'lines': [
          ['stdout', 'line-one'],
          ['stdout', 'line-two'],
        ],
      },
    };
    final titles = <String>[];
    await pumpTask(tester, capturedTitles: titles);
    await waitForLoad(tester);

    expect(titles.last, 'Check logs');
    expect(find.text(app_locale.l10n.agentRemoteStatus('Alpha', 'failed')), findsOneWidget);
    expect(find.text('line-one\nline-two'), findsOneWidget);
    expect(find.text('Command exited with 1'), findsOneWidget);

    // Send a reply -> flow transitions to running
    final replyField = find.descendant(
      of: find.byType(RemoteComposer),
      matching: find.byType(EditableText),
    );
    await tester.enterText(replyField, 'try again');
    await tester.pump();
    await tester.tap(find.byType(ComposerButton));
    await pumpUntil(
      tester,
      () =>
          agent.replies.isNotEmpty &&
          find
              .text(app_locale.l10n.agentRemoteStatus('Alpha', 'running'))
              .evaluate()
              .isNotEmpty,
    );

    expect(agent.replies.length, 1);
    expect(agent.replies.single['text'], 'try again');

    // Now flow is running & composer is empty -> tapping ComposerButton calls stop
    await tester.tap(find.byType(ComposerButton));
    await pumpUntil(tester, () => agent.stopCalls > 0);
    expect(agent.stopCalls, 1);
    await finishTest(tester);
  });

  testWidgets('confirm pending card sends run answer', (tester) async {
    agent.flowDetail = {
      'flow': {
        'id': 'f1',
        'title': 'Restart nginx',
        'status': 'waiting',
        'line': '',
        'mode': 'manual',
        'waiting': 'confirm',
      },
      'entries': const <Object?>[],
      'pending': {
        'id': 'p1',
        'kind': 'confirm',
        'title': 'Approve command',
        'summary': 'Will reload nginx',
        'command': 'systemctl reload nginx',
        'allowRule': 'systemctl reload *',
      },
    };
    await pumpTask(tester);
    await waitForLoad(tester);

    expect(find.text('Approve command'), findsOneWidget);
    expect(find.text('Will reload nginx'), findsOneWidget);
    expect(find.text('systemctl reload nginx'), findsOneWidget);
    expect(find.text(app_locale.l10n.agentRemoteAlways('systemctl reload *')), findsOneWidget);

    await tester.tap(find.text(libL10n.run));
    await pumpUntil(tester, () => agent.answers.isNotEmpty);

    expect(agent.answers.length, 1);
    expect(agent.answers.single['id'], 'p1');
    expect(agent.answers.single['action'], 'run');
    await finishTest(tester);
  });

  testWidgets('danger pending card gates Run anyway behind confirmText', (tester) async {
    agent.flowDetail = {
      'flow': {
        'id': 'f1',
        'title': 'Clean disk',
        'status': 'waiting',
        'line': '',
        'mode': 'manual',
        'waiting': 'danger',
      },
      'entries': const <Object?>[],
      'pending': {
        'id': 'p2',
        'kind': 'danger',
        'title': 'Dangerous command',
        'command': 'rm -rf /tmp/old',
        'confirmText': 'DELETE',
        'alternatives': ['ls /tmp/old'],
      },
    };
    await pumpTask(tester);
    await waitForLoad(tester);

    expect(find.text('Dangerous command'), findsOneWidget);
    expect(find.text('ls /tmp/old'), findsOneWidget);

    // Run anyway is disabled until confirmText matches
    await tester.tap(find.text(app_locale.l10n.agentRemoteRunAnyway));
    await tester.pump();
    expect(agent.answers, isEmpty);

    // Type exact confirmText into the pending card's TextField
    final confirmField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == app_locale.l10n.agentRemoteTypeToRun('DELETE'),
    );
    await tester.enterText(confirmField, 'DELETE');
    await tester.pump();

    await tester.tap(find.text(app_locale.l10n.agentRemoteRunAnyway));
    await pumpUntil(tester, () => agent.answers.isNotEmpty);

    expect(agent.answers.length, 1);
    expect(agent.answers.single['id'], 'p2');
    expect(agent.answers.single['confirm'], 'DELETE');
    await finishTest(tester);
  });

  testWidgets('sudo pending card shows wrongPassword error and submits password with remember', (tester) async {
    agent.flowDetail = {
      'flow': {
        'id': 'f1',
        'title': 'Apt update',
        'status': 'waiting',
        'line': '',
        'mode': 'auto',
        'waiting': 'sudo',
      },
      'entries': const <Object?>[],
      'pending': {
        'id': 'p3',
        'kind': 'sudo',
        'title': 'Sudo required',
        'user': 'admin',
        'command': 'sudo apt update',
        'error': 'wrongPassword',
      },
    };
    await pumpTask(tester);
    await waitForLoad(tester);

    expect(find.text(app_locale.l10n.agentRemoteSudoWrong), findsOneWidget);

    final pwdField = find.byWidgetPredicate((w) => w is TextField && w.obscureText);
    await tester.enterText(pwdField, 's3cr3t');
    await tester.pump();
    await tester.tap(find.text(app_locale.l10n.agentRemoteSudoRemember));
    await tester.pump();
    await tester.tap(find.text(libL10n.ok));
    await pumpUntil(tester, () => agent.answers.isNotEmpty);

    expect(agent.answers.length, 1);
    expect(agent.answers.single['id'], 'p3');
    expect(agent.answers.single['password'], 's3cr3t');
    expect(agent.answers.single['remember'], isTrue);
    await finishTest(tester);
  });

  testWidgets('clarify pending card sends pick answer on option tap', (tester) async {
    agent.flowDetail = {
      'flow': {
        'id': 'f1',
        'title': 'Pick service',
        'status': 'waiting',
        'line': '',
        'mode': 'auto',
        'waiting': 'clarify',
      },
      'entries': const <Object?>[],
      'pending': {
        'id': 'p4',
        'kind': 'clarify',
        'title': 'Which service?',
        'options': [
          {'label': 'nginx', 'hint': 'web'},
          {'label': 'postgres'},
        ],
      },
    };
    await pumpTask(tester);
    await waitForLoad(tester);

    expect(find.text('nginx — web'), findsOneWidget);
    expect(find.text('postgres'), findsOneWidget);

    await tester.tap(find.text('postgres'));
    await pumpUntil(tester, () => agent.answers.isNotEmpty);

    expect(agent.answers.length, 1);
    expect(agent.answers.single['id'], 'p4');
    expect(agent.answers.single['action'], 'pick');
    expect(agent.answers.single['index'], 1);
    await finishTest(tester);
  });
}
