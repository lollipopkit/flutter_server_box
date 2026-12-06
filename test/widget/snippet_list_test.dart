import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/snippet/list.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/spi_fixture.dart';
import '../helpers/test_db.dart';

/// There has to be a way to make the first snippet, and to search for one, at
/// every width.
///
/// One floating button either way — small beside the pane, the size the server
/// rail uses, and full size on a single column — over a list that leaves room
/// for it. An early return that answers the emptiness before the scaffold is
/// built takes the button away along with the list, which is how this file
/// started.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('server-box-snippet-');
    await openTestDb();
    // In memory: this page persists the pane width on every drag, and a real
    // write started in a `testWidgets` body never lets go of the box's lock.
  });

  tearDown(() async {
    await closeTestDb();
    await tempDir.delete(recursive: true);
  });

  /// [width] decides the layout: `AdaptivePanes.minWidthForDetail` is 800, so
  /// above it the editor gets a column and the page draws the rail.
  Future<void> pump(WidgetTester tester, {required double width}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: const [
            ...appLocalizationsDelegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const SnippetListPage();
            },
          ),
        ),
      ),
    );
    // Counted out rather than settled: the tag bar animates, and
    // `pumpAndSettle` on a tree that always has a frame scheduled waits its
    // full ten minutes before giving up.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  }

  testWidgets('an empty list on a wide window still offers add and search', (
    tester,
  ) async {
    await pump(tester, width: 1200);

    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
    // Both are in the bar, where the rest of the app keeps the same actions.
    // Add used to float over the list, which needed two sizes of itself for
    // the two widths and covered the last row of what it was adding to.
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('a narrow window offers both as well', (tester) async {
    await pump(tester, width: 500);

    expect(find.byIcon(Icons.add), findsOneWidget);
    // Search used to be in the pane's own row, which a single column has none
    // of — so there was no way to search on a phone at all.
    expect(find.byIcon(Icons.search), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('a wide window with snippets lists them under the same row', (
    tester,
  ) async {
    Stores.server.put(spiFixture(id: 'srv-1', name: 'web-1', ip: '10.0.0.1'));
    Stores.server.put(spiFixture(id: 'srv-2', name: 'web-2', ip: '10.0.0.2'));
    Stores.snippet.put(
      const Snippet(
        id: 'sn-1',
        name: 'deploy',
        script: 'echo hi',
        autoRunOn: ['srv-1', 'srv-2'],
      ),
    );

    await pump(tester, width: 1200);

    expect(find.text('deploy'), findsOneWidget);
    expect(find.text('echo hi'), findsOneWidget);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('selecting a snippet opens workbench and inserts token chips', (
    tester,
  ) async {
    Stores.snippet.put(
      const Snippet(
        id: 'sn-1',
        name: 'deploy',
        script: 'echo hi',
        tags: ['ops'],
      ),
    );
    Stores.snippet.put(
      const Snippet(
        id: 'sn-2',
        name: 'cleanup',
        script: 'rm -rf /tmp/x',
        tags: ['db'],
      ),
    );

    await pump(tester, width: 1200);

    // Filter by tag chip in the wide rail.
    await tester.tap(find.text('ops').first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('deploy'), findsOneWidget);
    expect(find.text('cleanup'), findsNothing);

    // Open snippet in the inline workbench.
    await tester.tap(find.text('deploy'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text(r'${ctrl+c}'), findsOneWidget);

    // Replace a mid-text selection with a token chip.
    final scriptField = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .firstWhere((e) => e.controller.text == 'echo hi');
    scriptField.controller.selection = const TextSelection(
      baseOffset: 5,
      extentOffset: 7,
    );
    await tester.tap(find.text(r'${ctrl+c}'));
    await tester.pump();
    expect(scriptField.controller.text, r'echo ${ctrl+c}');

    // Switch back to All and open the second snippet.
    await tester.tap(find.text(libL10n.all).first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('cleanup'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .any((e) => e.controller.text == 'rm -rf /tmp/x'),
      isTrue,
    );
  });

  testWidgets('narrow mode keeps an empty registered tag filter selected', (
    tester,
  ) async {
    Stores.setting.snippetTagRegistry.put([
      const TagEntry(name: 'unused-tag').toJson(),
    ]);
    Stores.snippet.put(
      const Snippet(id: 'sn-1', name: 'deploy', script: 'echo hi'),
    );

    await pump(tester, width: 500);

    await tester.tap(find.text(libL10n.all));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.tap(find.text('unused-tag'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text(l10n.tagEmptyState('unused-tag')), findsOneWidget);
    expect(find.text('deploy'), findsNothing);
  });
}
