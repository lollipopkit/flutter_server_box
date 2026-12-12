import 'dart:async';

import 'package:riverpod/riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_desk_app.dart';
import 'package:server_box/data/model/server/monitor/monitor_stack.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/agent_poll.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';

part 'web_apps.g.dart';

/// The agent judges its apps' health every minute; reading more often shows
/// nothing new.
const _pollInterval = Duration(minutes: 1);

final class WebAppsState {
  const WebAppsState({this.offered = false, this.apps, this.deskApps, this.error});

  /// Whether the server's agent has apps to offer (its `stacks` or `desk`
  /// feature), as far as this app has heard.
  final bool offered;

  /// Null until the first answer, and for a server whose agent has none to
  /// offer.
  final List<MonitorWebApp>? apps;

  /// The apps installed on its desk (`desk`), opened in the panel; null as
  /// [apps] is.
  final List<MonitorDeskApp>? deskApps;

  /// Why the last read failed; [apps] keeps what came before.
  final String? error;
}

/// The web apps a server's `monitor` agent deployed (its `stacks` feature)
/// and the apps installed on its desk (`desk`), read while something shows
/// them.
@riverpod
class WebAppsNotifier extends _$WebAppsNotifier {
  AgentPoll? _poll;
  RouteMonitorHolder? _holder;
  Spi? _spi;

  @override
  WebAppsState build(String serverId) {
    _poll = null;
    _holder = null;
    _spi = null;
    // The agent's own routes, not the server's capabilities: a server with
    // both transports answers those as the union of the two, and this asks
    // the agent.
    final digest = ref.watch(
      serversProvider.select((s) {
        final spi = s.servers[serverId];
        if (spi == null || !SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) {
          return null;
        }
        return RouteDialService.monitorConfigDigest(spi);
      }),
    );
    final spi = digest == null ? null : ref.read(serversProvider).servers[serverId];
    // The two answers, not the set: the capabilities are read again with
    // every status poll, a new set each time, and a set is equal only to
    // itself — so selecting it rebuilt this every few seconds, dropping the
    // apps (the card gone, the page under a reader's finger shorter) until
    // the next read brought them back.
    final (:stacks, :desk) = ref.watch(
      serverProvider(serverId).select((s) {
        final features = s.agentCapabilities?.features;
        return (stacks: features?.contains(MonitorFeature.stacks) ?? false, desk: features?.contains(MonitorFeature.desk) ?? false);
      }),
    );
    if (spi == null || !(stacks || desk)) return const WebAppsState();
    _spi = spi;
    final holder = _holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        spi,
        preferNodeId: ref.mounted ? ref.read(serverProvider(serverId)).activeRouteNodeId : null,
        cancel: cancel,
      ),
    );
    final poll = _poll = AgentPoll(
      every: _pollInterval,
      read: (current) => _read(current, stacks: stacks, desk: desk),
    );
    ref.onDispose(() {
      poll.dispose();
      _poll = null;
      holder.release();
      _holder = null;
      _spi = null;
    });
    return const WebAppsState(offered: true);
  }

  Future<void> refresh() => _poll?.refresh() ?? Future.value();

  Future<void> _read(bool Function() current, {required bool stacks, required bool desk}) async {
    final holder = _holder;
    if (holder == null) return;
    try {
      final result = await holder.run((client) async {
        final apps = stacks ? await client.stacks() : const <MonitorWebApp>[];
        final deskApps = desk ? await client.deskApps() : const <MonitorDeskApp>[];
        return (apps: apps, deskApps: deskApps);
      });
      if (current()) state = WebAppsState(offered: true, apps: result.apps, deskApps: result.deskApps);
    } catch (e) {
      if (current()) state = WebAppsState(offered: true, apps: state.apps, deskApps: state.deskApps, error: e.toString());
    }
  }

  static bool _isDirectRoute(Spi spi, String nodeId) {
    for (final ep in SpiRouteQuery.directMonitorEndpointsOf(spi)) {
      if (ep.nodeId == nodeId) return true;
    }
    return false;
  }

  /// The panel at desk app [id], opened in a browser. Null when the agent is
  /// not followed or is only reachable through an upstream hop whose address
  /// the device browser cannot dial directly.
  Uri? deskUri(MonitorDeskApp app) {
    final spi = _spi;
    if (spi == null) return null;
    final lease = _holder?.currentLease;
    if (lease != null && _isDirectRoute(spi, lease.route.nodeId)) {
      return app.uri(lease.client.agentUri);
    }
    final direct = SpiRouteQuery.directMonitorEndpointsOf(spi).firstOrNull;
    if (direct == null) return null;
    final uri = Uri.tryParse(direct.url);
    return uri == null ? null : app.uri(uri);
  }

  /// Where a browser opens app [id]: a fresh single-use ticket into the
  /// agent's proxy, good for seconds. Null when the agent is not followed or
  /// the active Monitor route goes through a `via` hop that a device browser
  /// cannot reach directly.
  Future<Uri?> enter(String id) async {
    final holder = _holder;
    final spi = _spi;
    if (holder == null || spi == null) return null;
    final lease = await holder.current();
    if (!_isDirectRoute(spi, lease.route.nodeId)) return null;
    try {
      final entry = await lease.client.stackEnter(id);
      return entry.uri(lease.client.agentUri);
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) lease.invalidate();
      rethrow;
    }
  }
}
