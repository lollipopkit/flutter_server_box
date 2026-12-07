import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/setting/seq/reorder_proxy_decorator.dart';

void main() {
  testWidgets('interpolates elevation and scale across animation values', (
    tester,
  ) async {
    final controller = AnimationController(
      vsync: tester,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: reorderProxyDecorator(const Text('Item'), 0, controller),
        ),
      ),
    );

    final transformFinder = find.ancestor(
      of: find.byType(Card),
      matching: find.byType(Transform),
    );
    expect(find.text('Item'), findsOneWidget);
    expect(tester.widget<Card>(find.byType(Card)).elevation, closeTo(1.0, 1e-6));
    expect(
      tester.widget<Transform>(transformFinder.first).transform.getMaxScaleOnAxis(),
      closeTo(1.0, 1e-6),
    );

    controller.value = 0.5;
    await tester.pump();
    final midElevation = tester.widget<Card>(find.byType(Card)).elevation!;
    final midScale = tester
        .widget<Transform>(transformFinder.first)
        .transform
        .getMaxScaleOnAxis();
    expect(midElevation, greaterThan(1.0));
    expect(midElevation, lessThan(6.0));
    expect(midScale, greaterThan(1.0));
    expect(midScale, lessThan(1.02));

    controller.value = 1.0;
    await tester.pump();
    expect(tester.widget<Card>(find.byType(Card)).elevation, closeTo(6.0, 1e-6));
    expect(
      tester.widget<Transform>(transformFinder.first).transform.getMaxScaleOnAxis(),
      closeTo(1.02, 1e-6),
    );
  });

  testWidgets('keeps scale at 1.0 when reduceMotion is enabled while still elevating', (
    tester,
  ) async {
    final controller = AnimationController(
      vsync: tester,
      value: 1.0,
      duration: const Duration(milliseconds: 200),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: reorderProxyDecorator(const Text('Reduced'), 0, controller),
          ),
        ),
      ),
    );

    final transformFinder = find.ancestor(
      of: find.byType(Card),
      matching: find.byType(Transform),
    );
    expect(tester.widget<Card>(find.byType(Card)).elevation, closeTo(6.0, 1e-6));
    expect(
      tester.widget<Transform>(transformFinder.first).transform.getMaxScaleOnAxis(),
      closeTo(1.0, 1e-6),
    );
  });
}
