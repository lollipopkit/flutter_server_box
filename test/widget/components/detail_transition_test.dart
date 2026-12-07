import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/status/detail_transition.dart';

void main() {
  testWidgets('ServerDetailEased animates height changes and respects reduceMotion', (
    tester,
  ) async {
    Widget build(double height, {bool reduceMotion = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: ServerDetailEased(
              duration: const Duration(milliseconds: 200),
              child: SizedBox(width: 200, height: height),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(build(40));
    expect(tester.getSize(find.byType(ServerDetailEased)).height, 40);

    await tester.pumpWidget(build(120));
    await tester.pump(const Duration(milliseconds: 50));
    final midHeight = tester.getSize(find.byType(ServerDetailEased)).height;
    expect(midHeight, greaterThan(40));
    expect(midHeight, lessThan(120));

    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getSize(find.byType(ServerDetailEased)).height, 120);

    // With reduceMotion enabled, context.motion shortens duration to Durations.short2.
    await tester.pumpWidget(build(60, reduceMotion: true));
    final animatedSize = tester.widget<AnimatedSize>(find.byType(AnimatedSize));
    expect(animatedSize.duration, Durations.short2);
    expect(animatedSize.alignment, Alignment.topCenter);
  });

  testWidgets('ServerDetailSwap crossfades keyed children and eases height', (
    tester,
  ) async {
    Widget build(Widget child) => MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: ServerDetailSwap(
            duration: const Duration(milliseconds: 200),
            child: child,
          ),
        ),
      ),
    );

    await tester.pumpWidget(
      build(const SizedBox(key: ValueKey('a'), width: 200, height: 50, child: Text('first'))),
    );
    expect(find.text('first'), findsOneWidget);
    expect(tester.getSize(find.byType(ServerDetailSwap)).height, 50);

    await tester.pumpWidget(
      build(const SizedBox(key: ValueKey('b'), width: 200, height: 110, child: Text('second'))),
    );
    await tester.pump(const Duration(milliseconds: 50));
    // During crossfade, both previous and incoming children are mounted.
    expect(find.text('first'), findsOneWidget);
    expect(find.text('second'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
    expect(tester.getSize(find.byType(ServerDetailSwap)).height, 110);
  });
}
