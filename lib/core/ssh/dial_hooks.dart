import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:server_box/data/model/server/server_private_info.dart';

/// How a stream [SshDialAttempt] names is opened from this device.
enum SshDialVia { direct, proxy, tailscale, command, tailcat, master }

/// One stream `genClient` opens to [host]:[port], [via] what.
///
/// [server] is the server dialled; for [SshDialVia.master], the jump whose
/// OpenSSH master opens the stream to another server's address. [through] is
/// the proxy id ([SshDialVia.proxy]), the Tailscale account id
/// ([SshDialVia.tailscale]), the command ([SshDialVia.command]), the DERP map
/// URL ([SshDialVia.tailcat], null for Tailcat's own) or the ControlPath
/// template ([SshDialVia.master]).
final class SshDialAttempt {
  const SshDialAttempt({
    required this.via,
    required this.server,
    required this.host,
    required this.port,
    this.through,
  });

  final SshDialVia via;
  final Spi server;
  final String host;
  final int port;
  final String? through;
}

/// The client `genClient` makes on a stream it opened, as [user].
final class SshClientAttempt {
  const SshClientAttempt({
    required this.server,
    required this.socket,
    required this.user,
    required this.hostKeys,
    required this.certifiedAs,
  });

  final Spi server;
  final SSHSocket socket;
  final String user;

  /// The recorded host keys it is verified against, by storage key.
  final Map<String, String> hostKeys;

  /// The names a host certificate must be issued for
  /// (`HostCertAuthority.principalsFor`); null when none is trusted (Tailcat).
  final List<String>? certifiedAs;
}

/// Stands in for the network under `genClient`, for a test that records the
/// order it dials in (`test/fixtures/route/`): every stream it opens and every
/// client it makes go here instead. Null outside such a test.
///
/// TODO: remove with `genClient`'s dial branches once the route layer (#2107)
/// replaces them.
abstract interface class SshDialHooks {
  static SshDialHooks? _current;

  /// Debug builds only: a client from here skips host key checks.
  static SshDialHooks? get current => kDebugMode ? _current : null;

  @visibleForTesting
  static set current(SshDialHooks? hooks) => _current = hooks;

  /// A stream, or a throw the network would make.
  Future<SSHSocket> open(SshDialAttempt attempt);

  /// A stream from an OpenSSH master, null when there is none to use.
  Future<SSHSocket?> master(SshDialAttempt attempt);

  Future<SSHClient> client(SshClientAttempt attempt);
}
