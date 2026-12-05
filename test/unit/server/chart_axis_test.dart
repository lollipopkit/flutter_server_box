import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';

void main() {
  group('niceAxis with a ceiling', () {
    test('a share held at 100% ends its axis at 100', () {
      final axis = niceAxis(trough: 100, peak: 100, binary: false, ceiling: 100);
      expect(axis.top, 100);
      expect(axis.bottom, lessThan(100));
    });

    test('a share near the top ends at 100 rather than past it', () {
      final axis = niceAxis(trough: 60, peak: 99, binary: false, ceiling: 100);
      expect(axis.top, 100);
    });

    test('without one, a flat line is centred as before', () {
      final axis = niceAxis(trough: 100, peak: 100, binary: false);
      expect(axis.top, greaterThan(100));
    });

    test('does not clamp data that genuinely exceeds ceiling or falls below 0', () {
      final above = niceAxis(trough: 105, peak: 110, binary: false, ceiling: 100);
      expect(above.top, greaterThanOrEqualTo(110));
      expect(above.bottom, lessThanOrEqualTo(105));

      final below = niceAxis(trough: -15, peak: -10, binary: false, ceiling: 100);
      expect(below.bottom, lessThanOrEqualTo(-15));
      expect(below.top, greaterThanOrEqualTo(-10));
    });

    test('handles inverted bounds and non-finite inputs safely', () {
      final swapped = niceAxis(trough: 40, peak: 10, binary: false, ceiling: 100);
      expect(swapped.bottom, lessThanOrEqualTo(10));
      expect(swapped.top, greaterThanOrEqualTo(40));

      final nan = niceAxis(trough: double.nan, peak: 10, binary: false);
      expect(nan.bottom.isFinite && nan.top.isFinite && nan.interval > 0, isTrue);

      final huge = niceAxis(
        trough: -double.maxFinite,
        peak: double.maxFinite,
        binary: true,
      );
      expect(huge.bottom.isFinite && huge.top.isFinite, isTrue);
    });
  });

  group('MiniSparkline.hasDrawableSamples', () {
    test('checks only finite values within the painted tail slice', () {
      final staleTail = <double?>[10.0, 20.0, null, double.nan, double.infinity];
      expect(MiniSparkline.hasDrawableSamples(staleTail, 3), isFalse);
      expect(MiniSparkline.hasDrawableSamples(staleTail, 5), isTrue);
      expect(MiniSparkline.hasDrawableSamples(staleTail, 0), isFalse);
    });
  });
}
