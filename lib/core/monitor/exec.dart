import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/server/monitor/monitor_exec_output.dart';
import 'package:server_box/data/model/server/server_exec.dart';

/// [CommandExec] over a `monitor` agent's HTTP API.
///
/// One request per command, on the same authenticated session the status poll
/// uses. There is no second channel to open because there is no connection to
/// multiplex — which is the whole reason this exists: a server reached only
/// over its agent has no `SSHClient` to hand the process list, services or the
/// container pages, and before this it could show a status page and nothing
/// else.
///
/// The agent runs the command as the account it runs as, and a panel login is
/// the only thing authorising it. It refuses over a plaintext link without
/// its `allow_insecure` and re-checks per request, so this is never the thing
/// granting access — it only asks.
/// Cancelling stops the *waiting*, not the command. One request carries the
/// whole run, so there is no channel to signal down; the agent goes on to its
/// own timeout and kills it there. A cancelled call therefore returns nothing
/// rather than a partial result — nothing had arrived yet.
class MonitorExec implements CommandExec {
  const MonitorExec(this.client, {this.onError});

  final MonitorHttpClient client;
  final void Function(Object error)? onError;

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
    // The same shape [SshExec] gives it: with no [entry] the script is the
    // command and stdin is left to be stdin, so a sudo password never has to
    // be written into the command the agent records.
    final request = client.exec(
      entry ?? script,
      stdin: entry == null ? stdin : '${stdin ?? ''}$script\n',
      env: env,
    );

    // Reported once, whether or not the caller still waits: a transport
    // failure after a cancel still retires the connection it happened on.
    var reported = false;
    void report(Object e) {
      if (reported) return;
      reported = true;
      onError?.call(e);
    }

    unawaited(request.then((_) {}, onError: (Object e) => report(e)));

    final MonitorExecOutput? out;
    try {
      if (cancel == null) {
        out = await request;
      } else {
        out = await Future.any([request, cancel.then((_) => null)]);
        if (out == null) {
          return const ExecResult(exitCode: null, stdout: '', stderr: '', mayStillRun: true);
        }
      }
    } catch (e) {
      report(e);
      rethrow;
    }

    if (out.truncated) {
      Loggers.app.warning(
        'Monitor exec output was truncated by the Monitor at '
        '${out.stdout.length + out.stderr.length} bytes; what the caller '
        'parses is a prefix of: ${script.split('\n').first}',
      );
    }

    // A request carries no stream, so the callbacks fire once with everything.
    // Callers use them to watch for a line rather than to render progress —
    // `runWithSudo` looks for a rejected password — and that still works.
    final stderr = out.timedOut
        // Said in stderr because that is where the caller is already looking
        // for why a command produced nothing; the agent kills the process and
        // returns nothing else, so there is nothing here to pollute.
        ? libL10n.timeout
        : out.stderr;
    if (out.stdout.isNotEmpty) onStdout?.call(out.stdout);
    if (stderr.isNotEmpty) onStderr?.call(stderr);

    return MonitorExecResult(
      exitCode: out.exitCode,
      stdout: out.stdout,
      stderr: stderr,
      outputIncomplete: out.truncated,
      timedOut: out.timedOut,
    );
  }
}

/// What a monitor's `/exec` answered: an [ExecResult] that also says whether
/// the monitor stopped the command at its own timeout.
///
/// Its output cap is [ExecResult.outputIncomplete]: what arrived is here, and
/// there was more.
final class MonitorExecResult extends ExecResult {
  const MonitorExecResult({
    required super.exitCode,
    required super.stdout,
    required super.stderr,
    super.outputIncomplete,
    required this.timedOut,
  });

  final bool timedOut;
}
