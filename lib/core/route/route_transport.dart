import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/core/ssh/half_close.dart';
import 'package:server_box/core/ssh/local_tunnel.dart';

/// Bidirectional byte stream produced by a `NodeDialer` (#2107).
///
/// Unifies direct TCP sockets, SSH `direct-tcpip` channels, SOCKS5/HTTP CONNECT
/// tunnels, Tailscale / Tailcat streams, ProxyCommand stdio, and Monitor
/// `/stream/ws` relays under one transport contract with explicit half-close
/// semantics and lease teardown.
abstract interface class RouteTransport {
  /// Incoming bytes from the remote peer.
  Stream<Uint8List> get stream;

  /// Outgoing bytes toward the remote peer.
  StreamSink<List<int>> get sink;

  /// Completes when the transport closes or errors.
  Future<void> get done;

  /// Whether [closeWrite] shuts down only the outbound half while keeping
  /// [stream] open until the peer sends EOF.
  ///
  /// True for TCP, SSH channels, proxies, Tailscale, Tailcat, ProxyCommand,
  /// and Monitor relays advertising `stream_half_close`; false for older
  /// Monitor relays where closing the write side terminates both directions.
  bool get halfClose;

  /// Half-closes the outbound write direction when [halfClose] is true, or
  /// closes the whole transport otherwise.
  Future<void> closeWrite();

  /// Flushes buffered outbound writes if supported by the underlying stream.
  Future<void> flush();

  /// Aborts the transport immediately and releases any underlying hop leases.
  void destroy();

  /// Resolved peer IP for direct TCP transports (used by Mosh so UDP connects
  /// to the exact resolved address). Null for tunneled/relayed transports.
  String? get remoteIp => null;
}

/// Adapts any [RouteTransport] to dartssh2's [SSHSocket] interface while
/// preserving [remoteIp] for Mosh peer extraction.
final class RouteTransportSshSocket implements SSHSocket {
  RouteTransportSshSocket(this.transport, {this.label});

  final RouteTransport transport;
  final String? label;

  /// Exact remote IP when backed by a direct TCP socket.
  String? get remoteIp => transport.remoteIp;

  @override
  Stream<Uint8List> get stream => transport.stream;

  @override
  StreamSink<List<int>> get sink => transport.sink;

  @override
  Future<void> get done => transport.done;

  @override
  Future<void> close() => transport.closeWrite();

  @override
  void destroy() => transport.destroy();

  @override
  Future<void> flush() => transport.flush();

  @override
  String toString() => label ?? 'RouteTransportSshSocket(${remoteIp ?? 'tunneled'})';
}

/// Adapts any [RouteTransport] to [SshTunnelChannel] for `ServerTcpDialer` and
/// `SshLocalTunnel` reuse.
final class RouteTransportTunnelChannel implements SshTunnelChannel {
  RouteTransportTunnelChannel(this.transport);

  final RouteTransport transport;

  @override
  Stream<List<int>> get stream => transport.stream;

  @override
  StreamSink<List<int>> get sink => transport.sink;

  @override
  Future<void> close() async {
    transport.destroy();
  }
}

/// [RouteTransport] backed by a native `dart:io` [Socket] (direct TCP).
final class SocketRouteTransport implements RouteTransport {
  SocketRouteTransport(
    this._socket, {
    String? remoteIp,
    this.onDestroy,
  }) : _remoteIp = remoteIp ?? _tryRemoteIp(_socket) {
    if (onDestroy != null) {
      unawaited(
        _socket.done
            .whenComplete(() {
              _writeDone = true;
              _maybeRelease();
            })
            .catchError((_) {}),
      );
    }
  }

  final Socket _socket;
  final String? _remoteIp;
  final void Function()? onDestroy;
  var _readDone = false;
  var _writeDone = false;
  var _released = false;
  Stream<Uint8List>? _trackedStream;

  static String? _tryRemoteIp(Socket socket) {
    try {
      return socket.remoteAddress.address;
    } catch (_) {
      return null;
    }
  }

  void _maybeRelease() {
    if (_readDone && _writeDone) _releaseOnce();
  }

  void _releaseOnce() {
    if (_released) return;
    _released = true;
    onDestroy?.call();
  }

  @override
  String? get remoteIp => _remoteIp;

  @override
  bool get halfClose => true;

  @override
  Stream<Uint8List> get stream {
    if (onDestroy == null) return _socket;
    return _trackedStream ??= _socket.transform(
      StreamTransformer<Uint8List, Uint8List>.fromHandlers(
        handleData: (data, sink) => sink.add(data),
        handleError: (error, stackTrace, sink) {
          _readDone = true;
          _maybeRelease();
          sink.addError(error, stackTrace);
        },
        handleDone: (sink) {
          _readDone = true;
          _maybeRelease();
          sink.close();
        },
      ),
    );
  }

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> get done => _socket.done;

  @override
  Future<void> closeWrite() => _socket.close();

  @override
  Future<void> flush() => _socket.flush();

  @override
  void destroy() {
    _socket.destroy();
    _releaseOnce();
  }
}

/// [RouteTransport] backed by an existing [SSHSocket] (such as
/// `DirectSshSocket`, `SSHForwardChannel`, `TailscaleSocket`,
/// `ProxyCommandSocket`, or `OwningSocket`), with optional teardown callback
/// for releasing pooled hop leases.
///
/// Half-closes a [HalfClosableSshSocket] or an SSH channel (EOF); any other
/// socket closes both directions on [closeWrite].
final class SshSocketRouteTransport implements RouteTransport {
  SshSocketRouteTransport(
    this._socket, {
    String? remoteIp,
    this.onDestroy,
  }) : _remoteIp =
           remoteIp ??
           (_socket is DirectSshSocket
               ? _socket.remoteIp
               : _socket is RouteTransportSshSocket
               ? _socket.remoteIp
               : null) {
    if (onDestroy != null) {
      unawaited(
        _socket.done.whenComplete(_releaseOnce).catchError((_) {}),
      );
    }
  }

  final SSHSocket _socket;
  final String? _remoteIp;
  final void Function()? onDestroy;
  var _released = false;
  Future<void>? _writeCloseFuture;

  void _releaseOnce() {
    if (_released) return;
    _released = true;
    onDestroy?.call();
  }

  @override
  bool get halfClose =>
      _socket is HalfClosableSshSocket || _socket is SSHForwardChannel;

  @override
  String? get remoteIp => _remoteIp;

  @override
  Stream<Uint8List> get stream => _socket.stream;

  @override
  StreamSink<List<int>> get sink => _socket.sink;

  @override
  Future<void> get done => _socket.done;

  @override
  Future<void> closeWrite() => _writeCloseFuture ??= switch (_socket) {
    final HalfClosableSshSocket s => s.closeWrite(),
    // `SSHForwardChannel.close()` cancels its local stream consumer and fails
    // pending flush barriers immediately; flushing then closing `sink` drains
    // queued chunks through `_uploadLoop` before `SSH_MSG_CHANNEL_EOF`.
    final SSHForwardChannel s => _closeForwardWrite(s),
    final s => s.close(),
  };

  static Future<void> _closeForwardWrite(SSHForwardChannel channel) async {
    await channel.flush();
    await channel.sink.close();
  }

  @override
  Future<void> flush() => _socket.flush();

  @override
  void destroy() {
    try {
      _socket.destroy();
    } finally {
      _releaseOnce();
    }
  }
}
