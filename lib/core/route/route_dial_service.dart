import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/loopback_bridge.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/client.dart' show GenSSHClientStatus;
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/cloudflare_token.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';

/// Reference-counted lease on a route-dialed [MonitorHttpClient] shared across
/// status polling, `ensureExec`, history seeding, and `ServerTcpDialer` so a
/// Monitor agent is logged into once per server (#2107).
final class RouteMonitorLease {
  RouteMonitorLease._(this._lease);

  final HopLease<MonitorConnection> _lease;

  MonitorConnection get connection => _lease.value;
  MonitorHttpClient get client => _lease.value.client;
  ServerRoute get route => _lease.value.route;
  MonitorNode get destination => _lease.value.destination;
  String get configDigest => _lease.key.configDigest;

  bool get isReleased => _lease.isReleased;
  bool get isSuperseded => _lease.isSuperseded;
  bool get isAlive =>
      !_lease.isReleased && !_lease.isSuperseded && client.isAlive;

  /// Retains an independent lease on the exact same pooled connection until
  /// released, even if the originating holder replaces or releases its lease.
  RouteMonitorLease retain() => RouteMonitorLease._(_lease.retain());

  /// Evicts this lease's pooled connection (for example after a transport
  /// error when leaving a LAN) so the next [RouteDialService.acquireMonitor]
  /// dials fresh across all Monitor routes; other holders keep their session
  /// until they release it.
  void invalidate() => _lease.invalidate();

  void release() => _lease.release();
}

/// Lazily acquired, single-flight holder for a [RouteMonitorLease] (#2107).
///
/// Reuses the live pooled lease across calls, automatically invalidates it on
/// transport errors (so the next call fails over to another Monitor route),
/// and re-acquires transparently after network changes or invalidations.
final class RouteMonitorHolder {
  RouteMonitorHolder(this._acquire);

  final Future<RouteMonitorLease> Function(DialCancel cancel) _acquire;
  RouteMonitorLease? _lease;
  Future<RouteMonitorLease>? _opening;
  DialCancel? _openCancel;
  var _released = false;

  /// Bumped by [dropLease]: an acquisition started under an older one is
  /// discarded rather than becoming [_lease].
  var _generation = 0;

  /// Currently held live lease, or null if not yet acquired or stale.
  RouteMonitorLease? get currentLease {
    final held = _lease;
    return (!_released && held != null && held.isAlive) ? held : null;
  }

  /// Currently held live [MonitorHttpClient], or null if not yet acquired.
  MonitorHttpClient? get currentClient => currentLease?.client;

  /// Acquires (or reuses) a live [RouteMonitorLease], sharing one in-flight
  /// acquisition across concurrent callers.
  Future<RouteMonitorLease> current() async {
    while (true) {
      if (_released) throw StateError('RouteMonitorHolder used after release');
      final held = _lease;
      if (held != null && held.isAlive) return held;
      final generation = _generation;
      final opening = _opening ??= _open(generation).whenComplete(() {
        if (generation == _generation) {
          _opening = null;
          _openCancel = null;
        }
      });
      try {
        final lease = await opening;
        if (_released) {
          throw StateError('RouteMonitorHolder used after release');
        }
        if (generation == _generation) return lease;
      } on DialCancelledException {
        if (_released || generation == _generation) rethrow;
      }
      // Dropped while acquiring: start again under the new generation.
    }
  }

  /// Acquires a live lease and immediately retains an independent reference on
  /// its exact pool entry, so a concurrent failover or holder release cannot
  /// dispose the client while the caller's operation is still running.
  Future<RouteMonitorLease> retainCurrent() async {
    while (true) {
      if (_released) throw StateError('RouteMonitorHolder used after release');
      final lease = await current();
      if (_released) throw StateError('RouteMonitorHolder used after release');
      if (!lease.isReleased && !lease.isSuperseded) return lease.retain();
    }
  }

  Future<RouteMonitorLease> _open(int generation) async {
    final cancel = _openCancel = DialCancel();
    final lease = await _acquire(cancel);
    if (_released || generation != _generation) {
      lease.release();
      if (_released) {
        throw StateError('RouteMonitorHolder used after release');
      }
      throw const DialCancelledException();
    }
    _lease?.release();
    return _lease = lease;
  }

  /// Runs [action] on the live [MonitorHttpClient] while holding an
  /// independent retained lease on its pool entry, evicting the entry if
  /// [action] throws a Monitor transport error.
  Future<T> run<T>(
    Future<T> Function(MonitorHttpClient client) action, {
    void Function(RouteMonitorLease lease)? onLease,
  }) async {
    final retained = await retainCurrent();
    try {
      onLease?.call(retained);
      return await action(retained.client);
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) retained.invalidate();
      rethrow;
    } finally {
      retained.release();
    }
  }

  /// Lets go of the lease held now, keeping this holder usable: the next
  /// [current] acquires afresh.
  void dropLease() {
    _generation++;
    _openCancel?.cancel();
    _openCancel = null;
    _opening = null;
    _lease?.release();
    _lease = null;
  }

  void release() {
    _released = true;
    _openCancel?.cancel();
    _openCancel = null;
    _lease?.release();
    _lease = null;
  }
}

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

  /// Process-wide pool for route-dialed destination Monitor connections
  /// shared across status polling, `ensureExec`, history seeding, and
  /// `ServerTcpDialer` (#2107).
  static final HopPool<MonitorConnection> _sharedRouteMonitorPool =
      HopPool<MonitorConnection>(
        idleTimeout: const Duration(seconds: 60),
        timerZone: Zone.root,
      );

  /// Invalidates all pooled route Monitor and hop sessions on a device network
  /// change so the next dial starts fresh from the top of `Spi.routes` while
  /// allowing active leases to finish cleanly (#2107).
  static void onNetworkChanged() {
    _sharedRouteMonitorPool.invalidateAll();
    sharedSshHopPool.invalidateAll();
    sharedMonitorHopPool.invalidateAll();
  }

  /// Closes and resets shared hop and Monitor pools (for tests or full teardown).
  @visibleForTesting
  static int activeMonitorLeasesForTesting(String serverId) =>
      _sharedRouteMonitorPool.activeLeasesFor(serverId);

  static Future<void> resetPoolsForTesting() {
    _monitorRefused.clear();
    DialTraceBuffer.shared.clear();
    return Future.wait([
      _sharedRouteMonitorPool.closeAll(),
      sharedSshHopPool.closeAll(),
      sharedMonitorHopPool.closeAll(),
    ]);
  }

  /// Computes the deterministic configuration digest of [spi]'s enabled
  /// Monitor routes (and their full `via` / credential / Tailscale closures).
  ///
  /// Asked on every reuse of a polled Monitor source, so it is remembered per
  /// server until the database changes (`total_changes()` on its one
  /// connection) or [spi]'s routes do.
  static String monitorConfigDigest(Spi spi) {
    final changes = getIt.isRegistered<ServerStore>()
        ? Stores.server.db.select('SELECT total_changes() AS c;').first['c']
              as int
        : null;
    final memo = _digestMemo[spi.id];
    if (changes != null &&
        memo != null &&
        memo.changes == changes &&
        memo.dialMode == spi.dialMode &&
        listEquals(memo.routes, spi.routes)) {
      return memo.digest;
    }
    final (:effectiveSpi, :planner, serverNames: _, hookServers: _) =
        _prepareFromSpi(spi);
    final digest = _monitorPoolKey(effectiveSpi, planner).configDigest;
    if (changes != null) {
      _digestMemo[spi.id] = (
        changes: changes,
        routes: spi.routes,
        dialMode: spi.dialMode,
        digest: digest,
      );
    }
    return digest;
  }

  static final _digestMemo =
      <
        String,
        ({
          int changes,
          List<ServerRoute> routes,
          DialMode? dialMode,
          String digest,
        })
      >{};

  /// Whether [error] indicates a Monitor transport/network failure that should
  /// evict the active pooled route connection so the next dial fails over to
  /// another Monitor route (e.g. LAN -> WAN). A relay's `targetUnreachable`
  /// is not one: the agent answered, only the address it was asked for did not.
  static bool isMonitorTransportError(Object error) {
    if (error is MonitorHttpErr) return error.type == MonitorHttpErrType.net;
    if (error is NodeDialFailure) {
      return error.failureClass == DialFailureClass.unreachable;
    }
    return error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is HttpException;
  }

  /// Diagnostic transport-hop label for [spi]'s leading enabled SSH route.
  static String diagViaForSpi(Spi spi) {
    if (spi.routes.isNotEmpty && getIt.isRegistered<NodeStore>()) {
      for (final r in spi.routes) {
        if (!r.enabled) continue;
        final dest = Stores.node.fetchOne(r.nodeId);
        if (dest is! SshNode) continue;
        final viaId = dest.via;
        if (viaId == null) return 'direct';
        final hop = Stores.node.fetchOne(viaId);
        return switch (hop) {
          SshNode() || MonitorNode() => 'jump',
          ProxyNode() => 'ssh_proxy',
          TailscaleNode() => 'tailscale',
          CommandNode() => 'proxy',
          TailcatNode() => 'tailcat',
          CloudflareNode() => 'cloudflare',
          _ => 'direct',
        };
      }
    }
    return 'direct';
  }

  /// Converts a [RouteDialException] from an SSH dial into a non-retryable
  /// [SSHErr] (for configuration/proxy denials) or rethrows the primary error
  /// with its original stack trace, strictly via typed fields (#2107).
  static Never rethrowSshDialException(RouteDialException e, {Spi? spi}) {
    final primary = e.primaryError;
    if (primary is RouteConfigurationException) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: primary.message,
        cause: primary,
        retryable: false,
      );
    }
    if (primary is ProxyDenialException) {
      throw SSHErr(
        type: SSHErrType.auth,
        message: primary.message,
        cause: primary.cause,
        retryable: false,
      );
    }
    Error.throwWithStackTrace(primary, e.primaryStackTrace);
  }

  /// Unified SSH dial entry point shared by `ServerNotifier` and
  /// `TerminalSession` (#2107):
  /// - emits `Diag.crumb` telemetry,
  /// - wires `conn.client.done` to release underlying hop leases / transports,
  /// - converts `RouteDialException` (`RouteConfigurationException` /
  ///   `ProxyDenialException`) into non-retryable `SSHErr` strictly via typed
  ///   fields (never string matching).
  static Future<SshConnection> dialSsh(
    Spi spi, {
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 5),
    void Function(GenSSHClientStatus)? onStatus,
    Map<String, String>? privateKeysByKeyId,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    Map<String, String>? knownHostFingerprints,
    List<HostCertAuthority>? hostCertAuthorities,
    HostKeyPersistCallback? onHostKeyAccepted,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    NonInteractiveSsh? unattended,
    bool? allowBrowserAuth,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    bool returnHostKeyMismatchDirectly = true,
  }) async {
    final via = diagViaForSpi(spi);
    if (Diag.enabled) {
      final primaryNode = SpiRouteQuery.primarySshNodeOf(spi);
      final viaNode =
          primaryNode?.via != null && getIt.isRegistered<NodeStore>()
          ? Stores.node.fetchOne(primaryNode!.via!)
          : null;
      Diag.crumb(
        SbDiag.server,
        'ssh connect',
        data: {
          'server': Redact.id(spi.id),
          'host': viaNode is TailcatNode
              ? TailcatNode.displayHost
              : Redact.host(primaryNode?.host ?? spi.name),
          'via': via,
        },
      );
    }

    onStatus?.call(GenSSHClientStatus.socket);

    // When test dial hooks are active, isolate the hop pool per call unless
    // the caller supplied one so mock jump clients never bleed across tests.
    final isolatedPool = sshHopPool == null && SshDialHooks.current != null
        ? HopPool<SSHClient>(idleTimeout: const Duration(seconds: 30))
        : null;

    final effectiveMode = resolveDialMode(mode, spi.dialMode);
    try {
      final result = await dialSpi(
        spi,
        allowed: const {NodeKind.ssh},
        preferNodeId: preferNodeId,
        mode: effectiveMode,
        cancel: cancel,
        timeout: timeout,
        onStatus: onStatus,
        privateKeysByKeyId: privateKeysByKeyId,
        tailscaleAccountsById: tailscaleAccountsById,
        tailscaleStateRoot: tailscaleStateRoot,
        onKeyboardInteractive: onKeyboardInteractive,
        knownHostFingerprints: knownHostFingerprints,
        hostCertAuthorities: hostCertAuthorities,
        onHostKeyAccepted: onHostKeyAccepted,
        onHostKeyPrompt: onHostKeyPrompt,
        unattended: unattended,
        allowBrowserAuth: allowBrowserAuth,
        promptQueue: promptQueue,
        sshHopPool: sshHopPool ?? isolatedPool ?? sharedSshHopPool,
        monitorHopPool: monitorHopPool,
        dialers: dialers,
        dialer: dialer,
        returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
      );
      final conn = result.connection as SshConnection;
      unawaited(
        conn.client.done.catchError((_) {}).whenComplete(() {
          conn.release();
          isolatedPool?.dispose();
        }),
      );
      return conn;
    } on RouteDialException catch (e) {
      isolatedPool?.dispose();
      final primary = e.primaryError;
      if (Diag.enabled) {
        Diag.crumb(
          SbDiag.server,
          'ssh connect failed',
          level: DiagLevel.warning,
          data: {'via': via, 'at': 'route', 'error': Redact.error(primary)},
        );
      }
      rethrowSshDialException(e, spi: spi);
    } catch (e) {
      isolatedPool?.dispose();
      if (Diag.enabled) {
        Diag.crumb(
          SbDiag.server,
          'ssh connect failed',
          level: DiagLevel.warning,
          data: {'via': via, 'at': 'route', 'error': Redact.error(e)},
        );
      }
      rethrow;
    }
  }

  /// Acquires a single-flight, reference-counted [RouteMonitorLease] for
  /// [spi]'s Monitor routes (#2107):
  /// - concurrent callers (status poll, `ensureExec`, history, `ServerTcpDialer`)
  ///   share one dial and one login per agent;
  /// - reads `/capabilities` once after dialing so `supportsStreamHalfClose`
  ///   is populated before tunneling;
  /// - callers call `lease.invalidate()` on transport errors to evict stale
  ///   routes (e.g. LAN -> WAN failover).
  /// Canonical JSON signature of [nodeId]'s full route chain inside [graph]
  /// (destination, upstream hops, credentials, Tailscale accounts, and pending
  /// refs), or null if [nodeId] is absent or disabled in [graph].
  static String? routeChainSignatureFor(RouteGraph graph, String nodeId) {
    if (!graph.routes.any((r) => r.enabled && r.nodeId == nodeId)) {
      return null;
    }
    final dest = graph.nodes[nodeId];
    if (dest == null) return null;
    return jsonEncode(
      routeChainPayload(
        dest,
        nodesById: graph.nodes,
        credentialsById: graph.credentials,
        tailscaleAccountsById: graph.tailscaleAccounts,
        pendingNodeVias: graph.pendingNodeVias,
        pendingNodeCreds: graph.pendingNodeCreds,
      ),
    );
  }

  /// Canonical hash of the upstream `via` hop path (routing targets without
  /// credentials) for [node] on [spi] (or [graph] when provided), or null when
  /// [node] is direct (`node.via == null`).
  ///
  /// Used by `RemoteAgentTasks` to distinguish independent Monitor nodes that
  /// share a loopback URL (e.g. `http://127.0.0.1:3779`) reached through
  /// different upstream SSH/relay/Tailscale hops.
  static String? monitorViaRoutingKeyFor(
    Spi spi,
    MonitorNode node, {
    RouteGraph? graph,
  }) {
    if (node.via == null) return null;
    final Map<String, Node> nodesById;
    final Map<String, String> pendingNodeVias;
    final Map<String, TailscaleAccount> tailscaleAccountsById;
    if (graph != null) {
      nodesById = graph.nodes;
      pendingNodeVias = graph.pendingNodeVias;
      tailscaleAccountsById = graph.tailscaleAccounts;
    } else {
      final (:planner, effectiveSpi: _, serverNames: _, hookServers: _) =
          _prepareFromSpi(spi);
      nodesById = planner.nodesById;
      pendingNodeVias = planner.pendingNodeVias;
      tailscaleAccountsById = planner.tailscaleAccountsById;
    }
    final hops = <Map<String, Object?>>[];
    final visited = <String>{node.id};
    String? curId = node.via;
    while (curId != null && visited.add(curId)) {
      final hop = nodesById[curId];
      if (hop == null) {
        hops.add({
          'kind': 'missing',
          'id': curId,
          'pending': ?pendingNodeVias[curId],
        });
        break;
      }
      hops.add(switch (hop) {
        SshNode() => {
          'kind': 'ssh',
          'host': hop.host.trim().toLowerCase(),
          'port': hop.port,
        },
        MonitorNode() => {
          'kind': 'monitor',
          'url': hop.url
              .replace(
                scheme: hop.url.scheme.toLowerCase(),
                host: hop.url.host.toLowerCase(),
              )
              .toString()
              .trim(),
        },
        TailscaleNode() => () {
          final accountId = hop.accountId.trim();
          final account = tailscaleAccountsById[accountId];
          final rawControl = account?.controlUrl?.trim() ?? '';
          String? controlUrl;
          if (account != null) {
            if (rawControl.isEmpty) {
              controlUrl = '';
            } else {
              final uri = Uri.tryParse(rawControl);
              controlUrl = uri != null
                  ? uri
                        .replace(
                          scheme: uri.scheme.toLowerCase(),
                          host: uri.host.toLowerCase(),
                        )
                        .toString()
                        .replaceFirst(RegExp(r'/+$'), '')
                  : rawControl.replaceFirst(RegExp(r'/+$'), '');
            }
          }
          return <String, Object?>{
            'kind': 'tailscale',
            'accountId': accountId,
            'controlUrl': ?controlUrl,
          };
        }(),
        ProxyNode() => {
          'kind': 'proxy',
          'type': hop.type.name,
          'host': hop.host.trim().toLowerCase(),
          'port': hop.port,
        },
        CommandNode() => {
          'kind': 'command',
          'command': hop.command,
        },
        TailcatNode() => {
          'kind': 'tailcat',
          'address': hop.address,
          'derpMapUrl': hop.derpMapUrl,
        },
        CloudflareNode() => {
          'kind': 'cloudflare',
          'hostname': hop.hostname,
        },
        LocalNode() => {'kind': 'local'},
      });
      curId = hop.via;
    }
    return routeConfigDigest({'hops': hops});
  }

  /// Computes a deterministic digest of the host-trust (`knownHostFingerprints`)
  /// and private-key PEM inputs effective for SSH hops along enabled Monitor
  /// routes in [effectiveSpi]/[planner], or empty string when no SSH hop exists.
  static String _monitorSshTrustAndKeyDigest(
    Spi effectiveSpi,
    RoutePlanner planner, {
    required Map<String, String> knownHostFingerprints,
    required Map<String, String> privateKeysByKeyId,
    Set<String>? allowedNodeIds,
  }) {
    final sshHops = <SshNode>[];
    final visited = <String>{};
    for (final r in effectiveSpi.routes) {
      if (!r.enabled) continue;
      if (allowedNodeIds != null && !allowedNodeIds.contains(r.nodeId)) {
        continue;
      }
      final dest = planner.nodesById[r.nodeId];
      if (dest is! MonitorNode) continue;
      String? curId = dest.via;
      while (curId != null && visited.add(curId)) {
        final hop = planner.nodesById[curId];
        if (hop == null) break;
        if (hop is SshNode) sshHops.add(hop);
        curId = hop.via;
      }
    }
    if (sshHops.isEmpty) return '';
    sshHops.sort((a, b) => a.id.compareTo(b.id));
    final hostEntries = <String, String>{};
    final keyEntries = <String, String>{};
    for (final hop in sshHops) {
      for (final entry in knownHostFingerprints.entries) {
        if (splitHostKeyStorageKey(entry.key).$1 == hop.id) {
          hostEntries[entry.key] = entry.value;
        }
      }
      final cred = planner.credentialsById[hop.credentialId];
      if (cred is route.SshCredential) {
        for (final ref in cred.keyRefsAt(hop.id)) {
          keyEntries[ref] = privateKeysByKeyId[ref] ?? '';
        }
      }
    }
    final sortedHosts = hostEntries.keys.toList()..sort();
    final sortedKeys = keyEntries.keys.toList()..sort();
    return routeConfigDigest({
      'hosts': [for (final k in sortedHosts) [k, hostEntries[k]]],
      'keys': [for (final k in sortedKeys) [k, keyEntries[k]]],
    });
  }

  static Future<RouteMonitorLease> acquireMonitor(
    Spi spi, {
    RouteGraph? graph,
    Map<String, String>? privateKeysByKeyId,
    String? preferNodeId,
    String? onlyNodeId,
    Set<String>? allowedNodeIds,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 15),
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    NonInteractiveSsh? unattended,
  }) async {
    final Set<String>? effectiveAllowed = onlyNodeId != null
        ? (allowedNodeIds == null
            ? {onlyNodeId}
            : allowedNodeIds.intersection({onlyNodeId}))
        : allowedNodeIds;
    final ({
      Spi effectiveSpi,
      RoutePlanner planner,
      Map<String, String> serverNames,
      Map<String, Spi> hookServers,
    })
    prepared;
    if (graph != null) {
      final effectiveSpi = Spi(
        id: graph.serverId,
        name: graph.serverName,
        routes: graph.routes,
        dialMode: graph.dialMode,
        sshUsage: graph.sshUsage,
      );
      prepared = (
        effectiveSpi: effectiveSpi,
        planner: RoutePlanner(
          nodesById: graph.nodes,
          credentialsById: graph.credentials,
          tailscaleAccountsById: graph.tailscaleAccounts,
          pendingNodeVias: graph.pendingNodeVias,
          pendingNodeCreds: graph.pendingNodeCreds,
        ),
        serverNames: graph.serverNames,
        hookServers: {spi.id: spi},
      );
    } else {
      prepared = _prepareFromSpi(
        spi,
        tailscaleAccountsById: tailscaleAccountsById,
      );
    }
    final (:effectiveSpi, :planner, :serverNames, :hookServers) = prepared;

    final Map<String, String>? preloadedKeyMap = privateKeysByKeyId != null
        ? Map<String, String>.of(privateKeysByKeyId)
        : null;
    final Map<String, String>? capturedStoredKeyMap =
        preloadedKeyMap == null && graph != null
        ? <String, String>{
            for (final e in graph.privateKeys.entries)
              route.SshCredential.keyRefForId(e.key): e.value.key,
          }
        : null;

    final liveHostKeys = loadKnownHostFingerprints();
    final liveStoredKeys = getIt.isRegistered<PrivateKeyStore>()
        ? <String, String>{
            for (final k in Stores.key.fetch())
              route.SshCredential.keyRefForId(k.id): k.key,
          }
        : const <String, String>{};
    final effectiveHostKeys = graph?.knownHostFingerprints ?? liveHostKeys;
    final effectiveKeysForPool =
        preloadedKeyMap ?? capturedStoredKeyMap ?? liveStoredKeys;

    final baseKey = _monitorPoolKey(
      effectiveSpi,
      planner,
      allowedNodeIds: effectiveAllowed,
      knownHostFingerprints: effectiveHostKeys,
      privateKeysByKeyId: effectiveKeysForPool,
    );
    final HopPoolKey key;
    if (graph != null || preloadedKeyMap != null) {
      final liveSpi = getIt.isRegistered<ServerStore>()
          ? Stores.server.fetchOne(effectiveSpi.id)
          : spi;
      final matchesLive =
          liveSpi != null &&
          monitorConfigDigest(liveSpi) == baseKey.configDigest;
      // When a frozen snapshot (or explicit key override) differs from live
      // store config, host-key trust, or SSH keys, isolate its pool nodeId so
      // queued transfers never reuse a differently-authenticated warm lease or
      // evict live connections.
      key = matchesLive
          ? baseKey
          : HopPoolKey(
              nodeId: 'snap:${effectiveSpi.id}:${baseKey.configDigest}',
              configDigest: baseKey.configDigest,
              partition: baseKey.partition,
            );
    } else {
      key = baseKey;
    }
    final token = cancel ?? DialCancel();
    final lease = await _sharedRouteMonitorPool.acquire(
      key,
      dial: (flightCancel) async {
        final candidates = [
          for (final c in planner.candidates(
            effectiveSpi,
            preferNodeId: preferNodeId,
            allowed: const {NodeKind.monitor},
          ))
            if (effectiveAllowed == null ||
                effectiveAllowed.contains(c.route.nodeId))
              c,
        ];
        if (candidates.isEmpty) {
          throw RouteConfigurationException(
            'No enabled Monitor routes for server ${spi.name}',
          );
        }
        final hostKeys = graph != null
            ? Map<String, String>.of(graph.knownHostFingerprints)
            : loadKnownHostFingerprints();
        final allKeys = graph == null && getIt.isRegistered<PrivateKeyStore>()
            ? {for (final k in Stores.key.fetch()) k.id: k}
            : const <String, PrivateKeyInfo>{};
        final dialSnapshot =
            graph ??
            planner.snapshot(
              effectiveSpi,
              privateKeysById: allKeys,
              knownHostFingerprints: hostKeys,
              serverNamesById: serverNames,
              cloudflareTokenOf: _lookupCloudflareToken,
            );
        final context = RouteDialContext(
          spi: effectiveSpi,
          nodesById: planner.nodesById,
          credentialsById: planner.credentialsById,
          tailscaleAccountsById: planner.tailscaleAccountsById,
          privateKeysByKeyId: preloadedKeyMap,
          storedPrivateKeysByKeyId: capturedStoredKeyMap,
          knownHostFingerprints: hostKeys,
          hostCertAuthorities: loadHostCertAuthorities(),
          serverNamesById: serverNames,
          hookServersById: hookServers,
          tailscaleStateRoot: tailscaleStateRoot,
          timeout: timeout,
          unattended: unattended,
          allowBrowserAuth: false,
          cloudflareTokens: dialSnapshot.cloudflareTokens,
          sshHopPool: sshHopPool,
          monitorHopPool: monitorHopPool,
          dialers: dialers,
        );
        final MonitorConnection conn;
        try {
          final res = await dialer.dial(
            candidates,
            context: context,
            mode: resolveDialMode(mode, effectiveSpi.dialMode),
            cancel: flightCancel,
          );
          conn = res.connection as MonitorConnection;
          conn.dialedGraph = dialSnapshot;
          _monitorRefused.remove(conn.route.nodeId);
        } on RouteDialException catch (e) {
          final err = e.primaryError;
          // Nothing but the link failing, whichever hop (SSH, Tailscale, a
          // proxy) said so: what a Monitor caller knows as a network error.
          if (err is! MonitorHttpErr &&
              e.failures.every(
                (f) => f.failureClass == DialFailureClass.unreachable,
              )) {
            Error.throwWithStackTrace(
              MonitorHttpErr(type: MonitorHttpErrType.net, message: '$err'),
              e.primaryStackTrace,
            );
          }
          Error.throwWithStackTrace(err, e.primaryStackTrace);
        }

        // Aborts promptly if every waiter cancels mid-request.
        final disposeCapsCancel = flightCancel.listen(conn.release);
        try {
          await _readMonitorCapabilities(
            conn,
            timeout: timeout,
            cancel: flightCancel,
          );
        } finally {
          disposeCapsCancel();
        }
        if (flightCancel.isCancelled) {
          conn.release();
          throw const DialCancelledException();
        }
        return conn;
      },
      isAlive: (conn) => conn.client.isAlive,
      close: (conn) => conn.release(),
      cancel: token,
    );
    return RouteMonitorLease._(lease);
  }

  /// Acquires a pooled Monitor lease for [spi], reads `/api/v1/capabilities`
  /// (reusing any capabilities snapshot captured during dialing), invalidates
  /// the lease on transport failure, and releases the lease before returning.
  static Future<MonitorCapabilities> probeMonitorCapabilities(
    Spi spi, {
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 15),
  }) async => (await probeMonitorCapabilitiesWithNode(
    spi,
    preferNodeId: preferNodeId,
    mode: mode,
    cancel: cancel,
    timeout: timeout,
  )).caps;

  /// Like [probeMonitorCapabilities], also returning the [MonitorNode.id] and
  /// dial-time [RouteGraph] of the agent that answered so callers can pin
  /// follow-up writes/transfers/PTY opens to that exact route.
  static Future<({MonitorCapabilities caps, String nodeId, RouteGraph? graph})>
  probeMonitorCapabilitiesWithNode(
    Spi spi, {
    String? preferNodeId,
    String? onlyNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final lease = await acquireMonitor(
      spi,
      preferNodeId: preferNodeId,
      onlyNodeId: onlyNodeId,
      mode: mode,
      cancel: cancel,
      timeout: timeout,
    );
    try {
      if (cancel?.isCancelled == true) throw const DialCancelledException();
      if (lease.connection.takeInitialCapabilities(
            maxAge: const Duration(seconds: 30),
          )
          case final cached?) {
        return (
          caps: cached,
          nodeId: lease.route.nodeId,
          graph: lease.connection.dialedGraph,
        );
      }
      final capsFuture = lease.client.capabilities();
      if (cancel == null) {
        return (
          caps: await capsFuture,
          nodeId: lease.route.nodeId,
          graph: lease.connection.dialedGraph,
        );
      }
      // Keep cancellation active during the capability HTTP request without
      // disposing the shared pooled client.
      final raced = Completer<MonitorCapabilities>();
      final disposeCancel = cancel.listen(() {
        if (!raced.isCompleted) {
          raced.completeError(const DialCancelledException());
        }
      });
      unawaited(
        capsFuture.then(
          (caps) {
            if (!raced.isCompleted) raced.complete(caps);
          },
          onError: (Object e, StackTrace s) {
            if (isMonitorTransportError(e)) lease.invalidate();
            if (!raced.isCompleted) raced.completeError(e, s);
          },
        ),
      );
      try {
        return (
          caps: await raced.future,
          nodeId: lease.route.nodeId,
          graph: lease.connection.dialedGraph,
        );
      } finally {
        disposeCancel();
      }
    } catch (e) {
      if (isMonitorTransportError(e)) lease.invalidate();
      rethrow;
    } finally {
      lease.release();
    }
  }

  /// Initial backoff after a Monitor route refuses credentials before
  /// [promoteMonitorAhead] retries it with an unchanged local config digest.
  static const monitorRefusalInitialBackoff = Duration(minutes: 5);

  /// Cap on exponential backoff for repeated Monitor credential refusals.
  static const monitorRefusalMaxBackoff = Duration(hours: 1);

  /// Dials the enabled Monitor routes ahead of [lease]'s, in route order, and
  /// on success makes that connection the server's pooled one: every holder
  /// of the old lease moves to it on its next acquisition. Signed in before
  /// anything switches; a route whose credential the agent refused backs off
  /// exponentially (and resets immediately if its configuration changes) so
  /// primary failback retries automatically once the remote credential
  /// recovers without spamming the agent. Returns whether it switched.
  static Future<bool> promoteMonitorAhead(
    Spi spi,
    RouteMonitorLease lease, {
    Duration timeout = const Duration(seconds: 15),
    DateTime? now,
  }) async {
    final currentTime = now ?? DateTime.now();
    final (:effectiveSpi, :planner, :serverNames, :hookServers) =
        _prepareFromSpi(spi);
    final key = _monitorPoolKey(effectiveSpi, planner);
    if (key != lease._lease.key) return false;
    String refusalKey(RouteCandidate c) => routeConfigDigest(
      routeChainPayload(
        c.destination,
        nodesById: planner.nodesById,
        credentialsById: planner.credentialsById,
        tailscaleAccountsById: planner.tailscaleAccountsById,
      ),
    );
    final ahead = <RouteCandidate>[];
    for (final c in planner.candidates(
      effectiveSpi,
      allowed: const {NodeKind.monitor},
    )) {
      if (c.route.nodeId == lease.route.nodeId) break;
      // A fresh dial in route order stops at the first pending route, so never
      // promote a lower route past an unresolved higher-priority route.
      if (c.isPending) break;
      final refused = _monitorRefused[c.route.nodeId];
      if (refused != null &&
          refused.digest == refusalKey(c) &&
          currentTime.isBefore(refused.until)) {
        continue;
      }
      ahead.add(c);
    }
    if (ahead.isEmpty) return false;

    void recordMonitorRefusals(Iterable<RouteAttemptFailure> failures) {
      for (final f in failures) {
        if (f.failureClass != DialFailureClass.authentication) continue;
        for (final c in ahead) {
          // Record only the Monitor destination's own credential refusal, not
          // an upstream SSH bastion's authentication failure.
          if (c.route.nodeId == f.route.nodeId &&
              f.failingNodeId == c.destination.id) {
            final digest = refusalKey(c);
            final prev = _monitorRefused[c.route.nodeId];
            final attempts = (prev != null && prev.digest == digest)
                ? prev.attempts + 1
                : 1;
            final shift = (attempts - 1).clamp(0, 6);
            final rawDelay = Duration(
              milliseconds: monitorRefusalInitialBackoff.inMilliseconds << shift,
            );
            final delay = rawDelay > monitorRefusalMaxBackoff
                ? monitorRefusalMaxBackoff
                : rawDelay;
            _monitorRefused[c.route.nodeId] = (
              digest: digest,
              until: currentTime.add(delay),
              attempts: attempts,
            );
          }
        }
      }
    }

    final pool = _sharedRouteMonitorPool;
    final dialEpoch = pool.epoch;
    final cancel = DialCancel();
    final hostKeys = loadKnownHostFingerprints();
    final allKeys = getIt.isRegistered<PrivateKeyStore>()
        ? {for (final k in Stores.key.fetch()) k.id: k}
        : const <String, PrivateKeyInfo>{};
    final dialSnapshot = planner.snapshot(
      effectiveSpi,
      privateKeysById: allKeys,
      knownHostFingerprints: hostKeys,
      serverNamesById: serverNames,
      cloudflareTokenOf: _lookupCloudflareToken,
    );
    final MonitorConnection conn;
    try {
      final res = await defaultDialer.dial(
        ahead,
        context: RouteDialContext(
          spi: effectiveSpi,
          nodesById: planner.nodesById,
          credentialsById: planner.credentialsById,
          tailscaleAccountsById: planner.tailscaleAccountsById,
          knownHostFingerprints: hostKeys,
          hostCertAuthorities: loadHostCertAuthorities(),
          serverNamesById: serverNames,
          hookServersById: hookServers,
          timeout: timeout,
          unattended: NonInteractiveSsh(),
          cloudflareTokens: dialSnapshot.cloudflareTokens,
        ),
        cancel: cancel,
      );
      recordMonitorRefusals(res.priorFailures);
      conn = res.connection as MonitorConnection;
      conn.dialedGraph = dialSnapshot;
    } on RouteDialException catch (e) {
      recordMonitorRefusals(e.failures);
      return false;
    }
    _monitorRefused.remove(conn.route.nodeId);
    await _readMonitorCapabilities(conn, timeout: timeout, cancel: cancel);
    return pool.install(
      key,
      conn,
      dialEpoch: dialEpoch,
      isAlive: (c) => c.client.isAlive,
      close: (c) => c.release(),
      replacing: lease._lease,
    );
  }

  /// Monitor routes whose credential the agent refused, by route node id, with
  /// the refused digest, backoff expiry time, and consecutive refusal count.
  static final _monitorRefused =
      <String, ({String digest, DateTime until, int attempts})>{};

  /// Populates `client.supportsStreamHalfClose` and caches the fetched
  /// `MonitorCapabilities` on [conn] once per pooled connection without
  /// failing on older agents or transient errors.
  static Future<void> _readMonitorCapabilities(
    MonitorConnection conn, {
    required Duration timeout,
    required DialCancel cancel,
  }) async {
    try {
      await Future.any<void>([
        conn.client.capabilities().timeout(timeout).then((caps) {
          conn.initialCapabilities = caps;
          conn.initialCapabilitiesAt = DateTime.now();
        }),
        cancel.onCancel,
      ]);
    } catch (_) {}
  }

  static HopPoolKey _monitorPoolKey(
    Spi spi,
    RoutePlanner planner, {
    Set<String>? allowedNodeIds,
    Map<String, String>? knownHostFingerprints,
    Map<String, String>? privateKeysByKeyId,
  }) {
    // Always hash the full enabled Monitor route configuration (plus SSH hop
    // host-key trust and stored key material) regardless of `allowedNodeIds`
    // so pinned and unpinned partitions share one consistent configDigest,
    // while key or host-trust rotations cleanly retire stale warm leases.
    final candidates = planner.candidates(
      spi,
      allowed: const {NodeKind.monitor},
    );
    final effectiveHostKeys =
        knownHostFingerprints ?? loadKnownHostFingerprints();
    final effectiveKeys =
        privateKeysByKeyId ??
        (getIt.isRegistered<PrivateKeyStore>()
            ? <String, String>{
                for (final k in Stores.key.fetch())
                  route.SshCredential.keyRefForId(k.id): k.key,
              }
            : const <String, String>{});
    final sshTrustDigest = _monitorSshTrustAndKeyDigest(
      spi,
      planner,
      knownHostFingerprints: effectiveHostKeys,
      privateKeysByKeyId: effectiveKeys,
    );
    final payload = {
      'dialMode': spi.dialMode?.name,
      if (sshTrustDigest.isNotEmpty) 'sshTrust': sshTrustDigest,
      'routes': [
        for (final c in candidates)
          {
            'route': c.route.nodeId,
            'pendingRef': ?c.pendingRefNodeId,
            if (!c.isPending)
              'chain': routeChainPayload(
                c.destination,
                nodesById: planner.nodesById,
                credentialsById: planner.credentialsById,
                tailscaleAccountsById: planner.tailscaleAccountsById,
                pendingNodeVias: planner.pendingNodeVias,
                pendingNodeCreds: planner.pendingNodeCreds,
              ),
          },
      ],
    };
    final String partition;
    if (allowedNodeIds == null) {
      partition = '';
    } else {
      final sorted = allowedNodeIds.toList()..sort();
      partition = 'pin:${jsonEncode(sorted)}';
    }
    return HopPoolKey(
      nodeId: spi.id,
      configDigest: routeConfigDigest(payload),
      partition: partition,
    );
  }

  /// Opens a raw TCP stream to [host]:[port] through [viaNodeId]'s upstream
  /// hop chain (for example, to inspect a Monitor TLS certificate over a proxy
  /// or jump host before saving) and bridges it onto a loopback [Socket]
  /// (#2107).
  static Future<({Socket socket, void Function() abort})> openTcpViaHop({
    required String host,
    required int port,
    required String viaNodeId,
    required Map<String, Node> nodesById,
    required Map<String, route.Credential> credentialsById,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final accounts = <String, TailscaleAccount>{...?tailscaleAccountsById};
    if (getIt.isRegistered<TailscaleAccountStore>()) {
      for (final a in Stores.tailscaleAccount.fetch()) {
        accounts.putIfAbsent(a.id, () => a);
      }
    }
    final allServers = getIt.isRegistered<ServerStore>()
        ? Stores.server.fetch()
        : const <Spi>[];
    final serverNames = <String, String>{
      for (final s in allServers) s.id: s.name,
    };
    final hookServers = <String, Spi>{
      for (final s in allServers) s.id: s,
    };
    // Fail closed if any hop along the upstream `via` chain still has an
    // unresolved pending `via` or optional proxy `credential` reference in
    // `sync_state`, so certificate inspection never bypasses a pending hop or
    // dials an authenticated proxy without its pending credentials.
    if (getIt.isRegistered<ServerStore>()) {
      final pendingVias = PendingRefs.allNodeVias(Stores.server.db);
      final pendingCreds = PendingRefs.allNodeCreds(Stores.server.db);
      final seen = <String>{};
      String? cur = viaNodeId;
      while (cur != null) {
        if (!seen.add(cur)) {
          throw RouteConfigurationException('Cycle detected at node $cur', nodeId: cur);
        }
        if (pendingVias.containsKey(cur)) {
          throw RouteConfigurationException(
            'Hop node $cur has unresolved pending via reference',
            nodeId: cur,
          );
        }
        if (pendingCreds.containsKey(cur)) {
          throw RouteConfigurationException(
            'Hop node $cur has unresolved pending credential reference',
            nodeId: cur,
          );
        }
        cur = nodesById[cur]?.via;
      }
    }
    const probeId = '__cert_probe__';
    final probeNode = MonitorNode(
      id: probeId,
      url: Uri(scheme: 'https', host: host, port: port),
      credentialId: '',
      via: viaNodeId,
    );
    final probeSpi = Spi(
      id: probeId,
      name: host,
      routes: const [ServerRoute(nodeId: probeId)],
    );
    final context = RouteDialContext(
      spi: probeSpi,
      nodesById: {...nodesById, probeId: probeNode},
      credentialsById: credentialsById,
      tailscaleAccountsById: accounts,
      knownHostFingerprints: loadKnownHostFingerprints(),
      hostCertAuthorities: loadHostCertAuthorities(),
      serverNamesById: serverNames,
      hookServersById: hookServers,
      timeout: timeout,
      allowBrowserAuth: false,
      sshHopPool: sharedSshHopPool,
      monitorHopPool: sharedMonitorHopPool,
    );
    final cancel = DialCancel();
    final transport = await openTransportChainForNode(
      probeNode,
      context: context,
      cancel: cancel,
    );
    try {
      return await LoopbackSocketBridge.bridge(
        transport,
        timeout: timeout,
        cancel: cancel,
      );
    } catch (_) {
      transport.destroy();
      rethrow;
    }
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

  /// Dials [spi] through [RoutePlanner] + [RouteDialer] using the live stores
  /// (plus any caller-supplied proxy, Tailscale account, or hook-server
  /// overlays).
  /// The candidates and dial context [dialSpi] works from (#2107).
  static ({List<RouteCandidate> candidates, RouteDialContext context})
  _spiDial(
    Spi spi, {
    Set<NodeKind>? allowed,
    String? preferNodeId,
    Duration timeout = const Duration(seconds: 5),
    void Function(GenSSHClientStatus)? onStatus,
    Map<String, String>? privateKeysByKeyId,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    Map<String, String>? knownHostFingerprints,
    List<HostCertAuthority>? hostCertAuthorities,
    HostKeyPersistCallback? onHostKeyAccepted,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    NonInteractiveSsh? unattended,
    bool? allowBrowserAuth,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    bool returnHostKeyMismatchDirectly = true,
  }) {
    final (:effectiveSpi, :planner, :serverNames, :hookServers) =
        _prepareFromSpi(
          spi,
          tailscaleAccountsById: tailscaleAccountsById,
        );

    final candidates = planner.candidates(
      effectiveSpi,
      preferNodeId: preferNodeId,
      allowed: allowed,
    );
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
      allowBrowserAuth: allowBrowserAuth,
      promptQueue: promptQueue,
      sshHopPool: sshHopPool,
      monitorHopPool: monitorHopPool,
      dialers: dialers,
      returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
    );

    return (candidates: candidates, context: context);
  }

  static Future<RouteDialResult> dialSpi(
    Spi spi, {
    Set<NodeKind>? allowed,
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 5),
    void Function(GenSSHClientStatus)? onStatus,
    Map<String, String>? privateKeysByKeyId,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    Map<String, String>? knownHostFingerprints,
    List<HostCertAuthority>? hostCertAuthorities,
    HostKeyPersistCallback? onHostKeyAccepted,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    NonInteractiveSsh? unattended,
    bool? allowBrowserAuth,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    bool returnHostKeyMismatchDirectly = true,
  }) async {
    final (:candidates, :context) = _spiDial(
      spi,
      allowed: allowed,
      preferNodeId: preferNodeId,
      timeout: timeout,
      onStatus: onStatus,
      privateKeysByKeyId: privateKeysByKeyId,
      tailscaleAccountsById: tailscaleAccountsById,
      tailscaleStateRoot: tailscaleStateRoot,
      onKeyboardInteractive: onKeyboardInteractive,
      knownHostFingerprints: knownHostFingerprints,
      hostCertAuthorities: hostCertAuthorities,
      onHostKeyAccepted: onHostKeyAccepted,
      onHostKeyPrompt: onHostKeyPrompt,
      unattended: unattended,
      allowBrowserAuth: allowBrowserAuth,
      promptQueue: promptQueue,
      sshHopPool: sshHopPool,
      monitorHopPool: monitorHopPool,
      dialers: dialers,
      returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
    );
    if (candidates.isEmpty) {
      final err = RouteConfigurationException(
        'No enabled routes for server ${spi.name}',
      );
      try {
        await dialer.dial(
          const [],
          context: context,
          mode: resolveDialMode(mode, context.spi.dialMode),
          cancel: cancel,
        );
      } on RouteDialException {
        throw RouteDialException([
          RouteAttemptFailure(
            route: const ServerRoute(nodeId: ''),
            failureClass: DialFailureClass.configuration,
            error: err,
            stackTrace: StackTrace.current,
          ),
        ]);
      }
    }
    return dialer.dial(
      candidates,
      context: context,
      mode: resolveDialMode(mode, context.spi.dialMode),
      cancel: cancel,
    );
  }

  /// The [SSHClient] a dial gives [spi]'s first SSH route (or [preferNodeId]),
  /// over a freshly opened transport, before its handshake: what that route
  /// is configured to authenticate with.
  @visibleForTesting
  static Future<SSHClient> buildSshClient(
    Spi spi, {
    String? preferNodeId,
    Duration timeout = const Duration(seconds: 5),
    Map<String, String>? privateKeysByKeyId,
    Map<String, String>? knownHostFingerprints,
    List<HostCertAuthority>? hostCertAuthorities,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    Future<bool> Function(HostKeyPromptInfo info)? onHostKeyPrompt,
    HostKeyPersistCallback? onHostKeyAccepted,
  }) async {
    final (:candidates, :context) = _spiDial(
      spi,
      allowed: const {NodeKind.ssh},
      preferNodeId: preferNodeId,
      timeout: timeout,
      privateKeysByKeyId: privateKeysByKeyId,
      knownHostFingerprints: knownHostFingerprints,
      hostCertAuthorities: hostCertAuthorities,
      onKeyboardInteractive: onKeyboardInteractive,
      onHostKeyPrompt: onHostKeyPrompt,
      onHostKeyAccepted: onHostKeyAccepted,
    );
    // As a dial does: a pending route ahead fails closed, never skipped.
    final candidate = candidates.firstOrNull;
    if (candidate == null || candidate.isPending) {
      throw RouteConfigurationException(
        'No dialable SSH route for ${spi.name}',
        nodeId: candidate?.pendingRefNodeId,
      );
    }
    final node = candidate.destination as SshNode;
    final cancel = DialCancel();
    final transport = await openTransportChainForNode(
      node,
      context: context,
      cancel: cancel,
    );
    final built = await buildSshClientForNode(
      node,
      transport: transport,
      context: context,
      siblingNodeIds: RouteDialer.sshSiblingIdsOf(candidates),
      cancel: cancel,
    );
    return built.client;
  }

  /// Builds a self-contained, isolate-safe [RouteGraph] snapshot for [spi]
  /// from the live route stores (#2107).
  static RouteGraph snapshotGraph(
    Spi spi, {
    Map<String, String>? knownHostFingerprints,
    Map<String, TailscaleAccount>? tailscaleAccountsById,
  }) {
    final (:effectiveSpi, :planner, :serverNames, hookServers: _) =
        _prepareFromSpi(
          spi,
          tailscaleAccountsById: tailscaleAccountsById,
        );
    final allKeys = getIt.isRegistered<PrivateKeyStore>()
        ? {for (final k in Stores.key.fetch()) k.id: k}
        : const <String, PrivateKeyInfo>{};
    return planner.snapshot(
      effectiveSpi,
      privateKeysById: allKeys,
      knownHostFingerprints:
          knownHostFingerprints ?? loadKnownHostFingerprints(),
      serverNamesById: serverNames,
      cloudflareTokenOf: _lookupCloudflareToken,
    );
  }

  /// [graph] with the Cloudflare Access tokens the store holds now: a queued
  /// transfer dials long after it was captured, and a sign-in since (or an
  /// expiry) changes what it should send.
  static RouteGraph withCurrentCloudflareTokens(RouteGraph graph) {
    // Nothing to read them from (a worker, a test): keep what was captured.
    if (!getIt.isRegistered<CloudflareTokenStore>()) return graph;
    final tokens = <String, String>{};
    for (final node in graph.nodes.values) {
      if (node is! SshNode) continue;
      final via = node.via == null ? null : graph.nodes[node.via!];
      if (via is! CloudflareNode || via.credentialId != null) continue;
      final target = via.effectiveHostname(node.host);
      final norm = CloudflareNode.normalizeHostname(target);
      if (norm.isEmpty || tokens.containsKey(norm)) continue;
      if (_lookupCloudflareToken(target) case final token?) tokens[norm] = token;
    }
    return graph.copyWith(cloudflareTokens: Map.unmodifiable(tokens));
  }

  static String? _lookupCloudflareToken(String host) {
    if (!getIt.isRegistered<CloudflareTokenStore>()) return null;
    return Stores.cloudflareToken.tokenForHost(host)?.appToken;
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
    bool allowBrowserAuth = false,
    PromptQueue? promptQueue,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
    bool returnHostKeyMismatchDirectly = true,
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
      pendingNodeCreds: graph.pendingNodeCreds,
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

    // When callers supply an explicit unlocked `privateKeysByKeyId` map (e.g.
    // after `SshTransferCreds.unlockKeys()` filtered out locked secondary keys),
    // treat it as authoritative so un-unlocked PEMs from `graph.privateKeys`
    // are never re-injected into a worker isolate without UI.
    final keyMap = privateKeysByKeyId != null
        ? Map<String, String>.of(privateKeysByKeyId)
        : <String, String>{
            for (final e in graph.privateKeys.entries)
              route.SshCredential.keyRefForId(e.key): e.value.key,
          };

    final context = RouteDialContext(
      spi: spi,
      nodesById: graph.nodes,
      credentialsById: graph.credentials,
      tailscaleAccountsById: graph.tailscaleAccounts,
      privateKeysByKeyId: keyMap,
      knownHostFingerprints: Map<String, String>.of(
        graph.knownHostFingerprints,
      ),
      hostCertAuthorities: hostCertAuthorities,
      serverNamesById: {...graph.serverNames, graph.serverId: graph.serverName},
      tailscaleStateRoot: tailscaleStateRoot,
      timeout: timeout,
      onStatus: onStatus,
      onKeyboardInteractive: onKeyboardInteractive,
      onHostKeyAccepted: onHostKeyAccepted,
      onHostKeyPrompt: onHostKeyPrompt,
      unattended: unattended,
      allowBrowserAuth: allowBrowserAuth,
      cloudflareTokens: graph.cloudflareTokens,
      promptQueue: promptQueue,
      sshHopPool: sshHopPool,
      monitorHopPool: monitorHopPool,
      dialers: dialers,
      returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
    );

    return dialer.dial(
      candidates,
      context: context,
      mode: resolveDialMode(mode, graph.dialMode),
      cancel: cancel,
    );
  }

  static ({
    Spi effectiveSpi,
    RoutePlanner planner,
    Map<String, String> serverNames,
    Map<String, Spi> hookServers,
  })
  _prepareFromSpi(
    Spi spi, {
    Map<String, TailscaleAccount>? tailscaleAccountsById,
  }) {
    final hasStores =
        getIt.isRegistered<ServerStore>() &&
        getIt.isRegistered<NodeStore>() &&
        getIt.isRegistered<CredentialStore>();

    // Fast path: canonical route-backed Spi backed by live stores.
    if (spi.routes.isNotEmpty && hasStores) {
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
          pendingNodeCreds: planner.pendingNodeCreds,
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

    final planner = RoutePlanner(
      nodesById: nodes,
      credentialsById: creds,
      tailscaleAccountsById: accounts,
      heldNodeIds:
          hasStores ? HeldRows.heldIds(Stores.server.db, 'node') : const {},
      heldCredentialIds: hasStores
          ? HeldRows.heldIds(Stores.server.db, 'credential')
          : const {},
      heldTailscaleAccountIds: hasStores
          ? HeldRows.heldIds(Stores.server.db, 'tailscale_account')
          : const {},
      pendingNodeVias: pendingVias,
      pendingNodeCreds: hasStores
          ? PendingRefs.allNodeCreds(Stores.server.db)
          : const {},
    );
    return (
      effectiveSpi: spi,
      planner: planner,
      serverNames: serverNames,
      hookServers: hookServers,
    );
  }
}
