import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_client.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_models.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/data/terminal/tmux/tmux_restore_state.dart';

/// Owns the live [TmuxControlClient] and restore metadata for a [TerminalSession].
///
/// Living on the session rather than on a page ensures workspace handoff,
/// `onLeave`, and adoption preserve the live control client and restore state,
/// and [TerminalSession.close] is the sole place that tears down the client.
final class TerminalTmuxState extends ChangeNotifier {
  TmuxControlClient? _client;
  StreamSubscription<TmuxControlSnapshot>? _snapshotSubscription;
  bool _disposed = false;

  String? _currentSessionName;
  int? _currentWindowIndex;
  String? _restorableSessionName;
  int? _restorableWindowIndex;

  /// Called by the currently attached page when the live client closes.
  void Function(TmuxControlClient client, bool cleanExit)? onClientClosed;

  TmuxControlClient? get client => _client;
  String? get currentSessionName => _currentSessionName;
  int? get currentWindowIndex => _currentWindowIndex;
  String? get restorableSessionName => _restorableSessionName;
  int? get restorableWindowIndex => _restorableWindowIndex;
  bool get isAttached => _client != null;

  TmuxRestoreState get restoreState => TmuxRestoreState(
    sessionName: _restorableSessionName,
    windowIndex: _restorableWindowIndex,
  );

  /// Claims ownership of a newly created control client.
  void attach(TmuxControlClient client) {
    if (_disposed) return;
    if (identical(_client, client)) return;
    _client?.onClosed = null;
    _cancelSnapshotSubscription();
    _client = client;
    client.onClosed = (cleanExit) {
      if (_disposed || !identical(_client, client)) return;
      final handler = onClientClosed;
      if (handler != null) {
        handler(client, cleanExit);
        // A clean exit leaves the client for the page's raw-shell fallback to
        // recognise; a dropped one is never sent another command.
        if (!cleanExit && identical(_client, client)) _drop(client);
      } else if (cleanExit) {
        clear();
      } else {
        _drop(client);
      }
    };
    if (client.snapshot case final snapshot?) {
      _recordSnapshot(snapshot);
    }
    _snapshotSubscription = client.snapshots.listen(_handleSnapshot);
    notifyListeners();
  }

  /// Detaches [client], which its link has dropped, and releases it: nothing
  /// else holds it once it is off the session.
  void _drop(TmuxControlClient client) {
    detach();
    unawaited(client.dispose());
  }

  /// Drops the client reference without clearing restore state or disposing it.
  void detach() {
    if (_disposed || _client == null) return;
    _client?.onClosed = null;
    _cancelSnapshotSubscription();
    _client = null;
    notifyListeners();
  }

  /// Clears both the live client reference and restore state.
  void clear() {
    if (_disposed) return;
    final hadState =
        _client != null ||
        _currentSessionName != null ||
        _currentWindowIndex != null ||
        _restorableSessionName != null ||
        _restorableWindowIndex != null;
    _client?.onClosed = null;
    _cancelSnapshotSubscription();
    _client = null;
    _currentSessionName = null;
    _currentWindowIndex = null;
    _restorableSessionName = null;
    _restorableWindowIndex = null;
    if (hadState) notifyListeners();
  }

  /// Saves the latest session/window state for restoration after reconnect.
  void saveState({required String sessionName, int? windowIndex}) {
    if (_disposed) return;
    _currentSessionName = sessionName;
    _currentWindowIndex = windowIndex;
    _restorableSessionName = sessionName;
    _restorableWindowIndex = windowIndex;
    notifyListeners();
  }

  /// A tmux pane by its window and its own name, for a heading over what it
  /// reports. Null once the pane is not in the attached session.
  String? paneLabel(TmuxPaneId pane) {
    final snapshot = _client?.snapshot;
    final windowId = snapshot?.paneWindows[pane];
    if (snapshot == null || windowId == null) return null;
    final window = snapshot.windows.where((w) => w.id == windowId).firstOrNull;
    if (window == null) return null;
    final label = '${window.index}:${window.name}';
    final shown = window.panes.where((p) => p.id == pane).firstOrNull;
    return shown == null || window.panes.length < 2
        ? label
        : '$label · ${shown.index}:${shown.displayName}';
  }

  Future<void>? _disposeFuture;

  /// Disposes the owned client and cancels subscriptions. Only called when
  /// the owning [TerminalSession] ends.
  Future<void> disposeClient() {
    final existing = _disposeFuture;
    if (existing != null) return existing;
    dispose();
    return _disposeFuture!;
  }

  @override
  void dispose() {
    if (_disposeFuture != null) return;
    _disposed = true;
    onClientClosed = null;
    final sub = _snapshotSubscription;
    _snapshotSubscription = null;
    final client = _client;
    _client = null;
    client?.onClosed = null;
    super.dispose();
    _disposeFuture = () async {
      await sub?.cancel();
      await client?.dispose();
    }();
  }

  void _cancelSnapshotSubscription() {
    final sub = _snapshotSubscription;
    _snapshotSubscription = null;
    if (sub != null) unawaited(sub.cancel());
  }

  void _handleSnapshot(TmuxControlSnapshot snapshot) {
    if (_disposed) return;
    _recordSnapshot(snapshot);
  }

  void _recordSnapshot(TmuxControlSnapshot snapshot) {
    _currentSessionName = snapshot.session.name;
    _currentWindowIndex = snapshot.activeWindow?.index;
    _restorableSessionName = snapshot.session.name;
    _restorableWindowIndex = snapshot.activeWindow?.index;
  }
}
