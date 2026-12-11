import 'dart:async';

import 'package:riverpod/riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/provider/server/agent_poll.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';

part 'monitor_overview.g.dart';

/// The agent checks its rules once a sampling cycle and a notification is
/// written when one starts; a minute is as fresh as the tab needs.
const _pollInterval = Duration(minutes: 1);

final class MonitorOverviewState {
  const MonitorOverviewState({
    this.features = const {},
    this.alerts,
    this.notices,
    this.update,
    this.updateNodeId,
    this.updateGraph,
    this.error,
  });

  /// What the agent offers of `alerts`, `audit`, `live`, `desk` (its
  /// notifications) and `update`, as its capabilities said; empty for an
  /// agent too old for any of them, or none heard from yet.
  final Set<String> features;

  /// Null until the first answer, and when the agent has no `alerts`.
  final MonitorAlerts? alerts;

  /// Null until the first answer, and when the agent has no `desk`.
  final MonitorNotices? notices;

  /// Null until the first answer, and when the agent has no `update`.
  final MonitorUpdate? update;

  /// Monitor route node ID that supplied [update], used to pin the update
  /// dialog's first `POST /update/run` to the agent the operator inspected.
  final String? updateNodeId;

  /// Dial-time [RouteGraph] snapshot captured when [update] was read.
  final RouteGraph? updateGraph;

  /// Why the last read failed; what came before is kept.
  final String? error;

  bool offers(String feature) => features.contains(feature);

  MonitorOverviewState copyWith({
    MonitorAlerts? alerts,
    MonitorNotices? notices,
    MonitorUpdate? update,
    String? updateNodeId,
    RouteGraph? updateGraph,
    String? error,
  }) => MonitorOverviewState(
    features: features,
    alerts: alerts ?? this.alerts,
    notices: notices ?? this.notices,
    update: update ?? this.update,
    updateNodeId: updateNodeId ?? this.updateNodeId,
    updateGraph: updateGraph ?? this.updateGraph,
    error: error,
  );
}

/// One server's `monitor` agent for the Monitor tab: its firing rules and
/// notifications, polled while something shows them, and the audit log and
/// what is open on it, read when asked. Backed by a pooled [RouteMonitorLease].
@riverpod
class MonitorOverviewNotifier extends _$MonitorOverviewNotifier {
  static const watched = {
    MonitorFeature.alerts,
    MonitorFeature.audit,
    MonitorFeature.live,
    MonitorFeature.desk,
    MonitorFeature.update,
  };

  /// What [refresh] polls; `audit` and `live` are read when asked.
  static const _polled = {MonitorFeature.alerts, MonitorFeature.desk, MonitorFeature.update};

  AgentPoll? _poll;
  RouteMonitorHolder? _holder;

  /// What this build found the agent offers.
  Set<String> _features = const {};

  @override
  MonitorOverviewState build(String serverId) {
    _poll = null;
    _holder = null;
    // Compare by value (config digest) so unrelated edits or status polls
    // do not tear down the poll or re-authenticate.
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
    // A string, which compares by value: a set built in the selector is a
    // new one on every status poll, and rebuilt this — a new client, a new
    // sign-in — every few seconds.
    final offered = ref.watch(
      serverProvider(serverId).select(
        (s) => ([...?s.agentCapabilities?.features.where(watched.contains)]..sort()).join(','),
      ),
    );
    final features = offered.isEmpty ? const <String>{} : offered.split(',').toSet();
    _features = features;
    if (spi == null || features.isEmpty) return const MonitorOverviewState();

    final holder = _holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        spi,
        preferNodeId: ref.mounted ? ref.read(serverProvider(serverId)).activeRouteNodeId : null,
        cancel: cancel,
      ),
    );
    // A disposed notifier answers nothing more: what was asked before it went
    // finds no client (see [_run], [checkUpdate]).
    ref.onDispose(() {
      _poll?.dispose();
      _poll = null;
      holder.release();
      _holder = null;
    });
    if (features.any(_polled.contains)) {
      _poll = AgentPoll(every: _pollInterval, read: _read);
    }
    return MonitorOverviewState(features: features);
  }

  Future<T> _run<T>(Future<T> Function(MonitorHttpClient client) action) {
    final holder = _holder;
    if (holder == null) throw StateError('No monitor agent for $serverId');
    return holder.run(action);
  }

  Future<void> refresh() => _poll?.refresh() ?? Future.value();

  Future<void> _read(bool Function() current) async {
    final holder = _holder;
    if (holder == null) return;
    try {
      // One after the other: the first signs the client in, and two at once
      // would both find it signed out.
      String? answeringNodeId;
      RouteGraph? answeringGraph;
      final result = await holder.run(
        (client) async {
          final alerts = _features.contains(MonitorFeature.alerts) ? await client.alerts() : null;
          final notices = _features.contains(MonitorFeature.desk) ? await client.notices() : null;
          final update = _features.contains(MonitorFeature.update) ? await client.update() : null;
          return (alerts: alerts, notices: notices, update: update);
        },
        onLease: (lease) {
          answeringNodeId = lease.route.nodeId;
          answeringGraph = lease.connection.dialedGraph;
        },
      );
      if (current()) {
        state = state.copyWith(
          alerts: result.alerts,
          notices: result.notices,
          update: result.update,
          updateNodeId: result.update != null ? answeringNodeId : null,
          updateGraph: result.update != null ? answeringGraph : null,
        );
      }
    } catch (e) {
      if (current()) state = state.copyWith(error: '$e');
    }
  }

  /// Marks [ids] read here at once, then on the agent; every one with [all].
  Future<void> markRead({List<int> ids = const [], bool all = false}) async {
    final notices = state.notices;
    if (notices != null) {
      final read = all ? null : ids.toSet();
      final marked = [
        for (final n in notices.notices) (read == null || read.contains(n.id)) ? n.markedRead() : n,
      ];
      state = state.copyWith(
        notices: MonitorNotices(notices: marked, unread: marked.where((n) => !n.read).length),
      );
    }
    await _run((c) => c.markNoticesRead(ids: ids, all: all));
  }

  Future<MonitorAuditPage> audit({int? before, String? kind, String? result}) =>
      _run((c) => c.audit(before: before, kind: kind, result: result));

  Future<MonitorLive> live() => _run((c) => c.live());

  /// Has the agent read its releases again (at most once a minute).
  Future<void> checkUpdate() async {
    final holder = _holder;
    if (holder == null) throw StateError('No monitor agent for $serverId');
    String? answeringNodeId;
    RouteGraph? answeringGraph;
    final update = await holder.run(
      (c) => c.update(check: true),
      onLease: (lease) {
        answeringNodeId = lease.route.nodeId;
        answeringGraph = lease.connection.dialedGraph;
      },
    );
    if (ref.mounted && identical(holder, _holder)) {
      state = state.copyWith(
        update: update,
        updateNodeId: answeringNodeId,
        updateGraph: answeringGraph,
      );
    }
  }

  Future<void> endSession(String id) => _run((c) => c.endSession(id));

  Future<void> endConnection(String id) => _run((c) => c.endConnection(id));

  Future<void> forgetDevice(int id) => _run((c) => c.forgetDevice(id));

  Future<void> revokeWatchToken(String clientId) =>
      _run((c) => c.revokeWatchToken(clientId));
}
