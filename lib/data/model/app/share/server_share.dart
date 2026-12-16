import 'package:fl_lib/fl_lib.dart' show SqliteDb;
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';

part 'server_share.freezed.dart';
part 'server_share.g.dart';

/// What [ServerShare.of] could not carry across to another device.
///
/// Surfaced rather than dropped quietly: each of these is something the sender
/// configured and the receiver will not have, and the difference between a
/// server that works and one that fails at connect time is exactly this list.
enum ServerShareOmission {
  /// [SshCredential.jumpId] / `jumpIds` name *other servers* by id. Carrying
  /// them would hand the receiver a reference to a record they do not have.
  jumpServer,

  /// `keyPath` and `identityFiles` are paths on the sender's filesystem. Only
  /// `~/.ssh/config` import writes them, so this is a desktop-only case.
  localKeyPath,

  /// `BmcCfg.credId` names a row in `bmc_credential`, which this payload does
  /// not carry. The address survives, the account does not.
  bmcCredential,

  /// The server names a key id that is not in this device's store. Nothing to
  /// pack, so the reference goes too — a dangling one would look like key
  /// auth and behave like nothing.
  missingKey,

  /// The server names a proxy id that is not in this device's store.
  missingProxy,

  /// A Cloudflare hop's service token has not synced to this device yet.
  missingCloudflareToken,

  /// The server uses a userspace Tailscale account, which shares omit so
  /// device-local tailnet identities and credentials never leave this device.
  tailscale,
}

/// Raised when a payload was written by a build that knows more than this one.
///
/// Refused rather than decoded on a best-effort basis: an unknown version is a
/// shape, and reading it with this version's expectations produces a server
/// that looks complete and is not.
class ServerShareTooNewException implements Exception {
  const ServerShareTooNewException(this.version);

  final int version;

  @override
  String toString() =>
      'ServerShareTooNewException($version > ${ServerShare.formatVer})';
}

/// One server, packed to be handed to another device.
///
/// Distinct from `BackupV2` on purpose. A backup is the whole state and is
/// merged, where an absent key means a deletion; this is a fragment and is
/// *added*, so it can never remove anything the receiver has. The two have no
/// reader in common for that reason.
@freezed
abstract class ServerShare with _$ServerShare {
  const ServerShare._();

  const factory ServerShare({
    required int version,

    /// Already made portable by [ServerShare.of] — see [ServerShareOmission]
    /// for what that means.
    required Spi spi,

    /// The private keys [spi] refers to, by value. Normally zero or one; a
    /// list because the field is what makes the payload self-contained and a
    /// server growing a second key reference should not need a format change.
    @Default(<PrivateKeyInfo>[]) List<PrivateKeyInfo> keys,

    /// [spi]'s PVE configuration, which is a table of its own rather than
    /// part of [Spi].
    PveConfig? pve,

    /// [spi]'s linked BMC endpoint, stripped of its device-local credential id.
    BmcCfg? bmc,

    /// [spi]'s SSH proxy, carried by value in legacy v3/v4 payloads.
    SshProxy? proxy,

    /// Self-contained route credentials (v5+ payloads), serialized as JSON maps.
    @Default(<Map<String, dynamic>>[]) List<Map<String, dynamic>> credentials,

    /// Self-contained route nodes (v5+ payloads), serialized as JSON maps.
    @Default(<Map<String, dynamic>>[]) List<Map<String, dynamic>> nodes,

    /// Decoded legacy v1–v4 server payload carried for backward-compatible
    /// import after [Spi] dropped its legacy connection fields (#2107).
    @JsonKey(includeFromJson: false, includeToJson: false)
    LegacySpiData? legacySpi,

    /// Unix milliseconds, or null for a payload with no deadline.
    ///
    /// Set for the QR flavour and not for the file one, which is the whole
    /// difference between them: a QR is shown on a screen in a room, and the
    /// realistic way it leaks is a photograph. A deadline does not make the
    /// six-digit code longer, it bounds how long guessing it is worth doing.
    /// A file the user deliberately saved has no such moment to expire from.
    int? expiresAt,
  }) = _ServerShare;

  /// Must stay a single expression: `Freezed.needsJsonSerializable` only emits
  /// `@JsonSerializable()` when this factory's body `is ExpressionFunctionBody`
  /// — with a block body the `.g.dart` silently stops carrying `toJson`. Same
  /// trap as `BackupV2.fromJson`.
  factory ServerShare.fromJson(Map<String, dynamic> json) =>
      _attachLegacySpi(_$ServerShareFromJson(json), json);

  static ServerShare _attachLegacySpi(
    ServerShare share,
    Map<String, dynamic> json,
  ) {
    if (share.version < formatVer &&
        share.nodes.isEmpty &&
        json['spi'] is Map) {
      final legacy = LegacySpiData.fromJson(
        Map<String, dynamic>.from(json['spi'] as Map),
      );
      if (legacy.hasLegacyConnectionFields) {
        return share.copyWith(spi: legacy.base, legacySpi: legacy);
      }
    }
    return share;
  }

  /// Bumped when the shape changes in a way an older reader would get wrong.
  ///
  /// v1: single SSH key (`pubKeyId`/`keyId`).
  /// v2: ordered multi-key SSH auth (`keyIds`); still emits v1 when zero or one
  /// key is carried so older builds can import single-key shares.
  /// v3: bundled SSH proxy (`proxy`); still emits v1/v2 when no proxy is
  /// carried so older builds keep importing shares without proxies.
  /// v4: Tailcat SSH transport (`tailcatAddress`/`tailcatDerpMapUrl`); still
  /// emits v1/v2/v3 when no Tailcat route is used.
  /// v5: route-based payload carrying inlined owned `credentials` and `nodes`
  /// (#2107).
  static const formatVer = 5;

  /// Decoded v5 route credentials.
  List<route.Credential> get decodedCredentials => [
    for (final m in credentials) route.Credential.fromJson(m),
  ];

  /// Decoded v5 route nodes.
  List<Node> get decodedNodes => [
    for (final m in nodes) Node.fromJson(m),
  ];

  /// Packs [spi] and whatever key, credential, or node it points at.
  ///
  /// [ttl] sets [expiresAt]. Null means the payload never expires.
  static ServerShare of(Spi spi, {Duration? ttl}) {
    final packed = _packRoutes(spi);
    final bmcTarget = Stores.bmcTarget.forServer(spi.id);
    return ServerShare(
      version: formatVer,
      spi: packed.spi,
      keys: packed.keys,
      credentials: [for (final c in packed.credentials) c.toJson()],
      nodes: [for (final n in packed.nodes) n.toJson()],
      pve: Stores.pve.fetch(spi.id),
      bmc: bmcTarget == null
          ? null
          : BmcCfg(
              addr: bmcTarget.addr,
              certSha256: bmcTarget.certSha256,
            ),
      expiresAt: ttl == null
          ? null
          : DateTime.now().add(ttl).millisecondsSinceEpoch,
    );
  }

  /// Whether [spi] still has at least one shareable route after applying
  /// [omissionsOf].
  static bool canShare(Spi spi) {
    final packed = _packRoutes(spi);
    return packed.spi.routes.any((r) => r.enabled);
  }

  static ({
    Spi spi,
    List<PrivateKeyInfo> keys,
    List<route.Credential> credentials,
    List<Node> nodes,
    Set<ServerShareOmission> omissions,
  })
  _packRoutes(Spi spi) {
    final omissions = <ServerShareOmission>{};
    ServerShareOmission missingCredential(Node node) => node is CloudflareNode
        ? ServerShareOmission.missingCloudflareToken
        : ServerShareOmission.missingProxy;
    final nodesById = {for (final n in Stores.node.fetch()) n.id: n};
    final credsById = {for (final c in Stores.credential.fetch()) c.id: c};
    final pendingVias = PendingRefs.allNodeVias(SqliteDb.instance);
    final pendingCreds = PendingRefs.allNodeCreds(SqliteDb.instance);
    final pendingTs = PendingRefs.pendingTailscaleAccountsByNodeId(
      SqliteDb.instance,
    );

    final keptRoutes = <ServerRoute>[];
    final includedNodes = <String, Node>{};
    final includedCreds = <String, route.Credential>{};
    final includedKeys = <String, PrivateKeyInfo>{};

    for (final r in spi.routes) {
      final chain = <Node>[];
      final visited = <String>{};
      var dropRoute = false;
      String? curId = r.nodeId;

      while (curId != null) {
        if (!visited.add(curId)) {
          dropRoute = true;
          break;
        }
        final node = nodesById[curId];
        if (node == null) {
          if (pendingTs.containsKey(curId)) {
            omissions.add(ServerShareOmission.tailscale);
          } else {
            omissions.add(ServerShareOmission.missingProxy);
          }
          dropRoute = true;
          break;
        }
        if (node is TailscaleNode) {
          omissions.add(ServerShareOmission.tailscale);
          dropRoute = true;
          break;
        }
        if (node.isOwned && node.ownerServerId != spi.id) {
          omissions.add(ServerShareOmission.jumpServer);
          dropRoute = true;
          break;
        }
        if (pendingVias[node.id] case final pendingTarget?) {
          if (pendingTs.containsKey(pendingTarget)) {
            omissions.add(ServerShareOmission.tailscale);
          } else {
            omissions.add(ServerShareOmission.missingProxy);
          }
          dropRoute = true;
          break;
        }
        if (node.kind.credentialOptional &&
            node.credentialId == null &&
            pendingCreds.containsKey(node.id)) {
          omissions.add(missingCredential(node));
          dropRoute = true;
          break;
        }
        if (node.credentialId case final cid?) {
          if (!credsById.containsKey(cid)) {
            omissions.add(missingCredential(node));
            dropRoute = true;
            break;
          }
        }
        chain.add(node);
        curId = node.via;
      }

      if (dropRoute || chain.isEmpty) continue;
      keptRoutes.add(r);

      for (final node in chain) {
        includedNodes[node.id] = node.withOwnership(
          name: null,
          ownerServerId: spi.id,
        );
        if (node.credentialId case final cid?) {
          final rawCred = credsById[cid]!;
          if (rawCred is route.SshCredential) {
            if (rawCred.identityFiles.isNotEmpty) {
              omissions.add(ServerShareOmission.localKeyPath);
            }
            final keptKeyIds = <String>[];
            for (final keyId in rawCred.keyIds) {
              final k = Stores.key.fetchOne(keyId);
              if (k == null) {
                omissions.add(ServerShareOmission.missingKey);
              } else {
                includedKeys[k.id] = k;
                keptKeyIds.add(k.id);
              }
            }
            includedCreds[cid] = rawCred.copyWith(
              name: () => null,
              ownerServerId: () => spi.id,
              keyIds: keptKeyIds,
              identityFiles: const [],
            );
          } else {
            includedCreds[cid] = rawCred.withOwnership(
              name: null,
              ownerServerId: spi.id,
            );
          }
        }
      }
    }

    if (Stores.bmcTarget.forServer(spi.id)?.credId != null) {
      omissions.add(ServerShareOmission.bmcCredential);
    }

    return (
      spi: spi.copyWith(routes: keptRoutes),
      keys: includedKeys.values.toList(),
      credentials: includedCreds.values.toList(),
      nodes: includedNodes.values.toList(),
      omissions: omissions,
    );
  }

  /// What [of] would leave behind, so a dialog can say so before anything is
  /// handed over.
  static Set<ServerShareOmission> omissionsOf(Spi spi) =>
      _packRoutes(spi).omissions;

  /// Whether a password, token or key goes along by value.
  bool get carriesSecret {
    if (keys.isNotEmpty) return true;
    for (final c in decodedCredentials) {
      final secret = switch (c) {
        route.SshCredential(:final pwd) => pwd,
        route.MonitorCredential(:final pwd) => pwd,
        route.ProxyCredential(:final pwd) => pwd,
        route.CloudflareCredential(:final clientSecret) => clientSecret,
      };
      if (secret != null && secret.isNotEmpty) return true;
    }
    for (final n in decodedNodes) {
      if (n is TailcatNode && n.address.isNotEmpty) return true;
    }
    return [
      legacySpi?.ssh?.pwd,
      legacySpi?.ssh?.tailcatAddress,
      legacySpi?.monitorHttp?.pwd,
      spi.wolCfg?.pwd,
      pve?.pwd,
      pve?.tokenSecret,
      proxy?.pwd,
    ].any((it) => it != null && it.isNotEmpty);
  }

  /// Whether this payload's deadline has passed.
  ///
  /// A payload with no deadline never expires. [now] is injectable so the test
  /// for the boundary does not have to sleep.
  bool isExpired([DateTime? now]) {
    final at = expiresAt;
    if (at == null) return false;
    return (now ?? DateTime.now()).millisecondsSinceEpoch > at;
  }

  /// Refuses a payload this build cannot read correctly.
  void validate() {
    if (version > formatVer) throw ServerShareTooNewException(version);
  }
}
