import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/ssh/half_close.dart';
import 'package:server_box/core/utils/tcp_connect.dart';

/// Direct TCP [SSHSocket] that caches the resolved numeric peer IP at connect
/// time so Mosh UDP sessions can dial the exact same IP/address family (even
/// after `alterUrl` failover or DNS round-robin) without touching a closed socket.
class DirectSshSocket implements HalfClosableSshSocket {
  DirectSshSocket._(this._socket, this.remoteIp, this.remotePort);

  final Socket _socket;

  /// Numeric IPv4/IPv6 address of the connected SSH peer.
  final String remoteIp;

  /// Remote TCP port of the connected SSH peer.
  final int remotePort;

  static Future<DirectSshSocket> connect(
    String host,
    int port, {
    Duration? timeout,
  }) async {
    final socket = await connectTcpSocket(host, port, timeout: timeout);
    socket.setOption(SocketOption.tcpNoDelay, true);
    return DirectSshSocket._(
      socket,
      socket.remoteAddress.address,
      socket.remotePort,
    );
  }

  @override
  Stream<Uint8List> get stream => _socket;

  @override
  StreamSink<List<int>> get sink => _socket;

  @override
  Future<void> close() => _socket.close();

  /// `dart:io` closes only the write direction.
  @override
  Future<void> closeWrite() => _socket.close();

  @override
  Future<void> get done => _socket.done;

  @override
  void destroy() => _socket.destroy();

  @override
  Future<void> flush() => _socket.flush();

  @override
  String toString() => 'DirectSshSocket($remoteIp:$remotePort)';
}
