import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/src/rust/api/mosh.dart' as mosh_ffi;
import 'package:xterm_plus/ui.dart';

/// Categories of Mosh bootstrap or UDP session failures.
enum MoshErrType {
  /// `mosh-server` was not found on the remote host.
  serverNotFound,

  /// Authenticated UDP handshake timed out (typically blocked UDP 60000-61000).
  udpTimeout,

  /// Invalid Mosh configuration (e.g. malformed port range or server path).
  invalidConfig,

  /// Unacknowledged input buffer exceeded the 1 MiB transport limit.
  sendBufferFull,

  /// Other bootstrap or transport failure.
  connectFailed,
}

/// Structured error raised when starting a Mosh session fails.
final class MoshException implements Exception {
  const MoshException(this.type, this.message);

  final MoshErrType type;
  final String message;

  @override
  String toString() => 'MoshException(${type.name}): $message';
}

/// Reason a [MoshShellSession] ended.
enum MoshCloseReason {
  /// Still active.
  none,

  /// Client requested graceful shutdown.
  localClose,

  /// Remote shell / `mosh-server` exited cleanly.
  remoteExit,

  /// Unrecoverable transport or protocol error.
  error,
}

/// Snapshot of Mosh UDP link health derived from SSP RTT and contact timers.
final class MoshLinkStatus {
  const MoshLinkStatus({
    required this.connected,
    this.srttMs,
    this.lastContactMs = 0,
  });

  /// Above two 3s SSP heartbeat intervals plus delayed ACK / RTT headroom so
  /// healthy idle links never flash the stale-contact banner.
  static const staleThresholdMs = 7500;

  final bool connected;
  final int? srttMs;
  final int lastContactMs;

  /// True when the server has been silent long enough to surface a status banner.
  bool get isStale => !connected || lastContactMs >= staleThresholdMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoshLinkStatus &&
          connected == other.connected &&
          srttMs == other.srttMs &&
          lastContactMs == other.lastContactMs;

  @override
  int get hashCode => Object.hash(connected, srttMs, lastContactMs);
}

/// Validates an optional `mosh-server -p` UDP port or `PORT:PORT2` range.
bool isValidMoshPort(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return true;
  final parts = trimmed.split(':');
  if (parts.length > 2) return false;
  int? parsePort(String s) {
    if (s.isEmpty || !RegExp(r'^\d+$').hasMatch(s)) return null;
    final v = int.tryParse(s);
    if (v == null || v < 1 || v > 65535) return null;
    return v;
  }

  final first = parsePort(parts[0]);
  if (first == null) return false;
  if (parts.length == 2) {
    final second = parsePort(parts[1]);
    if (second == null || second < first) return false;
  }
  return true;
}

/// Validates an optional remote `mosh-server` binary name or path.
///
/// Mirrors `mosh_rs::bootstrap::validate_binary_path` (`[A-Za-z0-9._/@+-]`,
/// no leading `-`).
bool isValidMoshServerPath(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return true;
  if (trimmed.startsWith('-')) return false;
  return RegExp(r'^[A-Za-z0-9._/@+-]+$').hasMatch(trimmed);
}

/// Maps [MoshPrediction] stored on [SshCredential] to the Rust FFI enum.
mosh_ffi.MoshPredictionMode toFfiPredictionMode(MoshPrediction mode) =>
    switch (mode) {
      MoshPrediction.never => mosh_ffi.MoshPredictionMode.never,
      MoshPrediction.adaptive => mosh_ffi.MoshPredictionMode.adaptive,
      MoshPrediction.always => mosh_ffi.MoshPredictionMode.always,
    };

/// Extracts the concrete remote peer IP (or connected hostname) from an active
/// [SSHClient] socket, covering `alterUrl` failover and DNS round-robin without
/// risking an unhandled [SocketException] if the socket closed.
@visibleForTesting
String extractMoshRemoteHost(SSHClient client, String fallbackHost) {
  final socket = client.socket;
  if (socket is DirectSshSocket) {
    return socket.remoteIp;
  }
  if (socket is RouteTransportSshSocket) {
    final ip = socket.remoteIp;
    if (ip != null && ip.isNotEmpty) return ip;
  }
  try {
    final extracted = parseNativeSocketHost(socket.toString());
    if (extracted != null && extracted.isNotEmpty) {
      return extracted;
    }
  } catch (_) {
    // Socket may have already closed; fall back to configured host.
  }
  return fallbackHost;
}

/// Parses `_SSHNativeSocket(<host>:<port>)` or `DirectSshSocket(<host>:<port>)`.
@visibleForTesting
String? parseNativeSocketHost(String socketDescription) {
  String? inner;
  for (final prefix in const ['DirectSshSocket(', '_SSHNativeSocket(']) {
    if (socketDescription.startsWith(prefix) &&
        socketDescription.endsWith(')')) {
      inner = socketDescription.substring(
        prefix.length,
        socketDescription.length - 1,
      );
      break;
    }
  }
  if (inner == null || inner.isEmpty || inner.startsWith('/')) return null;

  // Bracketed IPv6: `[::1]:22`
  if (inner.startsWith('[')) {
    final closeBracket = inner.indexOf(']');
    if (closeBracket <= 1) return null;
    return inner.substring(1, closeBracket);
  }

  final lastColon = inner.lastIndexOf(':');
  if (lastColon <= 0) return null;
  return inner.substring(0, lastColon);
}

/// Redacts any `MOSH CONNECT <port> <key>` token from diagnostic text so the
/// 128-bit AES session key can never leak into logs or error UI.
@visibleForTesting
String redactMoshSecrets(String raw) => raw.replaceAll(
  RegExp(r'MOSH CONNECT\s+\S+\s+\S+'),
  'MOSH CONNECT [REDACTED]',
);

String _moshBridgeErrorMessage(mosh_ffi.MoshBridgeError error) =>
    switch (error) {
      mosh_ffi.MoshBridgeError_SessionClosed() => 'Mosh session closed.',
      mosh_ffi.MoshBridgeError_SendBufferFull(:final message) ||
      mosh_ffi.MoshBridgeError_HandshakeTimeout(:final message) ||
      mosh_ffi.MoshBridgeError_InvalidConfig(:final message) ||
      mosh_ffi.MoshBridgeError_Other(:final message) => redactMoshSecrets(
        message,
      ),
    };

/// Maps a typed Rust [mosh_ffi.MoshBridgeError] from `moshBuildServerCommand`
/// to a [MoshException].
@visibleForTesting
MoshException classifyMoshBuildCommandError(mosh_ffi.MoshBridgeError error) =>
    switch (error) {
      mosh_ffi.MoshBridgeError_InvalidConfig(:final message) => MoshException(
        MoshErrType.invalidConfig,
        redactMoshSecrets(message),
      ),
      mosh_ffi.MoshBridgeError_SessionClosed() ||
      mosh_ffi.MoshBridgeError_SendBufferFull() ||
      mosh_ffi.MoshBridgeError_HandshakeTimeout() ||
      mosh_ffi.MoshBridgeError_Other() => MoshException(
        MoshErrType.connectFailed,
        _moshBridgeErrorMessage(error),
      ),
    };

/// Maps a typed Rust [mosh_ffi.MoshBridgeError] from `MoshBridgeSession.connect`
/// to a user-facing [MoshException] without inspecting diagnostic strings.
@visibleForTesting
MoshException classifyMoshConnectError(
  mosh_ffi.MoshBridgeError error, {
  required String targetHost,
  required int port,
  String? moshPort,
}) {
  final portHint = (moshPort == null || moshPort.trim().isEmpty)
      ? '60000-61000'
      : moshPort.trim();
  return switch (error) {
    mosh_ffi.MoshBridgeError_HandshakeTimeout() => MoshException(
      MoshErrType.udpTimeout,
      'UDP handshake to $targetHost:$port timed out. Check that UDP port $portHint is open on the server.',
    ),
    mosh_ffi.MoshBridgeError_InvalidConfig(:final message) => MoshException(
      MoshErrType.invalidConfig,
      redactMoshSecrets(message),
    ),
    mosh_ffi.MoshBridgeError_SendBufferFull(:final message) => MoshException(
      MoshErrType.sendBufferFull,
      redactMoshSecrets(message),
    ),
    mosh_ffi.MoshBridgeError_SessionClosed() => const MoshException(
      MoshErrType.connectFailed,
      'Mosh session closed during handshake.',
    ),
    mosh_ffi.MoshBridgeError_Other(:final message) => MoshException(
      MoshErrType.connectFailed,
      redactMoshSecrets(message),
    ),
  };
}

/// Maps a typed Rust [mosh_ffi.MoshBridgeError] from `MoshBridgeSession.write`
/// to a [MoshException], or `null` for [mosh_ffi.MoshBridgeError_SessionClosed]
/// (expected while keystrokes race with a closing session).
@visibleForTesting
MoshException? classifyMoshWriteError(mosh_ffi.MoshBridgeError error) =>
    switch (error) {
      mosh_ffi.MoshBridgeError_SessionClosed() => null,
      mosh_ffi.MoshBridgeError_SendBufferFull(:final message) => MoshException(
        MoshErrType.sendBufferFull,
        redactMoshSecrets(message),
      ),
      mosh_ffi.MoshBridgeError_HandshakeTimeout(:final message) =>
        MoshException(MoshErrType.udpTimeout, redactMoshSecrets(message)),
      mosh_ffi.MoshBridgeError_InvalidConfig(:final message) => MoshException(
        MoshErrType.invalidConfig,
        redactMoshSecrets(message),
      ),
      mosh_ffi.MoshBridgeError_Other(:final message) => MoshException(
        MoshErrType.connectFailed,
        redactMoshSecrets(message),
      ),
    };

/// Extracts a UTF-8 locale assignment (`KEY=VALUE`) from [environment] if set.
@visibleForTesting
String? selectMoshLocaleFromEnv(Map<String, String>? environment) {
  if (environment == null || environment.isEmpty) return null;
  for (final key in const ['LC_ALL', 'LC_CTYPE', 'LANG']) {
    final value = environment[key]?.trim();
    if (value != null &&
        value.isNotEmpty &&
        value.toUpperCase().contains('UTF') &&
        RegExp(r'^[A-Za-z0-9._@-]+$').hasMatch(value)) {
      return '$key=$value';
    }
  }
  return null;
}

/// [ShellBackend] that bootstraps `mosh-server` over an existing SSH connection
/// and runs the interactive shell over Mosh's authenticated UDP SSP transport.
class MoshShellBackend implements ShellBackend {
  // TODO(#2107): remove legacy SshCredential constructor once tests pass SshUsage.
  MoshShellBackend(
    this.client,
    SshCredential ssh, {
    this.bootstrapTimeout = const Duration(seconds: 10),
    this.handshakeTimeout = const Duration(seconds: 10),
    bool? canUseMoshOverride,
    String? fallbackHostOverride,
  }) : usage = SshUsage(
         fileTransport: ssh.fileTransport,
         moshEnabled: ssh.moshEnabled,
         moshPort: ssh.moshPort,
         moshServerPath: ssh.moshServerPath,
         moshPrediction: ssh.moshPrediction,
       ),
       canUseMosh = canUseMoshOverride ?? ssh.canUseMosh,
       fallbackHost = fallbackHostOverride ?? ssh.ip;

  /// Constructs a [MoshShellBackend] for an established route-layer
  /// [SshConnection], allowing Mosh only when the winning route is a single
  /// `SshNode` without `via` (#2107).
  MoshShellBackend.forConnection(
    SshConnection connection, {
    SshUsage? usage,
    this.bootstrapTimeout = const Duration(seconds: 10),
    this.handshakeTimeout = const Duration(seconds: 10),
  }) : client = connection.client,
       usage = usage ?? const SshUsage(moshEnabled: true),
       canUseMosh = connection.canUseMosh,
       fallbackHost = connection.destination.host;

  /// Constructs a [MoshShellBackend] from an already-opened [SSHClient] and
  /// route [SshUsage] (for adopted clients or custom test dialers).
  MoshShellBackend.withUsage(
    this.client, {
    required this.usage,
    required this.fallbackHost,
    this.canUseMosh = true,
    this.bootstrapTimeout = const Duration(seconds: 10),
    this.handshakeTimeout = const Duration(seconds: 10),
  });

  static const _maxBootstrapOutputChars = 64 * 1024;

  final SSHClient client;
  final SshUsage usage;
  final Duration bootstrapTimeout;
  final Duration handshakeTimeout;
  final bool canUseMosh;
  final String fallbackHost;

  MoshShellSession? _activeSession;
  MoshCloseReason _lastCloseReason = MoshCloseReason.none;

  @override
  bool get isClosed {
    final active = _activeSession;
    if (active != null && !active.isClosed) return false;
    final reason = active != null ? active.closeReason : _lastCloseReason;
    return switch (reason) {
      // A clean shell exit or user-requested close must not trigger reconnect
      // even if the bootstrap SSH TCP socket dropped earlier during roaming.
      MoshCloseReason.remoteExit || MoshCloseReason.localClose => false,
      // An unrecoverable Mosh transport error should trigger reconnect even if
      // the bootstrap SSH TCP socket is still open.
      MoshCloseReason.error => true,
      MoshCloseReason.none => client.isClosed,
    };
  }

  @override
  bool get supportsExec => !client.isClosed;

  /// Mosh is its own stateful interactive transport; users can still run
  /// standard `tmux` inside the Mosh shell without `tmux -CC` takeover.
  @override
  bool get supportsTmux => false;

  @override
  Future<ShellSession> openShell({
    required int width,
    required int height,
    Map<String, String>? environment,
  }) async {
    if (!canUseMosh) {
      throw const MoshException(
        MoshErrType.invalidConfig,
        'Mosh requires direct UDP connectivity and cannot be used with jump hosts, proxies, or ProxyCommand.',
      );
    }

    final envLocale = selectMoshLocaleFromEnv(environment);
    // Try explicit env locale (or server's own locale with empty `-l` omitted),
    // falling back to `C.UTF-8` and `en_US.UTF-8` only when mosh-server reports
    // a missing UTF-8 locale on minimal/container hosts.
    final localeAttempts = <String>[
      envLocale ?? '',
      if (envLocale != 'LANG=C.UTF-8') 'LANG=C.UTF-8',
      if (envLocale != 'LANG=en_US.UTF-8') 'LANG=en_US.UTF-8',
    ];

    mosh_ffi.MoshConnectData? connectInfo;
    ({String stdout, String stderr, int? exitCode, bool timedOut})?
    lastBootstrap;

    for (var i = 0; i < localeAttempts.length; i++) {
      final localeArg = localeAttempts[i];
      final String command;
      try {
        command = mosh_ffi.moshBuildServerCommand(
          serverBinary: usage.moshServerPath,
          udpPort: usage.moshPort,
          bindSshIp: true,
          colors: 256,
          locale: localeArg,
        );
      } on mosh_ffi.MoshBridgeError catch (e) {
        throw classifyMoshBuildCommandError(e);
      } catch (e) {
        throw MoshException(
          MoshErrType.connectFailed,
          redactMoshSecrets(e.toString()),
        );
      }

      final bootstrap = await _runBootstrap(command, environment: environment);
      lastBootstrap = bootstrap;
      connectInfo = _parseConnectFromStreams(bootstrap.stdout, bootstrap.stderr);
      if (connectInfo != null) break;
      if (bootstrap.timedOut) {
        throw const MoshException(
          MoshErrType.connectFailed,
          'Timed out waiting for mosh-server startup output.',
        );
      }

      final combinedLower = '${bootstrap.stdout}\n${bootstrap.stderr}'
          .toLowerCase();
      final isLocaleError =
          combinedLower.contains('utf-8') || combinedLower.contains('locale');
      if (!isLocaleError || i == localeAttempts.length - 1) {
        break;
      }
    }

    if (connectInfo == null) {
      final result = lastBootstrap!;
      throw _classifyBootstrapFailure(
        result.exitCode,
        result.stdout,
        result.stderr,
      );
    }

    final targetHost = extractMoshRemoteHost(client, fallbackHost);
    final mosh_ffi.MoshBridgeSession bridge;
    try {
      bridge = await mosh_ffi.MoshBridgeSession.connect(
        host: targetHost,
        port: connectInfo.port,
        key: connectInfo.key,
        cols: width.clamp(1, 65535),
        rows: height.clamp(1, 65535),
        predictionMode: toFfiPredictionMode(usage.moshPrediction),
        handshakeTimeoutMs: handshakeTimeout.inMilliseconds,
      );
    } on mosh_ffi.MoshBridgeError catch (e) {
      throw classifyMoshConnectError(
        e,
        targetHost: targetHost,
        port: connectInfo.port,
        moshPort: usage.moshPort,
      );
    } catch (e) {
      throw MoshException(
        MoshErrType.connectFailed,
        redactMoshSecrets(e.toString()),
      );
    }

    final session = MoshShellSession(bridge);
    _lastCloseReason = MoshCloseReason.none;
    _activeSession = session;
    unawaited(
      session.done.whenComplete(() {
        if (identical(_activeSession, session)) {
          _lastCloseReason = session.closeReason;
          _activeSession = null;
        }
      }),
    );
    return session;
  }

  mosh_ffi.MoshConnectData? _parseConnectFromStreams(
    String stdout,
    String stderr,
  ) {
    try {
      final fromStdout = mosh_ffi.moshParseConnect(output: stdout);
      if (fromStdout != null) return fromStdout;
      return mosh_ffi.moshParseConnect(output: stderr);
    } on mosh_ffi.MoshBridgeError catch (e) {
      throw MoshException(
        MoshErrType.connectFailed,
        _moshBridgeErrorMessage(e),
      );
    } catch (e) {
      throw MoshException(
        MoshErrType.connectFailed,
        redactMoshSecrets(e.toString()),
      );
    }
  }

  Future<({String stdout, String stderr, int? exitCode, bool timedOut})>
  _runBootstrap(
    String command, {
    Map<String, String>? environment,
  }) async {
    final exec = await client
        .execute(command, environment: environment)
        .timeout(
          bootstrapTimeout,
          onTimeout: () => throw const MoshException(
            MoshErrType.connectFailed,
            'Timed out starting mosh-server over SSH.',
          ),
        );

    final stdoutBuf = _BoundedStringSink(_maxBootstrapOutputChars);
    final stderrBuf = _BoundedStringSink(_maxBootstrapOutputChars);
    final stdoutSink = const Utf8Decoder(
      allowMalformed: true,
    ).startChunkedConversion(StringConversionSink.fromStringSink(stdoutBuf));
    final stderrSink = const Utf8Decoder(
      allowMalformed: true,
    ).startChunkedConversion(StringConversionSink.fromStringSink(stderrBuf));

    final stdoutDone = Completer<void>();
    final stderrDone = Completer<void>();
    void completeOnce(Completer<void> c) {
      if (!c.isCompleted) c.complete();
    }

    final subs = <StreamSubscription<Uint8List>>[
      exec.stdout.listen(
        stdoutSink.add,
        onDone: () => completeOnce(stdoutDone),
        onError: (Object _, StackTrace _) => completeOnce(stdoutDone),
      ),
      exec.stderr.listen(
        stderrSink.add,
        onDone: () => completeOnce(stderrDone),
        onError: (Object _, StackTrace _) => completeOnce(stderrDone),
      ),
    ];

    var timedOut = false;
    try {
      await Future.wait([
        exec.done,
        stdoutDone.future,
        stderrDone.future,
      ]).timeout(
        bootstrapTimeout,
        onTimeout: () {
          // Record the timeout rather than throwing immediately so any
          // already-buffered `MOSH CONNECT` line can still be parsed if the
          // remote process kept an inherited stdio descriptor open.
          timedOut = true;
          exec.close();
          return const <void>[];
        },
      );
    } finally {
      for (final sub in subs) {
        await sub.cancel();
      }
      stdoutSink.close();
      stderrSink.close();
    }

    return (
      stdout: stdoutBuf.toString(),
      stderr: stderrBuf.toString(),
      exitCode: exec.exitCode,
      timedOut: timedOut,
    );
  }

  MoshException _classifyBootstrapFailure(
    int? exitCode,
    String stdout,
    String stderr,
  ) {
    final combined = redactMoshSecrets('$stderr\n$stdout');
    final sanitized = combined
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .take(4)
        .join(' ');
    final lower = sanitized.toLowerCase();
    if (exitCode == 127 ||
        lower.contains('not found') ||
        lower.contains('no such file')) {
      return MoshException(
        MoshErrType.serverNotFound,
        sanitized.isEmpty ? 'mosh-server not found on remote host.' : sanitized,
      );
    }
    return MoshException(
      MoshErrType.connectFailed,
      sanitized.isEmpty
          ? 'mosh-server did not return a MOSH CONNECT line (exit $exitCode).'
          : sanitized,
    );
  }

  @override
  Future<ShellSession> execute(
    String command, {
    required int width,
    required int height,
    Map<String, String>? environment,
  }) async {
    final session = await client.execute(
      command,
      pty: SSHPtyConfig(width: width, height: height),
      environment: environment,
      forwardAgent: true,
    );
    return SshShellSession(session);
  }

  @override
  Future<void> ping() async {
    // An active Mosh session survives temporary network outages and IP roaming;
    // do not let SSH TCP keep-alive tear down a live UDP session.
    final active = _activeSession;
    if (active != null && !active.isClosed) return;
    await client.ping();
  }

  @override
  void close() {
    _activeSession?.close();
    _activeSession = null;
    client.close();
  }
}

/// Interactive [ShellSession] backed by a Rust `mosh-rs` UDP session.
class MoshShellSession implements ShellSession {
  MoshShellSession(this._bridge) {
    unawaited(_pumpEvents());
  }

  final mosh_ffi.MoshBridgeSession _bridge;
  final _stdout = StreamController<Uint8List>();
  final _done = Completer<void>();

  bool _closed = false;
  MoshCloseReason _closeReason = MoshCloseReason.none;

  /// Latest speculative local-echo overlay emitted by the Rust predictor.
  TerminalPredictionOverlay _currentOverlay = TerminalPredictionOverlay.empty;
  TerminalPredictionOverlay get currentOverlay => _currentOverlay;

  /// Latest UDP link health (connected flag, SRTT, time since last server packet).
  MoshLinkStatus _currentLinkStatus = const MoshLinkStatus(connected: true);
  MoshLinkStatus get currentLinkStatus => _currentLinkStatus;

  /// Called whenever the speculative prediction overlay changes.
  void Function(TerminalPredictionOverlay overlay)? onPrediction;

  /// Called whenever UDP link health changes.
  void Function(MoshLinkStatus status)? onLinkStatus;

  /// Called whenever [write] is rejected by the transport (e.g. 1 MiB unacked limit).
  void Function(MoshException error)? onWriteError;

  bool get isClosed => _closed;

  MoshCloseReason get closeReason => _closeReason;

  @override
  Stream<Uint8List>? get stdout => _stdout.stream;

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  void write(List<int> data) {
    if (_closed || data.isEmpty) return;
    try {
      _bridge.write(data: data);
    } on mosh_ffi.MoshBridgeError catch (e) {
      if (_closed) return;
      final err = classifyMoshWriteError(e);
      if (err == null) return;
      onWriteError?.call(err);
      throw err;
    } catch (e) {
      if (_closed) return;
      final err = MoshException(
        MoshErrType.connectFailed,
        redactMoshSecrets(e.toString()),
      );
      onWriteError?.call(err);
      throw err;
    }
  }

  @override
  void resizeTerminal(int width, int height) {
    if (_closed) return;
    try {
      _bridge.resize(
        cols: width.clamp(1, 65535),
        rows: height.clamp(1, 65535),
      );
    } on mosh_ffi.MoshBridgeError_SessionClosed {
      return;
    } catch (e) {
      Loggers.app.info('Mosh resize ignored: $e');
    }
  }

  /// Synchronizes the terminal emulator's authoritative cursor and viewport
  /// state so local echo prediction aligns accurately with the prompt.
  void syncCursor({
    required int row,
    required int col,
    required int cols,
    required int rows,
    required bool inAltScreen,
  }) {
    if (_closed) return;
    try {
      _bridge.syncCursor(
        row: row.clamp(0, 65535),
        col: col.clamp(0, 65535),
        cols: cols.clamp(1, 65535),
        rows: rows.clamp(1, 65535),
        inAltScreen: inAltScreen,
      );
    } on mosh_ffi.MoshBridgeError_SessionClosed {
      return;
    } catch (e) {
      Loggers.app.info('Mosh syncCursor ignored: $e');
    }
  }

  /// Updates the prediction mode on the running session.
  void setPredictionMode(MoshPrediction mode) {
    if (_closed) return;
    try {
      _bridge.setPredictionMode(mode: toFfiPredictionMode(mode));
    } on mosh_ffi.MoshBridgeError_SessionClosed {
      return;
    } catch (e) {
      Loggers.app.info('Mosh setPredictionMode ignored: $e');
    }
  }

  /// Rebinds the underlying UDP socket and sends an immediate sync datagram
  /// (for mobile network transitions and app resume).
  void rebind() {
    if (_closed) return;
    try {
      _bridge.rebind();
    } on mosh_ffi.MoshBridgeError_SessionClosed {
      return;
    } catch (e) {
      Loggers.app.info('Mosh rebind ignored: $e');
    }
  }

  @override
  Future<void> get done => _done.future;

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    if (_closeReason == MoshCloseReason.none) {
      _closeReason = MoshCloseReason.localClose;
    }
    _currentOverlay = TerminalPredictionOverlay.empty;
    onPrediction?.call(TerminalPredictionOverlay.empty);
    try {
      _bridge.close();
    } catch (e) {
      Loggers.app.info('Mosh close ignored: $e');
    }
  }

  Future<void> _pumpEvents() async {
    try {
      while (true) {
        final event = await _bridge.nextEvent();
        if (event == null) break;
        switch (event) {
          case mosh_ffi.MoshBridgeEvent_Output(:final data):
            if (!_stdout.isClosed) _stdout.add(data);
          case mosh_ffi.MoshBridgeEvent_Prediction(:final overlay):
            if (!_closed) {
              final next = _convertOverlay(overlay);
              if (next != _currentOverlay) {
                _currentOverlay = next;
                onPrediction?.call(next);
              }
            }
          case mosh_ffi.MoshBridgeEvent_Status(
            :final connected,
            :final srttMs,
            :final lastContactMs,
          ):
            if (!_closed) {
              final next = MoshLinkStatus(
                connected: connected,
                srttMs: srttMs,
                lastContactMs: lastContactMs.toInt(),
              );
              if (next != _currentLinkStatus) {
                _currentLinkStatus = next;
                onLinkStatus?.call(next);
              }
            }
          case mosh_ffi.MoshBridgeEvent_Resize():
            break;
          case mosh_ffi.MoshBridgeEvent_Closed(:final remoteExit, :final error):
            if (error != null && error.isNotEmpty) {
              _closeReason = MoshCloseReason.error;
              Loggers.app.warning('Mosh session closed with error: $error');
            } else if (remoteExit) {
              _closeReason = MoshCloseReason.remoteExit;
            } else if (_closeReason == MoshCloseReason.none) {
              _closeReason = MoshCloseReason.localClose;
            }
            return;
        }
      }
    } catch (e, st) {
      if (_closeReason == MoshCloseReason.none) {
        _closeReason = MoshCloseReason.error;
      }
      Loggers.app.warning('Mosh event loop failed', e, st);
    } finally {
      _closed = true;
      if (_closeReason == MoshCloseReason.none) {
        _closeReason = MoshCloseReason.localClose;
      }
      _currentOverlay = TerminalPredictionOverlay.empty;
      onPrediction?.call(TerminalPredictionOverlay.empty);
      onPrediction = null;
      onLinkStatus = null;
      onWriteError = null;
      if (!_done.isCompleted) _done.complete();
      _bridge.dispose();
      // Do not await `_stdout.close()`: on a single-subscription controller
      // without a listener (e.g. closed before `bindForeground`), its future
      // never completes and would otherwise block teardown.
      if (!_stdout.isClosed) unawaited(_stdout.close());
    }
  }

  TerminalPredictionOverlay _convertOverlay(
    mosh_ffi.MoshPredictionOverlay src,
  ) {
    if (src.cells.isEmpty && src.cursorRow == null && src.cursorCol == null) {
      return TerminalPredictionOverlay.empty;
    }
    return TerminalPredictionOverlay(
      cells: [
        for (final cell in src.cells)
          TerminalPredictionCell(
            row: cell.row,
            col: cell.col,
            char: cell.ch,
            underline: cell.underline,
          ),
      ],
      cursorRow: src.cursorRow,
      cursorCol: src.cursorCol,
    );
  }
}

class _BoundedStringSink implements StringSink {
  _BoundedStringSink(this.maxLength);

  final int maxLength;
  final _buffer = StringBuffer();

  @override
  void write(Object? object) {
    final remaining = maxLength - _buffer.length;
    if (remaining <= 0) return;
    final text = '$object';
    _buffer.write(
      text.length <= remaining ? text : text.substring(0, remaining),
    );
  }

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) {
    var first = true;
    for (final obj in objects) {
      if (!first && separator.isNotEmpty) write(separator);
      write(obj);
      first = false;
    }
  }

  @override
  void writeCharCode(int charCode) {
    if (_buffer.length < maxLength) _buffer.writeCharCode(charCode);
  }

  @override
  void writeln([Object? object = '']) {
    write(object);
    write('\n');
  }

  @override
  String toString() => _buffer.toString();
}
