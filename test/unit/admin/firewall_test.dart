import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/admin/firewall.dart';
import 'package:server_box/data/model/server/firewall/firewall.dart';
import 'package:server_box/data/model/server/server_exec.dart';

import '../../helpers/rust_lib_helper.dart';

final class _FakeExec implements CommandExec {
  _FakeExec(this.result);

  final ExecResult result;
  String? lastScript;
  String? lastEntry;

  @override
  Future<ExecResult> run(
    String script, {
    String? entry,
    Map<String, String>? env,
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    lastScript = script;
    lastEntry = entry;
    return result;
  }
}

void main() {
  setUpAll(initRustLibForTest);

  group('FirewallProbe.run', () {
    test('executes firewallProbeScript with sh entry and parses stdout', () async {
      const probeStdout = 'uid=0\nufw=active\nfirewalld=inactive\n';
      final exec = _FakeExec(
        const ExecResult(exitCode: 0, stdout: probeStdout, stderr: ''),
      );

      final result = await FirewallProbe.run(exec);

      expect(exec.lastScript, firewallProbeScript());
      expect(exec.lastEntry, 'sh');
      expect(result, firewallParseProbe(output: probeStdout));
    });

    test('parses empty probe stdout as no firewalls installed', () async {
      final exec = _FakeExec(
        const ExecResult(exitCode: 0, stdout: '', stderr: ''),
      );

      final result = await FirewallProbe.run(exec);

      expect(result.ufw, isNull);
      expect(result.firewalld, isNull);
      expect(result.root, isFalse);
      expect(result.installed, isEmpty);
    });

    test('throws CommandFailed when command exits non-zero', () async {
      const failedResult = ExecResult(
        exitCode: 127,
        stdout: '',
        stderr: 'sh: not found',
      );
      final exec = _FakeExec(failedResult);

      await expectLater(
        () => FirewallProbe.run(exec),
        throwsA(
          isA<CommandFailed>()
              .having((e) => e.what, 'what', 'firewall probe')
              .having((e) => e.result, 'result', failedResult),
        ),
      );
    });
  });
}
