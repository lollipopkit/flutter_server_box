import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/file/file_pane.dart';

void main() {
  testWidgets('FilePaneHost.of returns null outside a host', (tester) async {
    FilePaneHost? found;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            found = FilePaneHost.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(found, isNull);
  });

  testWidgets('FilePaneHost.of returns ancestor and forwards open/close', (
    tester,
  ) async {
    WidgetBuilder? openedBuilder;
    var closedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: FilePaneHost(
          open: (builder) => openedBuilder = builder,
          close: () => closedCount++,
          child: Builder(
            builder: (context) {
              final host = FilePaneHost.of(context);
              expect(host, isNotNull);
              return Column(
                children: [
                  TextButton(
                    onPressed: () => host!.open((_) => const Text('pane-body')),
                    child: const Text('open'),
                  ),
                  TextButton(
                    onPressed: () => host!.close(),
                    child: const Text('close'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    expect(openedBuilder, isNotNull);

    await tester.tap(find.text('close'));
    expect(closedCount, 1);
  });

  testWidgets('updateShouldNotify returns false', (tester) async {
    const a = FilePaneHost(
      open: _noopOpen,
      close: _noopClose,
      child: SizedBox.shrink(),
    );
    const b = FilePaneHost(
      open: _noopOpen,
      close: _noopClose,
      child: SizedBox.shrink(),
    );
    expect(a.updateShouldNotify(b), isFalse);
  });
}

void _noopOpen(WidgetBuilder _) {}
void _noopClose() {}
