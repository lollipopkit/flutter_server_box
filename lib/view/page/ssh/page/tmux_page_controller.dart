import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/persistent_shell.dart';
import 'package:server_box/data/terminal/terminal_reconnect_coordinator.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/tmux/tmux_export.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/view/page/ssh/widget/tmux_session_picker_sheet.dart';

typedef TmuxSessionPicker = Future<TmuxSessionPickerResult?> Function({
  required List<TmuxPickerSession> sessions,
  required String defaultSessionName,
  TmuxSessionId? selectedSessionId,
  bool showSkip,
  bool showDetach,
});

/// Orchestrates tmux discovery, launch planning, control-mode attach,
/// reattach, fallback to raw shell, switcher UI, and window/pane commands for
/// an [SSHPageState].
///
/// The live [TmuxControlClient] and restore metadata are owned by
/// [TerminalSession.tmux] so workspace handoff and adoption preserve them; this
/// controller only subscribes while the page is mounted and detaches on dispose.
final class TmuxPageController {
  TmuxPageController({
    required this.session,
    required this.isMounted,
    required this.onRedraw,
    required this.bindForeground,
    this.onForegroundUnbound,
    required this.focusTerminal,
    required this.onFallbackShellFailed,
    required this.pickSession,
    required this.showUnavailableToast,
    required this.showErrorToast,
    this.discoverySessionFactory,
  }) {
    session.tmux.addListener(_onTmuxChanged);
    session.tmux.onClientClosed = _onClientClosed;
  }

  late final void Function() _onTmuxChanged = _handleTmuxChanged;
  late final void Function(TmuxControlClient, bool) _onClientClosed =
      _handleClientClosed;

  final TerminalSession session;
  final bool Function() isMounted;
  final void Function() onRedraw;
  final void Function(ShellSession shell) bindForeground;
  final void Function()? onForegroundUnbound;
  final void Function() focusTerminal;
  final void Function() onFallbackShellFailed;
  final TmuxSessionPicker pickSession;
  final void Function() showUnavailableToast;
  final void Function(String message) showErrorToast;
  final Future<TmuxSession> Function()? discoverySessionFactory;

  bool _switching = false;
  bool _disposed = false;

  /// Whether this page still holds the session: neither detached nor gone.
  bool get _owned => !_disposed && isMounted();

  bool get canTmux => session.backend?.supportsTmux ?? false;
  TmuxControlClient? get client => session.tmux.client;
  String? get currentSessionName => session.tmux.currentSessionName;
  int? get currentWindowIndex => session.tmux.currentWindowIndex;

  /// Detaches this page's listeners from [TerminalSession.tmux] without
  /// disposing the underlying client.
  void detachFromPage() {
    if (_disposed) return;
    _disposed = true;
    session.tmux.removeListener(_onTmuxChanged);
    if (identical(session.tmux.onClientClosed, _onClientClosed)) {
      session.tmux.onClientClosed = null;
    }
  }

  void _handleTmuxChanged() {
    if (!_owned) return;
    onRedraw();
  }

  void _handleClientClosed(TmuxControlClient closedClient, bool cleanExit) {
    if (!_owned || !cleanExit) return;
    final foreground = session.foreground;
    if (identical(client, closedClient) &&
        foreground is TmuxControlShellSession &&
        identical(foreground.client, closedClient)) {
      unawaited(fallbackToRawShellAfterExit());
    }
  }

  void _logInfo(String message) => Loggers.app.info('[TMUX] $message');

  String _defaultSessionName() {
    final configured = Stores.setting.tmuxSessionName.fetch();
    return configured.isEmpty ? 'server_box' : configured;
  }

  /// Maps a picker sheet result into a [TmuxLaunchPlan].
  static TmuxLaunchPlan launchPlanFromPick(
    TmuxSessionPickerResult? picked, {
    required String tmuxBin,
  }) {
    final choice = switch (picked) {
      TmuxPickExisting(:final sessionId, :final sessionName) =>
        TmuxAttachExisting(sessionName: sessionName, sessionId: sessionId),
      TmuxPickNew(:final sessionName) => TmuxAttachNew(
        sessionName: sessionName,
      ),
      TmuxPickSkip() || TmuxPickDetach() || null => null,
    };
    if (choice == null) return const TmuxLaunchPlan.none();
    return buildChosenTmuxLaunchPlan(choice, tmuxBin: tmuxBin);
  }

  /// [listedOn] is the backend [sessions] were listed on: their ids name
  /// sessions of that tmux server, so a pick made after a reconnect attaches
  /// nothing.
  Future<TmuxLaunchPlan> _pickDiscoveryLaunchPlan(
    List<TmuxSessionInfo> sessions, {
    required String tmuxBin,
    required String defaultSessionName,
    required ShellBackend? listedOn,
  }) async {
    if (!_owned) return const TmuxLaunchPlan.none();
    final picked = await pickSession(
      sessions: [
        for (final info in sessions) TmuxPickerSession.fromDiscovery(info),
      ],
      defaultSessionName: defaultSessionName,
      showSkip: true,
    );
    if (!_owned || !identical(session.backend, listedOn)) {
      return const TmuxLaunchPlan.none();
    }
    return launchPlanFromPick(picked, tmuxBin: tmuxBin);
  }

  /// Takes [client] as the session's tmux client. Its initialized snapshot
  /// says where it landed; [sessionName] and [windowIndex], what was asked
  /// for, stand in only when it has none.
  void _attachClient(
    TmuxControlClient client, {
    required String sessionName,
    int? windowIndex,
  }) {
    session.tmux.attach(client);
    if (client.snapshot == null) {
      session.tmux.saveState(sessionName: sessionName, windowIndex: windowIndex);
    }
  }

  /// Opens either a tmux control-mode foreground session or a plain shell
  /// according to settings and restore state.
  Future<ShellSession?> openForegroundSession({
    required bool hasInitCommand,
    bool skipAutoTmux = false,
  }) async {
    final plan = await _resolveForegroundLaunchPlan(
      hasInitCommand: hasInitCommand,
      skipAutoTmux: skipAutoTmux,
    );
    // Detached meanwhile, the session's tmux state may be another page's.
    if (!_owned) return null;

    if (plan.shouldLaunchTmux) {
      TmuxControlShellSession? shell;
      try {
        shell = await openControlSession(
          plan.command!,
          sessionId: plan.sessionId,
          sessionName: plan.sessionName,
          windowIndex: plan.windowIndex,
          monitorNodeId: plan.monitorNodeId,
        );
      } catch (e, st) {
        Loggers.app.warning('Failed to open foreground tmux session', e, st);
        if (_owned) session.tmux.clear();
        rethrow;
      }
      if (!_owned) {
        if (shell != null) discardControlSession(shell);
        return null;
      }
      if (shell == null) {
        session.tmux.clear();
        return null;
      }
      _attachClient(
        shell.client,
        sessionName: plan.sessionName!,
        windowIndex: plan.windowIndex,
      );
      return shell;
    }

    session.tmux.clear();
    final shell = await session.openShell();
    if (!_owned) {
      shell?.close();
      return null;
    }
    return shell;
  }

  /// Starts the foreground `tmux -CC` client and initializes its first state.
  ///
  /// The underlying session must have a PTY: without one tmux exits before
  /// speaking control mode. [TerminalSession.execute] allocates one for SSH /
  /// local backends, and [MonitorShellBackend.openTmuxControl] opens a
  /// structured control-mode target on Monitor agents.
  Future<TmuxControlShellSession?> openControlSession(
    String command, {
    TmuxSessionId? sessionId,
    String? sessionName,
    int? windowIndex,
    String? monitorNodeId,
  }) async {
    final ShellSession? rawSession;
    final backend = session.backend;
    if (backend is MonitorShellBackend) {
      rawSession = await backend.openTmuxControl(
        width: session.terminal.viewWidth,
        height: session.terminal.viewHeight,
        sessionId: sessionId?.value,
        windowIndex: windowIndex,
        newSessionName: sessionId == null ? sessionName : null,
        onlyNodeId: monitorNodeId,
      );
    } else {
      rawSession = await session.execute(command);
    }
    if (rawSession == null) return null;

    final controlClient = TmuxControlClient(
      rawSession,
      maxScrollbackLines: session.terminal.maxLines,
    );
    controlClient.onCommandError = (failedCommand, error) {
      Loggers.app.warning('tmux control command failed: $failedCommand', error);
    };
    controlClient.onStateError = (error) {
      Loggers.app.warning('tmux control state refresh failed', error);
    };
    final tmuxShell = TmuxControlShellSession(controlClient, rawSession);
    try {
      await controlClient.initialize(captureActivePane: false);
      // Size this CC client's active window before capture so wide desktop
      // panes are not replayed into a narrow phone screen.
      tmuxShell.resizeTerminal(
        session.terminal.viewWidth,
        session.terminal.viewHeight,
      );
      await controlClient.refreshState(captureActivePane: true);
    } catch (_) {
      discardControlSession(tmuxShell);
      rethrow;
    }
    return tmuxShell;
  }

  /// Closes a tmux client that will not be the foreground, and detaches it
  /// only if the session still points at it.
  void discardControlSession(TmuxControlShellSession tmuxShell) {
    if (identical(client, tmuxShell.client)) session.tmux.detach();
    tmuxShell.close();
  }

  Future<bool> _replaceForegroundWithLaunchPlan(TmuxLaunchPlan plan) async {
    if (!canTmux || !plan.shouldLaunchTmux) return false;

    final oldSession = session.foreground;
    TmuxControlShellSession? tmuxShell;
    try {
      tmuxShell = await openControlSession(
        plan.command!,
        sessionId: plan.sessionId,
        sessionName: plan.sessionName,
        windowIndex: plan.windowIndex,
        monitorNodeId: plan.monitorNodeId,
      );
    } catch (e, st) {
      Loggers.app.warning(
        'Failed to replace foreground session with tmux',
        e,
        st,
      );
      return false;
    }

    if (tmuxShell == null) {
      Loggers.app.warning('Failed to replace foreground session with tmux');
      return false;
    }
    if (!_owned || !identical(session.foreground, oldSession)) {
      discardControlSession(tmuxShell);
      return false;
    }

    session.unbindForeground();
    onForegroundUnbound?.call();
    try {
      oldSession?.close();
    } catch (e, st) {
      Loggers.app.warning('Failed to close old foreground session', e, st);
    }

    _attachClient(
      tmuxShell.client,
      sessionName: plan.sessionName!,
      windowIndex: plan.windowIndex,
    );
    bindForeground(tmuxShell);
    focusTerminal();
    return true;
  }

  /// Returns to a raw shell after the attached tmux session exits cleanly.
  Future<void> fallbackToRawShellAfterExit() async {
    if (!_owned) return;

    final oldSession = session.foreground;
    session.tmux.clear();

    session.unbindForeground();
    onForegroundUnbound?.call();
    try {
      oldSession?.close();
    } catch (e, st) {
      Loggers.app.warning('Failed to close ended tmux session', e, st);
    }

    ShellSession? shell;
    try {
      shell = await session.openShell();
    } catch (e, st) {
      Loggers.app.warning(
        'Failed to fall back to raw shell after tmux exit',
        e,
        st,
      );
    }
    if (!_owned) {
      shell?.close();
      return;
    }

    if (session.foreground != null) {
      shell?.close();
      return;
    }
    if (shell == null) {
      onFallbackShellFailed();
      return;
    }

    bindForeground(shell);
    focusTerminal();
  }

  /// Re-attaches the previous tmux [sessionName] (+ window) after reconnecting.
  ///
  /// [isCurrent] is the reconnect attempt's own check: a shell opened after
  /// the attempt was cancelled is discarded, never bound.
  Future<TmuxReattachResult> reattach({
    required String sessionName,
    required bool Function() isCurrent,
  }) async {
    // Only treat a live non-tmux backend (such as Monitor PTY after failover)
    // as tmux-incapable; a null backend (or test fixture with a custom
    // discovery factory) still lets discovery distinguish failure from missing.
    if (session.backend != null && !session.backend!.supportsTmux) {
      return TmuxReattachResult.missing;
    }
    final ({TmuxSession session, String? Function() nodeId}) discovery;
    try {
      discovery = await _createDiscoverySession();
    } catch (e, st) {
      Loggers.app.warning('tmux discovery session on reconnect failed', e, st);
      return TmuxReattachResult.failed;
    }
    final control = discovery.session;
    try {
      bool available;
      try {
        available = await control.isAvailable();
      } catch (e, st) {
        Loggers.app.warning(
          'tmux availability check on reconnect failed',
          e,
          st,
        );
        return TmuxReattachResult.failed;
      }
      if (!available) return TmuxReattachResult.missing;

      final tmuxBin = control.scanner.tmuxBin ?? 'tmux';
      final List<TmuxSessionInfo>? sessions;
      try {
        sessions = await control.tryListSessions();
      } catch (e, st) {
        Loggers.app.warning('tmux list sessions on reconnect failed', e, st);
        return TmuxReattachResult.failed;
      }
      if (sessions == null) {
        Loggers.app.warning('tmux list sessions on reconnect failed');
        return TmuxReattachResult.failed;
      }
      TmuxSessionInfo? restoredSession;
      for (final info in sessions) {
        if (info.name == sessionName) {
          restoredSession = info;
          break;
        }
      }
      if (restoredSession == null) return TmuxReattachResult.missing;

      final restoredWindowIndex = currentWindowIndex;
      var windows = const <TmuxWindowInfo>[];
      if (restoredWindowIndex != null) {
        final listed = await control.tryListWindows(restoredSession.id.value);
        // Unknown is not gone: the saved window stays for the next attempt.
        if (listed == null) {
          Loggers.app.warning('tmux list windows on reconnect failed');
          return TmuxReattachResult.failed;
        }
        windows = listed;
      }
      final windowIndex = validateRestoredWindowIndex(
        restoredWindowIndex,
        windows,
      );
      final command = TmuxCommandBuilder.attachSession(
        restoredSession.id.value,
        windowIndex: windowIndex,
        tmuxBin: tmuxBin,
      );

      final TmuxControlShellSession? tmuxShell;
      try {
        tmuxShell = await openControlSession(
          command,
          sessionId: restoredSession.id,
          sessionName: sessionName,
          windowIndex: windowIndex,
          monitorNodeId: discovery.nodeId(),
        );
      } catch (e, st) {
        Loggers.app.warning('tmux control reattach failed', e, st);
        return TmuxReattachResult.failed;
      }
      if (tmuxShell == null) return TmuxReattachResult.failed;
      if (!_owned || !isCurrent()) {
        discardControlSession(tmuxShell);
        return TmuxReattachResult.failed;
      }

      _attachClient(
        tmuxShell.client,
        sessionName: sessionName,
        windowIndex: windowIndex,
      );
      bindForeground(tmuxShell);
      _logInfo(
        'Reconnected and re-attached tmux session "$sessionName"'
        '${windowIndex != null ? ' window $windowIndex' : ''}',
      );
      return TmuxReattachResult.attached;
    } finally {
      await control.dispose();
    }
  }

  Future<({TmuxSession session, String? Function() nodeId})>
  _createDiscoverySession() async {
    if (discoverySessionFactory case final factory?) {
      return (session: await factory(), nodeId: () => null);
    }
    final backend = session.backend;
    if (backend is MonitorShellBackend) {
      return backend.createTmuxDiscovery();
    }
    final sshClient = session.client;
    return (
      session: TmuxSession(
        PersistentShell(
          sshClient,
          sessionFactory: () async {
            if (sshClient != null) {
              final sh = await sshClient.execute(
                'sh',
                environment: session.environment,
              );
              return SshPersistentShellSession(sh);
            }
            return PtyPersistentShellSession.open(
              (command) async => (await session.execute(command))!,
            );
          },
        ),
      ),
      nodeId: () => null,
    );
  }

  Future<TmuxLaunchPlan> _resolveForegroundLaunchPlan({
    required bool hasInitCommand,
    bool skipAutoTmux = false,
  }) async {
    if (!Stores.setting.tmuxAuto.fetch() || !canTmux || skipAutoTmux) {
      return const TmuxLaunchPlan.none();
    }
    // A page opened to run a specific command/snippet runs it in a plain shell.
    if (hasInitCommand) {
      return const TmuxLaunchPlan.none();
    }

    final ({TmuxSession session, String? Function() nodeId}) discovery;
    final listedOn = session.backend;
    var timedOut = false;
    final discoveryFuture = _createDiscoverySession();
    unawaited(
      discoveryFuture.then(
        (lateDiscovery) {
          if (timedOut) unawaited(lateDiscovery.session.dispose());
        },
        onError: (_) {},
      ),
    );
    try {
      discovery = await discoveryFuture.timeout(
        const Duration(seconds: 5),
      );
    } on TimeoutException catch (e, st) {
      timedOut = true;
      Loggers.app.warning('tmux control session creation timed out', e, st);
      return const TmuxLaunchPlan.none();
    } catch (e, st) {
      Loggers.app.warning('tmux control session creation failed', e, st);
      return const TmuxLaunchPlan.none();
    }
    final tmuxSession = discovery.session;

    try {
      bool available;
      try {
        available = await tmuxSession.isAvailable();
      } catch (e, st) {
        Loggers.app.warning('tmux availability check failed', e, st);
        return const TmuxLaunchPlan.none();
      }
      if (!available) return const TmuxLaunchPlan.none();

      final tmuxBin = tmuxSession.scanner.tmuxBin ?? 'tmux';
      final sessions = await _loadTmuxSessions(tmuxSession);
      if (sessions == null) {
        showErrorToast('tmux: ${libL10n.fail}');
        return const TmuxLaunchPlan.none();
      }

      final restoredPlan = await _buildRestoredForegroundLaunchPlan(
        tmuxSession,
        sessions,
        tmuxBin: tmuxBin,
      );
      if (restoredPlan.shouldLaunchTmux) {
        return restoredPlan.withMonitorNodeId(discovery.nodeId());
      }

      final initialPlan = await _buildInitialForegroundLaunchPlan(
        sessions: sessions,
        tmuxBin: tmuxBin,
        listedOn: listedOn,
      );
      return initialPlan.withMonitorNodeId(discovery.nodeId());
    } finally {
      await tmuxSession.dispose();
    }
  }

  Future<List<TmuxSessionInfo>?> _loadTmuxSessions(
    TmuxSession tmuxSession,
  ) async {
    try {
      if (await tmuxSession.tryListSessions() case final sessions?) {
        return sessions;
      }
      Loggers.app.warning('tmux list sessions failed');
    } catch (e, st) {
      Loggers.app.warning('tmux list sessions failed', e, st);
    }
    return null;
  }

  Future<TmuxLaunchPlan> _buildRestoredForegroundLaunchPlan(
    TmuxSession tmuxSession,
    List<TmuxSessionInfo> sessions, {
    required String tmuxBin,
  }) async {
    final restoredState = session.tmux.restoreState;
    if (!restoredState.hasSession) return const TmuxLaunchPlan.none();

    TmuxSessionInfo? restoredSession;
    for (final info in sessions) {
      if (info.name == restoredState.sessionName) {
        restoredSession = info;
        break;
      }
    }
    if (restoredSession == null) return const TmuxLaunchPlan.none();

    final windows = restoredState.windowIndex == null
        ? const <TmuxWindowInfo>[]
        : await tmuxSession.tryListWindows(restoredSession.id.value) ??
              const <TmuxWindowInfo>[];

    final restoredPlan = buildRestoredTmuxLaunchPlan(
      restoredState,
      sessions,
      windows: windows,
      tmuxBin: tmuxBin,
    );
    if (restoredPlan.shouldLaunchTmux) {
      _logInfo(
        'Restoring tmux session "${restoredState.sessionName}"'
        '${restoredPlan.windowIndex != null ? ' window ${restoredPlan.windowIndex}' : ''}',
      );
      return restoredPlan;
    }

    Loggers.app.info(
      'Restored tmux session "${restoredState.sessionName}" not found, '
      'falling back to picker',
    );
    return const TmuxLaunchPlan.none();
  }

  Future<TmuxLaunchPlan> _buildInitialForegroundLaunchPlan({
    required List<TmuxSessionInfo> sessions,
    required String tmuxBin,
    required ShellBackend? listedOn,
  }) async {
    final showSelector = Stores.setting.tmuxShowSelector.fetch();
    final defaultName = _defaultSessionName();

    if (!showSelector) {
      return buildAutoTmuxLaunchPlan(
        sessions,
        defaultSessionName: defaultName,
        tmuxBin: tmuxBin,
      );
    }
    return _pickDiscoveryLaunchPlan(
      sessions,
      tmuxBin: tmuxBin,
      defaultSessionName: defaultName,
      listedOn: listedOn,
    );
  }

  /// Opens the tmux session switcher (live control mode or discovery).
  Future<void> showSwitcher({required bool isOpeningTerminal}) async {
    if (!canTmux || !_owned || isOpeningTerminal || _switching) {
      return;
    }
    _switching = true;
    try {
      await _runSwitcher();
    } finally {
      _switching = false;
    }
  }

  Future<void> _runSwitcher() async {
    final control = client;
    if (control != null) {
      await _showControlSessionSwitcher(control);
      return;
    }

    final listedOn = session.backend;
    final discovery = await _createDiscoverySession();
    final tmuxSession = discovery.session;
    try {
      final bool available;
      try {
        available = await tmuxSession.isAvailable();
      } catch (e, st) {
        Loggers.app.warning('tmux availability check failed', e, st);
        if (_owned) showErrorToast(libL10n.fail);
        return;
      }
      if (!available || !_owned) {
        if (_owned) showUnavailableToast();
        return;
      }
      final tmuxBin = tmuxSession.scanner.tmuxBin ?? 'tmux';

      final sessions = await tmuxSession.tryListSessions();
      if (!_owned) return;
      if (sessions == null) {
        showErrorToast(libL10n.fail);
        return;
      }

      final plan = (await _pickDiscoveryLaunchPlan(
        sessions,
        tmuxBin: tmuxBin,
        defaultSessionName: _defaultSessionName(),
        listedOn: listedOn,
      )).withMonitorNodeId(discovery.nodeId());
      if (!plan.shouldLaunchTmux) return;
      await _replaceForegroundWithLaunchPlan(plan);
    } finally {
      await tmuxSession.dispose();
    }
  }

  Future<void> _showControlSessionSwitcher(TmuxControlClient control) async {
    try {
      await control.refreshState();
    } catch (e, st) {
      Loggers.app.warning('Failed to refresh tmux control state', e, st);
      if (_owned) showUnavailableToast();
      return;
    }
    if (!_owned) return;

    final snapshot = control.snapshot;
    final picked = await pickSession(
      sessions: [
        for (final info
            in snapshot?.sessions ?? const <TmuxControlSessionSummary>[])
          TmuxPickerSession.fromControl(info),
      ],
      defaultSessionName: _defaultSessionName(),
      selectedSessionId: snapshot?.session.id,
      showDetach: true,
    );
    if (picked == null || !_owned || !identical(session.tmux.client, control)) {
      return;
    }

    try {
      switch (picked) {
        case TmuxPickExisting(:final sessionId):
          await control.switchSession(sessionId);
        case TmuxPickNew(:final sessionName):
          await control.createSession(sessionName);
        case TmuxPickDetach():
          await control.detach();
          return;
        case TmuxPickSkip():
          return;
      }
      focusTerminal();
    } catch (e, st) {
      Loggers.app.warning('Failed to switch tmux session', e, st);
      if (_owned) showErrorToast(libL10n.fail);
    }
  }

  Future<void> runControl(
    String action,
    Future<void> Function(TmuxControlClient control) op,
  ) async {
    final control = client;
    if (control == null) return;
    try {
      await op(control);
    } catch (e, st) {
      Loggers.app.warning('Failed to $action', e, st);
      if (_owned) showErrorToast(libL10n.fail);
    }
  }

  Future<void> selectWindow(TmuxWindowId windowId) =>
      runControl('select tmux window', (c) => c.selectWindow(windowId));

  Future<void> selectPane(TmuxPaneId paneId) =>
      runControl('select tmux pane', (c) => c.selectPane(paneId));

  Future<void> closePane(TmuxPaneId paneId) =>
      runControl('close tmux pane', (c) => c.closePane(paneId));

  Future<void> createWindow() =>
      runControl('create tmux window', (c) => c.newWindow());

  Future<void> closeWindow(TmuxWindowId windowId) =>
      runControl('close tmux window', (c) => c.closeWindow(windowId));

  Future<void> toggleZoom() =>
      runControl('toggle tmux zoom', (c) => c.toggleZoom());
}
