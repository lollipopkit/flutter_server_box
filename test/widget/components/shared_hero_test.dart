import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/status/shared_hero.dart';

void main() {
  testWidgets('omits Hero wrapper when enabled is false or reduceMotion is true', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SharedElementHero(
          tag: 'card-1',
          enabled: false,
          child: Text('Direct'),
        ),
      ),
    );
    expect(find.byType(Hero), findsNothing);
    expect(find.text('Direct'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: SharedElementHero(
            tag: 'card-1',
            enabled: true,
            child: Text('Reduced'),
          ),
        ),
      ),
    );
    expect(find.byType(Hero), findsNothing);
    expect(find.text('Reduced'), findsOneWidget);
  });

  testWidgets('wraps child in Hero and runs shuttle cleanly on push and pop', (
    tester,
  ) async {
    Future<void> verifyFlight({required bool preserveTextStyle}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  SharedElementHero(
                    tag: 'hero-$preserveTextStyle',
                    enabled: true,
                    preserveTextStyle: preserveTextStyle,
                    child: preserveTextStyle
                        ? const Text('Node A', style: TextStyle(fontSize: 14))
                        : const SizedBox(width: 80, height: 30, child: ColoredBox(color: Colors.blue)),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            body: Column(
                              children: [
                                SharedElementHero(
                                  tag: 'hero-$preserveTextStyle',
                                  enabled: true,
                                  preserveTextStyle: preserveTextStyle,
                                  child: preserveTextStyle
                                      ? const Text('Node A', style: TextStyle(fontSize: 22))
                                      : const SizedBox(
                                          width: 160,
                                          height: 60,
                                          child: ColoredBox(color: Colors.green),
                                        ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: const Text('back'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('go'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final hero = tester.widget<Hero>(find.byType(Hero));
      expect(hero.tag, 'hero-$preserveTextStyle');
      expect(hero.transitionOnUserGestures, isTrue);

      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('back'), findsOneWidget);

      await tester.tap(find.text('back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('go'), findsOneWidget);
    }

    await verifyFlight(preserveTextStyle: false);
    await verifyFlight(preserveTextStyle: true);
  });
}
