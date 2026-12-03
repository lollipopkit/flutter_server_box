import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/ssh/tailcat_ffi.dart';
import 'package:server_box/data/model/app/error.dart';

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
    required this._readerPort,
    required this._writerSendPort,
    required this._writerExitPort,
  }) {
    _readerSub = _readerPort.listen(_onReaderMessage);
    _outgoing.stream.listen(
      _enqueueWrite,
      onDone: _onOutgoingDone,
      cancelOnError: true,
    );
  }

  static const _readChunkSize = 32 * 1024;
  static const _drainTimeout = Duration(milliseconds: 500);
  static const _writeCloseTimeout = Duration(seconds: 2);

  final int _clientHandle;
  final int _connHandle;
  final int _port;
  final String? _libraryPath;
  final ReceivePort _readerPort;
  final SendPort _writerSendPort;
  final ReceivePort _writerExitPort;

  final _incoming = StreamController<Uint8List>();
  final _outgoing = StreamController<List<int>>();
  final _done = Completer<void>();

  StreamSubscription<dynamic>? _readerSub;
  Future<void> _writeChain = Future<void>.value();
  Future<void>? _closeFuture;
  bool _tearingDown = false;
  bool _closed = false;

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
        unawaited(_closeHandlesOffThread(
          libraryPath: libraryPath,
          connHandle: 0,
          clientHandle: toClose,
          drain: false,
        ));
      }
      throw SSHErr(
        type: SSHErrType.connect,
        message: _sanitizeError(e, trimmedAddr, port),
      );
    } catch (e) {
      if (clientHandle != 0) {
        final toClose = clientHandle;
        clientHandle = 0;
        unawaited(_closeHandlesOffThread(
          libraryPath: libraryPath,
          connHandle: 0,
          clientHandle: toClose,
          drain: false,
        ));
      }
      if (e is SSHErr) rethrow;
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Tailcat connect failed on port $port: $e',
      );
    } finally {
      if (dialToken != 0) {
        lib.closeHandle(dialToken);
      }
    }

    final readerPort = ReceivePort();
    final writerReady = ReceivePort();
    final writerExitPort = ReceivePort();
    try {
      await Isolate.spawn(
        _readerIsolateEntry,
        (connHandle, libraryPath, readerPort.sendPort),
        debugName: 'tailcat-reader-$port',
      );
      await Isolate.spawn(
        _writerIsolateEntry,
        (connHandle, libraryPath, writerReady.sendPort),
        onExit: writerExitPort.sendPort,
        debugName: 'tailcat-writer-$port',
      );
      final writerSendPort = await writerReady.first as SendPort;
      writerReady.close();

      return TailcatSocket._(
        clientHandle: clientHandle,
        connHandle: connHandle,
        port: port,
        libraryPath: libraryPath,
        readerPort: readerPort,
        writerSendPort: writerSendPort,
        writerExitPort: writerExitPort,
      );
    } catch (e) {
      readerPort.close();
      writerReady.close();
      writerExitPort.close();
      await _closeHandlesOffThread(
        libraryPath: libraryPath,
        connHandle: connHandle,
        clientHandle: clientHandle,
        drain: false,
      );
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Failed to start Tailcat I/O workers: $e',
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
    if (message is String && !_tearingDown && !_incoming.isClosed) {
      _incoming.addError(
        SSHErr(type: SSHErrType.connect, message: 'Tailcat read failed: $message'),
      );
    }
    // `null` (EOF/closed) or error terminates the reader loop.
    unawaited(_finish(drain: false));
  }

  void _enqueueWrite(List<int> data) {
    if (_closed || _tearingDown || data.isEmpty) return;
    final bytes = data is Uint8List ? data : Uint8List.fromList(data);
    _writeChain = _writeChain.then((_) async {
      if (_closed || _tearingDown) return;
      final ack = ReceivePort();
      try {
        _writerSendPort.send((
          'write',
          TransferableTypedData.fromList([bytes]),
          ack.sendPort,
        ));
        final err = await ack.first;
        if (err is String && !_tearingDown && !_incoming.isClosed) {
          _incoming.addError(
            SSHErr(type: SSHErrType.connect, message: 'Tailcat write failed: $err'),
          );
          unawaited(_finish(drain: false));
        }
      } finally {
        ack.close();
      }
    });
  }

  void _onOutgoingDone() {
    if (_closed || _tearingDown) return;
    _writeChain = _writeChain.then((_) async {
      if (_closed || _tearingDown) return;
      final ack = ReceivePort();
      try {
        _writerSendPort.send(('close_write', null, ack.sendPort));
        await ack.first.timeout(_writeCloseTimeout, onTimeout: () => null);
      } finally {
        ack.close();
      }
    });
  }

  @override
  Stream<Uint8List> get stream => _incoming.stream;

  @override
  StreamSink<List<int>> get sink => _outgoing.sink;

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> flush() => _writeChain;

  @override
  Future<void> close() => _finish(drain: true);

  @override
  void destroy() {
    unawaited(_finish(drain: false));
  }

  Future<void> _finish({required bool drain}) {
    return _closeFuture ??= _runFinish(drain: drain);
  }

  Future<void> _runFinish({required bool drain}) async {
    _tearingDown = true;
    if (drain) {
      try {
        await _writeChain.timeout(_writeCloseTimeout);
      } catch (_) {}
      final ack = ReceivePort();
      try {
        _writerSendPort.send(('close_write', null, ack.sendPort));
        await ack.first.timeout(_writeCloseTimeout, onTimeout: () => null);
      } catch (_) {
      } finally {
        ack.close();
      }
    }

    // Stop accepting further writes and retire the native handles off the UI
    // isolate. Closing the connection immediately interrupts the reader loop.
    try {
      _writerSendPort.send(('stop', null, null));
    } catch (_) {}

    await _closeHandlesOffThread(
      libraryPath: _libraryPath,
      connHandle: _connHandle,
      clientHandle: _clientHandle,
      drain: drain,
    );

    _closed = true;
    await _readerSub?.cancel();
    _readerPort.close();
    _writerExitPort.close();
    if (!_incoming.isClosed) {
      unawaited(_incoming.close());
    }
    if (!_outgoing.isClosed) {
      unawaited(_outgoing.close());
    }
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  static Future<void> _closeHandlesOffThread({
    required String? libraryPath,
    required int connHandle,
    required int clientHandle,
    required bool drain,
  }) async {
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
  final lib = TailcatLibrary.open(libraryPath: libraryPath);
  final buf = lib.allocateBuffer(TailcatSocket._readChunkSize);
  try {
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
    lib.freeBuffer(buf);
  }
}

void _writerIsolateEntry((int, String?, SendPort) args) {
  final (connHandle, libraryPath, readyPort) = args;
  final lib = TailcatLibrary.open(libraryPath: libraryPath);
  final cmdPort = ReceivePort();
  readyPort.send(cmdPort.sendPort);
  cmdPort.listen((dynamic raw) {
    final (op, payload, ackPort) = raw as (String, Object?, SendPort?);
    if (op == 'stop') {
      cmdPort.close();
      return;
    }
    try {
      if (op == 'write') {
        final data = (payload! as TransferableTypedData).materialize().asUint8List();
        lib.connWriteAll(connection: connHandle, data: data);
      } else if (op == 'close_write') {
        lib.connCloseWrite(connHandle);
      }
      ackPort?.send(null);
    } on TailcatApiException catch (e) {
      ackPort?.send(e.message);
    } catch (e) {
      ackPort?.send(e.toString());
    }
  });
}
