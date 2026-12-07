import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:server_box/data/file/file_preview.dart';

/// Maximum archive entries returned in a read-only preview listing.
const kArchiveMaxEntries = 5000;

/// Maximum decompressed bytes permitted when expanding compressed streams
/// (`.gz`, `.tar.gz`, `.bz2`, `.tar.bz2`, `.xz`, `.tar.xz`, or summed
/// uncompressed sizes) to protect against decompression bombs.
const kArchiveMaxDecompressedBytes = 64 * 1024 * 1024;

const _kMaxSafeInt = 0x7FFFFFFFFFFFFFFF;

/// A single normalized entry inside an archive (read-only metadata only).
final class ArchiveEntryInfo {
  const ArchiveEntryInfo({
    required this.path,
    required this.isDir,
    required this.size,
    this.compressedSize,
    this.modified,
    this.hasTraversal = false,
  });

  /// Normalized POSIX path relative to the archive root (no leading `/`).
  final String path;
  final bool isDir;
  final int size;
  final int? compressedSize;
  final DateTime? modified;

  /// True when the raw archive entry contained `..` segments or absolute roots.
  final bool hasTraversal;
}

/// Result of inspecting an archive file in read-only mode.
final class ArchiveInspectResult {
  const ArchiveInspectResult({
    required this.format,
    required this.entries,
    required this.totalEntries,
    required this.totalUncompressedBytes,
    this.truncated = false,
    this.guardWarning,
    this.error,
  });

  final String format;
  final List<ArchiveEntryInfo> entries;
  final int totalEntries;
  final int totalUncompressedBytes;
  final bool truncated;
  final String? guardWarning;
  final String? error;
}

/// Request payload for `compute(inspectArchiveFile, ...)`.
final class ArchiveInspectRequest {
  const ArchiveInspectRequest({
    required this.path,
    required this.name,
    this.maxInputBytes = 50 * 1024 * 1024,
    this.maxEntries = kArchiveMaxEntries,
    this.maxDecompressedBytes = kArchiveMaxDecompressedBytes,
  });

  final String path;
  final String name;
  final int maxInputBytes;
  final int maxEntries;
  final int maxDecompressedBytes;
}

/// Top-level isolate entry point that inspects an archive file safely without
/// extracting anything to disk, bounding the input read to [ArchiveInspectRequest.maxInputBytes].
ArchiveInspectResult inspectArchiveFile(ArchiveInspectRequest req) {
  try {
    final bytes = readFileBytesBoundedSync(req.path, req.maxInputBytes);
    if (bytes == null) {
      return ArchiveInspectResult(
        format: 'archive',
        entries: const [],
        totalEntries: 0,
        totalUncompressedBytes: 0,
        error: 'Archive exceeds ${req.maxInputBytes} bytes preview limit.',
      );
    }
    return inspectArchiveBytes(
      bytes,
      name: req.name,
      maxEntries: req.maxEntries,
      maxDecompressedBytes: req.maxDecompressedBytes,
    );
  } catch (e) {
    return ArchiveInspectResult(
      format: 'archive',
      entries: const [],
      totalEntries: 0,
      totalUncompressedBytes: 0,
      error: '$e',
    );
  }
}

/// Inspects raw archive [bytes] in memory with streaming entry caps,
/// decompression-bomb limits, overflow protection, and path-traversal flags.
ArchiveInspectResult inspectArchiveBytes(
  Uint8List bytes, {
  required String name,
  int maxEntries = kArchiveMaxEntries,
  int maxDecompressedBytes = kArchiveMaxDecompressedBytes,
}) {
  final lower = name.toLowerCase();
  try {
    if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
      final tarBytes = _boundedGzipDecode(bytes, maxDecompressedBytes);
      return _decodeTar(
        tarBytes,
        format: 'tar.gz',
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    if (lower.endsWith('.tar.bz2') || lower.endsWith('.tbz2')) {
      final tarBytes = _boundedBzip2Decode(bytes, maxDecompressedBytes);
      return _decodeTar(
        tarBytes,
        format: 'tar.bz2',
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    if (lower.endsWith('.tar.xz') || lower.endsWith('.txz')) {
      final tarBytes = _boundedXzDecode(bytes, maxDecompressedBytes);
      return _decodeTar(
        tarBytes,
        format: 'tar.xz',
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    if (lower.endsWith('.tar')) {
      return _decodeTar(
        bytes,
        format: 'tar',
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    if (lower.endsWith('.gz')) {
      final decoded = _boundedGzipDecode(bytes, maxDecompressedBytes);
      if (_looksLikeTar(decoded)) {
        return _decodeTar(
          decoded,
          format: 'tar.gz',
          maxEntries: maxEntries,
          maxDecompressedBytes: maxDecompressedBytes,
        );
      }
      final innerName =
          name.length > 3 ? name.substring(0, name.length - 3) : '$name.out';
      return ArchiveInspectResult(
        format: 'gzip',
        entries: [
          ArchiveEntryInfo(
            path: _normalizeEntryPath(innerName).$1,
            isDir: false,
            size: decoded.length,
            compressedSize: bytes.length,
          ),
        ],
        totalEntries: 1,
        totalUncompressedBytes: decoded.length,
      );
    }
    if (lower.endsWith('.bz2')) {
      final decoded = _boundedBzip2Decode(bytes, maxDecompressedBytes);
      if (_looksLikeTar(decoded)) {
        return _decodeTar(
          decoded,
          format: 'tar.bz2',
          maxEntries: maxEntries,
          maxDecompressedBytes: maxDecompressedBytes,
        );
      }
      final innerName =
          name.length > 4 ? name.substring(0, name.length - 4) : '$name.out';
      return ArchiveInspectResult(
        format: 'bzip2',
        entries: [
          ArchiveEntryInfo(
            path: _normalizeEntryPath(innerName).$1,
            isDir: false,
            size: decoded.length,
            compressedSize: bytes.length,
          ),
        ],
        totalEntries: 1,
        totalUncompressedBytes: decoded.length,
      );
    }
    if (lower.endsWith('.xz')) {
      final decoded = _boundedXzDecode(bytes, maxDecompressedBytes);
      if (_looksLikeTar(decoded)) {
        return _decodeTar(
          decoded,
          format: 'tar.xz',
          maxEntries: maxEntries,
          maxDecompressedBytes: maxDecompressedBytes,
        );
      }
      final innerName =
          name.length > 3 ? name.substring(0, name.length - 3) : '$name.out';
      return ArchiveInspectResult(
        format: 'xz',
        entries: [
          ArchiveEntryInfo(
            path: _normalizeEntryPath(innerName).$1,
            isDir: false,
            size: decoded.length,
            compressedSize: bytes.length,
          ),
        ],
        totalEntries: 1,
        totalUncompressedBytes: decoded.length,
      );
    }
    if (lower.endsWith('.zip') ||
        lower.endsWith('.jar') ||
        lower.endsWith('.apk') ||
        lower.endsWith('.whl') ||
        lower.endsWith('.fsbt') ||
        _looksLikeZip(bytes)) {
      return _decodeZip(
        bytes,
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    if (_looksLikeGzip(bytes)) {
      final decoded = _boundedGzipDecode(bytes, maxDecompressedBytes);
      if (_looksLikeTar(decoded)) {
        return _decodeTar(
          decoded,
          format: 'tar.gz',
          maxEntries: maxEntries,
          maxDecompressedBytes: maxDecompressedBytes,
        );
      }
      return ArchiveInspectResult(
        format: 'gzip',
        entries: [
          ArchiveEntryInfo(
            path: _normalizeEntryPath(name).$1,
            isDir: false,
            size: decoded.length,
            compressedSize: bytes.length,
          ),
        ],
        totalEntries: 1,
        totalUncompressedBytes: decoded.length,
      );
    }
    if (_looksLikeTar(bytes)) {
      return _decodeTar(
        bytes,
        format: 'tar',
        maxEntries: maxEntries,
        maxDecompressedBytes: maxDecompressedBytes,
      );
    }
    return ArchiveInspectResult(
      format: 'archive',
      entries: const [],
      totalEntries: 0,
      totalUncompressedBytes: 0,
      error: 'Unsupported archive format: $name',
    );
  } on _ArchiveBombException catch (e) {
    return ArchiveInspectResult(
      format: 'archive',
      entries: const [],
      totalEntries: 0,
      totalUncompressedBytes: 0,
      truncated: true,
      guardWarning: e.message,
    );
  } catch (e) {
    return ArchiveInspectResult(
      format: 'archive',
      entries: const [],
      totalEntries: 0,
      totalUncompressedBytes: 0,
      error: '$e',
    );
  }
}

ArchiveInspectResult _decodeZip(
  Uint8List bytes, {
  required int maxEntries,
  required int maxDecompressedBytes,
}) {
  // Stream central-directory headers without materializing all ZipFile objects
  // or decompressing payloads.
  final input = InputMemoryStream(bytes);
  final entries = <ArchiveEntryInfo>[];
  var totalEntries = 0;
  var totalUncompressed = 0;
  var truncated = false;
  String? warning;

  final directory = ZipDirectory();
  for (final header in directory.headers(input, verify: true, files: false)) {
    totalEntries++;
    final size = header.uncompressedSize < 0 ? 0 : header.uncompressedSize;
    totalUncompressed = _saturatingAdd(totalUncompressed, size);
    if (totalUncompressed > maxDecompressedBytes && warning == null) {
      warning =
          'Declared uncompressed size exceeds safety threshold (${maxDecompressedBytes ~/ (1024 * 1024)} MB)';
    }
    if (entries.length >= maxEntries) {
      truncated = true;
      continue;
    }
    final (normalized, traversal) = _normalizeEntryPath(header.filename);
    if (normalized.isEmpty) continue;
    final isDir =
        header.filename.endsWith('/') || header.filename.endsWith(r'\');
    entries.add(
      ArchiveEntryInfo(
        path: normalized,
        isDir: isDir,
        size: size,
        compressedSize: header.compressedSize,
        modified: _dosDateTime(
          header.lastModifiedFileDate,
          header.lastModifiedFileTime,
        ),
        hasTraversal: traversal,
      ),
    );
  }
  if (directory.filePosition < 0) {
    throw ArchiveException('Invalid or truncated ZIP archive');
  }

  return ArchiveInspectResult(
    format: 'zip',
    entries: entries,
    totalEntries: totalEntries,
    totalUncompressedBytes: totalUncompressed,
    truncated: truncated,
    guardWarning: warning,
  );
}

ArchiveInspectResult _decodeTar(
  Uint8List bytes, {
  required String format,
  required int maxEntries,
  required int maxDecompressedBytes,
}) {
  // Stream tar headers with checksum verification (`verify: true`) and without
  // keeping all entries or payloads in memory.
  final input = InputMemoryStream(bytes);
  final entries = <ArchiveEntryInfo>[];
  var totalEntries = 0;
  var totalUncompressed = 0;
  var truncated = false;
  String? warning;

  TarDecoder().decodeStream(
    input,
    verify: true,
    throwOnError: true,
    // `storeData: true` with `InputMemoryStream` only creates a zero-copy
    // slice reference so `file.size` is populated, while `keepEntries: false`
    // ensures entries are never accumulated in memory.
    storeData: true,
    keepEntries: false,
    callback: (file) {
      totalEntries++;
      final size = file.size < 0 ? 0 : file.size;
      totalUncompressed = _saturatingAdd(totalUncompressed, size);
      if (totalUncompressed > maxDecompressedBytes && warning == null) {
        warning =
            'Declared uncompressed size exceeds safety threshold (${maxDecompressedBytes ~/ (1024 * 1024)} MB)';
      }
      if (entries.length >= maxEntries) {
        truncated = true;
        return;
      }
      final (normalized, traversal) = _normalizeEntryPath(file.name);
      if (normalized.isEmpty) return;
      final isDir = file.isDirectory || file.name.endsWith('/');
      entries.add(
        ArchiveEntryInfo(
          path: normalized,
          isDir: isDir,
          size: size,
          modified: file.lastModTime > 0
              ? DateTime.fromMillisecondsSinceEpoch(
                  file.lastModTime * 1000,
                  isUtc: true,
                )
              : null,
          hasTraversal: traversal,
        ),
      );
    },
  );

  return ArchiveInspectResult(
    format: format,
    entries: entries,
    totalEntries: totalEntries,
    totalUncompressedBytes: totalUncompressed,
    truncated: truncated,
    guardWarning: warning,
  );
}

Uint8List _boundedGzipDecode(Uint8List bytes, int maxBytes) {
  final out = BytesBuilder(copy: false);
  final sink = _BoundedByteSink(out, maxBytes);
  final conv = GZipCodec().decoder.startChunkedConversion(sink);
  const chunkSize = 64 * 1024;
  for (var i = 0; i < bytes.length; i += chunkSize) {
    final end = i + chunkSize < bytes.length ? i + chunkSize : bytes.length;
    conv.add(Uint8List.sublistView(bytes, i, end));
  }
  conv.close();
  return out.takeBytes();
}

Uint8List _boundedBzip2Decode(Uint8List bytes, int maxBytes) {
  final output = _BoundedOutputMemoryStream(maxBytes);
  final ok = BZip2Decoder().decodeStream(
    InputMemoryStream(bytes),
    output,
    throwOnError: true,
    maxOutputSize: maxBytes,
  );
  if (!ok) {
    throw ArchiveException('Invalid bzip2 archive');
  }
  return output.getBytes();
}

Uint8List _boundedXzDecode(Uint8List bytes, int maxBytes) {
  final output = _BoundedOutputMemoryStream(maxBytes);
  final ok = XZDecoder().decodeStream(
    InputMemoryStream(bytes),
    output,
    throwOnError: true,
    maxOutputSize: maxBytes,
  );
  if (!ok) {
    throw ArchiveException('Invalid xz archive');
  }
  return output.getBytes();
}

int _saturatingAdd(int a, int b) {
  if (b <= 0) return a;
  if (a > _kMaxSafeInt - b) return _kMaxSafeInt;
  return a + b;
}

final class _BoundedByteSink implements Sink<List<int>> {
  _BoundedByteSink(this._builder, this._maxBytes);

  final BytesBuilder _builder;
  final int _maxBytes;
  var _written = 0;

  @override
  void add(List<int> data) {
    _written = _saturatingAdd(_written, data.length);
    if (_written > _maxBytes) {
      throw _ArchiveBombException(
        'Decompressed stream exceeded ${_maxBytes ~/ (1024 * 1024)} MB limit',
      );
    }
    _builder.add(data);
  }

  @override
  void close() {}
}

final class _BoundedOutputMemoryStream extends OutputMemoryStream {
  _BoundedOutputMemoryStream(this._maxBytes);

  final int _maxBytes;

  void _check(int incoming) {
    if (_saturatingAdd(length, incoming) > _maxBytes) {
      throw _ArchiveBombException(
        'Decompressed stream exceeded ${_maxBytes ~/ (1024 * 1024)} MB limit',
      );
    }
  }

  @override
  void writeByte(int value) {
    _check(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _check(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }
}

final class _ArchiveBombException implements Exception {
  const _ArchiveBombException(this.message);
  final String message;
}

/// Normalizes an archive entry path and flags path-traversal / absolute forms.
(String, bool) _normalizeEntryPath(String raw) {
  final posix = raw.replaceAll(r'\', '/');
  var traversal =
      posix.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(posix);
  final parts = <String>[];
  for (final part in posix.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      traversal = true;
      continue;
    }
    parts.add(part);
  }
  return (parts.join('/'), traversal);
}

DateTime? _dosDateTime(int dosDate, int dosTime) {
  if (dosDate == 0 && dosTime == 0) return null;
  final year = ((dosDate >> 9) & 0x7F) + 1980;
  final month = (dosDate >> 5) & 0x0F;
  final day = dosDate & 0x1F;
  final hour = (dosTime >> 11) & 0x1F;
  final minute = (dosTime >> 5) & 0x3F;
  final second = (dosTime & 0x1F) * 2;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return DateTime.utc(year, month, day, hour, minute, second);
}

bool _looksLikeZip(Uint8List b) =>
    b.length >= 4 && b[0] == 0x50 && b[1] == 0x4B;

bool _looksLikeGzip(Uint8List b) =>
    b.length >= 2 && b[0] == 0x1F && b[1] == 0x8B;

bool _looksLikeTar(Uint8List b) =>
    b.length >= 262 &&
    b[257] == 0x75 &&
    b[258] == 0x73 &&
    b[259] == 0x74 &&
    b[260] == 0x61 &&
    b[261] == 0x72;

/// Groups flat [entries] into children directly under [dirPath] (where `''` is
/// the archive root) so the UI can browse archives folder by folder.
List<ArchiveEntryInfo> listArchiveDirectory(
  List<ArchiveEntryInfo> entries,
  String dirPath,
) {
  final prefix = dirPath.isEmpty ? '' : '$dirPath/';
  final dirs = <String, ArchiveEntryInfo>{};
  final files = <ArchiveEntryInfo>[];

  for (final entry in entries) {
    if (!entry.path.startsWith(prefix)) continue;
    final rest = entry.path.substring(prefix.length);
    if (rest.isEmpty) continue;
    final slash = rest.indexOf('/');
    if (slash < 0) {
      if (entry.isDir) {
        final existing = dirs[rest];
        if (existing == null || (entry.hasTraversal && !existing.hasTraversal)) {
          dirs[rest] = entry;
        }
      } else {
        files.add(entry);
      }
    } else {
      final dirName = rest.substring(0, slash);
      final fullDir = prefix.isEmpty ? dirName : '$prefix$dirName';
      final existing = dirs[dirName];
      if (existing == null) {
        dirs[dirName] = ArchiveEntryInfo(
          path: fullDir,
          isDir: true,
          size: 0,
          hasTraversal: entry.hasTraversal,
        );
      } else if (entry.hasTraversal && !existing.hasTraversal) {
        dirs[dirName] = ArchiveEntryInfo(
          path: existing.path,
          isDir: true,
          size: existing.size,
          compressedSize: existing.compressedSize,
          modified: existing.modified,
          hasTraversal: true,
        );
      }
    }
  }

  final sortedDirs = dirs.values.toList()
    ..sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
  files.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
  return [...sortedDirs, ...files];
}
