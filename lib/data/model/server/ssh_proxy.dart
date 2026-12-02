import 'dart:convert';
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

  /// Whether [user] and [pwd] are valid for SOCKS5 RFC 1929 authentication:
  /// both absent is allowed; when either is supplied, both must be 1..255 UTF-8
  /// bytes.
  static bool isValidSocks5Auth(String? user, String? pwd) {
    final hasUser = user != null && user.isNotEmpty;
    final hasPwd = pwd != null && pwd.isNotEmpty;
    if (!hasUser && !hasPwd) return true;
    if (!hasUser || !hasPwd) return false;
    final uLen = utf8.encode(user).length;
    final pLen = utf8.encode(pwd).length;
    return uLen >= 1 && uLen <= 255 && pLen >= 1 && pLen <= 255;
  }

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

  static final _digitsOnly = RegExp(r'^\d+$');

  /// Extracts the raw bracketed IPv6 literal (preserving original zone case)
  /// and explicit `:port` from the raw URI authority starting at
  /// [authorityStart], before `Uri.tryParse` normalizes host case or scheme
  /// default ports (such as `:80` for `http://` or `:0`).
  static ({String? bracketedHost, bool present, int? port}) _extractAuthority(
    String raw,
    int authorityStart,
  ) {
    var authorityEnd = raw.length;
    for (var i = authorityStart; i < raw.length; i++) {
      final ch = raw.codeUnitAt(i);
      if (ch == 0x2F /* / */ ||
          ch == 0x5C /* \ */ ||
          ch == 0x3F /* ? */ ||
          ch == 0x23 /* # */) {
        authorityEnd = i;
        break;
      }
    }
    final authority = raw.substring(authorityStart, authorityEnd);
    final atIdx = authority.lastIndexOf('@');
    final hostPort = atIdx == -1 ? authority : authority.substring(atIdx + 1);
    String? bracketedHost;
    final String portStr;
    if (hostPort.startsWith('[')) {
      final closeBracket = hostPort.indexOf(']');
      if (closeBracket == -1) {
        return (bracketedHost: null, present: true, port: null);
      }
      bracketedHost = hostPort.substring(1, closeBracket);
      final rest = hostPort.substring(closeBracket + 1);
      if (rest.isEmpty) {
        return (bracketedHost: bracketedHost, present: false, port: null);
      }
      if (!rest.startsWith(':')) {
        return (bracketedHost: bracketedHost, present: true, port: null);
      }
      portStr = rest.substring(1);
    } else {
      final colon = hostPort.indexOf(':');
      if (colon == -1) {
        return (bracketedHost: null, present: false, port: null);
      }
      portStr = hostPort.substring(colon + 1);
    }
    if (!_digitsOnly.hasMatch(portStr)) {
      return (bracketedHost: bracketedHost, present: true, port: null);
    }
    return (
      bracketedHost: bracketedHost,
      present: true,
      port: int.tryParse(portStr),
    );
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
    final schemeEnd = trimmed.indexOf('://');
    if (schemeEnd <= 0) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    final type = switch (uri.scheme.toLowerCase()) {
      'socks5' || 'socks5h' => SshProxyType.socks5,
      'http' => SshProxyType.http,
      _ => null,
    };
    if (type == null) return null;
    final authority = _extractAuthority(trimmed, schemeEnd + 3);
    final int port;
    if (authority.present) {
      final parsed = authority.port;
      if (parsed == null) return null;
      port = parsed;
    } else {
      port = type.defaultPort;
    }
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
      } on FormatException {
        return null;
      }
      if (user.isEmpty) user = null;
      if (pwd != null && pwd.isEmpty) pwd = null;
    }
    var host = stripBrackets(uri.host);
    // RFC 6874 encodes the IPv6 zone separator `%` as `%25` inside URIs.
    // Read the zone from the original bracketed authority so literal and
    // percent-encoded zone characters retain their original case.
    if (authority.bracketedHost case final rawBracketed?) {
      final encodedZone = rawBracketed.indexOf('%25');
      if (encodedZone != -1 &&
          rawBracketed.substring(0, encodedZone).contains(':')) {
        final rawZone = rawBracketed.substring(encodedZone + 3);
        final String decodedZone;
        try {
          decodedZone = Uri.decodeComponent(rawZone);
        } on ArgumentError {
          return null;
        } on FormatException {
          return null;
        }
        // Validate untrimmed decodedZone before stripBrackets/isValidHost so
        // percent-encoded trailing whitespace or CRLF cannot be trimmed away.
        if (decodedZone.isEmpty || !_validZoneId.hasMatch(decodedZone)) {
          return null;
        }
        final normalizedZoneIdx = host.indexOf('%25');
        final addrPart = normalizedZoneIdx != -1
            ? host.substring(0, normalizedZoneIdx)
            : rawBracketed.substring(0, encodedZone).toLowerCase();
        host = '$addrPart%$decodedZone';
      }
    }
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
