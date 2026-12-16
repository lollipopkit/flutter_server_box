import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/monitor/ws_frames.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/local_tunnel.dart';
import 'package:server_box/data/model/app/error.dart';

/// A TCP connection carried by a `monitor` agent's relay.
///
/// What a monitor-only server has instead of an SSH direct-tcpip channel. An
/// agent is an HTTP API and has no socket this app can point anywhere, so
/// `MonitorHttpCapabilities` answers no to `byteStream` — this is the endpoint
/// that answers yes to `tcpRelay`, and a remote desktop session is what needs
/// it. See `monitor/src/api/ws/stream.rs`.
///
/// The pair with `SshTunnelChannel` is deliberate: `SshLocalTunnel.bindWithDialer`
/// takes a dialer, and both transports produce one, so the local loopback a
/// session connects to is built the same way whichever is underneath.
///
/// # Wire format
///
/// One socket is one connection. Text frames are control JSON — the request
/// first, `{"type":"open","host":..,"port":..}` — or `{"type":"accept",
/// "id":..}` for a connection the agent's listener took, see [accept] — then
/// `ready`, `error` or `exit`; and Binary frames are the bytes of the
/// connection, both ways.
class MonitorTunnelChannel implements SshTunnelChannel {
  MonitorTunnelChannel._(this._socket, {required this.halfClose});

  final WebSocket _socket;

  /// Whether this relay negotiated `halfClose: true` (`stream_half_close`,
  /// PR #2117). When false (older agents), [closeWrite] closes both directions.
  final bool halfClose;

  late final StreamController<List<int>> _data = StreamController<List<int>>(
    onPause: () => _socketSub?.pause(),
    onResume: () => _socketSub?.resume(),
  );
  final _ready = Completer<void>();
  final _done = Completer<void>();
  final _closed = Completer<void>();

  StreamSubscription<dynamic>? _socketSub;
  Completer<void>? _outDrain;

  bool _finished = false;
  Object? _failureError;
  StackTrace? _failureStack;
  Future<void>? _closeWriteFuture;
  bool _localEofSent = false;
  bool _remoteEof = false;
  bool _remoteExit = false;

  /// Completes when the relay channel finishes.
  Future<void> get done => _done.future;

  /// Completes once the underlying WebSocket close (including queued outbound
  /// frames such as `eof`) has finished.
  Future<void> get closed => _closed.future;

  /// Waits until the outbound WebSocket stream can accept more frames (or the
  /// channel finishes), applying backpressure for chunked writers.
  Future<void> flush() {
    if (_finished) {
      final err = _failureError;
      if (err != null) return Future<void>.error(err, _failureStack);
      return Future<void>.value();
    }
    final out = _out;
    if (out == null || out.isClosed || !out.hasListener || !out.isPaused) {
      return Future<void>.value();
    }
    return (_outDrain ??= Completer<void>()).future;
  }

  /// The Binary frames out, bound to the socket once (`addStream`): the one
  /// way into a dart:io WebSocket that is paced by the connection. `add`
  /// queues without limit — a 2 GiB upload was read into memory as fast as
  /// the disk gave it, and a cancel left what was queued still going out.
  StreamController<List<int>>? _out;
  Future<void>? _bound;

  /// What [_DirectSink.addStream] is reading: paused while [_out] is.
  StreamSubscription<List<int>>? _source;

  /// The future [_addStream] handed out for [_source], completed by [_finish]
  /// when it cancels the read: a cancelled subscription reports neither done
  /// nor an error, and the pipe waiting on it — `SshTunnelBridge` — would wait
  /// forever, holding up the tunnel's close.
  Completer<void>? _sourceDone;

  /// The socket's close, started once and awaited by [close].
  ///
  /// Held rather than called twice: `_finish` reaches the close from paths that
  /// cannot await it, and [close] has to be able to wait for that same close
  /// rather than start a second one.
  Future<void>? _closing;

  /// Dials [remoteHost]:[remotePort] from the agent and hands back the channel.
  ///
  /// The address travels on the socket rather than in the URL: it is the
  /// operator's own network, and there is no reason for it to be written into
  /// every access log between here and the agent.
  static Future<MonitorTunnelChannel> dial({
    required MonitorHttpClient client,
    required String remoteHost,
    required int remotePort,
    bool halfClose = false,
    Duration timeout = const Duration(seconds: 15),
  }) => _start(
    client,
    {
      'type': 'open',
      'host': remoteHost,
      'port': remotePort,
      if (halfClose) 'halfClose': true,
    },
    halfClose: halfClose,
    timeout: timeout,
  );

  /// Takes over the connection the agent's listener announced as [id] — see
  /// `MonitorRemoteListener` — and hands back the channel.
  static Future<MonitorTunnelChannel> accept({
    required MonitorHttpClient client,
    required String id,
    bool halfClose = false,
    Duration timeout = const Duration(seconds: 15),
  }) => _start(
    client,
    {
      'type': 'accept',
      'id': id,
      if (halfClose) 'halfClose': true,
    },
    halfClose: halfClose,
    timeout: timeout,
  );

  /// Opens the relay, says which connection it is for, and waits for `ready`.
  static Future<MonitorTunnelChannel> _start(
    MonitorHttpClient client,
    Map<String, Object> request, {
    required bool halfClose,
    required Duration timeout,
  }) async {
    final socket = await client.openStream(timeout: timeout);
    return attachWebSocket(
      socket,
      request,
      halfClose: halfClose,
      timeout: timeout,
    );
  }

  /// Attaches [MonitorTunnelChannel] to an already-opened relay [WebSocket]
  /// (used by [_start] and unit tests exercising half-close frames directly).
  static Future<MonitorTunnelChannel> attachWebSocket(
    WebSocket socket,
    Map<String, Object> request, {
    bool halfClose = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final channel = MonitorTunnelChannel._(socket, halfClose: halfClose);
    channel._listen();
    socket.add(jsonEncode(request));
    try {
      await channel._ready.future.timeout(
        timeout,
        onTimeout: () {
          channel.close();
          throw const MonitorHttpErr(
            type: MonitorHttpErrType.net,
            message: 'The Monitor did not open the connection in time',
          );
        },
      );
    } catch (_) {
      await channel.close();
      rethrow;
    }
    return channel;
  }

  @override
  Stream<List<int>> get stream => _data.stream;

  /// Shuts down only the outbound write half when [halfClose] was negotiated
  /// (flushing queued binary frames, then sending `{"type":"eof"}` while
  /// keeping [stream] open for the peer's remaining response). Against older
  /// agents (`halfClose == false`), closes both directions.
  Future<void> closeWrite() => _closeWriteFuture ??= _doCloseWrite();

  Future<void> _doCloseWrite() async {
    if (_finished) {
      final err = _failureError;
      if (err != null) {
        Error.throwWithStackTrace(err, _failureStack ?? StackTrace.current);
      }
      return;
    }
    if (!halfClose) {
      await close();
      return;
    }
    final out = _out;
    if (out != null && !out.isClosed) {
      await out.close();
    }
    try {
      await _bound;
    } catch (_) {}
    if (_finished) {
      final err = _failureError;
      if (err != null) {
        Error.throwWithStackTrace(err, _failureStack ?? StackTrace.current);
      }
      return;
    }
    try {
      _socket.add(jsonEncode(const {'type': 'eof'}));
      _localEofSent = true;
    } catch (e, s) {
      _finish(e, s);
      rethrow;
    }
    if (_remoteEof) {
      _finish();
    }
  }

  /// Nothing buffered: a remote desktop's frames are sent as they are produced,
  /// and the shell's habit of queueing a paste would only make a stalled link
  /// hold stale input.
  @override
  StreamSink<List<int>> get sink => _DirectSink(_write, _addStream);

  /// Ends it at once — nothing more is read or written — and waits a little
  /// for the socket to close behind it, not for a stalled link to drain.
  @override
  Future<void> close() async {
    _finish();
    await _closing?.timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  /// Ends the connection: the stream ends, a waiting handshake is refused, and
  /// the socket is closed.
  ///
  /// One place rather than two, because every path here means the same thing —
  /// the agent said `error` or `exit`, the socket errored or closed, or a write
  /// failed — and a path that only stopped feeding the stream left the socket
  /// open, with the agent still holding a connection nothing was reading.
  void _finish([Object? error, StackTrace? stackTrace]) {
    if (_finished) return;
    _finished = true;
    if (error != null) {
      _failureError = error;
      _failureStack = stackTrace;
    }
    // Deliver mid-stream errors (after `ready` completed) so consumers such as
    // `LoopbackSocketBridge` abort instead of treating a truncated relay as a
    // clean EOF. Pre-ready errors are reported through `_ready` alone so an
    // unlistened `_data` stream never emits an unhandled error.
    if (error != null && _ready.isCompleted && !_data.isClosed) {
      _data.addError(error, stackTrace);
    }
    // Not awaited: this runs from `onDone` and from a failing write, neither of
    // which has anywhere to await it. A single-subscription controller's
    // `close()` future only completes once the stream has been listened to and
    // drained, and a connection that was opened and abandoned has no listener —
    // which hung every teardown waiting on it. Readers still see the stream end.
    if (!_data.isClosed) unawaited(_data.close());
    // What was still to be read is not: a cancelled upload stops here, with
    // at most a frame or two queued behind it.
    unawaited(_socketSub?.cancel());
    _socketSub = null;
    unawaited(_source?.cancel());
    _source = null;
    final sourceDone = _sourceDone;
    _sourceDone = null;
    if (sourceDone != null && !sourceDone.isCompleted) {
      if (error != null) {
        sourceDone.completeError(error, stackTrace);
      } else {
        sourceDone.complete();
      }
    }
    final outDrain = _outDrain;
    _outDrain = null;
    if (outDrain != null && !outDrain.isCompleted) {
      if (error != null) {
        outDrain.completeError(error, stackTrace);
      } else {
        outDrain.complete();
      }
    }
    final out = _out;
    if (out != null && !out.isClosed) unawaited(out.close());
    // A WebSocket cannot close while bound, and dart:io has no way to abort
    // one: what was already queued — a frame or two here, the agent's own
    // bounded queue behind it — goes out at the link's pace first. A link
    // that is gone ends the bind with its error.
    _closing ??= () async {
      try {
        await _bound;
        await _socket.close();
      } catch (_) {
      } finally {
        if (!_closed.isCompleted) _closed.complete();
      }
    }();
    if (!_ready.isCompleted) {
      // A close before `ready` is the failure this channel reports; a caller
      // waiting on the handshake must not be left waiting for a socket that
      // has already gone.
      _ready.completeError(
        const MonitorHttpErr(
          type: MonitorHttpErrType.net,
          message: 'The Monitor closed the connection',
        ),
      );
    }
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  void _listen() {
    _socketSub = _socket.listen(
      _onFrame,
      onError: (Object e, StackTrace s) {
        Loggers.app.warning('Monitor stream socket error', e, s);
        _finish(e, s);
      },
      onDone: () {
        // The agent always sends `exit` (or `eof` in half-close) on a clean
        // shutdown. A WebSocket ending after `ready` without `exit` (and with
        // either direction still open) means the link was truncated mid-stream.
        if (!_finished &&
            _ready.isCompleted &&
            !_remoteExit &&
            (!_remoteEof || !_localEofSent)) {
          _finish(
            const MonitorHttpErr(
              type: MonitorHttpErrType.net,
              message: 'The Monitor connection ended unexpectedly',
            ),
            StackTrace.current,
          );
        } else {
          _finish();
        }
      },
      cancelOnError: true,
    );
  }

  void _onFrame(dynamic event) {
    if (event is List<int>) {
      if (!_data.isClosed) {
        _data.add(event is Uint8List ? event : Uint8List.fromList(event));
      }
      return;
    }
    if (event is! String) {
      Loggers.app.warning('Monitor stream sent an unexpected frame');
      return;
    }
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(event) as Map<String, dynamic>;
    } catch (e) {
      Loggers.app.warning('Monitor stream sent malformed control JSON', e);
      return;
    }
    switch (msg['type']) {
      case 'ready':
        if (!_ready.isCompleted) _ready.complete();
      case 'error':
        final message = msg['message'] as String? ?? 'Stream error';
        final err = MonitorHttpErr(
          type: switch (msg['code']) {
            'connect_failed' => MonitorHttpErrType.targetUnreachable,
            'forbidden' => MonitorHttpErrType.relayForbidden,
            _ => MonitorHttpErrType.net,
          },
          message: message,
        );
        if (!_ready.isCompleted) {
          _ready.completeError(err);
          _finish();
        } else {
          Loggers.app.warning('Monitor stream error: $message');
          _finish(err);
        }
      case 'eof':
        // Target closed its write side: finish the read stream without cutting
        // off our outbound writes (when halfClose was negotiated).
        _remoteEof = true;
        if (!_data.isClosed) unawaited(_data.close());
        if (!halfClose || _localEofSent) {
          _finish();
        }
      case 'exit':
        _remoteExit = true;
        _finish();
      default:
        // `pong` and anything a later agent adds. Unknown control frames are
        // ignored rather than treated as a failure: the bytes are the
        // connection, and this side has nothing to negotiate.
        break;
    }
  }

  /// [_out], made and bound on the first write — after the `open` request,
  /// which went straight to the socket.
  StreamController<List<int>> _outgoing() {
    final existing = _out;
    if (existing != null) return existing;
    final out = StreamController<List<int>>(
      onPause: () => _source?.pause(),
      onResume: () {
        _source?.resume();
        final drain = _outDrain;
        _outDrain = null;
        if (drain != null && !drain.isCompleted) drain.complete();
      },
    );
    _out = out;
    _bound = _socket.addStream(out.stream).catchError((Object e, StackTrace s) {
      Loggers.app.warning('Monitor stream write failed', e, s);
      _finish(e, s);
    });
    return out;
  }

  void _write(List<int> data) {
    if (_finished) {
      final err = _failureError;
      if (err != null) {
        Error.throwWithStackTrace(err, _failureStack ?? StackTrace.current);
      }
      return;
    }
    if (_closeWriteFuture != null || data.isEmpty) return;
    final out = _outgoing();
    if (out.isClosed) return;
    monitorWsFrames(data).forEach(out.add);
  }

  /// Reads [stream] into the connection no faster than the connection takes
  /// it: paused whenever [_out] is.
  Future<void> _addStream(Stream<List<int>> stream) {
    if (_finished) {
      final err = _failureError;
      if (err != null) return Future<void>.error(err, _failureStack);
      return Future<void>.value();
    }
    final out = _outgoing();
    final done = Completer<void>();
    late final StreamSubscription<List<int>> sub;
    sub = stream.listen(
      (data) {
        try {
          _write(data);
        } catch (e, s) {
          if (!done.isCompleted) done.completeError(e, s);
          unawaited(sub.cancel());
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
    _source = sub;
    _sourceDone = done;
    // Held back from the start only by a connection that is: a controller
    // with no listener yet also reads as paused, and the socket's listening
    // is `onListen`, which would never resume it.
    if (out.hasListener && out.isPaused) sub.pause();
    return done.future.whenComplete(() {
      if (identical(_source, sub)) _source = null;
      if (identical(_sourceDone, done)) _sourceDone = null;
    });
  }
}

/// Writes straight to the socket, one frame per `add`.
///
/// `IOSink`-shaped rather than a controller, because there is nothing to
/// buffer for: a websocket frame either goes or the connection has failed, and
/// pretending otherwise would make the failure arrive late.
class _DirectSink implements StreamSink<List<int>> {
  _DirectSink(this._write, this._addStream);

  final void Function(List<int>) _write;
  final Future<void> Function(Stream<List<int>>) _addStream;

  @override
  void add(List<int> event) => _write(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      Loggers.app.warning('Monitor stream sink error', error, stackTrace);

  /// Paced by the connection — see [MonitorTunnelChannel._out].
  @override
  Future<void> addStream(Stream<List<int>> stream) => _addStream(stream);

  @override
  Future<void> close() async {}

  @override
  Future<void> get done => Future<void>.value();
}

/// Adapts [MonitorTunnelChannel] into a [RouteTransport] with accurate
/// half-close semantics and optional hop-lease teardown (#2107).
final class MonitorTunnelRouteTransport implements RouteTransport {
  MonitorTunnelRouteTransport(
    this._channel, {
    this.onDestroy,
  }) : _stream = _channel.stream.map(
         (chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk),
       ) {
    unawaited(_channel.closed.whenComplete(_releaseOnce).catchError((_) {}));
  }

  final MonitorTunnelChannel _channel;
  final Stream<Uint8List> _stream;
  final void Function()? onDestroy;
  var _released = false;

  void _releaseOnce() {
    if (_released) return;
    _released = true;
    onDestroy?.call();
  }

  @override
  String? get remoteIp => null;

  @override
  bool get halfClose => _channel.halfClose;

  @override
  Stream<Uint8List> get stream => _stream;

  @override
  StreamSink<List<int>> get sink => _channel.sink;

  @override
  Future<void> get done => _channel.done;

  @override
  Future<void> closeWrite() => _channel.closeWrite();

  @override
  Future<void> flush() => _channel.flush();

  @override
  void destroy() {
    unawaited(_channel.close().whenComplete(_releaseOnce));
  }
}
