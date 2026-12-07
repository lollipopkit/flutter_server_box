import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/file/file_edit.dart';

import '../../helpers/test_db.dart';

class _FakeBackend implements FileBackend {
  _FakeBackend({this.statResult, this.statError});

  final FileEntry? statResult;
  final Object? statError;
  int statCalls = 0;

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    statCalls++;
    if (statError != null) throw statError!;
    return statResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await openTestDb();
    app_locale.l10n = AppLocalizationsEn();
  });

  tearDown(closeTestDb);

  group('fileEditorArgs', () {
    test('reads editor settings from Stores.setting', () {
      Stores.setting.closeAfterSave.put(true);
      Stores.setting.editorSoftWrap.put(true);
      Stores.setting.editorHighlight.put(false);
      Stores.setting.editorFontFamily.put('JetBrains Mono');

      final args = fileEditorArgs(
        path: '/tmp/test.conf',
        onSave: (_) => true,
      );

      expect(args.path, '/tmp/test.conf');
      expect(args.closeAfterSave, isTrue);
      expect(args.softWrap, isTrue);
      expect(args.enableHighlight, isFalse);
      expect(args.fontFamily, 'JetBrains Mono');
    });

    test('maps empty fontFamily to null', () {
      Stores.setting.editorFontFamily.put('');

      final args = fileEditorArgs(
        path: '/tmp/a.txt',
        onSave: (_) => true,
      );

      expect(args.fontFamily, isNull);
    });
  });

  group('FilePreviewLimits', () {
    test('provides platform-aware editor ceilings', () {
      expect(FilePreviewLimits.editorMaxBytes(mobile: true), 10 * 1024 * 1024);
      expect(FilePreviewLimits.editorMaxBytes(mobile: false), 20 * 1024 * 1024);
      expect(
        FilePreviewLimits.downloadCapFor(FilePreviewKind.binary),
        isNull,
      );
    });
  });

  group('resolveRegularFile', () {
    test('returns regular file directly without calling stat when size known', () async {
      final backend = _FakeBackend();
      const entry = FileEntry(name: 'a.conf', kind: FileKind.file, size: 128);

      final resolved = await resolveRegularFile(backend, entry, '/etc/a.conf');

      expect(resolved, same(entry));
      expect(backend.statCalls, 0);
    });

    test('follows symlinks via stat and returns resolved file', () async {
      const target = FileEntry(name: 'real.conf', kind: FileKind.file, size: 64);
      final backend = _FakeBackend(statResult: target);
      const link = FileEntry(name: 'link.conf', kind: FileKind.link);

      final resolved = await resolveRegularFile(backend, link, '/etc/link.conf');

      expect(resolved, same(target));
      expect(backend.statCalls, 1);
    });

    test('stats file when size is null', () async {
      const target = FileEntry(name: 'nosize.txt', kind: FileKind.file, size: 42);
      final backend = _FakeBackend(statResult: target);
      const entry = FileEntry(name: 'nosize.txt', kind: FileKind.file);

      final resolved = await resolveRegularFile(backend, entry, '/tmp/nosize.txt');

      expect(resolved, same(target));
      expect(backend.statCalls, 1);
    });

    test('returns null for directories and accepts large regular files', () async {
      final backend = _FakeBackend();
      const dir = FileEntry(name: 'dir', kind: FileKind.dir, size: 0);
      final big = FileEntry(
        name: 'big.log',
        kind: FileKind.file,
        size: FilePreviewLimits.editorMaxBytes(mobile: false) + 10,
      );

      expect(await resolveRegularFile(backend, dir, '/dir'), isNull);
      expect(await resolveRegularFile(backend, big, '/big.log'), same(big));
    });

    test('returns null when stat returns null', () async {
      final backend = _FakeBackend(statResult: null);
      const link = FileEntry(name: 'dangling', kind: FileKind.link);

      expect(await resolveRegularFile(backend, link, '/dangling'), isNull);
    });

    test('catches or rethrows stat errors based on catchStatErrors', () async {
      final backend = _FakeBackend(statError: StateError('permission denied'));
      const link = FileEntry(name: 'secret', kind: FileKind.link);

      expect(
        await resolveRegularFile(backend, link, '/secret', catchStatErrors: true),
        isNull,
      );
      await expectLater(
        resolveRegularFile(backend, link, '/secret', catchStatErrors: false),
        throwsStateError,
      );
    });
  });

  group('serverLocalPath', () {
    setUpAll(() {
      Paths.doc = Directory.systemTemp.path;
      Paths.file = '${Directory.systemTemp.path}/file';
    });

    test('keeps ordinary path segments unchanged', () {
      final sep = Pfs.seperator;
      final local = serverLocalPath('srv-1', '/etc/nginx/nginx.conf');
      expect(local, endsWith('${sep}srv-1${sep}etc${sep}nginx${sep}nginx.conf'));
    });

    test('sanitizes traversal, reserved Windows names, and distinguishes collisions', () {
      final sep = Pfs.seperator;
      final traversal = serverLocalPath('srv-1', '/a/.././b');
      expect(traversal.contains('$sep..$sep'), isFalse);
      expect(traversal.contains('$sep.$sep'), isFalse);

      final reserved = serverLocalPath('srv-1', '/CON.txt');
      expect(reserved, contains('_CON.txt-'));

      final colon = serverLocalPath('srv-1', '/a:b');
      final question = serverLocalPath('srv-1', '/a?b');
      expect(colon, isNot(question));
      expect(colon, contains('a_b-'));
      expect(question, contains('a_b-'));
    });
  });

  testWidgets('confirmOverwriteRemoteFile returns true on OK and false on cancel', (
    tester,
  ) async {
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
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    await tester.pump();

    // Confirm
    final okFuture = confirmOverwriteRemoteFile(ctx, 'nginx.conf');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(app_locale.l10n.fileChangedOverwrite('nginx.conf')), findsOneWidget);
    await tester.tap(find.text(libL10n.ok));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(await okFuture, isTrue);

    // Cancel
    final cancelFuture = confirmOverwriteRemoteFile(ctx, 'nginx.conf');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(libL10n.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(await cancelFuture, isFalse);
  });
}
