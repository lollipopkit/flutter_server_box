import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/data/terminal/terminal_session.dart';

/// Recovery lifecycle for a terminal session's connection.
enum ReconnectPhase {
  idle,
  autoRecovering,
  userReconnecting,
  askingLeave,
  disconnected,
}

/// Outcome of attempting to reattach a previously active tmux session during
/// reconnect. Distinguishes a confirmed missing session (safe to fall back to
/// a raw shell) from a transient check/open failure (keep the saved target).
enum TmuxReattachResult { attached, missing, failed }

/// User choice in the disconnect prompt after an automatic reconnect fails.
enum DisconnectAction { stay, leave, useSsh }

/// Terminal status messages emitted by [TerminalReconnectCoordinator] for the
/// page to localize and write into the terminal.
enum ReconnectNotice { disconnected, reconnecting, failed }

/// UI-facing events emitted by [TerminalReconnectCoordinator].
sealed class TerminalReconnectEvent {
  const TerminalReconnectEvent();
}

final class ReconnectStatusChanged extends TerminalReconnectEvent {
  final TermSessionStatus status;
  const ReconnectStatusChanged(this.status);
}

final class ReconnectTerminalNotice extends TerminalReconnectEvent {
  final ReconnectNotice notice;
  const ReconnectTerminalNotice(this.notice);
}

final class ReconnectProgressVisible extends TerminalReconnectEvent {
  final bool visible;
  const ReconnectProgressVisible(this.visible);
}

final class ReconnectRestored extends TerminalReconnectEvent {
  /// Non-null when a fresh raw shell was opened and needs binding.
  /// Null when a tmux session was reattached and already bound.
  final ShellSession? rawShell;
  const ReconnectRestored({this.rawShell});
}

final class ReconnectMoshFailed extends TerminalReconnectEvent {
  final MoshException error;
  const ReconnectMoshFailed(this.error);
}

final class ReconnectRetryInitial extends TerminalReconnectEvent {
  const ReconnectRetryInitial();
}

final class ReconnectAskLeave extends TerminalReconnectEvent {
  const ReconnectAskLeave();
}

final class ReconnectLeaveRequested extends TerminalReconnectEvent {
  const ReconnectLeaveRequested();
}

final class ReconnectFallbackToSsh extends TerminalReconnectEvent {
  const ReconnectFallbackToSsh();
}

/// Owns connection health polling and the reconnect state machine for a
/// [TerminalSession], emitting [TerminalReconnectEvent]s for the UI to answer
/// with sheets and terminal updates.
final class TerminalReconnectCoordinator {
  TerminalReconnectCoordinator({
    required this.session,
    required this.isAdopted,
    required this.connectBackend,
    this.connectBackendExcluding,
    required this.reattachTmux,
    required this.canReconnect,
    required this.isOpeningTerminal,
    required this.isInitialConnectionReady,
    required this.isMoshFallbackAvailable,
    required this.confirmUserReconnect,
    required this.onEvent,
    this.connectionCheckInterval = const Duration(seconds: 60),
    this.connectionCheckTimeout = const Duration(seconds: 10),
    this.maxKeepAliveFailures = 3,
    this.connectionCheckRetryDelay = const Duration(seconds: 2),
    this.maxReconnectAttempts = 10,
    this.reconnectBaseInterval = const Duration(milliseconds: 200),
    this.reconnectMaxInterval = const Duration(seconds: 3),
  });

  final TerminalSession session;
  final bool isAdopted;
  final Future<ShellBackend> Function() connectBackend;
  final Future<ShellBackend> Function(Set<ServerTransport> excludeTransports)?
  connectBackendExcluding;
  /// Reattaches [sessionName], binding the new shell only while [isCurrent]
  /// says the attempt still stands.
  final Future<TmuxReattachResult> Function(
    String sessionName, {
    required bool Function() isCurrent,
  })
  reattachTmux;
  final bool Function() canReconnect;
  final bool Function() isOpeningTerminal;
  final bool Function() isInitialConnectionReady;
  final bool Function() isMoshFallbackAvailable;
  final Future<bool> Function() confirmUserReconnect;
  final void Function(TerminalReconnectEvent event) onEvent;

  final Duration connectionCheckInterval;
  final Duration connectionCheckTimeout;
  final int maxKeepAliveFailures;

  /// Between the tries of one immediate check that cannot wait for the next
  /// interval — see [checkConnectionHealth].
  final Duration connectionCheckRetryDelay;
  final int maxReconnectAttempts;
  final Duration reconnectBaseInterval;
  final Duration reconnectMaxInterval;

  Timer? _discontinuityTimer;
  int _missedKeepAliveCount = 0;
  bool _isCheckingConnection = false;
  bool _hasPendingImmediateCheck = false;
  ReconnectPhase _phase = ReconnectPhase.idle;
  bool _reconnectCancelled = false;
  bool _endRequested = false;
  bool _confirmingUserReconnect = false;
  bool _disposed = false;

  ReconnectPhase get phase => _phase;

  bool get isBusy =>
      _phase == ReconnectPhase.autoRecovering ||
      _phase == ReconnectPhase.userReconnecting ||
      _phase == ReconnectPhase.askingLeave;

  bool get isHealthTimerActive => _discontinuityTimer?.isActive ?? false;

  bool get endRequested => _endRequested;

  bool get _reconnectAborted => _disposed || _reconnectCancelled || _endRequested;

  void requestEnd() {
    _endRequested = true;
    _reconnectCancelled = true;
  }

  void clearEndRequested() {
    _endRequested = false;
  }

  void startHealthTimer() {
    _discontinuityTimer?.cancel();
    if (_disposed) return;

    _missedKeepAliveCount = 0;
    _discontinuityTimer = Timer.periodic(
      connectionCheckInterval,
      (_) => unawaited(checkConnectionHealth()),
    );
  }

  void ensureHealthTimerRunning() {
    if (!isHealthTimerActive) startHealthTimer();
  }

  void stopHealthTimer() {
    _discontinuityTimer?.cancel();
    _discontinuityTimer = null;
  }

  /// Asks the far side whether it is still there.
  ///
  /// [immediate] means "answer now" — a resume, or the page becoming visible —
  /// rather than waiting for the timer's turn. It still asks as many times as
  /// the timer would before concluding anything, just without waiting a minute
  /// between tries (#1287).
  Future<void> checkConnectionHealth({bool immediate = false}) async {
    final backend = session.backend;
    if (_disposed || backend == null) return;
    if (_isCheckingConnection) {
      if (immediate) _hasPendingImmediateCheck = true;
      return;
    }
    _isCheckingConnection = true;

    try {
      final attempts = immediate ? maxKeepAliveFailures : 1;
      Object? lastError;
      StackTrace? lastStackTrace;
      for (var attempt = 0; attempt < attempts; attempt++) {
        if (attempt > 0) {
          await Future.delayed(connectionCheckRetryDelay);
          if (_disposed || !identical(session.backend, backend)) return;
        }
        try {
          await backend.ping().timeout(connectionCheckTimeout);
          if (_disposed || !identical(session.backend, backend)) return;
          _missedKeepAliveCount = 0;
          if (_phase == ReconnectPhase.disconnected) {
            _phase = ReconnectPhase.idle;
            _emit(const ReconnectStatusChanged(TermSessionStatus.connected));
          }
          return;
        } on Object catch (error, stackTrace) {
          if (_disposed || !identical(session.backend, backend)) return;
          lastError = error;
          lastStackTrace = stackTrace;
          if (backend.isClosed) break;
        }
      }
      _handleConnectionCheckFailure(
        lastError ?? StateError('SSH keep-alive did not run'),
        stackTrace: lastStackTrace,
        immediate: immediate,
      );
    } finally {
      _isCheckingConnection = false;
      if (_hasPendingImmediateCheck && !_disposed) {
        _hasPendingImmediateCheck = false;
        unawaited(checkConnectionHealth(immediate: true));
      }
    }
  }

  void _handleConnectionCheckFailure(
    Object error, {
    StackTrace? stackTrace,
    bool immediate = false,
  }) {
    Loggers.root.warning('SSH keep-alive failed', error, stackTrace);
    _missedKeepAliveCount += 1;

    if (!immediate && _missedKeepAliveCount < maxKeepAliveFailures) {
      return;
    }

    _missedKeepAliveCount = 0;
    unawaited(onConnectionLossSuspected());
  }

  /// Whether [backend] still answers, within the keep-alive's own timeout.
  Future<bool> answers(ShellBackend? backend) async {
    if (backend == null || backend.isClosed) return false;
    try {
      await backend.ping().timeout(connectionCheckTimeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Automatic recovery after keep-alive failure or closed transport.
  Future<void> onConnectionLossSuspected() async {
    if (_disposed || isBusy || _endRequested) return;

    _phase = ReconnectPhase.autoRecovering;
    _reconnectCancelled = false;
    _discontinuityTimer?.cancel();
    _emit(const ReconnectTerminalNotice(ReconnectNotice.disconnected));
    _emit(const ReconnectStatusChanged(TermSessionStatus.disconnected));

    final restored = await _tryReconnect(
      tmuxSession: session.tmux.currentSessionName,
    );
    if (_disposed) return;
    if (restored) {
      _phase = ReconnectPhase.idle;
      return;
    }

    // When a Mosh reconnect fails on a non-adopted page, leave the failure
    // card visible so the user can retry or switch to plain SSH directly
    // instead of covering it with the modal disconnect prompt.
    if (isMoshFallbackAvailable() && !isAdopted) {
      _phase = ReconnectPhase.disconnected;
      return;
    }

    _phase = ReconnectPhase.askingLeave;
    _emit(const ReconnectAskLeave());
  }

  /// Manual reconnect requested by the user.
  Future<void> reconnectUser() async {
    if (_disposed || !canReconnect()) return;
    if (isBusy || _confirmingUserReconnect || isOpeningTerminal()) return;
    _endRequested = false;

    if (!isInitialConnectionReady()) {
      _emit(const ReconnectRetryInitial());
      return;
    }

    final shell = session.foreground;
    final backend = session.backend;
    final tmux = session.tmux.currentSessionName;
    if (tmux == null || tmux.isEmpty) {
      final bool confirmed;
      _confirmingUserReconnect = true;
      try {
        confirmed = await confirmUserReconnect();
      } finally {
        _confirmingUserReconnect = false;
      }
      if (!confirmed || _disposed) return;
      if (isBusy ||
          isOpeningTerminal() ||
          !identical(session.foreground, shell) ||
          !identical(session.backend, backend)) {
        return;
      }
    }

    _phase = ReconnectPhase.userReconnecting;
    _reconnectCancelled = false;
    _discontinuityTimer?.cancel();
    _missedKeepAliveCount = 0;
    _emit(const ReconnectTerminalNotice(ReconnectNotice.reconnecting));

    final alive = await answers(backend);
    if (_disposed) return;
    // Ended or cancelled during the ping: nothing has been torn down yet. A
    // cancelled one reports what the ping found and goes back to watching the
    // link, whose next answer restores it.
    if (_reconnectAborted) {
      if (_endRequested) {
        _phase = ReconnectPhase.idle;
        return;
      }
      _phase = alive ? ReconnectPhase.idle : ReconnectPhase.disconnected;
      _emit(
        ReconnectStatusChanged(
          alive ? TermSessionStatus.connected : TermSessionStatus.disconnected,
        ),
      );
      startHealthTimer();
      return;
    }
    final restored = await _tryReconnect(
      tmuxSession: session.tmux.currentSessionName,
      keepLink: alive,
    );
    if (_disposed) return;

    if (restored) {
      _phase = ReconnectPhase.idle;
      return;
    }

    _emit(const ReconnectTerminalNotice(ReconnectNotice.failed));
    _phase = ReconnectPhase.disconnected;
    _emit(const ReconnectStatusChanged(TermSessionStatus.disconnected));
  }

  /// Cancels an in-flight reconnect attempt and closes the progress prompt.
  void cancelReconnect() {
    _reconnectCancelled = true;
    _emit(const ReconnectProgressVisible(false));
  }

  /// Completes [ReconnectAskLeave] after the user answers the disconnect sheet.
  void resolveLeavePrompt(DisconnectAction? action) {
    if (_disposed) return;

    if (action == DisconnectAction.useSsh) {
      _phase = ReconnectPhase.idle;
      _emit(const ReconnectFallbackToSsh());
      return;
    }

    if (action == DisconnectAction.leave) {
      _phase = ReconnectPhase.idle;
      _emit(const ReconnectLeaveRequested());
      return;
    }

    // If the client is gone or its transport already closed, "stay" means
    // "try again" rather than resuming monitoring of a dead connection.
    final backend = session.backend;
    if (backend == null || backend.isClosed) {
      _phase = ReconnectPhase.idle;
      unawaited(onConnectionLossSuspected());
      return;
    }

    _phase = ReconnectPhase.idle;
    _emit(const ReconnectStatusChanged(TermSessionStatus.connected));
    startHealthTimer();
  }

  Future<bool> _tryReconnect({
    String? tmuxSession,
    bool keepLink = false,
  }) async {
    _emit(const ReconnectProgressVisible(true));
    try {
      return await _reconnect(tmuxSession: tmuxSession, keepLink: keepLink);
    } catch (e, st) {
      Loggers.app.warning('SSH reconnect threw', e, st);
      return false;
    } finally {
      // Dismiss before returning so any follow-up prompt goes up over an empty
      // navigator. Guarded in [_emit] when already disposed (dispose handles
      // deferred dismissal itself).
      _emit(const ReconnectProgressVisible(false));
    }
  }

  Future<bool> _reconnect({String? tmuxSession, bool keepLink = false}) async {
    session.dropBackend(alive: keepLink);
    _emit(const ReconnectStatusChanged(TermSessionStatus.connecting));

    var restored = false;
    ShellSession? unboundShell;
    try {
      var connected = false;
      for (
        var attempt = 0;
        attempt < maxReconnectAttempts && !_reconnectAborted;
        attempt++
      ) {
        if (attempt > 0) {
          final backoffMs =
              (reconnectBaseInterval.inMilliseconds << (attempt - 1))
                  .clamp(0, reconnectMaxInterval.inMilliseconds)
                  .toInt();
          await Future.delayed(Duration(milliseconds: backoffMs));
          if (_reconnectAborted) return false;
        }
        try {
          await connectBackend();
          connected = true;
          break;
        } catch (e) {
          // The person dismissed a prompt: neither another try nor another
          // transport answers that.
          if (isSshAuthCancelled(e)) return false;
          Loggers.app.info(
            'SSH reconnect attempt ${attempt + 1}/$maxReconnectAttempts failed',
          );
        }
      }

      if (_reconnectAborted || !connected) {
        if (!connected && !_reconnectAborted) {
          Loggers.app.info(
            'SSH reconnect failed after $maxReconnectAttempts attempts',
          );
        }
        return false;
      }

      final spi = session.spi;
      final hasAlternateTransport =
          spi != null &&
          SpiRouteQuery.fallbackTransportOf(spi) != null &&
          connectBackendExcluding != null;
      var clearTmuxOnShellReady = false;
      ServerTransport? fallbackAfterTmuxDrop;

      Future<({bool handled, bool restored, ShellSession? shell})>
      failoverAndRestore({
        required ServerTransport failedTransport,
        required bool linkAlive,
      }) async {
        session.dropBackend(alive: linkAlive);
        try {
          await connectBackendExcluding!({failedTransport});
          if (_reconnectAborted) {
            return (handled: true, restored: false, shell: null);
          }
          if (tmuxSession != null && tmuxSession.isNotEmpty) {
            if (session.backend?.supportsTmux ?? false) {
              final outcome = await reattachTmux(
                tmuxSession,
                isCurrent: () => !_reconnectAborted,
              );
              if (_reconnectAborted) {
                return (handled: true, restored: false, shell: null);
              }
              switch (outcome) {
                case TmuxReattachResult.attached:
                  startHealthTimer();
                  _emit(const ReconnectRestored());
                  return (handled: true, restored: true, shell: null);
                case TmuxReattachResult.failed:
                  return (handled: true, restored: false, shell: null);
                case TmuxReattachResult.missing:
                  clearTmuxOnShellReady = true;
              }
            } else {
              clearTmuxOnShellReady = true;
            }
          }
          final nextShell = await session.openShell();
          return (handled: false, restored: false, shell: nextShell);
        } on MoshException catch (moshErr) {
          _emit(ReconnectMoshFailed(moshErr));
          return (handled: true, restored: false, shell: null);
        }
      }

      if (tmuxSession != null && tmuxSession.isNotEmpty) {
        if (!(session.backend?.supportsTmux ?? false)) {
          Loggers.app.info(
            '[TMUX] Reconnected backend does not support tmux, '
            'falling back to a raw shell',
          );
          // Defer clearing the saved tmux target until the replacement raw
          // shell actually opens, so a failed Monitor PTY keeps the target
          // intact for a later SSH recovery.
          clearTmuxOnShellReady = true;
        } else {
          final outcome = await reattachTmux(
            tmuxSession,
            isCurrent: () => !_reconnectAborted,
          );
          // A shell bound before the abort is the foreground, which
          // [_failReconnect] closes, detaching its client only if the session
          // still holds that one.
          if (_reconnectAborted) return false;
          switch (outcome) {
            case TmuxReattachResult.attached:
              restored = true;
              startHealthTimer();
              _emit(const ReconnectRestored());
              return true;
            case TmuxReattachResult.failed:
              // If the transport itself died during tmux discovery on a
              // dual-transport server, fail over to the alternate transport
              // instead of leaving the terminal disconnected; otherwise keep
              // the saved tmux target for the next retry.
              final failedTransport = session.backendTransport;
              if (hasAlternateTransport &&
                  failedTransport != null &&
                  !(await answers(session.backend))) {
                if (_reconnectAborted) return false;
                fallbackAfterTmuxDrop = failedTransport;
              } else {
                return false;
              }
            case TmuxReattachResult.missing:
              Loggers.app.info(
                '[TMUX] Previous tmux session "$tmuxSession" no longer available, '
                'falling back to a raw shell',
              );
              clearTmuxOnShellReady = true;
          }
        }
      }

      ShellSession? shell;
      if (fallbackAfterTmuxDrop != null) {
        final failedTransport = fallbackAfterTmuxDrop;
        Loggers.app.info(
          'Reconnected transport ${failedTransport.name} dropped during tmux '
          'discovery, trying remaining transports',
        );
        final failover = await failoverAndRestore(
          failedTransport: failedTransport,
          linkAlive: false,
        );
        if (failover.handled) {
          restored = failover.restored;
          return failover.restored;
        }
        shell = failover.shell;
      } else {
        try {
          shell = await session.openShell();
        } on MoshException catch (e) {
          _emit(ReconnectMoshFailed(e));
          return false;
        } catch (e, s) {
          final failedTransport = session.backendTransport;
          if (!hasAlternateTransport ||
              failedTransport == null ||
              isTransportFailoverBlocked(e) ||
              _reconnectAborted) {
            rethrow;
          }
          Loggers.app.info(
            'Reconnected shell over ${failedTransport.name} failed, '
            'trying remaining transports',
            e,
            s,
          );
          final linkAlive = await answers(session.backend);
          if (_reconnectAborted) return false;
          final failover = await failoverAndRestore(
            failedTransport: failedTransport,
            linkAlive: linkAlive,
          );
          if (failover.handled) {
            restored = failover.restored;
            return failover.restored;
          }
          shell = failover.shell;
        }
      }

      if (shell == null || _reconnectAborted) {
        unboundShell = shell;
        return false;
      }

      if (clearTmuxOnShellReady) {
        session.tmux.clear();
      }
      restored = true;
      startHealthTimer();
      _emit(ReconnectRestored(rawShell: shell));
      return true;
    } finally {
      if (!restored) {
        await _failReconnect(unbound: unboundShell);
      }
    }
  }

  Future<void> _failReconnect({ShellSession? unbound}) async {
    final alive =
        !_disposed &&
        (_reconnectCancelled
            ? session.backend?.isClosed == false
            : await answers(session.backend));
    if (!_disposed) {
      session.dropBackend(alive: alive, unbound: unbound);
      return;
    }
    try {
      unbound?.close();
    } catch (e, st) {
      Loggers.app.warning('Failed to close shell', e, st);
    }
  }

  void _emit(TerminalReconnectEvent event) {
    if (_disposed) return;
    onEvent(event);
  }

  void dispose() {
    _disposed = true;
    _reconnectCancelled = true;
    _discontinuityTimer?.cancel();
    _discontinuityTimer = null;
  }
}
