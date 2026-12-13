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
  }) => sameHost(
    server,
    spi,
    user: userKnown,
    jumps: via,
    nodesById: nodesById,
    credentialsById: credentialsById,
  );

  /// The one rule for "already a server": [existing] has an enabled SSH route
  /// targeting the same address (and SSH username when [user] is true) as
  /// [discovered], reached the same way: directly, through the same
  /// Tailscale account, the same command, or one of its [jumps] (the drafts
  /// its `jumpServerIds` name).
  static bool sameHost(
    SshHostDraft discovered,
    Spi existing, {
    required bool user,
    List<SshHostDraft> jumps = const [],
    bool includeDisabled = false,
    Map<String, Node>? nodesById,
    Map<String, route.Credential>? credentialsById,
  }) =>
      matchingRouteNodeId(
        discovered,
        existing,
        user: user,
        jumps: jumps,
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
    List<SshHostDraft> jumps = const [],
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

    final discoveredTsId = x.tailscaleAccountId;
    final discoveredDirect = discoveredTsId != null || !x.indirect;
    // Whether [hop], what a saved node goes through, is the one [x] does:
    // its command, or the node of one of its jumps.
    bool sameHop(Node hop) => switch (hop) {
      CommandNode(:final command) => x.proxyCommand == command,
      SshNode(:final host, :final port) =>
        x.jumpServerIds.isNotEmpty &&
            jumps.any((j) => j.host == host && j.port == port),
      _ => false,
    };
    Map<String, String>? pendingTsByNodeId;

    for (final r in existing.routes) {
      if (!includeDisabled && !r.enabled) continue;
      final node = lookupNode(r.nodeId);
      if (node is! SshNode) continue;
      if (node.host != x.host || node.port != x.port) continue;

      final via = node.via;
      final viaNode = via == null ? null : lookupNode(via);
      if (viaNode is TailcatNode) continue;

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
        final pendingTarget = PendingRefs.nodeViaOf(Stores.node.db, node.id);
        if (pendingTarget != null) {
          pendingTsByNodeId ??= PendingRefs.pendingTailscaleAccountsByNodeId(
            Stores.node.db,
          );
          existingTsId = pendingTsByNodeId[pendingTarget];
          unknownHop = existingTsId == null;
        }
      }

      if (unknownHop || existingTsId != discoveredTsId) continue;
      if (discoveredDirect
          ? existingHop != null
          : existingHop == null || !sameHop(existingHop)) {
        continue;
      }
      if (user) {
        final cred = lookupCred(node.credentialId);
        if (cred is! route.SshCredential || cred.user != x.user) continue;
      }
      return node.id;
    }
    return null;
  }

  /// Whether two unsaved drafts target the same SSH address (and account
  /// when [user] is true).
  static bool sameDraftHost(
    SshHostDraft a,
    SshHostDraft b, {
    required bool user,
  }) =>
      sameDraftWay(a, b) &&
      a.host == b.host &&
      a.port == b.port &&
      (!user || a.user == b.user);

  /// Whether [a] and [b] are reached the same way from this device: through
  /// the same Tailscale account, or both through something else (a jump, a
  /// command), or both directly.
  static bool sameDraftWay(SshHostDraft a, SshHostDraft b) =>
      (a.tailscaleAccountId == null && a.indirect) ==
          (b.tailscaleAccountId == null && b.indirect) &&
      a.tailscaleAccountId == b.tailscaleAccountId;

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
