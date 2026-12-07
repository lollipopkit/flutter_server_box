import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:mime/mime.dart';

/// Built-in preview category for a regular file.
enum FilePreviewKind {
  image,
  svg,
  markdown,
  structured,
  archive,
  pdf,
  audio,
  video,
  text,
  binary,
}

/// Structured text formats that have a dedicated formatted/tree/table preview.
enum StructuredFormat { json, jsonl, yaml, xml, csv, tsv, html }

/// Size ceilings and window sizes for built-in previews and full-file editing.
///
/// Replaces the old hard 1 MB `Miscs.editorMaxSize` wall with format- and
/// platform-aware limits, falling back to the chunked read-only viewer for
/// arbitrarily large files instead of refusing them outright.
abstract final class FilePreviewLimits {
  /// Full-file interactive editor ceiling (above this, switch to the chunked
  /// streaming viewer so RAM stays bounded).
  static int editorMaxBytes({bool? mobile}) =>
      (mobile ?? isMobile) ? 10 * 1024 * 1024 : 20 * 1024 * 1024;

  /// Max bytes for parsing structured JSON/YAML/XML/CSV/HTML into a formatted
  /// tree or table preview; larger files open in the plain editor or chunked
  /// viewer.
  static const int structuredMaxBytes = 2 * 1024 * 1024;

  /// Max bytes for vector SVG rendering.
  static const int svgMaxBytes = 5 * 1024 * 1024;

  /// Max bytes for in-app raster image preview.
  static const int imageMaxBytes = 50 * 1024 * 1024;

  /// Max bytes for in-memory archive listing preview.
  static int archiveMaxBytes({bool? mobile}) =>
      (mobile ?? isMobile) ? 20 * 1024 * 1024 : 50 * 1024 * 1024;

  /// Max bytes for downloading a remote PDF/audio/video file for system
  /// quick-preview/share.
  static int mediaDownloadMaxBytes({bool? mobile}) =>
      (mobile ?? isMobile) ? 50 * 1024 * 1024 : 100 * 1024 * 1024;

  /// Default text window size in the chunked large-file viewer.
  static const int textChunkBytes = 128 * 1024;

  /// Default hex window size in the hex/binary inspector.
  static const int hexChunkBytes = 64 * 1024;

  /// Leading bytes read to sniff binary vs text and magic headers.
  static const int sniffBytes = 8 * 1024;

  /// Maximum bytes to load into memory for a single remote download of [kind].
  /// Returns `null` when [kind] should be inspected chunk-by-chunk instead of
  /// downloaded in full (e.g. binary files).
  static int? downloadCapFor(FilePreviewKind kind, {bool? mobile}) =>
      switch (kind) {
        FilePreviewKind.image => imageMaxBytes,
        FilePreviewKind.svg => svgMaxBytes,
        FilePreviewKind.archive => archiveMaxBytes(mobile: mobile),
        FilePreviewKind.pdf ||
        FilePreviewKind.audio ||
        FilePreviewKind.video => mediaDownloadMaxBytes(mobile: mobile),
        FilePreviewKind.markdown ||
        FilePreviewKind.structured ||
        FilePreviewKind.text => editorMaxBytes(mobile: mobile),
        FilePreviewKind.binary => null,
      };
}

/// Reads up to [maxBytes] bytes from [path] in 64 KB chunks.
///
/// Returns `null` if the file exceeds [maxBytes], preventing isolates from
/// allocating unbounded memory when a file grows after routing stat checks.
Uint8List? readFileBytesBoundedSync(String path, int maxBytes) {
  const chunkSize = 64 * 1024;
  final raf = File(path).openSync(mode: FileMode.read);
  try {
    final builder = BytesBuilder(copy: false);
    final chunk = Uint8List(chunkSize);
    var total = 0;
    while (true) {
      final n = raf.readIntoSync(chunk);
      if (n == 0) break;
      total += n;
      if (total > maxBytes) return null;
      builder.add(Uint8List.fromList(chunk.sublist(0, n)));
    }
    return builder.takeBytes();
  } finally {
    raf.closeSync();
  }
}

const _imageExts = {
  'png',
  'jpg',
  'jpeg',
  'webp',
  'gif',
  'bmp',
  'wbmp',
};

const _markdownExts = {'md', 'markdown', 'mdown', 'mkd'};

const _archiveCompoundSuffixes = [
  '.tar.gz',
  '.tar.bz2',
  '.tar.xz',
];

const _archiveExts = {
  'zip',
  'tar',
  'gz',
  'tgz',
  'bz2',
  'tbz2',
  'xz',
  'txz',
  'jar',
  'apk',
  'whl',
  'fsbt',
};

const _binaryExts = {
  'bin',
  'so',
  'dll',
  'exe',
  'dylib',
  'o',
  'a',
  'wasm',
  'db',
  'sqlite',
  'sqlite3',
  'class',
  'pyc',
  'iso',
  'img',
  'dmg',
  'deb',
  'rpm',
  'ttf',
  'otf',
  'woff',
  'woff2',
};

const _audioExts = {'mp3', 'wav', 'flac', 'ogg', 'm4a', 'aac', 'opus'};

const _videoExts = {'mp4', 'mov', 'mkv', 'webm', 'avi', 'm4v'};

/// Returns the normalized lowercase extension (without leading dot), or empty
/// string when [name] has none.
String fileExtensionOf(String name) {
  final base = name.split('/').last.split(r'\').last.toLowerCase();
  final dot = base.lastIndexOf('.');
  if (dot <= 0 || dot == base.length - 1) return '';
  return base.substring(dot + 1);
}

/// Returns the structured format for [name], or `null` when not a structured
/// preview format.
StructuredFormat? structuredFormatForName(String name) =>
    switch (fileExtensionOf(name)) {
      'json' => StructuredFormat.json,
      'jsonl' || 'ndjson' => StructuredFormat.jsonl,
      'yaml' || 'yml' => StructuredFormat.yaml,
      'xml' || 'plist' || 'xhtml' => StructuredFormat.xml,
      'csv' => StructuredFormat.csv,
      'tsv' => StructuredFormat.tsv,
      'html' || 'htm' => StructuredFormat.html,
      _ => null,
    };

/// Classifies a file purely from its filename before reading any bytes.
///
/// Unknown extensions default to [FilePreviewKind.text]; callers that have a
/// leading byte sample should refine that decision via [sniffFilePreviewKind].
FilePreviewKind classifyFilePreviewByName(String name) {
  final lower = name.split('/').last.split(r'\').last.toLowerCase();
  for (final suffix in _archiveCompoundSuffixes) {
    if (lower.endsWith(suffix)) return FilePreviewKind.archive;
  }
  final ext = fileExtensionOf(lower);
  if (_imageExts.contains(ext)) return FilePreviewKind.image;
  if (ext == 'svg') return FilePreviewKind.svg;
  if (_markdownExts.contains(ext)) return FilePreviewKind.markdown;
  if (structuredFormatForName(lower) != null) return FilePreviewKind.structured;
  if (_archiveExts.contains(ext)) return FilePreviewKind.archive;
  if (_binaryExts.contains(ext)) return FilePreviewKind.binary;
  if (ext == 'pdf') return FilePreviewKind.pdf;
  if (_audioExts.contains(ext)) return FilePreviewKind.audio;
  if (_videoExts.contains(ext)) return FilePreviewKind.video;
  return FilePreviewKind.text;
}

/// Whether [kind] represents a non-text binary format that should default to
/// hex mode when opened in the chunked viewer.
bool isKnownBinaryPreviewKind(FilePreviewKind kind) => switch (kind) {
  FilePreviewKind.image ||
  FilePreviewKind.archive ||
  FilePreviewKind.pdf ||
  FilePreviewKind.audio ||
  FilePreviewKind.video ||
  FilePreviewKind.binary => true,
  FilePreviewKind.svg ||
  FilePreviewKind.markdown ||
  FilePreviewKind.structured ||
  FilePreviewKind.text => false,
};

/// Refines [classifyFilePreviewByName] using the leading bytes [head] of the
/// file, detecting magic headers on extensionless files and routing binary
/// files to [FilePreviewKind.binary] instead of failing UTF-8 decoding.
///
/// Set [truncated] to `true` when [head] is only a prefix of a larger file so
/// a trailing multi-byte UTF-8 character cut at the buffer boundary is tolerated.
FilePreviewKind sniffFilePreviewKind(
  String name,
  Uint8List head, {
  bool truncated = false,
}) {
  final byName = classifyFilePreviewByName(name);
  if (head.isEmpty) return byName;

  if (byName != FilePreviewKind.text) {
    if (byName == FilePreviewKind.structured ||
        byName == FilePreviewKind.markdown ||
        byName == FilePreviewKind.svg) {
      if (!isLikelyUtf8Text(head, truncated: truncated)) {
        return FilePreviewKind.binary;
      }
    }
    return byName;
  }

  // Magic-byte sniffing for extensionless or generic files.
  if (_hasPngMagic(head) ||
      _hasJpegMagic(head) ||
      _hasGifMagic(head) ||
      _hasWebpMagic(head) ||
      _hasBmpMagic(head)) {
    return FilePreviewKind.image;
  }
  if (_hasPdfMagic(head)) return FilePreviewKind.pdf;
  if (_hasZipMagic(head) || _hasGzipMagic(head) || _hasTarMagic(head)) {
    return FilePreviewKind.archive;
  }

  return isLikelyUtf8Text(head, truncated: truncated)
      ? FilePreviewKind.text
      : FilePreviewKind.binary;
}

/// Best-effort MIME type string from filename and optional header bytes.
String mimeTypeForPreview(String name, [Uint8List? head]) {
  return lookupMimeType(name, headerBytes: head) ?? 'application/octet-stream';
}

/// Whether [sample] looks like valid UTF-8 text (no NUL bytes, and valid UTF-8).
/// When [truncated] is true, tolerates only a valid incomplete trailing
/// multi-byte UTF-8 sequence split by the prefix read boundary (rejecting
/// invalid trailing bytes such as `0xFF` or stray continuation bytes).
bool isLikelyUtf8Text(Uint8List sample, {bool truncated = false}) {
  if (sample.isEmpty) return true;
  for (var i = 0; i < sample.length; i++) {
    if (sample[i] == 0) return false;
  }
  try {
    utf8.decode(sample, allowMalformed: false);
    return true;
  } on FormatException {
    if (!truncated) return false;
  }
  final end = sample.length;
  for (var trim = 1; trim <= 3 && end - trim >= 0; trim++) {
    final cut = end - trim;
    if (!_isValidIncompleteUtf8Suffix(sample, cut)) continue;
    if (cut == 0) return true;
    try {
      utf8.decode(Uint8List.sublistView(sample, 0, cut), allowMalformed: false);
      return true;
    } on FormatException {
      return false;
    }
  }
  return false;
}

/// Whether `bytes[start..]` is a valid non-empty prefix of an incomplete
/// multi-byte UTF-8 sequence per RFC 3629 (could be completed into a legal
/// scalar value by appending 1..3 continuation bytes).
bool _isValidIncompleteUtf8Suffix(Uint8List bytes, int start) {
  final len = bytes.length - start;
  if (len <= 0 || len > 3) return false;
  final b0 = bytes[start];
  if (b0 >= 0xC2 && b0 <= 0xDF) {
    return len == 1;
  }
  if (b0 >= 0xE0 && b0 <= 0xEF) {
    if (len == 1) return true;
    if (len != 2) return false;
    final b1 = bytes[start + 1];
    if (b0 == 0xE0) return b1 >= 0xA0 && b1 <= 0xBF;
    if (b0 == 0xED) return b1 >= 0x80 && b1 <= 0x9F;
    return b1 >= 0x80 && b1 <= 0xBF;
  }
  if (b0 >= 0xF0 && b0 <= 0xF4) {
    if (len == 1) return true;
    final b1 = bytes[start + 1];
    final b1Ok = switch (b0) {
      0xF0 => b1 >= 0x90 && b1 <= 0xBF,
      0xF4 => b1 >= 0x80 && b1 <= 0x8F,
      _ => b1 >= 0x80 && b1 <= 0xBF,
    };
    if (!b1Ok) return false;
    if (len == 2) return true;
    final b2 = bytes[start + 2];
    return b2 >= 0x80 && b2 <= 0xBF;
  }
  return false;
}

bool _hasPngMagic(Uint8List b) =>
    b.length >= 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47 &&
    b[4] == 0x0D &&
    b[5] == 0x0A &&
    b[6] == 0x1A &&
    b[7] == 0x0A;

bool _hasJpegMagic(Uint8List b) =>
    b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

bool _hasGifMagic(Uint8List b) =>
    b.length >= 6 &&
    b[0] == 0x47 &&
    b[1] == 0x49 &&
    b[2] == 0x46 &&
    b[3] == 0x38 &&
    (b[4] == 0x37 || b[4] == 0x39) &&
    b[5] == 0x61;

bool _hasWebpMagic(Uint8List b) =>
    b.length >= 12 &&
    b[0] == 0x52 &&
    b[1] == 0x49 &&
    b[2] == 0x46 &&
    b[3] == 0x46 &&
    b[8] == 0x57 &&
    b[9] == 0x45 &&
    b[10] == 0x42 &&
    b[11] == 0x50;

bool _hasBmpMagic(Uint8List b) {
  // Require a valid 14-byte BITMAPFILEHEADER + DIB header size so ordinary
  // UTF-8 text starting with "BM" (e.g. "BMR report") is not misclassified.
  if (b.length < 26 || b[0] != 0x42 || b[1] != 0x4D) return false;
  // Reserved bytes 6..9 in BITMAPFILEHEADER must be zero.
  if (b[6] != 0 || b[7] != 0 || b[8] != 0 || b[9] != 0) return false;
  final data = ByteData.sublistView(b);
  final fileSize = data.getUint32(2, Endian.little);
  final pixelOffset = data.getUint32(10, Endian.little);
  final dibSize = data.getUint32(14, Endian.little);
  if (fileSize < 26 || pixelOffset < 26 || pixelOffset > fileSize) return false;
  return switch (dibSize) {
    12 || 40 || 52 || 56 || 64 || 108 || 124 => pixelOffset >= 14 + dibSize,
    _ => false,
  };
}

bool _hasPdfMagic(Uint8List b) =>
    b.length >= 5 &&
    b[0] == 0x25 &&
    b[1] == 0x50 &&
    b[2] == 0x44 &&
    b[3] == 0x46 &&
    b[4] == 0x2D;

bool _hasZipMagic(Uint8List b) =>
    b.length >= 4 &&
    b[0] == 0x50 &&
    b[1] == 0x4B &&
    (b[2] == 0x03 || b[2] == 0x05 || b[2] == 0x07) &&
    (b[3] == 0x04 || b[3] == 0x06 || b[3] == 0x08);

bool _hasGzipMagic(Uint8List b) =>
    b.length >= 2 && b[0] == 0x1F && b[1] == 0x8B;

bool _hasTarMagic(Uint8List b) =>
    b.length >= 262 &&
    b[257] == 0x75 &&
    b[258] == 0x73 &&
    b[259] == 0x74 &&
    b[260] == 0x61 &&
    b[261] == 0x72;
