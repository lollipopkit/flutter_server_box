import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/generated/l10n/lib_l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/file/archive_inspector.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/structured_formatter.dart';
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

  Widget wrap(Widget home) => ProviderScope(
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        LibLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: ToastHost(child: home),
    ),
  );

  testWidgets('FilePreviewPage renders JSON tree and switches to formatted text', (
    tester,
  ) async {
    final file = File('${dir.path}/sample.json');
    await tester.runAsync(
      () => file.writeAsString('{"service":"nginx","port":443}'),
    );
    final loadGate = Completer<StructuredParseResult>();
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
            structuredLoader: (req) {
              final res = parseStructuredFile(req);
              if (!loadGate.isCompleted) loadGate.complete(res);
              return Future.value(res);
            },
          ),
        ),
      ),
    );
    await loadGate.future;
    await tester.pumpAndSettle();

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
    final loadGate = Completer<ArchiveInspectResult>();

    await tester.pumpWidget(
      wrap(
        FilePreviewPage(
          args: FilePreviewArgs(
            title: 'conf.zip',
            nativePath: file.path,
            kind: FilePreviewKind.archive,
            fileSize: file.lengthSync(),
            archiveLoader: (req) {
              final res = inspectArchiveFile(req);
              if (!loadGate.isCompleted) loadGate.complete(res);
              return Future.value(res);
            },
          ),
        ),
      ),
    );
    await loadGate.future;
    await tester.pumpAndSettle();
    expect(find.text('etc'), findsOneWidget);

    await tester.tap(find.text('etc'));
    await tester.pumpAndSettle();
    expect(find.text('hosts'), findsOneWidget);
  });

  testWidgets('LargeFileViewerPage loads chunked text, toggles hex, and jumps tail', (
    tester,
  ) async {
    final filler = 'log-entry-0123456789\n' * 6800;
    final bytes = Uint8List.fromList(
      utf8.encode('HEAD_MARKER\n$filler\nTAIL_MARKER'),
    );
    final source = _MemoryChunkedSource(bytes);

    await tester.pumpWidget(
      wrap(
        LargeFileViewerPage(
          args: LargeFileViewerArgs(
            title: 'access.log',
            source: source,
            mimeType: 'text/plain',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('HEAD_MARKER'), findsOneWidget);

    // Toggle to hex mode at head (HEAD_MARKER starts at byte 0: 48 45 41 44)
    await tester.tap(find.byIcon(Icons.data_object));
    await tester.pumpAndSettle();
    expect(find.textContaining('48 45 41 44'), findsOneWidget);

    // Toggle back to text mode: assert exact line text so hex ASCII column
    // cannot satisfy the check.
    await tester.tap(find.byIcon(Icons.notes_outlined));
    await tester.pumpAndSettle();
    expect(find.text('HEAD_MARKER'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.last_page));
    await tester.pumpAndSettle();
    expect(find.text('TAIL_MARKER'), findsOneWidget);
  });
}

final class _MemoryChunkedSource implements ChunkedFileSource {
  _MemoryChunkedSource(this._data);

  final Uint8List _data;

  @override
  int get totalSize => _data.length;

  @override
  bool get supportsRandomAccess => true;

  @override
  Future<Uint8List> readSlice(int offset, int length) async {
    if (offset >= _data.length || length <= 0) return Uint8List(0);
    final end = offset + length > _data.length ? _data.length : offset + length;
    return Uint8List.sublistView(_data, offset, end);
  }

  @override
  Future<void> close() async {}
}
