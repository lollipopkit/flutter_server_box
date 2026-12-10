import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/utils/blake3.dart';
import 'package:server_box/src/rust/api/digest.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  test('matches the blake3 crate across chunk and tree boundaries', () {
    for (final len in [0, 1, 63, 64, 65, 1023, 1024, 1025, 2048, 2049, 3072, 4097, 10000]) {
      final data = [for (var i = 0; i < len; i++) i % 251];
      expect(blake3HexDart(data), blake3Hex(data: data), reason: 'len $len');
    }
  });
}
