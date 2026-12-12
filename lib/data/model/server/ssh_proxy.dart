import 'package:json_annotation/json_annotation.dart';
import 'package:server_box/data/model/route/node.dart' show ProxyNode;

part 'ssh_proxy.g.dart';

/// Supported network proxy protocols for dialing SSH connections.
enum SshProxyType {
  socks5,
  http;

  int get defaultPort => switch (this) {
    socks5 => 1080,
    http => 8080,
  };

  String get scheme => switch (this) {
    socks5 => 'socks5',
    http => 'http',
  };

  String get label => switch (this) {
    socks5 => 'SOCKS5',
    http => 'HTTP',
  };

  static SshProxyType fromName(Object? raw) => values.firstWhere(
    (e) => e.name == raw,
    orElse: () => socks5,
  );
}

/// A reusable SOCKS5 or HTTP CONNECT proxy referenced by servers via `proxyId`.
@JsonSerializable()
class SshProxy {
  /// Generated opaque primary key; never the user-editable [name].
  final String id;

  /// Unique display name shown in pickers and lists.
  final String name;

  @JsonKey(
    defaultValue: SshProxyType.socks5,
    unknownEnumValue: SshProxyType.socks5,
  )
  final SshProxyType type;

  /// Proxy hostname or IP address (IPv4 or IPv6, without brackets).
  final String host;

  /// Proxy TCP port (1..65535).
  final int port;

  /// Optional username for proxy authentication.
  final String? user;

  /// Optional password for proxy authentication.
  final String? pwd;

  const SshProxy({
    required this.id,
    required this.name,
    this.type = SshProxyType.socks5,
    required this.host,
    required this.port,
    this.user,
    this.pwd,
  });

  factory SshProxy.fromJson(Map<String, dynamic> json) =>
      _$SshProxyFromJson(json);

  Map<String, dynamic> toJson() => _$SshProxyToJson(this);

  bool get isComplete =>
      name.trim().isNotEmpty &&
      host.trim().isNotEmpty &&
      port >= 1 &&
      port <= 65535;

  bool get hasAuth =>
      (user != null && user!.isNotEmpty) || (pwd != null && pwd!.isNotEmpty);

  /// Whether [user] and [pwd] are valid for SOCKS5 RFC 1929 authentication.
  static bool isValidSocks5Auth(String? user, String? pwd) =>
      ProxyNode.isValidSocks5Auth(user, pwd);

  /// `host:port`, bracketing raw IPv6 literals.
  String get endpoint {
    final trimmed = host.trim();
    final needsBrackets =
        trimmed.contains(':') && !trimmed.startsWith('[');
    return needsBrackets ? '[$trimmed]:$port' : '$trimmed:$port';
  }

  /// Safe summary without credentials, suitable for subtitles and logs.
  String get label => '${type.scheme}://$endpoint';

  /// Whether [other] dials the same proxy endpoint with the same credentials.
  bool sameTargetAs(SshProxy other) =>
      type == other.type &&
      host.trim() == other.host.trim() &&
      port == other.port &&
      (user ?? '') == (other.user ?? '') &&
      (pwd ?? '') == (other.pwd ?? '');

  /// Strips one pair of surrounding IPv6 brackets when present.
  static String stripBrackets(String host) => ProxyNode.stripBrackets(host);

  /// Whether [raw] is a valid IPv4, IPv6 (with optional `%zone`), or hostname.
  static bool isValidHost(String raw) => ProxyNode.isValidHost(raw);

  /// Parses `socks5://[user[:pass]@]host[:port]` or `http://...` into fields.
  static ({
    SshProxyType type,
    String host,
    int port,
    String? user,
    String? pwd,
  })?
  tryParseUri(String raw) {
    final parsed = ProxyNode.tryParseUri(raw);
    if (parsed == null) return null;
    return (
      type: parsed.type.toLegacy(),
      host: parsed.host,
      port: parsed.port,
      user: parsed.user,
      pwd: parsed.pwd,
    );
  }

  SshProxy copyWith({
    String? id,
    String? name,
    SshProxyType? type,
    String? host,
    int? port,
    String? Function()? user,
    String? Function()? pwd,
  }) => SshProxy(
    id: id ?? this.id,
    name: name ?? this.name,
    type: type ?? this.type,
    host: host ?? this.host,
    port: port ?? this.port,
    user: user != null ? user() : this.user,
    pwd: pwd != null ? pwd() : this.pwd,
  );

  @override
  bool operator ==(Object other) =>
      other is SshProxy &&
      id == other.id &&
      name == other.name &&
      type == other.type &&
      host == other.host &&
      port == other.port &&
      user == other.user &&
      pwd == other.pwd;

  @override
  int get hashCode => Object.hash(id, name, type, host, port, user, pwd);

  @override
  String toString() => 'SshProxy($name, $label)';
}
