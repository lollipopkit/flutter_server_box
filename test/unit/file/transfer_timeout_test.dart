import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/backend/transfer_timeout.dart';

void main() {
  group('transferStreamTimeout', () {
    test('floor constant is 60 seconds', () {
      expect(kMinTransferStreamTimeout, const Duration(seconds: 60));
    });

    test('returns null when timeout is null', () {
      expect(transferStreamTimeout(null), isNull);
    });

    test('clamps timeouts below the 60s floor up to kMinTransferStreamTimeout', () {
      expect(
        transferStreamTimeout(const Duration(seconds: -5)),
        kMinTransferStreamTimeout,
      );
      expect(
        transferStreamTimeout(Duration.zero),
        kMinTransferStreamTimeout,
      );
      expect(
        transferStreamTimeout(const Duration(seconds: 5)),
        kMinTransferStreamTimeout,
      );
      expect(
        transferStreamTimeout(const Duration(milliseconds: 59999)),
        kMinTransferStreamTimeout,
      );
    });

    test('returns timeout as-is when at or above the 60s floor', () {
      expect(
        transferStreamTimeout(const Duration(seconds: 60)),
        const Duration(seconds: 60),
      );
      expect(
        transferStreamTimeout(const Duration(seconds: 61)),
        const Duration(seconds: 61),
      );
      expect(
        transferStreamTimeout(const Duration(minutes: 5)),
        const Duration(minutes: 5),
      );
    });
  });
}
