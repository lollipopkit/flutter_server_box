import 'package:flutter/foundation.dart' show listEquals;

/// Kind discriminator stored in `credential.kind` and referenced by
/// `(node.credential_id, node.credential_kind)`.
enum CredentialKind {
  ssh,
  monitor,
  proxy,
  cloudflare;

  static CredentialKind? tryFromName(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return null;
  }
}

/// Reusable or server-owned authentication identity, without any network address.
///
/// Ownership rule:
/// - Owned (private to one server): `name == null && ownerServerId != null`.
/// - Shared (reusable across servers): `name != null && ownerServerId == null`.
sealed class Credential {
  const Credential({
    required this.id,
    this.name,
    this.ownerServerId,
  });

  final String id;
  final String? name;
  final String? ownerServerId;

  CredentialKind get kind;

  bool get isOwned => ownerServerId != null && name == null;
  bool get isShared => name != null && ownerServerId == null;

  /// Label shown in UI when [name] is null (owned credential).
  String get derivedLabel;

  String get displayName => (name != null && name!.isNotEmpty) ? name! : derivedLabel;

  Credential withOwnership({
    required String? name,
    required String? ownerServerId,
  });

  Credential withId(String id);

  Map<String, dynamic> toJson();

  static Credential fromJson(Map<String, dynamic> json) {
    final kind = CredentialKind.tryFromName(json['kind']);
    if (kind == null) {
      throw FormatException('Unknown credential kind: ${json['kind']}');
    }
    return switch (kind) {
      CredentialKind.ssh => SshCredential.fromJson(json),
      CredentialKind.monitor => MonitorCredential.fromJson(json),
      CredentialKind.proxy => ProxyCredential.fromJson(json),
      CredentialKind.cloudflare => CloudflareCredential.fromJson(json),
    };
  }
}

/// SSH authentication identity (username, password, stored keys, agent).
final class SshCredential extends Credential {
  const SshCredential({
    required super.id,
    super.name,
    super.ownerServerId,
    required this.user,
    this.pwd,
    this.keyIds = const [],
    this.identityFiles = const [],
    this.identityAgent,
    this.forwardAgent = false,
  });

  /// Sentinel value for [identityAgent] matching OpenSSH's `SSH_AUTH_SOCK`.
  static const authSock = 'SSH_AUTH_SOCK';

  final String user;
  final String? pwd;

  /// Ordered `PrivateKeyInfo.id`s tried during authentication.
  final List<String> keyIds;

  /// Ordered desktop `~/.ssh/config` `IdentityFile` paths.
  final List<String> identityFiles;

  final String? identityAgent;
  final bool forwardAgent;

  /// Key lookup reference for a stored `PrivateKeyInfo.id`.
  static String keyRefForId(String id) => 'id:$id';

  /// The references a dial on [nodeId] looks its keys up by in a preloaded
  /// key map, in the order tried: stored keys as `id:<keyId>`, else
  /// `IdentityFile`s.
  ///
  /// An `IdentityFile` with `%` tokens expands against the node using it, so
  /// its reference names that node: one path can be two files on two nodes.
  List<String> keyRefsAt(String nodeId) {
    final ids = <String>{for (final id in keyIds) if (id.isNotEmpty) id};
    if (ids.isNotEmpty) return [for (final id in ids) keyRefForId(id)];
    return [
      for (final path in <String>{
        for (final p in identityFiles) if (p.isNotEmpty) p,
      })
        identityFileRef(path, nodeId),
    ];
  }

  /// [keyRefsAt]'s reference for [path] used on [nodeId].
  ///
  /// Tokenized paths include a length-prefixed [nodeId] so colons in [nodeId]
  /// or [path] can neither collide nor parse ambiguously.
  static String identityFileRef(String path, String nodeId) =>
      path.contains('%') ? 'path@${nodeId.length}:$nodeId:$path' : 'path:$path';

  @override
  CredentialKind get kind => CredentialKind.ssh;

  @override
  String get derivedLabel => user;

  bool get isRoot => user == 'root';

  SshCredential copyWith({
    String? id,
    String? Function()? name,
    String? Function()? ownerServerId,
    String? user,
    String? Function()? pwd,
    List<String>? keyIds,
    List<String>? identityFiles,
    String? Function()? identityAgent,
    bool? forwardAgent,
  }) => SshCredential(
    id: id ?? this.id,
    name: name != null ? name() : this.name,
    ownerServerId: ownerServerId != null ? ownerServerId() : this.ownerServerId,
    user: user ?? this.user,
    pwd: pwd != null ? pwd() : this.pwd,
    keyIds: keyIds ?? this.keyIds,
    identityFiles: identityFiles ?? this.identityFiles,
    identityAgent: identityAgent != null ? identityAgent() : this.identityAgent,
    forwardAgent: forwardAgent ?? this.forwardAgent,
  );

  @override
  SshCredential withOwnership({
    required String? name,
    required String? ownerServerId,
  }) => copyWith(name: () => name, ownerServerId: () => ownerServerId);

  @override
  SshCredential withId(String id) => copyWith(id: id);

  factory SshCredential.fromJson(Map<String, dynamic> json) => SshCredential(
    id: json['id'] as String,
    name: json['name'] as String?,
    ownerServerId: json['ownerServerId'] as String?,
    user: (json['user'] as String?) ?? 'root',
    pwd: json['pwd'] as String?,
    keyIds: _stringList(json['keyIds']),
    identityFiles: _stringList(json['identityFiles']),
    identityAgent: json['identityAgent'] as String?,
    forwardAgent: (json['forwardAgent'] as bool?) ?? false,
  );

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    if (name != null) 'name': name,
    if (ownerServerId != null) 'ownerServerId': ownerServerId,
    'user': user,
    if (pwd != null) 'pwd': pwd,
    if (keyIds.isNotEmpty) 'keyIds': keyIds,
    if (identityFiles.isNotEmpty) 'identityFiles': identityFiles,
    if (identityAgent != null) 'identityAgent': identityAgent,
    if (forwardAgent) 'forwardAgent': forwardAgent,
  };

  @override
  bool operator ==(Object other) =>
      other is SshCredential &&
      other.id == id &&
      other.name == name &&
      other.ownerServerId == ownerServerId &&
      other.user == user &&
      other.pwd == pwd &&
      listEquals(other.keyIds, keyIds) &&
      listEquals(other.identityFiles, identityFiles) &&
      other.identityAgent == identityAgent &&
      other.forwardAgent == forwardAgent;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    ownerServerId,
    user,
    pwd,
    Object.hashAll(keyIds),
    Object.hashAll(identityFiles),
    identityAgent,
    forwardAgent,
  );

  @override
  String toString() => 'SshCredential($id, user=$user)';
}

/// Monitor HTTP API password credential.
final class MonitorCredential extends Credential {
  const MonitorCredential({
    required super.id,
    super.name,
    super.ownerServerId,
    this.pwd,
  });

  final String? pwd;

  @override
  CredentialKind get kind => CredentialKind.monitor;

  @override
  String get derivedLabel => 'monitor';

  MonitorCredential copyWith({
    String? id,
    String? Function()? name,
    String? Function()? ownerServerId,
    String? Function()? pwd,
  }) => MonitorCredential(
    id: id ?? this.id,
    name: name != null ? name() : this.name,
    ownerServerId: ownerServerId != null ? ownerServerId() : this.ownerServerId,
    pwd: pwd != null ? pwd() : this.pwd,
  );

  @override
  MonitorCredential withOwnership({
    required String? name,
    required String? ownerServerId,
  }) => copyWith(name: () => name, ownerServerId: () => ownerServerId);

  @override
  MonitorCredential withId(String id) => copyWith(id: id);

  factory MonitorCredential.fromJson(Map<String, dynamic> json) =>
      MonitorCredential(
        id: json['id'] as String,
        name: json['name'] as String?,
        ownerServerId: json['ownerServerId'] as String?,
        pwd: json['pwd'] as String?,
      );

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    if (name != null) 'name': name,
    if (ownerServerId != null) 'ownerServerId': ownerServerId,
    if (pwd != null) 'pwd': pwd,
  };

  @override
  bool operator ==(Object other) =>
      other is MonitorCredential &&
      other.id == id &&
      other.name == name &&
      other.ownerServerId == ownerServerId &&
      other.pwd == pwd;

  @override
  int get hashCode => Object.hash(id, name, ownerServerId, pwd);

  @override
  String toString() => 'MonitorCredential($id)';
}

/// SOCKS5 / HTTP CONNECT proxy authentication credential.
final class ProxyCredential extends Credential {
  const ProxyCredential({
    required super.id,
    super.name,
    super.ownerServerId,
    this.user,
    this.pwd,
  });

  final String? user;
  final String? pwd;

  @override
  CredentialKind get kind => CredentialKind.proxy;

  @override
  String get derivedLabel => (user != null && user!.isNotEmpty) ? user! : 'proxy';

  bool get hasAuth =>
      (user != null && user!.isNotEmpty) || (pwd != null && pwd!.isNotEmpty);

  ProxyCredential copyWith({
    String? id,
    String? Function()? name,
    String? Function()? ownerServerId,
    String? Function()? user,
    String? Function()? pwd,
  }) => ProxyCredential(
    id: id ?? this.id,
    name: name != null ? name() : this.name,
    ownerServerId: ownerServerId != null ? ownerServerId() : this.ownerServerId,
    user: user != null ? user() : this.user,
    pwd: pwd != null ? pwd() : this.pwd,
  );

  @override
  ProxyCredential withOwnership({
    required String? name,
    required String? ownerServerId,
  }) => copyWith(name: () => name, ownerServerId: () => ownerServerId);

  @override
  ProxyCredential withId(String id) => copyWith(id: id);

  factory ProxyCredential.fromJson(Map<String, dynamic> json) =>
      ProxyCredential(
        id: json['id'] as String,
        name: json['name'] as String?,
        ownerServerId: json['ownerServerId'] as String?,
        user: json['user'] as String?,
        pwd: json['pwd'] as String?,
      );

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    if (name != null) 'name': name,
    if (ownerServerId != null) 'ownerServerId': ownerServerId,
    if (user != null) 'user': user,
    if (pwd != null) 'pwd': pwd,
  };

  @override
  bool operator ==(Object other) =>
      other is ProxyCredential &&
      other.id == id &&
      other.name == name &&
      other.ownerServerId == ownerServerId &&
      other.user == user &&
      other.pwd == pwd;

  @override
  int get hashCode => Object.hash(id, name, ownerServerId, user, pwd);

  @override
  String toString() => 'ProxyCredential($id)';
}

/// Cloudflare Access service token: `CF-Access-Client-Id` and
/// `CF-Access-Client-Secret`.
final class CloudflareCredential extends Credential {
  const CloudflareCredential({
    required super.id,
    super.name,
    super.ownerServerId,
    required this.clientId,
    required this.clientSecret,
  });

  final String clientId;
  final String clientSecret;

  @override
  CredentialKind get kind => CredentialKind.cloudflare;

  @override
  String get derivedLabel => clientId;

  CloudflareCredential copyWith({
    String? id,
    String? Function()? name,
    String? Function()? ownerServerId,
    String? clientId,
    String? clientSecret,
  }) => CloudflareCredential(
    id: id ?? this.id,
    name: name != null ? name() : this.name,
    ownerServerId: ownerServerId != null ? ownerServerId() : this.ownerServerId,
    clientId: clientId ?? this.clientId,
    clientSecret: clientSecret ?? this.clientSecret,
  );

  @override
  CloudflareCredential withOwnership({
    required String? name,
    required String? ownerServerId,
  }) => copyWith(name: () => name, ownerServerId: () => ownerServerId);

  @override
  CloudflareCredential withId(String id) => copyWith(id: id);

  factory CloudflareCredential.fromJson(Map<String, dynamic> json) =>
      CloudflareCredential(
        id: json['id'] as String,
        name: json['name'] as String?,
        ownerServerId: json['ownerServerId'] as String?,
        clientId: json['clientId'] as String,
        clientSecret: json['clientSecret'] as String,
      );

  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    if (name != null) 'name': name,
    if (ownerServerId != null) 'ownerServerId': ownerServerId,
    'clientId': clientId,
    'clientSecret': clientSecret,
  };

  @override
  bool operator ==(Object other) =>
      other is CloudflareCredential &&
      other.id == id &&
      other.name == name &&
      other.ownerServerId == ownerServerId &&
      other.clientId == clientId &&
      other.clientSecret == clientSecret;

  @override
  int get hashCode =>
      Object.hash(id, name, ownerServerId, clientId, clientSecret);

  @override
  String toString() => 'CloudflareCredential($id)';
}

List<String> _stringList(Object? raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final item in raw) {
    if (item is String && item.isNotEmpty && !out.contains(item)) {
      out.add(item);
    }
  }
  return List.unmodifiable(out);
}
