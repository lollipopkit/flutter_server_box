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
      return Future<void>.error(
        CloudflareAccessErr(
          type: CloudflareAccessErrType.closed,
          message: 'Cloudflare tunnel closed',
          host: host,
        ),
      );
    }
    // Always copy so caller buffer reuse before the queued write runs cannot
    // corrupt outbound frames.
    final bytes = Uint8List.fromList(data);
    final next = _writeChain.then((_) async {
      if (_closed) return;
      try {
        await _backend.write(bytes);
      } on CloudflareBridgeError catch (e) {
        if (_closed) return;
        destroy();
        throw CloudflareAccessErr.fromBridge(e, host: host);
      } catch (_) {
        if (_closed) return;
        destroy();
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
    if (_closed) return;
    try {
      await _backend.flush();
    } on CloudflareBridgeError catch (e) {
      if (_closed) return;
      throw CloudflareAccessErr.fromBridge(e, host: host);
    }
  }

  @override
  Future<void> closeWrite() async {
    try {
      await flush();
    } catch (_) {}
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
    unawaited(
      _transport._enqueueWrite(event).catchError((Object _) {
        _transport.destroy();
      }),
    );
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
