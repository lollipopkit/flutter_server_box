import 'dart:async';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/terminal/redrawing_shell.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_client.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_models.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/data/terminal/tmux/tmux_output_normalizer.dart';
import 'package:xterm_plus/core.dart';

/// Presents a `tmux -CC` client to [TerminalSession] as an ordinary shell.
///
/// Only the active pane is rendered. Split-pane layout remains tmux state,
/// not Flutter UI; switching panes/windows is followed through control-mode
/// notifications and `capture-pane`.
///
/// Every pane's program status is read, the hidden ones' included: a pane in
/// the background is where a program waiting for the user is easy to miss.
final class TmuxControlShellSession implements ShellSession, RedrawingShell {
  final TmuxControlClient _client;
  final ShellSession _session;
  final _outputController = StreamController<ShellOutput>();
  late final TmuxOutputNormalizer _normalizeOutput = TmuxOutputNormalizer()
    ..onUnknownEscape = (escape) {
      Loggers.app.warning('tmux pane used unsupported $escape');
    }
    ..onStatus = (event) {
      final pane = _normalizedPaneId;
      if (pane != null) onPaneStatus?.call(pane, event);
    };

  /// Reads the status of panes not shown; their output goes nowhere else.
  final _hiddenPanes = <TmuxPaneId, TmuxOutputNormalizer>{};
  StreamSubscription<TmuxControlPaneOutput>? _paneOutputSubscription;
  StreamSubscription<TmuxControlSnapshot>? _snapshotSubscription;
  Future<void> _done = Future.value();
  bool _ended = false;
  bool _closed = false;
  TmuxPaneId? _normalizedPaneId;

  /// A pane's program status report, progress bar or shell integration mark.
  void Function(TmuxPaneId pane, TerminalStatusEvent event)? onPaneStatus;

  /// The panes of the session, after every refresh: any other has closed.
  void Function(Iterable<TmuxPaneId> panes)? onPanes;

  TmuxControlShellSession(this._client, this._session) {
    _paneOutputSubscription = _client.paneOutput.listen(_handlePaneOutput);
    _snapshotSubscription = _client.snapshots.listen(_handleSnapshot);
    _done = _session.done;
    unawaited(_done.whenComplete(_handleDone));
  }

  TmuxControlClient get client => _client;

  /// The underlying PTY session carrying the `tmux -CC` byte stream.
  ShellSession get underlyingSession => _session;

  @override
  Stream<ShellOutput> get output => _outputController.stream;

  @override
  Stream<Uint8List>? get stdout => output.map((chunk) => chunk.data);

  @override
  Stream<Uint8List>? get stderr => null;

  @override
  void write(List<int> data) {
    if (_ended || _closed) return;
    _client.sendInput(data);
  }

  @override
  void resizeTerminal(int width, int height) {
    if (_ended || _closed) return;
    _session.resizeTerminal(width, height);
    _client.resizeWindow(width, height);
  }

  @override
  Future<void> get done => _done;

  @override
  void close() {
    if (_closed) return;
    _flushOutputNormalizer();
    _ended = true;
    _closed = true;
    unawaited(_client.dispose());
    unawaited(_snapshotSubscription?.cancel());
    unawaited(
      _paneOutputSubscription?.cancel().then((_) {
        if (!_outputController.isClosed) {
          _outputController.close();
        }
      }),
    );
    _session.close();
  }

  void _handlePaneOutput(TmuxControlPaneOutput event) {
    if (_ended || _closed) return;
    final activePane = _client.snapshot?.activePaneId;
    if (activePane == null || event.paneId != activePane) {
      _scanHiddenPane(event);
      return;
    }
    _hiddenPanes.remove(event.paneId);

    // A partial escape from the previous pane has no meaning at this boundary,
    // nor before a capture written over the screen.
    final switched = _normalizedPaneId != event.paneId;
    if (switched || event.redraw) {
      _normalizedPaneId = event.paneId;
      _normalizeOutput.reset();
    }
    final normalized = _normalizeOutput(event.data);
    if (normalized.isEmpty) return;
    _outputController.add(
      ShellOutput(normalized, redraw: event.redraw, switched: switched && event.redraw),
    );
  }

  void _scanHiddenPane(TmuxControlPaneOutput event) {
    final scanner = _hiddenPanes.putIfAbsent(
      event.paneId,
      () => TmuxOutputNormalizer()
        ..onStatus = (status) => onPaneStatus?.call(event.paneId, status),
    );
    scanner(event.data);
  }

  void _handleSnapshot(TmuxControlSnapshot snapshot) {
    if (_ended || _closed) return;
    final panes = snapshot.paneWindows.keys;
    // An empty list is a refresh that could not read it, not a session
    // without panes: tmux has none of those.
    if (panes.isEmpty) return;
    _hiddenPanes.removeWhere((id, _) => !snapshot.paneWindows.containsKey(id));
    onPanes?.call(panes);
  }

  void _handleDone() {
    _ended = true;
    _flushOutputNormalizer();
    if (_outputController.isClosed) return;
    _outputController.close();
  }

  void _flushOutputNormalizer() {
    final pending = _normalizeOutput.close();
    if (pending.isEmpty || _outputController.isClosed) return;
    _outputController.add(ShellOutput(pending));
  }
}
