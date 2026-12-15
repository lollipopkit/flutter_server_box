part of 'page.dart';

extension _Init on SSHPageState {
  /// Connects a new source of shells. The provider's grant is a fallback hint;
  /// [TerminalSession.connect] asks the agent directly before opening a PTY.
  ///
  /// The status poller's connection first, when it is on its way — see
  /// [_awaitServerClient] — and a connection of the terminal's own otherwise.
  Future<ShellBackend> _connectBackend({
    Set<ServerTransport> excludeTransports = const {},
    bool allowAdoptMonitor = true,
  }) async {
    final spi = widget.args.spi;
    final shared = excludeTransports.contains(ServerTransport.ssh)
        ? null
        : await _awaitServerClient();
    if (!mounted) throw const TerminalSessionClosed();
    // Read after awaiting the poller so any failover it completed while we
    // waited is reflected here instead of re-dialling a dead primary.
    final serverState = spi == null ? null : ref.readPresentServer(spi.id);
    final granted = serverState?.agentAccess;
    final agentCapabilities = serverState?.agentCapabilities;
    final activeTransport = serverState?.activeTransport;
    if (shared != null) {
      // Only reuse the live SSH client when monitor adoption is suppressed (e.g.
      // after a monitor backend already failed to open a PTY) so we do not
      // re-adopt the same failing monitor grant instead of probing/failing over.
      _sess.adopt(
        shared,
        granted: allowAdoptMonitor ? granted : null,
        agentCapabilities: allowAdoptMonitor ? agentCapabilities : null,
        activeTransport: allowAdoptMonitor ? activeTransport : ServerTransport.ssh,
        viaHop: serverState?.clientViaHop ?? false,
        activeRouteNodeId: serverState?.activeRouteNodeId,
      );
      if (_sess.backend case final backend?) return backend;
    }
    return _sess.connect(
      granted: granted,
      agentCapabilities: agentCapabilities,
      activeTransport: activeTransport,
      excludeTransports: excludeTransports,
      context: mounted ? context : null,
      onAgentCapabilities: spi == null
          ? null
          : (caps) {
              if (!mounted) return;
              if (ref.readPresentServer(spi.id) == null) return;
              ref
                  .read(serverProvider(spi.id).notifier)
                  .recordAgentCapabilities(spi, caps);
            },
      onTransportConnected: spi == null
          ? null
          : (transport) {
              if (!mounted) return;
              if (ref.readPresentServer(spi.id) == null) return;
              final fallback = SpiRouteQuery.fallbackTransportOf(spi);
              ref
                  .read(serverProvider(spi.id).notifier)
                  .recordActiveTransport(
                    spi,
                    transport,
                    primaryFailed:
                        transport == fallback &&
                        (excludeTransports.isNotEmpty ||
                            activeTransport != fallback),
                  );
            },
    );
  }

  /// The status poller's connection, when it has one or is making one — see
  /// [awaitServerClient]. Null for a terminal on no server, or one deleted
  /// since the tab opened.
  Future<SSHClient?> _awaitServerClient() async {
    final id = widget.args.spi?.id;
    if (id == null || ref.readPresentServer(id) == null) return null;
    return awaitServerClientOf(ref, id);
  }

  void _bindForegroundSession(ShellSession session, {int? startupInputRunId}) {
    // An initial bind can reserve a pending startup input run before publishing
    // connected/ready state so handoff readiness never flickers true; a
    // replacement shell supersedes any startup input sleeping on the old shell.
    if (startupInputRunId != null) {
      _activeStartupInputRunId = startupInputRunId;
    } else if (!identical(_sess.foreground, session)) {
      _activeStartupInputRunId = null;
    }
    _sess.bindForeground(session);
    _reportSessionStatus(TermSessionStatus.connected);
  }

  void _detachSessionCallbacks(TerminalSession session) {
    if (identical(session.onForegroundDone, _foregroundDoneHandler)) {
      session.onForegroundDone = null;
    }
    if (session.onMoshWriteError == _onMoshWriteError) {
      session.onMoshWriteError = null;
    }
  }

  void _onForegroundSessionDone(ShellSession session) {
    final transportClosed = _backend != null && _backend!.isClosed;
    final raw = session is TmuxControlShellSession
        ? session.underlyingSession
        : session;
    final reconnectMonitor =
        raw is MonitorShellSession && raw.shouldReconnectOnEnd;
    if (mounted &&
        (transportClosed || reconnectMonitor) &&
        !_reconnectCoordinator.endRequested) {
      unawaited(_reconnectCoordinator.onConnectionLossSuspected());
      return;
    }

    if (mounted && widget.args.notFromTab) {
      context.pop();
    }
    widget.args.onSessionEnd?.call();
    TermSessionManager.remove(_sessionId);
  }

  void _initStoredCfg() {
    _terminalStyle = TerminalLook.styleOf(context);
  }

  Future<void> _showHelp() async {
    if (Stores.setting.sshTermHelpShown.fetch()) return;
    if (_virtKeysHeight > 0 && !Stores.setting.virtualKeyIntroShown.fetch()) {
      Stores.setting.sshTermHelpShown.put(true);
      return;
    }

    return await context.showSheet(
      title: libL10n.doc,
      child: Text(l10n.sshTermHelp),
      actions: [
        TextButton(
          onPressed: () {
            Stores.setting.sshTermHelpShown.put(true);
            context.popSheet();
          },
          child: Text(l10n.noPromptAgain),
        ),
      ],
    );
  }

  Future<void> _initTerminal() async {
    if (_openingTerminal) return;
    _reconnectCoordinator.clearEndRequested();
    if (_adopted) {
      _reportSessionStatus(
        _session != null
            ? TermSessionStatus.connected
            : TermSessionStatus.disconnected,
      );
      _focusTerminal(keyboard: false);
      return;
    }

    _openingTerminal = true;
    _retryInitialConnectionOnResume = false;
    _setConnectionStep(TerminalConnectionStep.connecting);
    _reportSessionStatus(TermSessionStatus.connecting);
    try {
      const retryDelays = [
        Duration.zero,
        Duration(milliseconds: 500),
        Duration(seconds: 2),
        Duration(seconds: 5),
      ];
      var usedAdoptedBackend = _backend != null;
      var allowAdoptMonitor = true;
      final failedTransports = <ServerTransport>{};
      var attempt = 0;
      var skipNextDelay = false;
      while (attempt < retryDelays.length) {
        final delay = retryDelays[attempt];
        if (skipNextDelay) {
          skipNextDelay = false;
        } else if (delay != Duration.zero) {
          await Future.delayed(delay);
          if (!mounted) return;
          _setConnectionStep(TerminalConnectionStep.connecting);
        }

        try {
          if (_backend?.isClosed == true) {
            _sess.dropBackend(alive: false);
            usedAdoptedBackend = false;
          }
          if (_backend == null) {
            usedAdoptedBackend = false;
            await _connectBackend(
              excludeTransports: failedTransports,
              allowAdoptMonitor: allowAdoptMonitor,
            );
          }
          if (!mounted) {
            _sess.close();
            return;
          }
          // Runtime failover can change whether this terminal is backed by
          // SSH or the agent PTY; refresh virtual-key availability to match.
          _handleVirtKeySettingsChanged();

          _setConnectionStep(TerminalConnectionStep.openingShell);
          final session = await _tmuxPageController.openForegroundSession(
            hasInitCommand:
                widget.args.initCmd != null || widget.args.initSnippet != null,
            skipAutoTmux: widget.args.skipAutoTmux,
          );
          if (!mounted) {
            session?.close();
            _sess.close();
            return;
          }
          if (session == null) {
            final alive = await _reconnectCoordinator.answers(_backend);
            if (!mounted) return;
            _sess.dropBackend(alive: alive);
            _setConnectionStep(TerminalConnectionStep.shellFailed);
            _reportSessionStatus(TermSessionStatus.disconnected);
            return;
          }

          final startupRunId = _hasPendingStartupInput()
              ? ++_startupInputRunSeq
              : null;
          _bindForegroundSession(session, startupInputRunId: startupRunId);
          _setConnectionStep(TerminalConnectionStep.ready);
          if (startupRunId != null) {
            unawaited(_runStartupInput(runId: startupRunId));
          }
          break;
        } catch (error, stackTrace) {
          Loggers.app.warning('Failed to open terminal', error, stackTrace);
          final failedTransport = _sess.backendTransport;
          final alive = await _reconnectCoordinator.answers(_backend);
          if (!mounted) return;
          _sess.dropBackend(alive: alive);
          final spi = widget.args.spi;
          // If the selected transport failed (including a Monitor PTY request
          // failing after capabilities passed, or a stale adopted backend),
          // exclude it and immediately try the remaining enabled transport.
          if (spi != null &&
              SpiRouteQuery.fallbackTransportOf(spi) != null &&
              !isTransportFailoverBlocked(error)) {
            if (failedTransport != null &&
                failedTransports.add(failedTransport)) {
              final remaining = SpiRouteQuery.orderedTransportsOf(
                spi,
                allowed: const {
                  ServerTransport.ssh,
                  ServerTransport.monitorHttp,
                }.difference(failedTransports),
              );
              if (remaining.isNotEmpty) {
                usedAdoptedBackend = false;
                allowAdoptMonitor = false;
                skipNextDelay = true;
                continue;
              }
            } else if (usedAdoptedBackend) {
              usedAdoptedBackend = false;
              allowAdoptMonitor = false;
              skipNextDelay = true;
              continue;
            }
          }
          usedAdoptedBackend = false;
          failedTransports.clear();
          allowAdoptMonitor = true;
          final retryable = isRetryableTerminalConnectionError(error);
          if (attempt + 1 < retryDelays.length && retryable) {
            attempt++;
            continue;
          }
          _retryInitialConnectionOnResume = retryable;
          _setConnectionStep(
            _connectionStep == TerminalConnectionStep.openingShell
                ? TerminalConnectionStep.shellFailed
                : TerminalConnectionStep.connectionFailed,
            detail: switch (error) {
              TerminalRemoteAccessUnavailable() => l10n.monitorNoRemoteAccess,
              TerminalConsoleErr(:final message) => message,
              LocalServerErr() => error.solution,
              MoshException() => _moshFailureDetail(error),
              _ => null,
            },
            moshFallback: error is MoshException,
          );
          _reportSessionStatus(TermSessionStatus.disconnected);
          return;
        }
      }
    } finally {
      _openingTerminal = false;
    }

    _focusTerminal(keyboard: false);
  }

  /// Whether any auto-run snippet, `initCmd`, or `initSnippet` is configured
  /// to run on the freshly opened non-tmux shell.
  bool _hasPendingStartupInput() {
    if (_tmuxPageController.currentSessionName != null) return false;
    if (widget.args.initCmd != null) return true;
    final spi = widget.args.spi;
    final initSnippet = widget.args.initSnippet;
    if (initSnippet != null && (spi != null || !initSnippet.needsServer)) {
      return true;
    }
    if (spi != null) {
      final snippets = ref.read(snippetProvider.select((p) => p.snippets));
      for (final snippet in snippets) {
        if (snippet.autoRunOn?.contains(spi.id) == true) return true;
      }
    }
    return false;
  }

  /// Formats a [MoshException] for display, keeping any custom configured UDP
  /// port visible when a UDP handshake times out.
  String _moshFailureDetail(MoshException error) {
    return switch (error.type) {
      MoshErrType.serverNotFound => l10n.moshServerNotFound,
      MoshErrType.udpTimeout =>
        widget.args.spi?.sshUsage?.moshPort?.trim().isNotEmpty == true
            ? error.message
            : l10n.moshUdpTimeout,
      _ => error.message,
    };
  }

  /// Retries the terminal connection over plain SSH after a Mosh bootstrap or
  /// UDP handshake failure. Works for both normal and adopted terminal pages.
  void _fallbackToSshFromMosh() {
    _sess.bypassMosh = true;
    _moshFallbackAvailable = false;
    _sess.dropBackend(alive: true);
    _handleVirtKeySettingsChanged();
    if (_adopted) {
      unawaited(_reconnectCoordinator.onConnectionLossSuspected());
    } else {
      unawaited(_initTerminal());
    }
  }

  /// Auto-run snippets, then `initCmd`, then `initSnippet`, one after another.
  Future<void> _runStartupInput({required int runId}) async {
    final shell = _session;
    if (_activeStartupInputRunId != runId) {
      _activeStartupInputRunId = runId;
      _notifyHostLifecycle();
    }
    bool current() =>
        mounted &&
        _activeStartupInputRunId == runId &&
        shell != null &&
        identical(_session, shell) &&
        _tmuxPageController.currentSessionName == null;

    try {
      final spi = widget.args.spi;
      final snippets = ref.read(snippetProvider.select((p) => p.snippets));
      if (spi != null) {
        for (final snippet in snippets) {
          if (snippet.autoRunOn?.contains(spi.id) == true) {
            if (!current()) return;
            await _runStartupSnippet(snippet, spi, current);
          }
        }
      }

      if (!current()) return;
      final initCmd = widget.args.initCmd;
      if (initCmd != null) {
        await _runAnsweringSudo(initCmd);
      }

      final initSnippet = widget.args.initSnippet;
      if (initSnippet != null && (spi != null || !initSnippet.needsServer)) {
        if (!current()) return;
        await _runStartupSnippet(initSnippet, spi, current);
      }
    } finally {
      if (_activeStartupInputRunId == runId) {
        _activeStartupInputRunId = null;
        if (mounted) _notifyHostLifecycle();
      }
    }
  }

  Future<void> _runStartupSnippet(
    Snippet snippet,
    Spi? spi,
    bool Function() current,
  ) async {
    try {
      await snippet.runInTerm(_terminal, spi, alive: current);
    } catch (e, s) {
      if (!mounted) return;
      context.showErrSheet(e, s, '${libL10n.snippet}: ${snippet.name}');
    }
  }

  void _handleReconnectEvent(TerminalReconnectEvent event) {
    switch (event) {
      case ReconnectStatusChanged(:final status):
        _reportSessionStatus(status);
      case ReconnectTerminalNotice(:final notice):
        switch (notice) {
          case ReconnectNotice.disconnected:
            _writeLn('\n\n${libL10n.disconnected}\r\n');
          case ReconnectNotice.reconnecting:
            _writeLn('\n\n${libL10n.reconnecting}\r\n');
          case ReconnectNotice.failed:
            _writeLn(libL10n.fail);
        }
      case ReconnectProgressVisible(:final visible):
        if (visible) {
          if (mounted) _showReconnectingDialog();
        } else {
          _dismissReconnectingDialog();
        }
      case ReconnectRestored(:final rawShell):
        if (rawShell != null) _bindForegroundSession(rawShell);
        _handleVirtKeySettingsChanged();
        _setConnectionStep(TerminalConnectionStep.ready);
        if (rawShell != null) {
          if (_sess.reenter case final cmd?) {
            unawaited(_runAnsweringSudo(cmd));
          }
        }
        _focusTerminal(keyboard: false);
      case ReconnectMoshFailed(:final error):
        _setConnectionStep(
          TerminalConnectionStep.shellFailed,
          detail: _moshFailureDetail(error),
          moshFallback: true,
        );
      case ReconnectRetryInitial():
        unawaited(_initTerminal());
      case ReconnectAskLeave():
        if (mounted) unawaited(_showDisconnectDialog());
      case ReconnectLeaveRequested():
        contextSafe?.pop();
      case ReconnectFallbackToSsh():
        _fallbackToSshFromMosh();
    }
  }

  Future<bool> _confirmUserReconnect() async {
    if (!mounted) return false;
    final confirmed = await context.showSheet<bool>(
      title: l10n.reconnect,
      child: Text(l10n.reconnectEndsShell),
      actions: Btnx.cancelOk,
    );
    return confirmed == true;
  }

  /// Cancellable progress dialog shown while reconnecting.
  void _showReconnectingDialog() {
    unawaited(
      context.showSheet(
        onShown: (close) => _closeReconnecting = close,
        child: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(libL10n.reconnecting)),
            Btn.cancel(onTap: _reconnectCoordinator.cancelReconnect),
          ],
        ),
        dismissible: false,
      ),
    );
  }

  /// Closes the reconnecting dialog, once. Safe when it is already gone.
  ///
  /// [deferred] is for [dispose] alone, which runs inside the frame that is
  /// unmounting this page.
  void _dismissReconnectingDialog({bool deferred = false}) {
    final close = _closeReconnecting;
    if (close == null) return;
    _closeReconnecting = null;
    if (!deferred) {
      close();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => close());
  }

  Future<void> _showDisconnectDialog() async {
    final canSwitchToSsh = _moshFallbackAvailable;
    final detail = canSwitchToSsh ? _connectionFailureDetail : null;
    final body = detail != null && detail.isNotEmpty
        ? '$detail\n\n${libL10n.goBackQ}'
        : '${libL10n.disconnected}\n${libL10n.goBackQ}';

    final action = await context.showSheet<DisconnectAction>(
      title: libL10n.attention,
      child: Text(body),
      dismissible: false,
      actions: [
        if (canSwitchToSsh)
          TextButton(
            onPressed: () => context.popSheet(DisconnectAction.useSsh),
            child: Text(l10n.moshUseSsh),
          ),
        TextButton(
          onPressed: () => context.popSheet(DisconnectAction.stay),
          child: Text(libL10n.cancel),
        ),
        TextButton(
          onPressed: () => context.popSheet(DisconnectAction.leave),
          child: Text(libL10n.ok),
        ),
      ],
    );

    if (!mounted) return;
    _reconnectCoordinator.resolveLeavePrompt(action);
  }

  Future<TmuxSessionPickerResult?> _pickTmuxSession({
    required List<TmuxPickerSession> sessions,
    required String defaultSessionName,
    TmuxSessionId? selectedSessionId,
    bool showSkip = false,
    bool showDetach = false,
  }) {
    return showTmuxSessionPickerSheet(
      context,
      sessions: sessions,
      defaultSessionName: defaultSessionName,
      selectedSessionId: selectedSessionId,
      showSkip: showSkip,
      showDetach: showDetach,
    );
  }

  Future<void> _showTmuxSwitcher() =>
      _tmuxPageController.showSwitcher(isOpeningTerminal: _openingTerminal);

  void _writeLn(String p0) => _sess.writeLn(p0);
}

extension on SSHPageState {
  void _disconnectFromNotification() {
    _reconnectCoordinator.requestEnd();
    _reportSessionStatus(TermSessionStatus.disconnected);

    try {
      _session?.close();
    } catch (e, stackTrace) {
      Loggers.app.warning('Error closing SSH session: $e\n$stackTrace');
    }
  }
}
