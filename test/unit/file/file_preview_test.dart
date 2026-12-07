import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/file/archive_inspector.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/structured_formatter.dart';
import 'package:server_box/data/model/file/file_backend.dart';

void main() {
  group('classifyFilePreviewByName and sniffFilePreviewKind', () {
    test('classifies compound and single extensions accurately', () {
      expect(classifyFilePreviewByName('photo.PNG'), FilePreviewKind.image);
      expect(classifyFilePreviewByName('logo.svg'), FilePreviewKind.svg);
      expect(classifyFilePreviewByName('README.md'), FilePreviewKind.markdown);
      expect(classifyFilePreviewByName('config.yaml'), FilePreviewKind.structured);
      expect(classifyFilePreviewByName('data.csv'), FilePreviewKind.structured);
      expect(classifyFilePreviewByName('index.html'), FilePreviewKind.structured);
      expect(classifyFilePreviewByName('backup.tar.gz'), FilePreviewKind.archive);
      expect(classifyFilePreviewByName('bundle.tgz'), FilePreviewKind.archive);
      expect(classifyFilePreviewByName('app.apk'), FilePreviewKind.archive);
      expect(classifyFilePreviewByName('manual.pdf'), FilePreviewKind.pdf);
      expect(classifyFilePreviewByName('track.mp3'), FilePreviewKind.audio);
      expect(classifyFilePreviewByName('clip.mp4'), FilePreviewKind.video);
      expect(classifyFilePreviewByName('server.log'), FilePreviewKind.text);
      expect(classifyFilePreviewByName('Makefile'), FilePreviewKind.text);
    });

    test('sniffs magic bytes on extensionless files', () {
      expect(
        sniffFilePreviewKind(
          'blob',
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        ),
        FilePreviewKind.image,
      );
      expect(
        sniffFilePreviewKind('doc', Uint8List.fromList(utf8.encode('%PDF-1.7'))),
        FilePreviewKind.pdf,
      );
      expect(
        sniffFilePreviewKind('pkg', Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0x00])),
        FilePreviewKind.archive,
      );
      expect(
        sniffFilePreviewKind('elf', Uint8List.fromList([0x7F, 0x45, 0x4C, 0x46, 0x00])),
        FilePreviewKind.binary,
      );
    });

    test('tolerates truncated trailing multi-byte UTF-8 only when truncated is true', () {
      // '你好' is 6 bytes in UTF-8; slicing 5 bytes cuts the second character.
      final full = Uint8List.fromList(utf8.encode('hello 你好'));
      final cut = Uint8List.sublistView(full, 0, full.length - 1);
      expect(isLikelyUtf8Text(cut, truncated: true), isTrue);
      expect(sniffFilePreviewKind('notes', cut, truncated: true), FilePreviewKind.text);

      // A complete non-UTF-8 short file (Latin-1 'café') must be classified binary.
      final latin1 = Uint8List.fromList([0x63, 0x61, 0x66, 0xE9]);
      expect(isLikelyUtf8Text(latin1, truncated: false), isFalse);
      expect(sniffFilePreviewKind('notes.txt', latin1, truncated: false), FilePreviewKind.binary);
    });

    test('routes binary-corrupted json extension to binary inspector', () {
      final bad = Uint8List.fromList([0x00, 0xFF, 0xFE, 0x01]);
      expect(sniffFilePreviewKind('fake.json', bad), FilePreviewKind.binary);
    });
  });

  group('inspectArchiveBytes', () {
    test('lists zip entries, normalizes paths, and flags traversal', () {
      final archive = Archive()
        ..addFile(ArchiveFile('dir/hello.txt', 5, utf8.encode('hello')))
        ..addFile(ArchiveFile('../escape.txt', 3, utf8.encode('bad')))
        ..addFile(ArchiveFile('/abs/file.txt', 2, utf8.encode('ok')));
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));

      final res = inspectArchiveBytes(zipBytes, name: 'test.zip');
      expect(res.error, isNull);
      expect(res.format, 'zip');
      expect(res.totalEntries, 3);
      expect(res.entries.map((e) => e.path), containsAll([
        'dir/hello.txt',
        'escape.txt',
        'abs/file.txt',
      ]));
      expect(
        res.entries.firstWhere((e) => e.path == 'escape.txt').hasTraversal,
        isTrue,
      );
      expect(
        res.entries.firstWhere((e) => e.path == 'abs/file.txt').hasTraversal,
        isTrue,
      );
      expect(
        res.entries.firstWhere((e) => e.path == 'dir/hello.txt').hasTraversal,
        isFalse,
      );

      final root = listArchiveDirectory(res.entries, '');
      expect(root.first.isDir, isTrue);
      final dirItems = listArchiveDirectory(res.entries, 'dir');
      expect(dirItems.map((e) => e.path), ['dir/hello.txt']);
    });

    test('enforces entry count cap', () {
      final archive = Archive();
      for (var i = 0; i < 10; i++) {
        archive.addFile(ArchiveFile('f$i.txt', 1, [0x61]));
      }
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
      final res = inspectArchiveBytes(zipBytes, name: 'many.zip', maxEntries: 4);
      expect(res.entries, hasLength(4));
      expect(res.totalEntries, 10);
      expect(res.truncated, isTrue);
    });

    test('inspects tar.gz and guards against gzip decompression bombs', () {
      final tarArchive = Archive()
        ..addFile(ArchiveFile('logs/app.log', 1024, List<int>.filled(1024, 0x41)));
      final tarBytes = TarEncoder().encode(tarArchive);
      final gzBytes = Uint8List.fromList(GZipCodec().encode(tarBytes));

      final ok = inspectArchiveBytes(gzBytes, name: 'logs.tar.gz');
      expect(ok.error, isNull);
      expect(ok.format, 'tar.gz');
      expect(ok.entries.single.path, 'logs/app.log');
      expect(ok.entries.single.size, 1024);

      final bombed = inspectArchiveBytes(
        gzBytes,
        name: 'bomb.tar.gz',
        maxDecompressedBytes: 256,
      );
      expect(bombed.truncated, isTrue);
      expect(bombed.guardWarning, isNotNull);
    });

    test('rejects corrupt bzip2 and propagates traversal flag to parent dir', () {
      final corruptBz2 = Uint8List.fromList(utf8.encode('not-bzip2-data'));
      final bad = inspectArchiveBytes(corruptBz2, name: 'corrupt.bz2');
      expect(bad.error, isNotNull);

      final entries = [
        const ArchiveEntryInfo(path: 'dir/safe.txt', isDir: false, size: 1),
        const ArchiveEntryInfo(
          path: 'dir/evil.txt',
          isDir: false,
          size: 1,
          hasTraversal: true,
        ),
      ];
      final listed = listArchiveDirectory(entries, '');
      expect(listed.single.isDir, isTrue);
      expect(listed.single.hasTraversal, isTrue);
    });
  });

  group('parseStructuredText', () {
    test('parses JSON, JSONL, YAML, XML, CSV, TSV, and HTML', () {
      final json = parseStructuredText('{"a":1,"b":[true,"x"]}', StructuredFormat.json);
      expect(json.error, isNull);
      expect(json.roots, hasLength(2));
      expect(json.prettyText, contains('\n'));

      final jsonl = parseStructuredText('{"k":1}\n{"k":2}\n', StructuredFormat.jsonl);
      expect(jsonl.error, isNull);
      expect(jsonl.roots, hasLength(2));

      final yaml = parseStructuredText('server:\n  host: 127.0.0.1\n  port: 22\n', StructuredFormat.yaml);
      expect(yaml.error, isNull);
      expect(yaml.roots.single.label, 'server');
      expect(yaml.roots.single.children, hasLength(2));

      final xml = parseStructuredText('<root id="1"><item>ok</item></root>', StructuredFormat.xml);
      expect(xml.error, isNull);
      expect(xml.roots.single.label, '<root>');
      expect(xml.prettyText, contains('<item>ok</item>'));

      final csv = parseStructuredText(
        'name,note\n"Alice","hello, ""world"""\nBob,"line1\nline2"\n',
        StructuredFormat.csv,
      );
      expect(csv.error, isNull);
      expect(csv.table!.headers, ['name', 'note']);
      expect(csv.table!.rows[0], ['Alice', 'hello, "world"']);
      expect(csv.table!.rows[1], ['Bob', 'line1\nline2']);

      final tsv = parseStructuredText('a\tb\n1\t2\n', StructuredFormat.tsv);
      expect(tsv.table!.rows.single, ['1', '2']);

      final html = parseStructuredText(
        '<html><head><title>Hi</title><style>body{}</style></head><body><p>Hello &amp; world</p></body></html>',
        StructuredFormat.html,
      );
      expect(html.html!.title, 'Hi');
      expect(html.html!.readableText, 'Hello & world');
    });

    test('surfaces parse error cleanly for malformed JSON', () {
      final bad = parseStructuredText('{not-json', StructuredFormat.json);
      expect(bad.error, isNotNull);
    });

    test('bounds YAML alias bombs without OOM', () {
      const bomb = '''
a: &a ["x", "x", "x", "x", "x", "x", "x", "x", "x", "x"]
b: &b [*a, *a, *a, *a, *a, *a, *a, *a, *a, *a]
c: &c [*b, *b, *b, *b, *b, *b, *b, *b, *b, *b]
d: &d [*c, *c, *c, *c, *c, *c, *c, *c, *c, *c]
e: &e [*d, *d, *d, *d, *d, *d, *d, *d, *d, *d]
f: &f [*e, *e, *e, *e, *e, *e, *e, *e, *e, *e]
''';
      final res = parseStructuredText(bomb, StructuredFormat.yaml);
      expect(res.error, isNull);
      expect(res.truncated, isTrue);
    });

    test('caps wide CSV columns and handles adversarial HTML linearly', () {
      final wideCsv = '${List.generate(250, (i) => 'c$i').join(',')}\n'
          '${List.generate(250, (i) => '$i').join(',')}\n';
      final csvRes = parseStructuredText(wideCsv, StructuredFormat.csv);
      expect(csvRes.table!.headers, hasLength(kStructuredMaxTableCols));
      expect(csvRes.truncated, isTrue);

      final badHtml = '${'<script>' * 2000}hello${'<' * 2000}';
      final watch = Stopwatch()..start();
      final htmlRes = parseStructuredText(badHtml, StructuredFormat.html);
      watch.stop();
      expect(htmlRes.error, isNull);
      expect(watch.elapsedMilliseconds, lessThan(500));
    });
  });

  group('ChunkedFileSource, UTF-8 slicing, hex dump, and search', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('sb-chunk-test-');
    });

    tearDown(() => dir.delete(recursive: true));

    test('LocalChunkedFileSource reads arbitrary offsets and searches', () async {
      final file = File('${dir.path}/big.log');
      final content = '${'line-alpha\n' * 100}NEEDLE_HERE\n${'line-omega\n' * 100}';
      await file.writeAsString(content);
      final total = await file.length();

      final source = LocalChunkedFileSource(file.path, total);
      addTearDown(source.close);

      final found = await searchChunkedSource(source, 'needle_here', windowBytes: 256);
      expect(found, isNotNull);
      final slice = await source.readSlice(found!, 32);
      expect(utf8.decode(slice), startsWith('NEEDLE_HERE'));

      // Non-ASCII UTF-8 match starting mid-character at startOffset = 2.
      final utf8File = File('${dir.path}/utf8.log');
      await utf8File.writeAsString('你好世界target你好目标end');
      final utf8Source = LocalChunkedFileSource(utf8File.path, await utf8File.length());
      addTearDown(utf8Source.close);
      final hit = await searchChunkedSource(utf8Source, '目标', startOffset: 2, windowBytes: 16);
      expect(hit, isNotNull);
      final hitSlice = await utf8Source.readSlice(hit!, 6);
      expect(utf8.decode(hitSlice), '目标');

      // Bounded search stops at maxScanBytes with reachedLimit=true and resumes cleanly.
      final part1 = await searchChunkedSourceBounded(
        source,
        'needle_here',
        startOffset: 0,
        maxScanBytes: 512,
        windowBytes: 256,
      );
      expect(part1.matchOffset, isNull);
      expect(part1.reachedLimit, isTrue);
      expect(part1.nextOffset, greaterThan(0));

      final part2 = await searchChunkedSourceBounded(
        source,
        'needle_here',
        startOffset: part1.nextOffset,
        maxScanBytes: 4096,
        windowBytes: 256,
      );
      expect(part2.matchOffset, found);
    });

    test('bounded isolate readers refuse oversized structured and archive files', () async {
      final bigJson = File('${dir.path}/oversized.json')
        ..writeAsStringSync('{"a":"${'x' * 2048}"}');
      final sRes = parseStructuredFile(
        StructuredParseRequest(
          path: bigJson.path,
          format: StructuredFormat.json,
          maxBytes: 512,
        ),
      );
      expect(sRes.error, isNotNull);

      final zipPayload = Uint8List.fromList(
        List<int>.generate(1024, (i) => i & 0xFF),
      );
      final validArchive = Archive()
        ..addFile(ArchiveFile.noCompress('data.bin', zipPayload.length, zipPayload));
      final validZipBytes = Uint8List.fromList(ZipEncoder().encode(validArchive));
      expect(validZipBytes.length, greaterThan(512));
      final bigZip = File('${dir.path}/oversized.zip')
        ..writeAsBytesSync(validZipBytes);
      final aRes = inspectArchiveFile(
        ArchiveInspectRequest(
          path: bigZip.path,
          name: 'oversized.zip',
          maxInputBytes: 512,
        ),
      );
      expect(aRes.error, contains('preview limit'));

      final aOk = inspectArchiveFile(
        ArchiveInspectRequest(
          path: bigZip.path,
          name: 'oversized.zip',
          maxInputBytes: validZipBytes.length + 64,
        ),
      );
      expect(aOk.error, isNull);
      expect(aOk.entries.map((e) => e.path), ['data.bin']);
    });

    test('BackendChunkedFileSource stops reading after requested length', () async {
      final backend = _FakeReadBackend(Uint8List.fromList(List<int>.generate(4096, (i) => i & 0xFF)));
      final source = BackendChunkedFileSource(
        backend: backend,
        remotePath: '/big.bin',
        totalSize: 4096,
      );

      final slice = await source.readSlice(100, 32);
      expect(slice, hasLength(32));
      expect(slice.first, 100);
      expect(backend.lastOffset, 100);
      // Production must stop after the two 16-byte chunks needed for 32 bytes.
      expect(backend.emittedChunks, 2);
    });

    test('decodeUtf8Slice trims split multi-byte characters cleanly', () {
      final bytes = Uint8List.fromList(utf8.encode('A你好B'));
      // Start at byte 2 (middle of '你'), end at byte 6 (middle of '好').
      final mid = Uint8List.sublistView(bytes, 2, 6);
      final decoded = decodeUtf8Slice(mid, offset: 2, totalSize: bytes.length);
      expect(decoded, isEmpty);

      // Include full '好' (bytes 4..7) with split leading byte 3.
      final mid2 = Uint8List.sublistView(bytes, 3, 7);
      expect(decodeUtf8Slice(mid2, offset: 3, totalSize: bytes.length), '好');
    });

    test('formatHexDump formats offset, hex bytes, and ASCII column', () {
      final dump = formatHexDump(
        Uint8List.fromList([0x48, 0x69, 0x00, 0x21]),
        baseOffset: 0x10,
      );
      expect(dump, contains('00000010'));
      expect(dump, contains('48 69 00 21'));
      expect(dump, contains('|Hi.!|'));
    });
  });

  group('stageStreamToLocalFile cancellation and progress', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('sb-stage-cancel-');
    });

    tearDown(() => dir.delete(recursive: true));

    test('reports progress, aborts on cancel, and preserves existing file', () async {
      final dst = File('${dir.path}/existing.txt');
      await dst.writeAsString('original');

      var cancel = false;
      final progress = <int>[];
      Stream<List<int>> source() async* {
        yield utf8.encode('chunk1-');
        cancel = true;
        yield utf8.encode('chunk2-');
      }

      await expectLater(
        stageStreamToLocalFile(
          source(),
          dst.path,
          onProgress: progress.add,
          cancelled: () => cancel,
        ),
        throwsA(isA<FileStageCancelled>()),
      );

      expect(progress, [7]);
      expect(await dst.readAsString(), 'original');
      expect(
        dir.listSync().where((e) => e.path.contains('sb-part')),
        isEmpty,
      );
    });

    test('interrupts a stalled stream immediately via cancelSignal', () async {
      final dst = File('${dir.path}/stalled.txt');
      await dst.writeAsString('keep');

      final controller = StreamController<List<int>>();
      final firstChunkConsumed = Completer<void>();
      final cancelSignal = Completer<void>();

      final future = stageStreamToLocalFile(
        controller.stream,
        dst.path,
        onProgress: (_) {
          if (!firstChunkConsumed.isCompleted) firstChunkConsumed.complete();
        },
        cancelSignal: cancelSignal.future,
      );

      controller.add(utf8.encode('first-chunk'));
      await firstChunkConsumed.future;
      cancelSignal.complete();

      await expectLater(
        future.timeout(const Duration(seconds: 2)),
        throwsA(isA<FileStageCancelled>()),
      );
      expect(await dst.readAsString(), 'keep');
      expect(
        dir.listSync().where((e) => e.path.contains('sb-part')),
        isEmpty,
      );
      await controller.close();
    });

    test('routes onProgress callback errors through staging cleanup', () async {
      final dst = File('${dir.path}/progress_err.txt');
      await dst.writeAsString('intact');

      await expectLater(
        stageStreamToLocalFile(
          Stream.fromIterable([utf8.encode('hello'), utf8.encode('world')]),
          dst.path,
          onProgress: (_) => throw StateError('progress boom'),
        ),
        throwsA(isA<StateError>()),
      );

      expect(await dst.readAsString(), 'intact');
      expect(
        dir.listSync().where((e) => e.path.contains('sb-part')),
        isEmpty,
      );
    });
  });

  group('review regression coverage', () {
    test('BMP sniffer ignores text starting with BM while matching valid BMP headers', () {
      expect(
        sniffFilePreviewKind('README', Uint8List.fromList(utf8.encode('BMR report\n'))),
        FilePreviewKind.text,
      );
      expect(
        classifyFilePreviewByName('logo.bmp'),
        FilePreviewKind.image,
      );
      // Valid 54-byte BMP header (14-byte file header + 40-byte BITMAPINFOHEADER)
      final bmp = Uint8List(54);
      bmp[0] = 0x42; // 'B'
      bmp[1] = 0x4D; // 'M'
      final bd = ByteData.sublistView(bmp);
      bd.setUint32(2, 54, Endian.little);
      bd.setUint32(10, 54, Endian.little);
      bd.setUint32(14, 40, Endian.little);
      expect(sniffFilePreviewKind('noext', bmp), FilePreviewKind.image);
    });

    test('archive inspector distinguishes truncated ZIP from valid empty ZIP', () {
      final truncated = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0x00, 0x00]);
      final bad = inspectArchiveBytes(truncated, name: 'broken.zip');
      expect(bad.error, isNotNull);

      // Minimal valid empty ZIP (22-byte EOCD record).
      final emptyZip = Uint8List(22);
      ByteData.sublistView(emptyZip).setUint32(0, 0x06054b50, Endian.little);
      final ok = inspectArchiveBytes(emptyZip, name: 'empty.zip');
      expect(ok.error, isNull);
      expect(ok.entries, isEmpty);
    });

    test('chunked search enforces maxScanBytes budget, handles small slices, and supports wrapped maxMatchStart', () async {
      final data = Uint8List.fromList(utf8.encode('0123456789__NEEDLE__end'));
      final source = BackendChunkedFileSource(
        backend: _FakeReadBackend(data),
        remotePath: '/f',
        totalSize: data.length,
      );

      // Budget of 10 must not return the match starting at byte 12 even with
      // windowBytes: 16.
      final first = await searchChunkedSourceBounded(
        source,
        'needle',
        startOffset: 0,
        maxScanBytes: 10,
        windowBytes: 16,
      );
      expect(first.matchOffset, isNull);
      expect(first.reachedLimit, isTrue);

      // Resuming from nextOffset finds the match.
      final resumed = await searchChunkedSourceBounded(
        source,
        'needle',
        startOffset: first.nextOffset,
        maxScanBytes: 20,
        windowBytes: 4,
      );
      expect(resumed.matchOffset, 12);

      // Wrapped search crossing origin (origin=15 inside NEEDLE at 12..18).
      final wrapped = await searchChunkedSourceBounded(
        source,
        'needle',
        startOffset: 0,
        endOffset: 24,
        maxMatchStart: 15,
      );
      expect(wrapped.matchOffset, 12);

      // Match starting at >= maxMatchStart is excluded.
      final excluded = await searchChunkedSourceBounded(
        source,
        'needle',
        startOffset: 0,
        endOffset: 24,
        maxMatchStart: 12,
      );
      expect(excluded.matchOffset, isNull);
      await source.close();

      // Tiny scan budget smaller than carry retains candidate starts (e.g.
      // multi-byte UTF-8 character split at byte 3 of "xxxéz").
      final utf8Data = Uint8List.fromList(utf8.encode('xxxéz'));
      final utf8Source = BackendChunkedFileSource(
        backend: _FakeReadBackend(utf8Data),
        remotePath: '/u',
        totalSize: utf8Data.length,
      );
      final pass1 = await searchChunkedSourceBounded(
        utf8Source,
        'é',
        startOffset: 0,
        maxScanBytes: 4,
      );
      expect(pass1.matchOffset, isNull);
      expect(pass1.reachedLimit, isTrue);
      expect(pass1.nextOffset, 1);

      final pass2 = await searchChunkedSourceBounded(
        utf8Source,
        'é',
        startOffset: pass1.nextOffset,
        maxScanBytes: 4,
      );
      expect(pass2.matchOffset, 3);

      // At a bounded endOffset (non-EOF), a trailing invalid/split lead byte is
      // decoded as U+FFFD rather than silently dropped.
      final badLead = Uint8List.fromList([0x61, 0x62, 0xC0, 0x63, 0x64]);
      final badLeadSource = BackendChunkedFileSource(
        backend: _FakeReadBackend(badLead),
        remotePath: '/bad',
        totalSize: badLead.length,
      );
      final fffdHit = await searchChunkedSourceBounded(
        badLeadSource,
        '\uFFFD',
        startOffset: 0,
        endOffset: 3,
      );
      expect(fffdHit.matchOffset, 2);
      await badLeadSource.close();
      await utf8Source.close();
    });

    test('decodeUtf8SliceWithMeta reports trailingTrimmed for split multi-byte char', () {
      // 'a' + 3-byte '€' (E2 82 AC) -> slice ends after 0xE2 (1 trailing byte)
      final full = Uint8List.fromList([0x61, 0xE2, 0x82, 0xAC, 0x62]);
      final meta = decodeUtf8SliceWithMeta(
        Uint8List.sublistView(full, 0, 2),
        offset: 0,
        totalSize: full.length,
      );
      expect(meta.text, 'a');
      expect(meta.leadingTrimmed, 0);
      expect(meta.trailingTrimmed, 1);
    });

    test('structured formatter escapes XML, preserves mixed content, CSV empty quoted row, HTML quoted >, and 512 KiB cap', () {
      final xmlRes = parseStructuredText(
        '<p title="a &quot;b&quot; &lt;c&gt;">before <b>mid &amp; &lt;1&gt;</b> after</p>',
        StructuredFormat.xml,
      );
      expect(xmlRes.error, isNull);
      expect(xmlRes.prettyText, contains('title="a &quot;b&quot; &lt;c&gt;"'));
      expect(xmlRes.prettyText, contains('before'));
      expect(xmlRes.prettyText, contains('mid &amp; &lt;1&gt;'));
      expect(xmlRes.prettyText, contains('after'));
      final childLabels = xmlRes.roots.first.children.map((c) => c.label).toList();
      expect(childLabels, containsAllInOrder(['@title', '#text', '<b>', '#text']));

      // CSV EOF quoted empty record is retained while trailing newline does not add extra row.
      expect(parseCsvRows('h\n""'), [
        ['h'],
        [''],
      ]);
      expect(parseCsvRows('h\n'), [
        ['h'],
      ]);
      expect(parseCsvRows(''), isEmpty);

      // HTML > inside quoted attribute, comments with apostrophes, and bare <
      // with apostrophes do not drop subsequent text.
      final htmlRes = parseStructuredText(
        '<html><body><!-- Don\'t edit --><div title="x > y">visible</div>'
        '<p>3 < 5 and it\'s ok</p><p>next</p></body></html>',
        StructuredFormat.html,
      );
      expect(htmlRes.html?.readableText, contains('visible'));
      expect(htmlRes.html?.readableText, contains("3 < 5 and it's ok"));
      expect(htmlRes.html?.readableText, contains('next'));

      // XML element with attributes and text (no child elements) keeps text in tree.
      final attrTextXml = parseStructuredText(
        '<item id="1">Hello</item>',
        StructuredFormat.xml,
      );
      expect(
        attrTextXml.roots.first.children.map((c) => '${c.label}:${c.value}'),
        ['@id:1', '#text:Hello'],
      );

      // JSON formatted output stays strictly within kStructuredMaxPrettyChars.
      final hugeKey = 'k' * (kStructuredMaxPrettyChars + 100);
      final bigJson = parseStructuredText('{"$hugeKey":1}', StructuredFormat.json);
      expect(bigJson.truncated, isTrue);
      expect(bigJson.prettyText!.length, lessThanOrEqualTo(kStructuredMaxPrettyChars));
    });

    test('isLikelyUtf8Text only trims valid incomplete UTF-8 suffixes when truncated', () {
      // Valid incomplete 3-byte sequence (first 2 bytes of '你': E4 BD A0)
      expect(
        isLikelyUtf8Text(Uint8List.fromList([0x61, 0xE4, 0xBD]), truncated: true),
        isTrue,
      );
      // Invalid trailing byte 0xFF must be rejected even when truncated.
      expect(
        isLikelyUtf8Text(Uint8List.fromList([0x61, 0xFF]), truncated: true),
        isFalse,
      );
      // Stray continuation byte 0x80 and UTF-16 surrogate prefix ED A0 must be rejected.
      expect(
        isLikelyUtf8Text(Uint8List.fromList([0x61, 0x80]), truncated: true),
        isFalse,
      );
      expect(
        isLikelyUtf8Text(Uint8List.fromList([0x61, 0xED, 0xA0]), truncated: true),
        isFalse,
      );
    });

    test('YAML parser rejects collection/alias mapping keys while keeping scalar-key YAML', () {
      const bomb = '''
a: &a [1, 2]
b: &b [*a, *a]
? *b
: 1
''';
      expect(parseStructuredText(bomb, StructuredFormat.yaml).error, isNotNull);
      // Apostrophe in earlier plain scalar must not bypass collection-key check.
      const apostropheBypass = '''
note: Don't worry
a: &a [1, 2]
b: &b [*a, *a]
? *b
: 1
''';
      expect(
        parseStructuredText(apostropheBypass, StructuredFormat.yaml).error,
        isNotNull,
      );
      // Sequence-in-mapping block scalar must not hide sibling collection key.
      const seqBlockBypass = '''
- a: &a [1, 2]
  b: &b [*a, *a]
  s: |
    ok
  ? *b
  : 1
''';
      expect(
        parseStructuredText(seqBlockBypass, StructuredFormat.yaml).error,
        isNotNull,
      );
      // Multiline flow alias/collection key must be rejected.
      expect(
        parseStructuredText('a: &a [1, 2]\n{ *a\n : 1 }\n', StructuredFormat.yaml).error,
        isNotNull,
      );
      expect(parseStructuredText('[1, 2]: val\n', StructuredFormat.yaml).error, isNotNull);
      expect(parseStructuredText('{a: 1}: val\n', StructuredFormat.yaml).error, isNotNull);
      expect(
        parseStructuredText('a: &a [1, 2]\n*a: 1\n', StructuredFormat.yaml).error,
        isNotNull,
      );

      // Scalar-key YAML containing `?`, apostrophes, `${HOST}:${PORT}`,
      // scalar alias keys, and anchors as values must all parse cleanly.
      const validYaml = '''
note: Don't stop
sql: SELECT id FROM users WHERE name = ?
cmd: run [\${HOST}:\${PORT}]
defaults: &def
  url: https://example.com/?a=1&b=2
  items: [1, 2, 3]
  script: |
    ? not a key
    [1, 2]: not a key
keyRef: &k scalar_key
*k : scalar_alias_value
service:
  <<: *def
  name: api
''';
      final ok = parseStructuredText(validYaml, StructuredFormat.yaml);
      expect(ok.error, isNull);
      expect(
        ok.roots.map((n) => n.label),
        containsAll(['note', 'sql', 'cmd', 'defaults', 'scalar_key', 'service']),
      );
    });

    test('XML preserves whitespace under xml:space="preserve" and HTML handles whitespace closing tags and optional </head>', () {
      final xmlRes = parseStructuredText(
        '<root xml:space="preserve"><child>  keep  </child>'
        '<p>Hello <b>world</b>!</p>'
        '<def xml:space="default">  trim  </def></root>',
        StructuredFormat.xml,
      );
      expect(xmlRes.error, isNull);
      expect(xmlRes.prettyText, contains('<child>  keep  </child>'));
      expect(xmlRes.prettyText, contains('<p>Hello <b>world</b>!</p>'));
      expect(xmlRes.prettyText, contains('<def xml:space="default">trim</def>'));

      // `<head>` containing `<script>`/`<title>`/comments/attributes with `<body>`
      // plus Turkish `İ` (U+0130) and `<titlebar>` must not leak head content.
      final htmlRes = parseStructuredText(
        '<html><head><titlebar>ignored</titlebar><title>Using <body> tags</title >'
        '<!-- <body> --><meta content="About <body>">'
        '<script>var tpl = "<body>js</body>";</script >'
        '<body><p>İstanbul Body Text</p></body></html>',
        StructuredFormat.html,
      );
      expect(htmlRes.html?.title, 'Using <body> tags');
      expect(htmlRes.html?.readableText, 'İstanbul Body Text');
    });
  });
}

final class _FakeReadBackend implements FileBackend {
  _FakeReadBackend(this.data);

  final Uint8List data;
  int? lastOffset;
  int emittedChunks = 0;

  @override
  FileBackendTraits get traits => const FileBackendTraits();

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    lastOffset = offset;
    emittedChunks = 0;
    for (var i = offset; i < data.length; i += 16) {
      final end = i + 16 < data.length ? i + 16 : data.length;
      emittedChunks++;
      yield Uint8List.sublistView(data, i, end);
    }
  }

  @override
  Future<void> chmod(String path, int mode) async {}
  @override
  Future<void> close() async {}
  @override
  Future<List<FileEntry>> list(String path) async => const [];
  @override
  Future<void> mkdir(String path) async {}
  @override
  Future<List<String>> reachableRoots() async => const [];
  @override
  Future<void> remove(String path, {bool recursive = false}) async {}
  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {}
  @override
  Future<String> resolvePath(String path) async => path;
  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async => null;
  @override
  FileBackend withoutEscalation() => this;
  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {}
}
