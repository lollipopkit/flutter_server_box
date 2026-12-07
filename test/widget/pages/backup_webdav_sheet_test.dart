import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/backup/webdav_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/test_db.dart';

const _davPropOk = '''<?xml version="1.0" encoding="utf-8"?>
<D:multistatus xmlns:D="DAV:">
  <D:response>
    <D:href>/dav/</D:href>
    <D:propstat><D:prop><D:resourcetype><D:collection/></D:resourcetype></D:prop>
    <D:status>HTTP/1.1 200 OK</D:status></D:propstat>
  </D:response>
</D:multistatus>''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;

  setUpAll(() async {
    await FlRust.ensureInitialized();
  });

  setUp(() async {
    final prevHttp = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = prevHttp);

    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
    FlutterSecureStorage.setMockInitialValues({});
    await openTestDb();
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    bakSync.lastFailure.value = null;
    fileLog.reset();

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      await req.drain<void>();
      req.response
        ..statusCode = 207
        ..headers.set(HttpHeaders.connectionHeader, 'close')
        ..headers.contentType = ContentType('application', 'xml')
        ..write(_davPropOk);
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    bakSync.lastFailure.value = null;
    fileLog.reset();
    SyncKeyring.resetForTest();
    await closeTestDb();
  });

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    late BuildContext ctx;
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
              ctx = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
    await tester.pump();
    return ctx;
  }

  Future<void> pumpSheet(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('displays initialError banner, clears it on input edit, and validates URL', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    final future = showWebdavSettingSheet(
      ctx,
      initialError: 'Previous auth error',
      onEdited: () {},
    );
    await pumpSheet(tester);

    expect(find.byKey(const ValueKey('webdav_error_banner')), findsOneWidget);
    expect(find.text('Previous auth error'), findsOneWidget);
    expect(find.text(libL10n.delete), findsNothing);

    // Typing clears the error banner.
    await tester.enterText(
      find.byKey(const ValueKey('webdav_url_input')),
      'ftp://invalid.example.com',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('webdav_error_banner')), findsNothing);

    // Saving non-http(s) URL shows invalidUrl error without network call.
    await tester.tap(find.text(libL10n.save));
    await tester.pump();
    expect(find.byKey(const ValueKey('webdav_error_banner')), findsOneWidget);
    expect(find.text(libL10n.invalidUrl), findsOneWidget);

    await tester.tap(find.text(libL10n.cancel));
    await pumpSheet(tester);
    expect(await future, isNull);
  });

  testWidgets('saves valid WebDAV endpoint after probe and returns saved outcome', (
    tester,
  ) async {
    final ctx = await pumpHost(tester);
    var editedCalls = 0;

    WebdavEditOutcome? outcome;
    var done = false;
    final future = showWebdavSettingSheet(
      ctx,
      onEdited: () => editedCalls++,
    ).then((v) {
      outcome = v;
      done = true;
      return v;
    });
    await pumpSheet(tester);

    final url = 'http://127.0.0.1:${server.port}/dav/';
    await tester.enterText(find.byKey(const ValueKey('webdav_url_input')), url);
    await tester.enterText(
      find.byKey(const ValueKey('webdav_user_input')),
      'alice',
    );
    await tester.enterText(
      find.byKey(const ValueKey('webdav_pwd_input')),
      's3cr3t',
    );
    await tester.pump();

    await tester.tap(find.text(libL10n.save));
    for (var i = 0; i < 30 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await pumpSheet(tester);
    }

    expect(done, isTrue);
    expect(outcome, WebdavEditOutcome.saved);
    expect(await future, WebdavEditOutcome.saved);
    expect(editedCalls, 1);
    expect(SyncRemotes.webdavUrl, url);
    expect(SyncRemotes.webdavUser, 'alice');
    expect(SyncRemotes.webdavPwd, 's3cr3t');
    // Drain any HttpClient idle keep-alive timer scheduled in FakeAsync.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('removes saved WebDAV settings after confirmation and returns removed outcome', (
    tester,
  ) async {
    SyncRemotes.setWebdav(
      url: 'http://127.0.0.1:${server.port}/dav/',
      user: 'alice',
      pwd: 'pwd',
    );
    await PrefProps.webdavSync.set(true);

    final ctx = await pumpHost(tester);
    var editedCalls = 0;

    WebdavEditOutcome? outcome;
    var done = false;
    final future = showWebdavSettingSheet(
      ctx,
      onEdited: () => editedCalls++,
    ).then((v) {
      outcome = v;
      done = true;
      return v;
    });
    await pumpSheet(tester);

    expect(find.text(libL10n.delete), findsOneWidget);
    await tester.tap(find.text(libL10n.delete));
    await pumpSheet(tester);

    expect(
      find.text(app_locale.l10n.webdavRemoveActiveConfirm),
      findsOneWidget,
    );
    await tester.tap(find.text(libL10n.ok));
    for (var i = 0; i < 30 && !done; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await pumpSheet(tester);
    }

    expect(done, isTrue);
    expect(outcome, WebdavEditOutcome.removed);
    expect(await future, WebdavEditOutcome.removed);
    expect(editedCalls, 1);
    expect(SyncRemotes.hasWebdav, isFalse);
    expect(PrefProps.webdavSync.get(), isFalse);
  });
}
