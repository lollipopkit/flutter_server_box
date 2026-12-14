import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:server_box/core/tailscale/errors.dart';

typedef _OpenNative =
    ffi.Int32 Function(
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Int32,
      ffi.Pointer<ffi.Int32>,
    );
typedef _OpenDart =
    int Function(
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      int,
      ffi.Pointer<ffi.Int32>,
    );

typedef _LookupNative = ffi.Int32 Function(ffi.Pointer<Utf8>);
typedef _LookupDart = int Function(ffi.Pointer<Utf8>);

typedef _SetDeletedNative =
    ffi.Int32 Function(ffi.Pointer<Utf8>, ffi.Int32);
typedef _SetDeletedDart = int Function(ffi.Pointer<Utf8>, int);

typedef _HandleOpNative = ffi.Int32 Function(ffi.Int32);
typedef _HandleOpDart = int Function(int);

typedef _HandleTimeoutNative = ffi.Int32 Function(ffi.Int32, ffi.Int32);
typedef _HandleTimeoutDart = int Function(int, int);

typedef _GetStrNative =
    ffi.Int32 Function(ffi.Int32, ffi.Pointer<ffi.Pointer<Utf8>>);
typedef _GetStrDart = int Function(int, ffi.Pointer<ffi.Pointer<Utf8>>);

typedef _GetStrTimeoutNative =
    ffi.Int32 Function(ffi.Int32, ffi.Int32, ffi.Pointer<ffi.Pointer<Utf8>>);
typedef _GetStrTimeoutDart =
    int Function(int, int, ffi.Pointer<ffi.Pointer<Utf8>>);

typedef _DialTcpNative =
    ffi.Int32 Function(
      ffi.Int32,
      ffi.Pointer<Utf8>,
      ffi.Int32,
      ffi.Int32,
      ffi.Pointer<ffi.Int32>,
      ffi.Pointer<ffi.Pointer<Utf8>>,
    );
typedef _DialTcpDart =
    int Function(
      int,
      ffi.Pointer<Utf8>,
      int,
      int,
      ffi.Pointer<ffi.Int32>,
      ffi.Pointer<ffi.Pointer<Utf8>>,
    );

typedef _ConnIoNative =
    ffi.Int32 Function(
      ffi.Int32,
      ffi.Pointer<ffi.Void>,
      ffi.Int32,
      ffi.Int32,
      ffi.Pointer<ffi.Int32>,
    );
typedef _ConnIoDart =
    int Function(
      int,
      ffi.Pointer<ffi.Void>,
      int,
      int,
      ffi.Pointer<ffi.Int32>,
    );

typedef _FreeStrNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _FreeStrDart = void Function(ffi.Pointer<Utf8>);

typedef _TailcatValidateAddrNative =
    ffi.Int32 Function(ffi.Pointer<Utf8>, ffi.Pointer<ffi.Pointer<Utf8>>);
typedef _TailcatValidateAddrDart =
    int Function(ffi.Pointer<Utf8>, ffi.Pointer<ffi.Pointer<Utf8>>);

typedef _TailcatDialTcpNative =
    ffi.Int32 Function(
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      ffi.Int32,
      ffi.Int32,
      ffi.Pointer<ffi.Int32>,
      ffi.Pointer<ffi.Pointer<Utf8>>,
    );
typedef _TailcatDialTcpDart =
    int Function(
      ffi.Pointer<Utf8>,
      ffi.Pointer<Utf8>,
      int,
      int,
      ffi.Pointer<ffi.Int32>,
      ffi.Pointer<ffi.Pointer<Utf8>>,
    );

/// Low-level `dart:ffi` wrapper over `native/tailscale` (`serverbox_tsnet`).
///
/// The native library stores active node and connection handles in process-wide
/// Go maps, so both the main isolate and background isolates (such as SFTP
/// transfer workers) can open or look up symbols against the same running node.
final class TailscaleNativeBindings {
  TailscaleNativeBindings._(ffi.DynamicLibrary lib)
    : _open = lib.lookupFunction<_OpenNative, _OpenDart>('sbm_ts_open'),
      _lookup = lib.lookupFunction<_LookupNative, _LookupDart>(
        'sbm_ts_lookup',
      ),
      _start = lib.lookupFunction<_HandleOpNative, _HandleOpDart>(
        'sbm_ts_start',
      ),
      _startLoginInteractive = lib
          .lookupFunction<_HandleOpNative, _HandleOpDart>(
            'sbm_ts_start_login_interactive',
          ),
      _waitUp = lib.lookupFunction<_HandleTimeoutNative, _HandleTimeoutDart>(
        'sbm_ts_wait_up',
      ),
      _getStateJson = lib.lookupFunction<_GetStrNative, _GetStrDart>(
        'sbm_ts_get_state_json',
      ),
      _statusJson = lib
          .lookupFunction<_GetStrTimeoutNative, _GetStrTimeoutDart>(
            'sbm_ts_status_json',
          ),
      _dialTcp = lib.lookupFunction<_DialTcpNative, _DialTcpDart>(
        'sbm_ts_dial_tcp',
      ),
      _connRead = lib.lookupFunction<_ConnIoNative, _ConnIoDart>(
        'sbm_ts_conn_read',
      ),
      _connWrite = lib.lookupFunction<_ConnIoNative, _ConnIoDart>(
        'sbm_ts_conn_write',
      ),
      _connCloseWrite = lib.lookupFunction<_HandleOpNative, _HandleOpDart>(
        'sbm_ts_conn_close_write',
      ),
      _connClose = lib.lookupFunction<_HandleOpNative, _HandleOpDart>(
        'sbm_ts_conn_close',
      ),
      _logout = lib.lookupFunction<_HandleTimeoutNative, _HandleTimeoutDart>(
        'sbm_ts_logout',
      ),
      _close = lib.lookupFunction<_HandleOpNative, _HandleOpDart>(
        'sbm_ts_close',
      ),
      _setAccountDeleted = lib
          .lookupFunction<_SetDeletedNative, _SetDeletedDart>(
            'sbm_ts_set_account_deleted',
          ),
      _lastError = lib.lookupFunction<_GetStrNative, _GetStrDart>(
        'sbm_ts_last_error',
      ),
      _freeString = lib.lookupFunction<_FreeStrNative, _FreeStrDart>(
        'sbm_ts_free_string',
      ),
      _tailcatValidateAddr = lib
          .lookupFunction<_TailcatValidateAddrNative, _TailcatValidateAddrDart>(
            'sbm_tc_validate_addr',
          ),
      _tailcatDialTcp = lib
          .lookupFunction<_TailcatDialTcpNative, _TailcatDialTcpDart>(
            'sbm_tc_dial_tcp',
          );

  static TailscaleNativeBindings? _cached;
  static bool _loadAttempted = false;

  /// Loads the `serverbox_tsnet` library for the current platform, or returns
  /// null when this build does not bundle it (for example a test build without
  /// Go enabled).
  static TailscaleNativeBindings? tryLoad() {
    if (_loadAttempted) return _cached;
    _loadAttempted = true;
    final lib = _openLibrary();
    if (lib == null) return null;
    try {
      _cached = TailscaleNativeBindings._(lib);
      return _cached;
    } catch (_) {
      return null;
    }
  }

  /// Loads [TailscaleNativeBindings] or throws [TailscaleErrType.unavailable].
  static TailscaleNativeBindings requireLoaded() {
    final loaded = tryLoad();
    if (loaded == null) {
      throw const TailscaleErr(
        type: TailscaleErrType.unavailable,
        message: 'Userspace Tailscale native library is not bundled in this build',
      );
    }
    return loaded;
  }

  static const _isRelease = bool.fromEnvironment('dart.vm.product');

  static ffi.DynamicLibrary? _openLibrary() {
    final exeDir = File(Platform.resolvedExecutable).parent.uri;
    if (Platform.isIOS) {
      final iosPaths = <String>[
        exeDir
            .resolve('Frameworks/serverbox_tsnet.framework/serverbox_tsnet')
            .toFilePath(),
        'serverbox_tsnet.framework/serverbox_tsnet',
      ];
      for (final p in iosPaths) {
        try {
          return ffi.DynamicLibrary.open(p);
        } catch (_) {}
      }
      try {
        final proc = ffi.DynamicLibrary.process();
        if (proc.providesSymbol('sbm_ts_open')) return proc;
      } catch (_) {}
      return null;
    }
    final names = <String>[
      if (Platform.isMacOS) ...[
        // Flutter packages macOS native assets as frameworks in app builds.
        exeDir
            .resolve('../Frameworks/serverbox_tsnet.framework/serverbox_tsnet')
            .toFilePath(),
        exeDir
            .resolve('../Frameworks/libserverbox_tsnet.dylib')
            .toFilePath(),
        if (!_isRelease) ...[
          'libserverbox_tsnet.dylib',
          'build/native_assets/macos/libserverbox_tsnet.dylib',
        ],
      ],
      if (Platform.isLinux) ...[
        // Flutter bundles Linux native assets under `<bundle>/lib/` beside the
        // executable; never search the working directory in release builds.
        exeDir.resolve('lib/libserverbox_tsnet.so').toFilePath(),
        'libserverbox_tsnet.so',
        if (!_isRelease) 'build/native_assets/linux/libserverbox_tsnet.so',
      ],
      if (Platform.isAndroid) 'libserverbox_tsnet.so',
      if (Platform.isWindows) ...[
        exeDir.resolve('serverbox_tsnet.dll').toFilePath(),
        if (!_isRelease) ...[
          'serverbox_tsnet.dll',
          r'build\native_assets\windows\serverbox_tsnet.dll',
        ],
      ],
    ];
    for (final name in names) {
      try {
        return ffi.DynamicLibrary.open(name);
      } catch (_) {}
    }
    try {
      final proc = ffi.DynamicLibrary.process();
      if (proc.providesSymbol('sbm_ts_open')) return proc;
    } catch (_) {}
    return null;
  }

  final _OpenDart _open;
  final _LookupDart _lookup;
  final _HandleOpDart _start;
  final _HandleOpDart _startLoginInteractive;
  final _HandleTimeoutDart _waitUp;
  final _GetStrDart _getStateJson;
  final _GetStrTimeoutDart _statusJson;
  final _DialTcpDart _dialTcp;
  final _ConnIoDart _connRead;
  final _ConnIoDart _connWrite;
  final _HandleOpDart _connCloseWrite;
  final _HandleOpDart _connClose;
  final _HandleTimeoutDart _logout;
  final _HandleOpDart _close;
  final _SetDeletedDart _setAccountDeleted;
  final _GetStrDart _lastError;
  final _FreeStrDart _freeString;
  final _TailcatValidateAddrDart _tailcatValidateAddr;
  final _TailcatDialTcpDart _tailcatDialTcp;

  (int code, int handle) open({
    required String accountId,
    required String stateDir,
    String hostname = '',
    String controlUrl = '',
    String authKey = '',
    bool ephemeral = false,
  }) {
    final accPtr = accountId.toNativeUtf8();
    final dirPtr = stateDir.toNativeUtf8();
    final hostPtr = hostname.toNativeUtf8();
    final ctrlPtr = controlUrl.toNativeUtf8();
    final keyPtr = authKey.toNativeUtf8();
    final outHandle = calloc<ffi.Int32>();
    try {
      final code = _open(
        accPtr,
        dirPtr,
        hostPtr,
        ctrlPtr,
        keyPtr,
        ephemeral ? 1 : 0,
        outHandle,
      );
      return (code, outHandle.value);
    } finally {
      calloc.free(accPtr);
      calloc.free(dirPtr);
      calloc.free(hostPtr);
      calloc.free(ctrlPtr);
      calloc.free(keyPtr);
      calloc.free(outHandle);
    }
  }

  int lookup(String accountId) {
    final ptr = accountId.toNativeUtf8();
    try {
      return _lookup(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  int start(int handle) => _start(handle);

  int startLoginInteractive(int handle) => _startLoginInteractive(handle);

  int waitUp(int handle, int timeoutMs) => _waitUp(handle, timeoutMs);

  (int code, String? json) getStateJson(int handle) {
    final outPtr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _getStateJson(handle, outPtr);
      final strPtr = outPtr.value;
      if (strPtr == ffi.nullptr) return (code, null);
      try {
        return (code, strPtr.toDartString());
      } finally {
        _freeString(strPtr);
      }
    } finally {
      calloc.free(outPtr);
    }
  }

  (int code, String? json) statusJson(int handle, int timeoutMs) {
    final outPtr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _statusJson(handle, timeoutMs, outPtr);
      final strPtr = outPtr.value;
      if (strPtr == ffi.nullptr) return (code, null);
      try {
        return (code, strPtr.toDartString());
      } finally {
        _freeString(strPtr);
      }
    } finally {
      calloc.free(outPtr);
    }
  }

  (int code, int connId, String? error) dialTcp(
    int handle,
    String host,
    int port,
    int timeoutMs,
  ) {
    final hostPtr = host.toNativeUtf8();
    final outConn = calloc<ffi.Int32>();
    final outErr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _dialTcp(handle, hostPtr, port, timeoutMs, outConn, outErr);
      final errPtr = outErr.value;
      String? error;
      if (errPtr != ffi.nullptr) {
        try {
          final msg = errPtr.toDartString();
          error = msg.isEmpty ? null : msg;
        } finally {
          _freeString(errPtr);
        }
      }
      return (code, outConn.value, error);
    } finally {
      calloc.free(hostPtr);
      calloc.free(outConn);
      calloc.free(outErr);
    }
  }

  /// Reads at most [buf]'s capacity into it. The bytes are a view of [buf],
  /// valid until its next use: copy them before reading again.
  (int code, Uint8List bytes) connRead(int connId, ConnBuffer buf, int timeoutMs) {
    buf._len.value = 0;
    final code = _connRead(
      connId,
      buf._data.cast<ffi.Void>(),
      buf.capacity,
      timeoutMs,
      buf._len,
    );
    final n = buf._len.value;
    if (n <= 0) return (code, Uint8List(0));
    final clamped = n > buf.capacity ? buf.capacity : n;
    return (code, buf._data.asTypedList(clamped));
  }

  /// Writes the start of [data], at most [buf]'s capacity, through [buf];
  /// answers how much went.
  (int code, int written) connWrite(
    int connId,
    ConnBuffer buf,
    Uint8List data,
    int timeoutMs,
  ) {
    if (data.isEmpty) return (0, 0);
    final n = data.length < buf.capacity ? data.length : buf.capacity;
    buf._data.asTypedList(n).setRange(0, n, data);
    buf._len.value = 0;
    final code = _connWrite(
      connId,
      buf._data.cast<ffi.Void>(),
      n,
      timeoutMs,
      buf._len,
    );
    return (code, buf._len.value);
  }

  int connCloseWrite(int connId) => _connCloseWrite(connId);

  int connClose(int connId) => _connClose(connId);

  int logout(int handle, int timeoutMs) => _logout(handle, timeoutMs);

  int close(int handle) => _close(handle);

  int setAccountDeleted(String accountId, {required bool deleted}) {
    final ptr = accountId.toNativeUtf8();
    try {
      return _setAccountDeleted(ptr, deleted ? 1 : 0);
    } finally {
      calloc.free(ptr);
    }
  }

  String? lastError(int handle) {
    final outPtr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _lastError(handle, outPtr);
      final strPtr = outPtr.value;
      if (code != 0 || strPtr == ffi.nullptr) return null;
      try {
        final msg = strPtr.toDartString();
        return msg.isEmpty ? null : msg;
      } finally {
        _freeString(strPtr);
      }
    } finally {
      calloc.free(outPtr);
    }
  }

  (int code, String? error) validateTailcatAddr(String address) {
    final addrPtr = address.toNativeUtf8();
    final outErr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _tailcatValidateAddr(addrPtr, outErr);
      final errPtr = outErr.value;
      String? error;
      if (errPtr != ffi.nullptr) {
        try {
          final msg = errPtr.toDartString();
          error = msg.isEmpty ? null : msg;
        } finally {
          _freeString(errPtr);
        }
      }
      return (code, error);
    } finally {
      calloc.free(addrPtr);
      calloc.free(outErr);
    }
  }

  (int code, int connId, String? error) dialTailcatTcp(
    String address,
    String derpMapUrl,
    int port,
    int timeoutMs,
  ) {
    final addrPtr = address.toNativeUtf8();
    final derpPtr = derpMapUrl.toNativeUtf8();
    final outConn = calloc<ffi.Int32>();
    final outErr = calloc<ffi.Pointer<Utf8>>();
    try {
      final code = _tailcatDialTcp(
        addrPtr,
        derpPtr,
        port,
        timeoutMs,
        outConn,
        outErr,
      );
      final errPtr = outErr.value;
      String? error;
      if (errPtr != ffi.nullptr) {
        try {
          final msg = errPtr.toDartString();
          error = msg.isEmpty ? null : msg;
        } finally {
          _freeString(errPtr);
        }
      }
      return (code, outConn.value, error);
    } finally {
      calloc.free(addrPtr);
      calloc.free(derpPtr);
      calloc.free(outConn);
      calloc.free(outErr);
    }
  }
}

/// Native memory a connection's reader or writer keeps for its whole life:
/// one allocation, rather than one (zeroed) per read or write.
final class ConnBuffer {
  factory ConnBuffer(int capacity) {
    RangeError.checkValueInInterval(capacity, 1, 0x7fffffff, 'capacity');
    final data = malloc<ffi.Uint8>(capacity);
    try {
      final len = calloc<ffi.Int32>();
      return ConnBuffer._(capacity, data, len);
    } catch (_) {
      malloc.free(data);
      rethrow;
    }
  }

  ConnBuffer._(this.capacity, this._data, this._len);

  final int capacity;
  final ffi.Pointer<ffi.Uint8> _data;
  final ffi.Pointer<ffi.Int32> _len;
  var _freed = false;

  void free() {
    if (_freed) return;
    _freed = true;
    malloc.free(_data);
    calloc.free(_len);
  }
}
