import 'package:dartssh2/dartssh2.dart';

/// An [SSHSocket] that can end its outbound direction and keep reading until
/// the peer ends its own.
///
/// [SSHSocket.close] tears down both directions on several sockets (a native
/// Tailscale connection, a ProxyCommand's process tree), so half-close is a
/// separate operation.
abstract interface class HalfClosableSshSocket implements SSHSocket {
  Future<void> closeWrite();
}
