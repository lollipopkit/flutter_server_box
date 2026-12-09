import 'dart:convert';
import 'dart:io';

/// Pure-Dart helpers for validating Tailcat addresses and relay map URLs
/// without logging or echoing secret address material.
abstract final class TailcatAddress {
  static final _base64UrlChars = RegExp(r'^[A-Za-z0-9_-]+$');

  /// Minimum plausible length for a `tc`-prefixed CBOR-encoded Tailcat address.
  static const _minLength = 16;

  /// Returns whether [raw] has the syntactic shape of a `tc...` Tailcat
  /// address (`"tc"` followed by unpadded Base64URL bytes).
  ///
  /// Full cryptographic/CBOR verification is performed locally by the native
  /// `tailcat.ParseAddr` bridge when dialing.
  static bool isPlausible(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < _minLength || !trimmed.startsWith('tc')) {
      return false;
    }
    final payload = trimmed.substring(2);
    if (!_base64UrlChars.hasMatch(payload)) return false;
    try {
      final decoded = base64Url.decode(base64Url.normalize(payload));
      return decoded.isNotEmpty;
    } on FormatException {
      return false;
    }
  }

  /// Extracts a `tc...` address from text scanned out of a QR code
  /// (such as `tailcat serve --qr`, either a bare `tc...` token or a
  /// `tailcat://tc...` URI). Returns `null` if [raw] is not a plausible address.
  static String? extractFromQr(String raw) {
    var candidate = raw.trim();
    if (candidate.isEmpty) return null;
    const scheme = 'tailcat://';
    if (candidate.length >= scheme.length &&
        candidate.substring(0, scheme.length).toLowerCase() == scheme) {
      candidate = candidate.substring(scheme.length).trim();
      while (candidate.endsWith('/')) {
        candidate = candidate.substring(0, candidate.length - 1);
      }
    }
    return isPlausible(candidate) ? candidate : null;
  }

  /// Returns whether an optional custom DERP relay map URL is valid.
  ///
  /// Matches the Go bridge policy: `https://` is allowed for any host without
  /// embedded credentials, while `http://` is restricted to loopback or
  /// private/link-local hosts.
  static bool isValidDerpMapUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    final schemeSep = trimmed.indexOf('://');
    if (schemeSep < 0) return false;
    final rest = trimmed.substring(schemeSep + 3);
    final endIdx = rest.indexOf(RegExp(r'[/?#]'));
    final rawAuthority = endIdx < 0 ? rest : rest.substring(0, endIdx);
    if (rawAuthority.contains('@')) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    return switch (uri.scheme.toLowerCase()) {
      'https' => true,
      'http' => _isLocalOrPrivateHost(uri.host),
      _ => false,
    };
  }

  static bool _isLocalOrPrivateHost(String rawHost) {
    var host = rawHost.trim().toLowerCase();
    if (host.isEmpty) return false;
    if (host == 'localhost' || host.endsWith('.localhost')) return true;
    final zoneIdx = host.indexOf('%');
    if (zoneIdx >= 0) host = host.substring(0, zoneIdx);
    final addr = InternetAddress.tryParse(host);
    if (addr == null) return false;
    final raw = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4) {
      return _isLocalOrPrivateIPv4(raw);
    }
    if (addr.isLoopback) return true;
    // Unmap IPv4-mapped IPv6 (::ffff:a.b.c.d) to match Go netip.Addr.Unmap().
    if (raw.length == 16 &&
        raw.take(10).every((b) => b == 0) &&
        raw[10] == 0xff &&
        raw[11] == 0xff) {
      return _isLocalOrPrivateIPv4(raw.sublist(12));
    }
    // Unique local IPv6 (fc00::/7) or link-local unicast (fe80::/10).
    return (raw[0] & 0xfe) == 0xfc ||
        (raw[0] == 0xfe && (raw[1] & 0xc0) == 0x80);
  }

  static bool _isLocalOrPrivateIPv4(List<int> b) {
    if (b.length != 4) return false;
    return b[0] == 127 ||
        b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 169 && b[1] == 254);
  }
}
