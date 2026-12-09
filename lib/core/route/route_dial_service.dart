import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/monitor/tunnel.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/client.dart' show GenSSHClientStatus;
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// High-level entry points connecting `Spi` / `Stores` / `RouteGraph` snapshots
/// to [RouteDialer] (#2107).
abstract final class RouteDialService {
  static const defaultDialer = RouteDialer();

  /// Process-wide pool for shared SSH hop connections (#2107) — unified with
  /// [RouteDialContext.sharedSshHopPool].
  static HopPool<SSHClient> get sharedSshHopPool =>
      RouteDialContext.sharedSshHopPool;

  /// Process-wide pool for shared Monitor hop connections (#2107) — unified
  /// with [RouteDialContext.sharedMonitorHopPool].
  static HopPool<MonitorHttpClient> get sharedMonitorHopPool =>
      RouteDialContext.sharedMonitorHopPool;

  /// Closes and resets shared hop pools (for tests or full teardown).
  @visibleForTesting
  static void resetPoolsForTesting() {
    sharedSshHopPool.closeAll();
    sharedMonitorHopPool.closeAll();
  }

  /// Resolves the effective [DialMode] for [overrideMode] / `spi.dialMode`,
  /// falling back to the global `SettingStore.dialMode` setting.
  static DialMode resolveDialMode(DialMode? overrideMode, DialMode? spiMode) {
    if (overrideMode != null) return overrideMode;
    if (spiMode != null) return spiMode;
    if (getIt.isRegistered<SettingStore>()) {
      try {
        return Stores.setting.dialMode.get();
      } catch (_) {}
    }
    return DialMode.sequential;
  }

  /// Dials [spi] through [RoutePlanner] + [RouteDialer].
  ///
  /// Uses `Stores.server.routePlanner()` when [spi.routes] is populated and
  /// stores are registered; otherwise lifts [spi] (and any supplied legacy
  /// lookup maps) in memory via [LegacySpi.lift] so unmigrated callers and
  /// pure unit tests work identically.
  static Future<RouteDialResult> dialSpi(
    Spi spi, {
    Set<NodeKind>? allowed,
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 5),
    void Function(GenSSHClientStatus)? onStatus,
    Map<String, String>? privateKeysByKeyId,
    Map<String, Spi>? jumpSpisById,
    Map<String, SshProxy>? proxiesById,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    Map<String, String>? knownHostFingerprints,
    List<HostCertAuthority>? hostCertAuthorities,
    HostKeyPersistCallback? onHostKeyAccepted,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    NonInteractiveSsh? unattended,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    bool returnHostKeyMismatchDirectly = true,
    bool awaitSshHandshake = true,
  }) async {
    final (:effectiveSpi, :planner, :serverNames, :hookServers) =
        _prepareFromSpi(
          spi,
          jumpSpisById: jumpSpisById,
          proxiesById: proxiesById,
          tailscaleAccountsById: tailscaleAccountsById,
        );

    final candidates = planner.candidates(
      effectiveSpi,
      preferNodeId: preferNodeId,
      allowed: allowed,
    );
    if (candidates.isEmpty) {
      throw RouteDialException([
        RouteAttemptFailure(
          route: const ServerRoute(nodeId: ''),
          failureClass: DialFailureClass.configuration,
          error: RouteConfigurationException(
            'No enabled routes for server ${spi.name}',
          ),
          stackTrace: StackTrace.current,
        ),
      ]);
    }

    final hostKeys = knownHostFingerprints != null
        ? Map<String, String>.of(knownHostFingerprints)
        : loadKnownHostFingerprints();
    final certAuthorities = hostCertAuthorities ?? loadHostCertAuthorities();

    final context = RouteDialContext(
      spi: effectiveSpi,
      nodesById: planner.nodesById,
      credentialsById: planner.credentialsById,
      tailscaleAccountsById: planner.tailscaleAccountsById,
      privateKeysByKeyId: privateKeysByKeyId,
      knownHostFingerprints: hostKeys,
      hostCertAuthorities: certAuthorities,
      serverNamesById: serverNames,
      hookServersById: hookServers,
      tailscaleStateRoot: tailscaleStateRoot,
      timeout: timeout,
      onStatus: onStatus,
      onKeyboardInteractive: onKeyboardInteractive,
      onHostKeyAccepted: onHostKeyAccepted,
      onHostKeyPrompt: onHostKeyPrompt,
      unattended: unattended,
      promptQueue: promptQueue,
      sshHopPool: sshHopPool,
      monitorHopPool: monitorHopPool,
      dialers: dialers,
      returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
      awaitSshHandshake: awaitSshHandshake,
    );

    return dialer.dial(
      candidates,
      context: context,
      mode: resolveDialMode(mode, effectiveSpi.dialMode),
      cancel: cancel,
    );
  }

  /// Dials a self-contained [RouteGraph] snapshot without touching `Stores` —
  /// designed for background/transfer worker isolates (#2107 Dial layer).
  static Future<RouteDialResult> dialGraph(
    RouteGraph graph, {
    Set<NodeKind>? allowed,
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 5),
    void Function(GenSSHClientStatus)? onStatus,
    Map<String, String>? privateKeysByKeyId,
    String? tailscaleStateRoot,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    List<HostCertAuthority> hostCertAuthorities = const [],
    HostKeyPersistCallback? onHostKeyAccepted,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    NonInteractiveSsh? unattended,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    bool returnHostKeyMismatchDirectly = true,
    bool awaitSshHandshake = true,
  }) {
    final spi = Spi(
      id: graph.serverId,
      name: graph.serverName,
      routes: graph.routes,
      dialMode: graph.dialMode,
      sshUsage: graph.sshUsage,
    );
    final planner = RoutePlanner(
      nodesById: graph.nodes,
      credentialsById: graph.credentials,
      tailscaleAccountsById: graph.tailscaleAccounts,
      pendingNodeVias: graph.pendingNodeVias,
    );
    final candidates = planner.candidates(
      spi,
      preferNodeId: preferNodeId,
      allowed: allowed,
    );
    if (candidates.isEmpty) {
      throw RouteDialException([
        RouteAttemptFailure(
          route: const ServerRoute(nodeId: ''),
          failureClass: DialFailureClass.configuration,
          error: RouteConfigurationException(
            'No enabled routes in RouteGraph for ${graph.serverName}',
          ),
          stackTrace: StackTrace.current,
        ),
      ]);
    }

    // Merge pre-unlocked PEMs with any private keys embedded in the snapshot.
    final keyMap = <String, String>{
      for (final e in graph.privateKeys.entries) e.key: e.value.key,
      ...?privateKeysByKeyId,
    };

    final context = RouteDialContext(
      spi: spi,
      nodesById: graph.nodes,
      credentialsById: graph.credentials,
      tailscaleAccountsById: graph.tailscaleAccounts,
      privateKeysByKeyId: keyMap.isEmpty ? null : keyMap,
      knownHostFingerprints: Map<String, String>.of(
        graph.knownHostFingerprints,
      ),
      hostCertAuthorities: hostCertAuthorities,
      serverNamesById: {graph.serverId: graph.serverName},
      tailscaleStateRoot: tailscaleStateRoot,
      timeout: timeout,
      onStatus: onStatus,
      onKeyboardInteractive: onKeyboardInteractive,
      onHostKeyAccepted: onHostKeyAccepted,
      onHostKeyPrompt: onHostKeyPrompt,
      unattended: unattended,
      promptQueue: promptQueue,
      sshHopPool: sshHopPool,
      monitorHopPool: monitorHopPool,
      dialers: dialers,
      returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
      awaitSshHandshake: awaitSshHandshake,
    );

    return dialer.dial(
      candidates,
      context: context,
      mode: resolveDialMode(mode, graph.dialMode),
      cancel: cancel,
    );
  }

  /// Opens a forwarded TCP [RouteTransport] to [remoteHost]:[remotePort] from
  /// [spi]'s perspective (direct `Socket` for `LocalNode`, SSH `direct-tcpip`
  /// for `SshNode`, or Monitor `/stream/ws` relay for `MonitorNode`) (#2107).
  static Future<RouteTransport> openTcpFromSpi(
    Spi spi, {
    required String remoteHost,
    required int remotePort,
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final res = await dialSpi(
      spi,
      preferNodeId: preferNodeId,
      mode: mode,
      cancel: cancel,
      timeout: timeout,
    );
    final conn = res.connection;
    final token = cancel ?? DialCancel();
    switch (conn) {
      case LocalConnection():
        final ctx = RouteDialContext(
          spi: spi,
          nodesById: {conn.destination.id: conn.destination},
          credentialsById: const {},
          timeout: timeout,
        );
        return const DirectTcpDialer().open(
          conn.destination,
          next: DialTarget(host: remoteHost, port: remotePort),
          context: ctx,
          cancel: token,
        );
      case SshConnection():
        try {
          final ch = await conn.client
              .forwardLocal(remoteHost, remotePort)
              .timeout(timeout);
          return SshSocketRouteTransport(
            ch,
            halfClose: true,
            onDestroy: () {
              conn.client.close();
              conn.release();
            },
          );
        } catch (_) {
          conn.client.close();
          conn.release();
          rethrow;
        }
      case MonitorConnection():
        try {
          var supportsHalfClose = false;
          try {
            final caps = await conn.client.capabilities().timeout(timeout);
            supportsHalfClose =
                caps.features.contains(MonitorFeature.streamHalfClose);
          } catch (_) {
            // Older agent or capability read error: fall back to non-half-close.
          }
          token.throwIfCancelled();
          final dialFuture = MonitorTunnelChannel.dial(
            client: conn.client,
            remoteHost: remoteHost,
            remotePort: remotePort,
            halfClose: supportsHalfClose,
            timeout: timeout,
          );
          final cancelCompleter = Completer<MonitorTunnelChannel>();
          final disposeCancel = token.listen(() {
            if (!cancelCompleter.isCompleted) {
              cancelCompleter.completeError(const DialCancelledException());
            }
          });
          final MonitorTunnelChannel channel;
          try {
            channel = await Future.any([
              dialFuture.then((ch) {
                if (token.isCancelled) {
                  unawaited(ch.close());
                  throw const DialCancelledException();
                }
                return ch;
              }),
              cancelCompleter.future,
            ]);
          } finally {
            disposeCancel();
          }
          return MonitorTunnelRouteTransport(
            channel,
            onDestroy: conn.release,
          );
        } catch (_) {
          conn.release();
          rethrow;
        }
    }
  }

  static ({
    Spi effectiveSpi,
    RoutePlanner planner,
    Map<String, String> serverNames,
    Map<String, Spi> hookServers,
  })
  _prepareFromSpi(
    Spi spi, {
    Map<String, Spi>? jumpSpisById,
    Map<String, SshProxy>? proxiesById,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
  }) {
    final hasStores =
        getIt.isRegistered<ServerStore>() &&
        getIt.isRegistered<NodeStore>() &&
        getIt.isRegistered<CredentialStore>();

    // Fast path: canonical route-backed Spi backed by live stores.
    if (spi.routes.isNotEmpty &&
        hasStores &&
        jumpSpisById == null &&
        proxiesById == null) {
      final planner = Stores.server.routePlanner();
      final allServers = Stores.server.fetch();
      final serverNames = <String, String>{
        for (final s in allServers) s.id: s.name,
        spi.id: spi.name,
      };
      final hookServers = <String, Spi>{
        for (final s in allServers) s.id: s,
        spi.id: spi,
      };
      // Overlay any caller-supplied Tailscale accounts.
      if (tailscaleAccountsById != null && tailscaleAccountsById.isNotEmpty) {
        final mergedPlanner = RoutePlanner(
          nodesById: planner.nodesById,
          credentialsById: planner.credentialsById,
          tailscaleAccountsById: {
            ...planner.tailscaleAccountsById,
            ...tailscaleAccountsById,
          },
          heldNodeIds: planner.heldNodeIds,
          heldCredentialIds: planner.heldCredentialIds,
          heldTailscaleAccountIds: planner.heldTailscaleAccountIds,
          pendingNodeVias: planner.pendingNodeVias,
        );
        return (
          effectiveSpi: spi,
          planner: mergedPlanner,
          serverNames: serverNames,
          hookServers: hookServers,
        );
      }
      return (
        effectiveSpi: spi,
        planner: planner,
        serverNames: serverNames,
        hookServers: hookServers,
      );
    }

    // TODO(#2107): remove in-memory legacy Spi lift fallback once PR 7 drops
    // legacy Spi connection fields.
    final nodes = <String, Node>{};
    final creds = <String, route.Credential>{};
    final accounts = <String, TailscaleAccount>{...?tailscaleAccountsById};
    final pendingVias = <String, String>{};
    final serverNames = <String, String>{spi.id: spi.name};
    final hookServers = <String, Spi>{spi.id: spi};

    if (hasStores) {
      for (final n in Stores.node.fetch()) {
        nodes[n.id] = n;
      }
      for (final c in Stores.credential.fetch()) {
        creds[c.id] = c;
      }
      if (getIt.isRegistered<TailscaleAccountStore>()) {
        for (final a in Stores.tailscaleAccount.fetch()) {
          accounts.putIfAbsent(a.id, () => a);
        }
      }
      for (final s in Stores.server.fetch()) {
        serverNames.putIfAbsent(s.id, () => s.name);
        hookServers.putIfAbsent(s.id, () => s);
      }
      pendingVias.addAll(PendingRefs.allNodeVias(Stores.server.db));
    }

    if (proxiesById != null) {
      for (final p in proxiesById.values) {
        final liftedProxy = LegacySpi.liftProxy(p);
        nodes[liftedProxy.node.id] = liftedProxy.node;
        if (liftedProxy.credential case final pc?) {
          creds[pc.id] = pc;
        }
      }
    }

    // Lift any supplied jump servers first in topological order so target
    // routes resolve cleanly against their SSH nodes.
    final jumpRoutesByServer = <String, List<String>>{};
    final allInMemoryServers = <String, Spi>{
      ...?jumpSpisById,
      spi.id: spi,
    };
    for (final s in allInMemoryServers.values) {
      serverNames[s.id] = s.name;
      hookServers[s.id] = s;
    }

    final liftedCache = <String, Spi>{};
    final visiting = <String>{};
    Spi ensureLifted(Spi s) {
      if (liftedCache[s.id] case final cached?) return cached;
      if (s.routes.isNotEmpty) {
        liftedCache[s.id] = s;
        return s;
      }
      if (!visiting.add(s.id)) return s;
      for (final jid in s.ssh?.resolvedJumpIds ?? const <String>[]) {
        final j = allInMemoryServers[jid];
        if (j != null) ensureLifted(j);
      }
      final lifted = LegacySpi.lift(
        s,
        resolveJumpNodes: (jid) {
          if (jumpRoutesByServer[jid] case final list?) return list;
          if (hasStores) return Stores.server.dialableSshNodeIdsOf(jid);
          return const [];
        },
        proxyExists: (pid) =>
            nodes.containsKey(RouteIds.proxyNode(pid)) ||
            (proxiesById?.containsKey(pid) ?? false),
        tailscaleAccountName: (aid) => accounts[aid]?.name,
      );
      for (final ts in lifted.sharedTailscaleNodes) {
        nodes.putIfAbsent(ts.id, () => ts);
      }
      for (final c in lifted.credentials) {
        creds[c.id] = c;
      }
      for (final n in lifted.nodes) {
        nodes[n.id] = n;
      }
      for (final pv in lifted.pendingViaRefs) {
        pendingVias[pv.nodeId] = pv.targetNodeId;
      }
      jumpRoutesByServer[s.id] = LegacySpi.dialableSshNodeIds(
        [
          for (final r in lifted.spi.routes)
            if (nodes[r.nodeId] is SshNode) r,
        ],
      );
      liftedCache[s.id] = lifted.spi;
      visiting.remove(s.id);
      return lifted.spi;
    }

    final effectiveSpi = ensureLifted(spi);
    final planner = RoutePlanner(
      nodesById: nodes,
      credentialsById: creds,
      tailscaleAccountsById: accounts,
      heldNodeIds: hasStores ? HeldRows.heldIds(Stores.server.db, 'node') : const {},
      heldCredentialIds: hasStores
          ? HeldRows.heldIds(Stores.server.db, 'credential')
          : const {},
      heldTailscaleAccountIds: hasStores
          ? HeldRows.heldIds(Stores.server.db, 'tailscale_account')
          : const {},
      pendingNodeVias: pendingVias,
    );
    return (
      effectiveSpi: effectiveSpi,
      planner: planner,
      serverNames: serverNames,
      hookServers: hookServers,
    );
  }
}
