import 'dart:async';
import 'dart:collection';
import 'dart:ffi' show Pointer, Uint8;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/ssh/tailcat_ffi.dart';
import 'package:server_box/data/model/app/error.dart';

sealed class _WriteOp {
  const _WriteOp();
}

final class _WriteDataOp extends _WriteOp {
  const _WriteDataOp(this.bytes);

  final Uint8List bytes;
}

final class _CloseWriteOp extends _WriteOp {
  const _CloseWriteOp();
}

/// Cross-platform [SSHSocket] backed by upstream `libtailcat` (C ABI v1).
///
/// Connects directly to a Tailcat peer's TCP port (such as `22` for `tailcat
/// serve ssh` or `tailcat serve 22`) over Tailscale's WireGuard/DERP data
/// plane without a Tailscale account, system VPN, or mobile Linux rootfs.
///
/// Blocking C calls run in dedicated reader and writer isolates so the Flutter
/// UI isolate never stalls. Closing or destroying the socket immediately
/// retires the native connection and client handles, interrupting any blocked
/// read or write.
class TailcatSocket implements SSHSocket {
  TailcatSocket._({
    required this._clientHandle,
    required this._connHandle,
    required this._port,
    required this._libraryPath,
    ReceivePort? readerPort,
    ReceivePort? readerExitPort,
    SendPort? writerSendPort,
    this._writerExitPort,
    this._writerExitSub,
    Future<void>? writerExited,
    Stream<Uint8List>? testIncoming,
    this._onWriteTest,
    this._onCloseWriteTest,
    this._onCloseHandlesTest,
  }) : _readerPort = readerPort,
       _readerExitPort = readerExitPort,
       _writerSendPort = writerSendPort {
    _sink = _TailcatSink(this);
    if (readerPort != null) {
      _readerSub = readerPort.listen(_onReaderMessage);
    }
    if (readerExitPort != null) {
      _readerExitSub = readerExitPort.listen((_) => _onReaderExited());
    }
    if (writerSendPort != null) {
      _writerAckPort = ReceivePort();
      _writerAckSub = _writerAckPort!.listen(_onWriteAck);
    }
    if (writerExited != null) {
      unawaited(writerExited.then((_) => _onWriterExited()));
    }
    if (testIncoming != null) {
      _testIncomingSub = testIncoming.listen(
        (chunk) {
          if (!_closed && !_incoming.isClosed) {
            _incoming.add(chunk);
          }
        },
        onError: (Object e, StackTrace s) {
          _readerFinished = true;
          if (!_tearingDown && !_incoming.isClosed) {
            _incoming.addError(e, s);
          }
          unawaited(_finish(drain: false));
        },
        onDone: () {
          _readerFinished = true;
          unawaited(_finish(drain: false));
        },
      );
    }
  }

  /// Creates an in-process [TailcatSocket] driven by callbacks for unit tests.
  @visibleForTesting
  factory TailcatSocket.forTesting({
    int port = 22,
    Stream<Uint8List>? incoming,
    Future<String?> Function(Uint8List data)? onWrite,
    Future<String?> Function()? onCloseWrite,
    Future<void> Function(bool drain)? onCloseHandles,
    Future<void>? writerExit,
  }) {
    return TailcatSocket._(
      clientHandle: 0,
      connHandle: 0,
      port: port,
      libraryPath: null,
      testIncoming: incoming,
      onWriteTest: onWrite ?? (_) async => null,
      onCloseWriteTest: onCloseWrite ?? () async => null,
      onCloseHandlesTest: onCloseHandles,
      writerExited: writerExit,
    );
  }

  static const _readChunkSize = 32 * 1024;
  static const _drainTimeout = Duration(milliseconds: 500);
  static const _writeCloseTimeout = Duration(seconds: 2);
  static const _maxQueuedWriteBytes = 1024 * 1024;

  final int _clientHandle;
  final int _connHandle;
  final int _port;
  final String? _libraryPath;
  final ReceivePort? _readerPort;
  final ReceivePort? _readerExitPort;
  final SendPort? _writerSendPort;
  final ReceivePort? _writerExitPort;
  final StreamSubscription<dynamic>? _writerExitSub;
  final Future<String?> Function(Uint8List data)? _onWriteTest;
  final Future<String?> Function()? _onCloseWriteTest;
  final Future<void> Function(bool drain)? _onCloseHandlesTest;

  final _incoming = StreamController<Uint8List>();
  final _done = Completer<void>();
  final _sinkDone = Completer<void>();
  final _destroyedCompleter = Completer<void>();
  final _writeQueue = ListQueue<_WriteOp>();
  final _flushWaiters = <({int seq, Completer<void> completer})>[];
  final _headroomWaiters = <Completer<void>>[];

  late final _TailcatSink _sink;
  ReceivePort? _writerAckPort;
  StreamSubscription<dynamic>? _readerSub;
  StreamSubscription<dynamic>? _readerExitSub;
  StreamSubscription<dynamic>? _writerAckSub;
  StreamSubscription<Uint8List>? _testIncomingSub;

  Completer<void>? _pumpIdleCompleter;
  Completer<String?>? _inFlightAck;
  int? _inFlightOpId;
  int _nextOpId = 0;
  int _enqueuedWriteSeq = 0;
  int _completedWriteSeq = 0;
  int _queuedBytes = 0;
  bool _pumping = false;
  bool _acceptingWrites = true;
  bool _closeWriteQueued = false;
  bool _closeWriteSent = false;
  bool _readerFinished = false;
  bool _writerHasExited = false;
  bool _tearingDown = false;
  bool _destroying = false;
  bool _closed = false;
  bool _handlesRetired = false;
  SSHErr? _writeError;
  Future<void>? _closeFuture;
  Future<void>? _drainRetireFuture;
  Future<void>? _forceRetireFuture;

  /// Connects to TCP [port] on the Tailcat peer identified by [address].
  ///
  /// Throws [SSHErr] on invalid configuration, missing `libtailcat`, timeout,
  /// or transport failure. Never includes the secret [address] in errors.
  static Future<TailcatSocket> connect({
    required String address,
    required int port,
    String? derpMapUrl,
    Duration timeout = const Duration(seconds: 15),
    String? libraryPath,
  }) async {
    final trimmedAddr = address.trim();
    if (!TailcatAddress.isPlausible(trimmedAddr)) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid Tailcat address format.',
      );
    }
    if (port < 1 || port > 65535) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid Tailcat SSH port: $port.',
      );
    }
    final trimmedDerp = derpMapUrl?.trim();
    if (trimmedDerp != null &&
        trimmedDerp.isNotEmpty &&
        !TailcatAddress.isValidDerpMapUrl(trimmedDerp)) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Invalid Tailcat DERP map URL.',
      );
    }

    // Verify library availability and create non-blocking client/token handles
    // before spawning the dial isolate.
    final TailcatLibrary lib;
    try {
      lib = TailcatLibrary.open(libraryPath: libraryPath);
    } on TailcatUnavailableException catch (e) {
      throw SSHErr(type: SSHErrType.connect, message: e.message);
    }

    int clientHandle = 0;
    int dialToken = 0;
    int connHandle = 0;
    try {
      clientHandle = lib.clientNew(
        address: trimmedAddr,
        derpMapUrl: trimmedDerp?.isNotEmpty == true ? trimmedDerp : null,
      );
      dialToken = lib.tokenNew(timeout: timeout);

      connHandle = await _dialTcpInIsolate(
        libraryPath,
        clientHandle,
        port,
        dialToken,
      );
    } on TailcatApiException catch (e) {
      if (clientHandle != 0) {
        final toClose = clientHandle;
        clientHandle = 0;
        unawaited(
          _closeHandlesOffThread(
            libraryPath: libraryPath,
            connHandle: 0,
            clientHandle: toClose,
            drain: false,
          ),
        );
      }
      throw SSHErr(
        type: SSHErrType.connect,
        message: _sanitizeError(e, trimmedAddr, port),
        retryable:
            e.isTimeout ||
            e.status == TailcatStatus.failure ||
            e.status == TailcatStatus.closed,
      );
    } catch (e) {
      if (clientHandle != 0) {
        final toClose = clientHandle;
        clientHandle = 0;
        unawaited(
          _closeHandlesOffThread(
            libraryPath: libraryPath,
            connHandle: 0,
            clientHandle: toClose,
            drain: false,
          ),
        );
      }
      if (e is SSHErr) rethrow;
      final cleaned = '$e'.replaceAll(trimmedAddr, '<tailcat-address>');
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Tailcat connect failed on port $port: $cleaned',
        retryable: e is TimeoutException,
      );
    } finally {
      if (dialToken != 0) {
        lib.closeHandle(dialToken);
      }
    }

    final readerPort = ReceivePort();
    final readerExitPort = ReceivePort();
    final writerReady = ReceivePort();
    final writerExitPort = ReceivePort();
    final writerErrorPort = ReceivePort();
    final writerExited = Completer<void>();
    final writerExitSub = writerExitPort.listen((_) {
      if (!writerExited.isCompleted) writerExited.complete();
    });
    try {
      await Isolate.spawn(
        _readerIsolateEntry,
        (connHandle, libraryPath, readerPort.sendPort),
        onExit: readerExitPort.sendPort,
        debugName: 'tailcat-reader-$port',
      );
      await Isolate.spawn(
        _writerIsolateEntry,
        (connHandle, libraryPath, writerReady.sendPort),
        onExit: writerExitPort.sendPort,
        onError: writerErrorPort.sendPort,
        debugName: 'tailcat-writer-$port',
      );
      final writerSendPort = await _awaitWriterReady(
        writerReady: writerReady,
        writerErrorPort: writerErrorPort,
        writerExited: writerExited.future,
        timeout: timeout,
      );
      writerReady.close();
      writerErrorPort.close();

      return TailcatSocket._(
        clientHandle: clientHandle,
        connHandle: connHandle,
        port: port,
        libraryPath: libraryPath,
        readerPort: readerPort,
        readerExitPort: readerExitPort,
        writerSendPort: writerSendPort,
        writerExitPort: writerExitPort,
        writerExitSub: writerExitSub,
        writerExited: writerExited.future,
      );
    } catch (e) {
      await writerExitSub.cancel();
      readerPort.close();
      readerExitPort.close();
      writerReady.close();
      writerExitPort.close();
      writerErrorPort.close();
      await _closeHandlesOffThread(
        libraryPath: libraryPath,
        connHandle: connHandle,
        clientHandle: clientHandle,
        drain: false,
      );
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Failed to start Tailcat I/O workers: $e',
        retryable: e is TimeoutException,
      );
    }
  }

  static String _sanitizeError(
    TailcatApiException e,
    String secretAddress,
    int port,
  ) {
    final cleaned = e.message.replaceAll(secretAddress, '<tailcat-address>');
    if (e.isTimeout) {
      return 'Tailcat connection timed out (port $port): $cleaned';
    }
    if (e.isInvalidArgument) {
      return 'Invalid Tailcat configuration: $cleaned';
    }
    return 'Tailcat transport error (port $port): $cleaned';
  }

  void _onReaderMessage(dynamic message) {
    if (_closed) return;
    if (message is TransferableTypedData) {
      if (!_incoming.isClosed) {
        _incoming.add(message.materialize().asUint8List());
      }
      return;
    }
    if (message is Uint8List) {
      if (!_incoming.isClosed) {
        _incoming.add(message);
      }
      return;
    }
    _readerFinished = true;
    if (message is String && !_tearingDown && !_incoming.isClosed) {
      _incoming.addError(
        SSHErr(
          type: SSHErrType.connect,
          message: 'Tailcat read failed: $message',
        ),
      );
    }
    // `null` (EOF/closed) or error terminates the reader loop.
    unawaited(_finish(drain: false));
  }

  void _onReaderExited() {
    if (_readerFinished || _tearingDown || _closed || _destroying) return;
    _readerFinished = true;
    if (!_incoming.isClosed) {
      _incoming.addError(
        SSHErr(
          type: SSHErrType.connect,
          message: 'Tailcat reader exited unexpectedly',
        ),
      );
    }
    unawaited(_finish(drain: false));
  }

  void _onWriteAck(dynamic message) {
    if (message is! (int, String?)) return;
    final (opId, err) = message;
    if (opId != _inFlightOpId) return;
    final completer = _inFlightAck;
    if (completer != null && !completer.isCompleted) {
      completer.complete(err);
    }
  }

  void _onWriterExited() {
    _writerHasExited = true;
    final completer = _inFlightAck;
    final hadInFlight = completer != null && !completer.isCompleted;
    if (hadInFlight) {
      completer.complete(
        _destroying ? null : 'Tailcat writer exited unexpectedly',
      );
      return;
    }
    if (_tearingDown || _closed || _destroying) return;
    if (_writeQueue.isNotEmpty) {
      _recordWriteError('Tailcat writer exited unexpectedly');
    } else {
      unawaited(_finish(drain: false));
    }
  }

  void _handleSinkAdd(List<int> data) {
    if (_closed || _destroying || data.isEmpty || !_acceptingWrites) return;
    final bytes = Uint8List.fromList(data);
    _writeQueue.addLast(_WriteDataOp(bytes));
    _queuedBytes += bytes.length;
    _enqueuedWriteSeq++;
    _pumpWrites();
  }

  Future<void> _handleSinkClose() {
    _acceptingWrites = false;
    _enqueueCloseWrite();
    return _sinkDone.future;
  }

  void _enqueueCloseWrite() {
    if (_closeWriteQueued || _destroying || _closed) {
      if (!_sinkDone.isCompleted &&
          (_destroying || _closed || _closeWriteSent)) {
        _sinkDone.complete();
      }
      return;
    }
    _closeWriteQueued = true;
    _writeQueue.addLast(const _CloseWriteOp());
    _pumpWrites();
  }

  void _pumpWrites() {
    if (_pumping || _destroying) return;
    _pumping = true;
    unawaited(_runPump());
  }

  Future<void> _runPump() async {
    try {
      while (!_destroying && _writeQueue.isNotEmpty) {
        final op = _writeQueue.removeFirst();
        switch (op) {
          case _WriteDataOp(:final bytes):
            final err = await _runWriteOp(bytes);
            _queuedBytes = (_queuedBytes - bytes.length).clamp(0, _queuedBytes);
            _notifyHeadroom();
            _completedWriteSeq++;
            if (err != null && !_destroying) {
              _recordWriteError(err);
              break;
            }
            if (!_destroying) {
              _resolveFlushWaiters();
            }
          case _CloseWriteOp():
            if (!_closeWriteSent && !_destroying) {
              _closeWriteSent = true;
              final err = await _runCloseWriteOp();
              if (err != null && !_destroying && !_tearingDown) {
                _recordWriteError(err);
              }
            }
            if (!_sinkDone.isCompleted) {
              _sinkDone.complete();
            }
        }
        if (_writeError != null) break;
      }
    } finally {
      _pumping = false;
      _resolveFlushWaiters();
      final idle = _pumpIdleCompleter;
      if (idle != null && !idle.isCompleted && _writeQueue.isEmpty) {
        idle.complete();
        _pumpIdleCompleter = null;
      }
      if (!_sinkDone.isCompleted &&
          (_destroying ||
              _closed ||
              _writeError != null ||
              _closeWriteSent)) {
        _sinkDone.complete();
      }
    }
  }

  Future<String?> _runWriteOp(Uint8List bytes) async {
    if (_destroying) return null;
    if (_onWriteTest case final onWriteTest?) {
      final completer = Completer<String?>();
      _inFlightAck = completer;
      unawaited(
        onWriteTest(bytes).then(
          (err) {
            if (!completer.isCompleted) completer.complete(err);
          },
          onError: (Object e) {
            if (!completer.isCompleted) completer.complete(e.toString());
          },
        ),
      );
      final res = await completer.future;
      if (identical(_inFlightAck, completer)) _inFlightAck = null;
      return res;
    }
    final sendPort = _writerSendPort;
    final ackSendPort = _writerAckPort?.sendPort;
    if (sendPort == null || ackSendPort == null) return 'Writer unavailable';
    if (_writerHasExited) return 'Tailcat writer exited unexpectedly';
    final opId = ++_nextOpId;
    final completer = Completer<String?>();
    _inFlightOpId = opId;
    _inFlightAck = completer;
    try {
      sendPort.send((
        'write',
        opId,
        TransferableTypedData.fromList([bytes]),
        ackSendPort,
      ));
    } catch (e) {
      _inFlightOpId = null;
      _inFlightAck = null;
      return e.toString();
    }
    final res = await completer.future;
    if (identical(_inFlightAck, completer)) {
      _inFlightOpId = null;
      _inFlightAck = null;
    }
    return res;
  }

  Future<String?> _runCloseWriteOp() async {
    if (_destroying) return null;
    if (_onCloseWriteTest case final onCloseWriteTest?) {
      final completer = Completer<String?>();
      _inFlightAck = completer;
      unawaited(
        onCloseWriteTest().then(
          (err) {
            if (!completer.isCompleted) completer.complete(err);
          },
          onError: (Object e) {
            if (!completer.isCompleted) completer.complete(e.toString());
          },
        ),
      );
      final res = await completer.future.timeout(
        _writeCloseTimeout,
        onTimeout: () {
          if (!completer.isCompleted) completer.complete(null);
          return null;
        },
      );
      if (identical(_inFlightAck, completer)) _inFlightAck = null;
      return res;
    }
    final sendPort = _writerSendPort;
    final ackSendPort = _writerAckPort?.sendPort;
    if (sendPort == null || ackSendPort == null || _writerHasExited) {
      return null;
    }
    final opId = ++_nextOpId;
    final completer = Completer<String?>();
    _inFlightOpId = opId;
    _inFlightAck = completer;
    try {
      sendPort.send(('close_write', opId, null, ackSendPort));
    } catch (e) {
      _inFlightOpId = null;
      _inFlightAck = null;
      return e.toString();
    }
    final res = await completer.future.timeout(
      _writeCloseTimeout,
      onTimeout: () {
        if (!completer.isCompleted) completer.complete(null);
        return null;
      },
    );
    if (identical(_inFlightAck, completer)) {
      _inFlightOpId = null;
      _inFlightAck = null;
    }
    return res;
  }

  void _recordWriteError(String message) {
    _acceptingWrites = false;
    _writeError ??= SSHErr(
      type: SSHErrType.connect,
      message: 'Tailcat write failed: $message',
    );
    _writeQueue.clear();
    _queuedBytes = 0;
    _notifyHeadroom();
    _resolveFlushWaiters();
    if (!_tearingDown && !_incoming.isClosed) {
      _incoming.addError(_writeError!);
    }
    unawaited(_finish(drain: false));
  }

  void _resolveFlushWaiters() {
    final err = _writeError;
    if (err != null) {
      for (final waiter in _flushWaiters) {
        if (!waiter.completer.isCompleted) {
          waiter.completer.completeError(err);
        }
      }
      _flushWaiters.clear();
      return;
    }
    _flushWaiters.removeWhere((waiter) {
      if (waiter.seq <= _completedWriteSeq || _destroying || _closed) {
        if (!waiter.completer.isCompleted) {
          waiter.completer.complete();
        }
        return true;
      }
      return false;
    });
  }

  Future<void> _waitForWriteHeadroom() {
    if (_queuedBytes < _maxQueuedWriteBytes || _destroying || _closed) {
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _headroomWaiters.add(completer);
    return completer.future;
  }

  void _notifyHeadroom() {
    if (_headroomWaiters.isEmpty) return;
    if (_queuedBytes >= _maxQueuedWriteBytes && !_destroying && !_closed) {
      return;
    }
    for (final waiter in _headroomWaiters) {
      if (!waiter.isCompleted) waiter.complete();
    }
    _headroomWaiters.clear();
  }

  Future<void> _waitForPumpIdle() {
    if (!_pumping && _writeQueue.isEmpty) {
      return Future<void>.value();
    }
    return (_pumpIdleCompleter ??= Completer<void>()).future;
  }

  @override
  Stream<Uint8List> get stream => _incoming.stream;

  @override
  StreamSink<List<int>> get sink => _sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> flush() {
    final err = _writeError;
    if (err != null) return Future<void>.error(err);
    final targetSeq = _enqueuedWriteSeq;
    if (_completedWriteSeq >= targetSeq || _destroying || _closed) {
      return Future<void>.value();
    }
    final completer = Completer<void>();
    _flushWaiters.add((seq: targetSeq, completer: completer));
    return completer.future;
  }

  @override
  Future<void> close() => _finish(drain: true);

  @override
  void destroy() {
    if (_destroying) return;
    _destroying = true;
    _tearingDown = true;
    _acceptingWrites = false;
    _writeQueue.clear();
    _queuedBytes = 0;
    _notifyHeadroom();
    final ack = _inFlightAck;
    if (ack != null && !ack.isCompleted) {
      ack.complete(null);
    }
    final idle = _pumpIdleCompleter;
    if (idle != null && !idle.isCompleted) {
      idle.complete();
      _pumpIdleCompleter = null;
    }
    _resolveFlushWaiters();
    if (!_sinkDone.isCompleted) {
      _sinkDone.complete();
    }
    _sink._completeDone();
    if (!_destroyedCompleter.isCompleted) {
      _destroyedCompleter.complete();
    }
    _sendStop();
    // Immediately retire native handles even if a graceful close() is currently
    // waiting on buffered writes or tc_drain.
    unawaited(_retireHandles(drain: false));
    unawaited(_finish(drain: false));
  }

  Future<void> _finish({required bool drain}) {
    return _closeFuture ??= _runFinish(drain: drain);
  }

  Future<void> _runFinish({required bool drain}) async {
    _tearingDown = true;
    _acceptingWrites = false;
    if (drain && !_destroying) {
      _enqueueCloseWrite();
      try {
        await Future.any([
          _waitForPumpIdle().timeout(_writeCloseTimeout, onTimeout: () {}),
          _destroyedCompleter.future,
        ]);
      } catch (_) {}
    } else {
      _writeQueue.clear();
      _queuedBytes = 0;
      _notifyHeadroom();
      final ack = _inFlightAck;
      if (ack != null && !ack.isCompleted) {
        ack.complete(null);
      }
    }

    _sendStop();

    if (drain && !_destroying) {
      await Future.any([
        _retireHandles(drain: true),
        _destroyedCompleter.future,
      ]);
      if (_destroying) {
        await _retireHandles(drain: false);
      }
    } else {
      await _retireHandles(drain: false);
    }

    _closed = true;
    _resolveFlushWaiters();
    if (!_sinkDone.isCompleted) {
      _sinkDone.complete();
    }
    _sink._completeDone();
    await _readerSub?.cancel();
    await _readerExitSub?.cancel();
    await _writerAckSub?.cancel();
    await _writerExitSub?.cancel();
    await _testIncomingSub?.cancel();
    _readerPort?.close();
    _readerExitPort?.close();
    _writerAckPort?.close();
    _writerExitPort?.close();
    if (!_incoming.isClosed) {
      unawaited(_incoming.close());
    }
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  void _sendStop() {
    try {
      _writerSendPort?.send(('stop', 0, null, null));
    } catch (_) {}
  }

  Future<void> _retireHandles({required bool drain}) {
    if (_handlesRetired) return Future<void>.value();
    if (drain) {
      return _drainRetireFuture ??= _invokeCloseHandles(drain: true);
    }
    return _forceRetireFuture ??= _invokeCloseHandles(drain: false);
  }

  Future<void> _invokeCloseHandles({required bool drain}) async {
    try {
      if (_onCloseHandlesTest case final onCloseHandlesTest?) {
        try {
          await onCloseHandlesTest(drain);
        } catch (_) {}
        return;
      }
      await _closeHandlesOffThread(
        libraryPath: _libraryPath,
        connHandle: _connHandle,
        clientHandle: _clientHandle,
        drain: drain,
      );
    } finally {
      _handlesRetired = true;
    }
  }

  static Future<void> _closeHandlesOffThread({
    required String? libraryPath,
    required int connHandle,
    required int clientHandle,
    required bool drain,
  }) async {
    if (connHandle == 0 && clientHandle == 0) return;
    try {
      await Isolate.run(() {
        final lib = TailcatLibrary.open(libraryPath: libraryPath);
        if (connHandle != 0) {
          lib.closeHandle(connHandle);
        }
        if (clientHandle != 0) {
          if (drain) {
            lib.drain(clientHandle, timeout: _drainTimeout);
          }
          lib.closeHandle(clientHandle);
        }
      });
    } catch (_) {
      // Best-effort cleanup during teardown.
    }
  }

  @override
  String toString() => 'TailcatSocket(port: $_port)';
}

final class _TailcatSink implements StreamSink<List<int>> {
  _TailcatSink(this._socket);

  final TailcatSocket _socket;
  final _done = Completer<void>();
  bool _bound = false;
  bool _closed = false;
  Future<void>? _closeFuture;

  void _completeDone() {
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  @override
  void add(List<int> event) {
    if (_closed) {
      throw StateError('Cannot add event after closing');
    }
    if (_bound) {
      throw StateError('StreamSink is bound to a stream');
    }
    _socket._handleSinkAdd(event);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    if (_closed) {
      throw StateError('Cannot add error after closing');
    }
    if (_bound) {
      throw StateError('StreamSink is bound to a stream');
    }
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    if (_closed) {
      throw StateError('Cannot add stream after closing');
    }
    if (_bound) {
      throw StateError('StreamSink is bound to a stream');
    }
    _bound = true;
    final done = Completer<void>();
    late final StreamSubscription<List<int>> sub;
    sub = stream.listen(
      (chunk) {
        if (!_socket._acceptingWrites || _socket._destroying) {
          unawaited(sub.cancel());
          if (!done.isCompleted) done.complete();
          return;
        }
        _socket._handleSinkAdd(chunk);
        if (_socket._queuedBytes >= TailcatSocket._maxQueuedWriteBytes) {
          sub.pause(_socket._waitForWriteHeadroom());
        }
      },
      onError: (Object e, StackTrace s) {
        if (!done.isCompleted) done.completeError(e, s);
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      cancelOnError: true,
    );
    try {
      await done.future;
    } finally {
      _bound = false;
    }
  }

  @override
  Future<void> close() {
    if (_bound) {
      throw StateError('StreamSink is bound to a stream');
    }
    _closed = true;
    return _closeFuture ??= _socket._handleSinkClose().then(
      (_) => _completeDone(),
    );
  }

  @override
  Future<void> get done => _done.future;
}

Future<SendPort> _awaitWriterReady({
  required ReceivePort writerReady,
  required ReceivePort writerErrorPort,
  required Future<void> writerExited,
  required Duration timeout,
}) async {
  final readyCompleter = Completer<SendPort>();
  late final StreamSubscription<dynamic> readySub;
  late final StreamSubscription<dynamic> errSub;
  readySub = writerReady.listen((msg) {
    if (readyCompleter.isCompleted) return;
    if (msg is SendPort) {
      readyCompleter.complete(msg);
    } else {
      readyCompleter.completeError(
        StateError('Tailcat writer failed to initialize: $msg'),
      );
    }
  });
  errSub = writerErrorPort.listen((msg) {
    if (!readyCompleter.isCompleted) {
      readyCompleter.completeError(
        StateError('Tailcat writer isolate error: $msg'),
      );
    }
  });
  unawaited(
    writerExited.then((_) {
      if (!readyCompleter.isCompleted) {
        readyCompleter.completeError(
          StateError('Tailcat writer isolate exited during startup'),
        );
      }
    }),
  );
  try {
    return await readyCompleter.future.timeout(timeout);
  } finally {
    await readySub.cancel();
    await errSub.cancel();
  }
}

Future<int> _dialTcpInIsolate(
  String? libraryPath,
  int clientHandle,
  int port,
  int dialToken,
) {
  return Isolate.run(() {
    final isoLib = TailcatLibrary.open(libraryPath: libraryPath);
    return isoLib.clientDialTcp(
      client: clientHandle,
      port: port,
      token: dialToken,
    );
  });
}

void _readerIsolateEntry((int, String?, SendPort) args) {
  final (connHandle, libraryPath, sendPort) = args;
  TailcatLibrary? lib;
  Pointer<Uint8>? buf;
  try {
    lib = TailcatLibrary.open(libraryPath: libraryPath);
    buf = lib.allocateBuffer(TailcatSocket._readChunkSize);
    while (true) {
      final res = lib.connRead(
        connection: connHandle,
        nativeBuffer: buf,
        capacity: TailcatSocket._readChunkSize,
      );
      if (res.bytes.isNotEmpty) {
        sendPort.send(TransferableTypedData.fromList([res.bytes]));
      }
      if (res.status == TailcatStatus.ok) continue;
      if (res.status == TailcatStatus.eof ||
          res.status == TailcatStatus.closed ||
          res.status == TailcatStatus.cancelled) {
        sendPort.send(null);
      } else {
        sendPort.send(res.error ?? 'status ${res.status}');
      }
      return;
    }
  } catch (e) {
    sendPort.send(e.toString());
  } finally {
    if (lib != null && buf != null) {
      lib.freeBuffer(buf);
    }
  }
}

void _writerIsolateEntry((int, String?, SendPort) args) {
  final (connHandle, libraryPath, readyPort) = args;
  try {
    final lib = TailcatLibrary.open(libraryPath: libraryPath);
    final cmdPort = ReceivePort();
    readyPort.send(cmdPort.sendPort);
    cmdPort.listen((dynamic raw) {
      final (op, opId, payload, ackPort) =
          raw as (String, int, Object?, SendPort?);
      if (op == 'stop') {
        cmdPort.close();
        return;
      }
      try {
        if (op == 'write') {
          final data =
              (payload! as TransferableTypedData).materialize().asUint8List();
          lib.connWriteAll(connection: connHandle, data: data);
        } else if (op == 'close_write') {
          lib.connCloseWrite(connHandle);
        }
        ackPort?.send((opId, null));
      } on TailcatApiException catch (e) {
        ackPort?.send((opId, e.message));
      } catch (e) {
        ackPort?.send((opId, e.toString()));
      }
    });
  } catch (e) {
    readyPort.send('writer init failed: $e');
  }
}
