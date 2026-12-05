part of 'global_agent_tools.dart';

const _maxGlobalAgentShellOutputCharacters = 32000;
const _shellOutputTruncationMarker = '\n\n[... output truncated ...]\n\n';

@visibleForTesting
({String stdout, String stderr, bool truncated}) limitGlobalAgentShellOutput(
  String stdout,
  String stderr, {
  bool stdoutAlreadyTruncated = false,
  bool stderrAlreadyTruncated = false,
  int maxCharacters = _maxGlobalAgentShellOutputCharacters,
}) {
  if (maxCharacters <= 0) {
    return (
      stdout: '',
      stderr: '',
      truncated:
          stdout.isNotEmpty ||
          stderr.isNotEmpty ||
          stdoutAlreadyTruncated ||
          stderrAlreadyTruncated,
    );
  }

  final total = stdout.length + stderr.length;
  final truncated =
      stdoutAlreadyTruncated || stderrAlreadyTruncated || total > maxCharacters;
  if (!truncated) {
    return (stdout: stdout, stderr: stderr, truncated: false);
  }

  String limit(String value, int budget, {required bool force}) {
    if (!force && value.length <= budget) return value;
    if (budget <= 0) return '';
    if (budget <= _shellOutputTruncationMarker.length) {
      return _shellOutputTruncationMarker.substring(0, budget);
    }

    final visibleBudget = budget - _shellOutputTruncationMarker.length;
    final desiredHeadLength = visibleBudget ~/ 2;
    final headLength = desiredHeadLength < value.length
        ? desiredHeadLength
        : value.length;
    final availableTailLength = value.length - headLength;
    final desiredTailLength = visibleBudget - desiredHeadLength;
    final tailLength = desiredTailLength < availableTailLength
        ? desiredTailLength
        : availableTailLength;
    return '${value.substring(0, headLength)}'
        '$_shellOutputTruncationMarker'
        '${value.substring(value.length - tailLength)}';
  }

  final stdoutBudget = stderr.isEmpty
      ? maxCharacters
      : maxCharacters * 11 ~/ 16;
  final stderrBudget = stderr.isEmpty ? 0 : maxCharacters - stdoutBudget;
  return (
    stdout: limit(
      stdout,
      stdoutBudget,
      force: stdoutAlreadyTruncated || stdout.length > stdoutBudget,
    ),
    stderr: limit(
      stderr,
      stderrBudget,
      force: stderrAlreadyTruncated || stderr.length > stderrBudget,
    ),
    truncated: true,
  );
}

final class _BoundedTextAccumulator {
  _BoundedTextAccumulator(this.maxCharacters)
    : assert(maxCharacters > 0),
      _headLimit = maxCharacters ~/ 2,
      _tailLimit = maxCharacters - (maxCharacters ~/ 2);

  final int maxCharacters;
  final int _headLimit;
  final int _tailLimit;
  final StringBuffer _head = StringBuffer();
  final ListQueue<String> _tail = ListQueue<String>();
  int _tailLength = 0;
  int _totalCharacters = 0;

  bool get truncated => _totalCharacters > maxCharacters;

  String get text => '${_head.toString()}${_tail.join()}';

  void add(String chunk) {
    if (chunk.isEmpty) return;
    _totalCharacters += chunk.length;

    var offset = 0;
    final remainingHead = _headLimit - _head.length;
    if (remainingHead > 0) {
      final take = remainingHead < chunk.length ? remainingHead : chunk.length;
      _head.write(chunk.substring(0, take));
      offset = take;
    }
    if (offset < chunk.length) {
      _appendTail(chunk.substring(offset));
    }
  }

  void _appendTail(String value) {
    if (_tailLimit == 0 || value.isEmpty) return;
    if (value.length >= _tailLimit) {
      _tail
        ..clear()
        ..add(value.substring(value.length - _tailLimit));
      _tailLength = _tailLimit;
      return;
    }

    _tail.addLast(value);
    _tailLength += value.length;
    while (_tailLength > _tailLimit) {
      final overflow = _tailLength - _tailLimit;
      final first = _tail.removeFirst();
      if (first.length <= overflow) {
        _tailLength -= first.length;
        continue;
      }
      _tail.addFirst(first.substring(overflow));
      _tailLength -= overflow;
    }
  }
}

extension GlobalAgentShellTools on GlobalAgentToolService {
  Future<AgentToolExecutionResult> runShell(
    AgentCommand proposal, {
    Future<void>? cancel,
  }) async {
    final watch = Stopwatch()..start();
    try {
      // Register the stop listener before connecting so a stop given while
      // `_shellFor` opens the session prevents `exec.run` from ever starting.
      final stopSignal = Completer<void>();
      var timedOut = false;
      var cancelled = false;
      final command = proposal.argumentString('command');
      if (command == null) throw const LlmException('command is required');
      void stop() {
        if (stopSignal.isCompleted) return;
        cancelled = true;
        stopSignal.complete();
      }

      // A cancel signal that fails still means stop.
      cancel?.then((_) => stop(), onError: (Object _) => stop()).ignore();

      final handle = await _shellFor(proposal);
      final exec = handle.exec;
      final serverId = handle.serverId;

      if (cancelled) {
        return AgentToolExecutionResult(
          toolName: proposal.toolName,
          serverId: serverId,
          summary: 'Command cancelled.',
          succeeded: false,
          duration: watch.elapsed,
          cancelled: true,
          data: {
            'command': command,
            'exit_code': null,
            'stdout': '',
            'stderr': '',
            'timed_out': false,
          },
        );
      }

      final stdoutCapture = _BoundedTextAccumulator(
        GlobalAgentToolService._maxShellOutputCharacters,
      );
      final stderrCapture = _BoundedTextAccumulator(
        GlobalAgentToolService._maxShellOutputCharacters,
      );

      final timer = Timer(GlobalAgentToolService._operationTimeout, () {
        if (stopSignal.isCompleted) return;
        timedOut = true;
        cancelled = true;
        stopSignal.complete();
      });
      final ExecResult result;
      try {
        _requireCurrent(handle);
        result = await exec.run(
          command,
          onStdout: stdoutCapture.add,
          onStderr: stderrCapture.add,
          cancel: stopSignal.future,
        );
      } finally {
        timer.cancel();
      }
      // Told to the user before the staleness check: a stop ends the reply
      // before this result exists, and rejecting a stale config must not hide
      // that the command may still be running on the server.
      if (result.mayStillRun) Toast.show(l10n.agentCommandMayStillRun);
      _requireCurrent(handle);

      final limited = limitGlobalAgentShellOutput(
        stdoutCapture.text,
        stderrCapture.text,
        // `outputIncomplete` is the drain having been given up on, which is
        // the same thing to a reader as having been cut short.
        stdoutAlreadyTruncated:
            stdoutCapture.truncated || result.outputIncomplete,
        stderrAlreadyTruncated:
            stderrCapture.truncated || result.outputIncomplete,
        maxCharacters: GlobalAgentToolService._maxShellOutputCharacters,
      );
      return AgentToolExecutionResult(
        toolName: proposal.toolName,
        serverId: serverId,
        summary: switch ((timedOut, cancelled)) {
          _ when result.mayStillRun =>
            '${timedOut ? 'Command timed out' : 'Command cancelled'}, and it '
                'may still be running on the server: check before running it '
                'again.',
          (true, _) => 'Command timed out.',
          (_, true) => 'Command cancelled.',
          _ => 'Command exited with code ${result.exitCode ?? -1}.',
        },
        succeeded: !cancelled && (result.exitCode ?? -1) == 0,
        duration: watch.elapsed,
        cancelled: cancelled,
        truncated: limited.truncated,
        data: {
          'command': command,
          'exit_code': result.exitCode,
          'stdout': limited.stdout,
          'stderr': limited.stderr,
          'timed_out': timedOut,
          if (result.mayStillRun) 'may_still_run': true,
        },
      );
    } finally {
      watch.stop();
    }
  }
}
