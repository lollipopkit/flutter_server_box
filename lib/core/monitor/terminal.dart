import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/ws_frames.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/persistent_shell.dart';
import 'package:server_box/data/terminal/tmux/tmux_session.dart';

/// A shell from a `monitor` agent, with no SSH anywhere in it.
///
/// The agent runs the PTY on the machine it is installed on, as the account it
/// runs as, and a panel login is the only thing authorising it. That is the
/// whole point of the feature and also its entire cost: none of sshd's
/// authentication, logging or second factor applies. The agent decides whether
/// to offer it at all (`remote_access.passwordless_terminal`, off by default
/// outside Linux) and re-checks when the request arrives, so this is never the
/// thing granting access — it only asks.
///
/// # Wire format
///
/// Frame type is the channel selector: Binary is PTY bytes both ways, Text is
/// control JSON. Mirrors the panel's client (`monitor/frontend/src/lib/
/// terminal.svelte.ts`), and `monitor/src/api/ws/terminal.rs` is the spec.
///
/// # Reconnecting
///
/// Sessions outlive their WebSocket, so a dropped link is recovered here
/// rather than surfaced: [ShellSession.done] completes when the *shell* ends,
/// not when the socket does. A phone changing network mid-session would
/// otherwise tear the terminal down, which is exactly the case this has to
/// survive. The client reports how many bytes it has rendered and the agent
/// replays only the gap.
class MonitorShellBackend implements ShellBackend {
  /// Route-backed terminal backend sharing the server's pooled
  /// [RouteMonitorLease] via [RouteMonitorHolder], re-acquiring across Monitor
  /// routes on reconnect (#2107).
  MonitorShellBackend.forServer(
    Spi spi, {
    this._preferNodeId,
    this._onlyNodeId,
    this._routeGraph,
    this.supportsTmux = false,
  }) : _spi = spi;

  final Spi _spi;
  final String? Function()? _preferNodeId;
  final String? _onlyNodeId;
  final RouteGraph? _routeGraph;

  @override
  final bool supportsTmux;

  String? _preferredNodeId;
  RouteMonitorHolder? _execHolder;
  final Set<MonitorShellSession> _sessions = {};
  MonitorShellSession? _foregroundSession;
  MonitorShellSession? _lastOpenedSession;
  bool _hasForegroundOwner = false;
  bool _closed = false;

  /// Fired when the bound Monitor PTY reports or updates its OS username.
  void Function()? onUserChanged;

  /// Tells this backend which [MonitorShellSession] is currently bound as the
  /// terminal's foreground shell (null while transitioning or unbound), so
  /// [ping] and [connectedUser] never track a discarded candidate session.
  void setForegroundSession(MonitorShellSession? session) {
    _hasForegroundOwner = true;
    _foregroundSession = session;
  }

  /// The OS account name reported by the bound Monitor PTY (or the latest live
  /// session when no foreground owner is attached), if any.
  String? get connectedUser => _hasForegroundOwner
      ? _foregroundSession?.connectedUser
      : _lastOpenedSession?.connectedUser ??
            _sessions.firstOrNull?.connectedUser;

  @override
  bool get isClosed => _closed;

  /// A PTY is one stream and does not support arbitrary `execute(command)`
  /// side channels over `/terminal/ws`. Short tmux discovery runs over
  /// `/api/v1/exec` via [runExec], and `-CC` attaches via [openTmuxControl].
  @override
  bool get supportsExec => false;

  RouteMonitorHolder _ensureExecHolder() => _execHolder ??= RouteMonitorHolder(
    (cancel) => RouteDialService.acquireMonitor(
      _spi,
      graph: _routeGraph,
      preferNodeId: _preferredNodeId ?? _preferNodeId?.call(),
      onlyNodeId: _onlyNodeId,
      cancel: cancel,
    ),
  );

  /// Runs a short command over the agent's `/api/v1/exec` endpoint.
  ///
  /// Enforces [timeout] on the returned future rather than as Dio's
  /// `receiveTimeout`, so a slow remote command (e.g. a 5s probe against a slow
  /// `.bashrc`) times out cleanly without evicting the server's healthy shared
  /// Monitor connection pool.
  Future<PersistentShellCommandResult> runExec(
    String command, {
    Duration? timeout,
  }) {
    final holder = _ensureExecHolder();
    return _runExecOnHolder(
      holder,
      command,
      timeout: timeout,
      onLease: (lease) {
        _preferredNodeId ??= lease.route.nodeId;
      },
    );
  }

  /// Creates a per-discovery [TmuxSession] whose commands (`find`,
  /// `list-sessions`, `list-windows`) stay pinned to the first Monitor node
  /// that answers, and exposes that [nodeId] so a subsequent [openTmuxControl]
  /// attach targets the exact agent that listed the session `$id`.
  ({TmuxSession session, String? Function() nodeId}) createTmuxDiscovery() {
    String? pinnedNodeId = _onlyNodeId;
    final holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        _spi,
        graph: _routeGraph,
        preferNodeId: _preferredNodeId ?? _preferNodeId?.call(),
        onlyNodeId: pinnedNodeId,
        cancel: cancel,
      ),
    );
    Future<PersistentShellCommandResult> run(
      String command, {
      Duration? timeout,
    }) => _runExecOnHolder(
      holder,
      command,
      timeout: timeout,
      onLease: (lease) {
        pinnedNodeId ??= lease.route.nodeId;
        _preferredNodeId ??= lease.route.nodeId;
      },
    );
    return (
      session: TmuxSession.runner(run, onDispose: () async => holder.release()),
      nodeId: () => pinnedNodeId,
    );
  }

  Future<PersistentShellCommandResult> _runExecOnHolder(
    RouteMonitorHolder holder,
    String command, {
    Duration? timeout,
    void Function(RouteMonitorLease lease)? onLease,
  }) async {
    if (_closed) {
      throw const MonitorHttpErr(
        type: MonitorHttpErrType.net,
        message: 'Monitor terminal backend is closed',
      );
    }
    final future = holder.run(
      (client) => client.exec(command),
      onLease: onLease,
    );
    final out = timeout == null
        ? await future
        : await future.timeout(
            timeout,
            onTimeout: () {
              // Suppress late completion errors if the caller stopped waiting.
              unawaited(future.then((_) {}, onError: (_) {}));
              throw TimeoutException('Monitor command timed out', timeout);
            },
          );
    if (out.timedOut) {
      throw TimeoutException(
        'Monitor command timed out',
        timeout,
      );
    }
    if (out.truncated) {
      throw const MonitorHttpErr(
        type: MonitorHttpErrType.invalidResponse,
        message: 'Monitor command output was truncated',
      );
    }
    final output = [
      out.stdout.trimRight(),
      out.stderr.trim(),
    ].where((part) => part.isNotEmpty).join('\n');
    return PersistentShellCommandResult(
      output: output,
      exitCode: out.exitCode,
    );
  }

  /// Opens a `tmux -CC` control-mode PTY on the agent.
  ///
  /// Exactly one of [sessionId] (attach existing `$id`) or [newSessionName]
  /// (create or attach by name) must be provided. When attaching an existing
  /// [sessionId], pass [onlyNodeId] from the discovery that listed it so
  /// failover cannot attach to an unrelated host's session.
  Future<MonitorShellSession> openTmuxControl({
    required int width,
    required int height,
    String? sessionId,
    int? windowIndex,
    String? newSessionName,
    String? onlyNodeId,
    void Function()? onGapTruncated,
  }) {
    final Map<String, dynamic> target;
    if (sessionId != null) {
      target = {
        'kind': 'tmux',
        'session': sessionId,
        'control': true,
        'window': ?windowIndex,
      };
    } else if (newSessionName != null) {
      target = {
        'kind': 'tmux_new',
        'name': newSessionName,
        'control': true,
      };
    } else {
      throw ArgumentError(
        'Either sessionId or newSessionName must be provided',
      );
    }
    return _openSession(
      width: width,
      height: height,
      target: target,
      controlMode: true,
      onlyNodeId: sessionId != null ? (_onlyNodeId ?? onlyNodeId) : null,
      onGapTruncated: onGapTruncated,
    );
  }

  @override
  Future<ShellSession> openShell({
    required int width,
    required int height,
    Map<String, String>? environment,
  }) => _openSession(width: width, height: height);

  Future<MonitorShellSession> _openSession({
    required int width,
    required int height,
    Map<String, dynamic>? target,
    bool controlMode = false,
    String? onlyNodeId,
    void Function()? onGapTruncated,
  }) async {
    if (_closed) {
      throw const MonitorHttpErr(
        type: MonitorHttpErrType.net,
        message: 'Monitor terminal backend is closed',
      );
    }
    final session = MonitorShellSession._route(
      _spi,
      preferNodeId: () => _preferredNodeId ?? _preferNodeId?.call(),
      onlyNodeId: onlyNodeId ?? _onlyNodeId,
      routeGraph: _routeGraph,
      cols: width,
      rows: height,
      target: target,
      controlMode: controlMode,
      onGapTruncated: onGapTruncated,
    );
    session.onUserChanged = () {
      if (_foregroundSession == null || identical(_foregroundSession, session)) {
        onUserChanged?.call();
      }
    };
    _sessions.add(session);
    unawaited(session.done.whenComplete(() => _sessions.remove(session)));
    try {
      await session._start();
    } catch (_) {
      _sessions.remove(session);
      rethrow;
    }
    if (_closed) {
      session.close();
      throw const MonitorHttpErr(
        type: MonitorHttpErrType.net,
        message: 'Monitor terminal backend is closed',
      );
    }
    _preferredNodeId ??= session._pinnedNodeId;
    _lastOpenedSession = session;
    return session;
  }

  @override
  Future<ShellSession> execute(
    String command, {
    required int width,
    required int height,
    Map<String, String>? environment,
  }) {
    throw UnsupportedError(
      'A monitor terminal has a single PTY and cannot run a second command',
    );
  }

  /// The session heals dropped links on its own, so when a shell session is
  /// active the only failure this reports is one it cannot recover from. When
  /// no shell session is attached yet (for example, during reconnect before a
  /// foreground PTY opens), probes the agent itself without interactive prompts
  /// so transport-liveness checks do not report a dead Monitor link as healthy.
  @override
  Future<void> ping() async {
    if (_closed) throw StateError('Monitor terminal backend is closed');
    final session = _hasForegroundOwner
        ? _foregroundSession
        : _lastOpenedSession;
    if (session != null) {
      if (session._finished) {
        throw StateError('Monitor terminal session has ended');
      }
      return;
    }
    final warmHolder = _execHolder;
    if (warmHolder?.currentLease != null) {
      await warmHolder!.run(
        (client) => client.capabilities(),
        onLease: (lease) {
          _preferredNodeId ??= lease.route.nodeId;
        },
      );
    } else {
      final lease = await RouteDialService.acquireMonitor(
        _spi,
        graph: _routeGraph,
        preferNodeId: _preferredNodeId ?? _preferNodeId?.call(),
        onlyNodeId: _onlyNodeId,
        unattended: NonInteractiveSsh(),
      );
      try {
        _preferredNodeId ??= lease.route.nodeId;
        await lease.client.capabilities();
      } catch (e) {
        if (RouteDialService.isMonitorTransportError(e)) lease.invalidate();
        rethrow;
      } finally {
        lease.release();
      }
    }
    if (_closed) throw StateError('Monitor terminal backend is closed');
  }

  @override
  void close() {
    _closed = true;
    onUserChanged = null;
    for (final session in [..._sessions]) {
      session.close();
    }
    _sessions.clear();
    _foregroundSession = null;
    _lastOpenedSession = null;
    _execHolder?.release();
    _execHolder = null;
  }
}

/// One PTY on the agent, kept alive across reconnects.
class MonitorShellSession implements ShellSession {
  MonitorShellSession._route(
    Spi spi, {
    String? Function()? preferNodeId,
    String? onlyNodeId,
    RouteGraph? routeGraph,
    required this._cols,
    required this._rows,
    this._target,
    this._controlMode = false,
    this.onGapTruncated,
  }) : _pinnedNodeId = onlyNodeId {
    _routeGraph = routeGraph;
    _holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(
        spi,
        graph: _routeGraph,
        preferNodeId: preferNodeId?.call(),
        onlyNodeId: _pinnedNodeId,
        cancel: cancel,
      ),
    );
  }

  /// Missing this much heartbeat means the link is gone. The agent sends one
  /// every 15s; three misses rather than one, so a stalled radio isn't
  /// mistaken for a dead session.
  static const _deadLink = Duration(seconds: 45);

  static const _term = 'xterm-256color';
  static const _reconnectBase = Duration(milliseconds: 500);
  static const _reconnectMax = Duration(seconds: 10);

  /// Sent to the terminal when the agent had to truncate the replay, so the
  /// screen isn't a silent mix of old and new output.
  static const _reset = [0x1b, 0x63];

  late final RouteMonitorHolder _holder;
  String? _pinnedNodeId;
  RouteGraph? _routeGraph;
  final Map<String, dynamic>? _target;
  final bool _controlMode;

  /// Fired when a control-mode (`tmux -CC`) session encounters `gap_truncated`
  /// and is closed before any truncated bytes can corrupt `-CC` framing.
  void Function()? onGapTruncated;

  /// Fired when the agent reports or updates the shell's OS username in `ready`.
  void Function()? onUserChanged;

  String? _user;

  /// The OS account name this shell runs as, reported in `ready` by newer agents.
  String? get connectedUser => _user;

  // Single-subscription so bytes arriving right after `ready` (such as tmux's
  // initial `-CC` DCS handshake and `%begin`/`%end` block) are buffered until
  // the consumer subscribes rather than dropped by an unlistened broadcast.
  final _output = StreamController<Uint8List>();
  final _done = Completer<void>();

  WebSocket? _socket;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _watchdog;
  Timer? _retry;
  int _attempt = 0;

  /// The handle that makes this session rejoinable. Null until the first
  /// `ready`; once set, a dropped socket is recoverable.
  String? _handle;

  /// Absolute position of the next byte to render — the resume point. Only
  /// ever set from the agent's `since`, never added to across a reconnect.
  int _rendered = 0;

  int _cols;
  int _rows;

  bool _finished = false;
  bool _shouldReconnectOnEnd = false;
  Completer<void>? _ready;

  /// Whether the hosting terminal page should attempt automatic reconnect /
  /// tmux reattach after this session ends (`session_gone` after idle reap or
  /// agent restart, or `gap_truncated` in `tmux -CC` control mode). False for
  /// normal shell exit, explicit [close], and `superseded`.
  bool get shouldReconnectOnEnd => _shouldReconnectOnEnd;

  @override
  Stream<Uint8List> get stdout => _output.stream;

  /// A PTY merges the two the way a real terminal does.
  @override
  Stream<Uint8List>? get stderr => null;

  @override
  Future<void> get done => _done.future;

  Future<void> _start() async {
    final ready = Completer<void>();
    _ready = ready;
    // Observe readiness errors before awaiting `_connect()` so a concurrent
    // `close()`/`_finish()` while connecting never leaves an unhandled error on
    // `ready.future`.
    unawaited(ready.future.then((_) {}, onError: (_) {}));
    try {
      await _connect();
    } catch (_) {
      _ready = null;
      _finish();
      rethrow;
    }
    try {
      await ready.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          close();
          throw const MonitorHttpErr(
            type: MonitorHttpErrType.net,
            message: 'The Monitor did not open a shell in time',
          );
        },
      );
    } catch (_) {
      _finish();
      rethrow;
    }
  }

  Future<void> _connect() async {
    if (_finished) return;
    final WebSocket socket;
    final holder = _holder;
    // Once a PTY handle is established, reconnects must stay on the exact
    // agent node that issued the handle so another agent never responds
    // `session_gone` and terminates recovery.
    if (_handle != null &&
        _pinnedNodeId != null &&
        holder.currentLease != null &&
        holder.currentLease!.route.nodeId != _pinnedNodeId) {
      holder.dropLease();
    }
    // A reference of its own across the open: a failover or the holder's
    // release meanwhile would otherwise dispose the client under it.
    final lease = await holder.retainCurrent();
    try {
      if (_finished) return;
      _pinnedNodeId ??= lease.route.nodeId;
      _routeGraph ??= lease.connection.dialedGraph;
      socket = await lease.client.openTerminal();
    } catch (e) {
      if (RouteDialService.isMonitorTransportError(e)) lease.invalidate();
      rethrow;
    } finally {
      lease.release();
    }
    if (_finished) {
      unawaited(socket.close());
      return;
    }
    _socket = socket;
    _socketSub = socket.listen(
      _onFrame,
      onError: (Object e, StackTrace s) {
        Loggers.app.warning('Monitor terminal socket error', e, s);
        _onDisconnect();
      },
      onDone: _onDisconnect,
      cancelOnError: true,
    );
    _armWatchdog();

    final handle = _handle;
    _send(
      handle == null
          ? {
              'type': 'open',
              // Ignored on this path — the agent runs the shell as itself, and
              // sending a name here would suggest otherwise
              'user': '',
              'auth': {'kind': 'local'},
              'target': ?_target,
              'cols': _cols,
              'rows': _rows,
              'term': _term,
            }
          : {
              'type': 'attach',
              'session': handle,
              'since': _rendered,
              'cols': _cols,
              'rows': _rows,
            },
    );
  }

  void _onFrame(dynamic event) {
    _armWatchdog();
    if (event is String) {
      _onControl(event);
      return;
    }
    if (event is List<int>) {
      final data = event is Uint8List ? event : Uint8List.fromList(event);
      _rendered += data.length;
      if (!_output.isClosed) _output.add(data);
      return;
    }
    Loggers.app.warning('Monitor terminal sent an unexpected frame');
  }

  void _onControl(String raw) {
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      Loggers.app.warning('Monitor terminal sent malformed control JSON', e);
      return;
    }

    switch (msg['type']) {
      case 'ready':
        _handle = msg['session'] as String? ?? _handle;
        // The absolute position the stream that follows starts at, so it is
        // assigned rather than added to: after a truncated replay it moves
        // forward past output nobody will ever see.
        _rendered = (msg['since'] as num?)?.toInt() ?? 0;
        final readyUser = msg['user'] as String?;
        if (readyUser != null && readyUser.isNotEmpty && readyUser != _user) {
          _user = readyUser;
          onUserChanged?.call();
        }
        _attempt = 0;
        _ready?.complete();
        _ready = null;
      case 'error':
        _onError(msg);
      case 'exit':
        _finish();
      case 'hb':
        break;
      case 'prompt':
        // Only the SSH paths can ask for anything; there is nothing to answer
        // here, and silently ignoring it would leave the session wedged.
        _fail('The Monitor asked for credentials on a passwordless session');
      default:
        break;
    }
  }

  void _onError(Map<String, dynamic> msg) {
    final code = msg['code'] as String?;
    final message = msg['message'] as String? ?? 'Terminal error';

    switch (code) {
      // Not a failure for plain PTYs: the session is fine, only the scrollback
      // fell behind, so reset the screen. In `tmux -CC` control mode, dropped
      // bytes can break `%begin`/`%end` framing and desync the command queue,
      // so tear down this `-CC` attachment cleanly before any truncated bytes
      // arrive and let the reconnect coordinator reattach to the surviving
      // tmux session.
      case 'gap_truncated':
        if (_controlMode) {
          _send({'type': 'close'});
          _watchdog?.cancel();
          _watchdog = null;
          unawaited(_socketSub?.cancel());
          _socketSub = null;
          unawaited(_socket?.close());
          _socket = null;
          onGapTruncated?.call();
          _finish(shouldReconnect: true);
        } else if (!_output.isClosed) {
          _output.add(Uint8List.fromList(_reset));
        }
      // The agent stopped forwarding live output because this socket's queue
      // fell behind and expects a reconnect to replay from `_rendered`.
      case 'output_lagged':
        unawaited(_socket?.close());
        _onDisconnect();
      // Another connection took the session over. Reconnecting would take it
      // straight back and the two would trade it forever.
      case 'superseded':
        _fail(message, errorType: MonitorHttpErrType.unknown);
      // The PTY handle expired (idle reap or agent restart): the user did not
      // exit the shell, and a tmux session on the server may still be alive.
      case 'session_gone':
        _fail(
          message,
          errorType: MonitorHttpErrType.net,
          shouldReconnect: true,
        );
      case 'forbidden':
        _fail(message, errorType: MonitorHttpErrType.notGranted);
      default:
        _fail(message, errorType: MonitorHttpErrType.unknown);
    }
  }

  /// Writes a message into the terminal itself before ending. There is no
  /// other place a user would see it — the page only learns that [done]
  /// completed.
  void _fail(
    String message, {
    MonitorHttpErrType errorType = MonitorHttpErrType.net,
    bool shouldReconnect = false,
  }) {
    if (!_controlMode && !_output.isClosed) {
      _output.add(Uint8List.fromList(utf8.encode('\r\n$message\r\n')));
    }
    _finish(
      readyError: message,
      readyErrorType: errorType,
      shouldReconnect: shouldReconnect,
    );
  }

  void _onDisconnect() {
    _watchdog?.cancel();
    _watchdog = null;
    unawaited(_socketSub?.cancel());
    _socketSub = null;
    _socket = null;
    if (_finished) return;

    // Nothing to rejoin: the session never got far enough to have a handle,
    // so a retry would open a second shell rather than resume this one.
    if (_handle == null) {
      _fail('The monitor terminal closed before the shell started');
      return;
    }
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _retry?.cancel();
    final backoffMs =
        (_reconnectBase.inMilliseconds << _attempt.clamp(0, 5)).clamp(
          _reconnectBase.inMilliseconds,
          _reconnectMax.inMilliseconds,
        );
    _attempt += 1;
    _retry = Timer(Duration(milliseconds: backoffMs), () async {
      if (_finished) return;
      try {
        await _connect();
      } catch (e, s) {
        Loggers.app.info('Monitor terminal reconnect failed: $e');
        // An agent that refuses outright — the terminal switched off, the
        // account gone — will keep refusing, but telling those apart from a
        // flaky link is the agent's answer, not ours; the backoff caps at
        // [_reconnectMax] either way.
        Loggers.app.finer('Monitor terminal reconnect', e, s);
        _onDisconnect();
      }
    });
  }

  /// Restarted on every frame, control or data: any traffic proves the link.
  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(_deadLink, () {
      Loggers.app.info('Monitor terminal heartbeat lost, reconnecting');
      unawaited(_socket?.close());
      _onDisconnect();
    });
  }

  void _send(Map<String, dynamic> msg) {
    final socket = _socket;
    if (socket == null) return;
    try {
      socket.add(jsonEncode(msg));
    } catch (e, s) {
      Loggers.app.warning('Monitor terminal send failed', e, s);
    }
  }

  @override
  void write(List<int> data) {
    if (data.isEmpty) return;
    final socket = _socket;
    // Dropped rather than queued while reconnecting: by the time the link is
    // back the keystroke is stale, and a shell replaying a burst of buffered
    // input is worse than one that missed it.
    if (socket == null) return;
    try {
      monitorWsAddBinary(socket, data);
    } catch (e, s) {
      Loggers.app.warning('Monitor terminal write failed', e, s);
    }
  }

  @override
  void resizeTerminal(int width, int height) {
    if (width == _cols && height == _rows) return;
    _cols = width;
    _rows = height;
    // Remembered even when there is no socket: a reattach carries the size,
    // so a rotation during an outage still reaches the shell
    _send({'type': 'resize', 'cols': width, 'rows': height});
  }

  @override
  void close() {
    if (_finished) return;
    // Distinguishes "end this shell" from "this connection is going away",
    // which is the difference between a session that can be rejoined and one
    // that is gone.
    _send({'type': 'close'});
    _finish();
  }

  void _finish({
    String? readyError,
    MonitorHttpErrType readyErrorType = MonitorHttpErrType.net,
    bool shouldReconnect = false,
  }) {
    if (_finished) return;
    _finished = true;
    _shouldReconnectOnEnd = shouldReconnect;
    onGapTruncated = null;
    onUserChanged = null;
    _retry?.cancel();
    _watchdog?.cancel();
    unawaited(_socketSub?.cancel());
    unawaited(_socket?.close());
    _socket = null;
    _ready?.completeError(
      MonitorHttpErr(
        type: readyErrorType,
        message: readyError ?? 'The monitor terminal ended before it was ready',
      ),
    );
    _ready = null;
    unawaited(_output.close());
    _holder.release();
    if (!_done.isCompleted) _done.complete();
  }
}
