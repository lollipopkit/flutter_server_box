import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/widget/actions_sink.dart';

class _Publisher extends StatefulWidget {
  const _Publisher({super.key, required this.sink, required this.actions});

  final ActionsSink sink;
  final List<BarAction> actions;

  @override
  State<_Publisher> createState() => _PublisherState();
}

class _PublisherState extends State<_Publisher> {
  @override
  Widget build(BuildContext context) {
    widget.sink.publish(this, widget.actions);
    return const SizedBox.shrink();
  }
}

void main() {
  testWidgets('publish updates sink after frame without build-time errors', (
    tester,
  ) async {
    final sink = ActionsSink(const []);
    addTearDown(sink.dispose);

    var tapped = 0;
    final action = BarAction(
      icon: Icons.refresh,
      label: 'Refresh',
      onTap: () => tapped++,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              _Publisher(sink: sink, actions: [action]),
              ValueListenableBuilder<List<BarAction>>(
                valueListenable: sink,
                builder: (_, actions, _) => Row(
                  children: [for (final a in actions) a.button()],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(sink.value, hasLength(1));
    expect(find.byIcon(Icons.refresh), findsOneWidget);

    await tester.tap(find.byIcon(Icons.refresh));
    expect(tapped, 1);
  });

  testWidgets('publish replaces previous actions on rebuild', (tester) async {
    final sink = ActionsSink(const []);
    addTearDown(sink.dispose);

    final first = [
      BarAction(icon: Icons.add, label: 'Add', onTap: () {}),
    ];
    final second = [
      BarAction(icon: Icons.edit, label: 'Edit', onTap: () {}),
      BarAction(icon: Icons.delete, label: 'Delete', onTap: () {}),
    ];

    await tester.pumpWidget(
      MaterialApp(home: _Publisher(sink: sink, actions: first)),
    );
    await tester.pump();
    expect(sink.value, equals(first));

    await tester.pumpWidget(
      MaterialApp(home: _Publisher(sink: sink, actions: second)),
    );
    await tester.pump();
    expect(sink.value, equals(second));
  });

  testWidgets('publish skips writing when state unmounts before frame ends', (
    tester,
  ) async {
    final sink = ActionsSink(const []);
    final unusedSink = ActionsSink(const []);
    addTearDown(() {
      sink.dispose();
      unusedSink.dispose();
    });

    final key = GlobalKey<_PublisherState>();
    await tester.pumpWidget(
      MaterialApp(
        home: _Publisher(key: key, sink: unusedSink, actions: const []),
      ),
    );

    final state = key.currentState!;
    final next = [
      BarAction(icon: Icons.check, label: 'Done', onTap: () {}),
    ];
    sink.publish(state, next);

    // Unmount before the scheduled post-frame callback runs.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    expect(state.mounted, isFalse);
    expect(sink.value, isEmpty);
  });
}
