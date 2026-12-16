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

  /// Half-closes the outbound write stream without closing inbound reads.
  Future<void> closeWrite();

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

  /// Validates a Tailcat `tc...` address via the native bridge.
  ///
  /// Returns `true` when valid, `false` when malformed
  /// ([TailscaleErrType.invalidArg]), or throws [TailscaleErr] when the native
  /// library is not loaded or hits an internal error.
  bool validateTailcatAddr(String address);

  /// Dials a TCP port on a remote Tailcat peer using an ephemeral client.
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  });

  Future<void> logoutNode(int handle, Duration timeout);

  Future<void> closeNode(int handle);

  /// Marks or clears [accountId] in the process-wide native deleted blocklist
  /// so background worker isolates cannot reopen a deleted account from a
  /// stale snapshot.
  void setAccountDeleted(String accountId, {required bool deleted});
}

/// Default [TailscaleEngine] backed by `native/tailscale` (`serverbox_tsnet`).
final class NativeTailscaleEngine implements TailscaleEngine {
  const NativeTailscaleEngine();

  /// Optional per-isolate port receiving `('tailscaleConnOpened', connId)` /
  /// `('tailscaleConnClosed', connId)` tuples as soon as a native connection
  /// handle is allocated inside `dialTcp` or closed (for worker-exit cleanup).
  static SendPort? connLifecyclePort;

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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message:
            'Failed to open Tailscale node for ${account.name}: '
            '${TailscaleErr.defaultMessage(type)}',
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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: err ?? TailscaleErr.defaultMessage(type),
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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: err ?? TailscaleErr.defaultMessage(type),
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
    final type = TailscaleErr.typeFromCode(code);
    throw TailscaleErr(
      type: type,
      message: err ?? TailscaleErr.defaultMessage(type),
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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: TailscaleErr.defaultMessage(type),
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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: err ?? TailscaleErr.defaultMessage(type),
      );
    }
    return raw;
  }

  Future<TailscaleConn> _dialInIsolate(
    (int code, int connId, String? err, String? stateRaw) Function(
      TailscaleNativeBindings b,
    )
    dialFn,
  ) async {
    final owner = Isolate.current;
    final lifecyclePort = connLifecyclePort;
    final (code, connId, err, stateRaw) = await Isolate.run(() async {
      final ownerExit = ReceivePort();
      var ownerDead = false;
      ownerExit.listen((_) => ownerDead = true);
      owner.addOnExitListener(ownerExit.sendPort);
      try {
        final b = TailscaleNativeBindings.requireLoaded();
        final (c, id, dialErr, state) = dialFn(b);
        if (c == 0) {
          // Yield once so an exit signal already queued for a killed owner is
          // observed before handing off the native handle.
          await Future<void>.delayed(Duration.zero);
          if (ownerDead && id > 0) {
            b.connClose(id);
            return (-10, 0, 'Owning isolate exited while dialing', null);
          }
          // Report handle ownership immediately before leaving this helper
          // isolate so even a kill between `Isolate.run` return and
          // `_NativeTailscaleConn` construction still closes `id`.
          if (id > 0) {
            lifecyclePort?.send(('tailscaleConnOpened', id));
          }
          return (0, id, null, null);
        }
        return (c, 0, dialErr, state);
      } finally {
        owner.removeOnExitListener(ownerExit.sendPort);
        ownerExit.close();
      }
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
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: err ?? TailscaleErr.defaultMessage(type),
        authUrl: authUrl,
      );
    }
    return _NativeTailscaleConn(connId);
  }

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) {
    final timeoutMs = timeout.inMilliseconds;
    return _dialInIsolate((b) {
      final (c, id, dialErr) = b.dialTcp(handle, host, port, timeoutMs);
      if (c == 0) return (0, id, null, null);
      final (_, s) = b.getStateJson(handle);
      return (c, 0, dialErr ?? b.lastError(handle), s);
    });
  }

  @override
  bool validateTailcatAddr(String address) {
    final b = TailscaleNativeBindings.requireLoaded();
    final (code, err) = b.validateTailcatAddr(address);
    if (code == 0) return true;
    final type = TailscaleErr.typeFromCode(code);
    if (type == TailscaleErrType.invalidArg) return false;
    throw TailscaleErr(
      type: type,
      message: err ?? TailscaleErr.defaultMessage(type),
    );
  }

  @override
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  }) {
    final timeoutMs = timeout.inMilliseconds;
    final normalizedDerp = derpMapUrl?.trim() ?? '';
    return _dialInIsolate((b) {
      final (c, id, dialErr) = b.dialTailcatTcp(
        address,
        normalizedDerp,
        port,
        timeoutMs,
      );
      return (c, id, dialErr, null);
    });
  }

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {
    final timeoutMs = timeout.inMilliseconds;
    final code = await Isolate.run(() {
      final b = TailscaleNativeBindings.tryLoad();
      if (b == null) return -100;
      return b.logout(handle, timeoutMs);
    });
    if (code == -100) {
      throw TailscaleErr(
        type: TailscaleErrType.unavailable,
        message: TailscaleErr.defaultMessage(TailscaleErrType.unavailable),
      );
    }
    if (code != 0) {
      final type = TailscaleErr.typeFromCode(code);
      throw TailscaleErr(
        type: type,
        message: TailscaleErr.defaultMessage(type),
      );
    }
  }

  @override
  Future<void> closeNode(int handle) async {
    await Isolate.run(() {
      final b = TailscaleNativeBindings.tryLoad();
      b?.close(handle);
    });
  }

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {
    TailscaleNativeBindings.tryLoad()?.setAccountDeleted(
      accountId,
      deleted: deleted,
    );
  }
}

/// Native `sbm_ts_conn_*` stream bridged off the UI thread via dedicated reader
/// and writer isolates with credit-based read backpressure. Closing [connId]
/// from any isolate immediately unblocks any blocked native read or write.
final class _NativeTailscaleConn implements TailscaleConn {
  _NativeTailscaleConn(this._connId) {
    NativeTailscaleEngine.connLifecyclePort?.send((
      'tailscaleConnOpened',
      _connId,
    ));
    _controller = StreamController<Uint8List>(
      onListen: _onStreamResume,
      onResume: _onStreamResume,
      // Dart invokes `onCancel` when delivering normal stream completion too.
      // Keep the write side open after peer half-close EOF so callers can send
      // a final reply until they close the write side or the connection.
      onCancel: () {
        if (!_readDone) {
          destroy();
        }
      },
    );
    _writerPortCompleter.future.ignore();
    _startWriter();
    _startReader();
  }

  static const _readChunkSize = 32 * 1024;
  static const _maxInFlightChunks = 16;
  static const _writeTimeoutMs = 30 * 1000;
  static const _ownerExitedSentinel = 'ownerExited';

  final int _connId;
  late final StreamController<Uint8List> _controller;
  final _done = Completer<void>();
  final _writerPortCompleter = Completer<SendPort>();
  var _writerHasExited = false;
  Completer<int>? _activeWriteReply;
  ReceivePort? _writeReplyPort;
  StreamSubscription<Object?>? _writeReplySub;
  ReceivePort? _receivePort;
  ReceivePort? _readerErrorPort;
  ReceivePort? _readerExitPort;
  ReceivePort? _writerExitPort;
  var _writerHandshakePending = false;
  SendPort? _readerCtrlPort;
  var _heldCredits = 0;
  Future<void> _writeChain = Future<void>.value();
  Object? _writeFailure;
  StackTrace? _writeFailureStack;
  var _closed = false;
  var _nativeClosed = false;
  var _readDone = false;
  var _writeClosed = false;
  var _writeDrained = false;
  var _writerShutdownSent = false;

  void _onStreamResume() {
    if (_closed || _heldCredits <= 0) return;
    final grant = _heldCredits;
    _heldCredits = 0;
    _grantReadCredits(grant);
  }

  void _grantReadCredits(int count) {
    if (_closed || count <= 0) return;
    final port = _readerCtrlPort;
    if (port == null) {
      _heldCredits += count;
      return;
    }
    port.send(count);
  }

  void _startReader() {
    final port = ReceivePort();
    final errorPort = ReceivePort();
    final exitPort = ReceivePort();
    _receivePort = port;
    _readerErrorPort = errorPort;
    _readerExitPort = exitPort;

    void failReader(Object err, [StackTrace? st]) {
      if (!_readDone && !_closed && !_controller.isClosed) {
        _controller.addError(err, st);
      }
      _readDone = true;
      destroy();
      _finish();
    }

    port.listen((message) {
      if (message is SendPort) {
        _readerCtrlPort = message;
        if (_closed) {
          message.send(-1);
        } else if (_heldCredits > 0 && !_controller.isPaused) {
          final grant = _heldCredits;
          _heldCredits = 0;
          message.send(grant);
        }
        return;
      }
      if (message is TransferableTypedData) {
        if (_closed || _controller.isClosed) return;
        final bytes = message.materialize().asUint8List();
        if (bytes.isNotEmpty) {
          _controller.add(bytes);
        }
        if (!_controller.isPaused) {
          _grantReadCredits(1);
        } else {
          _heldCredits++;
        }
        return;
      }
      if (message case ('err', final String errMsg, final String stackStr)) {
        failReader(
          TailscaleErr(type: TailscaleErrType.io, message: errMsg),
          stackStr.isEmpty ? null : StackTrace.fromString(stackStr),
        );
        return;
      }
      if (message is int) {
        // 0 or -9 (EOF) = clean peer half-close; negative error = fatal error.
        if (message == 0 || message == -9) {
          _onReadDone();
        } else {
          final type = TailscaleErr.typeFromCode(message);
          failReader(
            TailscaleErr(
              type: type,
              message: TailscaleErr.defaultMessage(type),
            ),
          );
        }
      }
    });

    errorPort.listen((dynamic message) {
      final errMsg = message is List && message.isNotEmpty
          ? '${message[0]}'
          : '$message';
      final st = message is List && message.length > 1 && message[1] != null
          ? StackTrace.fromString('${message[1]}')
          : null;
      failReader(
        TailscaleErr(
          type: TailscaleErrType.io,
          message: 'Tailscale reader isolate failed: $errMsg',
        ),
        st,
      );
    });

    exitPort.listen((_) {
      // Yield one turn so any terminal EOF message already enqueued on `port`
      // is processed first, preserving half-close on clean EOF.
      unawaited(
        Future<void>.delayed(Duration.zero, () {
          if (!_readDone) {
            failReader(
              const TailscaleErr(
                type: TailscaleErrType.io,
                message: 'Tailscale reader isolate exited unexpectedly.',
              ),
            );
          }
          _closeReaderLifecyclePorts();
        }),
      );
    });

    unawaited(
      Isolate.spawn(
        _nativeReadLoop,
        (
          _connId,
          port.sendPort,
          _readChunkSize,
          _maxInFlightChunks,
          Isolate.current,
        ),
        onError: errorPort.sendPort,
        onExit: exitPort.sendPort,
        debugName: 'tailscale-reader-$_connId',
      ).then<void>((_) {
        if (_closed) {
          _closeNative();
        }
      }, onError: (Object e, StackTrace s) {
        _closeReaderLifecyclePorts();
        failReader(e, s);
      }),
    );
  }

  void _closeReaderLifecyclePorts() {
    _readerErrorPort?.close();
    _readerErrorPort = null;
    _readerExitPort?.close();
    _readerExitPort = null;
  }

  void _startWriter() {
    final handshakePort = ReceivePort();
    final exitPort = ReceivePort();
    _writerExitPort = exitPort;
    StreamSubscription<Object?>? handshakeSub;
    var handshakeClosed = false;
    _writerHandshakePending = true;
    void closeHandshake() {
      if (handshakeClosed) return;
      handshakeClosed = true;
      _writerHandshakePending = false;
      unawaited(handshakeSub?.cancel());
      handshakeSub = null;
      handshakePort.close();
    }

    late final StreamSubscription<Object?> exitSub;
    exitSub = exitPort.listen((_) {
      closeHandshake();
      _markWriterExited();
      if (!_writerPortCompleter.isCompleted) {
        const err = TailscaleErr(
          type: TailscaleErrType.io,
          message: 'Tailscale writer isolate exited unexpectedly.',
        );
        _recordWriteFailure(err, StackTrace.current);
        _writerPortCompleter.completeError(err);
      }
      unawaited(exitSub.cancel());
      exitPort.close();
      _writerExitPort = null;
    });

    handshakeSub = handshakePort.listen((msg) {
      if (msg is SendPort) {
        if (!_writerPortCompleter.isCompleted) {
          _writerPortCompleter.complete(msg);
        }
        if (_closed || _writerShutdownSent) {
          msg.send(null);
        }
      } else {
        const err = TailscaleErr(
          type: TailscaleErrType.internal,
          message: 'Tailscale writer isolate failed to initialize.',
        );
        _recordWriteFailure(err, StackTrace.current);
        if (!_writerPortCompleter.isCompleted) {
          _writerPortCompleter.completeError(err);
        }
        if (!_closed && !_controller.isClosed) {
          _controller.addError(err);
        }
        destroy();
      }
      closeHandshake();
    });

    unawaited(
      Isolate.spawn(
        _nativeWriteLoop,
        (_connId, handshakePort.sendPort, _writeTimeoutMs, Isolate.current),
        onExit: exitPort.sendPort,
        debugName: 'tailscale-writer-$_connId',
      ).then<void>((_) {}, onError: (Object e, StackTrace s) {
        closeHandshake();
        unawaited(exitSub.cancel());
        exitPort.close();
        _writerExitPort = null;
        _markWriterExited();
        _recordWriteFailure(e, s);
        if (!_writerPortCompleter.isCompleted) {
          _writerPortCompleter.completeError(e, s);
        }
        if (!_closed && !_controller.isClosed) {
          _controller.addError(e, s);
        }
        destroy();
      }),
    );
  }

  static Future<void> _nativeReadLoop(
    (int, SendPort, int, int, Isolate) args,
  ) async {
    final (connId, sendPort, chunkSize, initialCredits, owner) = args;
    final ctrlPort = ReceivePort();
    owner.addOnExitListener(ctrlPort.sendPort, response: -2);
    final ctrlIter = StreamIterator<Object?>(ctrlPort);
    var ownerExited = false;
    ConnBuffer? native;
    try {
      final bindings = TailscaleNativeBindings.tryLoad();
      if (bindings == null) {
        sendPort.send(-11);
        return;
      }
      final buf = native = ConnBuffer(chunkSize);
      sendPort.send(ctrlPort.sendPort);
      var credits = initialCredits;

      Future<bool> waitForCredits() async {
        while (credits <= 0) {
          if (!await ctrlIter.moveNext()) return false;
          final msg = ctrlIter.current;
          if (msg == -2) {
            ownerExited = true;
            return false;
          }
          if (msg is! int || msg <= 0) return false;
          credits += msg;
        }
        return true;
      }

      while (true) {
        if (!await waitForCredits()) {
          if (ownerExited) {
            bindings.connClose(connId);
            return;
          }
          sendPort.send(0);
          return;
        }
        final (code, bytes) = bindings.connRead(connId, buf, 0);
        if (bytes.isNotEmpty) {
          credits--;
          // The one copy: out of the native buffer, which the next read uses.
          sendPort.send(TransferableTypedData.fromList([bytes]));
        }
        if (code != 0) {
          sendPort.send(code);
          return;
        }
      }
    } catch (e, s) {
      sendPort.send(('err', '$e', '$s'));
    } finally {
      native?.free();
      owner.removeOnExitListener(ctrlPort.sendPort);
      await ctrlIter.cancel();
      ctrlPort.close();
    }
  }

  /// The most one native write takes; a larger payload goes in several.
  static const _writeChunkSize = 64 * 1024;

  static Future<void> _nativeWriteLoop(
    (int, SendPort, int, Isolate) args,
  ) async {
    final (connId, initPort, writeTimeoutMs, owner) = args;
    final cmdPort = ReceivePort();
    owner.addOnExitListener(cmdPort.sendPort, response: _ownerExitedSentinel);
    ConnBuffer? native;
    try {
      final bindings = TailscaleNativeBindings.tryLoad();
      if (bindings == null) {
        initPort.send(-11);
        return;
      }
      final buf = native = ConnBuffer(_writeChunkSize);
      initPort.send(cmdPort.sendPort);
      await for (final msg in cmdPort) {
        if (msg == null) break;
        if (msg == _ownerExitedSentinel) {
          bindings.connClose(connId);
          break;
        }
        if (msg case ('closeWrite', final SendPort reply)) {
          reply.send(bindings.connCloseWrite(connId));
          continue;
        }
        if (msg case (final TransferableTypedData payload, final SendPort reply)) {
          final bytes = payload.materialize().asUint8List();
          var offset = 0;
          var resultCode = 0;
          while (offset < bytes.length) {
            final chunk = Uint8List.sublistView(bytes, offset);
            final (code, written) = bindings.connWrite(
              connId,
              buf,
              chunk,
              writeTimeoutMs,
            );
            if (code != 0) {
              resultCode = code;
              break;
            }
            if (written <= 0) {
              resultCode = -10;
              break;
            }
            offset += written;
          }
          reply.send(resultCode);
        }
      }
    } finally {
      native?.free();
      owner.removeOnExitListener(cmdPort.sendPort);
      cmdPort.close();
    }
  }

  void _markWriterExited() {
    _writerHasExited = true;
    final pending = _activeWriteReply;
    if (pending != null && !pending.isCompleted) {
      pending.complete(-10);
    }
  }

  void _closeWriteReplyPort() {
    unawaited(_writeReplySub?.cancel());
    _writeReplySub = null;
    _writeReplyPort?.close();
    _writeReplyPort = null;
  }

  ReceivePort _ensureWriteReplyPort() {
    final existing = _writeReplyPort;
    if (existing != null) return existing;
    final port = ReceivePort();
    _writeReplyPort = port;
    _writeReplySub = port.listen((msg) {
      final pending = _activeWriteReply;
      if (pending != null && !pending.isCompleted) {
        pending.complete(msg is int ? msg : -11);
      }
    });
    return port;
  }

  Future<int> _sendWriteCmd(Object Function(SendPort reply) build) async {
    final writerPort = await _writerPortCompleter.future;
    if (_closed || _writerHasExited) return -1;
    // `_writeChain` serializes every write command, so a single persistent
    // ReceivePort avoids allocating/closing a port and subscription per chunk.
    final replyPort = _ensureWriteReplyPort();
    final replyCompleter = Completer<int>();
    _activeWriteReply = replyCompleter;
    try {
      writerPort.send(build(replyPort.sendPort));
      return await replyCompleter.future.timeout(
        const Duration(milliseconds: _writeTimeoutMs + 5000),
        onTimeout: () {
          // Discard this port so a late reply from the timed-out write cannot
          // satisfy a subsequent command.
          _closeWriteReplyPort();
          return -7;
        },
      );
    } finally {
      if (identical(_activeWriteReply, replyCompleter)) {
        _activeWriteReply = null;
      }
    }
  }

  @override
  Stream<Uint8List> get stream => _controller.stream;

  @override
  Future<void> write(Uint8List data) {
    if (_closed || _writeClosed) {
      if (_writeFailure != null) {
        return Future<void>.error(_writeFailure!, _writeFailureStack);
      }
      return Future<void>.error(
        TailscaleErr(
          type: TailscaleErrType.eof,
          message: TailscaleErr.defaultMessage(TailscaleErrType.eof),
        ),
      );
    }
    if (data.isEmpty) return Future<void>.value();
    // `TransferableTypedData.fromList` already copies bytes into its own
    // transferable backing buffer, so wrapping in `Uint8List.fromList` doubled
    // the copy on every write.
    final payload = TransferableTypedData.fromList([data]);
    final next = _writeChain.then((_) async {
      if (_closed) {
        if (_writeFailure != null) {
          Error.throwWithStackTrace(
            _writeFailure!,
            _writeFailureStack ?? StackTrace.current,
          );
        }
        throw TailscaleErr(
          type: TailscaleErrType.eof,
          message: TailscaleErr.defaultMessage(TailscaleErrType.eof),
        );
      }
      final int code;
      try {
        code = await _sendWriteCmd((reply) => (payload, reply));
      } catch (err, st) {
        _recordWriteFailure(err, st);
        if (!_closed && !_controller.isClosed) {
          _controller.addError(err, st);
        }
        destroy();
        rethrow;
      }
      if (code != 0) {
        final type = TailscaleErr.typeFromCode(code);
        final err = TailscaleErr(
          type: type,
          message: TailscaleErr.defaultMessage(type),
        );
        _recordWriteFailure(err, StackTrace.current);
        if (!_closed && !_controller.isClosed) {
          _controller.addError(err);
        }
        destroy();
        throw err;
      }
    });
    _writeChain = next.catchError((Object _) {});
    return next;
  }

  void _recordWriteFailure(Object err, StackTrace st) {
    if (_writeFailure != null) return;
    _writeFailure = err;
    _writeFailureStack = st;
  }

  @override
  Future<void> flush() async {
    await _writeChain;
    final err = _writeFailure;
    if (err != null) {
      Error.throwWithStackTrace(err, _writeFailureStack ?? StackTrace.current);
    }
  }

  @override
  Future<void> closeWrite() {
    if (_closed || _writeClosed) {
      return _writeChain.then((_) {
        final err = _writeFailure;
        if (err != null) {
          Error.throwWithStackTrace(
            err,
            _writeFailureStack ?? StackTrace.current,
          );
        }
      });
    }
    _writeClosed = true;
    final next = _writeChain.then((_) async {
      if (_closed) {
        final err = _writeFailure;
        if (err != null) {
          Error.throwWithStackTrace(
            err,
            _writeFailureStack ?? StackTrace.current,
          );
        }
        return;
      }
      final int code;
      try {
        code = await _sendWriteCmd((reply) => ('closeWrite', reply));
      } catch (err, st) {
        _recordWriteFailure(err, st);
        if (!_closed) {
          if (!_controller.isClosed) {
            _controller.addError(err, st);
          }
          destroy();
        }
        rethrow;
      }
      if (code != 0 && !_closed) {
        final type = TailscaleErr.typeFromCode(code);
        final err = TailscaleErr(
          type: type,
          message: TailscaleErr.defaultMessage(type),
        );
        _recordWriteFailure(err, StackTrace.current);
        if (!_controller.isClosed) {
          _controller.addError(err);
        }
        destroy();
        throw err;
      }
      if (_closed) return;
      _writeDrained = true;
      if (_readDone) {
        _finish();
      }
    });
    _writeChain = next.catchError((Object _) {});
    return next;
  }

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
    if (_closed) {
      _closeNative();
      return;
    }
    _closed = true;
    _closeNative();
    _readerCtrlPort?.send(-1);
    _shutdownWriter();
    if (_readDone) {
      _finish();
    }
  }

  void _closeNative() {
    if (_nativeClosed) return;
    _nativeClosed = true;
    TailscaleNativeBindings.tryLoad()?.connClose(_connId);
    NativeTailscaleEngine.connLifecyclePort?.send((
      'tailscaleConnClosed',
      _connId,
    ));
  }

  void _shutdownWriter() {
    if (_writerShutdownSent) return;
    _writerShutdownSent = true;
    unawaited(
      _writerPortCompleter.future.then<void>(
        (port) => port.send(null),
        onError: (Object _) {},
      ),
    );
  }

  void _onReadDone() {
    _readDone = true;
    _readerCtrlPort?.send(-1);
    _readerCtrlPort = null;
    _receivePort?.close();
    _receivePort = null;
    if (!_controller.isClosed) {
      unawaited(_controller.close());
    }
    if (_closed || _writeDrained) {
      _finish();
    }
  }

  void _finish() {
    _closed = true;
    _readDone = true;
    _closeNative();
    _readerCtrlPort?.send(-1);
    _readerCtrlPort = null;
    _shutdownWriter();
    final pendingWrite = _activeWriteReply;
    if (pendingWrite != null && !pendingWrite.isCompleted) {
      pendingWrite.complete(-1);
    }
    _closeWriteReplyPort();
    _receivePort?.close();
    _receivePort = null;
    _closeReaderLifecyclePorts();
    if (!_writerPortCompleter.isCompleted) {
      _writerPortCompleter.completeError(
        const TailscaleErr(
          type: TailscaleErrType.io,
          message: 'Tailscale connection closed before writer initialized.',
        ),
      );
      unawaited(_writerPortCompleter.future.then((_) {}, onError: (_) {}));
    }
    // Keep both handshakePort and exitPort open while the writer isolate has
    // not posted its SendPort yet: if the late SendPort arrives, the handshake
    // listener sends `null` (because `_closed` is true) so the writer isolate
    // exits cleanly and `exitSub` closes both ports; if the writer crashes
    // before handshake, `exitSub` still closes `handshakePort`.
    if (!_writerHandshakePending) {
      _writerExitPort?.close();
      _writerExitPort = null;
    }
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
