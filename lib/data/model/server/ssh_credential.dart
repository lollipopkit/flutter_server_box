import 'package:flutter/foundation.dart' show listEquals;
import 'package:json_annotation/json_annotation.dart';
import 'package:server_box/data/model/app/error.dart';

part 'ssh_credential.g.dart';

/// How this app moves file contents to and from a server over SSH.
///
/// A property of the *host*, which is why it is stored per server rather than
/// as an app setting: one machine in someone's list may be a NAS running a
/// current OpenSSH and the next an OpenWrt router whose firmware has no SFTP
/// subsystem at all.
///
/// Not probed. Opening an SFTP session and falling back on failure would work
/// for the case it is aimed at and be wrong for every other kind of failure —
/// a link that dropped, an account that was locked — where the fallback can
/// only fail a second time, more slowly, and leave the user reading the wrong
/// error. The user knows which their device is; the app asks once.
enum SshFileTransport {
  /// The SFTP subsystem. One channel, random access, and a protocol that
  /// answers metadata questions itself, so it is what everything that can use
  /// it should use.
  sftp,

  /// `scp` for the bytes and a shell for everything else.
  ///
  /// For a host with no SFTP subsystem to offer (#1288). Slower and coarser —
  /// no random access, a channel per operation — but it needs nothing of the
  /// server that running a command does not already prove.
  scp,
}

/// Controls when Mosh local echo predictions are rendered above the terminal.
enum MoshPrediction {
  /// Show predictions automatically when latency or unacknowledged delay warrants it.
  adaptive,

  /// Always display speculative local echo for eligible printable input.
  always,

  /// Never display speculative local echo.
  never,
}

/// Everything needed to reach a server over SSH.
///
/// A peer of [MonitorHttpCredential], not the default: a server may carry
/// either, both, or (briefly, while being edited) neither. These fields used
/// to sit flat on [Spi] with `ip`/`port`/`user` non-nullable, which forced a
/// monitor-only server to invent an address and a user named `monitor` just to
/// satisfy them, and made "is SSH configured" impossible to express.
@JsonSerializable(includeIfNull: false)
final class SshCredential {
  final String ip;
  final int port;
  final String user;
  final String? pwd;

  /// [PrivateKeyInfo.id] of the primary stored key held in `Stores.key`.
  ///
  /// Read from records written before [keyIds] held every stored key; [toJson]
  /// mirrors [resolvedKeyIds.firstOrNull] here for older readers. Read
  /// [resolvedKeyIds].
  ///
  /// TODO(migration): drop, and its key in [toJson], once no supported build
  /// reads `pubKeyId` alone.
  @JsonKey(name: 'pubKeyId', includeToJson: false)
  final String? keyId;

  /// Ordered [PrivateKeyInfo.id]s held in `Stores.key`, tried in this order.
  final List<String>? keyIds;

  /// Ordered `IdentityFile` paths, as an `~/.ssh/config` import found them:
  /// desktop-only, never copied into the app. Null for a stored key.
  final List<String>? identityFiles;

  /// The ssh-agent whose keys are offered, as OpenSSH's `IdentityAgent` names
  /// one: `SSH_AUTH_SOCK` for the socket that variable holds, or a socket
  /// path (`~` and `${VAR}` expanded). Null offers no agent. Read on this
  /// machine when connecting; the keys never reach the app.
  final String? identityAgent;

  /// The [identityAgent] that is whatever `$SSH_AUTH_SOCK` points at.
  static const authSock = 'SSH_AUTH_SOCK';

  /// Whether [identityAgent] is offered to the server's sessions too, as
  /// OpenSSH's `ForwardAgent`: whoever is root there can sign with its keys
  /// while connected, so off unless asked for.
  final bool forwardAgent;

  /// Where an OpenSSH master connection to this server listens, as
  /// `ControlPath` names it (tokens expanded when connecting). A server
  /// reached through this one as a jump asks that master for its stream, as
  /// `ssh -W` does, when one is running; otherwise this connects as usual.
  /// Linux and macOS.
  final String? controlPath;

  /// Fallback `user@host:port` tried when [ip] is unreachable
  final String? alterUrl;

  /// Ordered jump-server candidates.
  final List<String>? jumpIds;

  /// Reusable SOCKS5 / HTTP CONNECT proxy (`SshProxy.id`), mutually exclusive
  /// with [jumpIds], [tailscaleAccountId], [tailcatAddress], and [proxyCommand].
  final String? proxyId;

  /// Reusable userspace Tailscale account (`TailscaleAccount.id`), mutually
  /// exclusive with [jumpIds], [proxyId], [tailcatAddress], and [proxyCommand].
  final String? tailscaleAccountId;

  final String? proxyCommand;

  /// Tailcat peer address (`tc...`) dialed directly over Tailcat's WireGuard
  /// data plane without a Tailscale account or system VPN. Mutually exclusive
  /// with [jumpIds], [proxyId], [tailscaleAccountId], and [proxyCommand].
  ///
  /// Treat as a secret capability token: never log or expose in display strings.
  final String? tailcatAddress;

  /// Optional custom DERP relay map URL override for [tailcatAddress].
  /// Null uses Tailcat's default relay map (`https://tailcat.dev/derpmap.json`).
  final String? tailcatDerpMapUrl;

  /// Non-secret host label used strictly in display strings when a server
  /// connects via [tailcatAddress] (stored [ip] is kept empty so old code
  /// paths can never dial a resolvable hostname).
  static const tailcatDisplayHost = 'tailcat';

  /// Which protocol carries file contents to and from this host.
  ///
  /// Defaulted rather than nullable: every record written before this existed
  /// was written by a build that only had SFTP, so "unset" and "SFTP" are the
  /// same answer and there is nothing for a reader to decide.
  @JsonKey(
    defaultValue: SshFileTransport.sftp,
    // A value this build does not know is a value from a build that had more
    // of them, and reading a backup should not throw over one.
    unknownEnumValue: SshFileTransport.sftp,
  )
  final SshFileTransport fileTransport;

  /// Whether this host may negotiate the algorithms SSH has retired.
  ///
  /// Defaulted false, so every record written before this existed goes on
  /// proposing exactly what it did. An old SSH daemon — a router's dropbear, a
  /// switch — often advertises only the SHA-1 `ssh-rsa` host key spelling,
  /// which the modern set no longer contains, and the handshake then dies at
  /// host-key negotiation with `No matching host key algorithm`, before any
  /// authentication is attempted. Turning this on appends the retired
  /// algorithms *after* the modern ones, so a host that offers anything current
  /// still negotiates it and only one with nothing else falls through.
  final bool allowLegacyAlgorithms;

  /// Whether interactive terminal sessions on this host should use Mosh over
  /// UDP after bootstrapping `mosh-server` via SSH.
  final bool moshEnabled;

  /// Optional UDP port or range passed to `mosh-server -p` (e.g. `60000:61000`).
  final String? moshPort;

  /// Optional remote path to `mosh-server` (defaults to `mosh-server`).
  final String? moshServerPath;

  /// Local echo prediction policy for Mosh terminal sessions.
  @JsonKey(
    defaultValue: MoshPrediction.adaptive,
    unknownEnumValue: MoshPrediction.adaptive,
  )
  final MoshPrediction moshPrediction;

  const SshCredential({
    required this.ip,
    this.port = 22,
    this.user = 'root',
    this.pwd,
    this.keyId,
    this.keyIds,
    this.identityFiles,
    this.identityAgent,
    this.forwardAgent = false,
    this.controlPath,
    this.alterUrl,
    this.jumpIds,
    this.proxyId,
    this.tailscaleAccountId,
    this.proxyCommand,
    this.tailcatAddress,
    this.tailcatDerpMapUrl,
    this.fileTransport = SshFileTransport.sftp,
    this.allowLegacyAlgorithms = false,
    this.moshEnabled = false,
    this.moshPort,
    this.moshServerPath,
    this.moshPrediction = MoshPrediction.adaptive,
  });

  /// Lifts pre-v1.0.1538 single-value `keyPath`/`jumpId` JSON keys into
  /// `identityFiles`/`jumpIds` when the list fields have no usable entries.
  factory SshCredential.fromJson(Map<String, dynamic> json) {
    final legacyKeyPath = json['keyPath'];
    final legacyJumpId = json['jumpId'];
    final rawFiles = json['identityFiles'];
    final rawJumps = json['jumpIds'];
    final liftFiles =
        !_hasUsableString(rawFiles) &&
        legacyKeyPath is String &&
        legacyKeyPath.isNotEmpty;
    final liftJumps =
        !_hasUsableString(rawJumps) &&
        legacyJumpId is String &&
        legacyJumpId.isNotEmpty;
    if (!liftFiles && !liftJumps) return _$SshCredentialFromJson(json);
    return _$SshCredentialFromJson({
      ...json,
      if (liftFiles) 'identityFiles': [legacyKeyPath],
      if (liftJumps) 'jumpIds': [legacyJumpId],
    });
  }

  static bool _hasUsableString(Object? raw) =>
      raw is List && raw.any((e) => e is String && e.isNotEmpty);

  /// Mirrors `pubKeyId` from [resolvedKeyIds] for older readers (see [keyId]).
  Map<String, dynamic> toJson() {
    final ids = resolvedKeyIds;
    final json = _$SshCredentialToJson(this);
    if (ids.isEmpty) {
      json.remove('keyIds');
    } else {
      json['keyIds'] = ids;
      json['pubKeyId'] = ids.first;
    }
    return json;
  }

  static List<String>? _normalizeKeyIds(Iterable<String?>? raw) {
    if (raw == null) return null;
    final ids = <String>[];
    for (final id in raw) {
      if (id == null || id.isEmpty || ids.contains(id)) continue;
      ids.add(id);
    }
    return ids.isEmpty ? null : ids;
  }

  /// [keyIds] first, falling back to the legacy single [keyId] only when that
  /// list yields nothing.
  List<String> get resolvedKeyIds {
    final ids = <String>[];
    void add(String? id) {
      if (id == null || id.isEmpty || ids.contains(id)) return;
      ids.add(id);
    }

    for (final id in keyIds ?? const <String>[]) {
      add(id);
    }
    if (ids.isEmpty) add(keyId);
    return ids;
  }

  String? get firstKeyId {
    final ids = resolvedKeyIds;
    return ids.isEmpty ? null : ids.first;
  }

  List<String> get resolvedJumpIds {
    final ids = <String>[];
    for (final id in jumpIds ?? const <String>[]) {
      if (id.isEmpty || ids.contains(id)) continue;
      ids.add(id);
    }
    return ids;
  }

  List<String> get resolvedIdentityFiles {
    if (resolvedKeyIds.isNotEmpty) return const [];
    final paths = <String>[];
    for (final path in identityFiles ?? const <String>[]) {
      if (path.isEmpty || paths.contains(path)) continue;
      paths.add(path);
    }
    return paths;
  }

  String? get firstJumpId {
    final ids = resolvedJumpIds;
    return ids.isEmpty ? null : ids.first;
  }

  /// One name for whichever key this credential uses, or null when it uses
  /// none.
  ///
  /// The transfer isolate is handed key material in a map it looks up by
  /// string, resolved for it on the main isolate (`SshTransferCreds`). That map
  /// was keyed by [keyId] alone, which cannot name a key that came from
  /// [keyPath] — so the two share one namespace here.
  ///
  /// Both sides are prefixed, not just the path. A key's id is whatever the
  /// user typed for its name, so it can be `path:/home/me/id_ed25519` as
  /// easily as anything else; leaving ids bare would let such a key and the
  /// file of that name collide in a bundle that carries both.
  ///
  /// Never stored — the bundle is built when a transfer is queued and lives
  /// only as long as it does — so the shape of these strings is free to change.
  String? get keyRef {
    final refs = keyRefs;
    return refs.isEmpty ? null : refs.first;
  }

  List<String> get keyRefs {
    final ids = resolvedKeyIds;
    if (ids.isNotEmpty) return [for (final id in ids) keyRefForId(id)];
    return [for (final path in resolvedIdentityFiles) 'path:$path'];
  }

  /// The same reference for a stored key named by its id alone.
  ///
  /// A function because two places have to arrive at the same string and never
  /// did: a connection unlocks under [keyRef], while the key editor invalidated
  /// and warmed the cache under the bare id. Editing an encrypted key therefore
  /// left the decrypted copy a connection was holding untouched, so the next
  /// connection authenticated with the key that had just been replaced — and
  /// the passphrase verified on save warmed an entry nothing ever read.
  static String keyRefForId(String id) => 'id:$id';

  /// Parses [alterUrl] into its (ip, user, port) parts. Throws [SSHErr] on any
  /// malformed input rather than guessing — the value is user-entered and a
  /// silent fallback would connect somewhere unintended.
  (String ip, String usr, int port) parseAlterUrl() {
    final url = alterUrl;
    if (url == null) {
      throw SSHErr(type: SSHErrType.connect, message: 'alterUrl is null');
    }
    final splited = url.split('@');
    if (splited.length != 2) {
      throw SSHErr(type: SSHErrType.connect, message: 'alterUrl no @');
    }
    final usr = splited[0];
    final idx = splited[1].lastIndexOf(':');
    if (idx == -1) {
      throw SSHErr(type: SSHErrType.connect, message: 'alterUrl no :');
    }
    final ip_ = splited[1].substring(0, idx);
    final port_ = int.tryParse(splited[1].substring(idx + 1));
    if (port_ == null || port_ <= 0 || port_ > 65535) {
      throw SSHErr(type: SSHErrType.connect, message: 'alterUrl port error');
    }
    return (ip_, usr, port_);
  }

  bool get isRoot => user == 'root';

  /// Whether this credential connects through a Tailcat peer address.
  bool get hasTailcat =>
      tailcatAddress != null && tailcatAddress!.trim().isNotEmpty;

  /// Whether Mosh can be used for this host's interactive terminal.
  ///
  /// Mosh requires direct UDP connectivity to the server and therefore cannot
  /// traverse SSH jump hosts, proxies, Tailcat tunnels, or custom ProxyCommand
  /// streams.
  bool get canUseMosh =>
      moshEnabled &&
      !hasTailcat &&
      resolvedJumpIds.isEmpty &&
      (proxyId == null || proxyId!.trim().isEmpty) &&
      (tailscaleAccountId == null || tailscaleAccountId!.trim().isEmpty) &&
      (proxyCommand == null || proxyCommand!.trim().isEmpty);

  SshCredential copyWith({
    String? ip,
    int? port,
    String? user,
    String? Function()? pwd,
    String? Function()? keyId,
    List<String>? Function()? keyIds,
    List<String>? Function()? identityFiles,
    String? Function()? identityAgent,
    bool? forwardAgent,
    String? Function()? controlPath,
    String? Function()? alterUrl,
    List<String>? Function()? jumpIds,
    String? Function()? proxyId,
    String? Function()? tailscaleAccountId,
    String? Function()? proxyCommand,
    String? Function()? tailcatAddress,
    String? Function()? tailcatDerpMapUrl,
    SshFileTransport? fileTransport,
    bool? allowLegacyAlgorithms,
    bool? moshEnabled,
    String? Function()? moshPort,
    String? Function()? moshServerPath,
    MoshPrediction? moshPrediction,
  }) {
    final nextKeyIds = keyIds != null
        ? _normalizeKeyIds(keyIds())
        : keyId != null
        ? _normalizeKeyIds([keyId()])
        : this.keyIds;
    final nextKeyId = (keyIds != null || keyId != null)
        ? nextKeyIds?.firstOrNull
        : this.keyId;
    return SshCredential(
      ip: ip ?? this.ip,
      port: port ?? this.port,
      user: user ?? this.user,
      pwd: pwd != null ? pwd() : this.pwd,
      keyId: nextKeyId,
      keyIds: nextKeyIds,
      identityFiles: identityFiles != null
          ? identityFiles()
          : this.identityFiles,
      identityAgent: identityAgent != null
          ? identityAgent()
          : this.identityAgent,
      forwardAgent: forwardAgent ?? this.forwardAgent,
      controlPath: controlPath != null ? controlPath() : this.controlPath,
      alterUrl: alterUrl != null ? alterUrl() : this.alterUrl,
      jumpIds: jumpIds != null ? jumpIds() : this.jumpIds,
      proxyId: proxyId != null ? proxyId() : this.proxyId,
      tailscaleAccountId: tailscaleAccountId != null
          ? tailscaleAccountId()
          : this.tailscaleAccountId,
      proxyCommand: proxyCommand != null ? proxyCommand() : this.proxyCommand,
      tailcatAddress: tailcatAddress != null
          ? tailcatAddress()
          : this.tailcatAddress,
      tailcatDerpMapUrl: tailcatDerpMapUrl != null
          ? tailcatDerpMapUrl()
          : this.tailcatDerpMapUrl,
      fileTransport: fileTransport ?? this.fileTransport,
      allowLegacyAlgorithms:
          allowLegacyAlgorithms ?? this.allowLegacyAlgorithms,
      moshEnabled: moshEnabled ?? this.moshEnabled,
      moshPort: moshPort != null ? moshPort() : this.moshPort,
      moshServerPath: moshServerPath != null
          ? moshServerPath()
          : this.moshServerPath,
      moshPrediction: moshPrediction ?? this.moshPrediction,
    );
  }

  /// Whether reconnecting is required to move from [other] to this.
  bool isSameAs(SshCredential? other) {
    return other != null &&
        ip == other.ip &&
        port == other.port &&
        user == other.user &&
        pwd == other.pwd &&
        listEquals(resolvedKeyIds, other.resolvedKeyIds) &&
        listEquals(resolvedIdentityFiles, other.resolvedIdentityFiles) &&
        identityAgent == other.identityAgent &&
        // Asked for when a session opens, with the handler the client was
        // made with.
        forwardAgent == other.forwardAgent &&
        proxyId == other.proxyId &&
        tailscaleAccountId == other.tailscaleAccountId &&
        proxyCommand == other.proxyCommand &&
        tailcatAddress == other.tailcatAddress &&
        tailcatDerpMapUrl == other.tailcatDerpMapUrl &&
        // Changing how the socket is obtained needs a reconnect just as much
        // as changing the address does
        listEquals(resolvedJumpIds, other.resolvedJumpIds) &&
        // The algorithms are chosen once, in the handshake that is already
        // over, so a finished session cannot be moved onto a different set.
        allowLegacyAlgorithms == other.allowLegacyAlgorithms;
  }

  @override
  bool operator ==(Object other) {
    return other is SshCredential &&
        isSameAs(other) &&
        alterUrl == other.alterUrl &&
        // Not in [isSameAs], which answers "must this reconnect": the same
        // session carries either protocol, so switching costs a new channel
        // and nothing more. It is still a change, which is what this answers.
        fileTransport == other.fileTransport &&
        // Not in [isSameAs] either: this server's own connection never uses
        // its master, only one made through it as a jump.
        controlPath == other.controlPath &&
        moshEnabled == other.moshEnabled &&
        moshPort == other.moshPort &&
        moshServerPath == other.moshServerPath &&
        moshPrediction == other.moshPrediction;
  }

  @override
  int get hashCode => Object.hashAll([
    ip,
    port,
    user,
    pwd,
    Object.hashAll(resolvedKeyIds),
    Object.hashAll(resolvedIdentityFiles),
    identityAgent,
    forwardAgent,
    controlPath,
    alterUrl,
    // [resolvedJumpIds], as [isSameAs] compares them, and not the two raw
    // fields it is derived from. Old storage and an import write [jumpId]
    // while everything since writes [jumpIds], so the same single jump server
    // has two spellings — which `==` calls equal and this used to hash
    // differently, breaking the one thing hashing has to promise. A credential
    // put into a `Set` under one spelling was then not found under the other,
    // and `SshFileRef` hashes a whole `Spi`, so a transfer's identity rests on
    // this.
    Object.hashAll(resolvedJumpIds),
    proxyId,
    tailscaleAccountId,
    proxyCommand,
    tailcatAddress,
    tailcatDerpMapUrl,
    fileTransport,
    allowLegacyAlgorithms,
    moshEnabled,
    moshPort,
    moshServerPath,
    moshPrediction,
  ]);
}
