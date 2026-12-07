import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/delayed_loading.dart';

void main() {
  testWidgets('hides default indicator before 100ms delay and shows it after', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: DelayedLoading()));

    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 99));
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('supports custom delay and custom child', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DelayedLoading(
          delay: Duration(milliseconds: 250),
          child: Text('Still working'),
        ),
      ),
    );

    expect(find.text('Still working'), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Still working'), findsNothing);

    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Still working'), findsOneWidget);
  });

  testWidgets('disposing before delay cancels timer cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DelayedLoading(
          delay: Duration(milliseconds: 300),
          child: Text('Late'),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Late'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
