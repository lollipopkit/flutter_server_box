import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/column_inset.dart';

void main() {
  test('returns min inset when width is narrower than column + 2 * min', () {
    expect(columnInset(320), 17);
    expect(columnInset(PageColumns.columnWidth), 17);
    expect(columnInset(PageColumns.columnWidth + 34), 17);
  });

  test('centres column when width exceeds column + 2 * min', () {
    const width = PageColumns.columnWidth + 200;
    expect(columnInset(width), 100);
  });

  test('respects custom column and min parameters', () {
    expect(columnInset(500, column: 400, min: 12), 50);
    expect(columnInset(410, column: 400, min: 12), 12);
    expect(columnInset(0, column: 400, min: 20), 20);
  });

  testWidgets('applies symmetric horizontal inset in layout at narrow and wide widths', (
    tester,
  ) async {
    Widget buildHarness(double width) => MaterialApp(
      home: Center(
        child: SizedBox(
          width: width,
          height: 100,
          child: LayoutBuilder(
            builder: (_, constraints) => Padding(
              padding: EdgeInsets.symmetric(
                horizontal: columnInset(constraints.maxWidth, column: 400, min: 16),
              ),
              child: const SizedBox.expand(key: ValueKey('content')),
            ),
          ),
        ),
      ),
    );

    // Narrow: min inset of 16 on each side -> content width = 300 - 32 = 268.
    await tester.pumpWidget(buildHarness(300));
    expect(tester.getSize(find.byKey(const ValueKey('content'))).width, 268);

    // Wide: centered 400-wide column inside 700 -> inset = 150 each side.
    await tester.pumpWidget(buildHarness(700));
    expect(tester.getSize(find.byKey(const ValueKey('content'))).width, 400);
  });
}
