import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// A server found by a discovery or read from `~/.ssh/config`, before it is
/// saved: the [SshNode] its routes reach, the credential signing in there,
/// the hop the node goes through from this device ([hop], a shared
/// [TailscaleNode] or the server's own [CommandNode]), another address of the
/// same account ([alternate]), and the servers it jumps through
/// ([jumpServerIds], each tried in order).
///
/// Ids of the node and credential are placeholders until [toServer] gives
/// them the server's own.
@immutable
final class SshHostDraft {
  const SshHostDraft._({
    required this.spi,
    required this.node,
    required this.credential,
    this.hop,
    this.alternate,
    this.jumpServerIds = const [],
  });

  /// A server named [name] at [host]:[port], signed in to as [user].
  /// [tailscaleAccountId], [proxyCommand], and [cloudflare] are the hop,
  /// at most one.
  factory SshHostDraft({
    required String name,
    required String host,
    int port = 22,
    String user = 'root',
    List<String> identityFiles = const [],
    String? identityAgent,
    bool forwardAgent = false,
    String? controlPath,
    String? alias,
    String? tailscaleAccountId,
    String? proxyCommand,
    bool cloudflare = false,
    List<String> jumpServerIds = const [],
  }) {
    final ts = tailscaleAccountId?.trim().selfNotEmptyOrNull;
    final cmd = proxyCommand?.trim().selfNotEmptyOrNull;
    assert((ts != null ? 1 : 0) + (cmd != null ? 1 : 0) + (cloudflare ? 1 : 0) <= 1);
    final Node? hop = switch ((ts, cmd, cloudflare)) {
      (final String id, _, _) => TailscaleNode(
        id: RouteIds.tailscaleNode(id),
        accountId: id,
      ),
      (_, final String command, _) => CommandNode(id: '', command: command),
      (_, _, true) => const CloudflareNode(id: ''),
      _ => null,
    };
    return SshHostDraft._(
      spi: Spi(id: ShortId.generate(), name: name),
      node: SshNode(
        id: '',
        host: host,
        port: port,
        credentialId: '',
        via: hop?.id,
        controlPath: controlPath,
        alias: SshNode.normalizeAlias(alias),
      ),
      credential: route.SshCredential(
        id: '',
        user: user,
        identityFiles: List.unmodifiable(identityFiles),
        identityAgent: identityAgent,
        forwardAgent: forwardAgent,
      ),
      hop: hop,
      jumpServerIds: List.unmodifiable(jumpServerIds),
    );
  }

  /// Its id and name; [toServer] gives it routes.
  final Spi spi;
  final SshNode node;
  final route.SshCredential credential;
  final Node? hop;
  final SshNode? alternate;
  final List<String> jumpServerIds;

  String get id => spi.id;
  String get name => spi.name;
  String get host => node.host;
  int get port => node.port;
  String get user => credential.user;

  String? get tailscaleAccountId => switch (hop) {
    TailscaleNode(:final accountId) => accountId,
    _ => null,
  };

  String? get proxyCommand => switch (hop) {
    CommandNode(:final command) => command,
    _ => null,
  };

  bool get isCloudflare => hop is CloudflareNode;

  /// Whether something stands between this device and [host] other than a
  /// Tailscale account: a jump, a command, or a Cloudflare Access tunnel.
  bool get indirect =>
      jumpServerIds.isNotEmpty || hop is CommandNode || hop is CloudflareNode;

  SshHostDraft _copy({
    Spi? spi,
    SshNode? node,
    route.SshCredential? credential,
    SshNode? Function()? alternate,
    List<String>? jumpServerIds,
  }) => SshHostDraft._(
    spi: spi ?? this.spi,
    node: node ?? this.node,
    credential: credential ?? this.credential,
    hop: hop,
    alternate: alternate != null ? alternate() : this.alternate,
    jumpServerIds: jumpServerIds ?? this.jumpServerIds,
  );

  SshHostDraft withSpi(Spi spi) => _copy(spi: spi);

  SshHostDraft withId(String id) => _copy(spi: spi.copyWith(id: id));

  SshHostDraft withUser(String user) =>
      _copy(credential: credential.copyWith(user: user));

  SshHostDraft withPort(int port) =>
      _copy(node: node.copyWith(port: port));

  /// The same account at [host]:[port] too, tried after [node].
  SshHostDraft withAlternate(({String host, int port})? at) => _copy(
    alternate: () => at == null
        ? null
        : SshNode(id: '', host: at.host, port: at.port, credentialId: ''),
  );

  SshHostDraft withJumps(List<String> serverIds) =>
      _copy(jumpServerIds: List.unmodifiable(serverIds));

  /// What saving it writes: [spi] with its routes, the nodes and credential
  /// it owns, and the shared [TailscaleNode] its hop is, when it has one.
  ///
  /// [jumpNodeIds] answers the SSH nodes a server it jumps through is
  /// reached at, in order: one route per node, [alternate] after each. A
  /// [CommandNode] reaches [host] only; [alternate] is then a direct route,
  /// off. Throws when a jump has no node, or [hop]'s Tailscale account has
  /// no name ([tailscaleAccountName]): a route around a missing hop would go
  /// somewhere the user never said.
  ({
    Spi spi,
    List<Node> nodes,
    List<route.Credential> credentials,
    List<TailscaleNode> sharedTailscaleNodes,
  })
  toServer({
    required List<String> Function(String jumpServerId) jumpNodeIds,
    required String? Function(String accountId) tailscaleAccountName,
  }) {
    final sid = spi.id;
    final cred = credential.copyWith(
      id: RouteIds.sshCredential(sid),
      ownerServerId: () => sid,
    );
    final nodes = <Node>[];
    final routes = <ServerRoute>[];
    final shared = <TailscaleNode>[];

    void add(String? via, {String? altVia, bool altEnabled = true}) {
      final primary = node.copyWith(
        id: RouteIds.sshNode(sid, via: via),
        ownerServerId: () => sid,
        credentialId: cred.id,
        via: () => via,
      );
      nodes.add(primary);
      routes.add(ServerRoute(nodeId: primary.id));
      if (alternate case final alt?) {
        final second = alt.copyWith(
          id: RouteIds.sshNodeAlt(sid, via: altVia),
          ownerServerId: () => sid,
          credentialId: cred.id,
          via: () => altVia,
          legacyAlgorithms: node.legacyAlgorithms,
          controlPath: () => node.controlPath,
          alias: () => node.alias,
        );
        nodes.add(second);
        routes.add(ServerRoute(nodeId: second.id, enabled: altEnabled));
      }
    }

    if (jumpServerIds.isNotEmpty) {
      final vias = <String>{};
      for (final id in jumpServerIds) {
        if (id == sid) continue;
        final reached = jumpNodeIds(id);
        if (reached.isEmpty) {
          throw StateError('No SSH route reaches jump $id of $name');
        }
        vias.addAll(reached);
      }
      if (vias.isEmpty) {
        throw StateError('No SSH route reaches a jump of $name');
      }
      for (final via in vias) {
        add(via, altVia: via);
      }
    } else {
      switch (hop) {
        case TailscaleNode(:final accountId, :final id):
          final account = tailscaleAccountName(accountId);
          if (account == null) {
            throw StateError('Tailscale account $accountId not found');
          }
          shared.add(TailscaleNode(id: id, name: account, accountId: accountId));
          add(id, altVia: id);
        case final CommandNode command:
          final own = CommandNode(
            id: RouteIds.commandNode(sid),
            ownerServerId: sid,
            command: command.command,
          );
          nodes.add(own);
          add(own.id, altEnabled: false);
        case final CloudflareNode cf:
          final own = CloudflareNode(
            id: RouteIds.cloudflareNode(sid),
            ownerServerId: sid,
            hostname: cf.hostname,
            serviceTokenId: cf.serviceTokenId,
            serviceTokenSecret: cf.serviceTokenSecret,
          );
          nodes.add(own);
          add(own.id, altEnabled: false);
        case _:
          add(null);
      }
    }

    return (
      spi: spi.copyWith(routes: routes),
      nodes: nodes,
      credentials: [cred],
      sharedTailscaleNodes: shared,
    );
  }
}
