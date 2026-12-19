import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// [length] bytes from the platform CSPRNG.
Uint8List secureRandomBytes(int length) {
  final rng = Random.secure();
  return Uint8List.fromList([for (var i = 0; i < length; i++) rng.nextInt(256)]);
}

/// Lowercase hex of [byteLength] CSPRNG bytes (`2 * byteLength` chars).
String secureHexToken(int byteLength) => [
  for (final b in secureRandomBytes(byteLength)) b.toRadixString(16).padLeft(2, '0'),
].join();

/// Constant-time UTF-8 string comparison to prevent timing leaks on bearer tokens.
bool constantTimeEquals(String a, String b) {
  final ab = utf8.encode(a);
  final bb = utf8.encode(b);
  var diff = ab.length ^ bb.length;
  final len = min(ab.length, bb.length);
  for (var i = 0; i < len; i++) {
    diff |= ab[i] ^ bb[i];
  }
  return diff == 0;
}
