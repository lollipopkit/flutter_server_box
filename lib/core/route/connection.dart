import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';

/// Authenticated session established by `RouteDialer` (#2107).
sealed class Connection {
  const Connection({
    required this.route,
  });

  /// Winning [ServerRoute] from `Spi.routes`.
  final ServerRoute route;

  /// Destination node of [route].
  Node get destination;

  /// Releases any pooled hop leases held by this connection.
  void release();
}

/// Authenticated SSH session over a resolved [SshNode] destination.
final class SshConnection extends Connection {
  SshConnection({
    required super.route,
    required this.destination,
    required this.client,
    this.remoteIp,
    this.onRelease,
  });

  @override
  final SshNode destination;

  final SSHClient client;

  /// Resolved peer IP when dialled directly over TCP (for Mosh UDP).
  final String? remoteIp;

  final void Function()? onRelease;
  var _released = false;

  /// Mosh is only permitted when the winning route is a single direct
  /// [SshNode] without any `via` hop (#2107 Other).
  bool get canUseMosh => destination.via == null;

  @override
  void release() {
    if (_released) return;
    _released = true;
    onRelease?.call();
  }
}

/// Verified & authenticated Monitor HTTP client over a resolved [MonitorNode].
final class MonitorConnection extends Connection {
  MonitorConnection({
    required super.route,
    required this.destination,
    required this.client,
    this.initialCapabilities,
    this.dialedGraph,
    this.onRelease,
  });

  @override
  final MonitorNode destination;

  final MonitorHttpClient client;

  /// Frozen [RouteGraph] snapshot captured when this connection was dialed,
  /// ensuring downstream pinning (e.g. file replacement or chunked download)
  /// observes the exact route chain that answered rather than later store edits.
  RouteGraph? dialedGraph;

  /// Capabilities read once on connection dial (so status polling does not
  /// immediately issue a duplicate `/api/v1/capabilities` request).
  MonitorCapabilities? initialCapabilities;

  /// When [initialCapabilities] was captured.
  DateTime? initialCapabilitiesAt;

  /// Consumes and returns [initialCapabilities] at most once, optionally
  /// requiring it to be no older than [maxAge].
  MonitorCapabilities? takeInitialCapabilities({Duration? maxAge}) {
    final caps = initialCapabilities;
    final at = initialCapabilitiesAt;
    initialCapabilities = null;
    initialCapabilitiesAt = null;
    if (caps == null) return null;
    if (maxAge != null && at != null && DateTime.now().difference(at) > maxAge) {
      return null;
    }
    return caps;
  }

  final void Function()? onRelease;
  var _released = false;

  @override
  void release() {
    if (_released) return;
    _released = true;
    onRelease?.call();
  }
}

/// Local device session (`LocalNode`).
final class LocalConnection extends Connection {
  const LocalConnection({
    required super.route,
    required this.destination,
  });

  @override
  final LocalNode destination;

  @override
  void release() {}
}

/// Result of a successful `RouteDialer.dial` call.
final class RouteDialResult {
  const RouteDialResult({
    required this.connection,
    this.priorFailures = const [],
  });

  final Connection connection;
  final List<RouteAttemptFailure> priorFailures;

  ServerRoute get winningRoute => connection.route;

  bool get failedOver => priorFailures.isNotEmpty;
}
