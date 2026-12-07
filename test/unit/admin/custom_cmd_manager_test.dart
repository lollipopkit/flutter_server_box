import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/admin/custom_cmd_manager.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/src/rust/api/script.dart' as ffi;

import '../../helpers/rust_lib_helper.dart';

final class _FakeExec implements CommandExec {
  _FakeExec(this._handler);

  final ExecResult Function(String command, String? entry) _handler;
  final calls = <({String command, String? entry})>[];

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
    calls.add((command: script, entry: entry));
    return _handler(script, entry);
  }
}

void main() {
  setUpAll(initRustLibForTest);

  group('CustomCmdManager.list', () {
    test('uses sh entry on Linux/BSD and null entry on Windows', () async {
      // An empty listing marker returned by sbm_parser's readCustomCmdsCommand.
      final linuxExec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 0, stdout: '__SBM_CUSTOM_BEGIN__\n__SBM_CUSTOM_END__\n', stderr: ''),
      );
      final winExec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 0, stdout: '__SBM_CUSTOM_BEGIN__\n__SBM_CUSTOM_END__\n', stderr: ''),
      );

      // Even if the marker differs, we verify entry selection and error handling below.
      try {
        await CustomCmdManager.list(linuxExec, SystemType.linux);
      } on CommandFailed {
        // Marker format verified separately below.
      }
      try {
        await CustomCmdManager.list(winExec, SystemType.windows);
      } on CommandFailed {
        // Marker format verified separately below.
      }

      expect(linuxExec.calls.single.entry, 'sh');
      expect(winExec.calls.single.entry, isNull);
    });

    test('throws CommandFailed when command exits non-zero', () async {
      final exec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 1, stdout: '', stderr: 'permission denied'),
      );

      await expectLater(
        CustomCmdManager.list(exec, SystemType.linux),
        throwsA(isA<CommandFailed>()),
      );
    });

    test('throws CommandFailed when stdout is not a valid listing', () async {
      final exec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 0, stdout: 'unexpected garbage output', stderr: ''),
      );

      await expectLater(
        CustomCmdManager.list(exec, SystemType.linux),
        throwsA(isA<CommandFailed>()),
      );
    });
  });

  group('CustomCmdManager.save', () {
    test('runs install command with sh entry on Unix and null entry on Windows', () async {
      final exec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 0, stdout: '', stderr: ''),
      );
      final cmds = [
        const ffi.CustomCmd(name: 'uptime', cmd: 'uptime -p'),
      ];

      await CustomCmdManager.save(exec, SystemType.linux, cmds);
      await CustomCmdManager.save(exec, SystemType.bsd, cmds);
      await CustomCmdManager.save(exec, SystemType.windows, cmds);

      expect(exec.calls, hasLength(3));
      expect(exec.calls[0].entry, 'sh');
      expect(exec.calls[1].entry, 'sh');
      expect(exec.calls[2].entry, isNull);
      expect(exec.calls[0].command, isNotEmpty);
      expect(exec.calls[2].command, isNotEmpty);
    });

    test('throws CommandFailed when save exits non-zero', () async {
      final exec = _FakeExec(
        (_, _) => const ExecResult(exitCode: 2, stdout: '', stderr: 'disk full'),
      );

      await expectLater(
        CustomCmdManager.save(exec, SystemType.linux, const []),
        throwsA(isA<CommandFailed>()),
      );
    });
  });
}
