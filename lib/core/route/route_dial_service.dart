import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:server_box/core/diag.dart';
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
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:server_box/src/rust/api/digest.dart';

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
  bool get isAlive =>
      !_lease.isReleased && !_lease.isSuperseded && client.isAlive;

  /// Evicts this lease's pooled connection (for example after a transport
  /// error when leaving a LAN) so the next [RouteDialService.acquireMonitor]
  /// dials fresh across all Monitor routes; other holders keep their session
  /// until they release it.
  void invalidate() => _lease.invalidate();

  void release() => _lease.release();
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
      HopPool<MonitorConnection>(idleTimeout: const Duration(seconds: 60));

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
  static Future<void> resetPoolsForTesting() => Future.wait([
    _sharedRouteMonitorPool.closeAll(),
    sharedSshHopPool.closeAll(),
    sharedMonitorHopPool.closeAll(),
  ]);

  /// Computes the deterministic BLAKE3 configuration digest of [spi]'s enabled
  /// Monitor routes (and their full `via` / credential / Tailscale closures).
  static String monitorConfigDigest(Spi spi) {
    final (:effectiveSpi, :planner, serverNames: _, hookServers: _) =
        _prepareFromSpi(spi);
    return _monitorPoolKey(effectiveSpi, planner).configDigest;
  }

  /// Whether [spi] has Monitor routes that require route-layer dialing
  /// (multiple enabled Monitor routes or any enabled Monitor route traversing
  /// a `via` hop).
  static bool usesRouteMonitorDial(Spi spi) {
    if (spi.routes.isEmpty || !getIt.isRegistered<NodeStore>()) return false;
    var monitorCount = 0;
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final n = Stores.node.fetchOne(r.nodeId);
      if (n is! MonitorNode) continue;
      monitorCount++;
      if (n.via != null || monitorCount > 1) return true;
    }
    return false;
  }

  /// Whether [error] indicates a Monitor transport/network failure that should
  /// evict the active pooled route connection so the next dial fails over to
  /// another Monitor route (e.g. LAN -> WAN). A relay's `targetUnreachable`
  /// is not one: the agent answered, only the address it was asked for did not.
  static bool isMonitorTransportError(Object error) {
    if (error is MonitorHttpErr) return error.type == MonitorHttpErrType.net;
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
          _ => 'direct',
        };
      }
    }
    // TODO(#2107): remove legacy Spi `via` inference once PR 7 drops old fields.
    final ssh = spi.ssh;
    return switch (ssh) {
      _ when spi.resolvedJumpIds.isNotEmpty => 'jump',
      _ when ssh?.proxyId != null && ssh!.proxyId!.trim().isNotEmpty =>
        'ssh_proxy',
      _ when ssh?.tailscaleAccountId != null &&
          ssh!.tailscaleAccountId!.trim().isNotEmpty =>
        'tailscale',
      _ when ssh?.proxyCommand != null => 'proxy',
      _ when ssh?.hasTailcat == true => 'tailcat',
      _ => 'direct',
    };
  }

  /// Converts a [RouteDialException] from an SSH dial into a non-retryable
  /// [SSHErr] (for configuration/proxy denials) or rethrows the primary error
  /// with its original stack trace, strictly via typed fields (#2107).
  static Never rethrowSshDialException(RouteDialException e, {Spi? spi}) {
    final primary = e.primaryError;
    if (primary is RouteConfigurationException) {
      final proxyId = spi?.ssh?.proxyId?.trim();
      final isMissingProxy =
          proxyId != null &&
          proxyId.isNotEmpty &&
          (primary.nodeId == proxyId ||
              primary.nodeId == RouteIds.proxyNode(proxyId));
      final msg = isMissingProxy
          ? 'SSH proxy not found ($proxyId): ${primary.message}'
          : primary.message;
      throw SSHErr(
        type: SSHErrType.connect,
        message: msg,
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

  /// Unified SSH dial entry point shared by `genClient`, `ServerNotifier`, and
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
    final via = diagViaForSpi(spi);
    final ssh = spi.ssh;
    if (Diag.enabled) {
      Diag.crumb(
        SbDiag.server,
        'ssh connect',
        data: {
          'server': Redact.id(spi.id),
          'host': ssh?.hasTailcat == true
              ? legacy.SshCredential.tailcatDisplayHost
              : Redact.host(ssh?.ip ?? spi.name),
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
        jumpSpisById: jumpSpisById,
        proxiesById: proxiesById,
        tailscaleAccountsById: tailscaleAccountsById,
        tailscaleStateRoot: tailscaleStateRoot,
        onKeyboardInteractive: onKeyboardInteractive,
        knownHostFingerprints: knownHostFingerprints,
        hostCertAuthorities: hostCertAuthorities,
        onHostKeyAccepted: onHostKeyAccepted,
        onHostKeyPrompt: onHostKeyPrompt,
        unattended: unattended,
        promptQueue: promptQueue,
        sshHopPool: sshHopPool ?? isolatedPool ?? sharedSshHopPool,
        monitorHopPool: monitorHopPool,
        dialers: dialers,
        dialer: dialer,
        returnHostKeyMismatchDirectly: returnHostKeyMismatchDirectly,
        awaitSshHandshake: awaitSshHandshake,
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
  static Future<RouteMonitorLease> acquireMonitor(
    Spi spi, {
    String? preferNodeId,
    DialMode? mode,
    DialCancel? cancel,
    Duration timeout = const Duration(seconds: 15),
    Map<String, TailscaleAccount>? tailscaleAccountsById,
    String? tailscaleStateRoot,
    HopPool<SSHClient>? sshHopPool,
    HopPool<MonitorHttpClient>? monitorHopPool,
    NodeDialerRegistry? dialers,
    RouteDialer dialer = defaultDialer,
  }) async {
    final (:effectiveSpi, :planner, :serverNames, :hookServers) =
        _prepareFromSpi(
          spi,
          tailscaleAccountsById: tailscaleAccountsById,
        );

    final key = _monitorPoolKey(effectiveSpi, planner);
    final token = cancel ?? DialCancel();
    final lease = await _sharedRouteMonitorPool.acquire(
      key,
      dial: (flightCancel) async {
        final candidates = planner.candidates(
          effectiveSpi,
          preferNodeId: preferNodeId,
          allowed: const {NodeKind.monitor},
        );
        if (candidates.isEmpty) {
          throw RouteConfigurationException(
            'No enabled Monitor routes for server ${spi.name}',
          );
        }
        final context = RouteDialContext(
          spi: effectiveSpi,
          nodesById: planner.nodesById,
          credentialsById: planner.credentialsById,
          tailscaleAccountsById: planner.tailscaleAccountsById,
          knownHostFingerprints: loadKnownHostFingerprints(),
          hostCertAuthorities: loadHostCertAuthorities(),
          serverNamesById: serverNames,
          hookServersById: hookServers,
          tailscaleStateRoot: tailscaleStateRoot,
          timeout: timeout,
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
        } on RouteDialException catch (e) {
          Error.throwWithStackTrace(e.primaryError, e.primaryStackTrace);
        }

        // Populate `client.supportsStreamHalfClose` once per pooled connection
        // without failing the dial on older agents or transient cap errors,
        // while aborting promptly if every waiter cancels mid-request.
        final disposeCapsCancel = flightCancel.listen(conn.release);
        try {
          await Future.any<void>([
            conn.client.capabilities().timeout(timeout).then((_) {}),
            flightCancel.onCancel,
          ]);
        } catch (_) {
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

  static HopPoolKey _monitorPoolKey(Spi spi, RoutePlanner planner) {
    final routesPayload = <Object?>[];
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final dest = planner.nodesById[r.nodeId];
      if (dest is! MonitorNode) continue;
      final chainPayload = <Object?>[];
      final visited = <String>{};
      Node? cur = dest;
      while (cur != null && visited.add(cur.id)) {
        final cred = cur.credentialId == null
            ? null
            : planner.credentialsById[cur.credentialId!];
        final account = cur is TailscaleNode
            ? planner.tailscaleAccountsById[cur.accountId]
            : null;
        chainPayload.add({
          'node': cur.toJson(),
          'cred': cred?.toJson(),
          'account': account == null
              ? null
              : {
                  'id': account.id,
                  'hostname': account.hostname,
                  'controlUrl': account.controlUrl,
                  'ephemeral': account.ephemeral,
                  'authKey': account.authKey,
                },
        });
        cur = cur.via == null ? null : planner.nodesById[cur.via!];
      }
      routesPayload.add({
        'route': r.nodeId,
        'chain': chainPayload,
      });
    }
    final payload = {
      'dialMode': spi.dialMode?.name,
      'routes': routesPayload,
    };
    return HopPoolKey(
      nodeId: spi.id,
      configDigest: blake3Hex(data: utf8.encode(jsonEncode(payload))),
    );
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

    // When callers supply an explicit unlocked `privateKeysByKeyId` map (e.g.
    // after `SshTransferCreds.unlockKeys()` filtered out locked secondary keys),
    // treat it as authoritative so un-unlocked PEMs from `graph.privateKeys`
    // are never re-injected into a worker isolate without UI.
    final keyMap = privateKeysByKeyId != null
        ? Map<String, String>.of(privateKeysByKeyId)
        : <String, String>{
            for (final e in graph.privateKeys.entries) e.key: e.value.key,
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
          token.throwIfCancelled();
          final forwardFuture = conn.client
              .forwardLocal(remoteHost, remotePort)
              .timeout(timeout);
          final cancelCompleter = Completer<SSHForwardChannel>();
          final disposeCancel = token.listen(() {
            if (!cancelCompleter.isCompleted) {
              cancelCompleter.completeError(const DialCancelledException());
            }
          });
          final SSHForwardChannel ch;
          try {
            ch = await Future.any([
              forwardFuture.then((channel) {
                if (token.isCancelled) {
                  channel.destroy();
                  throw const DialCancelledException();
                }
                return channel;
              }),
              cancelCompleter.future,
            ]);
          } finally {
            disposeCancel();
          }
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
