import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/painting.dart';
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

    test('nearly-flat readings keep a minimum span with interior grid ticks', () {
      final axis = niceAxis(trough: 9.14, peak: 9.19, binary: false, ceiling: 100);
      expect(axis.top - axis.bottom, greaterThanOrEqualTo(axis.interval * 3));
      expect(axis.bottom, lessThan(9.14));
      expect(axis.top, greaterThan(9.19));

      final nearZero = niceAxis(trough: 0.0, peak: 0.05, binary: false, ceiling: 100);
      expect(nearZero.bottom, 0.0);
      expect(nearZero.top - nearZero.bottom, greaterThanOrEqualTo(nearZero.interval * 3));
    });
  });

  group('buildHistoryLineChart grid line opacity', () {
    test('horizontal grid lines stay translucent and scale with axis', () {
      final bars = [
        LineChartBarData(
          spots: const [FlSpot(0, 10), FlSpot(1, 20)],
        ),
      ];
      final series = [
        const HistorySeries('CPU', Color(0xFF880E4F), [10, 20]),
      ];
      final full = buildHistoryLineChart(
        bars,
        series: series,
        format: (v) => '${v.toStringAsFixed(1)}%',
        tooltipFont: const TextStyle(fontSize: 11),
        axis: 1.0,
      ) as LineChart;
      final half = buildHistoryLineChart(
        bars,
        series: series,
        format: (v) => '${v.toStringAsFixed(1)}%',
        tooltipFont: const TextStyle(fontSize: 11),
        axis: 0.5,
      ) as LineChart;
      final fullLine = full.data.gridData.getDrawingHorizontalLine(15);
      final halfLine = half.data.gridData.getDrawingHorizontalLine(15);
      expect(fullLine.color?.a, closeTo(0.12, 0.01));
      expect(halfLine.color?.a, closeTo(0.06, 0.01));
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
