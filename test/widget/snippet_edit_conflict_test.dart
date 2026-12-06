import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/snippet/edit.dart';

import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  testWidgets('a change stored while the conflict sheet is open is kept', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1000);
    addTearDown(tester.view.reset);

    const original = Snippet(
      id: 's1',
      name: 'deploy',
      script: 'echo 1',
      note: 'old',
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(snippetProvider.notifier)..add(original);
    Snippet stored() => container
        .read(snippetProvider)
        .snippets
        .singleWhere((s) => s.id == original.id);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const SnippetEditPage(
                args: SnippetEditPageArgs(snippet: original),
              );
            },
          ),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

    await tester.enterText(find.widgetWithText(TextField, 'deploy'), 'mine');
    notifier.update(original, original.copyWith(name: 'theirs'));

    await tester.tap(find.byIcon(Icons.save_outlined));
    await settle();
    expect(find.text(l10n.changedElsewhereOverwrite('theirs')), findsOneWidget);

    // A sync lands while the question is open.
    notifier.update(stored(), stored().copyWith(note: 'new'));
    await tester.tap(find.text(libL10n.ok));
    await settle();
    // What was confirmed is no longer what is stored: asked again.
    expect(find.text(l10n.changedElsewhereOverwrite('theirs')), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await settle();

    expect(stored().name, 'mine');
    expect(stored().note, 'new');
  });
}
