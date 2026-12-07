import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/sync/coordinator.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/backup/password_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await FlRust.ensureInitialized();
  });

  setUp(() async {
    SecureProp.legacyApart = false;
    SecureProp.resetRateLimits();
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
  });

  tearDown(() async {
    SecureProp.legacyApart = null;
    SecureProp.resetRateLimits();
    SyncKeyring.resetForTest();
    await closeTestDb();
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: app_locale.appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            app_locale.l10n = AppLocalizations.of(context)!;
            context.setLibL10n();
            ctx = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );
    await tester.pump();
    return ctx;
  }

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('showLkcErr opens error sheet with operation title', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    BackupPasswordActions.showLkcErr(
      ctx,
      Exception('sync boom'),
      StackTrace.current,
      'Cloud Sync',
    );
    await pumpSheet(tester);

    expect(find.text('Cloud Sync'), findsOneWidget);
    expect(find.textContaining('sync boom'), findsOneWidget);

    ctx.popSheet();
    await pumpSheet(tester);
  });

  testWidgets('showEnableFailure offers reset for SyncPasswordMismatch and invokes callback', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    var resetCalled = false;

    final future = BackupPasswordActions.showEnableFailure(
      ctx,
      const SyncPasswordMismatch('webdav'),
      onResetRemote: () async {
        resetCalled = true;
        return true;
      },
    );
    await pumpSheet(tester);

    expect(find.text(app_locale.l10n.syncResetRemote), findsOneWidget);
    await tester.tap(find.text(app_locale.l10n.syncResetRemote));
    await pumpSheet(tester);

    expect(await future, isTrue);
    expect(resetCalled, isTrue);
  });

  testWidgets('showEnableFailure hides reset for non-key errors and returns false on OK', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    var resetCalled = false;

    final future = BackupPasswordActions.showEnableFailure(
      ctx,
      StateError('network down'),
      onResetRemote: () async {
        resetCalled = true;
        return true;
      },
    );
    await pumpSheet(tester);

    expect(find.text(app_locale.l10n.syncResetRemote), findsNothing);
    expect(find.textContaining('network down'), findsOneWidget);

    await tester.tap(find.text(libL10n.ok));
    await pumpSheet(tester);

    expect(await future, isFalse);
    expect(resetCalled, isFalse);
  });

  testWidgets('deleteBakPwd refuses when remote sync is enabled and deletes when disabled', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    await SecureStoreProps.bakPwd.write('secret-123');

    await PrefProps.webdavSync.set(true);
    expect(SyncDestination.current, isNot(SyncDestination.off));
    final blocked = await BackupPasswordActions.deleteBakPwd(ctx);
    expect(blocked, isFalse);
    expect(await SecureStoreProps.bakPwd.read(), 'secret-123');

    await PrefProps.webdavSync.set(false);
    final deleted = await BackupPasswordActions.deleteBakPwd(ctx);
    expect(deleted, isTrue);
    expect(await SecureStoreProps.bakPwd.read(), isNull);
  });

  testWidgets('setBakPwd saves trimmed password and rejects empty input', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);

    // Empty submission -> false
    final emptyFuture = BackupPasswordActions.setBakPwd(
      ctx,
      resync: false,
    );
    await pumpSheet(tester);
    await tester.tap(find.text(libL10n.ok));
    await pumpSheet(tester);
    expect(await emptyFuture, isFalse);
    expect(await SecureStoreProps.bakPwd.read(), isNull);

    // Valid password -> saved trimmed
    final saveFuture = BackupPasswordActions.setBakPwd(
      ctx,
      resync: false,
    );
    await pumpSheet(tester);
    await tester.enterText(find.byType(TextField), '  my-pass  ');
    await tester.pump();
    await tester.tap(find.text(libL10n.ok));
    await pumpSheet(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();

    expect(await saveFuture, isTrue);
    expect(await SecureStoreProps.bakPwd.read(), 'my-pass');
  });

  testWidgets('ensureBakPwd short-circuits when set and prompts when missing', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);

    // Missing + cancel -> false
    final cancelFuture = BackupPasswordActions.ensureBakPwd(
      ctx,
      resync: false,
    );
    await pumpSheet(tester);
    expect(
      find.text(app_locale.l10n.remoteBackupPasswordRequired),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.cancel));
    await pumpSheet(tester);
    expect(await cancelFuture, isFalse);

    // Already saved -> true immediately
    await SecureStoreProps.bakPwd.write('existing');
    final alreadySet = await BackupPasswordActions.ensureBakPwd(
      ctx,
      resync: false,
    );
    expect(alreadySet, isTrue);
  });
}
