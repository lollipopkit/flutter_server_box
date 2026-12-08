import 'dart:convert';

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
  static bool isValidDerpMapUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return false;
    final scheme = uri.scheme.toLowerCase();
    return (scheme == 'https' || scheme == 'http') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }
}
