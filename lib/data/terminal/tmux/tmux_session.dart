import 'dart:async';

import 'package:server_box/data/terminal/persistent_shell.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/data/terminal/tmux/tmux_session_info.dart';
import 'package:server_box/data/terminal/tmux/tmux_session_scanner.dart';
import 'package:server_box/data/terminal/tmux/tmux_window_info.dart';

/// A user's tmux selection for a new terminal connection.
sealed class TmuxAttachChoice {
  const TmuxAttachChoice();
}

/// Attach to an existing tmux session, optionally at a specific window.
///
/// [sessionId] is preferred when discovery or a live client provided it;
/// [sessionName] remains the display and legacy-restoration identity.
final class TmuxAttachExisting extends TmuxAttachChoice {
  final String sessionName;
  final TmuxSessionId? sessionId;
  final int? windowIndex;
  const TmuxAttachExisting({
    required this.sessionName,
    this.sessionId,
    this.windowIndex,
  });

  String get target => sessionId?.value ?? sessionName;
}

/// Creates a tmux session named [sessionName].
final class TmuxAttachNew extends TmuxAttachChoice {
  final String sessionName;
  const TmuxAttachNew({required this.sessionName});
}

/// Opens the raw shell without tmux.
final class TmuxAttachSkip extends TmuxAttachChoice {
  const TmuxAttachSkip();
}

/// Manages tmux session discovery while a terminal is being opened.
///
/// This is a short-lived discovery handle used before the foreground
/// `tmux -CC` client is attached; live state and switching are handled by
/// [TmuxControlClient].
final class TmuxSession {
  final Future<void> Function()? _onDispose;
  final TmuxSessionScanner _scanner;

  TmuxSession(PersistentShell shell)
    : _onDispose = shell.close,
      _scanner = TmuxSessionScanner(shell);

  TmuxSession.runner(
    TmuxCommandRunner run, {
    this._onDispose,
  }) : _scanner = TmuxSessionScanner.runner(run);

  TmuxSessionScanner get scanner => _scanner;

  /// Whether tmux is available on the remote server. Throws when the probe
  /// failed (see [TmuxSessionScanner.isTmuxAvailable]).
  Future<bool> isAvailable() => _scanner.isTmuxAvailable();

  /// Discover available sessions; null when listing them failed.
  Future<List<TmuxSessionInfo>?> tryListSessions() => _scanner.tryListSessions();

  /// List windows while preserving command failure as null.
  Future<List<TmuxWindowInfo>?> tryListWindows(String sessionTarget) =>
      _scanner.tryListWindows(sessionTarget);

  /// Close the underlying discovery resource, if any.
  Future<void> dispose() async {
    try {
      await _onDispose?.call();
    } catch (_) {}
  }
}
