import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/decoder.dart';

void main() {
  group('SSHDecoder.decode', () {
    test('returns empty string for empty bytes', () {
      expect(SSHDecoder.decode(const []), '');
      expect(SSHDecoder.decode(const [], isWindows: true), '');
    });

    test('decodes valid UTF-8 on both POSIX and Windows', () {
      final bytes = utf8.encode('hello 中文 🚀');
      expect(SSHDecoder.decode(bytes), 'hello 中文 🚀');
      expect(SSHDecoder.decode(bytes, isWindows: true), 'hello 中文 🚀');
    });

    test('non-Windows keeps replacement chars instead of falling back to GBK', () {
      // GBK for "中文" is invalid UTF-8.
      const gbkBytes = [0xD6, 0xD0, 0xCE, 0xC4];
      final decoded = SSHDecoder.decode(gbkBytes, isWindows: false);
      expect(decoded, contains('\uFFFD'));
      expect(decoded, isNot('中文'));
    });

    test('Windows falls back to GBK when UTF-8 produces replacement chars', () {
      const gbkBytes = [0xD6, 0xD0, 0xCE, 0xC4];
      expect(SSHDecoder.decode(gbkBytes, isWindows: true), '中文');
    });
  });

  group('WindowsStreamDecoder UTF-8', () {
    test('handles 2-byte, 3-byte, and 4-byte UTF-8 split at every offset', () {
      for (final text in ['é', '中', '🚀', 'aé中🚀z']) {
        final bytes = utf8.encode(text);

        // Byte-by-byte streaming.
        final byteDecoder = WindowsStreamDecoder();
        final byByte = StringBuffer();
        for (final b in bytes) {
          byByte.write(byteDecoder.add([b]));
        }
        byByte.write(byteDecoder.flush());
        expect(byByte.toString(), text, reason: 'byte-by-byte for "$text"');

        // Every 2-chunk split boundary.
        for (var i = 1; i < bytes.length; i++) {
          final splitDecoder = WindowsStreamDecoder();
          final out = StringBuffer()
            ..write(splitDecoder.add(bytes.sublist(0, i)))
            ..write(splitDecoder.add(bytes.sublist(i)))
            ..write(splitDecoder.flush());
          expect(out.toString(), text, reason: 'split at $i for "$text"');
        }
      }
    });

    test('rejects invalid UTF-8 boundaries and switches to GBK fallback', () {
      // Each vector is invalid UTF-8 that must not be held as a valid prefix:
      // - 0xED 0xA0..0xBF: UTF-16 surrogate
      // - 0xE0 0x80..0x9F: overlong 3-byte
      // - 0xF0 0x80..0x8F: overlong 4-byte
      // - 0xF4 0x90..0xBF: above U+10FFFF
      // - 0xF5: illegal lead byte > 0xF4
      // - 0x80: stray continuation byte
      final vectors = <String, List<int>>{
        'surrogate 0xED 0xA0': [0xED, 0xA0],
        'overlong 0xE0 0x80': [0xE0, 0x80],
        'overlong 0xF0 0x80': [0xF0, 0x80],
        'above U+10FFFF 0xF4 0x90': [0xF4, 0x90],
        'illegal lead 0xF5': [0xF5, 0x80],
        'stray continuation 0x80': [0x80, 0x41],
      };

      for (final entry in vectors.entries) {
        final decoder = WindowsStreamDecoder();
        final out = StringBuffer()
          ..write(decoder.add(entry.value))
          // Subsequent GBK bytes for "中文" must decode in GBK mode.
          ..write(decoder.add([0xD6, 0xD0, 0xCE, 0xC4]))
          ..write(decoder.flush());
        expect(
          out.toString(),
          endsWith('中文'),
          reason: 'GBK fallback after ${entry.key}',
        );
      }
    });

    test('flushes truncated trailing UTF-8 at EOF', () {
      final decoder = WindowsStreamDecoder();
      // 'a' + first 2 bytes of 3-byte '中' (0xE4 0xB8 0xAD)
      expect(decoder.add([0x61, 0xE4, 0xB8]), 'a');
      final flushed = decoder.flush();
      expect(flushed, isNotEmpty);
      expect(decoder.flush(), '');
    });
  });

  group('WindowsStreamDecoder GBK', () {
    test('buffers split GBK characters across chunks', () {
      final decoder = WindowsStreamDecoder();
      // GBK for "中文": [0xD6, 0xD0, 0xCE, 0xC4]
      final out = StringBuffer()
        ..write(decoder.add([0xD6]))
        ..write(decoder.add([0xD0, 0xCE]))
        ..write(decoder.add([0xC4]))
        ..write(decoder.flush());
      expect(out.toString(), '中文');
    });

    test('flushes trailing unpaired GBK lead byte without RangeError', () {
      final decoder = WindowsStreamDecoder();
      // GBK '中' + unpaired trailing 0xFF.
      expect(decoder.add([0xD6, 0xD0, 0xFF]), '中');
      expect(decoder.flush(), '\uFFFD');
    });

    test('handles ASCII mixed with split GBK bytes', () {
      final decoder = WindowsStreamDecoder();
      final out = StringBuffer()
        ..write(decoder.add([0x41, 0xD6]))
        ..write(decoder.add([0xD0, 0x42, 0xCE]))
        ..write(decoder.add([0xC4, 0x43]))
        ..write(decoder.flush());
      expect(out.toString(), 'A中B文C');
    });
  });
}
