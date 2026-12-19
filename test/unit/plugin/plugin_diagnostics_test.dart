import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/plugin/plugin_diagnostics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

import '../../helpers/test_db.dart';

void main() {
  test('redactAuditCommand masks bearer tokens, secrets, and truncates long commands', () {
    final redacted = redactAuditCommand(
      'curl -H "Authorization: Bearer supersecret" -H "Authorization: Basic \\"dXNlcjpwYXNz\\"" '
      '-u alice:curlpwd --user bob:longpwd -uadmin:glued -su sflags:secret '
      '-u "admin:p&ss" sshpass -p sshpwd '
      '--password=hunter2 --passphrase=phrase1 --token abc123 '
      'secret="a\\"b" https://admin:urlpwd@example.com '
      'https://ghp_tok@github.com/org/repo https://u:p@ss@host.example/x',
      maxChars: 600,
    );
    for (final leaked in [
      'supersecret',
      'dXNlcjpwYXNz',
      'alice:curlpwd',
      'bob:longpwd',
      'glued',
      'sflags:secret',
      'p&ss',
      'sshpwd',
      'hunter2',
      'phrase1',
      'abc123',
      r'a\"b',
      'urlpwd',
      'ghp_tok',
      'p@ss',
    ]) {
      expect(redacted, isNot(contains(leaked)), reason: 'leaked $leaked in $redacted');
    }
    expect(redacted, contains('Authorization: Bearer <redacted>'));
    expect(redacted, contains('Authorization: Basic <redacted>'));
    expect(redacted, contains('--password=<redacted>'));
    expect(redacted, contains('https://admin:<redacted>@example.com'));
    expect(redacted, contains('https://<redacted>@github.com/org/repo'));
    expect(redacted, contains('https://u:<redacted>@host.example/x'));
    expect(redacted, contains('<redacted>'));

    final multiline = redactAuditCommand(
      'curl https://example.com\nsudo -u root id',
    );
    expect(multiline, contains('sudo -u root id'));

    final long = redactAuditCommand('echo ${'a' * 400}', maxChars: 40);
    expect(long.length, 41);
    expect(long.endsWith('…'), isTrue);
  });

  test('PluginDiagnostics enforces ring buffer caps and clearFor isolation', () {
    final diag = PluginDiagnostics();
    for (var i = 0; i < PluginDiagnostics.maxExecEntries + 15; i++) {
      diag.recordExec(
        pluginId: 'serverbox.process',
        serverId: 'srv-1',
        kind: 'shell',
        command: 'cmd-$i',
        durationMs: i,
        exitCode: 0,
      );
    }
    final execs = diag.execAuditFor('serverbox.process');
    expect(execs.length, PluginDiagnostics.maxExecEntries);
    expect(execs.first.command, 'cmd-${PluginDiagnostics.maxExecEntries + 14}');

    for (var i = 0; i < PluginDiagnostics.maxCallEntries + 10; i++) {
      diag.recordCall(
        pluginId: 'serverbox.process',
        serverId: 'srv-1',
        entryPoint: 'ui.action:load',
        durationMs: i,
        hostCalls: {'shell': 1},
      );
    }
    final calls = diag.callsFor('serverbox.process');
    expect(calls.length, PluginDiagnostics.maxCallEntries);
    expect(calls.first.totalHostCalls, 1);

    diag.recordCall(
      pluginId: 'serverbox.gpu',
      serverId: 'srv-1',
      entryPoint: 'ui.card',
      durationMs: 5,
    );
    diag.clearFor('serverbox.process');
    expect(diag.execAuditFor('serverbox.process'), isEmpty);
    expect(diag.callsFor('serverbox.process'), isEmpty);
    expect(diag.callsFor('serverbox.gpu').length, 1);
  });

  test('PluginService distinguishes null (all) vs empty (none) server scope and enforces it', () async {
    await openTestDb();
    addTearDown(closeTestDb);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final svc = PluginService();
    addTearDown(svc.dispose);

    expect(svc.allowedServersFor('serverbox.gpu'), isNull);
    expect(svc.isServerAllowed('serverbox.gpu', 'srv-1'), isTrue);

    // Explicit empty whitelist denies every server rather than widening to all.
    svc.setAllowedServers('serverbox.gpu', const []);
    expect(svc.allowedServersFor('serverbox.gpu'), isEmpty);
    expect(svc.isServerAllowed('serverbox.gpu', 'srv-1'), isFalse);

    await expectLater(
      svc.invoke(
        container: container,
        pluginId: 'serverbox.gpu',
        kind: ffi.PluginExportKind.ui,
        method: 'card',
        serverId: 'srv-1',
      ),
      throwsA(isA<ffi.PluginBridgeError_PermissionDenied>()),
    );
    final job = svc.startJob(
      container: container,
      pluginId: 'serverbox.gpu',
      method: 'scan',
      serverId: 'srv-1',
    );
    addTearDown(job.cancel.dispose);
    await expectLater(
      job.result,
      throwsA(isA<ffi.PluginBridgeError_PermissionDenied>()),
    );

    final storeReply = await svc.handleHostCall(
      container: container,
      pluginId: 'serverbox.gpu',
      serverId: 'srv-1',
      call: const ffi.PluginHostCall.storeGet(bucket: 'b', key: 'k'),
    );
    expect(storeReply, isA<ffi.PluginHostReply_PermissionDenied>());

    final httpReply = await svc.handleHostCall(
      container: container,
      pluginId: 'serverbox.gpu',
      serverId: 'srv-1',
      call: const ffi.PluginHostCall.httpFetch(
        method: 'GET',
        url: 'https://example.com',
        headers: [],
        timeoutSecs: 5,
      ),
    );
    expect(httpReply, isA<ffi.PluginHostReply_PermissionDenied>());

    final logReply = await svc.handleHostCall(
      container: container,
      pluginId: 'serverbox.gpu',
      serverId: 'srv-1',
      call: const ffi.PluginHostCall.log(
        level: ffi.PluginLogLevel.info,
        message: 'allowed',
      ),
    );
    expect(logReply, isA<ffi.PluginHostReply_Unit>());

    svc.setAllowedServers('serverbox.gpu', const ['srv-1']);
    expect(svc.isServerAllowed('serverbox.gpu', 'srv-1'), isTrue);
    expect(svc.isServerAllowed('serverbox.gpu', 'srv-2'), isFalse);

    svc.setAllowedServers('serverbox.gpu', null);
    expect(svc.allowedServersFor('serverbox.gpu'), isNull);
    expect(svc.isServerAllowed('serverbox.gpu', 'srv-2'), isTrue);
    expect(svc.diagnostics.callsFor('serverbox.gpu').length, 2);
    expect(
      svc.diagnostics.callsFor('serverbox.gpu').every((c) => c.errorKind != null),
      isTrue,
    );
  });
}
