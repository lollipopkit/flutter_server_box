import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/file/transfer_announce.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return (capturedContext, capturedRef);
  }

  testWidgets('returns immediately when ids is empty', (tester) async {
    final (context, ref) = await pumpHost(tester);
    await announceQueued(context, ref, const <int>[]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('does not throw when transfer id is no longer in queue', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);
    final future = announceQueued(context, ref, const [99999]);
    await tester.pump(const Duration(milliseconds: 500));
    await future;
    expect(tester.takeException(), isNull);
  });

  testWidgets('announces when a queued transfer is still running after 500ms', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);
    final notifier = ref.read(fileTransferProvider.notifier);
    final id = notifier.add(
      FileTransfer(
        from: const LocalFileRef('/tmp/a.txt'),
        to: const LocalFileRef('/tmp/b.txt'),
      ),
    );

    final future = announceQueued(context, ref, [id]);
    await tester.pump(const Duration(milliseconds: 500));
    await future;
    notifier.cancel(id);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exits cleanly if context unmounts before announce delay', (
    tester,
  ) async {
    final (context, ref) = await pumpHost(tester);
    final notifier = ref.read(fileTransferProvider.notifier);
    final id = notifier.add(
      FileTransfer(
        from: const LocalFileRef('/tmp/a.txt'),
        to: const LocalFileRef('/tmp/b.txt'),
      ),
    );

    final future = announceQueued(context, ref, [id]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    await future;
    expect(tester.takeException(), isNull);
  });
}
