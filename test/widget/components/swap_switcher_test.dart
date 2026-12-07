import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/swap_switcher.dart';

void main() {
  testWidgets('crossfades and scales keyed children on swap', (tester) async {
    Widget build(Widget child, {bool reduceMotion = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: SizedBox(
            width: 300,
            height: 200,
            child: SwapSwitcher(child: child),
          ),
        ),
      ),
    );

    await tester.pumpWidget(build(const Text('List', key: ValueKey('list'))));
    expect(find.text('List'), findsOneWidget);

    final switcher = tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
    expect(switcher.duration, SwapSwitcher.duration);
    expect(switcher.reverseDuration, SwapSwitcher.duration);

    await tester.pumpWidget(build(const Text('Globe', key: ValueKey('globe'))));
    await tester.pump(const Duration(milliseconds: 100));

    // Mid-transition: both children exist and are wrapped in Fade + Scale.
    expect(find.text('List'), findsOneWidget);
    expect(find.text('Globe'), findsOneWidget);
    expect(find.byType(FadeTransition), findsAtLeastNWidgets(2));
    expect(find.byType(ScaleTransition), findsAtLeastNWidgets(2));

    await tester.pump(SwapSwitcher.duration);
    expect(find.text('List'), findsNothing);
    expect(find.text('Globe'), findsOneWidget);

    // Respects reduceMotion by shortening transition durations to Durations.short2.
    await tester.pumpWidget(
      build(const Text('Reduced', key: ValueKey('reduced')), reduceMotion: true),
    );
    final reducedSwitcher = tester.widget<AnimatedSwitcher>(
      find.byType(AnimatedSwitcher),
    );
    expect(reducedSwitcher.duration, Durations.short2);
    expect(reducedSwitcher.reverseDuration, Durations.short2);
  });
}
