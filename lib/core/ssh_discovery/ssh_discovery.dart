import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

/// A host an [SshDiscovery] found, as the server adding it saves.
@immutable
final class DiscoveredSshHost {
  const DiscoveredSshHost({
    required this.key,
    required this.server,
    this.detail,
    this.online,
    this.via = const [],
    this.userKnown = false,
  });

  /// Stable across runs of one source, for the selection.
  final String key;
  final SshHostDraft server;

  /// What tells two results apart, such as the SSH banner.
  final String? detail;

  /// Null when the source does not know.
  final bool? online;

  /// The servers [server] jumps through, which are added with it.
  final List<SshHostDraft> via;

  /// The source names the account, rather than [server] carrying the default.
  final bool userKnown;

  DiscoveredSshHost withServer(SshHostDraft server) => DiscoveredSshHost(
    key: key,
    server: server,
    detail: detail,
    online: online,
    via: via,
    userKnown: userKnown,
  );

  String get host => server.host;
  int get port => server.port;
  String get address => '$host:$port';

  /// The name is the address itself, as for a LAN scan.
  bool get unnamed => server.name == host;

  /// Whether [spi] is already this host.
  bool isServer(
    Spi spi, {
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) {
    final viaById = via.isEmpty ? null : {for (final v in via) v.id: v};
    return sameHost(
      server,
      spi,
      user: userKnown,
      draftOf: viaById == null ? null : (id) => viaById[id],
      nodesById: nodesById,
      credentialsById: credentialsById,
    );
  }

  /// The one rule for "already a server": [existing] has an enabled SSH route
  /// targeting the same address (and SSH username when [user] is true) as
  /// [discovered], reached the same way from this device: directly, through
  /// the same Tailscale account, the same command, or a jump hop resolved via
  /// [draftOf] whose address, SSH username, and own hop chain match
  /// recursively.
  static bool sameHost(
    SshHostDraft discovered,
    Spi existing, {
    required bool user,
    SshHostDraft? Function(String id)? draftOf,
    bool includeDisabled = false,
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) =>
      matchingRouteNodeId(
        discovered,
        existing,
        user: user,
        draftOf: draftOf,
        includeDisabled: includeDisabled,
        nodesById: nodesById,
        credentialsById: credentialsById,
      ) !=
      null;

  /// Returns the ID of the first SSH route node on [existing] that matches
  /// [discovered], or null when none matches.
  static String? matchingRouteNodeId(
    SshHostDraft discovered,
    Spi existing, {
    required bool user,
    SshHostDraft? Function(String id)? draftOf,
    bool includeDisabled = false,
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) {
    final x = discovered;
    if (existing.routes.isEmpty) return null;

    final hasNodeStore = nodesById == null && getIt.isRegistered<NodeStore>();
    if (nodesById == null && !hasNodeStore) return null;
    if (SpiRouteQuery.isLocalServer(existing, nodesById: nodesById)) {
      return null;
    }

    final hasCredStore =
        credentialsById == null && getIt.isRegistered<CredentialStore>();
    Node? lookupNode(String id) =>
        nodesById != null ? nodesById[id] : Stores.node.fetchOne(id);
    route.Credential? lookupCred(String id) {
      if (credentialsById != null) return credentialsById[id];
      if (!hasCredStore) return null;
      return Stores.credential.fetchOne(id);
    }

    Map<String, String>? pendingTsByNodeId;

    // Whether [savedNode] is reached from this device the same way as [draft],
    // following every jump hop's own `via` chain recursively.
    bool matchesWay(
      SshNode savedNode,
      SshHostDraft draft,
      Set<String> visitedNodeIds,
      Set<String> visitedDraftIds,
    ) {
      final via = savedNode.via;
      final viaNode = via == null ? null : lookupNode(via);
      if (viaNode is TailcatNode) return false;

      // The Tailscale account the node goes through, and any other hop; a
      // hop not here yet (missing, or pending another way) is no one's.
      String? existingTsId;
      Node? existingHop;
      var unknownHop = false;
      if (viaNode is TailscaleNode) {
        existingTsId = viaNode.accountId;
      } else if (via != null) {
        existingHop = viaNode;
        unknownHop = viaNode == null;
      } else if (nodesById == null && hasNodeStore) {
        final pendingTarget = PendingRefs.nodeViaOf(
          Stores.node.db,
          savedNode.id,
        );
        if (pendingTarget != null) {
          pendingTsByNodeId ??= PendingRefs.pendingTailscaleAccountsByNodeId(
            Stores.node.db,
          );
          existingTsId = pendingTsByNodeId![pendingTarget];
          unknownHop = existingTsId == null;
        }
      }
      if (unknownHop) return false;

      if (draft.jumpServerIds.isNotEmpty) {
        if (existingTsId != null || existingHop is! SshNode) return false;
        if (visitedNodeIds.contains(existingHop.id)) return false;
        final hopCred = lookupCred(existingHop.credentialId);
        if (hopCred is! route.SshCredential) return false;
        final nextNodes = {...visitedNodeIds, existingHop.id};
        for (final id in draft.jumpServerIds) {
          if (visitedDraftIds.contains(id)) continue;
          final j = draftOf?.call(id);
          if (j == null || visitedDraftIds.contains(j.id)) continue;
          if (j.host != existingHop.host ||
              j.port != existingHop.port ||
              j.user != hopCred.user) {
            continue;
          }
          if (matchesWay(
            existingHop,
            j,
            nextNodes,
            {...visitedDraftIds, id, j.id},
          )) {
            return true;
          }
        }
        return false;
      }

      if (draft.tailscaleAccountId case final tsId?) {
        return existingHop == null && existingTsId == tsId;
      }
      // TODO: drop the legacy command with CloudflareNode.legacyProxyCommand.
      if (draft.isCloudflare || _isLegacyCloudflared(draft.proxyCommand)) {
        if (existingTsId != null) return false;
        return switch (existingHop) {
          final CloudflareNode cf =>
            CloudflareNode.normalizeHostname(
                  cf.effectiveHostname(savedNode.host),
                ) ==
                CloudflareNode.normalizeHostname(draft.host),
          final CommandNode cmd => _isLegacyCloudflared(cmd.command),
          _ => false,
        };
      }
      if (draft.proxyCommand case final command?) {
        return existingTsId == null &&
            existingHop is CommandNode &&
            existingHop.command == command;
      }
      return existingTsId == null && existingHop == null;
    }

    for (final r in existing.routes) {
      if (!includeDisabled && !r.enabled) continue;
      final node = lookupNode(r.nodeId);
      if (node is! SshNode) continue;
      if (node.host != x.host || node.port != x.port) continue;

      if (!matchesWay(node, x, {node.id}, {x.id})) continue;
      if (user) {
        final cred = lookupCred(node.credentialId);
        if (cred is! route.SshCredential || cred.user != x.user) continue;
      }
      return node.id;
    }
    return null;
  }

  /// Whether two unsaved drafts target the same SSH address (and account
  /// when [user] is true), reached the same way ([sameDraftWay]).
  static bool sameDraftHost(
    SshHostDraft a,
    SshHostDraft b, {
    required bool user,
    SshHostDraft? Function(String id)? draftOf,
  }) =>
      sameDraftWay(a, b, draftOf: draftOf) &&
      a.host == b.host &&
      a.port == b.port &&
      (!user || a.user == b.user);

  /// Whether [a] and [b] are reached the same way from this device: directly,
  /// through the same Tailscale account, the same command, or jumps whose
  /// addresses, SSH usernames, and own hop chains (command, Tailscale account,
  /// and further jumps) match recursively ([draftOf] answering the draft a jump
  /// id names; an id it does not know is compared as itself).
  static bool sameDraftWay(
    SshHostDraft a,
    SshHostDraft b, {
    SshHostDraft? Function(String id)? draftOf,
  }) =>
      _draftWaySignature(a, draftOf, {a.id}) ==
      _draftWaySignature(b, draftOf, {b.id});

  /// Whether [command] is the `cloudflared` ProxyCommand discovery used to
  /// save, on a device that can run it: elsewhere (a phone) such a route does
  /// not dial, so a native one is still worth adding.
  static bool _isLegacyCloudflared(String? command) =>
      command == CloudflareNode.legacyProxyCommand &&
      isDesktop &&
      ProcessExec.isSupported;

  static String _draftWaySignature(
    SshHostDraft d,
    SshHostDraft? Function(String id)? draftOf,
    Set<String> visiting,
  ) {
    if (d.jumpServerIds.isNotEmpty) {
      final jumps = <String>{
        for (final id in d.jumpServerIds)
          if (id != d.id)
            switch (draftOf?.call(id)) {
              final j? when visiting.contains(j.id) =>
                jsonEncode(['cycle', j.host, j.port, j.user]),
              final j? => jsonEncode([
                'jump',
                j.host,
                j.port,
                j.user,
                _draftWaySignature(j, draftOf, {...visiting, j.id}),
              ]),
              null => jsonEncode(['id', id]),
            },
      }.toList()..sort();
      return jsonEncode(['jumps', jumps]);
    }
    if (d.tailscaleAccountId case final tsId?) {
      return jsonEncode(['tailscale', tsId]);
    }
    // TODO: drop the legacy command with CloudflareNode.legacyProxyCommand.
    if (d.isCloudflare || _isLegacyCloudflared(d.proxyCommand)) {
      return '["cloudflare"]';
    }
    if (d.proxyCommand case final command?) {
      return jsonEncode(['command', command]);
    }
    return '["direct"]';
  }

  @override
  bool operator ==(Object other) =>
      other is DiscoveredSshHost && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// What a run found, and where it looked.
typedef SshDiscoveryRun = ({List<DiscoveredSshHost> hosts, String? scope});

/// A secret a source needs before it can run, such as an API token. Asked for
/// on the page and kept in memory only.
@immutable
final class SshDiscoveryCredential {
  const SshDiscoveryCredential({required this.label, this.hint});

  final String label;

  /// What the secret has to allow, under the field.
  final String? hint;
}

/// Why a run could not start, shown in place of its results.
final class SshDiscoveryException implements Exception {
  const SshDiscoveryException(this.message, {this.tip, this.needsFile = false});

  final String message;
  final String? tip;

  /// The source can read a file the user picks instead: the run is retried
  /// with its path as the input.
  final bool needsFile;

  @override
  String toString() => message;
}

/// A way of finding SSH hosts to add as servers.
///
/// The discovery view draws one tab per source in [available], from its
/// [label], [icon] and [scope], and starts it the way it asks: by a button,
/// at once ([auto]), or with a [credential].
abstract interface class SshDiscovery {
  /// Stable across launches, for keys.
  String get id;
  String get label;
  IconData get icon;

  /// Runs as soon as it is shown: reading it costs nothing.
  bool get auto;

  SshDiscoveryCredential? get credential;

  /// What a run looks at, shown before it starts; null when unknown.
  Future<String?> scope();

  /// [input] is the [credential], or a picked file after
  /// [SshDiscoveryException.needsFile].
  Future<SshDiscoveryRun> discover({String? input});
}
