import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

/// Status codes returned by upstream `libtailcat` (C ABI v1, `tailcat.h`).
abstract final class TailcatStatus {
  static const ok = 0;
  static const invalidArgument = 1;
  static const closed = 2;
  static const timeout = 3;
  static const cancelled = 4;
  static const failure = 5;
  static const eof = 6;
}

/// Network protocol selectors for `tc_client_dial` and `tc_server_listen`.
abstract final class TailcatNetwork {
  static const tcp = 1;
  static const udp = 2;
}

/// Pure-Dart helpers for validating Tailcat addresses and relay map URLs
/// without logging or echoing secret address material.
abstract final class TailcatAddress {
  static final _base64UrlChars = RegExp(r'^[A-Za-z0-9_-]+$');

  /// Minimum plausible length for a `tc`-prefixed CBOR-encoded Tailcat address.
  static const _minLength = 16;

  /// Returns whether [raw] has the syntactic shape of a `tc...` Tailcat
  /// address (`"tc"` followed by unpadded Base64URL bytes).
  ///
  /// Full cryptographic/CBOR verification is performed locally by
  /// `tc_address_parse` when `libtailcat` is available.
  static bool isPlausible(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length < _minLength || !trimmed.startsWith('tc')) {
      return false;
    }
    final payload = trimmed.substring(2);
    if (!_base64UrlChars.hasMatch(payload)) return false;
    try {
      final decoded = base64Url.decode(base64Url.normalize(payload));
      return decoded.isNotEmpty;
    } on FormatException {
      return false;
    }
  }

  /// Extracts a `tc...` address from text scanned out of a QR code
  /// (such as `tailcat serve --qr`, either a bare `tc...` token or a
  /// `tailcat://tc...` URI). Returns `null` if [raw] is not a plausible address.
  static String? extractFromQr(String raw) {
    var candidate = raw.trim();
    if (candidate.isEmpty) return null;
    const scheme = 'tailcat://';
    if (candidate.length >= scheme.length &&
        candidate.substring(0, scheme.length).toLowerCase() == scheme) {
      candidate = candidate.substring(scheme.length).trim();
      while (candidate.endsWith('/')) {
        candidate = candidate.substring(0, candidate.length - 1);
      }
    }
    return isPlausible(candidate) ? candidate : null;
  }

  /// Returns whether an optional custom DERP relay map URL is valid.
  static bool isValidDerpMapUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return false;
    final scheme = uri.scheme.toLowerCase();
    return (scheme == 'https' || scheme == 'http') && uri.host.isNotEmpty;
  }
}

/// Raised when `libtailcat` cannot be loaded or has an incompatible ABI.
final class TailcatUnavailableException implements Exception {
  const TailcatUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'TailcatUnavailableException: $message';
}

/// Raised when a `libtailcat` C API call returns a non-zero `TC_*` status.
final class TailcatApiException implements Exception {
  const TailcatApiException(this.status, this.message);

  final int status;
  final String message;

  bool get isTimeout => status == TailcatStatus.timeout;
  bool get isCancelled => status == TailcatStatus.cancelled;
  bool get isClosed => status == TailcatStatus.closed;
  bool get isInvalidArgument => status == TailcatStatus.invalidArgument;

  @override
  String toString() => 'TailcatApiException($status): $message';
}

/// Zero-dependency native memory allocator backed by the platform C runtime.
final class _NativeAlloc {
  _NativeAlloc._(this._calloc, this._free);

  static _NativeAlloc? _instance;

  final Pointer<Void> Function(int count, int size) _calloc;
  final void Function(Pointer<Void> ptr) _free;

  static _NativeAlloc get instance => _instance ??= _open();

  static _NativeAlloc _open() {
    final DynamicLibrary lib;
    if (Platform.isWindows) {
      DynamicLibrary? winLib;
      for (final name in const ['ucrtbase.dll', 'msvcrt.dll']) {
        try {
          winLib = DynamicLibrary.open(name);
          break;
        } on ArgumentError {
          // Try next CRT DLL.
        }
      }
      if (winLib == null) {
        throw const TailcatUnavailableException(
          'Unable to load Windows C runtime for Tailcat FFI.',
        );
      }
      lib = winLib;
    } else {
      lib = DynamicLibrary.process();
    }
    final callocFn = lib.lookupFunction<
        Pointer<Void> Function(Size, Size),
        Pointer<Void> Function(int, int)>('calloc');
    final freeFn = lib.lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)>('free');
    return _NativeAlloc._(callocFn, freeFn);
  }

  Pointer<T> calloc<T extends NativeType>(int count, int elementSize) {
    final ptr = _calloc(count, elementSize);
    if (ptr == nullptr) {
      throw StateError('Out of native memory allocating ${count * elementSize}B');
    }
    return ptr.cast<T>();
  }

  Pointer<Uint8> allocateUtf8(String value) {
    final bytes = utf8.encode(value);
    final ptr = calloc<Uint8>(bytes.length + 1, 1);
    final view = ptr.asTypedList(bytes.length + 1);
    view.setAll(0, bytes);
    view[bytes.length] = 0;
    return ptr;
  }

  void free(Pointer<NativeType> ptr) {
    if (ptr == nullptr) return;
    _free(ptr.cast<Void>());
  }
}

String _readCString(Pointer<Uint8> ptr) {
  if (ptr == nullptr) return '';
  var len = 0;
  while (ptr[len] != 0) {
    len++;
  }
  if (len == 0) return '';
  return utf8.decode(ptr.asTypedList(len), allowMalformed: true);
}

// Native FFI typedefs matching `tailcat.h` (ABI v1).
typedef _TcAbiVersionNative = Uint32 Function();
typedef _TcAbiVersionDart = int Function();

typedef _TcFreeNative = Void Function(Pointer<Void>);
typedef _TcFreeDart = void Function(Pointer<Void>);

typedef _TcTokenNewNative = Int32 Function(
  Int64 timeoutNs,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcTokenNewDart = int Function(
  int timeoutNs,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcHandleOpNative = Int32 Function(
  Uint64 handle,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcHandleOpDart = int Function(
  int handle,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcNewFromJsonNative = Int32 Function(
  Pointer<Uint8> configJson,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcNewFromJsonDart = int Function(
  Pointer<Uint8> configJson,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcClientDialNative = Int32 Function(
  Uint64 client,
  Uint64 token,
  Uint16 port,
  Int32 network,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcClientDialDart = int Function(
  int client,
  int token,
  int port,
  int network,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcConnIoNative = Int32 Function(
  Uint64 connection,
  Uint64 token,
  Pointer<Void> buffer,
  Size length,
  Pointer<Size> count,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcConnIoDart = int Function(
  int connection,
  int token,
  Pointer<Void> buffer,
  int length,
  Pointer<Size> count,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcHandleTokenOpNative = Int32 Function(
  Uint64 handle,
  Uint64 token,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcHandleTokenOpDart = int Function(
  int handle,
  int token,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcAddressParseNative = Int32 Function(
  Pointer<Uint8> address,
  Pointer<Pointer<Uint8>> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcAddressParseDart = int Function(
  Pointer<Uint8> address,
  Pointer<Pointer<Uint8>> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcServerListenNative = Int32 Function(
  Uint64 server,
  Uint64 token,
  Uint16 port,
  Int32 network,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcServerListenDart = int Function(
  int server,
  int token,
  int port,
  int network,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcListenerAcceptNative = Int32 Function(
  Uint64 listener,
  Uint64 token,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcListenerAcceptDart = int Function(
  int listener,
  int token,
  Pointer<Uint64> out,
  Pointer<Pointer<Uint8>> error,
);

typedef _TcInfoNative = Int32 Function(
  Uint64 resource,
  Uint64 token,
  Pointer<Pointer<Uint8>> out,
  Pointer<Pointer<Uint8>> error,
);
typedef _TcInfoDart = int Function(
  int resource,
  int token,
  Pointer<Pointer<Uint8>> out,
  Pointer<Pointer<Uint8>> error,
);

/// Result of a single `tc_conn_read` call.
final class TailcatReadResult {
  const TailcatReadResult({
    required this.status,
    required this.bytes,
    this.error,
  });

  final int status;
  final Uint8List bytes;
  final String? error;
}

/// Result of a single `tc_conn_write` call.
final class TailcatWriteResult {
  const TailcatWriteResult({
    required this.status,
    required this.written,
    this.error,
  });

  final int status;
  final int written;
  final String? error;
}

/// Direct `dart:ffi` wrapper around upstream `libtailcat` (ABI v1).
///
/// Handles are opaque process-wide 64-bit integers owned by the embedded Go
/// runtime, so handles created in one Dart isolate may be read, written,
/// cancelled, or closed from another isolate in the same process.
final class TailcatLibrary {
  TailcatLibrary._({
    required this._dylib,
    required this._abiVersion,
    required this._free,
    required this._tokenNew,
    required this._tokenCancel,
    required this._close,
    required this._clientNew,
    required this._clientDial,
    required this._connRead,
    required this._connWrite,
    required this._connCloseWrite,
    required this._drain,
    required this._addressParse,
  });

  static TailcatLibrary _bind(
    DynamicLibrary lib,
    _TcAbiVersionDart abiVersion,
  ) {
    try {
      return TailcatLibrary._(
        dylib: lib,
        abiVersion: abiVersion,
        free: lib.lookupFunction<_TcFreeNative, _TcFreeDart>('tc_free'),
        tokenNew: lib.lookupFunction<_TcTokenNewNative, _TcTokenNewDart>(
          'tc_token_new',
        ),
        tokenCancel: lib.lookupFunction<_TcHandleOpNative, _TcHandleOpDart>(
          'tc_token_cancel',
        ),
        close: lib.lookupFunction<_TcHandleOpNative, _TcHandleOpDart>(
          'tc_close',
        ),
        clientNew:
            lib.lookupFunction<_TcNewFromJsonNative, _TcNewFromJsonDart>(
          'tc_client_new',
        ),
        clientDial:
            lib.lookupFunction<_TcClientDialNative, _TcClientDialDart>(
          'tc_client_dial',
        ),
        connRead: lib.lookupFunction<_TcConnIoNative, _TcConnIoDart>(
          'tc_conn_read',
        ),
        connWrite: lib.lookupFunction<_TcConnIoNative, _TcConnIoDart>(
          'tc_conn_write',
        ),
        connCloseWrite: lib.lookupFunction<_TcHandleTokenOpNative,
            _TcHandleTokenOpDart>('tc_conn_close_write'),
        drain: lib.lookupFunction<_TcHandleTokenOpNative,
            _TcHandleTokenOpDart>('tc_drain'),
        addressParse:
            lib.lookupFunction<_TcAddressParseNative, _TcAddressParseDart>(
          'tc_address_parse',
        ),
      );
    } on ArgumentError catch (e) {
      throw TailcatUnavailableException(
        'Incompatible libtailcat symbols: $e',
      );
    }
  }

  F _guardLookup<F>(String symbolName, F Function() lookup) {
    try {
      return lookup();
    } on ArgumentError catch (e) {
      throw TailcatUnavailableException(
        'Missing symbol "$symbolName" in libtailcat: $e',
      );
    }
  }

  static const supportedAbiVersion = 1;
  static const envLibPath = 'SERVERBOX_TAILCAT_LIB';
  static const noCancel = 0;

  static final Map<String, TailcatLibrary> _cache = {};
  static final Map<String, bool> _availabilityCache = {};

  final DynamicLibrary _dylib;
  final _TcAbiVersionDart _abiVersion;
  final _TcFreeDart _free;
  final _TcTokenNewDart _tokenNew;
  final _TcHandleOpDart _tokenCancel;
  final _TcHandleOpDart _close;
  final _TcNewFromJsonDart _clientNew;
  final _TcClientDialDart _clientDial;
  final _TcConnIoDart _connRead;
  final _TcConnIoDart _connWrite;
  final _TcHandleTokenOpDart _connCloseWrite;
  final _TcHandleTokenOpDart _drain;
  final _TcAddressParseDart _addressParse;

  // Test-only server symbols are looked up lazily so client-only libraries
  // without server exports still open cleanly.
  late final _TcNewFromJsonDart _serverNew = _guardLookup(
    'tc_server_new',
    () => _dylib.lookupFunction<_TcNewFromJsonNative, _TcNewFromJsonDart>(
      'tc_server_new',
    ),
  );
  late final _TcHandleTokenOpDart _serverStart = _guardLookup(
    'tc_server_start',
    () => _dylib.lookupFunction<_TcHandleTokenOpNative, _TcHandleTokenOpDart>(
      'tc_server_start',
    ),
  );
  late final _TcServerListenDart _serverListen = _guardLookup(
    'tc_server_listen',
    () => _dylib.lookupFunction<_TcServerListenNative, _TcServerListenDart>(
      'tc_server_listen',
    ),
  );
  late final _TcListenerAcceptDart _listenerAccept = _guardLookup(
    'tc_listener_accept',
    () => _dylib.lookupFunction<_TcListenerAcceptNative, _TcListenerAcceptDart>(
      'tc_listener_accept',
    ),
  );
  late final _TcInfoDart _info = _guardLookup(
    'tc_info',
    () => _dylib.lookupFunction<_TcInfoNative, _TcInfoDart>('tc_info'),
  );

  static String _resolveCacheKey(String? libraryPath) =>
      (libraryPath?.trim().isNotEmpty == true
          ? libraryPath!.trim()
          : Platform.environment[envLibPath]?.trim()) ??
      '';

  /// Resolves and opens `libtailcat` for the current platform, caching the
  /// wrapper per isolate.
  static TailcatLibrary open({String? libraryPath}) {
    final cacheKey = _resolveCacheKey(libraryPath);
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final dylib = _loadDynamicLibrary(cacheKey.isEmpty ? null : cacheKey);
    final _TcAbiVersionDart abiVersionFn;
    try {
      abiVersionFn = dylib.lookupFunction<_TcAbiVersionNative, _TcAbiVersionDart>(
        'tc_abi_version',
      );
    } on ArgumentError catch (e) {
      throw TailcatUnavailableException(
        'Missing tc_abi_version symbol in libtailcat: $e',
      );
    }
    final abi = abiVersionFn();
    if (abi != supportedAbiVersion) {
      throw TailcatUnavailableException(
        'Unsupported libtailcat ABI version $abi (expected $supportedAbiVersion).',
      );
    }
    final wrapper = _bind(dylib, abiVersionFn);
    _cache[cacheKey] = wrapper;
    _availabilityCache[cacheKey] = true;
    return wrapper;
  }

  /// Returns whether `libtailcat` is loadable in this build/environment.
  static bool isAvailable({String? libraryPath}) {
    final cacheKey = _resolveCacheKey(libraryPath);
    final cached = _availabilityCache[cacheKey];
    if (cached != null) return cached;
    try {
      open(libraryPath: libraryPath);
      _availabilityCache[cacheKey] = true;
      return true;
    } on TailcatUnavailableException {
      _availabilityCache[cacheKey] = false;
      return false;
    }
  }

  @visibleForTesting
  static void resetCacheForTesting() {
    _cache.clear();
    _availabilityCache.clear();
  }

  static DynamicLibrary _loadDynamicLibrary(String? overridePath) {
    if (overridePath != null && overridePath.isNotEmpty) {
      try {
        return DynamicLibrary.open(overridePath);
      } on ArgumentError catch (e) {
        throw TailcatUnavailableException(
          'Failed to load libtailcat from "$overridePath": $e',
        );
      }
    }

    // Statically linked builds (notably iOS CTailcat.xcframework / c-archive)
    // expose `tc_*` symbols directly in the host process image.
    if (Platform.isIOS || Platform.isMacOS) {
      final proc = DynamicLibrary.process();
      if (proc.providesSymbol('tc_abi_version')) {
        return proc;
      }
    }

    final candidates = _defaultLibraryNames();
    for (final candidate in candidates) {
      try {
        return DynamicLibrary.open(candidate);
      } on ArgumentError {
        // Try next candidate.
      }
    }

    throw TailcatUnavailableException(
      'Native Tailcat library (${candidates.join(', ')}) is not bundled in '
      'this build. Build libtailcat with tools/tailcat-lib/build.sh or set '
      '$envLibPath.',
    );
  }

  static List<String> _defaultLibraryNames() {
    if (Platform.isIOS) {
      return const [
        '@executable_path/Frameworks/tailcat.framework/tailcat',
        'CTailcat.framework/CTailcat',
      ];
    }
    if (Platform.isMacOS) {
      return const [
        '@executable_path/../Frameworks/tailcat.framework/tailcat',
        'libtailcat.dylib',
        '@executable_path/../Frameworks/libtailcat.dylib',
        'CTailcat.framework/CTailcat',
      ];
    }
    if (Platform.isWindows) {
      return const ['libtailcat.dll'];
    }
    // Linux and Android.
    return const ['libtailcat.so'];
  }

  int abiVersion() => _abiVersion();

  /// Creates a cancellation/deadline token. Pass `null` for no deadline.
  int tokenNew({Duration? timeout}) {
    final alloc = _NativeAlloc.instance;
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final timeoutNs = timeout == null
          ? -1
          : timeout.isNegative
              ? 0
              : timeout.inMicroseconds * 1000;
      final status = _tokenNew(timeoutNs, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_token_new failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  /// Signals cancellation of [token]; safe to call from any thread/isolate.
  void tokenCancel(int token) {
    if (token == noCancel) return;
    final alloc = _NativeAlloc.instance;
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      _tokenCancel(token, errPtr);
      _takeCString(errPtr.value);
    } finally {
      alloc.free(errPtr);
    }
  }

  /// Retires [handle] and frees its resources. Safe to call on already-closed
  /// handles (returns silently on `TC_CLOSED`).
  void closeHandle(int handle) {
    if (handle == noCancel) return;
    final alloc = _NativeAlloc.instance;
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      _close(handle, errPtr);
      _takeCString(errPtr.value);
    } finally {
      alloc.free(errPtr);
    }
  }

  /// Parses [address] locally and returns its public metadata JSON map
  /// (never includes the pre-shared key).
  Map<String, dynamic> parseAddress(String address) {
    final alloc = _NativeAlloc.instance;
    final addrPtr = alloc.allocateUtf8(address);
    final outPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _addressParse(addrPtr, outPtr, errPtr);
      final out = _takeCString(outPtr.value);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok || out == null) {
        throw TailcatApiException(status, err ?? 'invalid tailcat address');
      }
      return json.decode(out) as Map<String, dynamic>;
    } finally {
      alloc.free(addrPtr);
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  /// Creates a Tailcat client handle without starting network I/O yet.
  int clientNew({
    required String address,
    String? privateKey,
    String? derpMapUrl,
  }) {
    final cfg = <String, dynamic>{
      'address': address,
      if (privateKey != null && privateKey.isNotEmpty) 'key': privateKey,
      if (derpMapUrl != null && derpMapUrl.isNotEmpty)
        'derp_map_url': derpMapUrl,
    };
    final alloc = _NativeAlloc.instance;
    final cfgPtr = alloc.allocateUtf8(json.encode(cfg));
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _clientNew(cfgPtr, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_client_new failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(cfgPtr);
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  /// Synchronously dials TCP [port] on [client]'s Tailcat peer.
  int clientDialTcp({
    required int client,
    required int port,
    int token = noCancel,
  }) {
    final alloc = _NativeAlloc.instance;
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status =
          _clientDial(client, token, port, TailcatNetwork.tcp, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_client_dial failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  /// Performs one blocking read into [nativeBuffer] (capacity [capacity]).
  /// Always copies any returned bytes before surfacing status/error.
  TailcatReadResult connRead({
    required int connection,
    required Pointer<Uint8> nativeBuffer,
    required int capacity,
    int token = noCancel,
  }) {
    final alloc = _NativeAlloc.instance;
    final countPtr = alloc.calloc<Size>(1, sizeOf<Size>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _connRead(
        connection,
        token,
        nativeBuffer.cast<Void>(),
        capacity,
        countPtr,
        errPtr,
      );
      final count = countPtr.value;
      final err = _takeCString(errPtr.value);
      final bytes = count > 0
          ? Uint8List.fromList(nativeBuffer.asTypedList(count))
          : Uint8List(0);
      return TailcatReadResult(status: status, bytes: bytes, error: err);
    } finally {
      alloc.free(countPtr);
      alloc.free(errPtr);
    }
  }

  /// Writes all bytes of [data] to [connection], looping over short writes.
  void connWriteAll({
    required int connection,
    required Uint8List data,
    int token = noCancel,
  }) {
    if (data.isEmpty) return;
    final alloc = _NativeAlloc.instance;
    final buf = alloc.calloc<Uint8>(data.length, 1);
    final countPtr = alloc.calloc<Size>(1, sizeOf<Size>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      buf.asTypedList(data.length).setAll(0, data);
      var offset = 0;
      while (offset < data.length) {
        countPtr.value = 0;
        errPtr.value = nullptr;
        final remaining = data.length - offset;
        final slicePtr = Pointer<Uint8>.fromAddress(buf.address + offset);
        final status = _connWrite(
          connection,
          token,
          slicePtr.cast<Void>(),
          remaining,
          countPtr,
          errPtr,
        );
        final written = countPtr.value;
        final err = _takeCString(errPtr.value);
        offset += written;
        if (status != TailcatStatus.ok) {
          throw TailcatApiException(status, err ?? 'tc_conn_write failed');
        }
        if (written == 0) {
          throw const TailcatApiException(
            TailcatStatus.failure,
            'tc_conn_write made no progress',
          );
        }
      }
    } finally {
      alloc.free(buf);
      alloc.free(countPtr);
      alloc.free(errPtr);
    }
  }

  /// Half-closes TCP writes on [connection].
  void connCloseWrite(int connection, {int token = noCancel}) {
    final alloc = _NativeAlloc.instance;
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _connCloseWrite(connection, token, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok && status != TailcatStatus.closed) {
        throw TailcatApiException(status, err ?? 'tc_conn_close_write failed');
      }
    } finally {
      alloc.free(errPtr);
    }
  }

  /// Best-effort bounded drain of TCP shutdown traffic on [clientHandle].
  void drain(int clientHandle, {required Duration timeout}) {
    final token = tokenNew(timeout: timeout);
    final alloc = _NativeAlloc.instance;
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      _drain(clientHandle, token, errPtr);
      _takeCString(errPtr.value);
    } finally {
      alloc.free(errPtr);
      closeHandle(token);
    }
  }

  /// Allocates a native byte buffer; release with [freeBuffer].
  Pointer<Uint8> allocateBuffer(int bytes) =>
      _NativeAlloc.instance.calloc<Uint8>(bytes, 1);

  /// Releases a buffer allocated by [allocateBuffer].
  void freeBuffer(Pointer<Uint8> ptr) => _NativeAlloc.instance.free(ptr);

  // --- Server primitives (used by integration tests) ---

  @visibleForTesting
  int serverNew(Map<String, dynamic> config) {
    final alloc = _NativeAlloc.instance;
    final cfgPtr = alloc.allocateUtf8(json.encode(config));
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _serverNew(cfgPtr, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_server_new failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(cfgPtr);
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  @visibleForTesting
  void serverStart(int server, {int token = noCancel}) {
    final alloc = _NativeAlloc.instance;
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _serverStart(server, token, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_server_start failed');
      }
    } finally {
      alloc.free(errPtr);
    }
  }

  @visibleForTesting
  int serverListenTcp(int server, int port, {int token = noCancel}) {
    final alloc = _NativeAlloc.instance;
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status =
          _serverListen(server, token, port, TailcatNetwork.tcp, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_server_listen failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  @visibleForTesting
  int listenerAccept(int listener, {int token = noCancel}) {
    final alloc = _NativeAlloc.instance;
    final outPtr = alloc.calloc<Uint64>(1, sizeOf<Uint64>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _listenerAccept(listener, token, outPtr, errPtr);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok) {
        throw TailcatApiException(status, err ?? 'tc_listener_accept failed');
      }
      return outPtr.value;
    } finally {
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  @visibleForTesting
  Map<String, dynamic> info(int handle, {int token = noCancel}) {
    final alloc = _NativeAlloc.instance;
    final outPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    final errPtr = alloc.calloc<Pointer<Uint8>>(1, sizeOf<Pointer<Uint8>>());
    try {
      final status = _info(handle, token, outPtr, errPtr);
      final out = _takeCString(outPtr.value);
      final err = _takeCString(errPtr.value);
      if (status != TailcatStatus.ok || out == null) {
        throw TailcatApiException(status, err ?? 'tc_info failed');
      }
      return json.decode(out) as Map<String, dynamic>;
    } finally {
      alloc.free(outPtr);
      alloc.free(errPtr);
    }
  }

  String? _takeCString(Pointer<Uint8> ptr) {
    if (ptr == nullptr) return null;
    try {
      return _readCString(ptr);
    } finally {
      _free(ptr.cast<Void>());
    }
  }
}
