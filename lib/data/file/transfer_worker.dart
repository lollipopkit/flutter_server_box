import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/native_crypto.dart';
import 'package:server_box/core/tailscale/bindings.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/data/file/backend/local.dart';
import 'package:server_box/data/file/backend/monitor.dart';
import 'package:server_box/data/file/backend/sftp.dart';
import 'package:server_box/data/file/backend/sftp_timeout.dart';
import 'package:server_box/data/file/backend/ssh.dart';
import 'package:server_box/data/file/backend/transfer_timeout.dart';
import 'package:server_box/data/file/copy_tree.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/node.dart' show NodeKind;
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/src/rust/frb_generated.dart';

const _sftpChunkSize = 32 * 1024;

const _sftpDownloadMaxPendingRequests = 64;

const _sftpUploadMaxBytesOnTheWire = _sftpChunkSize * 64;

var _promptSequence = 0;

final _keyboardInteractiveResponses = <int, Completer<List<String>?>>{};

final _hostKeyResponses = <int, Completer<bool>>{};

class TransferKeyboardInteractivePrompt {
  final int id;
  final Spi spi;
  final SSHUserInfoRequest request;
  final DateTime expiresAt;

  const TransferKeyboardInteractivePrompt({
    required this.id,
    required this.spi,
    required this.request,
    required this.expiresAt,
  });
}

class TransferKeyboardInteractiveResponse {
  final int id;
  final List<String>? responses;

  const TransferKeyboardInteractiveResponse({
    required this.id,
    required this.responses,
  });
}

class TransferHostKeyPrompt {
  final int id;
  final HostKeyPromptInfo info;

  const TransferHostKeyPrompt({required this.id, required this.info});
}

/// The dial that asked prompt `id` ([TransferHostKeyPrompt],
/// [TransferKeyboardInteractivePrompt]) was cancelled.
class TransferPromptWithdrawn {
  final int id;

  const TransferPromptWithdrawn(this.id);
}

class TransferHostKeyResponse {
  final int id;
  final bool accepted;

  const TransferHostKeyResponse({required this.id, required this.accepted});
}

/// Where a transfer is parking its bytes until it can rename them into place.
///
/// Sent so that a cancelled transfer — an isolate killed mid-flight, whose own
/// cleanup never runs — leaves nothing behind on this device.
class TransferStaging {
  const TransferStaging(this.path);

  final String path;
}

/// Where a replaced tree is about to wait while its replacement is renamed
/// in (`commitStagedTree`), asked of the main isolate before it moves, so the
/// way back is recorded first and a cancellation can still refuse; empty once
/// the tree is back or gone. [id] is set on the question, which
/// [TransferAsideAnswer] answers.
class TransferAside {
  const TransferAside(this.aside, this.target, {this.id});

  final String aside;
  final String target;
  final int? id;
}

class TransferAsideAnswer {
  const TransferAsideAnswer({required this.id, required this.proceed});

  final int id;
  final bool proceed;
}

final _asideAnswers = <int, Completer<bool>>{};

/// `commitStagedTree`'s [AsideHook] on the worker isolate.
Future<bool> _askAside(SendPort mainSendPort, String aside, String target) async {
  if (aside.isEmpty) {
    mainSendPort.send(const TransferAside('', ''));
    return true;
  }
  final id = _promptSequence++;
  final answer = Completer<bool>();
  _asideAnswers[id] = answer;
  mainSendPort.send(TransferAside(aside, target, id: id));
  try {
    return await answer.future;
  } finally {
    _asideAnswers.remove(id);
  }
}

class TransferHostKeyAccepted {
  final String storageKey;

  /// OpenSSH-style, `SHA256:<base64-without-padding>` — the same string
  /// `HostKeyPromptInfo.fingerprint` carries. Was `fingerprintHex` back when
  /// it held colon-separated hex, and the name outlived the format.
  final String fingerprint;

  const TransferHostKeyAccepted({
    required this.storageKey,
    required this.fingerprint,
  });
}

Duration _prepareTimeout(FileTransfer job) =>
    sftpOperationTimeout(job.timeoutSeconds);

Duration _idleTimeout(FileTransfer job) {
  final seconds = job.timeoutSeconds;
  final timeout = Duration(seconds: seconds <= 0 ? 60 : seconds);
  return transferStreamTimeout(timeout)!;
}

Future<SSHClient> _connectSsh(
  SshTransferCreds creds,
  SendPort mainSendPort,
) async {
  final graph =
      creds.routeGraph ??
      RouteDialService.snapshotGraph(
        creds.spi,
        knownHostFingerprints: creds.knownHostFingerprints,
        jumpSpisById: creds.jumpSpisById,
        proxiesById: creds.proxiesById,
        tailscaleAccountsById: creds.tailscaleAccountsById,
      );
  try {
    final result = await RouteDialService.dialGraph(
      graph,
      allowed: const {NodeKind.ssh},
      mode: creds.dialMode,
      privateKeysByKeyId: creds.privateKeysByKeyId,
      tailscaleStateRoot: creds.tailscaleStateRoot,
      hostCertAuthorities: creds.hostCertAuthorities ?? const [],
      onKeyboardInteractive: (server, request, cancel) =>
          _requestKeyboardInteractive(mainSendPort, server, request, cancel),
      onHostKeyPrompt: (info) => _requestHostKey(mainSendPort, info),
      onHostKeyAccepted: (storageKey, fingerprint) {
        mainSendPort.send(
          TransferHostKeyAccepted(
            storageKey: storageKey,
            fingerprint: fingerprint,
          ),
        );
      },
    );
    final conn = result.connection as SshConnection;
    unawaited(conn.client.done.catchError((_) {}).whenComplete(conn.release));
    return conn.client;
  } on RouteDialException catch (e) {
    RouteDialService.rethrowSshDialException(e, spi: creds.spi);
  }
}

Future<List<String>?> _requestKeyboardInteractive(
  SendPort mainSendPort,
  Spi spi,
  SSHUserInfoRequest request,
  DialCancel cancel,
) async {
  final id = _promptSequence++;
  final completer = Completer<List<String>?>();
  final expiresAt = DateTime.now().add(KeyboardInteractiveAuth.promptTimeout);
  _keyboardInteractiveResponses[id] = completer;
  mainSendPort.send(
    TransferKeyboardInteractivePrompt(
      id: id,
      spi: spi,
      request: request,
      expiresAt: expiresAt,
    ),
  );
  final disposeCancel = cancel.listen(() {
    mainSendPort.send(TransferPromptWithdrawn(id));
    if (!completer.isCompleted) completer.complete(null);
  });
  try {
    return await completer.future.timeout(
      KeyboardInteractiveAuth.promptTimeout,
    );
  } on TimeoutException {
    mainSendPort.send(TransferPromptWithdrawn(id));
    return null;
  } finally {
    disposeCancel();
    _keyboardInteractiveResponses.remove(id);
  }
}

Future<bool> _requestHostKey(
  SendPort mainSendPort,
  HostKeyPromptInfo info,
) async {
  final id = _promptSequence++;
  final completer = Completer<bool>();
  _hostKeyResponses[id] = completer;
  // The cancel stays here (it holds closures); the main isolate is told.
  mainSendPort.send(TransferHostKeyPrompt(id: id, info: info.withCancel(null)));
  final disposeCancel = info.cancel?.listen(() {
    mainSendPort.send(TransferPromptWithdrawn(id));
    if (!completer.isCompleted) completer.complete(false);
  });
  try {
    return await completer.future.timeout(
      KeyboardInteractiveAuth.promptTimeout,
    );
  } on TimeoutException {
    mainSendPort.send(TransferPromptWithdrawn(id));
    return false;
  } finally {
    disposeCancel?.call();
    _hostKeyResponses.remove(id);
  }
}

/// An uncaught error reported by the transfer worker isolate's `onError` port.
final class TransferWorkerException implements Exception {
  const TransferWorkerException(this.message);

  final String message;

  @override
  String toString() => 'TransferWorkerException: $message';
}

/// The worker isolate could not load the app's native library, which
/// native-dependent transfers (SCP and local non-replacing/tree commits) need.
final class TransferNativeLibraryMissing implements Exception {
  const TransferNativeLibraryMissing();

  @override
  String toString() => 'TransferNativeLibraryMissing: sbm_ffi did not load';
}

/// The transfer worker isolate exited before reporting completion or an error.
final class TransferWorkerExitedException implements Exception {
  const TransferWorkerExitedException();

  @override
  String toString() =>
      'TransferWorkerExitedException: worker exited unexpectedly';
}

typedef TransferIsolateEntryPoint = void Function(SendPort mainSendPort);

typedef TransferIsolateSpawn =
    Future<Isolate> Function(
      TransferIsolateEntryPoint entryPoint,
      SendPort message, {
      SendPort? onError,
      SendPort? onExit,
    });

Future<Isolate> _defaultSpawn(
  TransferIsolateEntryPoint entryPoint,
  SendPort message, {
  SendPort? onError,
  SendPort? onExit,
}) => Isolate.spawn(
  entryPoint,
  message,
  onError: onError,
  onExit: onExit,
  debugName: 'FileTransferWorker',
);

class FileTransferWorker {
  final void Function(Object event) onNotify;
  final FileTransfer job;

  /// Answers a [TransferAside]: whether the tree may be moved aside.
  final bool Function(TransferAside aside) onAside;

  final TransferIsolateEntryPoint _entryPoint;
  final TransferIsolateSpawn _spawn;

  Isolate? _isolate;
  ReceivePort? _receivePort;
  ReceivePort? _errorPort;
  ReceivePort? _exitPort;
  SendPort? _isolateSendPort;
  Completer<SendPort?>? _ready;
  final _tailscaleConnIds = <int>{};
  bool _spawning = false;
  bool _disposed = false;
  bool _terminalNotified = false;

  FileTransferWorker({
    required this.onNotify,
    required this.job,
    required this.onAside,
    @visibleForTesting TransferIsolateEntryPoint? entryPoint,
    @visibleForTesting TransferIsolateSpawn? spawn,
  }) : _entryPoint = entryPoint ?? _transferIsolateMain,
       _spawn = spawn ?? _defaultSpawn;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final ready = _ready;
    if (ready != null && !ready.isCompleted) {
      ready.complete(null);
    }
    // The isolate that asked is killed before it could withdraw them.
    for (final cancel in List.of(_promptCancels.values)) {
      cancel.cancel();
    }
    _promptCancels.clear();
    _closeTailscaleConns();
    final isolate = _isolate;
    _isolate = null;
    if (isolate != null) {
      isolate.kill(priority: Isolate.immediate);
      // Keep receive/exit ports open until the killed isolate exits so any
      // in-flight `tailscaleConnOpened` handle reported right before kill is
      // drained and closed on exitPort.
    } else if (!_spawning) {
      _closePorts();
    }
  }

  void _closeTailscaleConns() {
    if (_tailscaleConnIds.isEmpty) return;
    final ids = _tailscaleConnIds.toList();
    _tailscaleConnIds.clear();
    final bindings = TailscaleNativeBindings.tryLoad();
    if (bindings == null) return;
    for (final id in ids) {
      bindings.connClose(id);
    }
  }

  void _closePorts() {
    _receivePort?.close();
    _receivePort = null;
    _errorPort?.close();
    _errorPort = null;
    _exitPort?.close();
    _exitPort = null;
    _isolateSendPort = null;
  }

  /// Spawns the worker isolate, waits for its command port, and submits [job].
  Future<void> init() async {
    if (_disposed) return;

    final receivePort = ReceivePort();
    final errorPort = ReceivePort();
    final exitPort = ReceivePort();
    final ready = Completer<SendPort?>();
    _receivePort = receivePort;
    _errorPort = errorPort;
    _exitPort = exitPort;
    _ready = ready;

    receivePort.listen((dynamic data) {
      if (data case ('tailscaleConnOpened', final int connId)) {
        if (_disposed) {
          TailscaleNativeBindings.tryLoad()?.connClose(connId);
        } else {
          _tailscaleConnIds.add(connId);
        }
        return;
      }
      if (data case ('tailscaleConnClosed', final int connId)) {
        _tailscaleConnIds.remove(connId);
        return;
      }
      if (_disposed) return;
      if (!ready.isCompleted && data is SendPort) {
        _isolateSendPort = data;
        ready.complete(data);
        return;
      }
      final sendPort = _isolateSendPort;
      if (sendPort == null) return;
      unawaited(mainMessageHandler(data, sendPort));
    });

    errorPort.listen((dynamic message) {
      if (_disposed) return;
      final TransferWorkerException error;
      StackTrace? stackTrace;
      if (message is List && message.isNotEmpty) {
        error = TransferWorkerException(message[0].toString());
        if (message.length > 1 && message[1] != null) {
          stackTrace = StackTrace.fromString(message[1].toString());
        }
      } else {
        error = TransferWorkerException('$message');
      }
      Loggers.app.warning('Transfer worker isolate error', error, stackTrace);
      _terminalNotified = true;
      if (!ready.isCompleted) ready.complete(null);
      onNotify(error);
    });

    exitPort.listen((dynamic _) {
      final wasDisposed = _disposed;
      _isolate = null;
      if (wasDisposed) {
        // Yield one turn so any `tailscaleConnOpened` sent right before
        // `isolate.kill` is processed and closed before ports close.
        unawaited(
          Future<void>.delayed(Duration.zero, () {
            _closeTailscaleConns();
            _closePorts();
          }),
        );
        return;
      }
      _closeTailscaleConns();
      _closePorts();
      if (!ready.isCompleted) ready.complete(null);
      if (!_terminalNotified) {
        _terminalNotified = true;
        onNotify(const TransferWorkerExitedException());
      }
    });

    final Isolate isolate;
    _spawning = true;
    try {
      isolate = await _spawn(
        _entryPoint,
        receivePort.sendPort,
        onError: errorPort.sendPort,
        onExit: exitPort.sendPort,
      );
    } catch (_) {
      _spawning = false;
      if (!ready.isCompleted) ready.complete(null);
      _closeTailscaleConns();
      _closePorts();
      rethrow;
    }
    _spawning = false;

    if (_disposed) {
      isolate.kill(priority: Isolate.immediate);
      // Let `exitPort` drain any late conn handles and close the ports.
      return;
    }
    _isolate = isolate;

    final isolateSendPort = await ready.future;
    if (_disposed || isolateSendPort == null) return;
    isolateSendPort.send(job);
  }

  /// Questions from the worker still open, by prompt id.
  final _promptCancels = <int, DialCancel>{};

  /// Handles prompts and notifications sent by the worker isolate.
  Future<void> mainMessageHandler(
    dynamic data,
    SendPort isolateSendPort,
  ) async {
    switch (data) {
      case TransferPromptWithdrawn(:final id):
        _promptCancels.remove(id)?.cancel();
        return;
      case final TransferKeyboardInteractivePrompt prompt:
        final cancel = _promptCancels[prompt.id] = DialCancel();
        final List<String>? responses;
        try {
          responses = await PromptQueue.shared.add(() async {
            try {
              final timeout = prompt.expiresAt.difference(DateTime.now());
              if (timeout <= Duration.zero) return null;
              return await KeyboardInteractiveAuth.handle(
                prompt.spi,
                prompt.request,
                timeout: timeout,
                cancel: cancel,
              );
            } catch (e, s) {
              Loggers.app.warning('Transfer interactive auth failed', e, s);
              return null;
            }
          }, cancel: cancel);
        } on DialCancelledException {
          return;
        } finally {
          _promptCancels.remove(prompt.id);
        }
        if (_disposed) return;
        isolateSendPort.send(
          TransferKeyboardInteractiveResponse(
            id: prompt.id,
            responses: responses,
          ),
        );
        return;
      case final TransferHostKeyPrompt prompt:
        final cancel = _promptCancels[prompt.id] = DialCancel();
        final bool accepted;
        try {
          accepted = await PromptQueue.shared.add(() async {
            try {
              return await showHostKeyPrompt(prompt.info.withCancel(cancel));
            } catch (e, s) {
              Loggers.app.warning('Transfer host key prompt failed', e, s);
              return false;
            }
          }, cancel: cancel);
        } on DialCancelledException {
          return;
        } finally {
          _promptCancels.remove(prompt.id);
        }
        if (_disposed) return;
        isolateSendPort.send(
          TransferHostKeyResponse(id: prompt.id, accepted: accepted),
        );
        return;
      case final TransferAside aside:
        final proceed = onAside(aside);
        if (aside.id case final id? when !_disposed) {
          isolateSendPort.send(TransferAsideAnswer(id: id, proceed: proceed));
        }
        return;
      case final TransferHostKeyAccepted accepted:
        await persistHostKeyFingerprint(
          accepted.storageKey,
          accepted.fingerprint,
        );
        return;
      default:
        if (data != null) {
          if (data == FileTransferStage.finished ||
              (data is! FileTransferStage &&
                  data is! FileTransferProgress &&
                  data is! int &&
                  data is! Duration &&
                  data is! TransferStaging)) {
            _terminalNotified = true;
          }
          onNotify(data as Object);
        }
    }
  }
}

void _transferIsolateMain(SendPort mainSendPort) {
  NativeTailscaleEngine.connLifecyclePort = mainSendPort;
  final workerReceivePort = ReceivePort();
  mainSendPort.send(workerReceivePort.sendPort);
  workerReceivePort.listen((dynamic data) {
    unawaited(
      isolateMessageHandler(data, mainSendPort, onJobDone: workerReceivePort.close),
    );
  });
}

/// Runs transfer jobs received from the main isolate.
Future<void> isolateMessageHandler(
  dynamic data,
  SendPort mainSendPort, {
  void Function()? onJobDone,
}) async {
  switch (data) {
    case final FileTransfer job:
      try {
        // AES-GCM in pointycastle runs at 1.9 MiB/s (lollipopkit/dartssh2#19),
        // and a transfer is this isolate's whole job.
        await installNativeSshCrypto();
        // Said now rather than after the bytes, and only where it is needed.
        if (transferNeedsNativeLibrary(job) && !RustLib.instance.initialized) {
          mainSendPort.send(const TransferNativeLibraryMissing());
          return;
        }
        // The two pairs that already existed keep their own code: segmented
        // reads, an idle timer and a bounded write window are what make a large
        // file over a slow link finish, and none of that is expressible as
        // `read` piped into `write`. Everything else takes the general path —
        // including an SCP server, whose protocol has no random access to
        // segment and no window to bound.
        switch ((job.from, job.to)) {
          case (final SshFileRef from, final LocalFileRef to)
              when job.isSingleFile && from.transport == SshFileTransport.sftp:
            await _download(job, from, to, mainSendPort);
          case (final LocalFileRef from, final SshFileRef to)
              when job.isSingleFile && to.transport == SshFileTransport.sftp:
            await _upload(job, from, to, mainSendPort);
          default:
            await _copy(job, mainSendPort);
        }
      } finally {
        onJobDone?.call();
      }
    case final TransferKeyboardInteractiveResponse response:
      final completer = _keyboardInteractiveResponses[response.id];
      if (completer != null && !completer.isCompleted) {
        completer.complete(response.responses);
      }
    case final TransferAsideAnswer answer:
      final completer = _asideAnswers[answer.id];
      if (completer != null && !completer.isCompleted) {
        completer.complete(answer.proceed);
      }
    case final TransferHostKeyResponse response:
      final completer = _hostKeyResponses[response.id];
      if (completer != null && !completer.isCompleted) {
        completer.complete(response.accepted);
      }
    default:
      throw TransferWorkerException('unknown event: $data');
  }
}

/// Whether [job] reaches `sbm_ffi`: an SCP end runs its commands, and a
/// commit onto this device without replacing (a tree's always is) is its
/// no-replace rename.
@visibleForTesting
bool transferNeedsNativeLibrary(FileTransfer job) =>
    [job.from, job.to].any(
      (ref) => ref is SshFileRef && ref.transport == SshFileTransport.scp,
    ) ||
    (job.to is LocalFileRef && (!job.replace || job.isDir));

/// A server to this device.
Future<void> _download(
  FileTransfer job,
  SshFileRef from,
  LocalFileRef to,
  SendPort mainSendPort,
) async {
  SSHClient? client;
  SftpClient? sftp;
  SftpFile? remoteFile;
  File? staging;
  Object? error;
  StackTrace? stackTrace;
  Duration? spentTime;

  try {
    mainSendPort.send(FileTransferStage.preparing);
    final watch = Stopwatch()..start();
    client = await _connectSsh(from.creds, mainSendPort);
    mainSendPort.send(FileTransferStage.connected);

    final dirPath = to.path.substring(0, to.path.lastIndexOf(Pfs.seperator));
    await Directory(dirPath).create(recursive: true);

    final openedSftp = await withSftpSessionOpenTimeout(
      'open download session',
      client.sftp(),
      _prepareTimeout(job),
    );
    sftp = openedSftp;

    final openedRemoteFile = await withSftpLateCleanupTimeout(
      'open remote file for download',
      openedSftp.open(from.path),
      _prepareTimeout(job),
      cleanup: (file) => file.close(),
    );
    remoteFile = openedRemoteFile;
    final initialAttrs = await withSftpOpTimeout(
      'stat remote file',
      openedRemoteFile.stat(),
      _prepareTimeout(job),
    );
    final size = initialAttrs.size;
    if (size == null) {
      throw FileSystemException('The server reported no size', from.path);
    }

    mainSendPort.send(size);
    mainSendPort.send(FileTransferStage.loading);
    Loggers.app.info(
      'Transfer download started: ${from.path} (size=$size, '
      'chunk=$_sftpChunkSize, pending=$_sftpDownloadMaxPendingRequests)',
    );

    // Beside the destination, not under its name: a download that dies
    // halfway used to leave a truncated file where a whole one was expected,
    // and nothing about it said so.
    staging = File(stagingNameFor(to.path));
    mainSendPort.send(TransferStaging(staging.path));
    final localFile = await staging.open(mode: FileMode.write);

    try {
      const segmentSize = 5 * 1024 * 1024; // 5MB per segment
      final progressUpdateInterval = Duration(
        seconds: job.progressUpdateIntervalSeconds,
      );
      final progressUpdateIntervalMs = progressUpdateInterval.inMilliseconds;
      var offset = 0;
      var totalBytes = 0;
      var chunkCount = 0;
      var lastProgressUpdateMs = -progressUpdateIntervalMs;
      final dlWatch = Stopwatch()..start();

      final timeout = _idleTimeout(job);

      while (offset < size) {
        final remaining = size - offset;
        final length = remaining < segmentSize ? remaining : segmentSize;

        final watchdog = SftpIdleWatchdog('download', timeout);
        Future<int>? pending;
        try {
          pending = openedRemoteFile.downloadToRandomAccess(
            localFile,
            length: length,
            offset: offset,
            chunkSize: _sftpChunkSize,
            maxPendingRequests: _sftpDownloadMaxPendingRequests,
            onProgress: (bytes) {
              watchdog.beat();
              final transferred = totalBytes + bytes;
              final progress =
                  (transferred / size * 100 * 10).roundToDouble() / 10;
              final elapsedMs = dlWatch.elapsedMilliseconds;
              final shouldUpdate =
                  elapsedMs - lastProgressUpdateMs >=
                      progressUpdateIntervalMs ||
                  transferred >= size;

              if (shouldUpdate) {
                lastProgressUpdateMs = elapsedMs;
                mainSendPort.send(
                  FileTransferProgress(
                    percent: progress,
                    transferredBytes: transferred,
                  ),
                );
              }
            },
          );
          final segmentBytes = await watchdog.guard(pending);

          totalBytes += segmentBytes;
          chunkCount += (segmentBytes / _sftpChunkSize).ceil();
        } on TimeoutException {
          // `Future.any` stops waiting; it does not stop the download, which
          // goes on writing into `localFile` — the handle closed a few lines
          // below and the file deleted after that. Closing the remote file is
          // what ends the reads still in flight, and `ignore` is what keeps
          // their failure from surfacing later as an unhandled asynchronous
          // error with no transfer left to attach it to.
          pending?.ignore();
          try {
            await openedRemoteFile.close();
          } catch (_) {}
          remoteFile = null;
          throw SftpError('Download timed out at offset=$offset');
        }

        if (length > 0 && totalBytes <= offset) {
          throw SftpError('Download returned 0 bytes at offset=$offset');
        }
        offset = totalBytes;
      }

      Loggers.app.info(
        'Transfer download done total=$totalBytes chunks=$chunkCount '
        'time=${dlWatch.elapsedMilliseconds}ms',
      );
    } finally {
      await localFile.close();
    }

    await const LocalFileBackend().rename(
      staging.path,
      to.path,
      replace: job.replace,
    );
    staging = null;
    mainSendPort.send(const TransferStaging(''));
    if (job.move) {
      await openedRemoteFile.close();
      remoteFile = null;
      final currentAttrs = await withSftpOpTimeout(
        're-stat moved source',
        openedSftp.stat(from.path),
        _prepareTimeout(job),
      );
      final unchanged =
          currentAttrs.isFile == initialAttrs.isFile &&
          currentAttrs.size == initialAttrs.size &&
          currentAttrs.modifyTime == initialAttrs.modifyTime &&
          // `SftpFileMode` has no `==`.
          currentAttrs.mode?.value == initialAttrs.mode?.value;
      if (!unchanged) {
        throw MoveConflictException(from.path);
      }
      await withSftpOpTimeout(
        'remove moved source',
        openedSftp.remove(from.path),
        _prepareTimeout(job),
      );
    }

    spentTime = watch.elapsed;
  } catch (e, s) {
    error = e;
    stackTrace = s;
  } finally {
    await _discard(staging);
    await _closeSftpResources(
      remoteFile: remoteFile,
      sftp: sftp,
      client: client,
    );
  }

  if (error != null) {
    Loggers.app.warning(
      'Transfer download failed: ${from.path}',
      error,
      stackTrace,
    );
    mainSendPort.send(error);
  } else if (spentTime != null) {
    mainSendPort.send(spentTime);
    mainSendPort.send(FileTransferStage.finished);
  }
}

/// Renames [staging] over [path], moving what is there out of the way if the
/// server will not replace it itself. See `SftpFileBackend._replace`, which
/// faces the same `SSH_FXP_RENAME` rule and does the same thing.
Future<void> _replaceRemote(
  SftpClient sftp,
  String staging,
  String path,
  Duration timeout,
) async {
  await replaceSftpPath(
    staging: staging,
    destination: path,
    aside: stagingNameFor(path),
    rename: (from, to, {required replace}) => withSftpOpTimeout(
      'rename',
      sftp.rename(from, to, replace: replace),
      timeout,
    ),
    remove: (target) =>
        withSftpOpTimeout('remove', sftp.remove(target), timeout),
  );
}

Future<void> _discardRemote(SftpClient? sftp, String? staging) async {
  if (sftp == null || staging == null) return;
  try {
    await sftp.remove(staging);
  } catch (e, s) {
    Loggers.app.warning('Failed to remove a staged upload', e, s);
  }
}

Future<void> _discard(File? staging) async {
  if (staging == null) return;
  try {
    if (await staging.exists()) await staging.delete();
  } catch (e, s) {
    Loggers.app.warning('Failed to remove a staged download', e, s);
  }
}

/// This device to a server.
Future<void> _upload(
  FileTransfer job,
  LocalFileRef from,
  SshFileRef to,
  SendPort mainSendPort,
) async {
  SSHClient? client;
  SftpClient? sftp;
  SftpFile? remoteFile;
  String? staging;
  var replacementOutcomeUnknown = false;
  Object? error;
  StackTrace? stackTrace;
  Duration? spentTime;

  try {
    mainSendPort.send(FileTransferStage.preparing);
    final watch = Stopwatch()..start();
    client = await _connectSsh(to.creds, mainSendPort);
    mainSendPort.send(FileTransferStage.connected);

    final local = File(from.path);
    final initialStat = await local.stat();
    if (initialStat.type == FileSystemEntityType.notFound) {
      mainSendPort.send(Exception('local file not exists'));
      return;
    }
    final localLen = initialStat.size;
    mainSendPort.send(localLen);
    final localFile = local.openRead().cast<Uint8List>();
    final openedSftp = await withSftpSessionOpenTimeout(
      'open upload session',
      client.sftp(),
      _prepareTimeout(job),
    );
    sftp = openedSftp;
    // Beside the destination rather than onto it. Truncating first meant a
    // failed upload replaced a good remote file with a partial one.
    staging = stagingNameFor(to.path);
    final openedRemoteFile = await withSftpLateCleanupTimeout(
      'open remote file for upload',
      openedSftp.open(
        staging,
        mode:
            SftpFileOpenMode.truncate |
            SftpFileOpenMode.create |
            SftpFileOpenMode.write,
      ),
      _prepareTimeout(job),
      cleanup: (file) async {
        await file.close();
        try {
          await openedSftp.remove(staging!);
        } catch (_) {}
      },
    );
    remoteFile = openedRemoteFile;
    mainSendPort.send(FileTransferStage.loading);
    Loggers.app.info(
      'Transfer upload started: ${to.path}, '
      'chunk=$_sftpChunkSize, maxBytes=$_sftpUploadMaxBytesOnTheWire',
    );
    var lastProgress = -1;
    // The download beside this one has been bounded by the gap between its
    // chunks all along; the upload was not, so a server that accepted the
    // channel and then stopped acknowledging left `done` pending forever and
    // no configured timeout ever reached it — the isolate stayed alive, and
    // the staged file with it.
    //
    // Through [SftpIdleWatchdog] rather than a third hand-rolled timer, since
    // `SftpFileBackend.write` needs the same bound and the download's own copy
    // is what this was written from.
    final watchdog = SftpIdleWatchdog('upload', _idleTimeout(job));
    final writer = openedRemoteFile.write(
      localFile,
      onProgress: (total) {
        watchdog.beat();
        if (localLen == 0) return;
        final progress = (total / localLen * 100).round();
        if (progress != lastProgress) {
          lastProgress = progress;
          mainSendPort.send(
            FileTransferProgress(
              percent: progress.toDouble(),
              transferredBytes: total,
            ),
          );
        }
      },
      chunkSize: _sftpChunkSize,
      maxBytesOnTheWire: _sftpUploadMaxBytesOnTheWire,
    );
    try {
      await watchdog.guard(writer.done);
    } on TimeoutException {
      // `Future.any` stops waiting; it does not stop the write, which goes on
      // holding the remote file. Closing it is what ends the requests still in
      // flight — the `finally` below then removes the staging file — and the
      // download path stops the same way for the same reason.
      writer.done.ignore();
      try {
        await openedRemoteFile.close();
      } catch (_) {}
      remoteFile = null;
      // Named like the download's, rather than passed through as a bare
      // `TimeoutException`: both are the same failure and the list shows the
      // message.
      throw SftpError('Upload timed out without progress');
    }
    // Closed before the rename: a server need not see a handle to a path that
    // is about to stop existing.
    await remoteFile.close();
    remoteFile = null;
    // Through a backend over the channel this already has, rather than another
    // copy of the stat-and-chmod: this is the path the editor's save-back
    // takes, so it is exactly where a 0755 script must not come back 0644, and
    // two hand-written versions of that are two chances to differ.
    await carryModeToStaging(
      SftpFileBackend(openedSftp, timeout: _prepareTimeout(job)),
      staging,
      to.path,
    );
    try {
      if (job.replace) {
        await _replaceRemote(
          openedSftp,
          staging,
          to.path,
          _prepareTimeout(job),
        );
      } else {
        await SftpFileBackend(
          openedSftp,
          timeout: _prepareTimeout(job),
        ).rename(staging, to.path, replace: false);
      }
    } on TimeoutException {
      replacementOutcomeUnknown = true;
      rethrow;
    }
    staging = null;
    if (job.move) {
      final currentStat = await File(from.path).stat();
      final unchanged =
          currentStat.type == initialStat.type &&
          currentStat.size == initialStat.size &&
          currentStat.modified == initialStat.modified &&
          currentStat.changed == initialStat.changed &&
          currentStat.mode == initialStat.mode;
      if (!unchanged) {
        throw MoveConflictException(from.path);
      }
      await File(from.path).delete();
    }

    spentTime = watch.elapsed;
  } catch (e, s) {
    error = e;
    stackTrace = s;
  } finally {
    if (!replacementOutcomeUnknown) {
      await _discardRemote(sftp, staging);
    }
    await _closeSftpResources(
      remoteFile: remoteFile,
      sftp: sftp,
      client: client,
    );
  }

  if (error != null) {
    Loggers.app.warning(
      'Transfer upload failed: ${to.path}',
      error,
      stackTrace,
    );
    mainSendPort.send(error);
  } else if (spentTime != null) {
    mainSendPort.send(spentTime);
    mainSendPort.send(FileTransferStage.finished);
  }
}

/// Wraps a connection failure from opening the transfer's destination end in
/// [_copy], so the main isolate reports the original error directly instead of
/// pointlessly switching a healthy source endpoint to Monitor and retrying.
final class TransferDestinationFailure {
  const TransferDestinationFailure(this.error);

  final Object error;

  @override
  String toString() => '$error';
}

/// Any other pair: server to server, and this device to itself.
///
/// [FileBackend.read] into [FileBackend.write], which is the whole of a
/// transfer once neither end is privileged. Slower than the two above over a
/// fast link — no segmenting, no pipelining — and the pairs it serves are the
/// ones that could not be expressed at all before.
Future<void> _copy(FileTransfer job, SendPort mainSendPort) async {
  final closing = <Future<void> Function()>[];
  Object? error;
  StackTrace? stackTrace;
  Duration? spentTime;

  try {
    mainSendPort.send(FileTransferStage.preparing);
    final watch = Stopwatch()..start();

    final source = await _openBackend(job, job.from, mainSendPort, closing);
    final FileBackend dest;
    try {
      dest = await _openBackend(job, job.to, mainSendPort, closing);
    } catch (e) {
      throw TransferDestinationFailure(e);
    }
    mainSendPort.send(FileTransferStage.connected);

    Future<void> executeWorkerCopy(
      FileBackend copySource,
      FileBackend copyDest,
    ) async {
      final moveSnapshot = job.move
          ? await snapshotSourceTree(copySource, job.from.path)
          : null;
      final plan = await planCopy(
        copySource,
        job.from.path,
        job.to.path,
        isDir: job.isDir,
      );
      mainSendPort.send(plan.totalBytes);
      mainSendPort.send(FileTransferStage.loading);

      final intervalMs = Duration(
        seconds: job.progressUpdateIntervalSeconds,
      ).inMilliseconds;
      var lastUpdateMs = -intervalMs;
      final progressWatch = Stopwatch()..start();
      final total = plan.totalBytes;

      await runCopy(
        plan,
        copySource,
        copyDest,
        replace: job.replace,
        // Reported per file, so a transfer killed mid-write leaves a name this
        // side can sweep. `write` cleans up after its own failures; being killed
        // is not one of them.
        onStaging: (path) => mainSendPort.send(TransferStaging(path)),
        onAside: (aside, target) => _askAside(mainSendPort, aside, target),
        approved: job.approved,
        onProgress: (transferred) {
          final elapsedMs = progressWatch.elapsedMilliseconds;
          final done = total > 0 && transferred >= total;
          if (elapsedMs - lastUpdateMs < intervalMs && !done) return;
          lastUpdateMs = elapsedMs;
          mainSendPort.send(
            FileTransferProgress(
              // Without a total there is no percentage, only bytes. Reported as
              // zero rather than as a guess that would run past 100.
              percent: total == 0
                  ? 0
                  : ((transferred / total * 100 * 10).roundToDouble() / 10)
                        .clamp(0, 100)
                        .toDouble(),
              transferredBytes: transferred,
            ),
          );
        },
      );
      if (moveSnapshot != null) {
        await removeMovedSource(
          copySource,
          job.from.path,
          snapshot: moveSnapshot,
        );
      }
    }

    if (source is MonitorFileBackend) {
      final sameBackend = identical(source, dest);
      await source.runPinned(
        (pinnedSource) => executeWorkerCopy(
          pinnedSource,
          sameBackend ? pinnedSource : dest,
        ),
      );
    } else {
      await executeWorkerCopy(source, dest);
    }

    spentTime = watch.elapsed;
  } catch (e, s) {
    error = e;
    stackTrace = s;
  } finally {
    for (final close in closing.reversed) {
      try {
        await close();
      } catch (e, s) {
        Loggers.app.warning('Failed to close a transfer end', e, s);
      }
    }
  }

  if (error != null) {
    Loggers.app.warning(
      'Transfer failed: ${job.from} -> ${job.to}',
      error,
      stackTrace,
    );
    mainSendPort.send(error);
  } else if (spentTime != null) {
    mainSendPort.send(spentTime);
    mainSendPort.send(FileTransferStage.finished);
  }
}

Future<FileBackend> _openBackend(
  FileTransfer job,
  FileRef ref,
  SendPort mainSendPort,
  List<Future<void> Function()> closing,
) async {
  switch (ref) {
    case LocalFileRef():
      return const LocalFileBackend();
    case MonitorFileRef(:final dialMode, :final monitor, :final tailscale):
      final MonitorFileBackend backend;
      if (ref.effectiveRouteGraph case final graph?) {
        final effectiveGraph = ref.pinnedNodeId == null
            ? graph
            : RouteGraph(
                serverId: graph.serverId,
                serverName: graph.serverName,
                routes: [
                  for (final r in graph.routes)
                    if (r.nodeId == ref.pinnedNodeId) r,
                ],
                nodes: graph.nodes,
                credentials: graph.credentials,
                tailscaleAccounts: graph.tailscaleAccounts,
                dialMode: graph.dialMode,
                sshUsage: graph.sshUsage,
                privateKeys: graph.privateKeys,
                knownHostFingerprints: graph.knownHostFingerprints,
                pendingNodeVias: graph.pendingNodeVias,
                serverNames: graph.serverNames,
                legacyMonitorUser: graph.legacyMonitorUser,
              );
        try {
          final result = await RouteDialService.dialGraph(
            effectiveGraph,
            allowed: const {NodeKind.monitor},
            mode: dialMode,
            privateKeysByKeyId: ref.privateKeysByKeyId,
            tailscaleStateRoot: ref.tailscaleStateRoot,
            hostCertAuthorities: ref.hostCertAuthorities,
            onKeyboardInteractive: (server, request, cancel) =>
                _requestKeyboardInteractive(
                  mainSendPort,
                  server,
                  request,
                  cancel,
                ),
            onHostKeyPrompt: (info) => _requestHostKey(mainSendPort, info),
            onHostKeyAccepted: (storageKey, fingerprint) {
              mainSendPort.send(
                TransferHostKeyAccepted(
                  storageKey: storageKey,
                  fingerprint: fingerprint,
                ),
              );
            },
          );
          backend = MonitorFileBackend.fromConnection(
            result.connection as MonitorConnection,
          );
        } on RouteDialException catch (e) {
          Error.throwWithStackTrace(e.primaryError, e.primaryStackTrace);
        }
      } else {
        // TODO(#2107): remove legacy fallback once all tests pass routeGraph.
        backend = MonitorFileBackend(
          monitor!,
          tailscaleAccount: tailscale?.account,
          tailscaleStateRoot: tailscale?.stateRoot,
        );
      }
      closing.add(backend.close);
      return backend;
    case SshFileRef(:final creds, :final transport):
      SSHClient? client;
      try {
        client = await _connectSsh(creds, mainSendPort);
        // No escalation: there is nobody on this isolate to ask for a password,
        // and a refusal is a refusal.
        final backend = await openSshFileBackend(
          client,
          transport: transport,
          timeout: _prepareTimeout(job),
        );
        final openedClient = client;
        closing.add(() async => openedClient.close());
        closing.add(backend.close);
        return backend;
      } catch (_) {
        try {
          client?.close();
        } catch (_) {}
        rethrow;
      }
  }
}

Future<void> _closeSftpResources({
  required SftpFile? remoteFile,
  required SftpClient? sftp,
  required SSHClient? client,
}) async {
  if (remoteFile != null && !remoteFile.isClosed) {
    try {
      await remoteFile.close();
    } catch (e, s) {
      Loggers.app.warning('Failed to close SFTP remote file', e, s);
    }
  }

  // Not awaited: it completes only once the server closes the channel, and
  // the client is closed right after anyway.
  if (sftp != null) {
    unawaited(
      sftp.close().catchError((Object e, StackTrace s) {
        Loggers.app.warning('Failed to close SFTP session', e, s);
      }),
    );
  }

  if (client != null) {
    try {
      client.close();
    } catch (e, s) {
      Loggers.app.warning('Failed to close SSH client', e, s);
    }
  }
}
