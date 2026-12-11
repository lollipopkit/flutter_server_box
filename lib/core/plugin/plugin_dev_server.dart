import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Callback invoked by [PluginDevServer] when a `.fsba` package is pushed for
/// hot reload. Implementations must pass `approvePermissions: false` so pushed
/// updates can never silently escalate privileges.
typedef PluginDevReloadHandler =
    Future<ffi.PluginInfo> Function(Uint8List fsbaBytes);

/// Address entry exposed by [PluginDevServer] so mobile developers can pick
/// between LAN and Tailscale (100.64.0.0/10) endpoints directly.
final class PluginDevEndpoint {
  final String label;
  final String host;

  const PluginDevEndpoint({required this.label, required this.host});
}

/// Ephemeral HTTP + WebSocket receiver enabling LAN/loopback hot reload of
/// `.fsba` plugins and real-time log/trap streaming during mobile development.
final class PluginDevServer {
  static const maxBodyBytes = 20 * 1024 * 1024;
  static const _readTimeout = Duration(seconds: 30);
  static const _idleTimeout = Duration(minutes: 30);
  static const _maxLogClients = 4;
  static const _maxLogPayloadChars = 8192;
  static const _maxLogMessageChars = 1024;
  static const _maxRecentLogs = 40;

  final ValueNotifier<bool> _running = ValueNotifier<bool>(false);
  final ValueNotifier<int> _logRevision = ValueNotifier<int>(0);
  final List<Map<String, Object?>> _recentLogs = [];
  HttpServer? _server;
  StreamSubscription<HttpRequest>? _sub;
  StreamSubscription<Map<String, Object?>>? _logSub;
  final Set<WebSocket> _logSockets = {};
  int _upgradingLogClients = 0;
  Timer? _idleTimer;
  String? _token;
  String? _bindHost;
  List<PluginDevEndpoint> _endpoints = const [];
  int _lifecycleSeq = 0;
  bool _reloading = false;
  bool _disposed = false;

  bool get isRunning => _server != null;
  ValueListenable<bool> get runningListenable => _running;
  ValueListenable<int> get logRevisionListenable => _logRevision;
  List<Map<String, Object?>> get recentLogs => List.unmodifiable(_recentLogs);
  List<PluginDevEndpoint> get endpoints => _endpoints;
  int? get port => _server?.port;
  String? get token => _token;
  String? get bindHost => _bindHost;

  /// Generates a 256-bit cryptographically random hex bearer token.
  static String _mintToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
  }

  /// Constant-time string comparison to avoid timing leaks on Bearer tokens.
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

  void _setRunning(bool value) {
    if (!_disposed && _running.value != value) {
      _running.value = value;
    }
  }

  void _armIdleTimer(int seq) {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, () {
      if (_lifecycleSeq == seq) unawaited(stop());
    });
  }

  void _bumpLogRevision() {
    if (!_disposed) {
      _logRevision.value++;
    }
  }

  static String _truncate(String s, int maxChars) =>
      s.length <= maxChars ? s : '${s.substring(0, maxChars)}...(truncated)';

  /// Normalizes and bounds a log event before caching or WS broadcast so huge
  /// payloads cannot OOM recent logs or throw RangeError during truncation.
  static Map<String, Object?> _sanitizeLogEvent(Map<String, Object?> event) {
    final ts = _truncate((event['ts'] ?? '').toString(), 64);
    final pluginId = _truncate((event['pluginId'] ?? '').toString(), 96);
    final level = _truncate((event['level'] ?? 'info').toString(), 24);
    final message = _truncate(
      (event['message'] ?? '').toString(),
      _maxLogMessageChars,
    );
    return {
      'ts': ts,
      'pluginId': pluginId,
      'level': level,
      'message': message,
    };
  }

  void _recordLog(Map<String, Object?> sanitized) {
    if (_recentLogs.length >= _maxRecentLogs) {
      _recentLogs.removeAt(0);
    }
    _recentLogs.add(sanitized);
    _bumpLogRevision();
  }

  void _broadcastJson(int seq, Map<String, Object?> event) {
    if (!isRunning || seq != _lifecycleSeq) return;
    final sanitized = _sanitizeLogEvent(event);
    _recordLog(sanitized);
    if (_logSockets.isEmpty) return;
    var encoded = jsonEncode(sanitized);
    if (encoded.length > _maxLogPayloadChars) {
      encoded = jsonEncode({
        'ts': sanitized['ts'],
        'pluginId': sanitized['pluginId'],
        'level': sanitized['level'],
        'message': _truncate((sanitized['message'] ?? '').toString(), 256),
      });
    }
    final dead = <WebSocket>[];
    for (final ws in _logSockets) {
      if (ws.readyState != WebSocket.open) {
        dead.add(ws);
        continue;
      }
      try {
        ws.add(encoded);
      } catch (_) {
        dead.add(ws);
      }
    }
    for (final ws in dead) {
      _logSockets.remove(ws);
      unawaited(ws.close().catchError((_) {}));
    }
  }

  /// Starts listening with a fresh one-time token and automatic idle shutdown.
  ///
  /// Defaults to `127.0.0.1` loopback so the bearer token is never exposed on
  /// an untrusted LAN unless [address] is explicitly provided or [allowNetwork]
  /// is enabled (which prefers an encrypted Tailscale tunnel address when
  /// available). Concurrent `start`/`stop` calls are serialized via [_lifecycleSeq].
  Future<void> start({
    required PluginDevReloadHandler onReload,
    Stream<Map<String, Object?>>? logStream,
    InternetAddress? address,
    bool allowNetwork = false,
    int port = 0,
  }) async {
    if (_disposed) throw StateError('PluginDevServer disposed');
    final seq = ++_lifecycleSeq;
    await _closeActive();
    if (seq != _lifecycleSeq) return;

    final bindAddr =
        address ??
        (allowNetwork
            ? await _preferredNetworkBindAddress()
            : InternetAddress.loopbackIPv4);
    final token = _mintToken();
    final server = await HttpServer.bind(bindAddr, port);
    if (seq != _lifecycleSeq) {
      await server.close(force: true);
      return;
    }
    final endpoints = await _discoverEndpoints(bindAddr);
    if (seq != _lifecycleSeq) {
      await server.close(force: true);
      return;
    }

    _server = server;
    _token = token;
    _endpoints = List.unmodifiable(endpoints);
    _bindHost = endpoints.isNotEmpty ? endpoints.first.host : bindAddr.address;
    _recentLogs.clear();
    _bumpLogRevision();
    _setRunning(true);
    _armIdleTimer(seq);

    if (logStream != null) {
      _logSub = logStream.listen((evt) => _broadcastJson(seq, evt));
    }

    _sub = server.listen(
      (req) => unawaited(_handle(req, token, seq, onReload)),
      onError: (_) {
        if (seq == _lifecycleSeq) unawaited(stop());
      },
      onDone: () {
        if (seq == _lifecycleSeq) unawaited(stop());
      },
      cancelOnError: true,
    );
  }

  Future<void> stop() async {
    _lifecycleSeq++;
    await _closeActive();
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
    _running.dispose();
    _logRevision.dispose();
  }

  Future<void> _closeActive() async {
    _idleTimer?.cancel();
    _idleTimer = null;
    final sub = _sub;
    final logSub = _logSub;
    final s = _server;
    final sockets = _logSockets.toList(growable: false);
    _sub = null;
    _logSub = null;
    _server = null;
    _token = null;
    _bindHost = null;
    _endpoints = const [];
    _reloading = false;
    _upgradingLogClients = 0;
    _logSockets.clear();
    if (_recentLogs.isNotEmpty) {
      _recentLogs.clear();
      _bumpLogRevision();
    }
    _setRunning(false);
    await logSub?.cancel();
    for (final ws in sockets) {
      try {
        await ws.close(WebSocketStatus.goingAway, 'server stopped');
      } catch (_) {}
    }
    await sub?.cancel();
    if (s != null) {
      await s.close(force: true);
    }
  }

  /// Ready-to-paste curl snippet using the active address and ephemeral token.
  String? curlCommand({String? host}) {
    final target = host ?? _bindHost;
    if (!isRunning || _token == null || target == null || port == null) {
      return null;
    }
    return 'curl -X POST -H "Authorization: Bearer $_token" '
        '--data-binary @plugin.fsba http://$target:$port/reload';
  }

  /// Ready-to-paste dev CLI command supporting watch + hot reload + WS logs.
  String? devCliCommand({String? host}) {
    final target = host ?? _bindHost;
    if (!isRunning || _token == null || target == null || port == null) {
      return null;
    }
    return 'python3 scripts/plugin-dev.py watch '
        '--url http://$target:$port --token $_token --build ./my-plugin';
  }

  /// Identifies valid Tailscale / CGNAT IPv4 addresses (`100.64.0.0/10`).
  static bool isTailscaleIpv4(String address) {
    final parsed = InternetAddress.tryParse(address);
    if (parsed == null || parsed.type != InternetAddressType.IPv4) return false;
    final raw = parsed.rawAddress;
    return raw.length == 4 && raw[0] == 100 && (raw[1] & 0xC0) == 64;
  }

  /// Selects a Tailscale (WireGuard-encrypted CGNAT) interface when present so
  /// mobile dev sessions avoid plaintext LAN exposure, falling back to
  /// loopback if no protected tunnel exists.
  static Future<InternetAddress> _preferredNetworkBindAddress() async {
    try {
      final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback && !addr.isLinkLocal && isTailscaleIpv4(addr.address)) {
            return addr;
          }
        }
      }
    } catch (_) {}
    return InternetAddress.loopbackIPv4;
  }

  static Future<List<PluginDevEndpoint>> _discoverEndpoints(
    InternetAddress bound,
  ) async {
    if (bound.isLoopback) {
      return [PluginDevEndpoint(label: 'Local', host: bound.address)];
    }
    if (bound != InternetAddress.anyIPv4 && bound != InternetAddress.anyIPv6) {
      return [
        PluginDevEndpoint(
          label: isTailscaleIpv4(bound.address) ? 'Tailscale' : 'Host',
          host: bound.address,
        ),
      ];
    }
    final lan = <PluginDevEndpoint>[];
    final tailscale = <PluginDevEndpoint>[];
    final seen = <String>{};
    try {
      final ifaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      for (final iface in ifaces) {
        for (final addr in iface.addresses) {
          if (addr.isLoopback || addr.isLinkLocal || !seen.add(addr.address)) {
            continue;
          }
          if (isTailscaleIpv4(addr.address)) {
            tailscale.add(
              PluginDevEndpoint(label: 'Tailscale', host: addr.address),
            );
          } else {
            lan.add(PluginDevEndpoint(label: 'LAN', host: addr.address));
          }
        }
      }
    } catch (_) {}
    final combined = [...lan, ...tailscale];
    if (combined.isEmpty) {
      return [PluginDevEndpoint(label: 'Host', host: bound.address)];
    }
    return combined;
  }

  Future<bool> _authenticate(
    HttpRequest req,
    String expectedToken,
    Future<void> Function(int, Map<String, Object?>) reply,
  ) async {
    // Use list access so duplicate headers never throw HttpException -> 500.
    final origins = req.headers['origin'];
    if (origins != null && origins.isNotEmpty) {
      await reply(403, const {'error': 'originForbidden'});
      return false;
    }
    final authHeaders = req.headers[HttpHeaders.authorizationHeader];
    if (authHeaders == null || authHeaders.length != 1) {
      await reply(401, const {'error': 'unauthorized'});
      return false;
    }
    final auth = authHeaders.first;
    const prefix = 'Bearer ';
    if (!auth.startsWith(prefix) ||
        !_constantTimeEq(
          auth.substring(prefix.length).trim(),
          expectedToken,
        )) {
      await reply(401, const {'error': 'unauthorized'});
      return false;
    }
    return true;
  }

  Future<void> _handleLogsSocket(
    HttpRequest req,
    String expectedToken,
    int seq,
    Future<void> Function(int, Map<String, Object?>) reply,
  ) async {
    if (req.method != 'GET') {
      req.response.headers.set(HttpHeaders.allowHeader, 'GET');
      await reply(405, const {'error': 'methodNotAllowed'});
      return;
    }
    if (!await _authenticate(req, expectedToken, reply)) return;
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      await reply(426, const {'error': 'upgradeRequired'});
      return;
    }
    if (_logSockets.length + _upgradingLogClients >= _maxLogClients) {
      await reply(429, const {'error': 'tooManyLogClients'});
      return;
    }
    _upgradingLogClients++;
    WebSocket ws;
    try {
      _armIdleTimer(seq);
      ws = await WebSocketTransformer.upgrade(req);
    } catch (_) {
      return;
    } finally {
      if (seq == _lifecycleSeq && _upgradingLogClients > 0) {
        _upgradingLogClients--;
      }
    }
    if (seq != _lifecycleSeq || _logSockets.length >= _maxLogClients) {
      await ws.close(WebSocketStatus.goingAway, 'server stopped').catchError((_) {});
      return;
    }
    ws.pingInterval = const Duration(seconds: 20);
    _logSockets.add(ws);
    ws.listen(
      (_) {
        if (seq == _lifecycleSeq) _armIdleTimer(seq);
      },
      onError: (_) => _logSockets.remove(ws),
      onDone: () => _logSockets.remove(ws),
      cancelOnError: true,
    );
  }

  Future<void> _handle(
    HttpRequest req,
    String expectedToken,
    int seq,
    PluginDevReloadHandler onReload,
  ) async {
    Future<void> reply(int status, Map<String, Object?> body) async {
      try {
        if (status >= 400) req.response.persistentConnection = false;
        req.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(body));
        await req.response.close();
      } catch (_) {
        // Client disconnected before the reply could be flushed.
      }
    }

    try {
      if (req.uri.path == '/logs') {
        await _handleLogsSocket(req, expectedToken, seq, reply);
        return;
      }
      if (req.uri.path != '/reload') {
        await reply(404, const {'error': 'notFound'});
        return;
      }
      if (req.method != 'POST') {
        req.response.headers.set(HttpHeaders.allowHeader, 'POST');
        await reply(405, const {'error': 'methodNotAllowed'});
        return;
      }
      if (!await _authenticate(req, expectedToken, reply)) return;
      if (_reloading) {
        await reply(429, const {'error': 'busy'});
        return;
      }
      _reloading = true;
      _armIdleTimer(seq);
      try {
        final builder = BytesBuilder(copy: false);
        final chunks = StreamIterator<Uint8List>(req);
        final deadline = DateTime.now().add(_readTimeout);
        try {
          while (true) {
            final remaining = deadline.difference(DateTime.now());
            if (remaining <= Duration.zero) {
              await reply(408, const {'error': 'timeout'});
              return;
            }
            if (!await chunks.moveNext().timeout(remaining)) break;
            final chunk = chunks.current;
            if (builder.length + chunk.length > maxBodyBytes) {
              await reply(413, const {'error': 'tooLarge'});
              return;
            }
            builder.add(chunk);
          }
        } on TimeoutException {
          await reply(408, const {'error': 'timeout'});
          return;
        } finally {
          await chunks.cancel();
        }

        final info = await onReload(builder.takeBytes());
        final payload = <String, Object?>{
          'id': info.id,
          'version': info.version,
          'generation': info.generation.toInt(),
          'pendingPermissions': info.pendingPermissions,
        };
        _broadcastJson(seq, {
          'ts': DateTime.now().toUtc().toIso8601String(),
          'pluginId': info.id,
          'level': 'reload',
          'message': 'reloaded v${info.version} (gen ${info.generation})',
        });
        await reply(200, payload);
      } finally {
        if (seq == _lifecycleSeq) {
          _reloading = false;
        }
      }
    } on ffi.PluginBridgeError catch (e) {
      _broadcastJson(seq, {
        'ts': DateTime.now().toUtc().toIso8601String(),
        'pluginId': 'dev-server',
        'level': 'error',
        'message': 'reload rejected: ${e.runtimeType}',
      });
      await reply(422, {'error': e.runtimeType.toString()});
    } catch (e) {
      _broadcastJson(seq, {
        'ts': DateTime.now().toUtc().toIso8601String(),
        'pluginId': 'dev-server',
        'level': 'error',
        'message': 'reload error: $e',
      });
      await reply(500, {'error': e.toString()});
    }
  }
}
