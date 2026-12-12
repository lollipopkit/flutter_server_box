import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart' show LocalExec;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:server_box/core/local/device.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/plugin/plugin_kv.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Optional interactive sudo prompt supplied by an active UI page so
/// `host.exec_root` can ask the user for a password without exposing it to the plugin.
typedef PluginSudoPrompt = Future<String?> Function(String serverId, String? label);

final _log = Logger('Plugin');

/// Thin abstraction over generated FRB functions so unit tests can inject a
/// fake runtime without loading native libraries.
abstract interface class PluginFfiAdapter {
  Future<void> init(String rootDir);
  Future<ffi.PluginEventCursor> subscribeEvents();
  Future<ffi.PluginPreview> inspectFsba(List<int> bytes, String locale);
  Future<ffi.PluginPreview> inspectDevDir(String dir, String locale);
  Future<ffi.PluginInfo> installFsba(
    List<int> bytes,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  });
  Future<ffi.PluginInfo> mountDevDir(
    String dir,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  });
  Future<ffi.PluginInfo> reload(String id, String locale);
  Future<ffi.PluginInfo> approvePermissions(
    String id,
    String locale, {
    List<String>? expectedPermissions,
  });
  Future<void> setEnabled(String id, bool enabled);
  Future<void> remove(String id);
  Future<List<ffi.PluginInfo>> list(String locale);
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  );
  Future<List<String>> dispatchHook(
    String hookName,
    String argsJson,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall,
  );
  String validateUiJson(String jsonStr);
}

final class _RealPluginFfiAdapter implements PluginFfiAdapter {
  const _RealPluginFfiAdapter();

  @override
  Future<void> init(String rootDir) => ffi.pluginInit(rootDir: rootDir);

  @override
  Future<ffi.PluginEventCursor> subscribeEvents() => ffi.pluginSubscribeEvents();

  @override
  Future<ffi.PluginPreview> inspectFsba(List<int> bytes, String locale) =>
      ffi.pluginInspectFsba(bytes: bytes, locale: locale);

  @override
  Future<ffi.PluginPreview> inspectDevDir(String dir, String locale) =>
      ffi.pluginInspectDevDir(dir: dir, locale: locale);

  @override
  Future<ffi.PluginInfo> installFsba(
    List<int> bytes,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => ffi.pluginInstallFsba(
    bytes: bytes,
    locale: locale,
    approvePermissions: approvePermissions,
    reviewedPermissions: reviewedPermissions,
  );

  @override
  Future<ffi.PluginInfo> mountDevDir(
    String dir,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => ffi.pluginMountDevDir(
    dir: dir,
    locale: locale,
    approvePermissions: approvePermissions,
    reviewedPermissions: reviewedPermissions,
  );

  @override
  Future<ffi.PluginInfo> reload(String id, String locale) =>
      ffi.pluginReload(id: id, locale: locale);

  @override
  Future<ffi.PluginInfo> approvePermissions(
    String id,
    String locale, {
    List<String>? expectedPermissions,
  }) => ffi.pluginApprovePermissions(
    id: id,
    locale: locale,
    expectedPermissions: expectedPermissions,
  );

  @override
  Future<void> setEnabled(String id, bool enabled) =>
      ffi.pluginSetEnabled(id: id, enabled: enabled);

  @override
  Future<void> remove(String id) => ffi.pluginRemove(id: id);

  @override
  Future<List<ffi.PluginInfo>> list(String locale) =>
      ffi.pluginList(locale: locale);

  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) => ffi.pluginInvoke(req: req, hostCall: hostCall);

  @override
  Future<List<String>> dispatchHook(
    String hookName,
    String argsJson,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall,
  ) => ffi.pluginDispatchHook(
    hookName: hookName,
    argsJson: argsJson,
    hostCall: hostCall,
  );

  @override
  String validateUiJson(String jsonStr) =>
      ffi.pluginValidateUiJson(jsonStr: jsonStr);
}

/// Structured log/trap entry streamed to connected mobile dev reload clients.
final class PluginDevLogEntry {
  final DateTime timestamp;
  final String pluginId;
  final String level;
  final String message;

  const PluginDevLogEntry({
    required this.timestamp,
    required this.pluginId,
    required this.level,
    required this.message,
  });

  Map<String, Object?> toJson() => {
    'ts': timestamp.toUtc().toIso8601String(),
    'pluginId': pluginId,
    'level': level,
    'message': message,
  };
}

/// Coordinates the Rust Wasmtime plugin runtime with ServerBox's server
/// transports, status readings, isolated KV store, and bounded HTTP client.
final class PluginService {
  static const _maxHttpBodyBytes = 8 * 1024 * 1024;
  static const maxPackageBytes = 20 * 1024 * 1024;
  static const _maxExecOutputBytes = 8 * 1024 * 1024;
  static const _defaultHttpTimeoutSecs = 30;
  static const _maxHttpTimeoutSecs = 60;

  final PluginFfiAdapter _ffi;
  final Dio _dio;
  final bool _ownsDio;
  final StreamController<PluginDevLogEntry> _devLogs =
      StreamController<PluginDevLogEntry>.broadcast();
  Directory? _rootDir;
  PluginKvStore? _kv;
  Future<void>? _initFuture;

  PluginService({PluginFfiAdapter? ffiAdapter, Dio? dio})
    : _ffi = ffiAdapter ?? const _RealPluginFfiAdapter(),
      _dio = dio ?? Dio(),
      _ownsDio = dio == null;

  /// Releases the dev log broadcast stream and internally owned HTTP client.
  void dispose() {
    if (!_devLogs.isClosed) {
      unawaited(_devLogs.close());
    }
    if (_ownsDio) {
      _dio.close(force: true);
    }
  }

  /// Broadcast stream of plugin host logs and invocation traps for dev tooling.
  Stream<PluginDevLogEntry> get devLogs => _devLogs.stream;

  void _emitDevLog(String pluginId, String level, String message) {
    if (!_devLogs.hasListener || _devLogs.isClosed) return;
    _devLogs.add(
      PluginDevLogEntry(
        timestamp: DateTime.now(),
        pluginId: pluginId,
        level: level,
        message: message,
      ),
    );
  }

  Directory get rootDir {
    final dir = _rootDir;
    if (dir == null) {
      throw StateError('PluginService.init() must be called first');
    }
    return dir;
  }

  PluginKvStore get kv {
    final store = _kv;
    if (store == null) {
      throw StateError('PluginService.init() must be called first');
    }
    return store;
  }

  /// Idempotent and concurrency-safe initialization.
  Future<void> init({Directory? rootDir}) {
    final existing = _initFuture;
    if (existing != null) return existing;
    final future = _doInit(rootDir: rootDir);
    _initFuture = future;
    future.catchError((_) {
      if (identical(_initFuture, future)) _initFuture = null;
    });
    return future;
  }

  Future<void> _doInit({Directory? rootDir}) async {
    final dir = rootDir ?? Directory('${Paths.doc}/plugins');
    await dir.create(recursive: true);
    _rootDir = dir;
    _kv = PluginKvStore(dir);
    await _ffi.init(dir.path);
  }

  Future<ffi.PluginEventCursor> subscribeEvents() => _ffi.subscribeEvents();

  Future<List<ffi.PluginInfo>> list({String locale = 'en'}) =>
      _ffi.list(locale);

  Future<ffi.PluginPreview> inspectFsba(
    List<int> bytes, {
    String locale = 'en',
  }) => _ffi.inspectFsba(bytes, locale);

  Future<ffi.PluginPreview> inspectDevDir(
    String dir, {
    String locale = 'en',
  }) => _ffi.inspectDevDir(dir, locale);

  Future<ffi.PluginInfo> installFsba(
    List<int> bytes, {
    String locale = 'en',
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => _ffi.installFsba(
    bytes,
    locale,
    approvePermissions: approvePermissions,
    reviewedPermissions: reviewedPermissions,
  );

  Future<ffi.PluginInfo> mountDevDir(
    String dir, {
    String locale = 'en',
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => _ffi.mountDevDir(
    dir,
    locale,
    approvePermissions: approvePermissions,
    reviewedPermissions: reviewedPermissions,
  );

  Future<ffi.PluginInfo> reload(String id, {String locale = 'en'}) =>
      _ffi.reload(id, locale);

  Future<ffi.PluginInfo> approvePermissions(
    String id, {
    String locale = 'en',
    List<String>? expectedPermissions,
  }) => _ffi.approvePermissions(
    id,
    locale,
    expectedPermissions: expectedPermissions,
  );

  Future<void> setEnabled(String id, {required bool enabled}) =>
      _ffi.setEnabled(id, enabled);

  Future<void> remove(String id) async {
    await _ffi.remove(id);
    await _kv?.deletePlugin(id);
  }

  /// Invokes an exported `api`, `job`, or `ui` function of [pluginId] bound to
  /// [serverId] (or this device when `serverId == LocalDevice.id`).
  Future<String> invoke({
    required ProviderContainer container,
    required String pluginId,
    required ffi.PluginExportKind kind,
    required String method,
    Map<String, Object?> args = const {},
    String? serverId,
    PluginSudoPrompt? sudoPrompt,
  }) async {
    final req = ffi.PluginInvokeRequest(
      pluginId: pluginId,
      kind: kind,
      method: method,
      argsJson: jsonEncode(args),
    );
    try {
      return await _ffi.invoke(
        req,
        (call) => handleHostCall(
          container: container,
          pluginId: pluginId,
          serverId: serverId,
          call: call,
          sudoPrompt: sudoPrompt,
        ),
      );
    } catch (e) {
      _emitDevLog(pluginId, 'error', '${kind.name}.$method failed: $e');
      rethrow;
    }
  }

  /// Dispatches a lifecycle hook (e.g. `onServerConnected`, `onServerStatus`)
  /// to all enabled plugins exporting `hooks.<hookName>`.
  Future<List<String>> dispatchHook({
    required ProviderContainer container,
    required String hookName,
    Map<String, Object?> args = const {},
    String? serverId,
  }) => _ffi.dispatchHook(
    hookName,
    jsonEncode(args),
    (pluginId, call) => handleHostCall(
      container: container,
      pluginId: pluginId,
      serverId: serverId,
      call: call,
    ),
  );

  /// Downloads a `.fsba` archive from an HTTP(S) URL using bounded streaming
  /// (at most [maxPackageBytes]), enforcing a single total deadline and
  /// per-hop redirect validation (no HTTPS->HTTP downgrade).
  Future<Uint8List> downloadFsba(String url) =>
      downloadBounded(url, maxBytes: maxPackageBytes);

  /// Downloads arbitrary bounded bytes from an HTTP(S) URL with a single total
  /// deadline, per-hop redirect validation, and HTTPS->HTTP downgrade defense.
  Future<Uint8List> downloadBounded(
    String url, {
    required int maxBytes,
  }) async => (await downloadBoundedWithUri(url, maxBytes: maxBytes)).bytes;

  /// Same as [downloadBounded], also returning the final URI after redirects so
  /// relative links (e.g. in a catalog JSON) resolve against the final origin.
  Future<({Uint8List bytes, Uri finalUri})> downloadBoundedWithUri(
    String url, {
    required int maxBytes,
  }) async {
    final initial = Uri.tryParse(url.trim());
    if (initial == null ||
        (initial.scheme != 'http' && initial.scheme != 'https') ||
        initial.host.isEmpty) {
      throw const FormatException('Invalid HTTP(S) URL');
    }
    var current = initial;
    const timeout = Duration(seconds: 30);
    const maxRedirects = 5;
    final deadline = DateTime.now().add(timeout);

    for (var hop = 0; hop <= maxRedirects; hop++) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw TimeoutException('Download timed out');
      }
      final cancelToken = CancelToken();
      Response<ResponseBody> resp;
      try {
        resp = await _dio
            .get<ResponseBody>(
              current.toString(),
              cancelToken: cancelToken,
              options: Options(
                responseType: ResponseType.stream,
                followRedirects: false,
                validateStatus: (_) => true,
                sendTimeout: remaining,
                receiveTimeout: remaining,
              ),
            )
            .timeout(remaining);
      } on TimeoutException {
        cancelToken.cancel('timeout');
        rethrow;
      }

      final status = resp.statusCode ?? 0;
      if (status == 301 ||
          status == 302 ||
          status == 303 ||
          status == 307 ||
          status == 308) {
        cancelToken.cancel('redirect');
        await _abortResponseStream(resp.data);
        if (hop == maxRedirects) {
          throw const FormatException('Too many redirects');
        }
        final location = resp.headers.value(HttpHeaders.locationHeader);
        if (location == null || location.isEmpty) {
          throw const FormatException('Redirect missing Location header');
        }
        final next = current.resolve(location);
        if ((next.scheme != 'http' && next.scheme != 'https') ||
            next.host.isEmpty) {
          throw const FormatException('Redirected to unsupported scheme');
        }
        if (current.scheme == 'https' && next.scheme != 'https') {
          throw const FormatException('Refused HTTPS to HTTP downgrade');
        }
        current = next;
        continue;
      }

      if (status != 200) {
        cancelToken.cancel('httpError');
        await _abortResponseStream(resp.data);
        throw FormatException('HTTP $status');
      }

      final contentLength = int.tryParse(
        resp.headers.value(HttpHeaders.contentLengthHeader) ?? '',
      );
      if (contentLength != null && contentLength > maxBytes) {
        cancelToken.cancel('tooLarge');
        await _abortResponseStream(resp.data);
        throw const ffi.PluginBridgeError.packageTooLarge();
      }

      final stream = resp.data?.stream;
      if (stream == null) {
        throw const FormatException('Empty response body');
      }
      final builder = BytesBuilder(copy: false);
      final iterator = StreamIterator<Uint8List>(stream);
      try {
        while (true) {
          final left = deadline.difference(DateTime.now());
          if (left <= Duration.zero) {
            cancelToken.cancel('timeout');
            throw TimeoutException('Download timed out');
          }
          if (!await iterator.moveNext().timeout(left)) break;
          final chunk = iterator.current;
          if (builder.length + chunk.length > maxBytes) {
            cancelToken.cancel('tooLarge');
            throw const ffi.PluginBridgeError.packageTooLarge();
          }
          builder.add(chunk);
        }
      } on TimeoutException {
        cancelToken.cancel('timeout');
        rethrow;
      } finally {
        await iterator.cancel();
      }
      return (bytes: builder.takeBytes(), finalUri: current);
    }
    throw const FormatException('Too many redirects');
  }

  static Future<void> _abortResponseStream(ResponseBody? body) async {
    final stream = body?.stream;
    if (stream == null) return;
    try {
      final sub = stream.listen((_) {}, onError: (_) {});
      await sub.cancel().timeout(const Duration(seconds: 2), onTimeout: () {});
    } catch (_) {}
  }

  static const _isolateDecodeThresholdChars = 32 * 1024;

  static Future<Map<String, Object?>> _decodeJsonObject(String raw) async {
    Object? decoded;
    if (raw.length >= _isolateDecodeThresholdChars) {
      decoded = await Isolate.run<Object?>(() => jsonDecode(raw));
    } else {
      decoded = jsonDecode(raw);
    }
    if (decoded is String) {
      decoded = decoded.length >= _isolateDecodeThresholdChars
          ? await Isolate.run<Object?>(() => jsonDecode(decoded! as String))
          : jsonDecode(decoded);
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Expected JSON object from plugin UI');
    }
    return decoded;
  }

  /// Invokes a plugin's declarative native UI function (`ui.render`, `ui.card`,
  /// `ui.onEvent`). The Rust FFI layer already validates bounds inline in a
  /// single hop, avoiding a redundant second FFI roundtrip.
  Future<PluginUiNode> invokeUi({
    required ProviderContainer container,
    required String pluginId,
    required String method,
    Map<String, Object?> args = const {},
    String? serverId,
    PluginSudoPrompt? sudoPrompt,
  }) async {
    final raw = await invoke(
      container: container,
      pluginId: pluginId,
      kind: ffi.PluginExportKind.ui,
      method: method,
      args: args,
      serverId: serverId,
      sudoPrompt: sudoPrompt,
    );
    return PluginUiNode.fromMap(await _decodeJsonObject(raw));
  }

  /// Invokes a reactive plugin's `ui.spec` export once on mount or hot reload.
  Future<PluginUiSpec> invokeUiSpec({
    required ProviderContainer container,
    required String pluginId,
    Map<String, Object?> args = const {},
    String? serverId,
    PluginSudoPrompt? sudoPrompt,
  }) async {
    final raw = await invoke(
      container: container,
      pluginId: pluginId,
      kind: ffi.PluginExportKind.ui,
      method: 'spec',
      args: args,
      serverId: serverId,
      sudoPrompt: sudoPrompt,
    );
    return PluginUiSpec.fromMap(await _decodeJsonObject(raw));
  }

  /// Invokes a reactive plugin's `ui.action` export and returns the sparse
  /// state patch + host side effects (offloading large >32 KiB payloads to an
  /// isolate so 120Hz scrolling stays jitter-free).
  Future<PluginUiActionResult> invokeUiAction({
    required ProviderContainer container,
    required String pluginId,
    required Map<String, Object?> args,
    String? serverId,
    PluginSudoPrompt? sudoPrompt,
  }) async {
    final raw = await invoke(
      container: container,
      pluginId: pluginId,
      kind: ffi.PluginExportKind.ui,
      method: 'action',
      args: args,
      serverId: serverId,
      sudoPrompt: sudoPrompt,
    );
    return PluginUiActionResult.fromMap(await _decodeJsonObject(raw));
  }

  /// Services a single host capability call from a running Wasm plugin.
  Future<ffi.PluginHostReply> handleHostCall({
    required ProviderContainer container,
    required String pluginId,
    required String? serverId,
    required ffi.PluginHostCall call,
    PluginSudoPrompt? sudoPrompt,
  }) async {
    switch (call) {
      case ffi.PluginHostCall_Log(:final level, :final message):
        switch (level) {
          case ffi.PluginLogLevel.debug:
            _log.fine('[$pluginId] $message');
          case ffi.PluginLogLevel.info:
            _log.info('[$pluginId] $message');
          case ffi.PluginLogLevel.warn:
            _log.warning('[$pluginId] $message');
          case ffi.PluginLogLevel.error:
            _log.severe('[$pluginId] $message');
        }
        _emitDevLog(pluginId, level.name, message);
        return const ffi.PluginHostReply.unit();

      case ffi.PluginHostCall_KvGet(:final key):
        try {
          final val = await kv.get(pluginId, key);
          return ffi.PluginHostReply.optionalText(value: val);
        } catch (e) {
          return ffi.PluginHostReply.internal(detail: e.toString());
        }

      case ffi.PluginHostCall_KvSet(:final key, :final value):
        try {
          await kv.set(pluginId, key, value);
          return const ffi.PluginHostReply.unit();
        } on PluginStorageFullException {
          return const ffi.PluginHostReply.unavailable(detail: 'storageFull');
        } on ArgumentError catch (e) {
          return ffi.PluginHostReply.invalidArgument(detail: e.toString());
        } on FormatException catch (e) {
          return ffi.PluginHostReply.invalidArgument(detail: e.message);
        } catch (e) {
          return ffi.PluginHostReply.internal(detail: e.toString());
        }

      case ffi.PluginHostCall_KvRemove(:final key):
        try {
          await kv.remove(pluginId, key);
          return const ffi.PluginHostReply.unit();
        } catch (e) {
          return ffi.PluginHostReply.internal(detail: e.toString());
        }

      case ffi.PluginHostCall_Status():
        return _handleStatus(container, serverId);

      case ffi.PluginHostCall_Exec(:final script, :final stdin):
        return _handleExec(container, serverId, script, stdin);

      case ffi.PluginHostCall_ExecRoot(:final script):
        return _handleExecRoot(
          container,
          serverId,
          script,
          sudoPrompt: sudoPrompt,
        );

      case ffi.PluginHostCall_HttpFetch(
        :final method,
        :final url,
        :final headers,
        :final body,
        :final timeoutSecs,
      ):
        return _handleHttpFetch(method, url, headers, body, timeoutSecs);
    }
  }

  ffi.PluginHostReply _handleStatus(
    ProviderContainer container,
    String? serverId,
  ) {
    if (serverId == null || serverId.isEmpty) {
      return const ffi.PluginHostReply.unavailable(
        detail: 'No target server selected',
      );
    }
    if (serverId == LocalDevice.id) {
      if (!LocalDevice.isOffered) {
        return const ffi.PluginHostReply.unavailable(
          detail: 'Local device access is disabled',
        );
      }
      final payload = <String, Object?>{
        'server_id': LocalDevice.id,
        'server_name': Platform.localHostname,
        'system': LocalServer.systemType.name,
        'online': true,
      };
      return ffi.PluginHostReply.text(value: jsonEncode(payload));
    }

    final servers = container.read(serversProvider).servers;
    final spi = servers[serverId];
    if (spi == null) {
      return ffi.PluginHostReply.unavailable(
        detail: 'Server not found: $serverId',
      );
    }
    final state = container.read(serverProvider(spi.id));
    final status = state.status;
    final sshNode = SpiRouteQuery.primarySshNodeOf(spi);
    final payload = <String, Object?>{
      'server_id': spi.id,
      'server_name': spi.name,
      'ip': sshNode?.host,
      'port': sshNode?.port,
      'system': status.system.name,
      'kernel': status.kernel,
      'uptime': status.more[StatusCmdType.uptime],
      'cpu_usage': status.cpu.usedPercent(),
      'mem_used_percent': status.mem.usedPercent,
      'load_avg': status.loadAvg,
      'ips': status.ips,
      'online': state.conn == ServerConn.finished,
    };
    return ffi.PluginHostReply.text(value: jsonEncode(payload));
  }

  static Uint8List _boundedUtf8(String text) {
    final raw = utf8.encode(text);
    if (raw.length <= _maxExecOutputBytes) {
      return Uint8List.fromList(raw);
    }
    return Uint8List.sublistView(
      Uint8List.fromList(raw),
      0,
      _maxExecOutputBytes,
    );
  }

  /// Runs [script] inside POSIX `sh` across any remote login shell (including
  /// `fish`, where backslashes inside single quotes are escape characters):
  /// - No stdin: streams [script] into `sh` via `entry: 'sh'` (no ARG_MAX cap).
  /// - With stdin: passes base64-encoded [script] as `$1` so the outer shell
  ///   sees zero quotes or backslashes, while inner `sh` preserves stdin intact.
  static Future<ExecResult> _runPosixSh(
    CommandExec exec,
    String script, {
    String? stdinText,
  }) {
    if (stdinText == null || stdinText.isEmpty) {
      return exec.run(script, entry: 'sh');
    }
    final b64 = base64Encode(utf8.encode(script));
    return exec.run(
      'sh -c \'eval "\$(printf %s "\$1" | base64 -d)"\' _ $b64',
      stdin: stdinText,
    );
  }

  Future<ffi.PluginHostReply> _handleExec(
    ProviderContainer container,
    String? serverId,
    String script,
    Uint8List? stdin,
  ) async {
    if (serverId == null || serverId.isEmpty) {
      return const ffi.PluginHostReply.unavailable(
        detail: 'No target server selected',
      );
    }
    String? stdinText;
    if (stdin != null && stdin.isNotEmpty) {
      try {
        // Match Monitor's contract: stdin must be valid UTF-8.
        stdinText = utf8.decode(stdin, allowMalformed: false);
      } on FormatException {
        return const ffi.PluginHostReply.invalidArgument(
          detail: 'stdin must be valid UTF-8',
        );
      }
    }
    try {
      if (serverId == LocalDevice.id) {
        final exec = LocalExec.forThisDevice();
        if (exec == null || !LocalDevice.isOffered) {
          return const ffi.PluginHostReply.unavailable(
            detail: 'Local device shell unavailable',
          );
        }
        final res = await _runPosixSh(exec, script, stdinText: stdinText);
        return ffi.PluginHostReply.exec(
          status: res.exitCode ?? -1,
          stdout: _boundedUtf8(res.stdout),
          stderr: _boundedUtf8(res.stderr),
        );
      }

      final servers = container.read(serversProvider).servers;
      final Spi? spi = servers[serverId];
      if (spi == null) {
        return ffi.PluginHostReply.unavailable(
          detail: 'Server not found: $serverId',
        );
      }
      if (SpiRouteQuery.isLocalServer(spi) && !LocalDevice.isOffered) {
        return const ffi.PluginHostReply.unavailable(
          detail: 'Local server execution disabled',
        );
      }
      final notifier = container.read(serverProvider(spi.id).notifier);
      final exec = await notifier.ensureUnattendedExec();
      if (!notifier.isExecCurrent(exec, spi)) {
        return const ffi.PluginHostReply.unavailable(
          detail: 'Server configuration changed while connecting',
        );
      }
      final res = await _runPosixSh(exec, script, stdinText: stdinText);
      return ffi.PluginHostReply.exec(
        status: res.exitCode ?? -1,
        stdout: _boundedUtf8(res.stdout),
        stderr: _boundedUtf8(res.stderr),
      );
    } on SshInteractionRequired {
      return const ffi.PluginHostReply.permissionDenied(
        detail: 'Interactive SSH confirmation required; connect to server first',
      );
    } on ServerChangedConcurrently {
      return const ffi.PluginHostReply.unavailable(
        detail: 'Server changed concurrently',
      );
    } on MonitorHttpErr catch (e) {
      return ffi.PluginHostReply.unavailable(detail: e.type.name);
    } catch (e) {
      return ffi.PluginHostReply.internal(detail: e.toString());
    }
  }

  /// Executes [script] as root via [PrivilegedExec].
  ///
  /// Sudo credentials are verified up front with a harmless `true` probe so
  /// untrusted plugin stderr can never trigger double root execution or wipe
  /// the user's cached sudo password. Non-interactive calls (`sudoPrompt == null`)
  /// only use session-typed passwords and never retry saved passwords on failure
  /// (preventing PAM faillock lockouts during background polling).
  Future<ffi.PluginHostReply> _handleExecRoot(
    ProviderContainer container,
    String? serverId,
    String script, {
    PluginSudoPrompt? sudoPrompt,
  }) async {
    if (serverId == null || serverId.isEmpty) {
      return const ffi.PluginHostReply.unavailable(
        detail: 'No target server selected',
      );
    }
    try {
      CommandExec exec;
      Spi? spi;
      ServerNotifier? serverNotifier;
      var isRoot = false;
      String? label;
      if (serverId == LocalDevice.id) {
        final local = LocalExec.forThisDevice();
        if (local == null || !LocalDevice.isOffered) {
          return const ffi.PluginHostReply.unavailable(
            detail: 'Local device shell unavailable',
          );
        }
        exec = local;
        label = Platform.localHostname;
      } else {
        final servers = container.read(serversProvider).servers;
        spi = servers[serverId];
        if (spi == null) {
          return ffi.PluginHostReply.unavailable(
            detail: 'Server not found: $serverId',
          );
        }
        if (SpiRouteQuery.isLocalServer(spi) && !LocalDevice.isOffered) {
          return const ffi.PluginHostReply.unavailable(
            detail: 'Local server execution disabled',
          );
        }
        isRoot = SpiRouteQuery.isRootUserOf(spi);
        label = SpiRouteQuery.primarySshUserOf(spi) ?? spi.name;
        final notifier = container.read(serverProvider(spi.id).notifier);
        serverNotifier = notifier;
        exec = await notifier.ensureUnattendedExec();
        if (!notifier.isExecCurrent(exec, spi)) {
          return const ffi.PluginHostReply.unavailable(
            detail: 'Server configuration changed while connecting',
          );
        }
      }

      if (isRoot) {
        final res = await PrivilegedExec.run(exec, script, isRoot: true);
        return ffi.PluginHostReply.exec(
          status: res.exitCode ?? -1,
          stdout: _boundedUtf8(res.stdout),
          stderr: _boundedUtf8(res.stderr),
        );
      }

      // 1. Verify passwordless or cached sudo with a side-effect-free `true` probe.
      String? verifiedPassword;
      var authed = false;
      final probeNoPwd = await PrivilegedExec.run(exec, 'true', isRoot: false);
      if (!probeNoPwd.sudoRejected) {
        authed = true;
      }

      if (!authed) {
        // Non-interactive callers only try session-typed passwords (forgotten on
        // first refusal) so background polls cannot lock accounts with stale saved pwds.
        final candidate = sudoPrompt != null
            ? SudoPassword.known(serverId)
            : SudoPassword.typed(serverId);
        if (candidate != null) {
          final probeKnown = await PrivilegedExec.run(
            exec,
            'true',
            isRoot: false,
            password: candidate,
          );
          if (!probeKnown.sudoRejected) {
            verifiedPassword = candidate;
            authed = true;
          } else {
            SudoPassword.forget(serverId);
          }
        }
      }

      if (!authed && sudoPrompt != null) {
        final typed = await sudoPrompt(serverId, label);
        if (typed == null || typed.isEmpty) {
          return const ffi.PluginHostReply.permissionDenied(
            detail: 'Sudo password cancelled',
          );
        }
        // Re-verify exec is still current after awaiting user input.
        if (spi != null &&
            serverNotifier != null &&
            !serverNotifier.isExecCurrent(exec, spi)) {
          return const ffi.PluginHostReply.unavailable(
            detail: 'Server configuration changed while prompting for sudo',
          );
        }
        final probeTyped = await PrivilegedExec.run(
          exec,
          'true',
          isRoot: false,
          password: typed,
        );
        if (!probeTyped.sudoRejected) {
          verifiedPassword = typed;
          authed = true;
        } else {
          SudoPassword.forget(serverId);
        }
      }

      if (!authed) {
        return const ffi.PluginHostReply.permissionDenied(
          detail: 'Sudo authentication required or rejected',
        );
      }

      // 2. Run the actual plugin script exactly once with the verified auth.
      final res = await PrivilegedExec.run(
        exec,
        script,
        isRoot: false,
        password: verifiedPassword,
      );
      return ffi.PluginHostReply.exec(
        status: res.exitCode ?? -1,
        stdout: _boundedUtf8(res.stdout),
        stderr: _boundedUtf8(res.stderr),
      );
    } on SshInteractionRequired {
      return const ffi.PluginHostReply.permissionDenied(
        detail: 'Interactive SSH confirmation required; connect to server first',
      );
    } on ServerChangedConcurrently {
      return const ffi.PluginHostReply.unavailable(
        detail: 'Server changed concurrently',
      );
    } on MonitorHttpErr catch (e) {
      return ffi.PluginHostReply.unavailable(detail: e.type.name);
    } catch (e) {
      return ffi.PluginHostReply.internal(detail: e.toString());
    }
  }

  Future<ffi.PluginHostReply> _handleHttpFetch(
    String method,
    String url,
    List<(String, String)> headers,
    Uint8List? body,
    int timeoutSecs,
  ) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return const ffi.PluginHostReply.invalidArgument(detail: 'Invalid URL');
    }
    final clampedSecs = timeoutSecs <= 0
        ? _defaultHttpTimeoutSecs
        : timeoutSecs.clamp(1, _maxHttpTimeoutSecs);
    final timeout = Duration(seconds: clampedSecs);
    final cancelToken = CancelToken();
    try {
      final headerMap = <String, Object>{
        for (final (k, v) in headers) k: v,
      };
      final resp = await _dio
          .request<ResponseBody>(
            url,
            data: body,
            cancelToken: cancelToken,
            options: Options(
              method: method.toUpperCase(),
              headers: headerMap,
              responseType: ResponseType.stream,
              followRedirects: false,
              validateStatus: (_) => true,
              sendTimeout: timeout,
              receiveTimeout: timeout,
            ),
          )
          .timeout(timeout);
      final stream = resp.data?.stream;
      if (stream == null) {
        return ffi.PluginHostReply.httpResponse(
          status: resp.statusCode ?? 0,
          body: Uint8List(0),
        );
      }
      final builder = BytesBuilder(copy: false);
      final iterator = StreamIterator<Uint8List>(stream);
      final deadline = DateTime.now().add(timeout);
      try {
        while (true) {
          final remaining = deadline.difference(DateTime.now());
          if (remaining <= Duration.zero) {
            cancelToken.cancel('timeout');
            return const ffi.PluginHostReply.unavailable(detail: 'timeout');
          }
          if (!await iterator.moveNext().timeout(remaining)) break;
          final chunk = iterator.current;
          if (builder.length + chunk.length > _maxHttpBodyBytes) {
            cancelToken.cancel('tooLarge');
            return const ffi.PluginHostReply.unavailable(detail: 'tooLarge');
          }
          builder.add(chunk);
        }
      } finally {
        await iterator.cancel();
      }
      return ffi.PluginHostReply.httpResponse(
        status: resp.statusCode ?? 0,
        body: builder.takeBytes(),
      );
    } on TimeoutException {
      cancelToken.cancel('timeout');
      return const ffi.PluginHostReply.unavailable(detail: 'timeout');
    } on DioException catch (e) {
      return ffi.PluginHostReply.unavailable(detail: e.type.name);
    } catch (e) {
      return ffi.PluginHostReply.internal(detail: e.toString());
    }
  }
}
