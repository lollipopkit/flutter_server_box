import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

/// Ephemeral loopback-only read-only HTTP server serving a plugin's `ui/`
/// web bundle (`ui/index.html` escape hatch) in the system browser.
///
/// Assets are loaded into an in-memory map using bounded streaming gzip/tar
/// decompression and canonical symlink containment checks so untrusted bundles
/// cannot OOM the app or escape the plugin's `ui/` subtree.
final class PluginWebPreviewServer {
  static const maxBundleBytes = 16 * 1024 * 1024;
  static const maxUnpackedTarBytes = 32 * 1024 * 1024;
  static const maxFiles = 256;
  static const _idleTimeout = Duration(minutes: 15);

  /// Strict sandbox CSP aligned with Monitor's `UI_CSP`.
  static const _csp =
      'sandbox allow-scripts allow-forms; '
      "default-src 'self'; "
      "script-src 'self' 'unsafe-inline'; "
      "style-src 'self' 'unsafe-inline'; "
      "img-src 'self' data: blob:; "
      "font-src 'self' data:; "
      "connect-src 'none'; "
      "form-action 'none'; "
      "base-uri 'none'; "
      "object-src 'none'; "
      "frame-ancestors 'none'";

  static const _mimeByExt = <String, String>{
    '.html': 'text/html; charset=utf-8',
    '.htm': 'text/html; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.mjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.json': 'application/json; charset=utf-8',
    '.txt': 'text/plain; charset=utf-8',
    '.svg': 'image/svg+xml',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.gif': 'image/gif',
    '.webp': 'image/webp',
    '.ico': 'image/x-icon',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.ttf': 'font/ttf',
    '.wasm': 'application/wasm',
  };

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _sub;
  Timer? _idleTimer;
  Map<String, Uint8List> _assets = const {};
  int _lifecycleSeq = 0;

  bool get isRunning => _server != null;

  static String _mintToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
    return [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
  }

  static bool _constantTimeEq(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    var diff = ab.length ^ bb.length;
    final len = ab.length < bb.length ? ab.length : bb.length;
    for (var i = 0; i < len; i++) {
      diff |= ab[i] ^ bb[i];
    }
    return diff == 0;
  }

  static String _mimeForPath(String path) =>
      _mimeByExt[p.extension(path).toLowerCase()] ?? 'application/octet-stream';

  /// Normalizes a bundle-relative path under `ui/`, returning `null` if unsafe.
  static String? normalizeUiPath(String raw) {
    final trimmed = raw.replaceAll('\\', '/').replaceFirst(RegExp(r'^/+'), '');
    if (!trimmed.startsWith('ui/')) return null;
    final rel = trimmed.substring(3);
    if (rel.isEmpty) return null;
    final segs = rel.split('/');
    for (final s in segs) {
      if (s.isEmpty || s == '.' || s == '..') return null;
    }
    return segs.join('/');
  }

  /// Loads `ui/` assets from either a mounted dev directory or an installed `.fsba`.
  static Future<Map<String, Uint8List>> loadUiAssets(String sourcePath) async {
    final type = await FileSystemEntity.type(sourcePath);
    if (type == FileSystemEntityType.directory) {
      return _loadFromDir(Directory(sourcePath));
    }
    if (type == FileSystemEntityType.file) {
      return _loadFromFsba(File(sourcePath));
    }
    throw FileSystemException('Plugin source not found', sourcePath);
  }

  static Future<Map<String, Uint8List>> _loadFromDir(Directory root) async {
    final canonicalRoot = await root.resolveSymbolicLinks();
    final uiPath = p.join(canonicalRoot, 'ui');
    if (await FileSystemEntity.isLink(uiPath)) {
      throw const FormatException('Refused symlinked ui/ directory');
    }
    final uiDir = Directory(uiPath);
    if (!await uiDir.exists()) {
      throw const FormatException('Plugin has no ui/ directory');
    }
    final uiRoot = await uiDir.resolveSymbolicLinks();
    if (!p.isWithin(canonicalRoot, uiRoot)) {
      throw const FormatException('ui/ directory escapes plugin root');
    }

    final out = <String, Uint8List>{};
    var total = 0;
    await for (final entity in uiDir.list(recursive: true, followLinks: false)) {
      if (entity is Link) continue;
      if (entity is! File) continue;
      if (out.length >= maxFiles) {
        throw const FormatException('Web UI bundle exceeds max file count');
      }
      final resolved = await entity.resolveSymbolicLinks();
      if (!p.isWithin(uiRoot, resolved)) continue;
      final rel = p.relative(resolved, from: uiRoot).replaceAll('\\', '/');
      final safe = normalizeUiPath('ui/$rel');
      if (safe == null) continue;

      final fileBytes = await _readFileBounded(entity, maxBundleBytes - total);
      total += fileBytes.length;
      out[safe] = fileBytes;
    }
    if (!out.containsKey('index.html')) {
      throw const FormatException('Plugin ui/ directory missing index.html');
    }
    return out;
  }

  static Future<Uint8List> _readFileBounded(File file, int remaining) async {
    final builder = BytesBuilder(copy: false);
    final iter = StreamIterator<List<int>>(file.openRead());
    try {
      while (await iter.moveNext()) {
        final chunk = iter.current;
        if (builder.length + chunk.length > remaining) {
          throw const FormatException('Web UI bundle exceeds max size');
        }
        builder.add(chunk);
      }
    } finally {
      await iter.cancel();
    }
    return builder.takeBytes();
  }

  /// Decompresses a `.fsba` gzip stream with a hard unpacked-byte cap to
  /// defeat gzip bombs before decoding tar headers.
  static Future<Map<String, Uint8List>> _loadFromFsba(File file) async {
    if (await file.length() > maxUnpackedTarBytes) {
      throw const FormatException('Package file too large to preview');
    }
    final tarBuilder = BytesBuilder(copy: false);
    final stream = file.openRead().transform(gzip.decoder);
    final iter = StreamIterator<List<int>>(stream);
    try {
      while (await iter.moveNext()) {
        final chunk = iter.current;
        if (tarBuilder.length + chunk.length > maxUnpackedTarBytes) {
          throw const FormatException('Unpacked package exceeds max size');
        }
        tarBuilder.add(chunk);
      }
    } finally {
      await iter.cancel();
    }

    final archive = TarDecoder().decodeBytes(tarBuilder.takeBytes());
    final out = <String, Uint8List>{};
    var total = 0;
    for (final entry in archive) {
      if (!entry.isFile || entry.isSymbolicLink) continue;
      final safe = normalizeUiPath(entry.name);
      if (safe == null) continue;
      if (out.containsKey(safe)) {
        throw FormatException('Duplicate web UI entry: $safe');
      }
      if (out.length >= maxFiles) {
        throw const FormatException('Web UI bundle exceeds max file count');
      }
      final bytes = entry.content;
      if (total + bytes.length > maxBundleBytes) {
        throw const FormatException('Web UI bundle exceeds max size');
      }
      total += bytes.length;
      out[safe] = Uint8List.fromList(bytes);
    }
    if (!out.containsKey('index.html')) {
      throw const FormatException('Plugin package missing ui/index.html');
    }
    return out;
  }

  void _armIdle(int seq) {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, () {
      if (_lifecycleSeq == seq) unawaited(stop());
    });
  }

  /// Starts serving the `ui/` assets of [sourcePath] on loopback and returns
  /// the tokenized `index.html` URL.
  Future<Uri> serve(String sourcePath) async {
    final seq = ++_lifecycleSeq;
    final assets = await loadUiAssets(sourcePath);
    if (seq != _lifecycleSeq) {
      throw StateError('Preview server superseded');
    }
    return _serveAssets(assets, seq);
  }

  /// Starts serving preloaded [assets] on loopback (also used by unit tests).
  Future<Uri> serveAssets(Map<String, Uint8List> assets) {
    final seq = ++_lifecycleSeq;
    return _serveAssets(assets, seq);
  }

  Future<Uri> _serveAssets(Map<String, Uint8List> assets, int seq) async {
    if (!assets.containsKey('index.html')) {
      throw const FormatException('Assets missing index.html');
    }
    await _closeActive();
    if (seq != _lifecycleSeq) {
      throw StateError('Preview server superseded');
    }

    final token = _mintToken();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    if (seq != _lifecycleSeq) {
      await server.close(force: true);
      throw StateError('Preview server superseded');
    }

    _server = server;
    _assets = Map.unmodifiable(assets);
    _armIdle(seq);

    _sub = server.listen(
      (req) => unawaited(_handle(req, token, seq)),
      onError: (_) {
        if (seq == _lifecycleSeq) unawaited(stop());
      },
      onDone: () {
        if (seq == _lifecycleSeq) unawaited(stop());
      },
      cancelOnError: true,
    );

    return Uri.parse('http://127.0.0.1:${server.port}/$token/index.html');
  }

  Future<void> stop() async {
    _lifecycleSeq++;
    await _closeActive();
  }

  Future<void> _closeActive() async {
    _idleTimer?.cancel();
    _idleTimer = null;
    final sub = _sub;
    final s = _server;
    _sub = null;
    _server = null;
    _assets = const {};
    await sub?.cancel();
    if (s != null) {
      await s.close(force: true);
    }
  }

  Future<void> _handle(HttpRequest req, String expectedToken, int seq) async {
    try {
      if (req.method != 'GET' && req.method != 'HEAD') {
        req.response
          ..statusCode = HttpStatus.methodNotAllowed
          ..headers.set(HttpHeaders.allowHeader, 'GET, HEAD');
        await req.response.close();
        return;
      }
      final segs = req.uri.pathSegments;
      if (segs.length < 2 || !_constantTimeEq(segs.first, expectedToken)) {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        return;
      }
      final rel = segs.sublist(1).join('/');
      final safe = normalizeUiPath('ui/$rel');
      final bytes = safe == null ? null : _assets[safe];
      if (bytes == null) {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        return;
      }
      _armIdle(seq);
      req.response
        ..statusCode = HttpStatus.ok
        ..headers.set(HttpHeaders.contentTypeHeader, _mimeForPath(safe!))
        // Allow credential-free CORS for token-authenticated assets so
        // `<script type="module">` works under the opaque-origin sandbox.
        ..headers.set('Access-Control-Allow-Origin', '*')
        ..headers.set('X-Content-Type-Options', 'nosniff')
        ..headers.set('Referrer-Policy', 'no-referrer')
        ..headers.set('Content-Security-Policy', _csp)
        ..headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      if (req.method != 'HEAD') {
        req.response.add(bytes);
      }
      await req.response.close();
    } catch (_) {
      try {
        await req.response.close();
      } catch (_) {}
    }
  }
}
