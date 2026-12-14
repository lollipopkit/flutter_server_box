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
    required this._stderrSub,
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

    // The guest stays "in use" — and so cannot be deleted — for exactly as
    // long as the proxy runs.
    // A command that ends by itself frees its guest; one being ended here is
    // freed once its tree is gone (close, destroy).
    unawaited(
      _doneCompleter.future.whenComplete(() {
        if (!_ending) _releaseOnce();
      }).catchError((_) {}),
    );
  }

  final Process _process;
  final int? _processGroupId;
  final StreamController<Uint8List> _stdoutController;
  final IOSink _sink;
  final Completer<void> _doneCompleter = Completer<void>();
  final StreamSubscription<List<int>> _stderrSub;
  final void Function()? _release;
  StreamSubscription<List<int>>? _stdoutSub;
  var _released = false;
  var _ending = false;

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

  static Future<SSHSocket> connect({
    required String command,
    required String host,
    required int port,
    required String user,
    required String originalHost,
    required String jump,
    Duration? timeout,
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
              final groupId = await ProcessTree.groupId(lateProcess);
              await ProcessTree.terminate(lateProcess, groupId);
            }, onError: (_, _) {})
            .whenComplete(() => guest?.release()),
      );
      throw SSHErr(
        type: SSHErrType.connect,
        message:
            'ProxyCommand process start timed out after ${timeout!.inSeconds}s.',
        cause: e,
        retryable: true,
      );
    } catch (_) {
      guest?.release();
      rethrow;
    }
    final processGroupId = await ProcessTree.groupId(process);
    // Read only while the SSH side reads: a pause reaches the pipe, so a slow
    // consumer slows the proxy instead of buffering its output here.
    final stdoutController = StreamController<Uint8List>();
    final stderrSub = process.stderr.listen(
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
    );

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
      stderrSub: stderrSub,
      release: guest?.release,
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
    final ended = ProcessTree.terminate(_process, _processGroupId);
    _closeStreams();
    try {
      await _sink.close().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await done.timeout(const Duration(seconds: 2)).catchError((_) {});
    } catch (_) {}
    // Ensure the process is gone even if the above timed out.
    try {
      _process.kill(ProcessSignal.sigkill);
    } catch (_) {}
    try {
      if (!Platform.isWindows && _processGroupId != null) {
        Process.killPid(-_processGroupId, ProcessSignal.sigkill);
      }
    } catch (_) {}
    // The tree walk, too, before the guest it runs in is let go.
    try {
      await ended.timeout(const Duration(seconds: 10));
    } catch (_) {}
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
    unawaited(ProcessTree.terminate(_process, _processGroupId).whenComplete(_releaseOnce));
    // Nothing is read or written from here: a grandchild holding the pipes
    // open must not keep them, or [done], waiting.
    _closeStreams();
    unawaited(_sink.close().then<void>((_) {}, onError: (Object _) {}));
  }

  @override
  String toString() => 'ProxyCommandSocket(pid: ${_process.pid})';
}
