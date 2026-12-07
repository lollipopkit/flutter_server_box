import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/view/page/server/card/shape_cross.dart';

void main() {
  Widget wrap(Widget child, {double width = 300}) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: width, child: child),
    ),
  );

  testWidgets('interpolates height between fromHeight and to height across t', (
    tester,
  ) async {
    const crossKey = ValueKey('cross');

    Future<Size> pumpAt(double t, {Widget? from}) async {
      await tester.pumpWidget(
        wrap(
          ShapeCross(
            key: crossKey,
            t: t,
            fromHeight: 60,
            from: from,
            to: const SizedBox(height: 200, child: Text('to')),
          ),
        ),
      );
      return tester.getSize(find.byKey(crossKey));
    }

    expect((await pumpAt(0, from: const Text('from'))).height, 60);
    expect((await pumpAt(0.5, from: const Text('from'))).height, 130);
    expect((await pumpAt(1.0, from: const Text('from'))).height, 200);
    // Clamps out-of-range t
    expect((await pumpAt(-0.5, from: const Text('from'))).height, 60);
    expect((await pumpAt(1.5, from: const Text('from'))).height, 200);
  });

  testWidgets('omits from widget when t == 1 or from is null', (tester) async {
    await tester.pumpWidget(
      wrap(
        const ShapeCross(
          t: 1,
          fromHeight: 50,
          from: Text('from'),
          to: SizedBox(height: 120, child: Text('to')),
        ),
      ),
    );
    expect(find.text('from'), findsNothing);
    expect(find.text('to'), findsOneWidget);

    await tester.pumpWidget(
      wrap(
        const ShapeCross(
          t: 0.5,
          fromHeight: 50,
          from: null,
          to: SizedBox(height: 120, child: Text('to')),
        ),
      ),
    );
    expect(find.text('from'), findsNothing);
    expect(find.text('to'), findsOneWidget);
  });

  testWidgets('lays out to at minToWidth while constraining outer box width', (
    tester,
  ) async {
    double? observedToWidth;
    const crossKey = ValueKey('cross-min-width');

    await tester.pumpWidget(
      wrap(
        width: 150,
        ShapeCross(
          key: crossKey,
          t: 0.5,
          fromHeight: 40,
          minToWidth: 320,
          from: const SizedBox(height: 40),
          to: LayoutBuilder(
            builder: (_, constraints) {
              observedToWidth = constraints.maxWidth;
              return const SizedBox(height: 160);
            },
          ),
        ),
      ),
    );

    expect(observedToWidth, 320);
    expect(tester.getSize(find.byKey(crossKey)).width, 150);
    expect(tester.getSize(find.byKey(crossKey)).height, 100);
  });

  testWidgets('from widget is wrapped in IgnorePointer during transition', (
    tester,
  ) async {
    var fromTaps = 0;
    await tester.pumpWidget(
      wrap(
        ShapeCross(
          t: 0.2,
          fromHeight: 80,
          from: GestureDetector(
            onTap: () => fromTaps++,
            child: const SizedBox(height: 80, width: 200, child: Text('from')),
          ),
          to: const SizedBox(height: 160, child: Text('to')),
        ),
      ),
    );

    await tester.tap(find.text('from'), warnIfMissed: false);
    expect(fromTaps, 0);
  });

  testWidgets('computes intrinsic heights interpolated by t', (tester) async {
    await tester.pumpWidget(
      wrap(
        const IntrinsicHeight(
          child: ShapeCross(
            t: 0.5,
            fromHeight: 40,
            from: SizedBox(height: 40),
            to: SizedBox(height: 100),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(ShapeCross)).height, 70);
  });
}
