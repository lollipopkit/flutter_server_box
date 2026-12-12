import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/route/loopback_bridge.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/half_close.dart';
import 'package:server_box/core/tailscale/engine.dart';

/// An [SSHSocket] tunnelled over a userspace Tailscale [TailscaleConn].
final class TailscaleSocket implements HalfClosableSshSocket {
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
  Future<void> closeWrite() => _conn.closeWrite();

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
/// Delegates to [LoopbackSocketBridge.bridge] so loopback bridging lives in one
/// place (#2107).
Future<Socket> bridgeTailscaleConnToSocket(
  TailscaleConn conn, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final bridged = await LoopbackSocketBridge.bridge(
    _TailscaleConnRouteTransport(conn),
    timeout: timeout,
  );
  return bridged.socket;
}

final class _TailscaleConnRouteTransport implements RouteTransport {
  _TailscaleConnRouteTransport(this._conn) : _sink = _TailscaleSink(_conn);

  final TailscaleConn _conn;
  final _TailscaleSink _sink;

  @override
  Stream<Uint8List> get stream => _conn.stream;

  @override
  StreamSink<List<int>> get sink => _sink;

  @override
  Future<void> get done => _conn.done;

  @override
  bool get halfClose => true;

  @override
  Future<void> closeWrite() => _conn.closeWrite();

  @override
  Future<void> flush() => _conn.flush();

  @override
  void destroy() => _conn.destroy();

  @override
  String? get remoteIp => null;
}
