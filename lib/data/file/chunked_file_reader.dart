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

/// Decodes a mid-file UTF-8 byte slice safely, returning the decoded text along
/// with the leading orphaned continuation byte count and trailing incomplete
/// multi-byte character byte count trimmed from the slice.
({String text, int leadingTrimmed, int trailingTrimmed})
decodeUtf8SliceWithMeta(
  Uint8List bytes, {
  required int offset,
  required int totalSize,
}) {
  if (bytes.isEmpty) return (text: '', leadingTrimmed: 0, trailingTrimmed: 0);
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

  final trailingTrimmed = bytes.length - end;
  if (start >= end) {
    return (
      text: '',
      leadingTrimmed: start,
      trailingTrimmed: trailingTrimmed,
    );
  }
  final view = start == 0 && end == bytes.length
      ? bytes
      : Uint8List.sublistView(bytes, start, end);
  return (
    text: utf8.decode(view, allowMalformed: true),
    leadingTrimmed: start,
    trailingTrimmed: trailingTrimmed,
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
/// match of [query], scanning at most [maxScanBytes] bytes (and never reading
/// past [endOffset] when provided). When [maxScanBytes] is smaller than the
/// UTF-8 byte length of [query], at least `queryBytes.length` bytes are read so
/// a single candidate match can still be tested while guaranteeing forward
/// progress on resume.
///
/// When [maxMatchStart] is provided, only matches whose starting byte offset is
/// strictly less than [maxMatchStart] are accepted (allowing wrapped searches
/// to read past the wrap boundary to match strings crossing it).
Future<ChunkedSearchResult> searchChunkedSourceBounded(
  ChunkedFileSource source,
  String query, {
  int startOffset = 0,
  int? endOffset,
  int? maxMatchStart,
  int maxScanBytes = 4 * 1024 * 1024,
  int windowBytes = FilePreviewLimits.textChunkBytes,
}) async {
  final limitEnd = endOffset != null && endOffset < source.totalSize
      ? endOffset
      : source.totalSize;
  if (query.isEmpty ||
      startOffset >= limitEnd ||
      (maxMatchStart != null && startOffset >= maxMatchStart) ||
      maxScanBytes <= 0) {
    return ChunkedSearchResult(
      matchOffset: null,
      nextOffset: startOffset,
      reachedLimit: false,
      reachedEof: true,
    );
  }
  final queryBytes = Uint8List.fromList(utf8.encode(query));
  final effectiveBudget =
      maxScanBytes < queryBytes.length ? queryBytes.length : maxScanBytes;
  final isAscii = queryBytes.every((b) => b < 0x80);
  final asciiNeedle = isAscii
      ? Uint8List.fromList(queryBytes.map(_asciiLower).toList())
      : null;
  final kmpLps = asciiNeedle != null ? _buildKmpLps(asciiNeedle) : null;
  final overlap = isAscii ? queryBytes.length - 1 : queryBytes.length + 3;
  final effectiveWindow = windowBytes > overlap ? windowBytes : overlap + 1;

  var readPos = startOffset;
  var scanned = 0;
  var carry = Uint8List(0);

  while (readPos < limitEnd && scanned < effectiveBudget) {
    final remaining = limitEnd - readPos;
    final budgetLeft = effectiveBudget - scanned;
    var toRead = remaining < effectiveWindow ? remaining : effectiveWindow;
    if (toRead > budgetLeft) toRead = budgetLeft;
    if (toRead <= 0) break;

    final fresh = await source.readSlice(readPos, toRead);
    if (fresh.isEmpty) {
      return ChunkedSearchResult(
        matchOffset: null,
        nextOffset: readPos,
        reachedLimit: false,
        reachedEof: true,
      );
    }

    final windowOffset = readPos - carry.length;
    final Uint8List window;
    if (carry.isEmpty) {
      window = fresh;
    } else {
      window = Uint8List(carry.length + fresh.length)
        ..setRange(0, carry.length, carry)
        ..setRange(carry.length, carry.length + fresh.length, fresh);
    }

    final deferTrailingIncomplete =
        readPos + fresh.length < limitEnd &&
        (maxMatchStart == null || readPos + fresh.length - overlap < maxMatchStart);
    final hit = asciiNeedle != null
        ? _indexOfAsciiIgnoreCaseKmp(window, asciiNeedle, kmpLps!)
        : _indexOfUtf8IgnoreCase(
            window,
            query,
            offset: windowOffset,
            totalSize: source.totalSize,
            deferTrailingIncomplete: deferTrailingIncomplete,
          );
    if (hit >= 0) {
      final offset = windowOffset + hit;
      if (maxMatchStart != null && offset >= maxMatchStart) {
        return ChunkedSearchResult(
          matchOffset: null,
          nextOffset: maxMatchStart,
          reachedLimit: false,
          reachedEof: true,
        );
      }
      return ChunkedSearchResult(
        matchOffset: offset,
        nextOffset: offset + 1,
        reachedLimit: false,
        reachedEof: false,
      );
    }

    readPos += fresh.length;
    scanned += fresh.length;

    if (readPos >= limitEnd ||
        (maxMatchStart != null && readPos - overlap >= maxMatchStart)) {
      return ChunkedSearchResult(
        matchOffset: null,
        nextOffset: maxMatchStart != null && maxMatchStart < limitEnd
            ? maxMatchStart
            : limitEnd,
        reachedLimit: false,
        reachedEof: true,
      );
    }

    if (overlap > 0) {
      final keep = window.length < overlap ? window.length : overlap;
      carry = Uint8List.fromList(
        window.sublist(window.length - keep, window.length),
      );
    }
  }

  // Rewind nextOffset by the carried overlap so resuming from nextOffset can
  // still find matches split across the scan-budget boundary. When the budget
  // is smaller than the carry, advance to `startOffset + 1` (clamped to
  // `readPos`) so candidate starts inside the carry are preserved while still
  // guaranteeing forward progress.
  final minNext = startOffset + 1 < readPos ? startOffset + 1 : readPos;
  final candidateResume = readPos - carry.length;
  final resumeOffset = candidateResume > minNext ? candidateResume : minNext;
  return ChunkedSearchResult(
    matchOffset: null,
    nextOffset: resumeOffset,
    reachedLimit: readPos < limitEnd,
    reachedEof: readPos >= limitEnd,
  );
}

/// Searches forward from [startOffset] in [source] for a case-insensitive
/// match of [query], scanning at most [maxScanBytes] bytes.
///
/// Uses exact byte-level ASCII matching (KMP) for ASCII queries (avoiding
/// malformed UTF-8 expansion or case-folding length drift) and exact UTF-8
/// byte-offset tracking for non-ASCII queries.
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

List<int> _buildKmpLps(Uint8List needle) {
  final lps = List<int>.filled(needle.length, 0);
  var len = 0;
  var i = 1;
  while (i < needle.length) {
    if (needle[i] == needle[len]) {
      len++;
      lps[i] = len;
      i++;
    } else if (len != 0) {
      len = lps[len - 1];
    } else {
      lps[i] = 0;
      i++;
    }
  }
  return lps;
}

int _indexOfAsciiIgnoreCaseKmp(
  Uint8List haystack,
  Uint8List needleLower,
  List<int> lps,
) {
  final nLen = needleLower.length;
  if (nLen == 0) return 0;
  if (haystack.length < nLen) return -1;
  var i = 0;
  var j = 0;
  while (i < haystack.length) {
    if (_asciiLower(haystack[i]) == needleLower[j]) {
      i++;
      j++;
      if (j == nLen) return i - j;
    } else if (j != 0) {
      j = lps[j - 1];
    } else {
      i++;
    }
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
  required bool deferTrailingIncomplete,
}) {
  final needle = query.toLowerCase();
  final meta = decodeUtf8SliceWithMeta(
    bytes,
    offset: offset,
    totalSize: totalSize,
  );
  // Walk original bytes & decoded UTF-8 runes in lockstep so neither leading
  // trimmed bytes, malformed sequences, nor Unicode case-folding length changes
  // can drift the reported byte offset. Exclude incomplete trailing UTF-8 bytes
  // only when another window follows so they remain in `carry`; at actual EOF
  // or the bounded search end, decode them so invalid/split leads can match
  // `\uFFFD`.
  final startByte = meta.leadingTrimmed;
  final endByte = deferTrailingIncomplete
      ? bytes.length - meta.trailingTrimmed
      : bytes.length;
  final byteOffsets = <int>[];
  final lowered = StringBuffer();

  var bytePos = startByte;
  while (bytePos < endByte) {
    final b = bytes[bytePos];
    var step = 1;
    String ch;
    if (b < 0x80) {
      ch = String.fromCharCode(b);
    } else {
      final expected = _utf8CharLen(b);
      if (expected > 1 && bytePos + expected <= endByte) {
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
