import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/home/incoming.dart';
import 'package:server_box/view/page/snippet/edit.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);
  setUp(openTestDb);
  tearDown(closeTestDb);

  Future<(BuildContext, WidgetRef)> pumpHost(WidgetTester tester) async {
    late BuildContext capturedContext;
    late WidgetRef capturedRef;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              capturedContext = context;
              capturedRef = ref;
              return const Scaffold(body: Text('incoming-root'));
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (capturedContext, capturedRef);
  }

  testWidgets('opens SnippetEditPage prefilled with incoming text', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);

    await IncomingUi.open(context, ref, {
      'kind': 'text',
      'text': 'uname -a',
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(SnippetEditPage), findsOneWidget);
    expect(find.text('uname -a'), findsOneWidget);
  });

  testWidgets('ignores unknown incoming kind without throwing or navigating', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);

    await IncomingUi.open(context, ref, {'kind': 'unsupported', 'foo': 1});
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.text('incoming-root'), findsOneWidget);
    expect(find.byType(SnippetEditPage), findsNothing);
  });

  testWidgets('discard handles file and non-file payloads safely', (
    tester,
  ) async {
    IncomingUi.discard({'kind': 'text', 'text': 'ignored'});
    IncomingUi.discard({
      'kind': 'files',
      'paths': ['/tmp/nonexistent-incoming.txt', 123],
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
