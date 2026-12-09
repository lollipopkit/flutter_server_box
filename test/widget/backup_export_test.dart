/// `BackupService.backup`: an export is never written without the backup
/// password, since it holds private keys.
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/page/backup/service.dart';
import 'package:server_box/view/page/backup/source.dart';

import '../helpers/test_db.dart';

const _pem = '-----BEGIN OPENSSH PRIVATE KEY-----\nexport-test\n-----END OPENSSH PRIVATE KEY-----';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  String? clipboard;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('sb-bak-export-');
    Paths.doc = dir.path;
  });

  tearDownAll(() => dir.delete(recursive: true));

  setUp(() async {
    for (final f in dir.listSync()) {
      f.deleteSync(recursive: true);
    }
    clipboard = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    await openTestDb();
    Stores.key.put(const PrivateKeyInfo(id: 'k1', name: 'k1', key: _pem));
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await closeTestDb();
  });

  Future<void> export(WidgetTester tester, Future<bool> Function(BuildContext) ensurePassword, {int rounds = 20}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => BackupService.backup(ctx, const ClipboardBackupSource(), ensurePassword: ensurePassword),
            child: const Text('export'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('export'));
    for (var i = 0; i < rounds && clipboard == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
  }

  testWidgets('without a password nothing is written', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    var asked = 0;
    await export(tester, (_) async {
      asked++;
      return false;
    }, rounds: 2);
    expect(asked, 1);
    expect(clipboard, isNull);
    expect(dir.listSync(), isEmpty);
  });

  testWidgets('with a password the export is sealed with it', (tester) async {
    FlutterSecureStorage.setMockInitialValues({SecureStoreProps.bakPwd.key: 'export-password'});
    await export(tester, (_) async => true);
    final text = clipboard!;
    expect(text, startsWith(AgeCryptor.armorHeader));
    expect(text, isNot(contains('PRIVATE KEY')));
    final opened = (await tester.runAsync(() => BackupV2.open(text.codeUnits, 'export-password')))!;
    expect((opened.keys['k1'] as Map)['private_key'], _pem);
  });
}
