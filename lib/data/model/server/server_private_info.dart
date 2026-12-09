import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/transport.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';

export 'package:server_box/data/model/route/server_route.dart';
export 'package:server_box/data/model/server/transport.dart';

part 'server_private_info.freezed.dart';
part 'server_private_info.g.dart';

enum SpiValidationError {
  jumpServerAndProxyCommandConflict,

  /// [SshCredential.proxyId] cannot be combined with jump servers,
  /// [SshCredential.tailscaleAccountId], or [SshCredential.proxyCommand].
  sshProxyConflict,

  /// [SshCredential.tailscaleAccountId] cannot be combined with jump servers,
  /// [SshCredential.proxyId], [SshCredential.tailcatAddress], or
  /// [SshCredential.proxyCommand].
  sshTailscaleConflict,

  /// [SshCredential.tailcatAddress] cannot be combined with jump servers,
  /// [SshCredential.proxyId], [SshCredential.tailscaleAccountId],
  /// [SshCredential.proxyCommand], or [SshCredential.moshEnabled].
  tailcatConflict,

  /// [Spi.ssh] is enabled without a direct host/IP or [SshCredential.tailcatAddress].
  missingSshHost,

  /// Neither [Spi.ssh] nor [Spi.monitorHttp] is configured, and the server
  /// is not [Spi.local].
  ///
  /// This used to be the opposite complaint — carrying *both* was the error.
  /// A server may now carry both, with [Spi.preferredTransport] saying which
  /// is tried first; what it still may not do is carry neither, which is a
  /// name and an address of nothing.
  noConnectionMethod,
}

class SpiValidationException implements Exception {
  const SpiValidationException(this.error);

  final SpiValidationError error;

  @override
  String toString() => 'SpiValidationException($error)';
}

/// In the first version, it's called `ServerPrivateInfo` which was designed to
/// store the private information of a server.
///
/// Some params named as `spi` in the codebase which is the abbreviation of `ServerPrivateInfo`.
///
/// Nowaday, more fields are added to this class, and it's renamed to `Spi`.
@freezed
abstract class Spi with _$Spi {
  const Spi._();

  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory Spi({
    required String name,

    /// How to reach this server over SSH, or null if it isn't configured for
    /// SSH at all. A peer of [monitorHttp] — see `ServerConnectCredential`.
    ///
    /// Nested rather than flat (as `ip`/`port`/`user`/... used to be) so that
    /// "has SSH" is expressible. While they were flat and non-nullable, a
    /// monitor-only server had to invent an address and a user named
    /// `monitor` to satisfy them.
    SshCredential? ssh,

    /// Reach this server via a `monitor` instance's HTTP API. A peer of
    /// [ssh]; a server may carry either one, or both.
    MonitorHttpCredential? monitorHttp,

    /// Whether [ssh] is dialled at all.
    ///
    /// Off is not the same as absent, which is why this exists: turning a
    /// method off used to mean the editor dropped its fields on save, so
    /// coming back to it meant typing the host, the port, the account and the
    /// key again. Off keeps all of that and stops the app using it.
    ///
    /// Read through [Spix.sshOn] and [Spix.monitorOn], never on their own: a
    /// switch that is on for a method with nothing configured means nothing,
    /// and the pair of questions is one question.
    ///
    /// True for every record written before the switches existed, which is
    /// what those servers were doing.
    @Default(true) bool sshEnabled,
    @Default(true) bool monitorEnabled,

    /// This server is the device the app runs on: commands are processes
    /// started here, the terminal is a local pty and the files are this
    /// device's own.
    ///
    /// Excludes the other two rather than joining the order. "This device"
    /// needs no address and no credential, and a record that is local and
    /// also dials an address would be two machines under one name. [ssh] and
    /// [monitorHttp] are kept when this is on, the same way a switched-off
    /// method keeps its fields, so turning it off does not mean retyping them;
    /// [Spix.sshOn] and [Spix.monitorOn] are what stop them being dialled.
    ///
    /// Means whichever device reads the record. A backup restored or a sync
    /// pulled on another machine shows that machine, and on a platform
    /// without `LocalServer.isSupported` the server reports that it cannot be
    /// read rather than reaching for an address.
    @Default(false) bool local,

    /// Which of the two is tried first, when both are configured.
    ///
    /// Null on every server with only one way in, which is most of them, and
    /// on every record written before the two could coexist. Read through
    /// [Spix.transport], which resolves that.
    ///
    /// A name this build does not know reads as null rather than throwing.
    /// Without that, one unrecognised word makes `Spi.fromJson` fail and takes
    /// the *whole server record* with it — through a backup restore, a sync,
    /// or a shared QR code. A build that grows a third transport writes a word
    /// this one has never seen, and losing a server over it would be a far
    /// worse answer than falling back to the resolution [Spix.transport]
    /// already does for a preference that names nothing configured.
    @JsonKey(
      includeIfNull: false,
      unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    )
    ServerTransport? preferredTransport,
    List<String>? tags,
    @Default(true) bool autoConnect,
    ServerCustom? custom,
    WakeOnLanCfg? wolCfg,

    /// It only applies to SSH terminal.
    Map<String, String>? envs,
    @Default('') @JsonKey(fromJson: Spi.parseId) String id,

    /// Custom system type (unix or windows). If set, skip auto-detection.
    @JsonKey(includeIfNull: false) SystemType? customSystemType,

    /// Disabled command types for this server
    @JsonKey(includeIfNull: false) List<String>? disabledCmdTypes,

    /// Ordered destination nodes used to reach this server (#2107).
    @Default(<ServerRoute>[]) List<ServerRoute> routes,

    /// Per-server dial strategy override; null defers to the global setting.
    @JsonKey(
      includeIfNull: false,
      unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    )
    DialMode? dialMode,

    /// SSH session preferences independent of how the connection is routed
    /// (file transport and Mosh settings).
    @JsonKey(includeIfNull: false) SshUsage? sshUsage,
  }) = _Spi;

  /// Accepts both the nested layout and the pre-v3 flat one, so old backups,
  /// QR codes shared from older builds and `~/.ssh/config` imports keep
  /// working. Writing only ever produces the nested layout.
  factory Spi.fromJson(Map<String, dynamic> json) =>
      _$SpiFromJson(json.containsKey('ssh') ? json : _liftFlatSsh(json));

  /// Moves the pre-v3 top-level SSH keys under `ssh`.
  ///
  /// A record with none of them is left without SSH rather than given an
  /// empty one: absent means "not configured", and inventing a blank host
  /// would make it look reachable.
  static Map<String, dynamic> _liftFlatSsh(Map<String, dynamic> json) {
    const flatKeys = [
      'ip',
      'port',
      'user',
      'pwd',
      'pubKeyId',
      // Missing from this list, so a flat record carrying one decoded with no
      // key at all — silently turning an `IdentityFile` credential into
      // password auth. Listed whether or not any release wrote it flat: the
      // cost of naming a key nothing carries is nothing.
      'keyPath',
      'identityFiles',
      'alterUrl',
      'jumpId',
      'jumpIds',
      'proxyCommand',
    ];
    final ip = json['ip'];
    if (ip is! String || ip.isEmpty) return json;

    final lifted = Map<String, dynamic>.from(json)
      ..removeWhere((k, _) => flatKeys.contains(k));
    lifted['ssh'] = {
      for (final k in flatKeys)
        if (json[k] != null) k: json[k],
    };
    return lifted;
  }

  /// Says *which* server without saying where it is or who logs into it.
  ///
  /// **This string ends up in places nobody chose.** Riverpod names a family
  /// provider by its argument's `toString`, and four providers are keyed by a
  /// whole [Spi] — so `Spi<user@host:port>` was quoted verbatim into an
  /// `UnmountedRefException` and uploaded with it, address, account and all.
  /// A `toString` is not a display string; [displayAddr] is, and the pages
  /// that want an address call it directly.
  ///
  /// [Redact.id] rather than the raw [id] so this reads as the same token the
  /// crumbs carry under `server` — a report can still be followed through one
  /// machine, which is all an identifier here is for.
  @override
  String toString() => 'Spi<${Redact.id(id)}>';

  /// Canonical v53 JSON without legacy connection fields (`ssh`, `monitorHttp`,
  /// `sshEnabled`, `monitorEnabled`, `local`, `preferredTransport`).
  ///
  /// Used by `ServerStore.toJson` for sync ops and v53 backups so legacy
  /// compatibility projections are never serialized onto the wire.
  ///
  /// TODO(#2107): remove once legacy fields are deleted in PR 7.
  Map<String, dynamic> toRouteJson() {
    final json = toJson();
    json.remove('ssh');
    json.remove('monitorHttp');
    json.remove('sshEnabled');
    json.remove('monitorEnabled');
    json.remove('local');
    json.remove('preferredTransport');
    if (sshUsage == null || sshUsage!.isDefault) {
      json.remove('sshUsage');
    }
    return json;
  }

  /// Whether any legacy v52 connection field is populated on this instance.
  ///
  /// TODO(#2107): remove in PR 7.
  bool get hasLegacyConnectionFields =>
      ssh != null || monitorHttp != null || local;

  /// Copy with all legacy compatibility connection fields cleared.
  ///
  /// TODO(#2107): remove in PR 7.
  Spi withoutLegacyConnectionFields() => copyWith(
    ssh: null,
    monitorHttp: null,
    sshEnabled: true,
    monitorEnabled: true,
    local: false,
    preferredTransport: null,
  );

  /// Transitional configuration equality between a stored (route + projected
  /// legacy fields) [Spi] and either a pure legacy-shaped or pure route-shaped
  /// [Spi].
  ///
  /// Used by optimistic-concurrency guards (`ServerStore._requireStored`,
  /// `ServersNotifier._updateServer`, `ServerNotifier.recordActiveTransport`)
  /// while unmigrated callers still construct legacy-shaped [Spi] instances.
  ///
  /// TODO(#2107): remove in PR 7 once legacy connection fields are deleted.
  bool sameConfigAs(Spi other) {
    if (this == other) return true;
    // Pure route-shaped vs stored (routes + legacy projection).
    if (routes.isNotEmpty && other.routes.isNotEmpty) {
      if (!hasLegacyConnectionFields || !other.hasLegacyConnectionFields) {
        return withoutLegacyConnectionFields() ==
            other.withoutLegacyConnectionFields();
      }
      return false;
    }
    // One side is legacy-only (routes empty) and the other is stored (routes
    // populated + legacy projection). Compare on normalized legacy shape.
    if (routes.isEmpty != other.routes.isEmpty &&
        hasLegacyConnectionFields &&
        other.hasLegacyConnectionFields) {
      return _normalizeLegacyForCompare() ==
          other._normalizeLegacyForCompare();
    }
    return false;
  }

  Spi _normalizeLegacyForCompare() {
    final normSsh = ssh?.copyWith(
      keyId: () => ssh!.resolvedKeyIds.firstOrNull,
      keyIds: () =>
          ssh!.resolvedKeyIds.isEmpty ? null : ssh!.resolvedKeyIds,
      identityFiles: () => ssh!.resolvedIdentityFiles.isEmpty
          ? null
          : ssh!.resolvedIdentityFiles,
      jumpIds: () =>
          ssh!.resolvedJumpIds.isEmpty ? null : ssh!.resolvedJumpIds,
    );
    return copyWith(
      ssh: normSsh,
      routes: const <ServerRoute>[],
      dialMode: null,
      sshUsage: null,
    );
  }

  /// Returns [id] when valid, or generates one when it is null or empty.
  static String parseId(Object? id) {
    if (id == null || id is! String || id.isEmpty) return ShortId.generate();
    return id;
  }
}

extension Spix on Spi {
  /// Shorthand for the SSH-only helpers; null when this server has no SSH
  /// configuration, which callers must handle rather than assume away.
  List<String> get resolvedJumpIds => ssh?.resolvedJumpIds ?? const [];

  String? get firstJumpId => ssh?.firstJumpId;

  /// This server's SSH credential, or null when there is none *or* when SSH is
  /// switched off.
  ///
  /// The question every caller deciding how to reach the machine is actually
  /// asking. [Spi.ssh] is the stored configuration and stays readable with the
  /// switch off — that is the point of the switch — so it answers "is there a
  /// host to put in the form", which is a different question and the one the
  /// editor asks.
  SshCredential? get sshOn => sshEnabled && !local ? ssh : null;

  /// This server's monitor agent, or null when there is none *or* when it is
  /// switched off. The peer of [sshOn]; [Spix.monitor] is the stored one.
  ///
  /// Both are null on a [Spi.local] server, whatever is on file.
  MonitorHttpCredential? get monitorOn =>
      monitorEnabled && !local ? monitor : null;

  /// [monitorOn] when a process other than this app (a home-screen widget, a
  /// paired watch) can reach it: an agent behind the app's userspace tailnet
  /// answers only here.
  MonitorHttpCredential? get monitorDirect => switch (monitorOn) {
    final m? when m.tailscaleAccountId == null => m,
    _ => null,
  };

  SpiValidationError? validate() {
    // Nothing is dialled, so nothing about the parked configuration can be in
    // conflict.
    if (local) return null;
    // The credential that is going to be *dialled*, not the one on file. With
    // SSH switched off its settings are kept and never used, so a conflict
    // among them is not a reason to refuse the record — and the fields it
    // would name are not on screen to be corrected. Switching SSH back on is
    // a save of its own, and this refuses it then.
    final s = sshOn;
    if (s == null && monitorOn == null) {
      // Both switched off is a server that cannot be connected, and the form
      // says so while it is being edited — but it is not a record worth
      // keeping, so the save is what refuses it. A server is a way in.
      return SpiValidationError.noConnectionMethod;
    }
    if (s == null) return null;
    final hasTailcat = s.hasTailcat;
    if (!hasTailcat && s.ip.trim().isEmpty) {
      return SpiValidationError.missingSshHost;
    }
    final hasJumpServer = s.resolvedJumpIds.isNotEmpty;
    final proxy = s.proxyCommand;
    final hasProxyCommand = proxy != null && proxy.trim().isNotEmpty;
    final hasProxy = s.proxyId != null && s.proxyId!.trim().isNotEmpty;
    final hasTailscale =
        s.tailscaleAccountId != null && s.tailscaleAccountId!.trim().isNotEmpty;
    if (hasTailcat &&
        (hasJumpServer ||
            hasProxy ||
            hasTailscale ||
            hasProxyCommand ||
            s.moshEnabled)) {
      return SpiValidationError.tailcatConflict;
    }
    if (hasJumpServer && hasProxyCommand) {
      return SpiValidationError.jumpServerAndProxyCommandConflict;
    }
    if (hasProxy && (hasJumpServer || hasProxyCommand || hasTailscale)) {
      return SpiValidationError.sshProxyConflict;
    }
    if (hasTailscale && (hasJumpServer || hasProxyCommand)) {
      return SpiValidationError.sshTailscaleConflict;
    }
    return null;
  }

  void validateOrThrow() {
    final validationError = validate();
    if (validationError == null) return;
    throw SpiValidationException(validationError);
  }

  /// An address to identify this server by in logs and lists. Prefers SSH,
  /// falls back to the monitor endpoint for servers that have no SSH
  /// configuration, and finally to the opaque [Spi.id].
  String get displayAddr {
    if (local) return 'localhost';
    final s = ssh;
    // A tunneled server has no address of its own — showing `user@:22` would
    // be noise, and showing `127.0.0.1` would be wrong on every such server.
    // Tailcat addresses are secret capability tokens and are never shown here.
    if (s != null) {
      final host = (s.hasTailcat || s.ip.trim().isEmpty)
          ? SshCredential.tailcatDisplayHost
          : s.ip;
      return '${s.user}@$host:${s.port}';
    }
    return monitorHttp?.addr ?? id;
  }

  /// Which way of reaching this server is tried first.
  ///
  /// With one configured there is nothing to prefer, and the answer is
  /// whichever exists — so a stored preference naming the *other* one is
  /// ignored rather than honoured into a dead end. That happens: turning a
  /// server's SSH off leaves the preference behind, and nothing clears it.
  ///
  /// With both, and nothing stored, SSH leads. Not arbitrary — it is what
  /// every such server was before this field existed, and it is the transport
  /// that can do everything, so a server that gains an agent does not quietly
  /// lose its terminal.
  ServerTransport get transport {
    if (local) return ServerTransport.local;
    final hasSsh = sshOn != null;
    final hasMonitor = monitorOn != null;
    if (!hasMonitor) return ServerTransport.ssh;
    if (!hasSsh) return ServerTransport.monitorHttp;
    return preferredTransport ?? ServerTransport.ssh;
  }

  /// The other way in, when there is one.
  ServerTransport? get fallbackTransport {
    if (sshOn == null || monitorOn == null) return null;
    return transport == ServerTransport.ssh
        ? ServerTransport.monitorHttp
        : ServerTransport.ssh;
  }

  /// This server's monitor agent as configured, switch or no switch.
  ///
  /// What the editor and the display read. Anything deciding whether to *dial*
  /// it wants [monitorOn].
  MonitorHttpCredential? get monitor {
    final m = monitorHttp;
    if (m == null || m.addr.trim().isEmpty) return null;
    return m;
  }

  /// The pre-1155 storage key.
  ///
  /// SSH-only by construction: no install old enough to still be keyed this
  /// way could have had a monitor server.
  String get oldId {
    final s = ssh;
    return s == null ? id : '${s.user}@${s.ip}:${s.port}';
  }


  /// Json encode to string.
  String toJsonString() => json.encode(toJson());

  /// Returns true if the connection info is the same as [other].
  ///
  /// With no SSH on either side, the monitor agent's address: comparing only
  /// the SSH credentials answered true for any two monitor-only servers. The
  /// one local server has neither, and is the same as itself.
  bool isSameAs(Spi other) {
    if (local != other.local) return false;
    final a = ssh, b = other.ssh;
    if (a != null || b != null) return a != null && a.isSameAs(b);
    return monitorHttp?.addr == other.monitorHttp?.addr;
  }

  /// Returns true if the connection should be re-established.
  bool shouldReconnect(Spi old) {
    return !isSameAs(old) ||
        ssh?.alterUrl != old.ssh?.alterUrl ||
        monitorHttp != old.monitorHttp ||
        sshEnabled != old.sshEnabled ||
        monitorEnabled != old.monitorEnabled ||
        // Which transport leads decides where the status poll goes and which
        // connection `ensureExec` opens, so changing it has to tear down what
        // the old answer built.
        transport != old.transport;
  }

  /// Parse the SSH [SshCredential.alterUrl] to (ip, user, port).
  (String ip, String usr, int port) parseAlterUrl() {
    final s = ssh;
    if (s == null) {
      throw SSHErr(type: SSHErrType.connect, message: 'no ssh credential');
    }
    return s.parseAlterUrl();
  }

  /// Just for showing the struct of the class.
  ///
  /// **NOT** the default value.
  static final example = Spi(
    name: 'name',
    ssh: SshCredential(
      ip: 'ip',
      port: 22,
      user: 'root',
      pwd: 'pwd',
      keyId: 'private_key_id',
      alterUrl: 'user@ip:port',
      proxyCommand: 'socat - PROXY:proxy.example.com:%h:%p,proxyport=8080',
    ),
    tags: ['tag1', 'tag2'],
    autoConnect: true,
    custom: ServerCustom(
      preferTempDev: 'nvme-pci-0400',
      logoUrl: 'https://example.com/logo.png',
    ),
    id: 'id',
  );

  /// Returns true if the SSH user is 'root'.
  bool get isRoot => ssh?.isRoot ?? false;
}
