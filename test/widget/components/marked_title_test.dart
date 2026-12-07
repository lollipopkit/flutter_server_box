import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/marked_title.dart';

void main() {
  testWidgets('renders single-line ellipsized Text without Row when mark is null', (
    tester,
  ) async {
    const style = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MarkedTitle('Server Status', style: style)),
      ),
    );

    expect(find.byType(Row), findsNothing);
    final text = tester.widget<Text>(find.text('Server Status'));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.style, style);
  });

  testWidgets('renders text beside mark with spacing and keeps mark visible when narrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 140,
            child: MarkedTitle(
              'A very long feature title that must ellipsis before pushing the badge out',
              mark: Container(
                key: const ValueKey('badge'),
                width: 40,
                height: 18,
                color: Colors.amber,
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Row), findsOneWidget);
    expect(find.byKey(const ValueKey('badge')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('badge'))).width, 40);
  });
}
