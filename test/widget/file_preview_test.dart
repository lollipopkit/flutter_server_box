import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/generated/l10n/lib_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/file/preview/file_preview_page.dart';
import 'package:server_box/view/page/file/preview/large_file_viewer.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sb-preview-widget-');
  });

  tearDown(() => dir.delete(recursive: true));

  Widget wrap(Widget home) => MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      LibLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: ToastHost(child: home),
  );

  testWidgets('FilePreviewPage renders JSON tree and switches to formatted text', (
    tester,
  ) async {
    final file = File('${dir.path}/sample.json');
    await tester.runAsync(
      () => file.writeAsString('{"service":"nginx","port":443}'),
    );
    var editTapped = false;

    await tester.pumpWidget(
      wrap(
        FilePreviewPage(
          args: FilePreviewArgs(
            title: 'sample.json',
            nativePath: file.path,
            kind: FilePreviewKind.structured,
            fileSize: file.lengthSync(),
            onOpenEditor: (_) async => editTapped = true,
          ),
        ),
      ),
    );
    for (var i = 0; i < 40 && find.text('service').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.text('service'), findsOneWidget);
    expect(find.text('nginx'), findsOneWidget);

    await tester.tap(find.text(AppLocalizationsEn().filePreviewFormatted));
    await tester.pumpAndSettle();
    expect(find.textContaining('"service": "nginx"'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pump();
    expect(editTapped, isTrue);
  });

  testWidgets('FilePreviewPage browses zip archive directories', (tester) async {
    final archive = Archive()
      ..addFile(ArchiveFile('etc/hosts', 9, utf8.encode('127.0.0.1')));
    final file = File('${dir.path}/conf.zip');
    await tester.runAsync(() => file.writeAsBytes(ZipEncoder().encode(archive)));

    await tester.pumpWidget(
      wrap(
        FilePreviewPage(
          args: FilePreviewArgs(
            title: 'conf.zip',
            nativePath: file.path,
            kind: FilePreviewKind.archive,
            fileSize: file.lengthSync(),
          ),
        ),
      ),
    );
    for (var i = 0; i < 40 && find.text('etc').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.text('etc'), findsOneWidget);

    await tester.tap(find.text('etc'));
    await tester.pumpAndSettle();
    expect(find.text('hosts'), findsOneWidget);
  });

  testWidgets('LargeFileViewerPage loads chunked text, toggles hex, and jumps tail', (
    tester,
  ) async {
    final file = File('${dir.path}/access.log');
    final filler = 'log-entry-0123456789\n' * 6800;
    final headText = 'HEAD_MARKER\n$filler\nTAIL_MARKER';
    await tester.runAsync(() => file.writeAsString(headText));
    final size = file.lengthSync();

    await tester.pumpWidget(
      wrap(
        LargeFileViewerPage(
          args: LargeFileViewerArgs(
            title: 'access.log',
            source: LocalChunkedFileSource(file.path, size),
            nativePath: file.path,
            mimeType: 'text/plain',
          ),
        ),
      ),
    );
    for (var i = 0; i < 40 && find.textContaining('HEAD_MARKER').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.textContaining('HEAD_MARKER'), findsOneWidget);

    // Toggle to hex mode at head (HEAD_MARKER starts at byte 0: 48 45 41 44)
    await tester.tap(find.byIcon(Icons.data_object));
    for (var i = 0; i < 40 && find.textContaining('48 45 41 44').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.textContaining('48 45 41 44'), findsOneWidget);

    // Toggle back to text and jump to tail chunk
    await tester.tap(find.byIcon(Icons.notes_outlined));
    for (var i = 0; i < 40 && find.textContaining('HEAD_MARKER').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.last_page));
    for (var i = 0; i < 40 && find.textContaining('TAIL_MARKER').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.textContaining('TAIL_MARKER'), findsOneWidget);
  });
}
