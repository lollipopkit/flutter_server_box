import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/bmc/credential/edit.dart';
import 'package:server_box/view/page/bmc/credential/list.dart';

final class _FakeBmcCredentialNotifier extends BmcCredentialNotifier {
  _FakeBmcCredentialNotifier({this.initialCreds = const []});

  final List<BmcCredential> initialCreds;

  @override
  BmcCredentialState build() => BmcCredentialState(creds: initialCreds);

  @override
  void add(BmcCredential cred) {
    state = state.copyWith(creds: [...state.creds, cred]);
  }

  @override
  void update(BmcCredential old, BmcCredential fresh) {
    state = state.copyWith(
      creds: [for (final c in state.creds) c.id == old.id ? fresh : c],
    );
  }
}

void main() {
  Future<void> pumpList(
    WidgetTester tester, {
    List<BmcCredential> creds = const [],
    List<BmcTarget> targets = const [],
    Size? size,
  }) async {
    if (size != null) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bmcTargetsProvider.overrideWithValue(
            BmcTargetsState(
              targets: {for (final t in targets) t.id: t},
              order: [for (final t in targets) t.id],
            ),
          ),
          bmcCredentialProvider.overrideWith(
            () => _FakeBmcCredentialNotifier(initialCreds: creds),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return const BmcCredentialsListPage();
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders empty state with top-bar add button and no FAB', (
    tester,
  ) async {
    await pumpList(tester, size: const Size(500, 800));

    expect(find.text(libL10n.empty), findsOneWidget);
    expect(find.byTooltip(libL10n.add), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets(
    'wide mode renders master-detail, switches selection, filters, and creates inline',
    (tester) async {
      const rack = BmcCredential(
        id: 'cred-1',
        name: 'Rack A',
        user: 'admin',
        pwd: 'secret',
      );
      const solo = BmcCredential(
        id: 'cred-2',
        name: 'Lab Box',
        user: 'root',
        pwd: 'secret',
      );
      const targets = [
        BmcTarget(id: 't1', name: 'Node 1', addr: 'https://10.0.0.1', credId: 'cred-1'),
        BmcTarget(id: 't2', name: 'Node 2', addr: 'https://10.0.0.2', credId: 'cred-1'),
        BmcTarget(id: 't3', name: 'Node 3', addr: 'https://10.0.0.3', credId: 'cred-1'),
      ];
      await pumpList(
        tester,
        creds: const [rack, solo],
        targets: targets,
        size: const Size(960, 720),
      );

      expect(find.text('Rack A'), findsWidgets);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Lab Box'), findsOneWidget);
      expect(find.text('root'), findsOneWidget);

      var editPage = tester.widget<BmcCredentialEditPage>(
        find.byType(BmcCredentialEditPage),
      );
      expect(editPage.args?.cred?.id, 'cred-1');
      expect(editPage.args?.embedded, isTrue);

      // Search with no matches does not jump back to an unrelated record.
      await tester.enterText(find.byType(TextField).first, 'no-such-cred');
      await tester.pump();
      expect(find.byIcon(Icons.search_off), findsOneWidget);
      expect(find.byType(BmcCredentialEditPage), findsNothing);

      // Clear search and select second credential.
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      await tester.tap(find.text('Lab Box'));
      await tester.pump();

      editPage = tester.widget<BmcCredentialEditPage>(
        find.byType(BmcCredentialEditPage),
      );
      expect(editPage.args?.cred?.id, 'cred-2');

      // Tapping top-bar `+` enters inline create mode.
      await tester.tap(find.byTooltip(libL10n.add));
      await tester.pump();
      editPage = tester.widget<BmcCredentialEditPage>(
        find.byType(BmcCredentialEditPage),
      );
      expect(editPage.args?.cred, isNull);
      expect(editPage.args?.embedded, isTrue);

      // Typing a draft and resizing narrow -> wide preserves the draft.
      final nameField = find.descendant(
        of: find.byWidgetPredicate((w) => w is Input && w.label == libL10n.name),
        matching: find.byType(TextField),
      );
      await tester.enterText(nameField, 'Draft Rack');
      await tester.pump();

      tester.view.physicalSize = const Size(500, 720);
      await tester.pump();
      tester.view.physicalSize = const Size(960, 720);
      await tester.pump();

      expect(tester.widget<TextField>(nameField).controller?.text, 'Draft Rack');
    },
  );

  testWidgets(
    'embedded save re-obscures password after revealing an initially empty password',
    (tester) async {
      const noPwd = BmcCredential(
        id: 'cred-nopwd',
        name: 'Edge Box',
        user: 'admin',
      );
      await pumpList(
        tester,
        creds: const [noPwd],
        size: const Size(960, 720),
      );

      final pwdInput = find.byWidgetPredicate(
        (w) => w is Input && w.label == libL10n.pwd,
      );
      final pwdField = find.descendant(
        of: pwdInput,
        matching: find.byType(TextField),
      );
      await tester.enterText(pwdField, 'new-secret');
      await tester.pump();

      // Reveal typed password before saving.
      final eyeBtn = find.descendant(
        of: pwdInput,
        matching: find.byType(IconButton),
      );
      await tester.tap(eyeBtn);
      await tester.pump();
      expect(tester.widget<TextField>(pwdField).obscureText, isFalse);

      // Save in embedded mode; password field must re-obscure.
      await tester.tap(find.widgetWithText(FilledButton, libL10n.save));
      await tester.pump();
      expect(tester.widget<TextField>(pwdField).obscureText, isTrue);
    },
  );

  testWidgets('narrow mode distinguishes search-empty and opens edit/create', (
    tester,
  ) async {
    const rack = BmcCredential(
      id: 'cred-1',
      name: 'Rack A',
      user: 'admin',
      pwd: 'secret',
    );
    await pumpList(
      tester,
      creds: const [rack],
      size: const Size(500, 800),
    );

    // Search miss shows search_off instead of empty-list create CTA.
    await tester.enterText(find.byType(TextField).first, 'missing');
    await tester.pump();
    expect(find.byIcon(Icons.search_off), findsOneWidget);
    expect(find.text(libL10n.empty), findsNothing);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();

    await tester.tap(find.text('Rack A'));
    await tester.pumpAndSettle();

    final editPage = tester.widget<BmcCredentialEditPage>(
      find.byType(BmcCredentialEditPage),
    );
    expect(editPage.args?.cred?.id, 'cred-1');
    expect(editPage.args?.embedded, isFalse);

    Navigator.of(tester.element(find.byType(BmcCredentialEditPage))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(libL10n.add));
    await tester.pumpAndSettle();

    final createPage = tester.widget<BmcCredentialEditPage>(
      find.byType(BmcCredentialEditPage),
    );
    expect(createPage.args?.cred, isNull);
  });
}
