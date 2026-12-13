import 'dart:async';
import 'dart:convert';

import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/src/rust/api/exec_session.dart' show SudoEntry, sudoEntry;

abstract final class PrivilegedExec {
  static const _passwordlessProbe = 'true';

  // The shell the script is fed to, in each of the ways into root
  // (`sbm_parser::sudo`).
  static final _direct = sudoEntry(entry: SudoEntry.direct, body: 'sh');
  static final _withPassword = sudoEntry(entry: SudoEntry.sudoPassword, body: 'sh');
  static final _passwordless = sudoEntry(entry: SudoEntry.sudoNoPassword, body: 'sh');

  /// Runs [script] as root without ever offering the script itself to sudo as
  /// a possible password.
  ///
  /// A passwordless probe has to happen first. Passing [script] to `sudo sh`
  /// on the first attempt would put its first line on sudo's stdin; a machine
  /// that needs a password could consume that line before rejecting it. Once
  /// the probe succeeds, `sudo -n` is safe. When a password is supplied it is
  /// written before the script and sudo consumes exactly that first line.
  static Future<ExecResult> run(
    CommandExec exec,
    String script, {
    required bool isRoot,
    String? password,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    if (isRoot) {
      return exec.run(
        script,
        entry: _direct,
        onStdout: onStdout,
        onStderr: onStderr,
        cancel: cancel,
      );
    }
    if (password != null) {
      return exec.runWithSudo(
        script,
        password: password,
        entry: _withPassword,
        onStdout: onStdout,
        onStderr: onStderr,
        cancel: cancel,
      );
    }

    final probe = await exec.runWithSudo(
      _passwordlessProbe,
      entry: _passwordless,
      cancel: cancel,
    );
    if (!probe.succeeded) return probe;
    return exec.run(
      script,
      entry: _passwordless,
      onStdout: onStdout,
      onStderr: onStderr,
      cancel: cancel,
    );
  }

  /// Runs [script] as root after the caller has already verified either
  /// passwordless sudo (`password == null`) or [password], avoiding redundant
  /// `true` probes on the hot path.
  static Future<ExecResult> runVerified(
    CommandExec exec,
    String script, {
    required bool isRoot,
    String? password,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) {
    if (isRoot) {
      return exec.run(
        script,
        entry: _direct,
        onStdout: onStdout,
        onStderr: onStderr,
        cancel: cancel,
      );
    }
    if (password != null) {
      return exec.runWithSudo(
        script,
        password: password,
        entry: _withPassword,
        onStdout: onStdout,
        onStderr: onStderr,
        cancel: cancel,
      );
    }
    return exec.run(
      script,
      entry: _passwordless,
      onStdout: onStdout,
      onStderr: onStderr,
      cancel: cancel,
    );
  }

  /// Streams [script] as root without retaining full stdout/stderr in memory
  /// when [exec] supports [CommandByteExec], falling back to [runVerified]
  /// otherwise. Returns the exit code (or null when killed/cancelled).
  static Future<int?> streamVerified(
    CommandExec exec,
    String script, {
    required bool isRoot,
    String? password,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    if (exec is CommandByteExec) {
      final entry = isRoot
          ? _direct
          : (password != null ? _withPassword : _passwordless);
      final stdinPayload = (!isRoot && password != null)
          ? '$password\n$script\n'
          : '$script\n';
      return streamSession(
        exec,
        entry,
        stdin: stdinPayload,
        onStdout: onStdout,
        onStderr: onStderr,
        cancel: cancel,
      );
    }
    final res = await runVerified(
      exec,
      script,
      isRoot: isRoot,
      password: password,
      onStdout: onStdout,
      onStderr: onStderr,
      cancel: cancel,
    );
    return res.exitCode;
  }

  /// Runs [command] over a streaming [CommandByteExec] session without
  /// buffering full stdout/stderr in memory.
  static Future<int?> streamSession(
    CommandByteExec exec,
    String command, {
    String? stdin,
    OnExecOutput? onStdout,
    OnExecOutput? onStderr,
    Future<void>? cancel,
  }) async {
    final session = await exec.start(command);
    var finished = false;
    unawaited(
      cancel?.then((_) {
        if (!finished) session.kill();
      }),
    );
    final outSub = session.stdout.listen(
      (chunk) => onStdout?.call(chunk),
      onError: (_) {},
    );
    final errSub = session.stderr.listen(
      (chunk) => onStderr?.call(chunk),
      onError: (_) {},
    );
    try {
      if (stdin != null && stdin.isNotEmpty) {
        await session.write(utf8.encode(stdin));
      }
      await session.closeStdin();
      final exitCode = await session.done;
      await Future.wait([
        outSub.asFuture<void>().catchError((_) {}),
        errSub.asFuture<void>().catchError((_) {}),
      ]);
      return exitCode;
    } finally {
      finished = true;
      await outSub.cancel();
      await errSub.cancel();
    }
  }
}
