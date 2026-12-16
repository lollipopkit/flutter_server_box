import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/terminal/shell_backend.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/view/page/ssh/widget/mosh_status_banner.dart';
import 'package:server_box/view/widget/terminal_look_scope.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

/// Runs [snippet] on [spi] in a terminal, without leaving the page.
///
/// Returns the session when the user asked to carry on with it in the terminal
/// tab, and null when they were done — in which case the shell is closed, and
/// the connection with it if this dialog is what opened it.
///
/// The session is made here rather than inside the dialog because it is the
/// answer: the dialog can only say "keep this", and moving a terminal to a tab
/// is the calling page's job — a dialog that navigated for itself would be
/// popping a navigator it is not on.
Future<TerminalSession?> showSnippetRun(
  BuildContext context,
  WidgetRef ref, {
  required Spi spi,
  required Snippet snippet,
}) async {
  final server = ref.read(serverProvider(spi.id));
  final granted = server.agentAccess;
  final agentCapabilities = server.agentCapabilities;
  final activeTransport = server.activeTransport;
  final session = TerminalSession(source: ServerSource(spi))
    ..adopt(
      server.client,
      granted: granted,
      agentCapabilities: agentCapabilities,
      activeTransport: activeTransport,
      viaHop: server.clientViaHop,
      activeRouteNodeId: server.activeRouteNodeId,
    );

  // Whether there is a shell to carry on with: none until one is bound, and
  // none once it has ended. Disposed with the dialog, whose button listens to
  // it while the dialog animates out — see [DisposeWith].
  final running = ValueNotifier(false);

  final carryOn = await context.showSheet<bool>(
    title: snippet.name,
    contentPadding: const EdgeInsets.fromLTRB(11, 11, 11, 0),
    child: DisposeWith(
      notifiers: [running],
      child: _SnippetRunView(
        session: session,
        snippet: snippet,
        spi: spi,
        granted: granted,
        agentCapabilities: agentCapabilities,
        activeTransport: activeTransport,
        onAgentCapabilities: (caps) {
          if (!context.mounted) return;
          ref
              .read(serverProvider(spi.id).notifier)
              .recordAgentCapabilities(spi, caps);
        },
        onTransportConnected: (transport) {
          if (!context.mounted) return;
          ref
              .read(serverProvider(spi.id).notifier)
              .recordActiveTransport(spi, transport);
        },
        running: running,
      ),
    ),
    actions: [
      ListenBuilder(
        listenable: running,
        builder: () => TextButton(
          onPressed: running.value
              ? () => context.popSheet(true)
              : null,
          child: Text(l10n.continueInTerminal),
        ),
      ),
      Btn.ok(onTap: () => context.popSheet(false)),
    ],
  );

  if (carryOn == true) return session;
  session.close();
  return null;
}

final class SnippetRunPageArgs {
  const SnippetRunPageArgs({required this.spi, required this.snippet});

  final Spi spi;
  final Snippet snippet;
}

/// The same run, as a page rather than a dialog.
///
/// Where the snippet being run is the thing already on screen — the editor —
/// a dialog would float a terminal over the script it came from and cover it.
/// Pushed into the pane instead, so the editor is one back gesture away and
/// the output gets the whole surface.
class SnippetRunPage extends ConsumerStatefulWidget {
  const SnippetRunPage({super.key, required this.args});

  final SnippetRunPageArgs args;

  @override
  ConsumerState<SnippetRunPage> createState() => _SnippetRunPageState();

  static const route = AppRouteArg<void, SnippetRunPageArgs>(
    page: SnippetRunPage.new,
    path: '/snippets/run',
  );
}

class _SnippetRunPageState extends ConsumerState<SnippetRunPage> {
  late final MonitorAccess? _granted;
  late final MonitorCapabilities? _agentCapabilities;
  late final ServerTransport? _activeTransport;
  late final TerminalSession _session;
  final _running = ValueNotifier(false);

  /// Whether the session has been given to the terminal tab. It outlives this
  /// page then, and closing it on the way out would hang up the shell the user
  /// just asked to keep.
  var _handedOver = false;

  @override
  void initState() {
    super.initState();
    final server = ref.read(serverProvider(widget.args.spi.id));
    _granted = server.agentAccess;
    _agentCapabilities = server.agentCapabilities;
    _activeTransport = server.activeTransport;
    _session = TerminalSession(source: ServerSource(widget.args.spi))
      ..adopt(
        server.client,
        granted: _granted,
        agentCapabilities: _agentCapabilities,
        activeTransport: _activeTransport,
        viaHop: server.clientViaHop,
        activeRouteNodeId: server.activeRouteNodeId,
      );
  }

  @override
  void dispose() {
    if (!_handedOver) _session.close();
    _running.dispose();
    super.dispose();
  }

  void _continueInTerminal() {
    _handedOver = true;
    ref
        .read(terminalRequestsProvider.notifier)
        .add(widget.args.spi, session: _session);
    ref.read(homeTabRequestProvider.notifier).go(AppTab.ssh);
    // Popped as well as handed over: the terminal is somewhere else now, and
    // coming back to the snippet should show the editor rather than a page
    // whose shell has moved out of it.
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        // Which machine this is happening on, under the name of what is
        // running. The page was reached by choosing a server, and by the time
        // output is scrolling that choice is off screen.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.args.snippet.name),
            Text(widget.args.spi.name, style: UIs.text12Grey),
          ],
        ),
        centerTitle: false,
        actions: [
          ListenBuilder(
            listenable: _running,
            builder: () => TextButton(
              onPressed: _running.value ? _continueInTerminal : null,
              child: Text(l10n.continueInTerminal),
            ),
          ),
        ],
      ),
      body: _SnippetRunView(
        session: _session,
        snippet: widget.args.snippet,
        spi: widget.args.spi,
        granted: _granted,
        agentCapabilities: _agentCapabilities,
        activeTransport: _activeTransport,
        onAgentCapabilities: (caps) {
          if (!mounted) return;
          ref
              .read(serverProvider(widget.args.spi.id).notifier)
              .recordAgentCapabilities(widget.args.spi, caps);
        },
        onTransportConnected: (transport) {
          if (!mounted) return;
          ref
              .read(serverProvider(widget.args.spi.id).notifier)
              .recordActiveTransport(widget.args.spi, transport);
        },
        running: _running,
        expand: true,
      ),
    );
  }
}

/// The terminal and the shell it is waiting on, in a dialog or on a page.
class _SnippetRunView extends StatefulWidget {
  const _SnippetRunView({
    required this.session,
    required this.snippet,
    required this.spi,
    required this.granted,
    this.agentCapabilities,
    this.activeTransport,
    this.onAgentCapabilities,
    this.onTransportConnected,
    required this.running,
    this.expand = false,
  });

  final TerminalSession session;
  final Snippet snippet;

  /// The server the script is formatted against — `${ip}` and friends. Taken
  /// from the caller rather than off the session, which no longer promises to
  /// be about a server at all.
  final Spi spi;

  final MonitorAccess? granted;
  final MonitorCapabilities? agentCapabilities;
  final ServerTransport? activeTransport;
  final void Function(MonitorCapabilities caps)? onAgentCapabilities;
  final void Function(ServerTransport transport)? onTransportConnected;
  final ValueNotifier<bool> running;

  /// Take whatever room there is, rather than the box a dialog can afford.
  final bool expand;

  @override
  State<_SnippetRunView> createState() => _SnippetRunViewState();
}

class _SnippetRunViewState extends State<_SnippetRunView> {
  late final _controller = TerminalController();
  final _focusNode = FocusNode();

  TerminalSession get _sess => widget.session;

  /// Held rather than torn off at each use: this is compared against what the
  /// session currently holds, and two tear-offs of one method need not be the
  /// same object.
  late final void Function(ShellSession) _onDone = _handleDone;

  void _handleDone(ShellSession _) => _stopped();

  @override
  void initState() {
    super.initState();
    _sess.onForegroundDone = _onDone;
    unawaited(_run());
  }

  @override
  void dispose() {
    // The session outlives this view when it is on its way to a tab, so only
    // this view's own callback is withdrawn — and it must be, because the
    // notifier it writes to is disposed with the dialog. The page that
    // receives the session installs one of its own.
    if (identical(_sess.onForegroundDone, _onDone)) {
      _sess.onForegroundDone = null;
    }
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Connect if needed, open a shell, then type the snippet into it.
  ///
  /// Failures are written into the terminal rather than raised as a dialog
  /// over this one: the terminal is what the user is already looking at, and
  /// it is where the same failure would appear in a tab.
  Future<void> _run() async {
    try {
      final adopted = _sess.backend != null;
      if (!adopted) {
        _sess.writeLn(l10n.waitConnection);
        await _sess.connect(
          granted: widget.granted,
          agentCapabilities: widget.agentCapabilities,
          activeTransport: widget.activeTransport,
          context: mounted ? context : null,
          onAgentCapabilities: widget.onAgentCapabilities,
          onTransportConnected: widget.onTransportConnected,
        );
      }

      ShellSession? shell;
      try {
        shell = await _sess.openShell();
      } catch (e) {
        // Dismissing closes the session; nothing else stops this setup.
        if (_sess.isClosed) rethrow;
        // If opening a shell fails (whether on an adopted backend or a newly
        // connected Monitor backend whose PTY request failed), exclude the
        // failed transport and fall back to the remaining configured transport.
        final failedTransport = _sess.backendTransport;
        if (SpiRouteQuery.fallbackTransportOf(widget.spi) == null ||
            isTransportFailoverBlocked(e) ||
            failedTransport == null) {
          rethrow;
        }
        // Check whether a borrowed SSH client still responds before dropping
        // the backend so a single refused shell channel does not close the
        // poller's live shared connection.
        final currentBackend = _sess.backend;
        var backendAlive = false;
        if (currentBackend != null && !currentBackend.isClosed) {
          try {
            await currentBackend.ping().timeout(const Duration(seconds: 2));
            backendAlive = true;
          } catch (_) {
            backendAlive = false;
          }
        }
        if (_sess.isClosed) rethrow;
        _sess.dropBackend(alive: backendAlive);
        _sess.writeLn(l10n.waitConnection);
        await _sess.connect(
          granted: widget.granted,
          agentCapabilities: widget.agentCapabilities,
          activeTransport: widget.activeTransport,
          excludeTransports: {failedTransport},
          context: mounted ? context : null,
          onAgentCapabilities: widget.onAgentCapabilities,
          onTransportConnected: widget.onTransportConnected,
        );
        shell = await _sess.openShell();
      }
      if (shell == null) {
        _sess.writeLn(libL10n.fail);
        _stopped();
        return;
      }
      if (_sess.isClosed) {
        shell.close();
        return;
      }
      _sess.bindForeground(shell);
      // Handed over only from here: the terminal tab takes a session as it
      // is, and starts no shell for one that has none yet.
      if (mounted) widget.running.value = true;

      // Entered, unlike the terminal page's own snippet paths: there the user
      // is at a prompt and can finish the line themselves, whereas this dialog
      // exists to run the thing and show what it printed.
      //
      // A `${sleep N}` step can outlive its shell, and what is left is not
      // typed into one that replaced it. Not `mounted`: continued in the
      // terminal tab, the session and its shell carry on there, the snippet
      // with them; closed, the session goes and its shell with it.
      await widget.snippet.runInTerm(
        _sess.terminal,
        widget.spi,
        autoEnter: true,
        alive: () => identical(_sess.foreground, shell),
      );
    } catch (e, s) {
      Loggers.app.warning('Snippet run failed', e, s);
      _sess.writeLn('${libL10n.fail}: $e');
      _stopped();
    }
  }

  /// Nothing left to carry on with. Only while this view is still up: the
  /// notifier belongs to the dialog and goes with it.
  void _stopped() {
    if (!mounted) return;
    widget.running.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final media = context.mediaQuery;
    // Tall enough to read a command's output in, and never taller than the
    // window it is floating over.
    final width = (media.size.width * .9).clamp(0.0, 520.0);
    final height = (media.size.height * .5).clamp(0.0, 380.0);

    return TerminalLookScope(
      builder: (context, look) {
        return SizedBox(
          width: widget.expand ? null : width,
          height: widget.expand ? null : height,
          child: ClipRRect(
            // Square on a page: the corners belong to the dialog it is inside, and
            // rounding a surface that reaches the window's edges only shows the
            // colour behind it.
            borderRadius: BorderRadius.circular(widget.expand ? 0 : 7),
            child: ColoredBox(
              color: look.opaqueBackground,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 5,
                    ),
                    child: TerminalView(
                      _sess.terminal,
                      controller: _controller,
                      focusNode: _focusNode,
                      textStyle: TerminalLook.styleOf(context),
                      theme: look.theme,
                      backgroundOpacity: 0,
                      keyboardType: TextInputType.text,
                      keyboardAppearance: look.brightness,
                      deleteDetection: isMobile,
                      autofocus: false,
                      hideScrollBar: false,
                      predictionOverlay: _sess.predictionOverlay,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    left: 8,
                    right: 8,
                    child: MoshStatusBanner(
                      linkStatus: _sess.moshLinkStatus,
                      onRebind: () => _sess.moshSession?.rebind(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
