import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/virt/ffi_num.dart';

void main() {
  group('VirtFfiInt', () {
    test('big converts int to BigInt', () {
      expect(0.big, BigInt.zero);
      expect(42.big, BigInt.from(42));
      expect((-7).big, BigInt.from(-7));
    });

    test('unixTime converts unix seconds to local DateTime', () {
      expect(0.unixTime, DateTime.fromMillisecondsSinceEpoch(0));
      expect(
        1700000000.unixTime,
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
      );
      expect(
        (-60).unixTime,
        DateTime.fromMillisecondsSinceEpoch(-60 * 1000),
      );
      expect(1700000000.unixTime.isUtc, isFalse);
    });

    test('positiveSeconds returns Duration for positive ints and null otherwise', () {
      expect((-10).positiveSeconds, isNull);
      expect(0.positiveSeconds, isNull);
      expect(1.positiveSeconds, const Duration(seconds: 1));
      expect(3600.positiveSeconds, const Duration(hours: 1));
    });
  });

  group('VirtFfiTime', () {
    test('unixSeconds converts DateTime to truncated unix seconds', () {
      const ts = 1700000000;
      expect(ts.unixTime.unixSeconds, ts);

      // Sub-second milliseconds are truncated via integer division.
      final withMs = DateTime.fromMillisecondsSinceEpoch(ts * 1000 + 999);
      expect(withMs.unixSeconds, ts);

      expect(DateTime.fromMillisecondsSinceEpoch(0).unixSeconds, 0);
    });
  });
}
