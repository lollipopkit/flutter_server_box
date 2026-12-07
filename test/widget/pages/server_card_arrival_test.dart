import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/view/page/server/card/arrival.dart';

void main() {
  test('kServerCardArrive matches 377ms design duration', () {
    expect(kServerCardArrive, const Duration(milliseconds: 377));
  });

  testWidgets('ServerCardClocks starts at initial values matching hasBody and expanded', (
    tester,
  ) async {
    late Animation<double> arrival;
    late Animation<double> fold;

    await tester.pumpWidget(
      ServerCardClocks(
        hasBody: true,
        expanded: true,
        duration: const Duration(milliseconds: 200),
        builder: (_, a, f) {
          arrival = a;
          fold = f;
          return const SizedBox.shrink();
        },
      ),
    );
    expect(arrival.value, 1.0);
    expect(fold.value, 1.0);

    await tester.pumpWidget(
      ServerCardClocks(
        key: const ValueKey('fresh'),
        hasBody: false,
        expanded: false,
        duration: const Duration(milliseconds: 200),
        builder: (_, a, f) {
          arrival = a;
          fold = f;
          return const SizedBox.shrink();
        },
      ),
    );
    expect(arrival.value, 0.0);
    expect(fold.value, 0.0);
  });

  testWidgets('ServerCardClocks animates arrival on false->true and fold on toggles', (
    tester,
  ) async {
    late Animation<double> arrival;
    late Animation<double> fold;
    var buildCount = 0;

    Widget buildClocks({required bool hasBody, required bool expanded}) {
      return ServerCardClocks(
        hasBody: hasBody,
        expanded: expanded,
        duration: const Duration(milliseconds: 200),
        builder: (_, a, f) {
          buildCount++;
          arrival = a;
          fold = f;
          return const SizedBox.shrink();
        },
      );
    }

    await tester.pumpWidget(buildClocks(hasBody: false, expanded: false));
    expect(arrival.value, 0.0);
    expect(fold.value, 0.0);

    // Transition hasBody false -> true starts arrival animation
    await tester.pumpWidget(buildClocks(hasBody: true, expanded: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(arrival.value, greaterThan(0.0));
    expect(arrival.value, lessThan(1.0));

    await tester.pump(const Duration(milliseconds: 150));
    expect(arrival.value, 1.0);

    // Toggle expanded false -> true animates fold and rebuilds at completion
    final buildsBefore = buildCount;
    await tester.pumpWidget(buildClocks(hasBody: true, expanded: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fold.value, greaterThan(0.0));
    expect(fold.value, lessThan(1.0));

    await tester.pump(const Duration(milliseconds: 150));
    expect(fold.value, 1.0);
    expect(buildCount, greaterThan(buildsBefore + 1));

    // Toggle expanded true -> false animates fold back to 0
    await tester.pumpWidget(buildClocks(hasBody: true, expanded: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(fold.value, greaterThan(0.0));
    expect(fold.value, lessThan(1.0));
    await tester.pump(const Duration(milliseconds: 150));
    expect(fold.value, 0.0);
  });

  testWidgets('ServerCardArriving staggers child opacities along clock', (
    tester,
  ) async {
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: kServerCardArrive,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ServerCardArriving(
          clock: controller,
          duration: kServerCardArrive,
          of: 4,
          from: 1,
          children: const [
            SizedBox(key: ValueKey('c0'), height: 10),
            SizedBox(key: ValueKey('c1'), height: 10),
            SizedBox(key: ValueKey('c2'), height: 10),
          ],
        ),
      ),
    );

    double opacityOf(String key) {
      final op = tester.widget<Opacity>(
        find.ancestor(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(Opacity),
        ).first,
      );
      return op.opacity;
    }

    // At 0 all children are transparent
    expect(opacityOf('c0'), 0.0);
    expect(opacityOf('c1'), 0.0);
    expect(opacityOf('c2'), 0.0);

    // Early in the sweep (from=1 -> c0 starts at 20ms, c1 at 40ms, c2 at 60ms)
    controller.value = 0.2;
    await tester.pump();
    expect(opacityOf('c0'), greaterThan(opacityOf('c1')));
    expect(opacityOf('c1'), greaterThan(opacityOf('c2')));

    // At 1 all children are fully visible
    controller.value = 1.0;
    await tester.pump();
    expect(opacityOf('c0'), 1.0);
    expect(opacityOf('c1'), 1.0);
    expect(opacityOf('c2'), 1.0);
  });

  testWidgets('ServerCardReveal clips height and fades opacity by shown', (
    tester,
  ) async {
    for (final shown in [0.0, 0.5, 1.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ServerCardReveal(
            shown: shown,
            child: const SizedBox(width: 100, height: 40),
          ),
        ),
      );

      final align = tester.widget<Align>(find.byType(Align));
      final opacity = tester.widget<Opacity>(find.byType(Opacity));
      expect(align.heightFactor, shown);
      expect(opacity.opacity, shown);
    }
  });
}
