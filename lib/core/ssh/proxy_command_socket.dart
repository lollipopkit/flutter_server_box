import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:meta/meta.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/half_close.dart';
import 'package:server_box/core/ssh/iul_proxy_socket.dart';
import 'package:server_box/data/model/app/error.dart';

/// An [SSHSocket] over a ProxyCommand's standard streams.
///
/// Where the command runs is the platform's answer to "a shell": the host's
/// own on a desktop, and the Linux guest on a phone, where the host has none a
/// user's tools are in. Android's guest is a process under proot and goes
/// through this class like the desktop; iOS has no processes to start, and
/// [IulProxySocket] runs the command in its interpreter instead.
class ProxyCommandSocket implements HalfClosableSshSocket {
  ProxyCommandSocket._({
    required this._process,
    required this._processGroupId,
    required this._stdoutController,
    required this._sink,
    this._release,
  }) {
    unawaited(
      _stdoutController.done.whenComplete(_completeDone).catchError((_) {}),
    );
    _stdoutController
      ..onListen = () {
        if (_ending || _stdoutController.isClosed) {
          unawaited(_stdoutController.close());
          _completeDone();
          return;
        }
        _stdoutSub = _process.stdout.listen(
          (data) {
            if (_ending || _stdoutController.isClosed) return;
            _stdoutController.add(
              data is Uint8List ? data : Uint8List.fromList(data),
            );
          },
          onError: (Object error, StackTrace stackTrace) {
            if (_stdoutController.isClosed) return;
            _stdoutController.addError(error, stackTrace);
          },
          onDone: () {
            if (!_stdoutController.isClosed) {
              unawaited(_stdoutController.close());
            }
          },
        );
        // Active stdout reading keeps the stream alive; stop any pre-listen
        // stderr-triggered poll until stdout finishes or is cancelled.
        _pauseProcessExitWatch();
      }
      ..onPause = (() => _stdoutSub?.pause())
      ..onResume = (() => _stdoutSub?.resume())
      ..onCancel = (() {
        final sub = _stdoutSub;
        _stdoutSub = null;
        if (!_stdoutController.isClosed) {
          unawaited(_stdoutController.close());
        }
        _completeDone();
        return sub?.cancel();
      });

    _stderrSub = _process.stderr.listen(
      (data) {
        const maxLoggedBytes = 4096;
        final capped = data.length <= maxLoggedBytes
            ? data
            : data.sublist(0, maxLoggedBytes);
        final message = utf8.decode(capped, allowMalformed: true).trimRight();
        if (message.isEmpty) return;
        final suffix = data.length > maxLoggedBytes ? ' [truncated]' : '';
        Loggers.app.warning('ProxyCommand stderr: $message$suffix');
      },
      onError: (Object error, StackTrace stackTrace) {
        Loggers.app.warning(
          'ProxyCommand stderr stream error',
          error,
          stackTrace,
        );
      },
      onDone: () {
        // Avoid polling while stdout is actively streamed (many ProxyCommands
        // redirect or close stderr up front). Only watch here when nobody ever
        // listened to stdout or stdout is already closed.
        if (!_ending && (_stdoutSub == null || _stdoutController.isClosed)) {
          _watchProcessExit();
        }
      },
    );

    // The guest stays "in use" — and so cannot be deleted — for exactly as
    // long as the proxy runs.
    // Stdout closing or cancelling completes `done` for `SSHSocket`, but does
    // not prove the detached process (or its group) has exited; wait until the
    // process actually terminates before freeing the guest, while `close` and
    // `destroy` free it once `ProcessTree.terminate` finishes.
    unawaited(
      _doneCompleter.future.whenComplete(() {
        if (!_ending) _watchProcessExit();
      }).catchError((_) {}),
    );
  }

  final Process _process;
  final int? _processGroupId;
  final StreamController<Uint8List> _stdoutController;
  final IOSink _sink;
  final Completer<void> _doneCompleter = Completer<void>();
  late final StreamSubscription<List<int>> _stderrSub;
  final void Function()? _release;
  StreamSubscription<List<int>>? _stdoutSub;
  Future<void>? _terminateFuture;
  var _released = false;
  var _ending = false;
  var _exitWatching = false;
  var _exitWatchToken = 0;

  static int? _cachedSelfUnixPgid;

  static Future<int?> _selfUnixPgid() async {
    if (_cachedSelfUnixPgid case final cached?) return cached;
    int? resolved;
    if (Platform.isLinux || Platform.isAndroid) {
      resolved = _readProcStat('/proc/self/stat')?.pgrp;
    } else {
      try {
        final result = await Process.run('ps', [
          '-o',
          'pgid=',
          '-p',
          '$pid',
        ]).timeout(const Duration(seconds: 2));
        if (result.exitCode == 0) {
          resolved = int.tryParse('${result.stdout}'.trim());
        }
      } catch (_) {}
    }
    if (resolved != null) _cachedSelfUnixPgid = resolved;
    return resolved;
  }

  /// Parses `/proc/<pid>/stat` for `(state, pgrp)`.
  ///
  /// The executable name in parentheses may contain spaces or `)`, so fields
  /// are split after the last `)`.
  static ({String state, int pgrp})? _readProcStat(String path) {
    try {
      final text = File(path).readAsStringSync();
      final close = text.lastIndexOf(')');
      if (close == -1 || close + 2 >= text.length) return null;
      final fields = text.substring(close + 2).trimLeft().split(RegExp(r'\s+'));
      if (fields.length < 3) return null;
      final pgrp = int.tryParse(fields[2]);
      if (pgrp == null) return null;
      return (state: fields[0], pgrp: pgrp);
    } catch (_) {
      return null;
    }
  }

  /// Resolves the isolated process group ID of a `detachedWithStdio` child.
  ///
  /// On macOS, `posix_spawn(POSIX_SPAWN_SETSID)` leaves `pgid == process.pid`.
  /// On Linux and Android, Dart double-forks after `setsid()`, so the returned
  /// child's PGID is the intermediate leader's PID (`pgid != process.pid`),
  /// which `ProcessTree.groupId` rejects. Accepting any `pgid > 1` distinct
  /// from this app's own PGID covers both while still never targeting the app.
  static Future<int?> _resolveDetachedGroupId(Process process) async {
    if (Platform.isWindows) return null;
    if (Platform.isLinux || Platform.isAndroid) {
      final childPgid = _readProcStat('/proc/${process.pid}/stat')?.pgrp;
      final selfPgid = await _selfUnixPgid();
      if (childPgid != null &&
          childPgid > 1 &&
          selfPgid != null &&
          childPgid != selfPgid) {
        return childPgid;
      }
      return null;
    }
    try {
      final result = await Process.run('ps', [
        '-o',
        'pgid=',
        '-p',
        '${process.pid}',
      ]).timeout(const Duration(seconds: 1));
      if (result.exitCode != 0) return null;
      final childPgid = int.tryParse('${result.stdout}'.trim());
      final selfPgid = await _selfUnixPgid();
      if (childPgid != null &&
          childPgid > 1 &&
          selfPgid != null &&
          childPgid != selfPgid) {
        return childPgid;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void _completeDone() {
    if (!_doneCompleter.isCompleted) _doneCompleter.complete();
  }

  void _closeStreams() {
    final stdoutSub = _stdoutSub;
    _stdoutSub = null;
    if (stdoutSub != null) {
      unawaited(stdoutSub.cancel().catchError((Object _) {}));
    }
    unawaited(_stderrSub.cancel().catchError((Object _) {}));
    if (!_stdoutController.isClosed) {
      unawaited(_stdoutController.close().catchError((Object _) {}));
    }
    // Single-subscription StreamController.done stays pending if nobody ever
    // listened, so complete `done` explicitly on teardown.
    _completeDone();
  }

  void _releaseOnce() {
    if (_released) return;
    _released = true;
    _release?.call();
  }

  Future<void> _ensureTerminated() {
    return _terminateFuture ??= ProcessTree.terminate(_process, _processGroupId);
  }

  void _watchProcessExit() {
    if (_exitWatching || _ending || _released || _release == null) return;
    _exitWatching = true;
    final token = ++_exitWatchToken;
    unawaited(_pollProcessExit(token));
  }

  void _pauseProcessExitWatch() {
    if (!_exitWatching) return;
    _exitWatching = false;
    _exitWatchToken++;
  }

  Future<void> _pollProcessExit(int token) async {
    var poll = 0;
    while (_exitWatchToken == token && !_ending && !_released) {
      if (!await _isProcessAlive()) {
        if (_exitWatchToken == token && !_ending) _releaseOnce();
        return;
      }
      final delay = poll < 10
          ? const Duration(milliseconds: 50)
          : poll < 25
          ? const Duration(milliseconds: 200)
          : const Duration(seconds: 1);
      poll++;
      await Future<void>.delayed(delay);
    }
  }

  Future<bool> _isProcessAlive() async {
    if (Platform.isLinux || Platform.isAndroid) {
      final pgid = _processGroupId;
      if (pgid != null) {
        try {
          await for (final entry in Directory('/proc').list(followLinks: false)) {
            final name = entry.path.split('/').last;
            if (int.tryParse(name) == null) continue;
            final stat = _readProcStat('/proc/$name/stat');
            if (stat != null &&
                stat.pgrp == pgid &&
                !stat.state.startsWith('Z')) {
              return true;
            }
          }
          return false;
        } catch (_) {
          // Fall back to `ps` if `/proc` listing is restricted.
        }
      } else {
        final stat = _readProcStat('/proc/${_process.pid}/stat');
        return stat != null && !stat.state.startsWith('Z');
      }
    }
    if (!Platform.isWindows) {
      return _isUnixProcessAliveViaPs();
    }
    try {
      final result = await Process.run('tasklist', [
        '/FI',
        'PID eq ${_process.pid}',
        '/FO',
        'CSV',
        '/NH',
      ]).timeout(const Duration(seconds: 2));
      if (result.exitCode != 0) return true;
      final expectedPid = '${_process.pid}';
      for (final line in '${result.stdout}'.split('\n')) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('"')) continue;
        final cols = trimmed.split('","');
        if (cols.length >= 2 && cols[1].replaceAll('"', '') == expectedPid) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return true;
    }
  }

  /// Inspects Unix process states via `ps`, ignoring zombies (`Z*`) because
  /// Dart does not reap `detachedWithStdio` children on macOS.
  Future<bool> _isUnixProcessAliveViaPs() async {
    try {
      final pgid = _processGroupId;
      if (pgid != null) {
        final result = await Process.run('ps', [
          '-eo',
          'pgid=,stat=',
        ]).timeout(const Duration(seconds: 2));
        if (result.exitCode != 0) return true;
        for (final line in '${result.stdout}'.split('\n')) {
          final fields = line.trim().split(RegExp(r'\s+'));
          if (fields.length < 2) continue;
          if (int.tryParse(fields[0]) == pgid && !fields[1].startsWith('Z')) {
            return true;
          }
        }
        return false;
      }
      final result = await Process.run('ps', [
        '-o',
        'stat=',
        '-p',
        '${_process.pid}',
      ]).timeout(const Duration(seconds: 2));
      if (result.exitCode != 0) {
        // `ps -p <pid>` exits non-zero with empty stderr when the PID is gone;
        // non-empty stderr indicates an invocation error, so stay conservative.
        return '${result.stderr}'.trim().isNotEmpty;
      }
      final stat = '${result.stdout}'.trim();
      return stat.isNotEmpty && !stat.startsWith('Z');
    } catch (_) {
      return true;
    }
  }

  static Future<SSHSocket> connect({
    required String command,
    required String host,
    required int port,
    required String user,
    required String originalHost,
    required String jump,
    Duration? timeout,
    @visibleForTesting void Function()? onRelease,
  }) async {
    if (command.length > 4096) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'ProxyCommand too long (${command.length} chars, max 4096)',
      );
    }

    final resolvedCommand = resolveCommand(
      command: command,
      host: host,
      port: port,
      user: user,
      originalHost: originalHost,
      jump: jump,
    );
    if (isIOS) {
      return IulProxySocket.connect(
        command: resolvedCommand,
        timeout: timeout,
      );
    }

    // Android: in the selected Linux system, under proot. The host has a
    // shell, but none of the tools a ProxyCommand names — `nc`, `socat`,
    // `ssh`, `cloudflared` are installed in the guest, not on Android.
    final guest = isAndroid
        ? await AndroidRootfs.enter(command: resolvedCommand)
        : null;
    if (isAndroid && guest == null) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: l10n.proxyCommandNeedsLinux,
      );
    }
    final shellCommand = guest == null
        ? _buildShellCommand(resolvedCommand)
        : (executable: guest.executable, arguments: guest.arguments);

    // Not `$user@$host:$port`. This line said which account on which machine,
    // and it is an `info` — so it landed in the log of every run that used a
    // ProxyCommand, including the ones pasted into bug reports. The port is
    // kept because it is the part that explains a failure and names nothing.
    Loggers.app.info(
      'Starting ProxyCommand for ${Redact.host(host)}:$port',
    );

    final void Function()? release = (guest == null && onRelease == null)
        ? null
        : () {
            guest?.release();
            onRelease?.call();
          };

    final processFuture = Process.start(
      shellCommand.executable,
      shellCommand.arguments,
      // The guest's own PATH and home: Android's names directories that do
      // not exist inside it, and the command would find none of its tools.
      environment: guest == null ? null : AndroidRootfs.environment,
      // This creates a separate Unix session. The returned PID is the final
      // fork rather than the session leader, so its actual PGID is queried
      // below. Windows cleanup uses taskkill /T.
      mode: ProcessStartMode.detachedWithStdio,
    );
    late final Process process;
    try {
      process = timeout == null
          ? await processFuture
          : await processFuture.timeout(timeout);
    } on TimeoutException catch (e) {
      // Timing out this Future does not cancel process creation. Kill a child
      // that appears later instead of leaving a detached proxy behind — and
      // only then free the guest it was running in.
      unawaited(
        processFuture
            .then<void>((lateProcess) async {
              final groupId = await _resolveDetachedGroupId(lateProcess);
              await ProcessTree.terminate(lateProcess, groupId);
            }, onError: (_, _) {})
            .whenComplete(() => release?.call()),
      );
      throw SSHErr(
        type: SSHErrType.connect,
        message:
            'ProxyCommand process start timed out after ${timeout!.inSeconds}s.',
        cause: e,
        retryable: true,
      );
    } catch (_) {
      release?.call();
      rethrow;
    }
    final processGroupId = await _resolveDetachedGroupId(process);
    // Read only while the SSH side reads: a pause reaches the pipe, so a slow
    // consumer slows the proxy instead of buffering its output here.
    final stdoutController = StreamController<Uint8List>();

    // The SSH socket's lifecycle is the byte stream, not the helper process.
    // A proxy that keeps its process alive after closing the transport would
    // otherwise leave SSHSocket.done pending forever, while a shell that
    // exits non-zero after forwarding ended would incorrectly report a
    // transport failure.
    return ProxyCommandSocket._(
      process: process,
      processGroupId: processGroupId,
      stdoutController: stdoutController,
      sink: process.stdin,
      release: release,
    );
  }

  /// Everything a hostname, an IPv4 or IPv6 literal, or a POSIX user name is
  /// made of, and nothing a shell reads as syntax. `%` is absent on purpose:
  /// a value carrying one could introduce a placeholder of its own.
  static final _substitutable = RegExp(r'^[A-Za-z0-9._,@:\-\[\]]*$');

  /// Refuses a value that `/bin/sh` would not read as one word.
  ///
  /// The expansion below is textual and the result is handed to `sh -c`, so a
  /// host of `h; curl … | sh` is a local command that runs before anything has
  /// been authenticated. That the ProxyCommand itself is the user's own is not
  /// the answer: the address it expands is not necessarily — it arrives from
  /// an imported `~/.ssh/config`, a restored backup or a synced peer.
  ///
  /// Rejected rather than quoted. Quoting correctly means knowing which
  /// context the placeholder sits in — bare, inside `"…"`, inside `'…'` — and
  /// guessing that wrong is how a quoting fix becomes the next injection.
  /// Nothing that names a real host or user is refused here.
  @visibleForTesting
  static String checkSubstitutable(String what, String value) {
    if (_substitutable.hasMatch(value)) return value;
    throw SSHErr(
      type: SSHErrType.connect,
      message:
          'ProxyCommand cannot use this $what: "$value" contains characters '
          'a shell would read as syntax.',
    );
  }

  static String resolveCommand({
    required String command,
    required String host,
    required int port,
    required String user,
    required String originalHost,
    required String jump,
  }) {
    return command.replaceAllMapped(RegExp(r'%[%hnprj]'), (match) => switch (match[0]) {
      '%h' => checkSubstitutable('host', host),
      '%n' => checkSubstitutable('original host', originalHost),
      '%p' => port.toString(),
      '%r' => checkSubstitutable('user', user),
      '%j' => checkSubstitutable('jump', jump),
      _ => '%',
    });
  }

  static ({String executable, List<String> arguments}) _buildShellCommand(
    String command,
  ) {
    if (Platform.isWindows) {
      return (executable: 'cmd', arguments: ['/C', command]);
    }
    return (executable: '/bin/sh', arguments: ['-c', command]);
  }

  @override
  Stream<Uint8List> get stream => _stdoutController.stream;

  @override
  StreamSink<List<int>> get sink => _sink;

  @override
  Future<void> get done => _doneCompleter.future;

  @override
  Future<void> close() async {
    // Kill first so a child that ignores stdin EOF does not block close().
    _ending = true;
    final ended = _ensureTerminated();
    _closeStreams();
    try {
      await _sink.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await done.timeout(const Duration(seconds: 2)).catchError((_) {});
    } catch (_) {}
    // Wait for ProcessTree.terminate (SIGTERM -> grace -> SIGKILL) before
    // letting the guest go; fall back to direct SIGKILL only if it stalls.
    try {
      await ended.timeout(const Duration(seconds: 10));
    } catch (_) {
      try {
        _process.kill(ProcessSignal.sigkill);
      } catch (_) {}
      try {
        if (!Platform.isWindows && _processGroupId != null) {
          Process.killPid(-_processGroupId, ProcessSignal.sigkill);
        }
      } catch (_) {}
    }
    _releaseOnce();
  }

  /// Ends the command's stdin; its stdout keeps being read until it exits.
  @override
  Future<void> closeWrite() => _sink.close();

  @override
  Future<void> flush() => _sink.flush();

  @override
  void destroy() {
    // The guest is free once the tree is gone, not when it is asked to go.
    _ending = true;
    unawaited(_ensureTerminated().whenComplete(_releaseOnce));
    // Nothing is read or written from here: a grandchild holding the pipes
    // open must not keep them, or [done], waiting.
    _closeStreams();
    unawaited(_sink.close().then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  String toString() => 'ProxyCommandSocket(pid: ${_process.pid})';
}
