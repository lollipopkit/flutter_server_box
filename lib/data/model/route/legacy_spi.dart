import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/src/rust/api/digest.dart';

/// Deterministic BLAKE3 id derivation for objects lifted from v52 storage,
/// legacy backups, shares, and sync ops (#2107).
///
/// Fields are joined with a NUL byte (`0x00`), which ids never contain.
abstract final class RouteIds {
  static String _hash(List<String> parts) {
    final bytes = <int>[];
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) bytes.add(0);
      bytes.addAll(utf8.encode(parts[i]));
    }
    return blake3Hex(data: bytes);
  }

  static String sshCredential(String serverId) =>
      _hash([serverId, 'ssh-credential']);

  static String sshCredentialAlt(String serverId) =>
      _hash([serverId, 'ssh-credential-alt']);

  static String sshNode(String serverId, {String? via}) =>
      _hash([serverId, 'ssh-node', via ?? '']);

  static String sshNodeAlt(String serverId, {String? via}) =>
      _hash([serverId, 'ssh-node-alt', via ?? '']);

  static String commandNode(String serverId) =>
      _hash([serverId, 'command-node']);

  static String tailcatNode(String serverId) =>
      _hash([serverId, 'tailcat-node']);

  static String monitorCredential(String serverId) =>
      _hash([serverId, 'monitor-credential']);

  static String monitorNode(String serverId, {String? via}) =>
      _hash([serverId, 'monitor-node', via ?? '']);

  static String monitorNodeAlt(String serverId, {String? via}) =>
      _hash([serverId, 'monitor-node-alt', via ?? '']);

  static String localNode(String serverId) => _hash([serverId, 'local-node']);

  static String proxyNode(String proxyId) => proxyId;

  static String proxyCredential(String proxyId) =>
      _hash(['proxy-credential', proxyId]);

  static String tailscaleNode(String accountId) =>
      _hash(['tailscale', accountId]);
}

/// Unresolved `node.via` reference recorded during a lift when the referenced
/// proxy or Tailscale account is not yet present locally.
final class PendingViaRef {
  const PendingViaRef({
    required this.nodeId,
    required this.targetNodeId,
  });

  final String nodeId;
  final String targetNodeId;
}

/// Unresolved legacy jump-server IDs attached to an owned SSH node when none
/// of its configured jump servers had dialable SSH nodes at lift time.
final class PendingJumpRef {
  const PendingJumpRef({
    required this.nodeId,
    required this.jumpServerIds,
  });

  final String nodeId;
  final List<String> jumpServerIds;
}

/// Output of [LegacySpi.lift]: the v53 routes, owned credentials/nodes, any
/// required shared Tailscale hop nodes, and pending references.
final class LiftedServer {
  const LiftedServer({
    required this.spi,
    required this.credentials,
    required this.nodes,
    this.sharedTailscaleNodes = const [],
    this.pendingViaRefs = const [],
    this.pendingJumpRefs = const [],
    this.pendingTailscaleNodes = const [],
    this.ownSshNodeIds = const [],
    this.droppedMalformedAlterUrl = false,
  });

  final Spi spi;
  final List<route.Credential> credentials;
  final List<Node> nodes;
  final List<TailscaleNode> sharedTailscaleNodes;
  final List<PendingViaRef> pendingViaRefs;
  final List<PendingJumpRef> pendingJumpRefs;
  final List<TailscaleNode> pendingTailscaleNodes;
  final List<String> ownSshNodeIds;
  final bool droppedMalformedAlterUrl;

  /// The SSH nodes a server going through this one as a jump goes via.
  List<String> get dialableSshNodeIds => LegacySpi.dialableSshNodeIds([
    for (final r in spi.routes)
      if (ownSshNodeIds.contains(r.nodeId)) r,
  ]);
}

/// Parsed legacy `alterUrl` (`user@host:port`).
typedef ParsedAlterUrl = ({String host, String user, int port});

/// Legacy v52 ↔ v53 route conversion shared by schema migration m052,
/// BackupV2 restore, ServerShare, old sync ops, and the PR 2–6 compatibility
/// layer.
///
/// TODO(#2107): drop [project] once callers migrate off legacy `Spi` fields in
/// PR 7; keep [lift] until old backups and sync ops are no longer supported.
abstract final class LegacySpi {
  static final _digitsOnly = RegExp(r'^\d+$');

  /// Bounds lifted jump-node fan-out so pathological Fibonacci-like jump DAGs
  /// cannot explode exponentially during upgrade or sync lift.
  static const maxLiftedJumpNodes = 64;

  /// What v52 dials to reach a jump server, from its SSH routes in order: the
  /// enabled ones, or the first when none is (v52 dialled a jump whatever its
  /// own switch said).
  static List<String> dialableSshNodeIds(Iterable<ServerRoute> sshRoutes) {
    final enabled = [
      for (final r in sshRoutes)
        if (r.enabled) r.nodeId,
    ];
    if (enabled.isNotEmpty) return enabled;
    final first = sshRoutes.firstOrNull;
    return first == null ? const [] : [first.nodeId];
  }

  /// Strictly parses a legacy `user@host:port` [alterUrl].
  ///
  /// Returns `null` on malformed inputs such as `ops@[::1` (unclosed IPv6
  /// bracket, invalid host characters, missing user, or out-of-range port) so
  /// migration discards broken alternate addresses instead of preserving them.
  static ParsedAlterUrl? parseAlterUrlStrict(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split('@');
    if (parts.length != 2) return null;
    final user = parts[0];
    if (user.isEmpty || user.contains(RegExp(r'[\r\n\t\x00-\x1F\x7F]'))) {
      return null;
    }
    final hostPort = parts[1];
    if (hostPort.isEmpty) return null;

    final String host;
    final String portStr;
    if (hostPort.startsWith('[')) {
      final closeIdx = hostPort.indexOf(']');
      if (closeIdx <= 1) return null;
      host = hostPort.substring(1, closeIdx);
      final rest = hostPort.substring(closeIdx + 1);
      if (!rest.startsWith(':')) return null;
      portStr = rest.substring(1);
      if (!host.contains(':') || !SshProxy.isValidHost(host)) return null;
    } else {
      if (hostPort.contains('[') || hostPort.contains(']')) return null;
      final colonIdx = hostPort.lastIndexOf(':');
      if (colonIdx <= 0) return null;
      host = hostPort.substring(0, colonIdx);
      portStr = hostPort.substring(colonIdx + 1);
      // Accept v52's unbracketed `user@ipv6:port` form (e.g. `ops@::1:22`)
      // when the prefix before the last colon is a valid IPv6 literal.
      if (host.contains(':') &&
          InternetAddress.tryParse(host)?.type != InternetAddressType.IPv6) {
        return null;
      }
      if (!SshProxy.isValidHost(host)) return null;
    }

    if (!_digitsOnly.hasMatch(portStr)) return null;
    final port = int.tryParse(portStr);
    if (port == null || port < 1 || port > 65535) return null;
    return (host: host, user: user, port: port);
  }

  /// Parses a legacy Monitor URL string into a [Uri], rejecting empty strings.
  static Uri? parseMonitorUri(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;
    return uri;
  }

  /// Lifts a legacy [SshProxy] row into a shared [ProxyNode] and (when it has
  /// authentication) a shared [route.ProxyCredential].
  static ({ProxyNode node, route.ProxyCredential? credential}) liftProxy(
    SshProxy proxy,
  ) {
    final route.ProxyCredential? cred;
    if (proxy.hasAuth) {
      cred = route.ProxyCredential(
        id: RouteIds.proxyCredential(proxy.id),
        name: proxy.name,
        user: proxy.user,
        pwd: proxy.pwd,
      );
    } else {
      cred = null;
    }
    final node = ProxyNode(
      id: RouteIds.proxyNode(proxy.id),
      name: proxy.name,
      type: ProxyType.fromLegacy(proxy.type),
      host: proxy.host,
      port: proxy.port,
      credentialId: cred?.id,
    );
    return (node: node, credential: cred);
  }

  /// Lifts a `TailscaleAccount` into its deterministic shared [TailscaleNode].
  static TailscaleNode liftTailscaleAccount({
    required String accountId,
    required String name,
  }) => TailscaleNode(
    id: RouteIds.tailscaleNode(accountId),
    name: name,
    accountId: accountId,
  );

  /// Lifts a legacy v52 [Spi] into its v53 routes, owned credentials/nodes,
  /// and usage fields using deterministic BLAKE3 ids.
  ///
  /// [resolveJumpNodes] returns the ordered SSH destination node IDs that v52
  /// would dial to reach a jump server `jumpServerId`.
  static LiftedServer lift(
    Spi spi, {
    List<String> Function(String jumpServerId)? resolveJumpNodes,
    bool Function(String proxyId)? proxyExists,
    String? Function(String accountId)? tailscaleAccountName,
    String? pendingProxyId,
    String? pendingSshTailscaleId,
    String? pendingMonitorTailscaleId,
  }) {
    final serverId = spi.id;
    final credentials = <route.Credential>[];
    final nodes = <Node>[];
    final sharedTailscaleNodes = <TailscaleNode>[];
    final sharedTsAdded = <String>{};
    final pendingViaRefs = <PendingViaRef>[];
    final pendingJumpRefs = <PendingJumpRef>[];
    final pendingTailscaleNodes = <TailscaleNode>[];
    final pendingTsAdded = <String>{};
    final ownSshNodeIds = <String>[];
    var droppedMalformedAlterUrl = false;

    String? ensureTailscaleVia(String accountId) {
      final tsNodeId = RouteIds.tailscaleNode(accountId);
      final name = tailscaleAccountName?.call(accountId);
      if (name != null) {
        if (sharedTsAdded.add(tsNodeId)) {
          sharedTailscaleNodes.add(
            liftTailscaleAccount(accountId: accountId, name: name),
          );
        }
        return tsNodeId;
      }
      if (tailscaleAccountName == null) {
        // Offline lift without DB lookup (e.g. pure unit conversion): reference
        // the deterministic TailscaleNode id directly.
        return tsNodeId;
      }
      if (pendingTsAdded.add(tsNodeId)) {
        pendingTailscaleNodes.add(
          TailscaleNode(
            id: tsNodeId,
            name: 'tailscale-${accountId.substring(0, accountId.length.clamp(0, 6))}',
            accountId: accountId,
          ),
        );
      }
      return null;
    }

    final sshRoutes = <ServerRoute>[];
    final monitorRoutes = <ServerRoute>[];
    final localRoutes = <ServerRoute>[];

    // 1. Local route (sole enabled route when spi.local is true).
    if (spi.local) {
      final localId = RouteIds.localNode(serverId);
      nodes.add(LocalNode(id: localId, ownerServerId: serverId));
      localRoutes.add(ServerRoute(nodeId: localId, enabled: true));
    }

    // 2. SSH routes.
    final ssh = spi.ssh;
    SshUsage? sshUsage = spi.sshUsage;
    if (ssh != null) {
      final usage = SshUsage(
        fileTransport: ssh.fileTransport,
        moshEnabled: ssh.moshEnabled,
        moshPort: ssh.moshPort,
        moshServerPath: ssh.moshServerPath,
        moshPrediction: ssh.moshPrediction,
      );
      sshUsage = usage.isDefault ? null : usage;

      final sshRouteEnabled = !spi.local && spi.sshEnabled;
      final primaryCredId = RouteIds.sshCredential(serverId);
      final primaryCred = route.SshCredential(
        id: primaryCredId,
        ownerServerId: serverId,
        user: ssh.user,
        pwd: ssh.pwd,
        keyIds: List.unmodifiable(ssh.resolvedKeyIds),
        identityFiles: List.unmodifiable(ssh.resolvedIdentityFiles),
        identityAgent: ssh.identityAgent,
        forwardAgent: ssh.forwardAgent,
      );

      final rawAlter = ssh.alterUrl?.trim();
      final ParsedAlterUrl? parsedAlter;
      if (rawAlter != null && rawAlter.isNotEmpty) {
        parsedAlter = parseAlterUrlStrict(rawAlter);
        if (parsedAlter == null) {
          droppedMalformedAlterUrl = true;
          Loggers.app.warning(
            'Dropped malformed alterUrl during route lift for server $serverId',
          );
        }
      } else {
        parsedAlter = null;
      }

      var altCredId = primaryCredId;
      route.SshCredential? altCred;
      if (parsedAlter != null && parsedAlter.user != ssh.user) {
        altCredId = RouteIds.sshCredentialAlt(serverId);
        altCred = route.SshCredential(
          id: altCredId,
          ownerServerId: serverId,
          user: parsedAlter.user,
          pwd: ssh.pwd,
          keyIds: List.unmodifiable(ssh.resolvedKeyIds),
          identityFiles: List.unmodifiable(ssh.resolvedIdentityFiles),
          identityAgent: ssh.identityAgent,
          forwardAgent: ssh.forwardAgent,
        );
      }

      var primaryCredAdded = false;
      var altCredAdded = false;
      void ensurePrimaryCred() {
        if (primaryCredAdded) return;
        credentials.add(primaryCred);
        primaryCredAdded = true;
      }

      void ensureAltCred() {
        if (altCred == null) {
          ensurePrimaryCred();
          return;
        }
        if (altCredAdded) return;
        credentials.add(altCred);
        altCredAdded = true;
      }

      void addSshPair({
        required String primaryHost,
        required int primaryPort,
        required String? primaryVia,
        required String? altVia,
        required bool primaryEnabled,
        required bool altEnabled,
        String? pendingPrimaryViaTarget,
        String? pendingAltViaTarget,
        bool includeAlt = true,
      }) {
        ensurePrimaryCred();
        final primaryKeyVia = pendingPrimaryViaTarget ?? primaryVia;
        final primaryNodeId = RouteIds.sshNode(serverId, via: primaryKeyVia);
        nodes.add(
          SshNode(
            id: primaryNodeId,
            ownerServerId: serverId,
            host: primaryHost,
            port: primaryPort,
            credentialId: primaryCredId,
            via: primaryVia,
            legacyAlgorithms: ssh.allowLegacyAlgorithms,
            controlPath: ssh.controlPath,
          ),
        );
        ownSshNodeIds.add(primaryNodeId);
        sshRoutes.add(
          ServerRoute(nodeId: primaryNodeId, enabled: primaryEnabled),
        );
        if (pendingPrimaryViaTarget != null) {
          pendingViaRefs.add(
            PendingViaRef(
              nodeId: primaryNodeId,
              targetNodeId: pendingPrimaryViaTarget,
            ),
          );
        }

        if (includeAlt && parsedAlter != null) {
          ensureAltCred();
          final altKeyVia = pendingAltViaTarget ?? altVia;
          final altNodeId = RouteIds.sshNodeAlt(serverId, via: altKeyVia);
          nodes.add(
            SshNode(
              id: altNodeId,
              ownerServerId: serverId,
              host: parsedAlter.host,
              port: parsedAlter.port,
              credentialId: altCredId,
              via: altVia,
              legacyAlgorithms: ssh.allowLegacyAlgorithms,
              controlPath: ssh.controlPath,
            ),
          );
          ownSshNodeIds.add(altNodeId);
          sshRoutes.add(ServerRoute(nodeId: altNodeId, enabled: altEnabled));
          if (pendingAltViaTarget != null) {
            pendingViaRefs.add(
              PendingViaRef(
                nodeId: altNodeId,
                targetNodeId: pendingAltViaTarget,
              ),
            );
          }
        }
      }

      // Priority matches v52 `genClient` (`lib/core/ssh/client.dart:168-174`):
      // jump -> proxy -> tailscale -> proxyCommand -> tailcat -> direct.
      final jumpIds = ssh.resolvedJumpIds;
      final trimmedProxy = (ssh.proxyId ?? pendingProxyId)?.trim();
      final hasProxy = trimmedProxy != null && trimmedProxy.isNotEmpty;
      final trimmedSshTs =
          (ssh.tailscaleAccountId ?? pendingSshTailscaleId)?.trim();
      final hasSshTs = trimmedSshTs != null && trimmedSshTs.isNotEmpty;
      final trimmedCmd = ssh.proxyCommand?.trim();
      final hasCmd = trimmedCmd != null && trimmedCmd.isNotEmpty;
      final hasTailcat = ssh.hasTailcat;

      final resolvedJumpNodeIds = <String>[];
      var hasUnresolvedJump = false;
      if (jumpIds.isNotEmpty && resolveJumpNodes != null) {
        for (final jumpId in jumpIds) {
          if (jumpId == serverId) continue;
          final hopNodes = resolveJumpNodes(jumpId);
          if (hopNodes.isEmpty) {
            hasUnresolvedJump = true;
            continue;
          }
          for (final jn in hopNodes) {
            if (!resolvedJumpNodeIds.contains(jn)) {
              if (resolvedJumpNodeIds.length >= maxLiftedJumpNodes) {
                Loggers.app.warning(
                  'Truncated lifted jump routes for server $serverId at '
                  '$maxLiftedJumpNodes nodes',
                );
                break;
              }
              resolvedJumpNodeIds.add(jn);
            }
          }
          if (resolvedJumpNodeIds.length >= maxLiftedJumpNodes) break;
        }
      }

      if (jumpIds.isNotEmpty) {
        final primaryHost = ssh.ip.trim();
        if (primaryHost.isNotEmpty) {
          if (resolvedJumpNodeIds.isNotEmpty) {
            final countBefore = ownSshNodeIds.length;
            var firstHopCount = 0;
            for (final jn in resolvedJumpNodeIds) {
              addSshPair(
                primaryHost: primaryHost,
                primaryPort: ssh.port,
                primaryVia: jn,
                altVia: jn,
                primaryEnabled: sshRouteEnabled,
                altEnabled: sshRouteEnabled,
              );
              if (firstHopCount == 0) {
                firstHopCount = ownSshNodeIds.length - countBefore;
              }
            }
            // Keep pending intent when any earlier configured bastion was
            // unresolved before reaching `maxLiftedJumpNodes`; a missing
            // bastion after the retained 64-hop prefix need not stay pending.
            if (hasUnresolvedJump) {
              for (var i = countBefore; i < countBefore + firstHopCount; i++) {
                pendingJumpRefs.add(
                  PendingJumpRef(
                    nodeId: ownSshNodeIds[i],
                    jumpServerIds: List.unmodifiable(jumpIds),
                  ),
                );
              }
            }
          } else {
            // Never fall through to direct when jumpIds were configured but
            // yielded no dialable SSH nodes (e.g. Monitor-only jump, cyclic
            // jump, self-jump, or jump server not yet synced).
            final pendingTarget = RouteIds.sshNode(jumpIds.first);
            final countBefore = ownSshNodeIds.length;
            addSshPair(
              primaryHost: primaryHost,
              primaryPort: ssh.port,
              primaryVia: null,
              altVia: null,
              primaryEnabled: sshRouteEnabled,
              altEnabled: sshRouteEnabled,
              pendingPrimaryViaTarget: pendingTarget,
              pendingAltViaTarget: pendingTarget,
            );
            for (var i = countBefore; i < ownSshNodeIds.length; i++) {
              pendingJumpRefs.add(
                PendingJumpRef(
                  nodeId: ownSshNodeIds[i],
                  jumpServerIds: List.unmodifiable(jumpIds),
                ),
              );
            }
          }
        }
      } else if (hasProxy) {
        final primaryHost = ssh.ip.trim();
        if (primaryHost.isNotEmpty) {
          final exists = proxyExists == null || proxyExists(trimmedProxy);
          final proxyNodeId = RouteIds.proxyNode(trimmedProxy);
          addSshPair(
            primaryHost: primaryHost,
            primaryPort: ssh.port,
            primaryVia: exists ? proxyNodeId : null,
            altVia: exists ? proxyNodeId : null,
            primaryEnabled: sshRouteEnabled,
            altEnabled: sshRouteEnabled,
            pendingPrimaryViaTarget: exists ? null : proxyNodeId,
            pendingAltViaTarget: exists ? null : proxyNodeId,
          );
        }
      } else if (hasSshTs) {
        final primaryHost = ssh.ip.trim();
        if (primaryHost.isNotEmpty) {
          final tsNodeId = ensureTailscaleVia(trimmedSshTs);
          final targetId = RouteIds.tailscaleNode(trimmedSshTs);
          addSshPair(
            primaryHost: primaryHost,
            primaryPort: ssh.port,
            primaryVia: tsNodeId,
            altVia: tsNodeId,
            primaryEnabled: sshRouteEnabled,
            altEnabled: sshRouteEnabled,
            pendingPrimaryViaTarget: tsNodeId == null ? targetId : null,
            pendingAltViaTarget: tsNodeId == null ? targetId : null,
          );
        }
      } else if (hasCmd) {
        final primaryHost = ssh.ip.trim();
        if (primaryHost.isNotEmpty) {
          final cmdNodeId = RouteIds.commandNode(serverId);
          nodes.add(
            CommandNode(
              id: cmdNodeId,
              ownerServerId: serverId,
              command: trimmedCmd,
            ),
          );
          // Per #2107: ProxyCommand dials primary ip only; alterUrl stays as a
          // disabled direct route.
          addSshPair(
            primaryHost: primaryHost,
            primaryPort: ssh.port,
            primaryVia: cmdNodeId,
            altVia: null,
            primaryEnabled: sshRouteEnabled,
            altEnabled: false,
          );
        }
      } else if (hasTailcat || (!sshRouteEnabled && ssh.ip.trim().isEmpty)) {
        final tcNodeId = RouteIds.tailcatNode(serverId);
        nodes.add(
          TailcatNode(
            id: tcNodeId,
            ownerServerId: serverId,
            address: ssh.tailcatAddress?.trim() ?? '',
            derpMapUrl: ssh.tailcatDerpMapUrl?.trim().isEmpty == true
                ? null
                : ssh.tailcatDerpMapUrl?.trim(),
          ),
        );
        // Per #2107: primary SshNode uses tailcatDisplayHost with via: TailcatNode;
        // alterUrl remains a direct route after it.
        addSshPair(
          primaryHost: legacy.SshCredential.tailcatDisplayHost,
          primaryPort: ssh.port,
          primaryVia: tcNodeId,
          altVia: null,
          primaryEnabled: sshRouteEnabled,
          altEnabled: sshRouteEnabled,
        );
      } else {
        final primaryHost = ssh.ip.trim();
        if (primaryHost.isNotEmpty) {
          addSshPair(
            primaryHost: primaryHost,
            primaryPort: ssh.port,
            primaryVia: null,
            altVia: null,
            primaryEnabled: sshRouteEnabled,
            altEnabled: sshRouteEnabled,
          );
        }
      }
    }

    // 3. Monitor routes.
    final monitor = spi.monitorHttp;
    if (monitor != null) {
      final primaryUri = parseMonitorUri(monitor.addr);
      if (primaryUri != null) {
        final monitorRouteEnabled = !spi.local && spi.monitorEnabled;
        final monCredId = RouteIds.monitorCredential(serverId);
        credentials.add(
          route.MonitorCredential(
            id: monCredId,
            ownerServerId: serverId,
            pwd: monitor.pwd,
          ),
        );

        final trimmedMonTs =
            (monitor.tailscaleAccountId ?? pendingMonitorTailscaleId)?.trim();
        String? monVia;
        String? pendingMonViaTarget;
        if (trimmedMonTs != null && trimmedMonTs.isNotEmpty) {
          monVia = ensureTailscaleVia(trimmedMonTs);
          if (monVia == null) {
            pendingMonViaTarget = RouteIds.tailscaleNode(trimmedMonTs);
          }
        }

        final primaryKeyVia = pendingMonViaTarget ?? monVia;
        final primaryMonNodeId = RouteIds.monitorNode(
          serverId,
          via: primaryKeyVia,
        );
        nodes.add(
          MonitorNode(
            id: primaryMonNodeId,
            ownerServerId: serverId,
            url: primaryUri,
            credentialId: monCredId,
            certSha256: monitor.certSha256,
            allowInsecure: monitor.allowInsecure,
            via: monVia,
          ),
        );
        monitorRoutes.add(
          ServerRoute(nodeId: primaryMonNodeId, enabled: monitorRouteEnabled),
        );
        if (pendingMonViaTarget != null) {
          pendingViaRefs.add(
            PendingViaRef(
              nodeId: primaryMonNodeId,
              targetNodeId: pendingMonViaTarget,
            ),
          );
        }

        final fallbackUri = parseMonitorUri(monitor.fallbackAddr);
        if (fallbackUri != null) {
          final fallbackMonNodeId = RouteIds.monitorNodeAlt(
            serverId,
            via: primaryKeyVia,
          );
          nodes.add(
            MonitorNode(
              id: fallbackMonNodeId,
              ownerServerId: serverId,
              url: fallbackUri,
              credentialId: monCredId,
              certSha256: monitor.certSha256,
              allowInsecure: monitor.allowInsecure,
              via: monVia,
            ),
          );
          monitorRoutes.add(
            ServerRoute(
              nodeId: fallbackMonNodeId,
              enabled: monitorRouteEnabled,
            ),
          );
          if (pendingMonViaTarget != null) {
            pendingViaRefs.add(
              PendingViaRef(
                nodeId: fallbackMonNodeId,
                targetNodeId: pendingMonViaTarget,
              ),
            );
          }
        }
      }
    }

    // 4. Order groups by preferredTransport (local first when local).
    final routes = <ServerRoute>[
      ...localRoutes,
      if (spi.preferredTransport == ServerTransport.monitorHttp) ...[
        ...monitorRoutes,
        ...sshRoutes,
      ] else ...[
        ...sshRoutes,
        ...monitorRoutes,
      ],
    ];

    final liftedSpi = spi.copyWith(
      routes: routes,
      sshUsage: sshUsage,
    );

    return LiftedServer(
      spi: liftedSpi,
      credentials: credentials,
      nodes: nodes,
      sharedTailscaleNodes: sharedTailscaleNodes,
      pendingViaRefs: pendingViaRefs,
      pendingJumpRefs: pendingJumpRefs,
      pendingTailscaleNodes: pendingTailscaleNodes,
      ownSshNodeIds: ownSshNodeIds,
      droppedMalformedAlterUrl: droppedMalformedAlterUrl,
    );
  }

  /// Projects a v53 route-backed [Spi] into its legacy read-only compatibility
  /// fields (`ssh`, `monitorHttp`, `sshEnabled`, `monitorEnabled`, `local`,
  /// `preferredTransport`) so unmigrated callers keep compiling and working
  /// until PR 7.
  ///
  /// TODO(#2107): remove in PR 7.
  static Spi project({
    required Spi base,
    required Map<String, Node> nodesById,
    required Map<String, route.Credential> credentialsById,
    Map<String, String> pendingViaByNodeId = const {},
    Map<String, List<String>> pendingJumpByNodeId = const {},
    Map<String, String> pendingTailscaleAccountByNodeId = const {},
    Set<String> heldTailscaleAccountIds = const {},
  }) {
    final routes = base.routes;
    if (routes.isEmpty) return base;

    var isLocal = false;
    final sshEntries = <(ServerRoute, SshNode)>[];
    final monitorEntries = <(ServerRoute, MonitorNode)>[];
    ServerTransport? firstGroup;
    ServerTransport? firstEnabledGroup;

    for (final r in routes) {
      final node = nodesById[r.nodeId];
      if (node == null) continue;
      switch (node) {
        case LocalNode():
          if (r.enabled) isLocal = true;
        case SshNode():
          sshEntries.add((r, node));
          firstGroup ??= ServerTransport.ssh;
          if (r.enabled) firstEnabledGroup ??= ServerTransport.ssh;
        case MonitorNode():
          monitorEntries.add((r, node));
          firstGroup ??= ServerTransport.monitorHttp;
          if (r.enabled) firstEnabledGroup ??= ServerTransport.monitorHttp;
        case ProxyNode() || TailscaleNode() || TailcatNode() || CommandNode():
          break;
      }
    }

    legacy.SshCredential? ssh;
    var sshEnabled = true;
    if (sshEntries.isNotEmpty) {
      final enabledSshEntries = [
        for (final e in sshEntries)
          if (e.$1.enabled) e,
      ];
      sshEnabled = isLocal ? true : enabledSshEntries.isNotEmpty;
      final activeSshEntries =
          enabledSshEntries.isNotEmpty ? enabledSshEntries : sshEntries;
      final primaryNode = activeSshEntries.first.$2;
      final primaryCred = credentialsById[primaryNode.credentialId];
      final sshCred = primaryCred is route.SshCredential ? primaryCred : null;

      String? proxyId;
      String? tailscaleAccountId;
      String? proxyCommand;
      String? tailcatAddress;
      String? tailcatDerpMapUrl;
      var isTailcat = false;
      final jumpIds = <String>[];

      List<String>? retainedJumpIds;
      for (final (_, n) in activeSshEntries) {
        final j = pendingJumpByNodeId[n.id];
        if (j != null && j.isNotEmpty) {
          retainedJumpIds = j;
          break;
        }
      }

      final pendingVia = pendingViaByNodeId[primaryNode.id];
      if (pendingVia != null) {
        final pendingTsAcc = pendingTailscaleAccountByNodeId[pendingVia];
        if (pendingTsAcc != null) {
          tailscaleAccountId = pendingTsAcc;
        } else {
          proxyId = pendingVia;
        }
      } else if (primaryNode.via case final viaId?) {
        final viaNode = nodesById[viaId];
        switch (viaNode) {
          case ProxyNode():
            proxyId = viaNode.id;
          case TailscaleNode():
            // Always carry the Tailscale account ID (even when held) so the
            // legacy client fails closed on account lookup instead of dialing
            // direct.
            tailscaleAccountId = viaNode.accountId;
          case CommandNode():
            proxyCommand = viaNode.command;
          case TailcatNode():
            isTailcat = true;
            tailcatAddress = viaNode.address.isEmpty ? null : viaNode.address;
            tailcatDerpMapUrl = viaNode.derpMapUrl;
          case SshNode():
            if (retainedJumpIds != null && retainedJumpIds.isNotEmpty) {
              for (final jid in retainedJumpIds) {
                if (jid != base.id && !jumpIds.contains(jid)) {
                  jumpIds.add(jid);
                }
              }
            }
            for (final (_, n) in activeSshEntries) {
              final hopId = n.via;
              if (hopId == null) continue;
              final hop = nodesById[hopId];
              if (hop is SshNode &&
                  hop.ownerServerId != null &&
                  hop.ownerServerId != base.id &&
                  !jumpIds.contains(hop.ownerServerId)) {
                jumpIds.add(hop.ownerServerId!);
              }
            }
            // Same-server or shared SSH hop cannot be expressed as a legacy
            // cross-server jumpId; fail closed rather than self-jumping or
            // falling back to direct.
            if (jumpIds.isEmpty) {
              proxyId = viaId;
            }
          case MonitorNode() || LocalNode() || null:
            // Unrepresentable hop (e.g. Monitor relay before PR 3) or held/
            // missing hop: keep an unresolvable selector so the legacy dialer
            // fails closed instead of attempting a direct connection.
            proxyId = viaId;
        }
      }

      String? alterUrl;
      final primaryUser = sshCred?.user ?? 'root';
      // When ProxyCommand is set, v52 stored alterUrl as a disabled route
      // (never dialed by genClient); preserve it in the projected field so
      // legacy callers see the full record while still excluding disabled
      // routes from dialable non-ProxyCommand endpoints.
      final alterSource = proxyCommand != null ? sshEntries : activeSshEntries;
      for (var i = 0; i < alterSource.length; i++) {
        final candidate = alterSource[i].$2;
        if (candidate.id == primaryNode.id) continue;
        final candCred = credentialsById[candidate.credentialId];
        final candUser =
            candCred is route.SshCredential ? candCred.user : primaryUser;
        final sameEndpoint =
            candidate.host == primaryNode.host &&
            candidate.port == primaryNode.port &&
            candUser == primaryUser;
        if (!sameEndpoint) {
          alterUrl = _formatAlterUrl(candUser, candidate.host, candidate.port);
          break;
        }
      }

      final usage = base.sshUsage ?? const SshUsage();
      final keyIds = sshCred?.keyIds ?? const <String>[];
      final identityFiles = sshCred?.identityFiles ?? const <String>[];

      ssh = legacy.SshCredential(
        ip: isTailcat ? '' : primaryNode.host,
        port: primaryNode.port,
        user: primaryUser,
        pwd: sshCred?.pwd,
        keyId: keyIds.firstOrNull,
        keyIds: keyIds.isEmpty ? null : keyIds,
        identityFiles: identityFiles.isEmpty ? null : identityFiles,
        identityAgent: sshCred?.identityAgent,
        forwardAgent: sshCred?.forwardAgent ?? false,
        controlPath: primaryNode.controlPath,
        alterUrl: alterUrl,
        jumpIds: jumpIds.isEmpty ? null : jumpIds,
        proxyId: proxyId,
        tailscaleAccountId: tailscaleAccountId,
        proxyCommand: proxyCommand,
        tailcatAddress: tailcatAddress,
        tailcatDerpMapUrl: tailcatDerpMapUrl,
        fileTransport: usage.fileTransport,
        allowLegacyAlgorithms: primaryNode.legacyAlgorithms,
        moshEnabled: usage.moshEnabled,
        moshPort: usage.moshPort,
        moshServerPath: usage.moshServerPath,
        moshPrediction: usage.moshPrediction,
      );
    }

    MonitorHttpCredential? monitorHttp;
    var monitorEnabled = true;
    if (monitorEntries.isNotEmpty) {
      final enabledMonEntries = [
        for (final e in monitorEntries)
          if (e.$1.enabled) e,
      ];
      monitorEnabled = isLocal ? true : enabledMonEntries.isNotEmpty;
      final activeMonEntries =
          enabledMonEntries.isNotEmpty ? enabledMonEntries : monitorEntries;
      final primaryNode = activeMonEntries.first.$2;
      final primaryCred = credentialsById[primaryNode.credentialId];
      final monCred =
          primaryCred is route.MonitorCredential ? primaryCred : null;

      String? monTailscaleId;
      final pendingVia = pendingViaByNodeId[primaryNode.id];
      if (pendingVia != null) {
        monTailscaleId = pendingTailscaleAccountByNodeId[pendingVia] ?? pendingVia;
      } else if (primaryNode.via case final viaId?) {
        final viaNode = nodesById[viaId];
        if (viaNode is TailscaleNode) {
          // Always carry the Tailscale account ID (even when held) so the
          // legacy Monitor client fails closed instead of dialing direct.
          monTailscaleId = viaNode.accountId;
        } else {
          // Non-Tailscale or held/missing hop: keep an unresolvable account
          // selector so the legacy Monitor client fails closed instead of
          // dialing direct.
          monTailscaleId = viaId;
        }
      }

      String? fallbackAddr;
      if (activeMonEntries.length > 1) {
        final secondUrl = activeMonEntries[1].$2.url.toString();
        if (secondUrl != primaryNode.url.toString()) {
          fallbackAddr = secondUrl;
        }
      }

      monitorHttp = MonitorHttpCredential(
        addr: primaryNode.url.toString(),
        fallbackAddr: fallbackAddr,
        pwd: monCred?.pwd,
        certSha256: primaryNode.certSha256,
        allowInsecure: primaryNode.allowInsecure,
        tailscaleAccountId: monTailscaleId,
      );
    }

    final ServerTransport? preferredTransport = (ssh != null && monitorHttp != null)
        ? ((sshEnabled && monitorEnabled)
              ? (firstEnabledGroup ?? firstGroup)
              : firstGroup)
        : null;

    return base.copyWith(
      ssh: ssh,
      monitorHttp: monitorHttp,
      sshEnabled: sshEnabled,
      monitorEnabled: monitorEnabled,
      local: isLocal,
      preferredTransport: preferredTransport,
    );
  }

  static String _formatAlterUrl(String user, String host, int port) {
    final trimmed = host.trim();
    final formattedHost =
        trimmed.contains(':') && !trimmed.startsWith('[')
            ? '[$trimmed]'
            : trimmed;
    return '$user@$formattedHost:$port';
  }
}

/// Checks whether a host literal or IP address falls in Tailscale's address
/// space (`100.64.0.0/10`, `fd7a:115c:a1e0::/48`, or `*.ts.net`).
bool isTailnetHost(String rawHost) {
  var host = SshProxy.stripBrackets(rawHost).toLowerCase();
  if (host.endsWith('.')) host = host.substring(0, host.length - 1);
  if (host.isEmpty) return false;
  if (host == 'ts.net' || host.endsWith('.ts.net')) return true;
  final addr = InternetAddress.tryParse(host.split('%').first);
  if (addr == null) return false;
  final bytes = addr.rawAddress;
  if (addr.type == InternetAddressType.IPv4 && bytes.length == 4) {
    // 100.64.0.0/10 -> first octet 100, top 2 bits of second octet == 01 (64..127)
    return bytes[0] == 100 && (bytes[1] & 0xC0) == 64;
  }
  if (addr.type == InternetAddressType.IPv6 && bytes.length == 16) {
    // fd7a:115c:a1e0::/48
    return bytes[0] == 0xfd &&
        bytes[1] == 0x7a &&
        bytes[2] == 0x11 &&
        bytes[3] == 0x5c &&
        bytes[4] == 0xa1 &&
        bytes[5] == 0xe0;
  }
  return false;
}
