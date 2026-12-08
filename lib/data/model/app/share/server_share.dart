import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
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

    /// [spi]'s SSH proxy, carried by value so the receiving device can connect
    /// without pre-creating the proxy entry.
    SshProxy? proxy,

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
      _$ServerShareFromJson(json);

  /// Bumped when the shape changes in a way an older reader would get wrong.
  ///
  /// v1: single SSH key (`pubKeyId`/`keyId`).
  /// v2: ordered multi-key SSH auth (`keyIds`); still emits v1 when zero or one
  /// key is carried so older builds can import single-key shares.
  /// v3: bundled SSH proxy (`proxy`); still emits v1/v2 when no proxy is
  /// carried so older builds keep importing shares without proxies.
  /// v4: Tailcat SSH transport (`tailcatAddress`/`tailcatDerpMapUrl`); still
  /// emits v1/v2/v3 when no Tailcat route is used.
  static const formatVer = 4;

  /// Packs [spi] and whatever key or proxy it points at.
  ///
  /// [ttl] sets [expiresAt]. Null means the payload never expires.
  static ServerShare of(Spi spi, {Duration? ttl}) {
    final keys = <PrivateKeyInfo>[];
    for (final keyId in spi.ssh?.resolvedKeyIds ?? const <String>[]) {
      final key = Stores.key.fetchOne(keyId);
      if (key != null) keys.add(key);
    }

    final proxyId = spi.ssh?.proxyId?.trim();
    final proxy = (proxyId == null || proxyId.isEmpty)
        ? null
        : Stores.sshProxy.fetchOne(proxyId);
    final bmcTarget = Stores.bmcTarget.forServer(spi.id);

    final version = spi.ssh?.hasTailcat == true
        ? formatVer
        : proxy != null
        ? 3
        : (keys.length > 1 ? 2 : 1);

    return ServerShare(
      version: version,
      spi: _portable(
        spi,
        keptKeyIds: [for (final k in keys) k.id],
        keptProxyId: proxy?.id,
      ),
      keys: keys,
      pve: Stores.pve.fetch(spi.id),
      bmc: bmcTarget == null
          ? null
          : BmcCfg(
              addr: bmcTarget.addr,
              certSha256: bmcTarget.certSha256,
            ),
      proxy: proxy,
      expiresAt: ttl == null
          ? null
          : DateTime.now().add(ttl).millisecondsSinceEpoch,
    );
  }

  /// What [of] would leave behind, so a dialog can say so before anything is
  /// handed over.
  static Set<ServerShareOmission> omissionsOf(Spi spi) {
    final out = <ServerShareOmission>{};
    final ssh = spi.ssh;
    if (ssh != null) {
      if (ssh.resolvedJumpIds.isNotEmpty) {
        out.add(ServerShareOmission.jumpServer);
      }
      if (ssh.identityFiles?.any((p) => p.isNotEmpty) == true) {
        out.add(ServerShareOmission.localKeyPath);
      }
      if (ssh.resolvedKeyIds.any((id) => Stores.key.fetchOne(id) == null)) {
        out.add(ServerShareOmission.missingKey);
      }
      final trimmedProxyId = ssh.proxyId?.trim();
      if (trimmedProxyId != null &&
          trimmedProxyId.isNotEmpty &&
          Stores.sshProxy.fetchOne(trimmedProxyId) == null) {
        out.add(ServerShareOmission.missingProxy);
      }
    }
    if (Stores.bmcTarget.forServer(spi.id)?.credId != null) {
      out.add(ServerShareOmission.bmcCredential);
    }
    final hasSshTailscale = ssh?.tailscaleAccountId?.trim().isNotEmpty ?? false;
    final hasMonitorTailscale =
        spi.monitorHttp?.tailscaleAccountId?.trim().isNotEmpty ?? false;
    if (hasSshTailscale || hasMonitorTailscale) {
      out.add(ServerShareOmission.tailscale);
    }
    return out;
  }

  /// Strips every reference that only means something on the sender's device.
  ///
  /// [keptKeyIds] are the keys the payload actually carries; any id not in it
  /// is dropped rather than handed over as a dangling id.
  static Spi _portable(
    Spi spi, {
    required List<String> keptKeyIds,
    required String? keptProxyId,
  }) {
    final ssh = spi.ssh;
    final monitorHttp = spi.monitorHttp;
    return spi.copyWith(
      ssh: ssh?.copyWith(
        keyId: () => keptKeyIds.firstOrNull,
        keyIds: () => keptKeyIds.isEmpty ? null : keptKeyIds,
        identityFiles: () => null,
        jumpIds: () => null,
        proxyId: () => keptProxyId,
        tailscaleAccountId: () => null,
        // Kept. It is a command line the user wrote, not a reference into a
        // store, and it is as likely to be right on the receiving machine as
        // on this one. Dropping it would break a working config silently.
      ),
      monitorHttp: monitorHttp?.withTailscaleAccountId(null),
    );
  }

  /// Whether a password, token or key goes along by value.
  bool get carriesSecret =>
      keys.isNotEmpty ||
      [
        spi.ssh?.pwd,
        spi.ssh?.tailcatAddress,
        spi.monitorHttp?.pwd,
        spi.wolCfg?.pwd,
        pve?.pwd,
        pve?.tokenSecret,
        proxy?.pwd,
      ].any((it) => it != null && it.isNotEmpty);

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
