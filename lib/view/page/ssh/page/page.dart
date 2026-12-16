import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show Composer;
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/monitor/terminal.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/core/wake_lock.dart';
import 'package:server_box/data/model/ai/agent_command.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/keybinding.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';
import 'package:server_box/data/provider/app/keybindings.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/app/terminal_shell.dart';
import 'package:server_box/data/provider/server/await_client.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/provider/virtual_keyboard.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/program_status_alerts.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/data/terminal/terminal_a11y.dart';
import 'package:server_box/data/terminal/terminal_reconnect_coordinator.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/terminal_status.dart';
import 'package:server_box/data/terminal/terminal_status_alerts.dart';
import 'package:server_box/data/terminal/tmux/tmux_control_shell_session.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:server_box/data/terminal/virtual_key_support.dart';
import 'package:server_box/src/rust/api/files.dart';
import 'package:server_box/view/page/agent/activity.dart';
import 'package:server_box/view/page/agent/view.dart';
import 'package:server_box/view/page/file/server_file.dart';
import 'package:server_box/view/page/ssh/agent_panel_layout.dart';
import 'package:server_box/view/page/ssh/metrics_bar.dart';
import 'package:server_box/view/page/ssh/page/args.dart';
import 'package:server_box/view/page/ssh/page/tmux_page_controller.dart';
import 'package:server_box/view/page/ssh/page/virt_key_intro.dart';
import 'package:server_box/view/page/ssh/present_server.dart';
import 'package:server_box/view/page/ssh/text_view.dart';
import 'package:server_box/view/page/ssh/widget/mosh_status_banner.dart';
import 'package:server_box/view/page/ssh/widget/session_dock_scope.dart';
import 'package:server_box/view/page/ssh/widget/terminal_connection_progress.dart';
import 'package:server_box/view/page/ssh/widget/terminal_header.dart';
import 'package:server_box/view/page/ssh/widget/terminal_status_dot.dart';
import 'package:server_box/view/page/ssh/widget/terminal_title_format_sheet.dart';
import 'package:server_box/view/page/ssh/widget/tmux_session_picker_sheet.dart';
import 'package:server_box/view/page/ssh/widget/tmux_window_bar.dart';
import 'package:server_box/view/page/ssh/widget/virtual_key_semantics.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';
import 'package:xterm_plus/core.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

export 'package:server_box/view/page/ssh/page/args.dart'
    show SshPageArgs, TermSessionLifecycle;

part 'agent_panel.dart';
part 'init.dart';
part 'keyboard.dart';
part 'status.dart';
part 'virtual_key.dart';

class SSHPage extends ConsumerStatefulWidget {
  final SshPageArgs args;

  const SSHPage({super.key, required this.args});

  @override
  ConsumerState<SSHPage> createState() => SSHPageState();

  static const route = AppRouteArg<void, SshPageArgs>(
    page: SSHPage.new,
    path: '/ssh/page',
  );
}

const _horizonPadding = 7.0;
const _verticalPadding = 6.0;

/// How tall one row of virtual keys is.
const _kVirtKeyRowHeight = 37.0;

/// And the dots under them, when there is more than one page of rows.
const _kVirtKeyDotsHeight = 9.0;

/// How this page owns its [TerminalSession] when disposing.
enum _SessionOwnership {
  /// Created by a standalone route: close the session on dispose.
  owned,

  /// Held by a tab, or handed on via [SSHPageState.handOff]: the holder
  /// closes it, and may show it again on a page built later.
  shared,

  /// Handed back to [SshPageArgs.onLeave] on dispose, staying live.
  leaveToHost,
}

const _sshUiUnset = Object();

typedef _SshPageUiKey = ({Object key, bool adopted});

final class _SshPageUiState {
  const _SshPageUiState({
    required this.connectionStep,
    this.connectionFailureDetail,
    this.moshFallbackAvailable = false,
    this.introStep,
    this.introSteps,
    this.bgFilePath,
    this.bgFile,
    this.bgImageSize,
    this.tmuxRevision = 0,
    this.virtKeysRevision = 0,
  });

  final TerminalConnectionStep connectionStep;
  final String? connectionFailureDetail;
  final bool moshFallbackAvailable;
  final int? introStep;
  final List<VirtKeyIntroStep>? introSteps;
  final String? bgFilePath;
  final File? bgFile;
  final Size? bgImageSize;
  final int tmuxRevision;
  final int virtKeysRevision;

  _SshPageUiState copyWith({
    TerminalConnectionStep? connectionStep,
    Object? connectionFailureDetail = _sshUiUnset,
    bool? moshFallbackAvailable,
    Object? introStep = _sshUiUnset,
    Object? introSteps = _sshUiUnset,
    Object? bgFilePath = _sshUiUnset,
    Object? bgFile = _sshUiUnset,
    Object? bgImageSize = _sshUiUnset,
    int? tmuxRevision,
    int? virtKeysRevision,
  }) => _SshPageUiState(
    connectionStep: connectionStep ?? this.connectionStep,
    connectionFailureDetail: identical(connectionFailureDetail, _sshUiUnset)
        ? this.connectionFailureDetail
        : connectionFailureDetail as String?,
    moshFallbackAvailable: moshFallbackAvailable ?? this.moshFallbackAvailable,
    introStep: identical(introStep, _sshUiUnset)
        ? this.introStep
        : introStep as int?,
    introSteps: identical(introSteps, _sshUiUnset)
        ? this.introSteps
        : introSteps as List<VirtKeyIntroStep>?,
    bgFilePath: identical(bgFilePath, _sshUiUnset)
        ? this.bgFilePath
        : bgFilePath as String?,
    bgFile: identical(bgFile, _sshUiUnset) ? this.bgFile : bgFile as File?,
    bgImageSize: identical(bgImageSize, _sshUiUnset)
        ? this.bgImageSize
        : bgImageSize as Size?,
    tmuxRevision: tmuxRevision ?? this.tmuxRevision,
    virtKeysRevision: virtKeysRevision ?? this.virtKeysRevision,
  );
}

final class _SshPageUiNotifier extends Notifier<_SshPageUiState> {
  _SshPageUiNotifier(this._arg);

  final _SshPageUiKey _arg;

  @override
  _SshPageUiState build() => _SshPageUiState(
    connectionStep: _arg.adopted
        ? TerminalConnectionStep.ready
        : TerminalConnectionStep.connecting,
  );

  void setIntroStep(int? step, {List<VirtKeyIntroStep>? steps}) {
    state = state.copyWith(
      introStep: step,
      introSteps: step == null ? null : (steps ?? _sshUiUnset),
    );
  }

  void setConnectionStep(
    TerminalConnectionStep step, {
    String? detail,
    bool moshFallback = false,
  }) {
    state = state.copyWith(
      connectionStep: step,
      connectionFailureDetail: detail,
      moshFallbackAvailable: moshFallback,
    );
  }

  void setMoshFallback(bool value) {
    if (state.moshFallbackAvailable == value) return;
    state = state.copyWith(moshFallbackAvailable: value);
  }

  void setBgFile(String path, File file, {Size? imageSize}) {
    state = state.copyWith(
      bgFilePath: path,
      bgFile: file,
      bgImageSize: imageSize,
    );
  }

  void bumpTmux() =>
      state = state.copyWith(tmuxRevision: state.tmuxRevision + 1);

  void bumpVirtKeys() =>
      state = state.copyWith(virtKeysRevision: state.virtKeysRevision + 1);
}

final _sshPageUiProvider = NotifierProvider.autoDispose
    .family<_SshPageUiNotifier, _SshPageUiState, _SshPageUiKey>(
      _SshPageUiNotifier.new,
    );

class SSHPageState extends ConsumerState<SSHPage>
    with
        AutomaticKeepAliveClientMixin,
        AfterLayoutMixin,
        WidgetsBindingObserver {
  late final _SshPageUiKey _uiKey = (key: Object(), adopted: _adopted);

  _SshPageUiState get _ui => ref.read(_sshPageUiProvider(_uiKey));

  _SshPageUiNotifier get _uiNotifier =>
      ref.read(_sshPageUiProvider(_uiKey).notifier);

  /// The terminal and the shell behind it. Handed in when this page is
  /// continuing a session that started elsewhere, and made here otherwise.
  late final TerminalSession _sess =
      widget.args.session ??
      (TerminalSession(source: widget.args.source)
        ..reenter = widget.args.reenter ? widget.args.initCmd : null
        ..answersSudo = widget.args.initCmdSudo);

  late final TmuxPageController _tmuxPageController = TmuxPageController(
    session: _sess,
    isMounted: () => mounted,
    onRedraw: redrawTmuxWindowBar,
    bindForeground: _bindForegroundSession,
    onForegroundUnbound: _notifyHostLifecycle,
    focusTerminal: () => _focusTerminal(keyboard: false),
    onFallbackShellFailed: () {
      _setConnectionStep(TerminalConnectionStep.shellFailed);
      _reportSessionStatus(TermSessionStatus.disconnected);
    },
    pickSession: _pickTmuxSession,
    showUnavailableToast: () => Toast.show(context.l10n.tmuxNotAvailable),
    showErrorToast: Toast.error,
  );

  late final TerminalReconnectCoordinator
  _reconnectCoordinator = TerminalReconnectCoordinator(
    session: _sess,
    isAdopted: _adopted,
    connectBackend: _connectBackend,
    connectBackendExcluding: (excluded) =>
        _connectBackend(excludeTransports: excluded, allowAdoptMonitor: false),
    reattachTmux: (name, {required isCurrent}) =>
        _tmuxPageController.reattach(sessionName: name, isCurrent: isCurrent),
    canReconnect: () => widget.args.canReconnect,
    isOpeningTerminal: () => _openingTerminal,
    isInitialConnectionReady: () =>
        mounted &&
        (_adopted || _connectionStep == TerminalConnectionStep.ready),
    isMoshFallbackAvailable: () => mounted && _moshFallbackAvailable,
    confirmUserReconnect: _confirmUserReconnect,
    onEvent: _handleReconnectEvent,
  );

  /// Whether the session arrived already running, and so must not be started
  /// a second time. Fixed at creation: a rebuild handing in the session this
  /// page made is not an adoption.
  late final bool _adopted = widget.args.session != null;

  /// The terminal and the shell behind it, for whoever is showing them.
  ///
  /// The floating window is the only caller: it draws this session while this
  /// page stands its own view down — see [terminalShellProvider].
  TerminalSession get session => _sess;

  late _SessionOwnership _ownership = widget.args.onLeave != null
      ? _SessionOwnership.leaveToHost
      : (widget.args.notFromTab && !_adopted)
      ? _SessionOwnership.owned
      : _SessionOwnership.shared;

  /// Whether this page's foreground shell has started, startup input has
  /// finished, and the session can be safely handed off to another host.
  bool get isReadyForHandOff =>
      mounted &&
      (_adopted || _connectionStep == TerminalConnectionStep.ready) &&
      _sessionStatus == TermSessionStatus.connected &&
      _sess.foreground != null &&
      _activeStartupInputRunId == null;

  /// Gives this page's session to another page — the workspace, a terminal
  /// moved into it — still connected and still running. Called before this
  /// page is removed, which then leaves the session alone instead of tearing
  /// down its output, which the next page goes on reading.
  TerminalSession handOff() {
    _ownership = _SessionOwnership.shared;
    return _sess;
  }

  /// A tmux pane by its window and its own name, for a heading over what it
  /// reports. Null once the pane is not in the attached session.
  String? tmuxPaneLabel(TmuxPaneId pane) => _sess.tmux.paneLabel(pane);

  /// Held from `initState` rather than read where it is used, because
  /// [dispose] is one of the places that uses it and `ref` is not usable by
  /// then.
  late final TerminalShell _terminalShell;

  Terminal get _terminal => _sess.terminal;

  late final TerminalController _terminalController = TerminalController();
  final _terminalScroll = ScrollController();
  final List<List<VirtualKey>> _virtKeysList = [];

  /// The keys this session cannot use — see [VirtualKeySupport.worksOn]. Drawn
  /// disabled in their place rather than left out: a key left out moved every
  /// one after it, and the last row came up a key short of the others.
  final Set<VirtualKey> _virtKeysUnavailable = {};
  late final _termKey =
      widget.args.terminalKey ?? GlobalKey<TerminalViewState>();

  late MediaQueryData _media;
  late TerminalStyle _terminalStyle;
  double _virtKeysHeight = 0;

  /// How many rows of keys to show at once, 0 for all of them. The rest go on
  /// pages of their own — see [_virtKeyPages].
  int _virtKeyRows = 0;

  /// Which of those pages is showing, for the dots under them.
  ///
  /// A notifier rather than state: the page changes on every swipe, and the
  /// terminal above has no reason to rebuild when it does.
  final _virtKeyPage = ValueNotifier(0);

  /// Which step of the virtual keys walkthrough is showing, or null when it is
  /// not running — which is every time but the first.
  int? get _introStep => _ui.introStep;

  /// Built once when the walkthrough starts rather than on every frame, so the
  /// step being shown cannot change out from under the dots counting it.
  List<VirtKeyIntroStep>? get _introSteps => _ui.introSteps;

  /// Held only while waiting for this page to become the visible tab, so it
  /// can be taken off again if the tab is closed first.
  VoidCallback? _introVisibilityListener;

  /// Moves the walkthrough, or ends it with a null [step].
  void setIntroStep(int? step, {List<VirtKeyIntroStep>? steps}) {
    if (!mounted) return;
    _uiNotifier.setIntroStep(step, steps: steps);
    // Starting and ending it both change how many rows are on screen — see
    // [_virtKeyPages] — and the strip is as tall as what it shows.
    _updateVirtKeysHeight();
  }

  /// Redraws after the native tmux window bar appears or disappears.
  void redrawTmuxWindowBar() {
    if (!mounted) return;
    _uiNotifier.bumpTmux();
  }

  Timer? _virtKeyLongPressTimer;

  ShellBackend? get _backend => _sess.backend;

  SSHClient? get _client => _sess.client;

  ShellSession? get _session => _sess.foreground;

  /// What stops each of the agent's own commands still running, on channels
  /// separate from the terminal's session (SSH `exec` or Monitor `/api/v1/exec`).
  final _aiCommandStops = <Completer<void>>{};

  /// Takes this terminal out of reach of its Agent session, run on dispose.
  ///
  /// A closure rather than a call in `dispose`, because unregistering needs the
  /// notifier and `ref` is not usable once the state is going away. Captured
  /// while it still is — see [_attachAgentHost].
  VoidCallback? _releaseAgentHost;

  /// What closes the reconnecting sheet, and only it: the sheet's own handle,
  /// because this page's context is not enough — the sheet outlives the page
  /// — and a pop takes whatever is on top, a sheet raised over it included.
  ///
  /// Nulled by whoever closes it — the cancel button, the reconnect finishing,
  /// or [dispose] — so the other two do nothing.
  VoidCallback? _closeReconnecting;
  VoidCallback? _visibilityListener;
  bool _isPickingSnippet = false;
  TerminalConnectionStep get _connectionStep => _ui.connectionStep;
  late TermSessionStatus _sessionStatus = _adopted
      ? (_session != null
            ? TermSessionStatus.connected
            : TermSessionStatus.disconnected)
      : TermSessionStatus.connecting;
  int _startupInputRunSeq = 0;
  int? _activeStartupInputRunId;
  String? get _connectionFailureDetail => _ui.connectionFailureDetail;
  bool get _moshFallbackAvailable => _ui.moshFallbackAvailable;
  set _moshFallbackAvailable(bool value) {
    if (!mounted) return;
    _uiNotifier.setMoshFallback(value);
  }

  bool _openingTerminal = false;
  bool _retryInitialConnectionOnResume = false;
  bool _keyboardHandlerReady = false;
  bool _keyboardHandlerAttached = false;
  bool _keyboardHandlerActive = true;

  void _attachKeyboardHandler() {
    if (!_keyboardHandlerReady ||
        !_keyboardHandlerActive ||
        _keyboardHandlerAttached) {
      return;
    }
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    _keyboardHandlerAttached = true;
  }

  void _detachKeyboardHandler() {
    if (!_keyboardHandlerAttached) return;
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _keyboardHandlerAttached = false;
  }

  void _setConnectionStep(
    TerminalConnectionStep step, {
    String? detail,
    bool moshFallback = false,
  }) {
    if (!mounted) return;
    final current = _ui;
    if (current.connectionStep == step &&
        current.connectionFailureDetail == detail &&
        current.moshFallbackAvailable == moshFallback) {
      return;
    }
    _uiNotifier.setConnectionStep(
      step,
      detail: detail,
      moshFallback: moshFallback,
    );
    _notifyHostLifecycle();
  }

  void _reportSessionStatus(TermSessionStatus status) {
    _sessionStatus = status;
    TermSessionManager.updateStatus(_sessionId, status);
    _notifyHostLifecycle();
  }

  ValueNotifier<TerminalSession?>? _headerSession;
  ValueNotifier<TermSessionLifecycle>? _headerLifecycle;

  ValueNotifier<TerminalSession?> _ensureHeaderSession() =>
      _headerSession ??= ValueNotifier(_sess);

  ValueNotifier<TermSessionLifecycle> _ensureHeaderLifecycle() =>
      _headerLifecycle ??= ValueNotifier((
        status: _sessionStatus,
        handOffReady: isReadyForHandOff,
      ));

  void _notifyHostLifecycle() {
    final next = (status: _sessionStatus, handOffReady: isReadyForHandOff);
    _headerLifecycle?.value = next;
    widget.args.onLifecycleChanged?.call(next);
  }

  String _protocolLabel() => resolveTerminalProtocolLabel(
    session: _sess,
    source: widget.args.source,
    spi: widget.args.spi,
  );

  late final String _sessionId = ShortId.generate();

  /// See [_ProgramStatus]. The listener is a field: an extension method's
  /// tear-off is a new closure each time, which `removeListener` never finds.
  final _statusAlerts = TerminalStatusAlerts();
  late final VoidCallback _programStatusListener = _onProgramStatus;
  late final void Function(ShellSession) _foregroundDoneHandler =
      _onForegroundSessionDone;
  late final int _sessionStartMs = DateTime.now().millisecondsSinceEpoch;

  Future<void> pickSnippet() => _pickSnippet();

  /// Whether this terminal can currently open the tmux session switcher.
  bool get canTmux => _tmuxPageController.canTmux && !_openingTerminal;

  /// Opens the tmux session switcher (live control mode or discovery).
  Future<void> showTmuxSwitcher() => _showTmuxSwitcher();

  /// Re-establishes the link of this terminal session.
  Future<void> reconnect() => _reconnectCoordinator.reconnectUser();

  /// The output as plain text, for a screen reader or for selecting by line.
  void openTextView() => TerminalTextPage.route.go(context, _terminal);

  /// Reads out what a key did, while a screen reader is on.
  TerminalAnnouncer? _announcer;

  void _syncAnnouncer() {
    final on = MediaQuery.accessibleNavigationOf(context);
    if (on == (_announcer != null)) return;
    final current = _announcer;
    if (current != null) {
      _sess.removeTypedListener(current.onTyped);
      current.dispose();
      _announcer = null;
      return;
    }
    final announcer = TerminalAnnouncer(_terminal, announce: _announce);
    _sess.addTypedListener(announcer.onTyped);
    _announcer = announcer;
  }

  void _announce(String message) {
    final ctx = contextSafe;
    if (ctx == null) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(ctx),
        message,
        Directionality.of(ctx),
      ),
    );
  }

  Future<void> openAgent() => _showAgentPanel();

  @override
  void deactivate() {
    _keyboardHandlerActive = false;
    _detachKeyboardHandler();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _keyboardHandlerActive = true;
    _attachKeyboardHandler();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unwatchProgramStatus();
    // The floating window is a view onto this page's session, and draws it
    // through this page. So it goes with the page.
    //
    // Scheduled rather than called: `dispose` runs inside the frame that is
    // unmounting this page, and Riverpod refuses a write from there — it
    // throws, which is a page that cannot be closed at all. By the end of this
    // frame the tree is settled and the write is ordinary; the window has
    // already been drawn once this frame and goes on the next.
    final shell = _terminalShell;
    final session = _sess;
    WidgetsBinding.instance.addPostFrameCallback((_) => shell.hideIf(session));
    _releaseAgentHost?.call();
    if (_announcer case final announcer?) {
      _sess.removeTypedListener(announcer.onTyped);
      announcer.dispose();
    }
    _virtKeyLongPressTimer?.cancel();
    final introListener = _introVisibilityListener;
    if (introListener != null) {
      widget.args.visibleListenable?.removeListener(introListener);
    }
    _stopAiCommands();
    _tmuxPageController.detachFromPage();
    _terminalController.dispose();
    _terminalScroll.dispose();
    _virtKeyPage.dispose();
    _headerSession?.dispose();
    _headerLifecycle?.dispose();
    _reconnectCoordinator.dispose();
    _dismissReconnectingDialog(deferred: true);
    if (session.onSwitched == _followBottom) session.onSwitched = null;
    switch (_ownership) {
      case _SessionOwnership.shared:
        _detachSessionCallbacks(session);
      case _SessionOwnership.leaveToHost:
        _detachSessionCallbacks(session);
        final onLeave = widget.args.onLeave!;
        WidgetsBinding.instance.addPostFrameCallback((_) => onLeave(session));
      case _SessionOwnership.owned:
        _sess.close();
    }
    _removeVisibilityListener();
    Stores.setting.virtualKeyRows.listenable().removeListener(
      _handleVirtKeySettingsChanged,
    );
    Stores.setting.sshVirtKeys.listenable().removeListener(
      _handleVirtKeySettingsChanged,
    );
    Stores.setting.sshVirtKeysDisabled.listenable().removeListener(
      _handleVirtKeySettingsChanged,
    );

    _keyboardHandlerActive = false;
    _detachKeyboardHandler();

    WakeLock.instance.terminalClosed();

    // Remove session entry
    TermSessionManager.remove(_sessionId);

    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchProgramStatus();
    // After the frame: the host is likely to be building something that
    // shows what the session reports.
    if (widget.args.onSession case final onSession?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => onSession(_sess));
    }
    if (widget.args.onLifecycleChanged != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyHostLifecycle();
      });
    }
    _terminalShell = ref.read(terminalShellProvider.notifier);
    // Keep physical and virtual keyboard state in one notifier.
    _terminal.inputHandler = ref.read(virtualKeyboardProvider.notifier);
    _attachAgentHost();
    Stores.setting.virtualKeyRows.listenable().addListener(
      _handleVirtKeySettingsChanged,
    );
    Stores.setting.sshVirtKeys.listenable().addListener(
      _handleVirtKeySettingsChanged,
    );
    Stores.setting.sshVirtKeysDisabled.listenable().addListener(
      _handleVirtKeySettingsChanged,
    );
    _bindVisibilityListener();
    _reconnectCoordinator.startHealthTimer();

    // Adopt whatever the provider already has, so a server that is connected
    // for status does not connect a second time just to show a terminal. This
    // device has nothing to adopt, and nothing to ask a provider about.
    // A server deleted since the tab opened has nothing either.
    final serverId = widget.args.spi?.id;
    final serverState = serverId == null
        ? null
        : ref.readPresentServer(serverId);
    _sess.adopt(
      serverState?.client,
      granted: serverState?.agentAccess,
      agentCapabilities: serverState?.agentCapabilities,
      activeTransport: serverState?.activeTransport,
      viaHop: serverState?.clientViaHop ?? false,
      activeRouteNodeId: serverState?.activeRouteNodeId,
    );
    // Computed after `_sess.adopt` so adopted backends (SSH/Mosh/Monitor) are
    // reflected on the first frame without waiting for settings changes.
    _reloadVirtKeys();
    _sess.onForegroundDone = _foregroundDoneHandler;
    _sess.onSwitched = _followBottom;
    _sess.onMoshWriteError = _onMoshWriteError;
    // Attach tmux listener and close handler eagerly (important for adopted sessions).
    _tmuxPageController;

    WakeLock.instance.terminalOpened();

    // Add session entry (for Android notifications & iOS Live Activities)
    TermSessionManager.add(
      id: _sessionId,
      title: widget.args.source.label,
      subtitle: widget.args.spi == null
          ? ''
          : SpiRouteQuery.displayAddrOf(widget.args.spi!),
      // Each shell on this device is its own session.
      serverId: switch (widget.args.spi) {
        final spi? when !SpiRouteQuery.isLocalServer(spi) => spi.id,
        _ => null,
      },
      startTimeMs: _sessionStartMs,
      disconnect: _disconnectFromNotification,
      status: TermSessionStatus.connecting,
      setAsActive: _shouldActivateSessionOnInit,
    );
    _publishProgramStatus();
    if (_shouldActivateSessionOnInit) {
      TermSessionManager.setActive(_sessionId, hasTerminal: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (!mounted) return;

    switch (state) {
      case AppLifecycleState.resumed:
        // Rebind every live Mosh session on app resume (including background
        // tabs and floating-window terminals) so roaming recovers immediately.
        _sess.moshSession?.rebind();
        if (!_isVisibleSessionPage) return;
        _programStatusSeen();
        TermSessionManager.setActive(_sessionId, hasTerminal: true);
        if (_retryInitialConnectionOnResume && !_openingTerminal) {
          unawaited(_initTerminal());
        }
        // Next frame, not this one: the tab the user came back to is decided
        // by the state this frame is built from.
        WidgetsBinding.instance.addPostFrameCallback((_) => _focusTerminal());
        unawaited(_reconnectCoordinator.checkConnectionHealth(immediate: true));
        _reconnectCoordinator.ensureHealthTimerRunning();
        break;
      case AppLifecycleState.paused:
        if (!_isVisibleSessionPage) return;
        TermSessionManager.setActive(_sessionId, hasTerminal: false);
        break;
      default:
        break;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _initStoredCfg();
    _syncAnnouncer();
    _media = context.mediaQuery;

    // Because the virtual keyboard only displayed on mobile devices
    _updateVirtKeysHeight();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ui = ref.watch(_sshPageUiProvider(_uiKey));

    // Popped out into the floating window, which is then the only view on this
    // terminal. Two `TerminalView`s on one `Terminal` both resize it as they
    // lay out, each undoing the other's size on the next frame and sending the
    // far side a `SIGWINCH` for every one — so this one stands down rather
    // than drawing a second copy nobody is looking at.
    final floating = ref.watch(
      terminalShellProvider.select((shell) => identical(shell?.session, _sess)),
    );
    if (floating) return _buildFloatedAway();

    return TerminalLookScope(
      builder: (context, look) {
        final bgFile = _bgFileFor(Stores.setting.sshBgImage.fetch(), ui);
        final hasBg = bgFile != null;

        Widget child = PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _handleEscKeyOrBackButton();
          },
          child: Scaffold(
            // One background for the whole page. Transparent over a picture,
            // and otherwise the resolved terminal background (palette or app
            // scaffold, letting an app wallpaper/gradient show through when
            // `termFollowAppBg` is on) — which both the terminal and virtual
            // keys are drawn on, since [TerminalView] is given
            // `backgroundOpacity: 0`.
            backgroundColor: hasBg ? Colors.transparent : look.background,
            appBar: widget.args.notFromTab
                ? CustomAppBar(
                    leading: BackButton(onPressed: context.pop),
                    title: TerminalHeaderTitle(
                      session: _ensureHeaderSession(),
                      lifecycle: _ensureHeaderLifecycle(),
                      serverName: widget.args.source.label,
                      protocolLabel: _protocolLabel,
                      fallbackUser: () =>
                          resolveTerminalFallbackUser(widget.args.spi),
                      fallbackShellPath: resolveTerminalFallbackShellPath(
                        widget.args.source,
                        session: _ensureHeaderSession().value,
                      ),
                      paneLabel: tmuxPaneLabel,
                    ),
                    centerTitle: false,
                    backgroundColor: Colors.transparent,
                    actions: _buildAppBarActions(),
                    bottom: TerminalHeaderProgressHairline(
                      session: _ensureHeaderSession(),
                    ),
                  )
                : null,
            body: _buildBody(look),
            bottomNavigationBar: !isDesktop && _virtKeysHeight > 0
                ? _buildBottom(look)
                : null,
          ),
        );

        // Behind the `Scaffold` and not inside the body: the virtual keys are a
        // bar under it, and a picture that stops where the terminal does leaves
        // them on a colour of their own.
        if (hasBg) {
          child = Stack(
            fit: StackFit.expand,
            children: [
              ..._buildBackground(
                bgFile,
                look.opaqueBackground,
                imageSize: ui.bgFilePath == bgFile.path ? ui.bgImageSize : null,
              ),
              child,
            ],
          );
        }

        if (isIOS) {
          child = AnnotatedRegion(
            value: look.isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: child,
          );
        }

        return child;
      },
    );
  }

  /// Back to the bottom, where the view follows what arrives.
  void _followBottom() {
    if (!_terminalScroll.hasClients) return;
    final position = _terminalScroll.position;
    _terminalScroll.jumpTo(position.maxScrollExtent);
  }

  /// What the tab shows while the terminal is in the floating window.
  ///
  /// Not left blank: this tab is still open, still named after the server, and
  /// still where the terminal goes back to. Somewhere saying so is the
  /// difference between a terminal that moved and one that broke.
  Widget _buildFloatedAway() {
    final scheme = Theme.of(context).colorScheme;
    final dockScope = widget.args.notFromTab
        ? null
        : TerminalSessionDockScope.maybeOf(context);
    return Scaffold(
      // Nothing floats a terminal opened as a route — the button is on the tab
      // strip — so this branch is not reached today. Kept because the cost of
      // being wrong about that is a page with no way off it.
      appBar: widget.args.notFromTab
          ? CustomAppBar(
              leading: BackButton(onPressed: context.pop),
              title: Text(widget.args.source.label),
              centerTitle: false,
            )
          : null,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.picture_in_picture_alt,
              size: 56,
              color: scheme.outlineVariant,
            ),
            const SizedBox(height: 13),
            Text(l10n.termInFloatWindow, style: UIs.textGrey),
            const SizedBox(height: 7),
            Btn.row(
              mainAxisSize: MainAxisSize.min,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              onTap: _terminalShell.hide,
              icon: Icon(Icons.open_in_full, size: 18, color: scheme.primary),
              text: l10n.floatReturnToTab,
              textStyle: TextStyle(color: scheme.primary),
            ),
          ],
        ),
      ),
      bottomNavigationBar: dockScope?.dockBuilder == null
          ? null
          : _buildScopedDock(dockScope!, safeBottom: true),
    );
  }

  /// The picture the page is drawn on, bottom layer first.
  ///
  /// Only called when there is one — see [build], which is also where it is
  /// put in the tree.
  List<Widget> _buildBackground(File file, Color tint, {Size? imageSize}) {
    const maxDim = 4096;
    final opacity = Stores.setting.sshBgOpacity.fetch();
    final blur = Stores.setting.sshBlurRadius.fetch();
    final size = MediaQuery.maybeSizeOf(context);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final int cacheW;
    final int cacheH;
    if (size != null && !size.isEmpty) {
      final viewW = (((size.width * dpr) / 256).ceil() * 256)
          .clamp(512, maxDim)
          .toDouble();
      final viewH = (((size.height * dpr) / 256).ceil() * 256)
          .clamp(512, maxDim)
          .toDouble();
      if (imageSize != null && !imageSize.isEmpty) {
        // Account for BoxFit.cover scale against the source aspect ratio so the
        // covered display area keeps native pixels while preserving the maxDim
        // decoded memory cap.
        final coverScale = math.max(
          viewW / imageSize.width,
          viewH / imageSize.height,
        );
        final maxAxisScale = math.min(
          maxDim / imageSize.width,
          maxDim / imageSize.height,
        );
        final scale = math.min(1.0, math.min(coverScale, maxAxisScale));
        cacheW = (imageSize.width * scale).ceil().clamp(1, maxDim);
        cacheH = (imageSize.height * scale).ceil().clamp(1, maxDim);
      } else {
        final fallback = math.max(viewW, viewH).round();
        cacheW = fallback;
        cacheH = fallback;
      }
    } else {
      cacheW = maxDim;
      cacheH = maxDim;
    }
    Widget image = Image(
      key: ValueKey(file.path),
      gaplessPlayback: true,
      image: ResizeImage(
        FileImage(file),
        width: cacheW,
        height: cacheH,
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox(),
    );
    if (blur > 0) {
      // Blur the static image inside its own RepaintBoundary instead of using a
      // full-screen BackdropFilter, so terminal output and cursor blinks do not
      // trigger a full-screen GPU blur pass on every frame.
      image = ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.clamp,
        ),
        child: image,
      );
    }
    return [
      Positioned.fill(
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              ColoredBox(color: tint.withValues(alpha: opacity)),
            ],
          ),
        ),
      ),
    ];
  }

  static Future<Size?> _probeBgImageSize(String path) async {
    ImmutableBuffer? buffer;
    ImageDescriptor? descriptor;
    try {
      buffer = await ImmutableBuffer.fromFilePath(path);
      descriptor = await ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      final h = descriptor.height;
      return w > 0 && h > 0 ? Size(w.toDouble(), h.toDouble()) : null;
    } catch (_) {
      return null;
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  /// The background image at [path], or null while there is none: looked up
  /// once per path (each picture gets a path of its own), off the UI isolate,
  /// the page drawn again when it is found.
  File? _bgFileFor(String path, _SshPageUiState ui) {
    if (path != _bgPath) {
      _bgPath = path;
      if (path.isNotEmpty) {
        final file = File(path);
        unawaited(() async {
          if (!await file.exists()) return;
          final imageSize = await _probeBgImageSize(path);
          if (mounted && _bgPath == path) {
            _uiNotifier.setBgFile(path, file, imageSize: imageSize);
          }
        }());
      }
    }
    return ui.bgFilePath == path ? ui.bgFile : null;
  }

  DateTime? _lastMoshWriteErrToastAt;

  void _onMoshWriteError(MoshException error) {
    if (!mounted) return;
    final now = DateTime.now();
    if (_lastMoshWriteErrToastAt != null &&
        now.difference(_lastMoshWriteErrToastAt!) <
            const Duration(seconds: 2)) {
      return;
    }
    _lastMoshWriteErrToastAt = now;
    Toast.error(l10n.mosh, body: error.message);
  }

  String? _bgPath;

  Widget _buildBody(TerminalLookData look) {
    final letterCache = Stores.setting.letterCache.fetch();
    final terminal = SizedBox(
      height: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _horizonPadding,
          vertical: _verticalPadding,
        ),
        child: TerminalView(
          _terminal,
          key: _termKey,
          controller: _terminalController,
          scrollController: _terminalScroll,
          keyboardType: TextInputType.text,
          // The convention every terminal on every platform keeps: copy what
          // is selected, and paste when nothing is. `_onClipboardAction` is
          // the whole of it, and this is now its only caller — the toolbar
          // button it was first written for is gone.
          onSecondaryTapUp: (_, _) => _onClipboardAction(),
          enableSuggestions: letterCache,
          textStyle: _terminalStyle,
          backgroundOpacity: 0,
          theme: look.theme,
          deleteDetection: isMobile,
          autofocus: false,
          keyboardAppearance: look.brightness,
          showToolbar: true,
          viewOffset: Offset(
            2 * _horizonPadding,
            CustomAppBar.sysStatusBarHeight,
          ),
          hideScrollBar: false,
          focusNode: widget.args.focusNode,
          // The app's own chords, ahead of the shell: one whose command has
          // somewhere to run above this page — the workspace's, inside a
          // workspace — is the app's, and the rest still reach the shell.
          shortcuts: {
            ...defaultTerminalShortcuts,
            ...ref.watch(keybindingsProvider).shortcutsFor(const [
              KbScope.global,
              KbScope.workspace,
            ]),
          },
          toolbarBuilder: _buildTerminalToolbar,
          onCopied: _onTerminalCopied,
          onCopyFailed: (e, s) => context.showErrSheet(e, s, libL10n.copy),
          onSelectAll: _onTerminalSelectAll,
          predictionOverlay: _sess.predictionOverlay,
        ),
      ),
    );

    final terminalWithProgress = Stack(
      children: [
        terminal,
        Positioned(
          top: 8,
          left: 12,
          right: 12,
          child: MoshStatusBanner(
            linkStatus: _sess.moshLinkStatus,
            onRebind: () => _sess.moshSession?.rebind(),
          ),
        ),
        if (!_adopted)
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _connectionStep == TerminalConnectionStep.ready
                  ? const SizedBox.shrink()
                  : Center(
                      child: TerminalConnectionProgress(
                        step: _connectionStep,
                        failureDetail: _connectionFailureDetail,
                        onRetry: () => unawaited(_initTerminal()),
                        secondaryActionLabel: _moshFallbackAvailable
                            ? l10n.moshUseSsh
                            : null,
                        onSecondaryAction: _moshFallbackAvailable
                            ? _fallbackToSshFromMosh
                            : null,
                      ),
                    ),
            ),
          ),
      ],
    );

    Widget terminalContent = terminalWithProgress;
    final step = _introStep;
    final steps = _introSteps;
    if (step != null && steps != null && step < steps.length) {
      // Over the terminal and no further: the keys the walkthrough is pointing
      // at are the `Scaffold`'s bottom bar, outside this body, and so stay lit
      // while everything it says is below the tmux window bar.
      terminalContent = Stack(
        children: [
          terminalWithProgress,
          Positioned.fill(
            child: GuideView(
              steps: [for (final step in steps) step.guide],
              step: step,
              onStep: setIntroStep,
              onDone: _endVirtKeyIntro,
            ),
          ),
        ],
      );
    }

    final dockScope = widget.args.notFromTab
        ? null
        : TerminalSessionDockScope.maybeOf(context);
    final hasDock = dockScope?.dockBuilder != null;
    final hasVirtKeys = !isDesktop && _virtKeysHeight > 0;

    return Column(
      children: [
        TmuxWindowBar(
          client: _tmuxPageController.client,
          status: _sess.status,
          onSelectWindow: (window) =>
              unawaited(_tmuxPageController.selectWindow(window.id)),
          onSelectPane: (pane) =>
              unawaited(_tmuxPageController.selectPane(pane.id)),
          onNewWindow: _tmuxPageController.createWindow,
          onCloseWindow: (window) =>
              unawaited(_tmuxPageController.closeWindow(window.id)),
          onClosePane: (pane) =>
              unawaited(_tmuxPageController.closePane(pane.id)),
          onToggleZoom: _tmuxPageController.toggleZoom,
        ),
        Expanded(child: terminalContent),
        // Under the terminal and above the session dock / virtual keys. When a
        // dock is present it owns the bottom safe area (and only folds away for
        // the software keyboard, where no home-indicator inset belongs).
        if (widget.args.spi case final spi?)
          TerminalMetricsBar(
            serverId: spi.id,
            bottomInset: (!hasVirtKeys && !hasDock)
                ? _media.padding.bottom
                : 0,
          ),
        if (hasDock)
          _buildScopedDock(
            dockScope!,
            safeBottom: !hasVirtKeys,
            dimmed: _introStep != null,
          ),
      ],
    );
  }

  Widget _buildScopedDock(
    TerminalSessionDockScope dockScope, {
    required bool safeBottom,
    bool dimmed = false,
  }) {
    final dockBuilder = dockScope.dockBuilder!;
    final visible = dockScope.visible;
    final visibleListenable = widget.args.visibleListenable;
    final dock = visibleListenable == null
        ? dockBuilder(context, safeBottom: safeBottom, active: true)
        : ValueListenableBuilder<bool>(
            valueListenable: visibleListenable,
            builder: (context, active, _) => dockBuilder(
              context,
              safeBottom: safeBottom,
              active: active,
            ),
          );
    return Reveal(
      open: visible,
      duration: Durations.short4,
      children: [
        IgnorePointer(
          ignoring: dimmed || !visible,
          child: Opacity(opacity: dimmed ? 0.35 : 1.0, child: dock),
        ),
      ],
    );
  }

  Widget _buildBottom(TerminalLookData look) {
    if (_virtKeysHeight == 0) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: AnimatedPadding(
        padding: _media.viewInsets,
        duration: const Duration(milliseconds: 23),
        curve: Curves.fastOutSlowIn,
        // No colour of its own: the keys are part of the page and sit on
        // whatever it is drawn on. Painting the terminal theme's background
        // here put a strip of another colour under the terminal, which is not
        // drawn on that colour at all.
        //
        // Lit but not live while the walkthrough runs: it is describing these,
        // and a tap meant as "let me look at that one" would arm a modifier or
        // open SFTP over the top of it.
        child: IgnorePointer(
          ignoring: _introStep != null,
          child: SizedBox(
            height: _virtKeysHeight,
            child: _buildVirtualKey(
              context,
              ref.read(virtualKeyboardProvider.notifier),
              isDark: look.isDark,
            ),
          ),
        ),
      ),
    );
  }

  /// The terminal this page shows, for a host that watches what it draws.
  Terminal get terminal => _terminal;

  /// Sends [SshPageArgs.detachInput], for a host showing this page without
  /// its bar — where the button for it is.
  void detach() {
    if (widget.args.detachInput case final detach?) _session?.write(detach);
  }

  List<Widget> _buildAppBarActions() {
    final reader = MediaQuery.accessibleNavigationOf(context);
    final actions = <Widget>[
      // Keep reconnect one tap away on standalone server/console routes while
      // folding secondary actions into the overflow menu so narrow headers
      // keep enough room for the two-line title and OSC 7501 status row.
      if (widget.args.canReconnect)
        Btn.icon(
          onTap: reconnect,
          text: l10n.reconnect,
          icon: const Icon(Icons.refresh),
        ),
      // The agent's tools all name a server, so on this device the button
      // would look tappable and do nothing.
      if (widget.args.spi != null)
        Btn.icon(
          onTap: openAgent,
          text: l10n.askAi,
          icon: const Icon(Icons.auto_awesome),
        ),
      if (reader)
        Btn.icon(
          onTap: openTextView,
          text: l10n.termTextView,
          icon: const Icon(Icons.article_outlined),
        ),
      ContextMenuButton(
        tooltip: libL10n.more,
        actions: () => _buildStandaloneOverflowMenu(includeTextView: !reader),
      ),
      const SizedBox(width: 4),
    ];
    return actions;
  }

  List<ContextMenuAction> _buildStandaloneOverflowMenu({
    required bool includeTextView,
  }) {
    final signals = resolveTerminalTitleSignals(
      _sess,
      fallbackUser: resolveTerminalFallbackUser(widget.args.spi),
      fallbackShellPath: resolveTerminalFallbackShellPath(
        widget.args.source,
        session: _sess,
      ),
    );
    final spi = widget.args.spi;
    final server = spi == null ? null : ref.readPresentServer(spi.id);
    final shellUsesAgent =
        _sess.backend is MonitorShellBackend ||
        (spi != null &&
            _sess.backend == null &&
            serverShellUsesAgent(
              spi,
              server?.agentAccess,
              activeTransport: server?.activeTransport,
            ));
    final canSudo = VirtualKey.sudo.worksOn(
      widget.args.source,
      shellUsesAgent: shellUsesAgent,
      connectedSshUser: _sess.connectedSshUser,
    );
    return [
      if (widget.args.detachInput != null)
        ContextMenuAction(
          icon: Icons.link_off,
          text: l10n.disconnect,
          onTap: detach,
        ),
      if (canTmux)
        ContextMenuAction(
          icon: Icons.window,
          text: 'tmux',
          onTap: showTmuxSwitcher,
        ),
      ContextMenuAction(
        icon: Icons.code,
        text: libL10n.snippet,
        onTap: _pickSnippet,
      ),
      if (includeTextView)
        ContextMenuAction(
          icon: Icons.article_outlined,
          text: l10n.termTextView,
          onTap: openTextView,
        ),
      ContextMenuAction(
        icon: Icons.title,
        text: l10n.termTitleFormat,
        onTap: () => showTerminalTitleFormatSheet(
          context,
          sampleServer: widget.args.source.label,
          sampleProto: _protocolLabel(),
          sampleDir: signals.workingDir,
          sampleUser: signals.userName,
          sampleBin: signals.binaryName,
          sampleOscTitle: signals.oscTitle,
        ),
      ),
      if (canSudo)
        ContextMenuAction(
          icon: Icons.password,
          text: l10n.trySudo,
          onTap: _insertSudoPassword,
        ),
    ];
  }

  Future<void> _pickSnippet() async {
    if (_isPickingSnippet) return;
    _isPickingSnippet = true;

    try {
      final spi = widget.args.spi;
      // On this device, only the ones that do not name a server. A script
      // saying `${host}` has no answer here, and substituting an empty string
      // would quietly run a different command rather than refuse.
      final snippets = ref
          .read(snippetProvider.select((p) => p.snippets))
          .where((e) => spi != null || !e.needsServer)
          .toList();
      if (snippets.isEmpty) {
        if (!mounted) return;
        Toast.show(libL10n.empty);
        return;
      }

      // By tag, which is what the virtual key used to offer and this did not.
      // There is one picker now: the key called a copy of this that bailed
      // without a word whenever there was no server, so the snippet key did
      // nothing at all on a shell on this device.
      final usedTags = ref.read(snippetProvider.select((p) => p.tags));
      final tagRegistry = ref.read(tagRegistryProvider(TagScope.snippet));
      final tags = <String>{
        for (final t in tagRegistry.enabledNames)
          if (usedTags.contains(t)) t,
        for (final t in usedTags)
          if (tagRegistry.isEnabled(t)) t,
      };
      final picked = await context.showPickWithTagSheet<Snippet>(
        title: libL10n.snippet,
        tags: tags.vn,
        itemsBuilder: (tag) {
          if (tag == TagSwitcher.kDefaultTag) return snippets;
          return snippets.where((e) => e.tags?.contains(tag) ?? false).toList();
        },
        display: (snippet) => snippet.name,
      );
      final selected = picked?.firstOrNull;
      if (selected == null) return;

      // A snippet can wait (`${sleep N}`) through a reconnect or a switch to
      // tmux, and what is left must not be typed into the shell that replaced
      // it — the same rule the startup snippet path runs under (_runStartupInput).
      final shell = _session;
      bool alive() => mounted && identical(_session, shell);

      try {
        await selected.runInTerm(_terminal, spi, alive: alive);
      } catch (e, s) {
        if (!mounted) return;
        context.showErrSheet(e, s, '${libL10n.snippet}: ${selected.name}');
        return;
      }
      if (!mounted) return;
      _focusTerminal();
    } finally {
      _isPickingSnippet = false;
    }
  }

  Widget _buildVirtualKey(
    BuildContext context,
    VirtualKeyboard virtKeyNotifier, {
    required bool isDark,
  }) {
    final count = _virtKeysList.firstOrNull?.length ?? 0;
    if (count == 0) return UIs.placeholder;
    final pages = _virtKeyPages;

    return LayoutBuilder(
      builder: (_, cons) {
        final virtKeyWidth = cons.maxWidth / count;

        Widget pageOf(List<List<VirtualKey>> rows) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in rows)
              Row(
                children: [
                  for (final key in row)
                    _buildVirtKeyItem(
                      key,
                      virtKeyWidth,
                      virtKeyNotifier,
                      isDark: isDark,
                    ),
                ],
              ),
          ],
        );

        if (pages.length == 1) return pageOf(pages.first);

        return Column(
          children: [
            Expanded(
              child: PageView(
                // Keyed by how many pages there are, so a page count that
                // shrinks — a key turned off in the settings — starts a fresh
                // view rather than leaving the old one scrolled past its end.
                key: ValueKey(pages.length),
                onPageChanged: (page) => _virtKeyPage.value = page,
                children: [for (final page in pages) pageOf(page)],
              ),
            ),
            _buildVirtKeyDots(context, pages.length),
          ],
        );
      },
    );
  }

  Widget _buildVirtKeyItem(
    VirtualKey item,
    double virtKeyWidth,
    VirtualKeyboard virtKeyNotifier, {
    required bool isDark,
  }) {
    final isModifier =
        item.key == TerminalKey.control ||
        item.key == TerminalKey.alt ||
        item.key == TerminalKey.shift;

    if (isModifier) {
      return Consumer(
        builder: (_, innerRef, _) {
          final selected = innerRef.watch(
            virtualKeyboardProvider.select(
              (s) => switch (item.key) {
                TerminalKey.control => s.ctrl,
                TerminalKey.alt => s.alt,
                TerminalKey.shift => s.shift,
                _ => false,
              },
            ),
          );
          return _buildVirtKeyTile(
            item,
            virtKeyWidth,
            virtKeyNotifier,
            selected: selected,
            isDark: isDark,
          );
        },
      );
    }

    return _buildVirtKeyTile(
      item,
      virtKeyWidth,
      virtKeyNotifier,
      selected: false,
      isDark: isDark,
    );
  }

  Widget _buildVirtKeyTile(
    VirtualKey item,
    double virtKeyWidth,
    VirtualKeyboard virtKeyNotifier, {
    required bool selected,
    required bool isDark,
  }) {
    // While the walkthrough is on a step, only the keys it is about stay lit.
    // The row itself is never dimmed — it is the thing being pointed at.
    final group = _introGroup;
    final available = !_virtKeysUnavailable.contains(item);
    final baseColor = selected
        ? UIs.primaryColor
        : (isDark ? Colors.white : Colors.black);
    final fgColor = group == null && !available
        ? baseColor.withValues(alpha: 0.38)
        : baseColor;

    final child = item.icon != null
        ? Icon(
            item.icon,
            size: 17,
            color: group == null && !available
                ? (isDark ? Colors.white : Colors.black).withValues(alpha: 0.38)
                : (isDark ? Colors.white : Colors.black),
          )
        : Text(item.text, style: TextStyle(color: fgColor, fontSize: 15));

    Widget content = SizedBox(
      width: virtKeyWidth,
      height: _kVirtKeyRowHeight,
      child: Center(child: ExcludeSemantics(child: child)),
    );
    if (group != null) {
      final lit = item.group == group;
      content = AnimatedOpacity(
        opacity: !lit
            ? 0.25
            : available
            ? 1
            : 0.38,
        duration: Durations.medium1,
        curve: Curves.easeOut,
        child: content,
      );
    }

    return VirtualKeySemantics(
      item: item,
      armed: selected,
      enabled: available,
      child: InkWell(
        onTap: available ? () => _doVirtualKey(item, virtKeyNotifier) : null,
        // Held rather than tapped, and only where there is something to say —
        // null otherwise, so a key with no help does not answer a hold with a
        // splash and nothing else. The arrows are out either way: a hold there
        // repeats the key, and their label is already the whole answer.
        onLongPress: !available || item.canLongPress || item.help == null
            ? null
            : () => _showVirtKeyHelp(item),
        onTapDown: (details) {
          if (available && item.canLongPress) {
            _virtKeyLongPressTimer?.cancel();
            _virtKeyLongPressTimer = Timer.periodic(
              const Duration(milliseconds: 137),
              (_) => _doVirtualKey(item, virtKeyNotifier),
            );
          }
        },
        onTapCancel: () => _virtKeyLongPressTimer?.cancel(),
        onTapUp: (_) => _virtKeyLongPressTimer?.cancel(),
        child: content,
      ),
    );
  }

  /// How far through the pages of keys, when there is more than one.
  ///
  /// A row of keys says nothing about there being another row behind it, and
  /// the strip is too short to spend on anything wordier than this.
  Widget _buildVirtKeyDots(BuildContext context, int count) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: _kVirtKeyDotsHeight,
      child: ValueListenableBuilder(
        valueListenable: _virtKeyPage,
        builder: (_, current, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: Durations.short3,
                curve: Curves.easeOut,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: i == current ? 13 : 5,
                height: 3,
                decoration: BoxDecoration(
                  color: i == current ? scheme.primary : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _onTerminalCopied() => _terminalController.clearSelection();

  void _onTerminalSelectAll() {
    if (!mounted) return;
    _termKey.currentState?.renderTerminal.selectAll();
  }

  Future<void> _onTerminalPaste() =>
      pasteClipboard(_terminal, _terminalController);

  Future<void> _onClipboardAction() async {
    if (_terminalController.selection != null) {
      final selectedText = _termKey.currentState?.renderTerminal.selectedText;
      if (selectedText != null && selectedText.isNotEmpty) {
        _termKey.currentState?.copySelection();
        return;
      }
      return;
    }
    await _onTerminalPaste();
  }

  @override
  bool get wantKeepAlive => true;

  bool get _shouldActivateSessionOnInit {
    if (widget.args.notFromTab) return true;
    return widget.args.visibleListenable?.value ?? false;
  }

  /// Whether this is the terminal the user is looking at right now.
  ///
  /// Two questions for a session in a tab, not one. `visibleListenable`
  /// answers which of the terminal tabs is selected, and says nothing about
  /// whether the terminal page is the one the home page is showing — so a
  /// shell left open in it went on answering yes from the servers tab, and
  /// coming back from the background raised the keyboard over whatever the
  /// user was actually reading.
  bool get _isVisibleSessionPage {
    if (widget.args.notFromTab) {
      final route = ModalRoute.of(context);
      return route?.isCurrent ?? true;
    }
    if (widget.args.visibleListenable?.value != true) return false;
    return ref.read(currentHomeTabProvider) == widget.args.homeTab;
  }

  /// Puts the cursor back in this terminal, and on a phone raises the keyboard
  /// with it — the terminal's input connection is opened by the focus, so a
  /// bare `requestFocus` shows it just as surely as asking for it does.
  ///
  /// Which is why nothing focuses the terminal directly. A reconnect, a tmux
  /// switch and a snippet all end by restoring focus, and every one of them
  /// can finish while the user is on another tab or in another shell; the
  /// keyboard then came up over whatever they were reading.
  void _focusTerminal({bool keyboard = true}) {
    if (!mounted || !_isVisibleSessionPage) return;
    widget.args.focusNode?.requestFocus();
    if (keyboard) _termKey.currentState?.requestKeyboard();
  }

  void _bindVisibilityListener() {
    final visibleListenable = widget.args.visibleListenable;
    if (widget.args.notFromTab ||
        visibleListenable == null ||
        _visibilityListener != null) {
      return;
    }
    void listener() {
      if (!mounted) return;
      if (_isVisibleSessionPage) {
        _programStatusSeen();
        TermSessionManager.setActive(_sessionId, hasTerminal: true);
        if (_sess.moshLinkStatus.value?.isStale == true) {
          _sess.moshSession?.rebind();
        }
        if (_retryInitialConnectionOnResume && !_openingTerminal) {
          unawaited(_initTerminal());
        }
        unawaited(_reconnectCoordinator.checkConnectionHealth(immediate: true));
      } else {
        TermSessionManager.hideTerminal(_sessionId);
      }
    }

    _visibilityListener = listener;
    visibleListenable.addListener(listener);
    // The other half of the same question. Leaving the terminal page takes
    // this shell off screen exactly as selecting another tab within it does,
    // and nothing was telling the session manager so — which left the Live
    // Activity offering a terminal that was two taps away.
    //
    // A `listenManual` subscription from a `ConsumerState` is closed with the
    // widget, so it needs no counterpart in [dispose].
    ref.listenManual(currentHomeTabProvider, (_, _) => listener());
  }

  void _removeVisibilityListener() {
    final visibleListenable = widget.args.visibleListenable;
    final listener = _visibilityListener;
    if (visibleListenable != null && listener != null) {
      visibleListenable.removeListener(listener);
    }
    _visibilityListener = null;
  }

  void _handleVirtKeySettingsChanged() {
    if (!mounted) return;
    _reloadVirtKeys();
    _uiNotifier.bumpVirtKeys();
  }

  Future<void> _insertSudoPassword() async {
    final spi = widget.args.spi;
    if (spi == null) return;

    // The shell the key was pressed for, taken before anything is awaited. A
    // reconnect or a tmux switch while this waits — on the unlock, the
    // password dialog, the prompt — puts another in front, and its prompt is
    // not the one asked about.
    final shell = _session;
    if (shell == null) return;
    bool stillFor() => mounted && identical(_session, shell);

    final authed = await AppAuth.confirm();
    if (!authed) {
      if (!mounted) return;
      Toast.error(libL10n.fail);
      return;
    }
    if (!stillFor()) return;

    final String? password;
    try {
      password = await SudoPassword.resolveForTerminal(spi);
    } catch (e, s) {
      Loggers.app.warning('Reading the saved sudo password', e, s);
      if (mounted) Toast.error(libL10n.fail);
      return;
    }
    if (password == null || password.isEmpty) {
      if (!mounted) return;
      Toast.show(libL10n.empty);
      return;
    }
    if (!stillFor()) return;

    bool detected = false;
    const delays = [0, 100, 200, 400, 800, 1600];
    for (int i = 0; i < delays.length; i++) {
      final delayMs = delays[i];
      if (delayMs > 0) {
        await Future.delayed(Duration(milliseconds: delayMs));
        if (!stillFor()) return;
      }

      _sess.drainOutput();

      if (_hasPendingSudoPrompt()) {
        detected = true;
        break;
      }
    }

    if (!detected) {
      if (!mounted) return;
      Toast.show(l10n.sudoPromptNotFound);
      return;
    }

    _terminal.textInput(password);
    _terminal.keyInput(TerminalKey.enter);
    _sess.clearOutputTail();

    if (!mounted) return;
    _focusTerminal();
    Toast.success(libL10n.success);
  }

  /// Types [cmd] and answers the sudo prompt it brings up — [_answerSudo].
  /// What the shell printed before goes first: a prompt already there is not
  /// this command's.
  Future<void> _runAnsweringSudo(String cmd) {
    _sess.drainOutput();
    _sess.clearOutputTail();
    _terminal.textInput(cmd);
    _terminal.keyInput(TerminalKey.enter);
    return _answerSudo();
  }

  /// Answers the sudo prompt the command just typed brings up, with the
  /// password typed for this server this session — without asking, and only
  /// for a prompt that shows within a few seconds of the command, so nothing
  /// the program prints later is answered with it. Nothing when none was
  /// typed: the prompt stays for the user, and the sudo key still works.
  Future<void> _answerSudo() async {
    final spi = widget.args.spi;
    if (spi == null || !_sess.answersSudo) return;
    final password = SudoPassword.typed(spi.id);
    if (password == null) return;
    // Only the prompt of the shell the command was typed into: one that
    // replaced it meanwhile — a reconnect, a tmux switch — asked nothing.
    final shell = _session;
    if (shell == null) return;
    for (final ms in const [100, 200, 400, 800, 1600, 3200]) {
      await Future.delayed(Duration(milliseconds: ms));
      if (!mounted || !identical(_session, shell)) return;
      _sess.drainOutput();
      if (_hasPendingSudoPrompt()) {
        _terminal.textInput(password);
        _terminal.keyInput(TerminalKey.enter);
        _sess.clearOutputTail();
        return;
      }
    }
  }

  bool _hasPendingSudoPrompt() {
    return _hasPendingSudoPromptInTerminalBuffer() ||
        _hasPendingSudoPromptInOutputTail();
  }

  bool _hasPendingSudoPromptInTerminalBuffer() {
    final raw = _terminal.buffer.currentLine.toString().trim();
    if (raw.isEmpty) return false;
    return SudoPassword.isPromptText(raw);
  }

  bool _hasPendingSudoPromptInOutputTail() {
    final raw = _latestSshOutputLine();
    if (raw.isEmpty) return false;
    return SudoPassword.isPromptText(raw);
  }

  String _latestSshOutputLine() {
    final normalized = SudoPassword.normalizeOutput(_sess.outputTail);
    return normalized
        .split('\n')
        .reversed
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  }

  /// The rows of keys, split into what is shown at once.
  ///
  /// One page holding everything when [_virtKeyRows] is 0 or covers the lot,
  /// which is the default and what a short set of keys gets whatever the
  /// setting says. Splitting on whole rows rather than on keys is the point of
  /// the paging: a sideways scroll used to leave the row halfway between two
  /// keys, and nothing said how much further it went.
  List<List<List<VirtualKey>>> get _virtKeyPages {
    // Every row while the walkthrough runs. It is about these keys, and a step
    // naming a kind of them cannot point at one that is on a page behind this.
    final perPage = _introStep == null ? _virtKeyRows : 0;
    if (perPage <= 0 || perPage >= _virtKeysList.length) {
      return [_virtKeysList];
    }
    return [
      for (var at = 0; at < _virtKeysList.length; at += perPage)
        _virtKeysList.sublist(at, math.min(at + perPage, _virtKeysList.length)),
    ];
  }

  void _updateVirtKeysHeight() {
    if (!isMobile || _virtKeysList.isEmpty) {
      _virtKeysHeight = 0;
      return;
    }
    final pages = _virtKeyPages;
    // As tall as the tallest page, which is the first: only the last can be
    // short, and a strip that changed height as it was swiped would move the
    // terminal above it.
    _virtKeysHeight =
        _kVirtKeyRowHeight * pages.first.length +
        (pages.length > 1 ? _kVirtKeyDotsHeight : 0);
  }

  @override
  FutureOr<void> afterFirstLayout(BuildContext context) async {
    await _showHelp();
    if (!mounted) return;
    // After the dialog, and after nothing else: it points at the key row, so
    // it has to be the only thing on screen when it runs.
    _startVirtKeyIntroWhenVisible();
    await _initTerminal();
    if (!mounted) return;

    _keyboardHandlerReady = true;
    _attachKeyboardHandler();
  }
}
