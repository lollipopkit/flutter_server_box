import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/lkc_log.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/backup.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/rust_lib_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initRustLibForTest();
    Paths.doc = Directory.systemTemp.createTempSync('sbm-backup-mismatch-').path;
  });
  tearDownAll(() => Directory(Paths.doc).deleteSync(recursive: true));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    FlutterSecureStorage.setMockInitialValues({});
    SqliteDb.openInMemory();
    await Stores.init();
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    bakSync.lastFailure.value = null;
    fileLog.reset();
    lkcLog.reset();
  });

  tearDown(() async {
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    bakSync.lastFailure.value = null;
    fileLog.reset();
    lkcLog.reset();
    await getIt.reset();
    await SqliteDb.close();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    BackupSection? section = BackupSection.sync,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: const [...app_locale.appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: ResponsivePoints.builder,
          home: Builder(
            builder: (context) {
              app_locale.l10n = AppLocalizations.of(context)!;
              context.setLibL10n();
              return BackupPage(section: section);
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets("a password the remote's key does not open is said only for the active destination", (tester) async {
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    final webdavId = fileLog.storeIdOf(SyncRemotes.webdav)!;

    await pumpPage(tester);
    final said = find.text(AppLocalizationsEn().syncPasswordMismatch);
    expect(said, findsNothing);

    // Said where the sync's status is: with a destination on.
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));

    // A mismatch on a different remote (even if also lingering in bakSync.lastFailure)
    // must not surface on the active destination.
    SyncKeyring.passwordMismatch.value = {'icloud:other', 'lkc-other-user'};
    bakSync.lastFailure.value = const SyncPasswordMismatch('icloud:other');
    await tester.pump();
    expect(said, findsNothing);
    bakSync.lastFailure.value = null;

    // Matching the active destination's remote id surfaces it, and releasing clears it.
    SyncKeyring.passwordMismatch.value = {'icloud:other', webdavId};
    await tester.pump();
    expect(said, findsOneWidget);

    SyncKeyring.release(webdavId);
    await tester.pump();
    expect(said, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('confirming the same backup password rechecks when a mismatch is active', (tester) async {
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    final webdavId = fileLog.storeIdOf(SyncRemotes.webdav)!;
    FlutterSecureStorage.setMockInitialValues({SecureStoreProps.bakPwd.key: 'same-pwd'});
    // The sync the confirmation starts would dial the WebDAV server, which a
    // widget test never answers, and stay running into the next test.
    BakSyncer.keyForTest = (_) => Future.error(SyncKeyNotHere(webdavId));
    addTearDown(() => BakSyncer.keyForTest = null);

    await pumpPage(tester);
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));
    SyncKeyring.passwordMismatch.value = {webdavId};
    bakSync.lastFailure.value = SyncPasswordMismatch(webdavId);
    await tester.pump();
    expect(find.text(AppLocalizationsEn().syncPasswordMismatch), findsOneWidget);

    // Tap the mismatch status tile to open the backup password sheet and submit unchanged.
    await tester.tap(find.text(AppLocalizationsEn().syncPasswordMismatch));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    // SyncKeyring.recheck() ran and reconciled passwordMismatch against the ring (empty);
    // stale bakSync.lastFailure SyncPasswordMismatch no longer surfaces as a mismatch.
    expect(SyncKeyring.passwordMismatch.value, isEmpty);
    expect(find.text(AppLocalizationsEn().syncPasswordMismatch), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reset button opens two-tier local and remote reset options with confirmation', (tester) async {
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    final webdavId = fileLog.storeIdOf(SyncRemotes.webdav)!;
    await pumpPage(tester);
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));
    SyncKeyring.passwordMismatch.value = {webdavId};
    bakSync.lastFailure.value = SyncPasswordMismatch(webdavId);
    await tester.pump();

    final l = AppLocalizationsEn();
    expect(find.text(libL10n.reset), findsOneWidget);

    // Open two-tier reset sheet.
    await tester.tap(find.text(libL10n.reset));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(l.syncReset), findsOneWidget);
    expect(find.text(l.syncResetLocal), findsOneWidget);
    expect(find.text(l.syncResetRemote), findsOneWidget);

    // Selecting cloud reset opens destructive confirmation; cancelling keeps mismatch state untouched.
    await tester.tap(find.text(l.syncResetRemote));
    await tester.pumpAndSettle();
    expect(find.text(l.syncResetRemoteConfirm('WebDAV')), findsOneWidget);

    await tester.tap(find.text(libL10n.cancel));
    await tester.pumpAndSettle();
    expect(SyncKeyring.passwordMismatch.value, contains(webdavId));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('stale bakSync password mismatch does not mask selected log network failure', (tester) async {
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    await pumpPage(tester);
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));

    final l = AppLocalizationsEn();
    // Stale mismatch on bakSync for another remote while active destination has no mismatch.
    SyncKeyring.passwordMismatch.value = const {};
    bakSync.lastFailure.value = const SyncPasswordMismatch('icloud:other');
    await tester.pump();
    expect(find.text(l.syncStateFailed), findsNothing);

    // A file-log network failure occurring outside a backup cycle must still surface.
    fileLog.lastFailure.value = const SyncError(
      SyncEngineErrorKind.remote,
      'connection refused',
    );
    await tester.pump();
    expect(find.text(l.syncStateFailed), findsOneWidget);
    expect(find.text(l.syncUnreachable), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reset stops with update-required notice when SchemaVersion.readsAhead is true', (tester) async {
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    SqliteStore('setting').set(
      SchemaVersion.versionKey,
      SchemaVersion.current + 1,
      updateLastUpdateTsOnSet: false,
    );
    expect(SchemaVersion.readsAhead, isTrue);

    await pumpPage(tester);
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));
    await tester.pump();

    final l = AppLocalizationsEn();
    await tester.tap(find.text(libL10n.reset));
    await tester.pumpAndSettle();

    // Update-required sheet is shown instead of reset options/confirmation.
    expect(find.text(l.syncStateUpdate), findsNWidgets(2));
    expect(find.text(l.syncRemoteTooNew), findsNWidgets(2));
    expect(find.text(l.syncReset), findsNothing);
    expect(find.text(l.syncResetRemote), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sync, import, and standalone backup pages use SettingsGroupView', (
    tester,
  ) async {
    await pumpPage(tester, section: BackupSection.sync);
    expect(find.byType(PageColumns), findsOneWidget);
    expect(find.byType(SettingsGroupView), findsNWidgets(3));
    expect(find.byType(GroupTitle), findsNWidgets(3));
    expect(find.byType(CenterGreyTitle), findsNothing);
    expect(find.byIcon(Icons.unfold_more), findsOneWidget);

    // Enabling a destination adds its status/config/action rows inside the
    // existing Auto Sync SettingsGroupView card.
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));
    await tester.pump();
    expect(find.byType(SettingsGroupView), findsNWidgets(3));
    expect(find.text(libL10n.server), findsOneWidget);

    // Opening the synced-data sheet shows its title.
    await tester.tap(find.text(app_locale.l10n.syncedData));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(app_locale.l10n.syncedData), findsNWidgets(2));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 300));

    await pumpPage(tester, section: BackupSection.import);
    expect(find.byType(PageColumns), findsOneWidget);
    expect(find.byType(SettingsGroupView), findsOneWidget);
    expect(find.byType(GroupTitle), findsOneWidget);
    expect(find.byType(CenterGreyTitle), findsNothing);

    await pumpPage(tester, section: null);
    expect(find.byType(PageColumns), findsOneWidget);
    expect(find.byType(SettingsGroupView), findsNWidgets(4));
    expect(find.byType(GroupTitle), findsNWidgets(4));
    expect(find.byType(CenterGreyTitle), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
