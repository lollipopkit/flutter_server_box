import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:server_box/core/tailscale/bindings.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

/// Lifecycle phase of a userspace Tailscale node.
enum TailscaleBackendState {
  noState,
  needsLogin,
  needsMachineAuth,
  stopped,
  starting,
  running;

  static TailscaleBackendState fromWire(String? raw) => switch (raw) {
    'NeedsLogin' => needsLogin,
    'NeedsMachineAuth' => needsMachineAuth,
    'Stopped' => stopped,
    'Starting' => starting,
    'Running' => running,
    _ => noState,
  };
}

/// Snapshot of a userspace Tailscale node's runtime state.
final class TailscaleNodeState {
  const TailscaleNodeState({
    this.state = TailscaleBackendState.stopped,
    this.authUrl,
    this.tailnet,
    this.selfName,
    this.selfDnsName,
    this.ips = const [],
    this.lastError,
  });

  final TailscaleBackendState state;
  final String? authUrl;
  final String? tailnet;
  final String? selfName;
  final String? selfDnsName;
  final List<String> ips;
  final String? lastError;

  bool get isRunning => state == TailscaleBackendState.running;
  bool get needsLogin => state == TailscaleBackendState.needsLogin;
  String? get ipv4 => ips.where((e) => !e.contains(':')).firstOrNull;
  String? get primaryIp => ipv4 ?? ips.firstOrNull;

  factory TailscaleNodeState.fromJson(Map<String, dynamic> json) {
    final rawIps = json['ips'];
    return TailscaleNodeState(
      state: TailscaleBackendState.fromWire(json['state'] as String?),
      authUrl: _nonEmpty(json['authUrl'] as String?),
      tailnet: _nonEmpty(json['tailnet'] as String?),
      selfName: _nonEmpty(json['selfName'] as String?),
      selfDnsName: _nonEmpty(json['selfDnsName'] as String?),
      ips: rawIps is List
          ? [for (final ip in rawIps) if (ip is String && ip.isNotEmpty) ip]
          : const [],
      lastError: _nonEmpty(json['lastError'] as String?),
    );
  }

  static String? _nonEmpty(String? v) =>
      v == null || v.isEmpty ? null : v;

  @override
  bool operator ==(Object other) =>
      other is TailscaleNodeState &&
      state == other.state &&
      authUrl == other.authUrl &&
      tailnet == other.tailnet &&
      selfName == other.selfName &&
      selfDnsName == other.selfDnsName &&
      lastError == other.lastError &&
      ips.length == other.ips.length &&
      [for (var i = 0; i < ips.length; i++) ips[i] == other.ips[i]]
          .every((e) => e);

  @override
  int get hashCode => Object.hash(
    state,
    authUrl,
    tailnet,
    selfName,
    selfDnsName,
    lastError,
    Object.hashAll(ips),
  );
}

/// An open bidirectional byte stream dialed over a userspace Tailscale node.
abstract interface class TailscaleConn {
  /// Incoming bytes from the remote peer.
  Stream<Uint8List> get stream;

  /// Sends [data] to the remote peer.
  Future<void> write(Uint8List data);

  /// Flushes any queued outbound writes.
  Future<void> flush();

  /// Closes the connection cleanly.
  Future<void> close();

  /// Force-closes the connection immediately.
  void destroy();

  /// Completes when the connection is closed or fails.
  Future<void> get done;
}

/// Abstraction over the userspace Tailscale backend so tests can inject a fake
/// engine without starting a real `tsnet` node.
abstract interface class TailscaleEngine {
  bool get isAvailable;

  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  });

  int lookupNode(String accountId);

  Future<void> startNode(int handle);

  Future<void> startLoginInteractive(int handle);

  Future<void> waitUp(int handle, Duration timeout);

  Future<TailscaleNodeState> getState(int handle);

  Future<String> statusJson(int handle, Duration timeout);

  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  );

  Future<void> logoutNode(int handle, Duration timeout);

  Future<void> closeNode(int handle);
}

/// Default [TailscaleEngine] backed by `native/tailscale` (`serverbox_tsnet`).
final class NativeTailscaleEngine implements TailscaleEngine {
  const NativeTailscaleEngine();

  @override
  bool get isAvailable => TailscaleNativeBindings.tryLoad() != null;

  @override
  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  }) async {
    final hostname = account.hostname?.trim();
    final effectiveHost =
        hostname != null && hostname.isNotEmpty ? hostname : defaultHostname;
    final authKey = account.authMode == TailscaleAuthMode.authKey
        ? (account.authKey?.trim() ?? '')
        : '';
    final controlUrl = account.controlUrl?.trim() ?? '';
    final (code, handle) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      return b.open(
        accountId: account.id,
        stateDir: stateDir,
        hostname: effectiveHost,
        controlUrl: controlUrl,
        authKey: authKey,
        ephemeral: account.ephemeral,
      );
    });
    if (code != 0 || handle <= 0) {
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: 'Failed to open Tailscale node for ${account.name} (code $code)',
      );
    }
    return handle;
  }

  @override
  int lookupNode(String accountId) {
    final b = TailscaleNativeBindings.tryLoad();
    if (b == null) return 0;
    return b.lookup(accountId);
  }

  @override
  Future<void> startNode(int handle) async {
    final (code, err) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      final c = b.start(handle);
      return (c, c == 0 ? null : b.lastError(handle));
    });
    if (code != 0) {
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: err ?? 'Failed to start Tailscale node (code $code)',
      );
    }
  }

  @override
  Future<void> startLoginInteractive(int handle) async {
    final (code, err) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      final c = b.startLoginInteractive(handle);
      return (c, c == 0 ? null : b.lastError(handle));
    });
    if (code != 0) {
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: err ?? 'Failed to start Tailscale interactive sign-in (code $code)',
      );
    }
  }

  @override
  Future<void> waitUp(int handle, Duration timeout) async {
    final timeoutMs = timeout.inMilliseconds;
    final (code, err, stateRaw) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      final c = b.waitUp(handle, timeoutMs);
      if (c == 0) return (0, null, null);
      final (_, s) = b.getStateJson(handle);
      return (c, b.lastError(handle), s);
    });
    if (code == 0) return;
    String? authUrl;
    if (stateRaw != null) {
      try {
        final map = jsonDecode(stateRaw);
        if (map is Map<String, dynamic>) {
          authUrl = TailscaleNodeState.fromJson(map).authUrl;
        }
      } catch (_) {}
    }
    throw TailscaleErr(
      type: TailscaleErr.typeFromCode(code),
      message: err ?? 'Tailscale node not ready (code $code)',
      authUrl: authUrl,
    );
  }

  @override
  Future<TailscaleNodeState> getState(int handle) async {
    final (code, raw) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      return b.getStateJson(handle);
    });
    if (code != 0 || raw == null) {
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: 'Failed to read Tailscale node state (code $code)',
      );
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const TailscaleErr(
        type: TailscaleErrType.internal,
        message: 'Malformed Tailscale node state JSON',
      );
    }
    return TailscaleNodeState.fromJson(decoded);
  }

  @override
  Future<String> statusJson(int handle, Duration timeout) async {
    final timeoutMs = timeout.inMilliseconds;
    final (code, raw, err) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      final (c, j) = b.statusJson(handle, timeoutMs);
      return (c, j, c == 0 ? null : b.lastError(handle));
    });
    if (code != 0 || raw == null) {
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: err ?? 'Failed to read Tailscale status (code $code)',
      );
    }
    return raw;
  }

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) async {
    final timeoutMs = timeout.inMilliseconds;
    final (code, connId, err, stateRaw) = await Isolate.run(() {
      final b = TailscaleNativeBindings.requireLoaded();
      final (c, id) = b.dialTcp(handle, host, port, timeoutMs);
      if (c == 0) return (0, id, null, null);
      final (_, s) = b.getStateJson(handle);
      return (c, 0, b.lastError(handle), s);
    });
    if (code != 0 || connId <= 0) {
      String? authUrl;
      if (stateRaw != null) {
        try {
          final map = jsonDecode(stateRaw);
          if (map is Map<String, dynamic>) {
            authUrl = TailscaleNodeState.fromJson(map).authUrl;
          }
        } catch (_) {}
      }
      throw TailscaleErr(
        type: TailscaleErr.typeFromCode(code),
        message: err ?? 'Tailscale dial to $host:$port failed (code $code)',
        authUrl: authUrl,
      );
    }
    return _NativeTailscaleConn(connId);
  }

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {
    final timeoutMs = timeout.inMilliseconds;
    await Isolate.run(() {
      final b = TailscaleNativeBindings.tryLoad();
      b?.logout(handle, timeoutMs);
    });
  }

  @override
  Future<void> closeNode(int handle) async {
    await Isolate.run(() {
      final b = TailscaleNativeBindings.tryLoad();
      b?.close(handle);
    });
  }
}

/// Native `sbm_ts_conn_*` stream bridged off the UI thread via a dedicated
/// reader isolate. Closing [connId] from any isolate immediately unblocks the
/// reader's `sbm_ts_conn_read` call.
final class _NativeTailscaleConn implements TailscaleConn {
  _NativeTailscaleConn(this._connId) {
    _startReader();
  }

  static const _readChunkSize = 32 * 1024;
  static const _writeTimeoutMs = 30 * 1000;

  final int _connId;
  final _controller = StreamController<Uint8List>();
  final _done = Completer<void>();
  ReceivePort? _receivePort;
  Future<void> _writeChain = Future<void>.value();
  var _closed = false;

  void _startReader() {
    final port = ReceivePort();
    _receivePort = port;
    port.listen((message) {
      if (message is Uint8List) {
        if (!_controller.isClosed) _controller.add(message);
        return;
      }
      if (message is int) {
        // 0 or -9 (EOF) = clean end; negative error = stream error.
        if (message != 0 && message != -9 && !_closed && !_controller.isClosed) {
          _controller.addError(
            TailscaleErr(
              type: TailscaleErr.typeFromCode(message),
              message: 'Tailscale connection read failed (code $message)',
            ),
          );
        }
        _finish();
      }
    });

    unawaited(
      Isolate.spawn(
        _nativeReadLoop,
        (_connId, port.sendPort, _readChunkSize),
        debugName: 'tailscale-conn-$_connId',
      ).then((_) {
        if (_closed) {
          _closeNative();
        }
      }, onError: (Object e, StackTrace s) {
        if (!_controller.isClosed) _controller.addError(e, s);
        _finish();
      }),
    );
  }

  static void _nativeReadLoop((int, SendPort, int) args) {
    final (connId, sendPort, chunkSize) = args;
    final bindings = TailscaleNativeBindings.tryLoad();
    if (bindings == null) {
      sendPort.send(-11);
      return;
    }
    while (true) {
      final (code, bytes) = bindings.connRead(connId, chunkSize, 0);
      if (bytes.isNotEmpty) {
        sendPort.send(bytes);
      }
      if (code != 0) {
        sendPort.send(code);
        return;
      }
    }
  }

  @override
  Stream<Uint8List> get stream => _controller.stream;

  @override
  Future<void> write(Uint8List data) {
    if (_closed || data.isEmpty) return Future<void>.value();
    final copy = Uint8List.fromList(data);
    final next = _writeChain.then((_) async {
      if (_closed) return;
      final connId = _connId;
      final code = await Isolate.run(() {
        final b = TailscaleNativeBindings.requireLoaded();
        var offset = 0;
        while (offset < copy.length) {
          final slice = offset == 0
              ? copy
              : Uint8List.sublistView(copy, offset);
          final (c, written) = b.connWrite(connId, slice, _writeTimeoutMs);
          if (c != 0) return c;
          if (written <= 0) return -10;
          offset += written;
        }
        return 0;
      });
      if (code != 0 && !_closed) {
        throw TailscaleErr(
          type: TailscaleErr.typeFromCode(code),
          message: 'Tailscale connection write failed (code $code)',
        );
      }
    });
    _writeChain = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<void> flush() => _writeChain;

  @override
  Future<void> close() async {
    if (!_closed) {
      await _writeChain;
    }
    destroy();
    await done;
  }

  @override
  void destroy() {
    if (_closed) return;
    _closed = true;
    _closeNative();
  }

  void _closeNative() {
    TailscaleNativeBindings.tryLoad()?.connClose(_connId);
  }

  void _finish() {
    _closed = true;
    _receivePort?.close();
    _receivePort = null;
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
    if (!_done.isCompleted) {
      _done.complete();
    }
  }

  @override
  Future<void> get done => _done.future;
}
