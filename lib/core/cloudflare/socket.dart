import 'dart:async';
import 'dart:typed_data';

import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';

/// Minimal stream interface implemented by [FfiCloudflareStreamBackend] and
/// test fakes so [CloudflareTunnelTransport] can be unit-tested without FFI.
abstract interface class CloudflareStreamBackend {
  Future<Uint8List?> readChunk();
  Future<void> write(List<int> data);
  Future<void> flush();
  void close();
}

/// Production backend backed by FRB's opaque [CloudflareTunnelSession].
final class FfiCloudflareStreamBackend implements CloudflareStreamBackend {
  FfiCloudflareStreamBackend(this._session);

  final CloudflareTunnelSession _session;

  @override
  Future<Uint8List?> readChunk() => _session.readChunk();

  @override
  Future<void> write(List<int> data) => _session.write(data: data);

  @override
  Future<void> flush() => _session.flush();

  @override
  void close() => _session.close();
}

/// Bidirectional [RouteTransport] over a Cloudflare Tunnel WebSocket stream.
///
/// Preserves outbound write ordering via a serialized write chain, respects
/// listener pause/resume backpressure on inbound chunks, and exposes accurate
/// WebSocket close semantics (`halfClose == false`).
final class CloudflareTunnelTransport implements RouteTransport {
  CloudflareTunnelTransport(
    this._backend, {
    required this.host,
  }) {
    _controller = StreamController<Uint8List>(
      onListen: _startPump,
      onPause: () {
        _paused = true;
      },
      onResume: () {
        _paused = false;
        _resumeGate?.complete();
        _resumeGate = null;
      },
      onCancel: destroy,
    );
    _sink = _CloudflareSink(this);
  }

  final CloudflareStreamBackend _backend;
  final String host;
  late final StreamController<Uint8List> _controller;
  late final _CloudflareSink _sink;
  final Completer<void> _done = Completer<void>();

  var _pumpStarted = false;
  var _paused = false;
  Completer<void>? _resumeGate;
  var _closed = false;
  Future<void> _writeChain = Future<void>.value();

  /// The first outbound failure; every later write and flush reports it.
  (Object, StackTrace)? _writeError;

  /// How long [closeWrite] lets queued writes drain before it closes the
  /// tunnel anyway: a write the peer never reads would otherwise hold it open.
  static const closeWriteDrain = Duration(seconds: 2);

  CloudflareAccessErr get _closedErr =>
      CloudflareAccessErr(type: CloudflareAccessErrType.closed, host: host);

  /// Throws the first outbound failure, recording a close as one when
  /// nothing failed before: bytes accepted and never sent are a failure too.
  Never _throwWriteFailure() {
    final (error, stack) = _writeError ??= (_closedErr, StackTrace.current);
    Error.throwWithStackTrace(error, stack);
  }

  /// Records an outbound failure, reports it on [stream] (a normal EOF would
  /// read as the peer finishing) and tears the tunnel down.
  void _failWrite(Object error, StackTrace stack) {
    if (_closed) return;
    _writeError ??= (error, stack);
    if (!_controller.isClosed) _controller.addError(error, stack);
    destroy();
  }

  void _startPump() {
    if (_pumpStarted) return;
    _pumpStarted = true;
    unawaited(_pumpLoop());
  }

  Future<void> _pumpLoop() async {
    try {
      while (!_closed) {
        if (_paused) {
          final gate = _resumeGate ??= Completer<void>();
          await gate.future;
          if (_closed) break;
        }
        final chunk = await _backend.readChunk();
        if (_closed || chunk == null) break;
        if (chunk.isNotEmpty && !_controller.isClosed) {
          _controller.add(chunk);
        }
      }
    } on CloudflareBridgeError catch (e, s) {
      if (!_closed && !_controller.isClosed) {
        _controller.addError(CloudflareAccessErr.fromBridge(e, host: host), s);
      }
    } catch (e, s) {
      if (!_closed && !_controller.isClosed) {
        _controller.addError(e, s);
      }
    } finally {
      _finish();
    }
  }

  Future<void> _enqueueWrite(List<int> data) {
    if (_closed) {
      return Future<void>.error(_writeError?.$1 ?? _closedErr);
    }
    // Always copy so caller buffer reuse before the queued write runs cannot
    // corrupt outbound frames.
    final bytes = Uint8List.fromList(data);
    final next = _writeChain.then((_) async {
      // Accepted but never sent: the caller hears so.
      if (_closed) _throwWriteFailure();
      try {
        await _backend.write(bytes);
      } on CloudflareBridgeError catch (e, s) {
        if (_closed) _throwWriteFailure();
        final err = CloudflareAccessErr.fromBridge(e, host: host);
        _failWrite(err, s);
        Error.throwWithStackTrace(err, s);
      } catch (e, s) {
        if (_closed) _throwWriteFailure();
        _failWrite(e, s);
        rethrow;
      }
    });
    _writeChain = next.catchError((Object _) {});
    return next;
  }

  void _finish() {
    if (!_closed) {
      _closed = true;
      _backend.close();
    }
    if (_resumeGate != null && !_resumeGate!.isCompleted) {
      _resumeGate!.complete();
      _resumeGate = null;
    }
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  @override
  Stream<Uint8List> get stream => _controller.stream;

  @override
  StreamSink<List<int>> get sink => _sink;

  @override
  Future<void> get done => _done.future;

  // WebSocket close terminates both directions.
  @override
  bool get halfClose => false;

  @override
  String? get remoteIp => null;

  @override
  Future<void> flush() async {
    await _writeChain;
    if (_writeError != null) _throwWriteFailure();
    if (_closed) return;
    try {
      await _backend.flush();
    } catch (e, s) {
      // A write that failed meanwhile is the failure to report.
      if (_writeError != null) _throwWriteFailure();
      if (_closed) return;
      final err = e is CloudflareBridgeError
          ? CloudflareAccessErr.fromBridge(e, host: host)
          : e;
      _failWrite(err, s);
      Error.throwWithStackTrace(err, s);
    }
  }

  @override
  Future<void> closeWrite() async {
    try {
      await flush().timeout(closeWriteDrain);
    } catch (_) {
      // A failure is already on [stream]; a timeout closes regardless.
    }
    destroy();
  }

  @override
  void destroy() {
    if (_closed) return;
    _closed = true;
    _backend.close();
    _finish();
  }

  @override
  String toString() => 'CloudflareTunnelTransport($host)';
}

final class _CloudflareSink implements StreamSink<List<int>> {
  _CloudflareSink(this._transport);

  final CloudflareTunnelTransport _transport;

  @override
  void add(List<int> event) {
    if (event.isEmpty) return;
    // A failure is reported on the transport's stream and by flush.
    unawaited(_transport._enqueueWrite(event).catchError((Object _) {}));
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _transport.destroy();
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      if (chunk.isEmpty) continue;
      await _transport._enqueueWrite(chunk);
    }
  }

  @override
  Future<void> close() => _transport.closeWrite();

  @override
  Future<void> get done => _transport.done;
}
