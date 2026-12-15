part of 'page.dart';

extension _SshAgentPanel on SSHPageState {
  List<ContextMenuButtonItem> _buildTerminalToolbar(
    BuildContext context,
    CustomTextEditState state,
    List<ContextMenuButtonItem> defaultItems,
  ) {
    final selection = _selectedTerminalText;
    if (selection.isEmpty) return defaultItems;

    return [
      ...defaultItems,
      ContextMenuButtonItem(
        label: context.l10n.askAi,
        onPressed: () {
          state.hideToolbar();
          _showAgentPanel(selection: selection);
        },
      ),
    ];
  }

  String get _selectedTerminalText =>
      _termKey.currentState?.renderTerminal.selectedText?.trim() ?? '';

  /// Makes this terminal reachable by the Agent session scoped to its server.
  ///
  /// Done by the page rather than by the panel, because the two have different
  /// lifetimes on purpose: closing the panel does not end a turn, so a command
  /// approved before it closed still has a terminal to run in. What ends the
  /// reach is the tab going away.
  ///
  /// The closures are what is handed over, never the terminal — a session that
  /// held the controller could reach one this page has already disposed.
  void _attachAgentHost() {
    final spi = widget.args.spi;
    // A terminal on this device has no server to scope a chat to. The
    // app-wide Agent is what reaches it, through `LocalTarget`.
    if (spi == null) return;
    _releaseAgentHost = TerminalHosts.register(
      spi.id,
      TerminalHost(
        serverName: spi.name,
        run: _runAiCommand,
        insert: _insertAiCommand,
        // Read per call, not captured: by the next turn the screen has moved
        // on.
        screen: () => _sess.screenText,
        programStatus: () =>
            _sess.status.describeForAgent(paneLabel: tmuxPaneLabel),
      ),
    );
  }

  /// Opens the Agent for this terminal's server.
  ///
  /// With [selection], on a new chat whose message starts as that text, for
  /// the user to say what they want to know about it: the screen itself is a
  /// tool away, and reads as the model needs it rather than once up front.
  Future<void> _showAgentPanel({String? selection}) async {
    if (!mounted) return;
    // The width this page has, not the window's. On anything but a phone the
    // navigation rail takes its share out of the window before a tab sees any
    // of it, and every other split in the app — both `AdaptivePanes`
    // constructors — decides from what it was handed. Asking `MediaQuery`
    // instead measured the window, so the same 800 landed about a rail's width
    // earlier here than everywhere else: on an iPad in portrait this opened
    // beside the terminal while the server list still had one column.
    final width = context.size?.width ?? MediaQuery.sizeOf(context).width;
    final placement = agentPanelPlacementForWidth(width);

    // The panel's tools act on a server, so there has to be one. A terminal on
    // this device has none: the global Agent is what reaches it, through
    // `LocalTarget`, and this per-server panel is not that.
    final spi = widget.args.spi;
    if (spi == null) return;

    final scope = AgentScope.terminal(spi.id);
    if (selection != null && selection.isNotEmpty) {
      AgentChats.startNew(scope);
      Composer.draftScope = scope;
      Composer.draft.value = '```\n$selection\n```\n\n';
    }

    Widget panel(BuildContext panelContext) =>
        _AgentPanel(scope: scope, serverName: spi.name);

    if (placement == AgentPanelPlacement.bottomSheet) {
      // The panel is its own surface, so it carries the grip.
      await showResizableSheet<void>(
        context,
        showGrip: false,
        backgroundColor: Colors.transparent,
        builder: panel,
      );
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black38,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (panelContext, _, _) {
        final availableWidth = MediaQuery.sizeOf(panelContext).width;
        final sidePanelWidth = (availableWidth * 0.55)
            .clamp(480.0, 620.0)
            .clamp(0.0, availableWidth)
            .toDouble();
        return SafeArea(
          // The side panel does not make room for the keyboard; the sheet sits
          // on it.
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(panelContext).bottom,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: SizedBox(width: sidePanelWidth, child: panel(panelContext)),
            ),
          ),
        );
      },
      transitionBuilder: (transitionContext, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        // In from the edge it sits against, or only faded in where the device
        // has asked for less movement.
        return SlideTransition(
          position: Tween<Offset>(
            begin: Offset(transitionContext.reduceMotion ? 0 : 1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: FadeTransition(opacity: curved, child: child),
        );
      },
    );
  }

  void _insertAiCommand(String command) {
    if (command.isEmpty) return;
    _terminal.textInput(command);
    _focusTerminal();
  }

  Future<AgentCommandResult> _runAiCommand(
    AgentCommand proposal, {
    Future<void>? cancel,
  }) async {
    if (!mounted) {
      return AgentCommandResult(
        command: proposal.command,
        exitCode: null,
        stdout: '',
        stderr: '',
        duration: Duration.zero,
        cancelled: true,
      );
    }

    final startedAt = DateTime.now();
    // Registered before awaiting `ensureExec()` so disposing the tab, tapping
    // Stop, or hitting the 5-minute budget during dial aborts before any remote
    // command is dispatched.
    final stop = Completer<void>();
    _aiCommandStops.add(stop);
    unawaited(
      cancel?.then((_) {
        if (!stop.isCompleted) stop.complete();
      }),
    );
    var timedOut = false;
    final timer = Timer(const Duration(minutes: 5), () {
      if (stop.isCompleted) return;
      timedOut = true;
      stop.complete();
    });

    try {
      final spi = widget.args.spi;
      final client = _client;
      final CommandExec exec;
      if (client != null && !client.isClosed) {
        exec = SshExec(
          client,
          sudoPassword: spi == null ? null : () => SudoPassword.known(spi.id),
        );
      } else if (spi != null && ref.readPresentServer(spi.id) != null) {
        // Pure Monitor terminals (no SSH client) and Mosh terminals whose
        // bootstrap SSH client closed delegate to the server's route-ordered
        // CommandExec (Monitor `/api/v1/exec` or fresh SSH with failover).
        final execFuture =
            ref.read(serverProvider(spi.id).notifier).ensureExec();
        final maybeExec = await Future.any<CommandExec?>([
          execFuture,
          stop.future.then((_) => null),
        ]);
        if (maybeExec == null || !mounted || stop.isCompleted) {
          unawaited(execFuture.then((_) {}, onError: (_) {}));
          return AgentCommandResult(
            command: proposal.command,
            exitCode: null,
            stdout: '',
            stderr: timedOut ? libL10n.timeout : '',
            duration: DateTime.now().difference(startedAt),
            cancelled: !timedOut,
            timedOut: timedOut,
          );
        }
        exec = maybeExec;
      } else {
        throw const SSHErr(
          type: SSHErrType.connect,
          message: 'Server connection is not available.',
        );
      }

      if (!mounted || stop.isCompleted) {
        return AgentCommandResult(
          command: proposal.command,
          exitCode: null,
          stdout: '',
          stderr: timedOut ? libL10n.timeout : '',
          duration: DateTime.now().difference(startedAt),
          cancelled: !timedOut,
          timedOut: timedOut,
        );
      }

      final result = await exec.run(proposal.command, cancel: stop.future);
      // Told to the user as well: a stop ends the reply before this result
      // exists, so the model may never read it.
      if (result.mayStillRun) Toast.show(l10n.agentCommandMayStillRun);
      final limited = _limitAiCommandOutput(result.stdout, result.stderr);
      final agentTimedOut = result is MonitorExecResult && result.timedOut;
      return AgentCommandResult(
        command: proposal.command,
        exitCode: result.exitCode,
        stdout: limited.stdout,
        stderr: limited.stderr,
        duration: DateTime.now().difference(startedAt),
        cancelled: stop.isCompleted && !timedOut,
        timedOut: timedOut || agentTimedOut,
        truncated: limited.truncated || result.outputIncomplete,
        mayStillRun: result.mayStillRun,
      );
    } finally {
      timer.cancel();
      _aiCommandStops.remove(stop);
    }
  }

  ({String stdout, String stderr, bool truncated}) _limitAiCommandOutput(
    String stdout,
    String stderr,
  ) {
    const maxOutput = 32000;
    final combinedLength = stdout.length + stderr.length;
    if (combinedLength <= maxOutput) {
      return (stdout: stdout, stderr: stderr, truncated: false);
    }

    const marker = '\n\n[... output truncated ...]\n\n';
    final stdoutBudget = stderr.isEmpty ? maxOutput : 22000;
    final stderrBudget = stderr.isEmpty ? 0 : maxOutput - stdoutBudget;

    String limit(String value, int budget) {
      if (value.length <= budget) return value;
      if (budget <= marker.length) {
        return value.substring(value.length - budget);
      }
      final side = (budget - marker.length) ~/ 2;
      return '${value.substring(0, side)}$marker${value.substring(value.length - side)}';
    }

    return (
      stdout: limit(stdout, stdoutBudget),
      stderr: limit(stderr, stderrBudget),
      truncated: true,
    );
  }

  void _stopAiCommands() {
    for (final stop in _aiCommandStops) {
      if (!stop.isCompleted) stop.complete();
    }
  }
}

/// The Agent for one server, beside its terminal: that server's terminal
/// chats — see [AgentScope.terminal] — in a sheet or a side panel.
class _AgentPanel extends StatelessWidget {
  const _AgentPanel({required this.scope, required this.serverName});

  final String scope;
  final String serverName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Nothing in the side dialog, which is not a sheet.
          const SheetGrip(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(
                    Icons.auto_awesome,
                    size: 19,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'SSH Agent',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          // The conversation below draws no header of its
                          // own, so this bar is where a running reply shows.
                          AgentBusyBuilder(
                            scope: scope,
                            builder: (_, activity) =>
                                activity == AgentActivity.idle
                                ? UIs.placeholder
                                : Padding(
                                    padding: const EdgeInsets.only(left: 9),
                                    child: AgentActivityMark(activity),
                                  ),
                          ),
                        ],
                      ),
                      Text(
                        serverName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AgentHeaderActions(showConversations: true, scope: scope),
                IconButton(
                  tooltip: libL10n.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: AgentConversationView(
              scope: scope,
              compact: true,
              showHeader: false,
            ),
          ),
        ],
      ),
    );
  }
}
