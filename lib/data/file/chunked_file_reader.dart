import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/model/file/file_backend.dart';

/// Random-access byte source backing the chunked large-file & hex viewer.
abstract interface class ChunkedFileSource {
  /// Total byte length of the file.
  int get totalSize;

  /// Whether seeking to arbitrary offsets (e.g. Tail / Jump) is fast.
  bool get supportsRandomAccess;

  /// Reads up to [length] bytes starting at [offset].
  Future<Uint8List> readSlice(int offset, int length);

  /// Releases any underlying file handles or active remote streams.
  Future<void> close();
}

/// Chunked source backed by a local file via [RandomAccessFile].
final class LocalChunkedFileSource implements ChunkedFileSource {
  LocalChunkedFileSource(this.path, this.totalSize);

  final String path;

  @override
  final int totalSize;

  @override
  bool get supportsRandomAccess => true;

  RandomAccessFile? _raf;
  var _closed = false;
  Future<void> _serial = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serial = _serial.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  @override
  Future<Uint8List> readSlice(int offset, int length) {
    if (offset >= totalSize || length <= 0) return Future.value(Uint8List(0));
    return _enqueue(() async {
      if (_closed) return Uint8List(0);
      final raf = _raf ??= await File(path).open(mode: FileMode.read);
      await raf.setPosition(offset);
      final toRead = offset + length > totalSize ? totalSize - offset : length;
      return raf.read(toRead);
    });
  }

  @override
  Future<void> close() {
    _closed = true;
    return _enqueue(() async {
      final raf = _raf;
      _raf = null;
      if (raf != null) await raf.close();
    });
  }
}

/// Chunked source backed by a remote [FileBackend] (`SftpFileBackend`,
/// `MonitorFileBackend`, etc.) using `read(path, offset:)`.
final class BackendChunkedFileSource implements ChunkedFileSource {
  BackendChunkedFileSource({
    required this.backend,
    required this.remotePath,
    required this.totalSize,
    this.supportsRandomAccess = true,
  });

  final FileBackend backend;
  final String remotePath;

  @override
  final int totalSize;

  @override
  final bool supportsRandomAccess;

  var _closed = false;
  final _active = <StreamSubscription<List<int>>, Completer<Uint8List>>{};

  @override
  Future<Uint8List> readSlice(int offset, int length) async {
    if (_closed || offset >= totalSize || length <= 0) return Uint8List(0);
    final builder = BytesBuilder(copy: false);
    final completer = Completer<Uint8List>();
    late final StreamSubscription<List<int>> sub;

    void finishOk(Uint8List bytes) {
      _active.remove(sub);
      if (!completer.isCompleted) completer.complete(bytes);
    }

    sub = backend
        .read(remotePath, offset: offset)
        .listen(
          (chunk) {
            if (_closed || completer.isCompleted) return;
            final remaining = length - builder.length;
            if (chunk.length >= remaining) {
              builder.add(
                chunk.length == remaining
                    ? chunk
                    : chunk.sublist(0, remaining),
              );
              finishOk(builder.takeBytes());
              sub.cancel().ignore();
            } else {
              builder.add(chunk);
            }
          },
          onError: (Object e, StackTrace s) {
            _active.remove(sub);
            if (!completer.isCompleted) completer.completeError(e, s);
          },
          onDone: () => finishOk(builder.takeBytes()),
          cancelOnError: true,
        );
    _active[sub] = completer;
    return completer.future;
  }

  @override
  Future<void> close() async {
    _closed = true;
    final entries = _active.entries.toList();
    _active.clear();
    for (final entry in entries) {
      if (!entry.value.isCompleted) entry.value.complete(Uint8List(0));
      entry.key.cancel().ignore();
    }
  }
}

/// Decodes a mid-file UTF-8 byte slice safely, returning both the decoded text
/// and the number of leading orphaned continuation bytes skipped.
({String text, int leadingTrimmed}) decodeUtf8SliceWithMeta(
  Uint8List bytes, {
  required int offset,
  required int totalSize,
}) {
  if (bytes.isEmpty) return (text: '', leadingTrimmed: 0);
  var start = 0;
  var end = bytes.length;

  // Skip up to 3 orphaned UTF-8 continuation bytes (10xxxxxx) at the start of
  // a non-zero offset slice.
  if (offset > 0) {
    while (start < end && start < 3 && (bytes[start] & 0xC0) == 0x80) {
      start++;
    }
  }

  // Trim an incomplete multi-byte UTF-8 character cut off at the end of a
  // non-EOF slice.
  if (offset + bytes.length < totalSize && end > start) {
    var probe = end - 1;
    var continuations = 0;
    while (probe >= start &&
        continuations < 3 &&
        (bytes[probe] & 0xC0) == 0x80) {
      continuations++;
      probe--;
    }
    if (probe >= start) {
      final lead = bytes[probe];
      final expected = _utf8CharLen(lead);
      if (expected > 1 && end - probe < expected) {
        end = probe;
      }
    }
  }

  if (start >= end) return (text: '', leadingTrimmed: start);
  final view = start == 0 && end == bytes.length
      ? bytes
      : Uint8List.sublistView(bytes, start, end);
  return (
    text: utf8.decode(view, allowMalformed: true),
    leadingTrimmed: start,
  );
}

/// Decodes a mid-file UTF-8 byte slice safely.
String decodeUtf8Slice(
  Uint8List bytes, {
  required int offset,
  required int totalSize,
}) => decodeUtf8SliceWithMeta(
  bytes,
  offset: offset,
  totalSize: totalSize,
).text;

int _utf8CharLen(int leadByte) {
  if ((leadByte & 0x80) == 0) return 1;
  if ((leadByte & 0xE0) == 0xC0) return 2;
  if ((leadByte & 0xF0) == 0xE0) return 3;
  if ((leadByte & 0xF8) == 0xF0) return 4;
  return 1;
}

/// Formats [bytes] as lines of a classic 16-byte-per-line hex + ASCII dump
/// starting at [baseOffset].
List<String> formatHexDumpLines(
  Uint8List bytes, {
  int baseOffset = 0,
  int bytesPerLine = 16,
}) {
  if (bytes.isEmpty) return const [];
  final lines = <String>[];
  final addrWidth = (baseOffset + bytes.length) > 0xFFFFFFFF ? 12 : 8;
  final buf = StringBuffer();

  for (var i = 0; i < bytes.length; i += bytesPerLine) {
    buf.clear();
    buf.write((baseOffset + i).toRadixString(16).padLeft(addrWidth, '0'));
    buf.write('  ');

    final lineEnd = i + bytesPerLine < bytes.length
        ? i + bytesPerLine
        : bytes.length;
    for (var j = 0; j < bytesPerLine; j++) {
      if (j == 8) buf.write(' ');
      if (i + j < lineEnd) {
        buf.write(bytes[i + j].toRadixString(16).padLeft(2, '0'));
        buf.write(' ');
      } else {
        buf.write('   ');
      }
    }

    buf.write(' |');
    for (var j = i; j < lineEnd; j++) {
      final b = bytes[j];
      buf.writeCharCode(b >= 0x20 && b <= 0x7E ? b : 0x2E /* . */);
    }
    buf.write('|');
    lines.add(buf.toString());
  }

  return lines;
}

/// Formats [bytes] as a single multi-line hex + ASCII dump string.
String formatHexDump(
  Uint8List bytes, {
  int baseOffset = 0,
  int bytesPerLine = 16,
}) => formatHexDumpLines(
  bytes,
  baseOffset: baseOffset,
  bytesPerLine: bytesPerLine,
).join('\n');

/// Result of a bounded forward search over a [ChunkedFileSource].
final class ChunkedSearchResult {
  const ChunkedSearchResult({
    required this.matchOffset,
    required this.nextOffset,
    required this.reachedLimit,
    required this.reachedEof,
  });

  /// Byte offset of the match if found within the scan budget, else `null`.
  final int? matchOffset;

  /// Byte offset where the next resumed search should continue.
  final int nextOffset;

  /// `true` when scanning stopped because `maxScanBytes` was reached before EOF.
  final bool reachedLimit;

  /// `true` when scanning reached `source.totalSize` (or the caller's end bound).
  final bool reachedEof;
}

/// Searches forward from [startOffset] in [source] for a case-insensitive
/// match of [query], scanning at most [maxScanBytes] bytes (and never past
/// [endOffset] when provided).
Future<ChunkedSearchResult> searchChunkedSourceBounded(
  ChunkedFileSource source,
  String query, {
  int startOffset = 0,
  int? endOffset,
  int maxScanBytes = 4 * 1024 * 1024,
  int windowBytes = FilePreviewLimits.textChunkBytes,
}) async {
  final limitEnd = endOffset != null && endOffset < source.totalSize
      ? endOffset
      : source.totalSize;
  if (query.isEmpty || startOffset >= limitEnd) {
    return ChunkedSearchResult(
      matchOffset: null,
      nextOffset: startOffset,
      reachedLimit: false,
      reachedEof: true,
    );
  }
  final queryBytes = Uint8List.fromList(utf8.encode(query));
  final isAscii = queryBytes.every((b) => b < 0x80);
  final asciiNeedle = isAscii
      ? Uint8List.fromList(queryBytes.map(_asciiLower).toList())
      : null;
  final overlap = queryBytes.length + 4;
  var cursor = startOffset;
  var scanned = 0;

  while (cursor < limitEnd && scanned < maxScanBytes) {
    final remaining = limitEnd - cursor;
    final toRead = remaining < windowBytes ? remaining : windowBytes;
    final bytes = await source.readSlice(cursor, toRead);
    if (bytes.isEmpty) {
      return ChunkedSearchResult(
        matchOffset: null,
        nextOffset: cursor,
        reachedLimit: false,
        reachedEof: true,
      );
    }

    if (asciiNeedle != null) {
      final hit = _indexOfAsciiIgnoreCase(bytes, asciiNeedle);
      if (hit >= 0) {
        final offset = cursor + hit;
        return ChunkedSearchResult(
          matchOffset: offset,
          nextOffset: offset + 1,
          reachedLimit: false,
          reachedEof: false,
        );
      }
    } else {
      final hit = _indexOfUtf8IgnoreCase(
        bytes,
        query,
        offset: cursor,
        totalSize: source.totalSize,
      );
      if (hit >= 0) {
        final offset = cursor + hit;
        return ChunkedSearchResult(
          matchOffset: offset,
          nextOffset: offset + 1,
          reachedLimit: false,
          reachedEof: false,
        );
      }
    }

    scanned += bytes.length;
    if (cursor + bytes.length >= limitEnd) {
      return ChunkedSearchResult(
        matchOffset: null,
        nextOffset: limitEnd,
        reachedLimit: false,
        reachedEof: true,
      );
    }
    final step = bytes.length > overlap ? bytes.length - overlap : bytes.length;
    cursor += step;
  }
  return ChunkedSearchResult(
    matchOffset: null,
    nextOffset: cursor,
    reachedLimit: cursor < limitEnd,
    reachedEof: cursor >= limitEnd,
  );
}

/// Searches forward from [startOffset] in [source] for a case-insensitive
/// match of [query], scanning at most [maxScanBytes] bytes.
///
/// Uses exact byte-level ASCII matching for ASCII queries (avoiding malformed
/// UTF-8 expansion or case-folding length drift) and exact UTF-8 byte-offset
/// tracking for non-ASCII queries.
Future<int?> searchChunkedSource(
  ChunkedFileSource source,
  String query, {
  int startOffset = 0,
  int maxScanBytes = 4 * 1024 * 1024,
  int windowBytes = FilePreviewLimits.textChunkBytes,
}) async {
  final res = await searchChunkedSourceBounded(
    source,
    query,
    startOffset: startOffset,
    maxScanBytes: maxScanBytes,
    windowBytes: windowBytes,
  );
  return res.matchOffset;
}

int _asciiLower(int b) => (b >= 0x41 && b <= 0x5A) ? b + 32 : b;

int _indexOfAsciiIgnoreCase(Uint8List haystack, Uint8List needleLower) {
  final nLen = needleLower.length;
  final limit = haystack.length - nLen;
  if (limit < 0) return -1;
  final first = needleLower[0];
  for (var i = 0; i <= limit; i++) {
    if (_asciiLower(haystack[i]) != first) continue;
    var matched = true;
    for (var j = 1; j < nLen; j++) {
      if (_asciiLower(haystack[i + j]) != needleLower[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}

/// Finds [query] case-insensitively inside UTF-8 [bytes], returning the exact
/// starting byte index within [bytes], or `-1` if not found.
int _indexOfUtf8IgnoreCase(
  Uint8List bytes,
  String query, {
  required int offset,
  required int totalSize,
}) {
  final needle = query.toLowerCase();
  final meta = decodeUtf8SliceWithMeta(
    bytes,
    offset: offset,
    totalSize: totalSize,
  );
  // Walk original bytes & decoded UTF-8 runes in lockstep so neither leading
  // trimmed bytes, malformed sequences, nor Unicode case-folding length changes
  // can drift the reported byte offset.
  final startByte = meta.leadingTrimmed;
  final byteOffsets = <int>[];
  final lowered = StringBuffer();

  var bytePos = startByte;
  while (bytePos < bytes.length) {
    final b = bytes[bytePos];
    var step = 1;
    String ch;
    if (b < 0x80) {
      ch = String.fromCharCode(b);
    } else {
      final expected = _utf8CharLen(b);
      if (expected > 1 && bytePos + expected <= bytes.length) {
        try {
          ch = utf8.decode(
            Uint8List.sublistView(bytes, bytePos, bytePos + expected),
            allowMalformed: false,
          );
          step = expected;
        } on FormatException {
          ch = '\uFFFD';
        }
      } else {
        ch = '\uFFFD';
      }
    }
    final low = ch.toLowerCase();
    for (var k = 0; k < low.length; k++) {
      byteOffsets.add(bytePos);
    }
    lowered.write(low);
    bytePos += step;
  }

  final idx = lowered.toString().indexOf(needle);
  if (idx < 0 || idx >= byteOffsets.length) return -1;
  return byteOffsets[idx];
}
