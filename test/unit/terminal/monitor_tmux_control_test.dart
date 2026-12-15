/// Monitor `tmux -CC` control-mode support, discovery via `/api/v1/exec`,
/// `Ready.user` propagation, `gap_truncated` recovery, and `exec` timeout
/// override against a real loopback HTTP/WebSocket mock Monitor server.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  setUpAll(initRustLibForTest);

  late HttpServer server;
  late List<Map<String, dynamic>> openedFrames;
  late List<Map<String, dynamic>> controlFramesReceived;
  late Future<Map<String, dynamic>> Function(String cmd) onExec;
  late void Function(WebSocket ws, Map<String, dynamic> openMsg) onWsOpened;

  setUp(() async {
    await openTestDb();
    openedFrames = [];
    controlFramesReceived = [];
    onExec = (cmd) async => {'stdout': '', 'stderr': '', 'exit_code': 0};
    onWsOpened = (ws, openMsg) {
      ws.add(jsonEncode({
        'type': 'ready',
        'session': 'h1',
        'since': 0,
        'user': 'sbm',
      }));
    };

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (await answerAgentHealth(req)) return;
      if (req.uri.path == '/api/v1/terminal/ws') {
        final ws = await WebSocketTransformer.upgrade(
          req,
          protocolSelector: (protocols) => protocols.first,
        );
        ws.listen((event) {
          if (event is String) {
            final msg = jsonDecode(event) as Map<String, dynamic>;
            controlFramesReceived.add(msg);
            if (msg['type'] == 'open') {
              openedFrames.add(msg);
              onWsOpened(ws, msg);
            } else if (msg['type'] == 'close') {
              unawaited(ws.close());
            }
          }
        });
        return;
      }

      final bodyText = await utf8.decoder.bind(req).join();
      final Map<String, dynamic> resp;
      switch (req.uri.path) {
        case '/api/v1/login':
          resp = {'token': 'tok-1'};
        case '/api/v1/capabilities':
          resp = {
            'access': {'ok': true},
            'features': ['tmux', 'tmux_control'],
          };
        case '/api/v1/ws-ticket':
          resp = {'ticket': 't-1'};
        case '/api/v1/exec':
          final payload = jsonDecode(bodyText) as Map<String, dynamic>;
          resp = await onExec(payload['cmd'] as String);
        default:
          req.response.statusCode = 404;
          await req.response.close();
          return;
      }
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(resp));
      await req.response.close();
    });
  });

  tearDown(() async {
    await RouteDialService.resetPoolsForTesting();
    await server.close(force: true);
    await closeTestDb();
  });

  test('capabilities parses tmux_control feature on MonitorHttpClient', () async {
    final client = MonitorHttpClient(
      monitorNodeAt('http://127.0.0.1:${server.port}'),
      pwd: 'pw',
    );
    addTearDown(client.dispose);

    final caps = await client.capabilities();
    expect(caps.features, contains(MonitorFeature.tmuxControl));
    expect(client.supportsTmuxControl, isTrue);
  });

  test('MonitorShellBackend discovers tmux via /api/v1/exec including stderr no-server', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-tmux',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    onExec = (cmd) async {
      if (cmd.contains('command -v tmux')) {
        return {'stdout': '/usr/bin/tmux\n', 'stderr': '', 'exit_code': 0};
      }
      if (cmd.contains('list-sessions')) {
        return {
          'stdout': '',
          'stderr': 'no server running on /tmp/tmux-1000/default\n',
          'exit_code': 1,
        };
      }
      return {'stdout': '', 'stderr': '', 'exit_code': 0};
    };

    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);
    final discovery = TmuxSession.runner(backend.runExec);
    addTearDown(discovery.dispose);

    expect(await discovery.isAvailable(), isTrue);
    expect(discovery.scanner.tmuxBin, '/usr/bin/tmux');
    expect(await discovery.tryListSessions(), isEmpty);
  });

  test('openTmuxControl sends structured control-mode targets and surfaces Ready.user', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-cc',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    final attachSess = await backend.openTmuxControl(
      width: 100,
      height: 30,
      sessionId: r'$3',
      windowIndex: 2,
    );
    addTearDown(attachSess.close);

    expect(openedFrames.last['target'], {
      'kind': 'tmux',
      'session': r'$3',
      'control': true,
      'window': 2,
    });
    expect(attachSess.connectedUser, 'sbm');
    expect(backend.connectedUser, 'sbm');

    final termSession = TerminalSession(source: ServerSource(spi));
    addTearDown(termSession.close);
    await termSession.connect();
    final plainShell = await termSession.openShell();
    expect(plainShell, isNotNull);
    termSession.bindForeground(plainShell!);
    expect(termSession.connectedUser, 'sbm');
    expect(termSession.connectedSshUser, isNull);

    final newSess = await backend.openTmuxControl(
      width: 80,
      height: 24,
      newSessionName: 'work',
    );
    addTearDown(newSess.close);
    expect(openedFrames.last['target'], {
      'kind': 'tmux_new',
      'name': 'work',
      'control': true,
    });
  });

  test('discarding a candidate control session leaves bound foreground ping healthy', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-fg',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    final fg = await backend.openShell(width: 80, height: 24) as MonitorShellSession;
    addTearDown(fg.close);
    backend.setForegroundSession(fg);

    final candidate = await backend.openTmuxControl(
      width: 80,
      height: 24,
      sessionId: r'$1',
    );
    candidate.close();
    await candidate.done.timeout(const Duration(seconds: 5));

    // Discarding an unbound candidate must not break health checks or user info.
    await expectLater(backend.ping(), completes);
    expect(backend.connectedUser, 'sbm');
  });

  test('session_gone sets shouldReconnectOnEnd while exit and superseded do not', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-end',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    final sockets = <WebSocket>[];
    onWsOpened = (ws, _) {
      sockets.add(ws);
      ws.add(jsonEncode({
        'type': 'ready',
        'session': 'h-${sockets.length}',
        'since': 0,
        'user': 'sbm',
      }));
    };

    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    final sGone = await backend.openShell(width: 80, height: 24) as MonitorShellSession;
    sockets.last.add(jsonEncode({
      'type': 'error',
      'code': 'session_gone',
      'message': 'expired',
    }));
    await sGone.done.timeout(const Duration(seconds: 5));
    expect(sGone.shouldReconnectOnEnd, isTrue);

    final sSuperseded =
        await backend.openShell(width: 80, height: 24) as MonitorShellSession;
    sockets.last.add(jsonEncode({
      'type': 'error',
      'code': 'superseded',
      'message': 'taken over',
    }));
    await sSuperseded.done.timeout(const Duration(seconds: 5));
    expect(sSuperseded.shouldReconnectOnEnd, isFalse);

    final sExit = await backend.openShell(width: 80, height: 24) as MonitorShellSession;
    sockets.last.add(jsonEncode({'type': 'exit', 'status': 0}));
    await sExit.done.timeout(const Duration(seconds: 5));
    expect(sExit.shouldReconnectOnEnd, isFalse);
  });

  test('non-network open errors do not surface as MonitorHttpErrType.net', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-err',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    onWsOpened = (ws, _) {
      ws.add(jsonEncode({
        'type': 'error',
        'code': 'invalid_input',
        'message': 'bad name',
      }));
    };

    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    await expectLater(
      backend.openTmuxControl(
        width: 80,
        height: 24,
        newSessionName: 'bad:name',
      ),
      throwsA(
        isA<MonitorHttpErr>()
            .having((e) => e.type, 'type', MonitorHttpErrType.unknown)
            .having((e) => e.message, 'message', 'bad name'),
      ),
    );
  });

  test('runExec timeout does not evict the shared Monitor pool lease', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-to',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    final lease = await RouteDialService.acquireMonitor(spi);
    addTearDown(lease.release);

    onExec = (_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return {'stdout': 'slow', 'stderr': '', 'exit_code': 0};
    };

    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    await expectLater(
      backend.runExec('slow-probe', timeout: const Duration(milliseconds: 50)),
      throwsA(isA<TimeoutException>()),
    );
    expect(lease.isSuperseded, isFalse);
  });

  test('control-mode gap_truncated fires callback without injecting ESC c or leaking bytes', () async {
    final spi = seedMonitorServer(
      id: 'srv-mon-gap',
      name: 'mon',
      url: 'http://127.0.0.1:${server.port}',
      allowInsecure: true,
    );
    late WebSocket serverWs;
    onWsOpened = (ws, _) {
      serverWs = ws;
      ws.add(jsonEncode({
        'type': 'ready',
        'session': 'h-gap',
        'since': 0,
        'user': 'sbm',
      }));
    };

    final backend = MonitorShellBackend.forServer(spi, supportsTmux: true);
    addTearDown(backend.close);

    var gapTriggered = false;
    final sess = await backend.openTmuxControl(
      width: 80,
      height: 24,
      sessionId: r'$0',
      onGapTruncated: () => gapTriggered = true,
    );
    addTearDown(sess.close);

    final received = <int>[];
    final sub = sess.stdout.listen(received.addAll);
    addTearDown(sub.cancel);

    serverWs.add(jsonEncode({
      'type': 'error',
      'code': 'gap_truncated',
      'message': 'Some output was lost while disconnected',
    }));
    // Any truncated replay sent right after gap_truncated must not reach -CC.
    serverWs.add(utf8.encode('corrupted-partial-line\n'));

    await sess.done.timeout(const Duration(seconds: 5));
    await serverWs.done.timeout(const Duration(seconds: 5));
    expect(gapTriggered, isTrue);
    expect(sess.shouldReconnectOnEnd, isTrue);
    expect(received, isEmpty);
    expect(
      controlFramesReceived.any((m) => m['type'] == 'close'),
      isTrue,
    );
  });

  test('MonitorHttpClient.exec honors custom receiveTimeout', () async {
    final client = MonitorHttpClient(
      monitorNodeAt('http://127.0.0.1:${server.port}'),
      pwd: 'pw',
    );
    addTearDown(client.dispose);

    onExec = (_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return {'stdout': 'late', 'stderr': '', 'exit_code': 0};
    };

    await expectLater(
      client.exec('sleep 1', receiveTimeout: const Duration(milliseconds: 50)),
      throwsA(
        isA<MonitorHttpErr>().having((e) => e.type, 'type', MonitorHttpErrType.net),
      ),
    );
  });
}
