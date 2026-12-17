import 'dart:convert';
import 'dart:io';

import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';

/// Special route/hop kind inferred from a Simple-mode host or URL input.
enum SimpleHostHintKind { tailscale, cloudflare, tailcat }

/// Inline route hint surfaced in Simple mode when the typed address belongs to
/// a transport hop configured in Advanced mode (Tailscale, Cloudflare Access,
/// or Tailcat).
final class SimpleHostHint {
  const SimpleHostHint({
    required this.kind,
    required this.key,
    required this.host,
    this.extractedHost,
    this.tailcatAddress,
    this.authDomain,
    this.isCommand = false,
    this.isSyntax = false,
  });

  final SimpleHostHintKind kind;

  /// Stable, non-secret identity key used to dismiss this specific hint
  /// without hiding future hints when the user edits the address or verifies
  /// via probing.
  final String key;

  /// Normalized display/target host (or [TailcatNode.displayHost] for Tailcat,
  /// never the raw secret `tc...` capability token).
  final String host;

  /// Hostname extracted from a pasted `cloudflared` command, or `null` when
  /// the command only contained placeholders such as `%h`.
  final String? extractedHost;

  /// Validated `tc...` capability token when [kind] is [SimpleHostHintKind.tailcat].
  final String? tailcatAddress;

  /// Verified Cloudflare Access auth domain from an opt-in discovery probe.
  final String? authDomain;

  /// Whether this hint came from a pasted `cloudflared` command.
  final bool isCommand;

  /// Whether this hint came from a Cloudflare Tunnel domain suffix.
  final bool isSyntax;

  /// Hostname that can be probed via Cloudflare Access discovery from inside
  /// this hint callout, or `null` when already verified or not probeable.
  String? get probeHost {
    if (kind != SimpleHostHintKind.cloudflare || authDomain != null) {
      return null;
    }
    final target = isCommand ? extractedHost : host;
    if (target == null || !_isPublicDomainHost(target)) return null;
    return target;
  }

  @override
  bool operator ==(Object other) =>
      other is SimpleHostHint &&
      other.kind == kind &&
      other.key == key &&
      other.host == host &&
      other.extractedHost == extractedHost &&
      other.tailcatAddress == tailcatAddress &&
      other.authDomain == authDomain &&
      other.isCommand == isCommand &&
      other.isSyntax == isSyntax;

  @override
  int get hashCode => Object.hash(
    kind,
    key,
    host,
    extractedHost,
    tailcatAddress,
    authDomain,
    isCommand,
    isSyntax,
  );
}

final _whitespaceRe = RegExp(r'\s');
final _bareHostForbiddenRe = RegExp(r'[:/?#@]');
final _dnsHostnameRe = RegExp(
  r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
);
final _publicTldRe = RegExp(r'^(?:[a-z]{2,}|xn--[a-z0-9-]{2,})$');

const _cfTunnelSuffixes = [
  '.cfargotunnel.com',
  '.trycloudflare.com',
  '.cloudflareaccess.com',
];

const _localDomainSuffixes = [
  '.localhost',
  '.local',
  '.lan',
  '.home.arpa',
  '.internal',
  '.localdomain',
];

/// Parses a pasted `cloudflared` access command and extracts any concrete
/// `--hostname` target (resolving `%h` from an outer `ssh` destination when
/// unambiguous, and ignoring `--url` listener/origin flags).
///
/// Returns `null` when [raw] does not look like a `cloudflared` access command.
({String? host})? parseCloudflaredCommand(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || !_whitespaceRe.hasMatch(trimmed)) return null;

  final topTokens = _splitCommandTokens(trimmed);
  if (topTokens.isEmpty) return null;

  final direct = _parseCloudflaredTokens(topTokens);
  if (direct != null) return direct;

  // Handle nested quoted commands such as:
  // `ProxyCommand="cloudflared access ssh --hostname ssh.example.com"` or
  // `ssh -o ProxyCommand="cloudflared access ssh --hostname %h" admin@ssh.example.com`
  for (final token in topTokens) {
    final lower = token.toLowerCase();
    final inner = lower.startsWith('proxycommand=')
        ? token.substring('proxycommand='.length)
        : token;
    if (!_whitespaceRe.hasMatch(inner)) continue;
    final nested = _parseCloudflaredTokens(_splitCommandTokens(inner));
    if (nested == null) continue;
    if (nested.host != null) return nested;
    return (host: _resolveOuterSshDestination(topTokens));
  }
  return null;
}

const _sshArgOptions = {
  'b', 'B', 'c', 'D', 'E', 'e', 'F', 'I', 'i', 'J', 'L', 'l',
  'm', 'O', 'o', 'p', 'P', 'Q', 'R', 'S', 'W', 'w',
};

/// Extracts an unambiguous public hostname from an outer `ssh ... [user@]host`
/// invocation when a nested `ProxyCommand` uses `%h`.
String? _resolveOuterSshDestination(List<String> tokens) {
  if (tokens.length < 2) return null;
  final cmd = _commandBasename(tokens.first).toLowerCase();
  if (cmd != 'ssh' && cmd != 'ssh.exe') return null;

  String? dest;
  for (var i = 1; i < tokens.length; i++) {
    final token = tokens[i];
    if (token == '--') {
      if (i + 1 < tokens.length) dest = tokens[i + 1];
      break;
    }
    if (token.startsWith('-') && token.length >= 2) {
      final opt = token[1];
      if (_sshArgOptions.contains(opt) && token.length == 2) {
        i++;
      }
      continue;
    }
    dest = token;
    break;
  }
  if (dest == null || dest.isEmpty) return null;
  if (dest.toLowerCase().startsWith('ssh://')) {
    final uri = Uri.tryParse(dest);
    if (uri == null || uri.host.isEmpty) return null;
    return _extractConcreteHost(uri.host);
  }
  final atIdx = dest.lastIndexOf('@');
  final rawHost = atIdx >= 0 ? dest.substring(atIdx + 1) : dest;
  return _extractConcreteHost(rawHost);
}

({String? host})? _parseCloudflaredTokens(List<String> tokens) {
  if (tokens.length < 2) return null;

  var cfIdx = -1;
  for (var i = 0; i < tokens.length; i++) {
    final base = _commandBasename(tokens[i]).toLowerCase();
    if (base == 'cloudflared' || base == 'cloudflared.exe') {
      cfIdx = i;
      break;
    }
  }
  if (cfIdx < 0 || cfIdx + 1 >= tokens.length) return null;

  var sawAccessOrHostnameFlag = false;
  String? hostnameHost;
  for (var i = cfIdx + 1; i < tokens.length; i++) {
    final token = tokens[i];
    final lower = token.toLowerCase();
    if (lower == 'access') {
      sawAccessOrHostnameFlag = true;
      continue;
    }
    String? rawValue;
    if (lower == '--hostname' || lower == '-hostname') {
      sawAccessOrHostnameFlag = true;
      if (i + 1 < tokens.length) {
        rawValue = tokens[++i];
      }
    } else if (lower.startsWith('--hostname=')) {
      sawAccessOrHostnameFlag = true;
      rawValue = token.substring('--hostname='.length);
    } else if (lower.startsWith('-hostname=')) {
      sawAccessOrHostnameFlag = true;
      rawValue = token.substring('-hostname='.length);
    }
    if (rawValue == null) continue;
    final clean = _extractConcreteHost(rawValue);
    if (clean != null) {
      hostnameHost ??= clean;
    }
  }
  if (!sawAccessOrHostnameFlag) return null;
  return (host: hostnameHost);
}

/// Whether [raw] matches a known Cloudflare Tunnel / Access hostname suffix
/// (`*.cfargotunnel.com`, `*.trycloudflare.com`, `*.cloudflareaccess.com`).
bool isCloudflareTunnelSyntaxHost(String raw) {
  final norm = normalizeCloudflareProbeHost(raw);
  if (norm == null || !_dnsHostnameRe.hasMatch(norm)) return false;
  return _cfTunnelSuffixes.any(
    (suffix) => norm.endsWith(suffix) && norm.length > suffix.length,
  );
}

/// Normalizes a bare hostname or `https://` URL for Cloudflare probing.
///
/// Rejects inputs with whitespace, non-HTTPS schemes, userInfo, explicit ports,
/// non-root paths, queries, fragments, or bare `host:port` / `host/path` syntax
/// so ports or invalid suffixes are never silently dropped.
String? normalizeCloudflareProbeHost(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || _whitespaceRe.hasMatch(trimmed)) return null;

  final String host;
  final schemeIdx = trimmed.indexOf('://');
  if (schemeIdx >= 0) {
    final scheme = trimmed.substring(0, schemeIdx).toLowerCase();
    if (scheme != 'https') return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return null;
    }
    host = CloudflareNode.normalizeHostname(uri.host);
  } else {
    if (_bareHostForbiddenRe.hasMatch(trimmed)) return null;
    host = CloudflareNode.normalizeHostname(trimmed);
  }
  if (host.isEmpty || !ProxyNode.isValidHost(host)) return null;
  return host;
}

/// Parses a Monitor HTTP/HTTPS URL candidate, assuming `https://` when no
/// scheme is present yet so half-typed Tailscale addresses still get detected.
Uri? parseMonitorCandidateUri(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || _whitespaceRe.hasMatch(trimmed)) return null;

  final String candidate;
  if (trimmed.contains('://')) {
    candidate = trimmed;
  } else if (InternetAddress.tryParse(trimmed)?.type ==
      InternetAddressType.IPv6) {
    candidate = 'https://[$trimmed]';
  } else {
    candidate = 'https://$trimmed';
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;
  return uri;
}

/// Detects whether Simple-mode SSH host input [raw] indicates a Tailcat,
/// Cloudflare Access, or Tailscale hop.
///
/// Performs zero network I/O. Verified Cloudflare results are supplied via
/// [verifiedCloudflare] only after an explicit user-triggered probe.
SimpleHostHint? detectSshHostHint(
  String raw, {
  ({String host, String authDomain})? verifiedCloudflare,
  bool tailcatAvailable = true,
  bool Function(String address)? verifyTailcatAddress,
}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  if (tailcatAvailable) {
    final tc = TailcatAddress.extractFromQr(trimmed);
    if (tc != null && (verifyTailcatAddress?.call(tc) ?? true)) {
      return SimpleHostHint(
        kind: SimpleHostHintKind.tailcat,
        key: 'tailcat:${_fnv1a64Hex(tc)}',
        host: TailcatNode.displayHost,
        tailcatAddress: tc,
      );
    }
  }

  final cmd = parseCloudflaredCommand(trimmed);
  if (cmd != null) {
    final extracted = cmd.host;
    final authDomain =
        extracted != null &&
            verifiedCloudflare != null &&
            verifiedCloudflare.host == extracted
        ? verifiedCloudflare.authDomain
        : null;
    return SimpleHostHint(
      kind: SimpleHostHintKind.cloudflare,
      key: authDomain != null
          ? 'cloudflare:cmd:$extracted:$authDomain'
          : 'cloudflare:cmd:${extracted ?? ''}',
      host: extracted ?? '',
      extractedHost: extracted,
      authDomain: authDomain,
      isCommand: true,
    );
  }

  if (isCloudflareTunnelSyntaxHost(trimmed)) {
    final norm = normalizeCloudflareProbeHost(trimmed)!;
    final authDomain =
        verifiedCloudflare != null && verifiedCloudflare.host == norm
        ? verifiedCloudflare.authDomain
        : null;
    return SimpleHostHint(
      kind: SimpleHostHintKind.cloudflare,
      key: authDomain != null
          ? 'cloudflare:syntax:$norm:$authDomain'
          : 'cloudflare:syntax:$norm',
      host: norm,
      authDomain: authDomain,
      isSyntax: true,
    );
  }

  if (!_whitespaceRe.hasMatch(trimmed) && ProxyNode.isValidHost(trimmed)) {
    final norm = _normalizeTailnetDisplay(trimmed);
    if (_isValidTailnetTarget(norm)) {
      return SimpleHostHint(
        kind: SimpleHostHintKind.tailscale,
        key: 'tailscale:$norm',
        host: norm,
      );
    }
  }

  if (verifiedCloudflare != null) {
    final norm = normalizeCloudflareProbeHost(trimmed);
    if (norm != null && norm == verifiedCloudflare.host) {
      return SimpleHostHint(
        kind: SimpleHostHintKind.cloudflare,
        key: 'cloudflare:verified:$norm:${verifiedCloudflare.authDomain}',
        host: norm,
        authDomain: verifiedCloudflare.authDomain,
      );
    }
  }

  return null;
}

/// Detects whether Simple-mode Monitor URL input [raw] points at a Tailnet
/// host (`100.64.0.0/10`, `fd7a:115c:a1e0::/48`, or `*.ts.net`).
SimpleHostHint? detectMonitorUrlHint(String raw) {
  final uri = parseMonitorCandidateUri(raw);
  if (uri == null) return null;
  final norm = _normalizeTailnetDisplay(uri.host);
  if (!_isValidTailnetTarget(norm)) return null;
  return SimpleHostHint(
    kind: SimpleHostHintKind.tailscale,
    key: 'monitor:tailscale:$norm',
    host: norm,
  );
}

/// Whether [raw] normalizes to a public multi-label domain eligible for
/// opt-in Cloudflare Access probing, assuming [detectSshHostHint] already
/// returned `null`.
bool isPublicCloudflareProbeHost(String raw) {
  final norm = normalizeCloudflareProbeHost(raw);
  if (norm == null) return false;
  return _isPublicDomainHost(norm);
}

/// Whether Simple-mode SSH host input [raw] is a custom public domain eligible
/// for the opt-in Cloudflare Access `Probe` button.
bool isCloudflareProbeCandidate(
  String raw, {
  ({String host, String authDomain})? verifiedCloudflare,
  bool tailcatAvailable = true,
  bool Function(String address)? verifyTailcatAddress,
}) {
  if (detectSshHostHint(
        raw,
        verifiedCloudflare: verifiedCloudflare,
        tailcatAvailable: tailcatAvailable,
        verifyTailcatAddress: verifyTailcatAddress,
      ) !=
      null) {
    return false;
  }
  return isPublicCloudflareProbeHost(raw);
}

bool _isValidTailnetTarget(String norm) {
  if (norm.isEmpty || norm == 'ts.net') return false;
  if (!isTailnetHost(norm)) return false;
  // IPv4/IPv6 literals (with optional IPv6 zone id) pass InternetAddress.
  if (InternetAddress.tryParse(norm.split('%').first) != null) return true;
  // Domain targets (*.ts.net) must be syntactically valid DNS hostnames.
  return _dnsHostnameRe.hasMatch(norm);
}

bool _isPublicDomainHost(String host) {
  if (host.isEmpty || host.length > 253) return false;
  if (host == 'localhost' ||
      _localDomainSuffixes.any((s) => host.endsWith(s))) {
    return false;
  }
  if (InternetAddress.tryParse(host) != null) return false;
  if (!_dnsHostnameRe.hasMatch(host)) return false;
  final tld = host.substring(host.lastIndexOf('.') + 1);
  return _publicTldRe.hasMatch(tld);
}

String _normalizeTailnetDisplay(String raw) {
  var host = ProxyNode.stripBrackets(raw).toLowerCase();
  while (host.endsWith('.')) {
    host = host.substring(0, host.length - 1);
  }
  return host;
}

String? _extractConcreteHost(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed.startsWith('-') ||
      trimmed.contains('%') ||
      trimmed.startsWith(r'$')) {
    return null;
  }
  final norm = CloudflareNode.normalizeHostname(trimmed);
  if (norm.isEmpty ||
      _whitespaceRe.hasMatch(norm) ||
      !_isPublicDomainHost(norm)) {
    return null;
  }
  return norm;
}

String _commandBasename(String token) {
  final sep = token.lastIndexOf(RegExp(r'[/\\]'));
  return sep < 0 ? token : token.substring(sep + 1);
}

/// Non-secret deterministic 64-bit FNV-1a hex fingerprint for keying hints
/// whose underlying value is a secret capability token (such as Tailcat).
String _fnv1a64Hex(String value) {
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = BigInt.parse('ffffffffffffffff', radix: 16);
  for (final byte in utf8.encode(value)) {
    hash ^= BigInt.from(byte);
    hash = (hash * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

List<String> _splitCommandTokens(String raw) {
  final tokens = <String>[];
  final buf = StringBuffer();
  String? quote;

  void flush() {
    if (buf.isNotEmpty) {
      tokens.add(buf.toString());
      buf.clear();
    }
  }

  for (var i = 0; i < raw.length; i++) {
    final ch = raw[i];
    if (ch == r'\' && quote != "'" && i + 1 < raw.length) {
      final next = raw[i + 1];
      final escapable = quote == '"'
          ? (next == '"' || next == r'\')
          : (next == '"' || next == "'" || _whitespaceRe.hasMatch(next));
      if (escapable) {
        buf.write(next);
        i++;
        continue;
      }
    }
    if (quote != null) {
      if (ch == quote) {
        quote = null;
      } else {
        buf.write(ch);
      }
      continue;
    }
    if (ch == '"' || ch == "'") {
      quote = ch;
      continue;
    }
    if (_whitespaceRe.hasMatch(ch)) {
      flush();
    } else {
      buf.write(ch);
    }
  }
  flush();
  return tokens;
}
