import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/admin/shares_manager.dart';
import 'package:server_box/data/model/admin/shares.dart';
import 'package:server_box/data/model/admin/system_user.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/shares/editors.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    late BuildContext captured;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: app_locale.appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              captured = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return captured;
  }

  /// Pumps a sheet's entrance or exit animation to completion.
  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Drains the 350 ms delayed controller disposal inside `editors.dart`.
  Future<void> drainDisposeTimer(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('shareErrorMessage', () {
    setUp(() {
      app_locale.l10n = AppLocalizationsEn();
    });

    test('maps every SharesFailure variant and fallback exception', () {
      final l10n = app_locale.l10n;
      expect(
        shareErrorMessage(const SharesNotAFolder('/srv/missing')),
        l10n.sharingNotAFolder('/srv/missing'),
      );
      expect(
        shareErrorMessage(const SharesNotAFolder(null)),
        l10n.sharingNotAFolder(''),
      );
      expect(
        shareErrorMessage(const SharesRefused('bad smb.conf')),
        l10n.sharingRefused('bad smb.conf'),
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.duplicate)),
        l10n.sharingDuplicate,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidName)),
        l10n.sharingInvalidName,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidPath)),
        l10n.sharingInvalidPath,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidUser)),
        l10n.sharingInvalidClient,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidClient)),
        l10n.sharingInvalidClient,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidSquash)),
        l10n.sharingInvalidPath,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidComment)),
        l10n.sharingInvalidPath,
      );
      expect(
        shareErrorMessage(const SharesInvalid(ShareError.invalidPassword)),
        l10n.sharingInvalidPassword,
      );
      expect(
        shareErrorMessage(Exception('boom')),
        'Exception: boom',
      );
    });
  });

  group('confirmShareAction', () {
    testWidgets('returns true on OK and false on Cancel', (tester) async {
      final ctx = await pumpHost(tester);

      final futureOk = confirmShareAction(ctx, 'ignored', 'Delete share?');
      await pumpSheet(tester);
      expect(find.text(libL10n.attention), findsOneWidget);
      expect(find.text('Delete share?'), findsOneWidget);

      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      expect(await futureOk, isTrue);

      final futureCancel = confirmShareAction(ctx, 'ignored', 'Remove export?');
      await pumpSheet(tester);
      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      expect(await futureCancel, isFalse);
    });
  });

  group('showSmbPasswordSheet', () {
    testWidgets('returns password when both inputs match and are non-empty', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);

      final future = showSmbPasswordSheet(ctx);
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.sharingSetPassword), findsOneWidget);

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 's3cret!');
      await tester.enterText(fields.at(1), 's3cret!');
      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);

      expect(await future, 's3cret!');
    });

    testWidgets('returns null when passwords differ or cancelled', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);

      final mismatch = showSmbPasswordSheet(ctx);
      await pumpSheet(tester);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'abc');
      await tester.enterText(fields.at(1), 'xyz');
      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);
      expect(await mismatch, isNull);

      final cancelled = showSmbPasswordSheet(ctx);
      await pumpSheet(tester);
      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);
      expect(await cancelled, isNull);
    });
  });

  group('showSmbShareEditorSheet', () {
    const users = [
      SystemUser(
        name: 'root',
        uid: 0,
        gid: 0,
        comment: '',
        home: '/root',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
      SystemUser(
        name: 'daemon',
        uid: 100,
        gid: 100,
        comment: '',
        home: '/usr/sbin',
        shell: '/usr/sbin/nologin',
        supplementaryGroups: [],
      ),
      SystemUser(
        name: 'alice',
        uid: 1000,
        gid: 1000,
        comment: '',
        home: '/home/alice',
        shell: '/bin/bash',
        supplementaryGroups: [],
      ),
    ];

    testWidgets('builds SmbShare draft with folder chip, flags, and non-system users', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);

      final future = showSmbShareEditorSheet(
        ctx,
        folders: const ['/srv/media', '/srv/docs'],
        users: users,
        uidMin: 1000,
      );
      await pumpSheet(tester);

      expect(find.text(app_locale.l10n.sharingAddShare), findsOneWidget);
      expect(find.text('alice'), findsOneWidget);
      expect(find.text('root'), findsNothing);
      expect(find.text('daemon'), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' media ');
      await tester.tap(find.widgetWithText(ActionChip, '/srv/media'));
      await tester.pump();
      await tester.enterText(fields.at(2), '  home media  ');

      await tester.tap(find.text(app_locale.l10n.sharingReadOnly));
      await tester.tap(find.text(app_locale.l10n.sharingTimeMachineOption));
      await tester.ensureVisible(find.text('alice'));
      await tester.tap(find.text('alice'));
      await tester.pump();

      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);

      final draft = await future;
      expect(draft, isNotNull);
      expect(draft!.name, 'media');
      expect(draft.path, '/srv/media');
      expect(draft.comment, 'home media');
      expect(draft.readOnly, isTrue);
      expect(draft.guest, isFalse);
      expect(draft.timeMachine, isTrue);
      expect(draft.recycle, isFalse);
      expect(draft.users, ['alice']);
      expect(draft.managed, isTrue);
    });

    testWidgets('uses edit title for existing share and returns null on cancel', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);
      const original = SmbShare(
        name: 'docs',
        path: '/srv/docs',
        comment: 'Documents',
        readOnly: true,
        guest: false,
        users: ['alice'],
        timeMachine: false,
        recycle: true,
        managed: true,
      );

      final future = showSmbShareEditorSheet(
        ctx,
        original: original,
        folders: const [],
        users: const [],
        uidMin: 1000,
      );
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.sharingEdit), findsOneWidget);

      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);

      expect(await future, isNull);
    });
  });

  group('showNfsExportEditorSheet', () {
    testWidgets('adds client rows, filters blank hosts, and submits NfsExport', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);

      final future = showNfsExportEditorSheet(ctx);
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.sharingAddExport), findsOneWidget);

      // Add a second client row so we can verify non-empty and blank filtering.
      await tester.tap(find.text(app_locale.l10n.sharingAddClient));
      await pumpSheet(tester);

      final fields = find.byType(TextField);
      // 0: path, 1: client 0 host, 2: client 1 host (left empty)
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), ' /srv/nfs ');
      await tester.enterText(fields.at(1), ' 10.0.0.0/24 ');

      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();

      await tester.tap(find.text(libL10n.ok));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);

      final draft = await future;
      expect(draft, isNotNull);
      expect(draft!.path, '/srv/nfs');
      expect(draft.managed, isTrue);
      expect(draft.clients, hasLength(1));
      expect(draft.clients.first.host, '10.0.0.0/24');
      expect(draft.clients.first.readOnly, isTrue);
      expect(draft.clients.first.squash, 'root');
    });

    testWidgets('removes client row and returns null on cancel', (
      tester,
    ) async {
      final ctx = await pumpHost(tester);
      const original = NfsExport(
        path: '/srv/shared',
        clients: [
          NfsClient(host: '10.0.0.1', readOnly: false, squash: 'root', options: []),
          NfsClient(host: '10.0.0.2', readOnly: true, squash: 'all', options: []),
        ],
        managed: true,
      );

      final future = showNfsExportEditorSheet(ctx, original: original);
      await pumpSheet(tester);
      expect(find.text(app_locale.l10n.sharingEdit), findsOneWidget);

      await tester.tap(find.byTooltip(app_locale.l10n.sharingRemove).last);
      await tester.pump();
      // Only 1 path field + 1 remaining client field.
      expect(find.byType(TextField), findsNWidgets(2));

      await tester.tap(find.text(libL10n.cancel));
      await pumpSheet(tester);
      await drainDisposeTimer(tester);

      expect(await future, isNull);
    });
  });
}
