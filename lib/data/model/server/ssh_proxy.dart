import 'dart:io';

import 'package:json_annotation/json_annotation.dart';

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

  static final _invalidHostnameChars = RegExp(
    r'[\r\n\t\x00-\x1F\x7F /?#@:\[\]]',
  );

  /// Strips one pair of surrounding IPv6 brackets when present.
  static String stripBrackets(String host) {
    final trimmed = host.trim();
    if (trimmed.startsWith('[') &&
        trimmed.endsWith(']') &&
        trimmed.length > 2) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  static final _validZoneId = RegExp(r'^[a-zA-Z0-9._-]+$');

  /// Whether [raw] is a valid IPv4, IPv6 (with optional `%zone`), or hostname
  /// (rejecting whitespace, control chars, URI delimiters, and stray colons).
  static bool isValidHost(String raw) {
    final host = stripBrackets(raw);
    if (host.isEmpty) return false;
    final zoneIdx = host.indexOf('%');
    if (zoneIdx != -1) {
      final addrPart = host.substring(0, zoneIdx);
      final zonePart = host.substring(zoneIdx + 1);
      if (zonePart.isEmpty || !_validZoneId.hasMatch(zonePart)) return false;
      final addr = InternetAddress.tryParse(addrPart);
      return addr != null && addr.type == InternetAddressType.IPv6;
    }
    if (InternetAddress.tryParse(host) != null) return true;
    return !_invalidHostnameChars.hasMatch(host);
  }

  /// Parses `socks5://[user[:pass]@]host[:port]` or `http://...` into fields.
  ///
  /// Returns null if [raw] is not a supported proxy URI.
  static ({
    SshProxyType type,
    String host,
    int port,
    String? user,
    String? pwd,
  })?
  tryParseUri(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.contains('://')) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    final type = switch (uri.scheme.toLowerCase()) {
      'socks5' || 'socks5h' => SshProxyType.socks5,
      'http' => SshProxyType.http,
      _ => null,
    };
    if (type == null) return null;
    final port = uri.hasPort ? uri.port : type.defaultPort;
    if (port < 1 || port > 65535) return null;
    String? user;
    String? pwd;
    if (uri.userInfo.isNotEmpty) {
      try {
        final colon = uri.userInfo.indexOf(':');
        if (colon == -1) {
          user = Uri.decodeComponent(uri.userInfo);
        } else {
          user = Uri.decodeComponent(uri.userInfo.substring(0, colon));
          pwd = Uri.decodeComponent(uri.userInfo.substring(colon + 1));
        }
      } on ArgumentError {
        return null;
      }
      if (user.isEmpty) user = null;
      if (pwd != null && pwd.isEmpty) pwd = null;
    }
    final host = stripBrackets(uri.host);
    if (!isValidHost(host)) return null;
    return (type: type, host: host, port: port, user: user, pwd: pwd);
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
