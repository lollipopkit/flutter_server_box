import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/view/page/backup/source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboardText;

  setUp(() {
    clipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
              return null;
            case 'Clipboard.getData':
              return clipboardText == null ? null : {'text': clipboardText};
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('FileBackupSource exposes expected metadata', () {
    const src = FileBackupSource();
    expect(src.diagKind, 'file');
    expect(src.toastsOnSave, isFalse);
    expect(src.toastsOnEmpty, isFalse);
  });

  test('ClipboardBackupSource exposes expected metadata', () {
    const src = ClipboardBackupSource();
    expect(src.diagKind, 'clipboard');
    expect(src.toastsOnSave, isTrue);
    expect(src.toastsOnEmpty, isTrue);
  });

  test('ClipboardBackupSource.getContent returns null when clipboard is empty', () async {
    const src = ClipboardBackupSource();
    expect(await src.getContent(), isNull);

    clipboardText = '';
    expect(await src.getContent(), isNull);
  });

  test('ClipboardBackupSource.getContent returns trimmed UTF-8 bytes', () async {
    const src = ClipboardBackupSource();
    clipboardText = '  hello-backup-payload\n ';
    final bytes = await src.getContent();
    expect(bytes, isNotNull);
    expect(utf8.decode(bytes!), 'hello-backup-payload');
  });

  test('ClipboardBackupSource.saveContent reads file and copies to clipboard', () async {
    final tmpDir = Directory.systemTemp.createTempSync('sb_bak_src_');
    addTearDown(() {
      if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
    });
    final file = File('${tmpDir.path}/backup.age')
      ..writeAsStringSync('-----BEGIN AGE ENCRYPTED FILE-----\nabc\n');

    const src = ClipboardBackupSource();
    await src.saveContent(file.path);

    expect(clipboardText, '-----BEGIN AGE ENCRYPTED FILE-----\nabc\n');
  });
}
