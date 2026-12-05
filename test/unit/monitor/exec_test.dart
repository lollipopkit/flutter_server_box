import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/service/monitor_login_devices.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/local_http.dart';
import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  late HttpServer server;
  late LocalHttp localHttp;
  late MonitorHttpClient client;
  late MonitorExec exec;
  late Future<(int, Map<String, Object?>)> Function(Map<String, dynamic> body)
      onExec;
  Map<String, dynamic>? lastExecBody;

  setUp(() async {
    MonitorLoginDevices.store = MemoryDeviceTokenStore();
    MonitorLoginDevices.resetForTest();
    lastExecBody = null;
    onExec = (body) async => (
      200,
      {
        'exit_code': 0,
        'stdout': 'ok\n',
        'stderr': '',
        'truncated': false,
        'timed_out': false,
      },
    );

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (await answerAgentHealth(req)) return;
      final raw = await utf8.decoder.bind(req).join();
      final body = raw.isEmpty ? null : jsonDecode(raw) as Map<String, dynamic>;
      final (int status, Map<String, Object?> payload) = switch ((
        req.method,
        req.uri.path,
      )) {
        ('POST', '/api/v1/login') => (200, {'token': 'tok', 'device': 'd1'}),
        ('POST', '/api/v1/exec') => await () {
          lastExecBody = body;
          return onExec(body ?? const {});
        }(),
        _ => (404, {'error': 'not_found'}),
      };
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(payload));
      await req.response.close();
    });

    localHttp = LocalHttp(server);
    HttpOverrides.global = localHttp;
    client = MonitorHttpClient(
      MonitorHttpCredential(
        addr: 'http://127.0.0.1:${server.port}',
        pwd: 'pw',
      ),
    );
    exec = MonitorExec(client);
  });

  tearDown(() async {
    HttpOverrides.global = null;
    client.dispose();
    await server.close(force: true);
  });

  test('composes cmd, stdin, and env with and without entry', () async {
    final stdoutChunks = <String>[];
    final stderrChunks = <String>[];
    onExec = (_) async => (
      200,
      {
        'exit_code': 0,
        'stdout': 'out',
        'stderr': 'err',
        'truncated': false,
        'timed_out': false,
      },
    );

    final direct = await exec.run(
      'echo hi',
      stdin: 'pw\n',
      env: {'FOO': 'bar'},
      onStdout: stdoutChunks.add,
      onStderr: stderrChunks.add,
    );
    expect(direct.exitCode, 0);
    expect(direct.stdout, 'out');
    expect(direct.stderr, 'err');
    expect(stdoutChunks, ['out']);
    expect(stderrChunks, ['err']);
    expect(lastExecBody, {'cmd': 'echo hi', 'stdin': 'pw\n', 'env': {'FOO': 'bar'}});

    await exec.run('body', entry: 'sh', stdin: 'prefix\n');
    expect(lastExecBody, {'cmd': 'sh', 'stdin': 'prefix\nbody\n'});

    await exec.run('body', entry: 'cat | sh');
    expect(lastExecBody, {'cmd': 'cat | sh', 'stdin': 'body\n'});
  });

  test('maps timedOut to localized timeout stderr and MonitorExecResult.timedOut', () async {
    final stderrChunks = <String>[];
    onExec = (_) async => (
      200,
      {
        'exit_code': null,
        'stdout': 'partial',
        'stderr': '',
        'truncated': false,
        'timed_out': true,
      },
    );

    final res = await exec.run('sleep 999', onStderr: stderrChunks.add);
    expect(res, isA<MonitorExecResult>());
    final monitorRes = res as MonitorExecResult;
    expect(monitorRes.timedOut, isTrue);
    expect(monitorRes.exitCode, isNull);
    expect(monitorRes.stderr, libL10n.timeout);
    expect(stderrChunks, [libL10n.timeout]);
  });

  test('sets outputIncomplete when agent reports truncated', () async {
    onExec = (_) async => (
      200,
      {
        'exit_code': 0,
        'stdout': 'prefix',
        'stderr': '',
        'truncated': true,
        'timed_out': false,
      },
    );

    final res = await exec.run('cat big');
    expect(res.outputIncomplete, isTrue);
    expect(res.stdout, 'prefix');
  });

  test('cancel returns mayStillRun and suppresses late request errors', () async {
    final arrived = Completer<void>();
    final gate = Completer<void>();
    final settled = Completer<void>();
    onExec = (_) async {
      if (!arrived.isCompleted) arrived.complete();
      await gate.future;
      scheduleMicrotask(() {
        if (!settled.isCompleted) settled.complete();
      });
      return (500, {'error': 'late failure'});
    };

    final cancel = Completer<void>();
    final pending = exec.run('long-cmd', cancel: cancel.future);
    await arrived.future.timeout(const Duration(seconds: 2));
    cancel.complete();

    final res = await pending;
    expect(res.mayStillRun, isTrue);
    expect(res.exitCode, isNull);
    expect(res.stdout, '');
    expect(res.stderr, '');

    // Complete the abandoned server response with an error and ensure no
    // unhandled async error escapes.
    gate.complete();
    await settled.future.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(Duration.zero);
  });
}
