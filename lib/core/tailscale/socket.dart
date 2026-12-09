import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/tailscale/engine.dart';

/// An [SSHSocket] tunnelled over a userspace Tailscale [TailscaleConn].
final class TailscaleSocket implements SSHSocket {
  TailscaleSocket(
    this._conn, {
    required this.accountLabel,
    required this.target,
  }) : _sink = _TailscaleSink(_conn);

  final TailscaleConn _conn;
  final String accountLabel;
  final String target;
  final _TailscaleSink _sink;

  @override
  Stream<Uint8List> get stream => _conn.stream;

  @override
  StreamSink<List<int>> get sink => _sink;

  @override
  Future<void> close() => _conn.close();

  @override
  Future<void> get done => _conn.done;

  @override
  void destroy() => _conn.destroy();

  @override
  Future<void> flush() => _conn.flush();

  @override
  String toString() => 'TailscaleSocket($accountLabel -> $target)';
}

final class _TailscaleSink implements StreamSink<List<int>> {
  _TailscaleSink(this._conn);

  final TailscaleConn _conn;

  @override
  void add(List<int> event) {
    final bytes = event is Uint8List ? event : Uint8List.fromList(event);
    unawaited(_conn.write(bytes).catchError((Object _) => _conn.destroy()));
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    _conn.destroy();
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
      await _conn.write(bytes);
    }
  }

  @override
  Future<void> close() => _conn.close();

  @override
  Future<void> get done => _conn.done;
}

/// Bridges a [TailscaleConn] onto a loopback `dart:io` [Socket] pair so
/// `HttpClient.connectionFactory` and `SecureSocket.secure` (which only wrap
/// `dart:io` sockets) can talk to a Monitor HTTP agent over userspace Tailscale.
///
/// The ephemeral loopback listener accepts only the socket this side connected
/// (matched by local port) and closes immediately, mirroring
/// `ServerTcpDialer._socketPair`.
Future<Socket> bridgeTailscaleConnToSocket(
  TailscaleConn conn, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  ServerSocket? listener;
  StreamIterator<Socket>? accepted;
  Socket? near;
  try {
    final deadline = DateTime.now().add(timeout);
    Duration remaining() {
      final left = deadline.difference(DateTime.now());
      return left.isNegative ? Duration.zero : left;
    }

    listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    accepted = StreamIterator(listener);
    final firstAccept = accepted.moveNext()..ignore();
    near = await Socket.connect(
      listener.address,
      listener.port,
      timeout: remaining(),
    );
    Socket? far;
    var next = firstAccept;
    while (far == null) {
      if (!await next.timeout(remaining())) {
        throw const SocketException('Loopback listener closed');
      }
      final candidate = accepted.current;
      if (candidate.remotePort == near.port &&
          candidate.remoteAddress.isLoopback) {
        far = candidate;
      } else {
        candidate.destroy();
        next = accepted.moveNext()..ignore();
      }
    }

    final bridged = far;
    bridged.setOption(SocketOption.tcpNoDelay, true);
    near.setOption(SocketOption.tcpNoDelay, true);

    late final StreamSubscription<Uint8List> fromTs;
    late final StreamSubscription<Uint8List> fromSock;
    var tornDown = false;
    var tsDone = false;
    var sockDone = false;
    void teardown() {
      if (tornDown) return;
      tornDown = true;
      unawaited(fromTs.cancel());
      unawaited(fromSock.cancel());
      bridged.destroy();
      conn.destroy();
    }

    void maybeTeardown() {
      if (tsDone && sockDone) teardown();
    }

    // Apply backpressure only when buffered bytes reach the high-water mark
    // instead of pausing and flushing on every single TCP chunk.
    const flushHighWaterBytes = 256 * 1024;
    var pendingFlushBytes = 0;

    fromTs = conn.stream.listen(
      (chunk) {
        try {
          bridged.add(chunk);
          pendingFlushBytes += chunk.length;
          if (pendingFlushBytes >= flushHighWaterBytes) {
            pendingFlushBytes = 0;
            fromTs.pause(
              bridged.flush().then<void>(
                (_) {},
                onError: (Object _) => teardown(),
              ),
            );
          }
        } catch (_) {
          teardown();
        }
      },
      onError: (_) => teardown(),
      onDone: () {
        tsDone = true;
        unawaited(
          bridged.close().catchError((Object _) {}).whenComplete(maybeTeardown),
        );
      },
      cancelOnError: true,
    );

    fromSock = bridged.listen(
      (chunk) {
        fromSock.pause(
          conn.write(chunk).then<void>(
            (_) {},
            onError: (Object _) => teardown(),
          ),
        );
      },
      onError: (_) => teardown(),
      onDone: () {
        sockDone = true;
        unawaited(
          conn.closeWrite().then<void>(
            (_) => maybeTeardown(),
            onError: (Object _) => teardown(),
          ),
        );
      },
      cancelOnError: true,
    );

    unawaited(conn.done.catchError((Object _) => teardown()));
    unawaited(bridged.done.catchError((Object _) => teardown()));
    return near;
  } catch (_) {
    near?.destroy();
    conn.destroy();
    rethrow;
  } finally {
    await accepted?.cancel();
    await listener?.close();
  }
}
