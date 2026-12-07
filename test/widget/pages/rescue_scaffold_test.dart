import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/rescue/scaffold.dart';

void main() {
  testWidgets('RescueScaffold renders children inside constrained centered column', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RescueScaffold(
          children: [
            Text('rescue-first'),
            Text('rescue-second'),
          ],
        ),
      ),
    );

    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.byType(SafeArea), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.text('rescue-first'), findsOneWidget);
    expect(find.text('rescue-second'), findsOneWidget);

    final constrained = tester.widget<ConstrainedBox>(
      find.ancestor(
        of: find.text('rescue-first'),
        matching: find.byType(ConstrainedBox),
      ).first,
    );
    expect(constrained.constraints.maxWidth, 480);
  });

  testWidgets('RescueHeader defaults icon color to theme error color', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.from(colorScheme: scheme),
        home: const RescueScaffold(
          children: [
            RescueHeader(icon: Icons.warning_amber, title: 'Recovery Title'),
          ],
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.warning_amber));
    expect(icon.size, 57);
    expect(icon.color, scheme.error);

    final title = tester.widget<Text>(find.text('Recovery Title'));
    expect(title.textAlign, TextAlign.center);
  });

  testWidgets('RescueHeader uses custom iconColor when provided', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: RescueScaffold(
          children: [
            RescueHeader(
              icon: Icons.lock_outline,
              title: 'Locked',
              iconColor: Colors.amber,
            ),
          ],
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.lock_outline));
    expect(icon.color, Colors.amber);
  });
}
