import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// How a server's live status is obtained: SSH+shell or monitor's HTTP API.
/// The two are peer connection methods in the data-fetch (network) layer —
/// see `Spi.monitorHttp`'s doc comment — not "SSH plus an optional feature".
///
/// `ServerNotifier._refreshStatus()` switches on this instead of scattering
/// `spi.monitorHttp != null` checks across the fetch logic.
///
/// A server may carry both. [fromSpi] then answers whichever
/// [Spix.transport] names, and [fallbackOf] answers the other — the two
/// together are what lets a feature run over whichever transport can carry it
/// without any caller learning that there were two.
sealed class ServerConnectCredential {
  const ServerConnectCredential();

  /// The [ServerTransport] represented by this credential.
  ServerTransport get transport => switch (this) {
    ServerConnectCredentialSsh() => ServerTransport.ssh,
    ServerConnectCredentialMonitorHttp() => ServerTransport.monitorHttp,
    ServerConnectCredentialLocal() => ServerTransport.local,
  };

  /// The way this server is reached first.
  factory ServerConnectCredential.fromSpi(Spi spi) =>
      _of(spi, spi.transport) ??
      // Only reachable for a server with neither configured, which
      // `Spix.validate` refuses and the editor will not save. An SSH
      // credential with no host fails at connect with something that names the
      // server, which beats throwing here — out of a factory called while a
      // list is building.
      ServerConnectCredentialSsh(spi: spi);

  /// The other way in, or null when there is only one.
  static ServerConnectCredential? fallbackOf(Spi spi) {
    final fallback = spi.fallbackTransport;
    return fallback == null ? null : _of(spi, fallback);
  }

  /// All enabled credentials for [spi] in the order they should be attempted.
  ///
  /// When [prefer] matches an enabled transport (for example an active
  /// failover transport during primary cooldown), it is placed first while
  /// keeping any other enabled transport as fallback. [allowed] filters the
  /// returned transports when a caller only supports a subset.
  static List<ServerConnectCredential> orderedOf(
    Spi spi, {
    ServerTransport? prefer,
    Set<ServerTransport>? allowed,
  }) {
    final primary = _of(spi, spi.transport);
    final fallback = fallbackOf(spi);
    final ordered = <ServerConnectCredential>[
      ?primary,
      if (fallback != null && fallback.transport != primary?.transport)
        fallback,
    ];
    if (prefer != null) {
      final idx = ordered.indexWhere((c) => c.transport == prefer);
      if (idx > 0) {
        final chosen = ordered.removeAt(idx);
        ordered.insert(0, chosen);
      }
    }
    if (allowed != null) {
      ordered.retainWhere((c) => allowed.contains(c.transport));
    }
    return ordered;
  }

  static ServerConnectCredential? _of(Spi spi, ServerTransport transport) {
    switch (transport) {
      case ServerTransport.ssh:
        return spi.sshOn == null ? null : ServerConnectCredentialSsh(spi: spi);
      case ServerTransport.monitorHttp:
        final monitor = spi.monitorOn;
        return monitor == null
            ? null
            : ServerConnectCredentialMonitorHttp(spi: spi, monitor: monitor);
      case ServerTransport.local:
        return spi.local ? ServerConnectCredentialLocal(spi: spi) : null;
    }
  }
}

final class ServerConnectCredentialSsh extends ServerConnectCredential {
  final Spi spi;

  const ServerConnectCredentialSsh({required this.spi});
}

final class ServerConnectCredentialMonitorHttp extends ServerConnectCredential {
  final Spi spi;

  final MonitorHttpCredential monitor;

  const ServerConnectCredentialMonitorHttp({
    required this.spi,
    required this.monitor,
  });
}

/// This device — see `Spi.local`. Nothing to dial and nothing to log in with,
/// which is why it carries the [Spi] and nothing else.
final class ServerConnectCredentialLocal extends ServerConnectCredential {
  final Spi spi;

  const ServerConnectCredentialLocal({required this.spi});
}
