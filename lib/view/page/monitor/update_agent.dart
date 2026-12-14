import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/src/rust/api/script.dart' as rust;
import 'package:server_box/view/page/ssh/page/page.dart';

/// Why an agent is offered an update.
sealed class MonitorUpdateReason {
  const MonitorUpdateReason();
}

/// It wants a user name, so this app cannot sign in to it with the password
/// alone.
final class MonitorTooOld extends MonitorUpdateReason {
  const MonitorTooOld();
}

/// It answers, and a newer release is out.
final class MonitorOutdated extends MonitorUpdateReason {
  const MonitorOutdated({required this.running, required this.latest, this.update});

  final String running;
  final String latest;

  /// The agent's own answer (`GET /api/v1/update`); null for one too old to
  /// give it.
  final MonitorUpdate? update;
}

/// How to update [spi]'s agent, and doing it.
///
/// Over the agent the update is the agent's to run (`POST /update/run`, or,
/// for one too old for that, the same starter through its `/exec`:
/// `sbm_parser::monitor_agent::start_update_script`): it runs apart from the
/// agent, so the restart that ends every connection through the agent does
/// not end it, and this dialog follows its log across the restart. Over SSH
/// the command runs in a terminal, which the restart leaves alone. A
/// container or a NixOS module is updated its own way, said instead.
Future<void> showMonitorUpdate(
  BuildContext context,
  Spi spi,
  MonitorUpdateReason reason, {
  MonitorAccess? access,
  String? agentNodeId,
  RouteGraph? agentGraph,
}) {
  return context.showSheet<void>(
    title: '${l10n.monitorUpdateAgent} · ${spi.name}',
    child: _UpdateDialog(
      spi: spi,
      reason: reason,
      access: access,
      agentNodeId: agentNodeId,
      agentGraph: agentGraph,
    ),
  );
}

/// How the update is run.
enum _Way {
  /// The agent starts it (`POST /update/run`).
  agent,

  /// An agent from before one account starts it through `/exec`, signed in
  /// to with the account name it still wants.
  ///
  /// TODO: remove with `MonitorHttpClient.toUpdate`.
  legacy,

  /// A terminal over SSH.
  ssh,

  /// The command, for the operator to run.
  shown,
}

enum _Phase { idle, starting, running, ended }

const _unset = Object();

final class _UpdateDialogKey {
  const _UpdateDialogKey({required this.initialAskPassword});
  final bool initialAskPassword;
}

final class _UpdateDialogStateData {
  final bool askPassword;
  final _Phase phase;
  final String? error;
  final MonitorUpdateRun? run;
  final String? version;
  final bool away;

  const _UpdateDialogStateData({
    required this.askPassword,
    this.phase = _Phase.idle,
    this.error,
    this.run,
    this.version,
    this.away = false,
  });

  _UpdateDialogStateData copyWith({
    bool? askPassword,
    _Phase? phase,
    Object? error = _unset,
    Object? run = _unset,
    Object? version = _unset,
    bool? away,
  }) => _UpdateDialogStateData(
    askPassword: askPassword ?? this.askPassword,
    phase: phase ?? this.phase,
    error: identical(error, _unset) ? this.error : error as String?,
    run: identical(run, _unset) ? this.run : run as MonitorUpdateRun?,
    version: identical(version, _unset) ? this.version : version as String?,
    away: away ?? this.away,
  );
}

final _updateDialogProvider = NotifierProvider.autoDispose
    .family<_UpdateDialogNotifier, _UpdateDialogStateData, _UpdateDialogKey>(
      _UpdateDialogNotifier.new,
    );

final class _UpdateDialogNotifier extends Notifier<_UpdateDialogStateData> {
  _UpdateDialogNotifier(this._key);
  final _UpdateDialogKey _key;

  /// How often the agent is asked how the update goes.
  static const _every = Duration(seconds: 2);

  /// When to stop waiting for an agent that does not come back.
  static const _giveUp = Duration(minutes: 15);

  MonitorHttpClient? _legacyClient;
  RouteMonitorHolder? _routeHolder;
  Set<String>? _pinnedAgentNodeIds;
  RouteGraph? _pinnedGraph;
  Timer? _timer;
  DateTime? _since;
  var _polling = false;

  @override
  _UpdateDialogStateData build() {
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      _legacyClient?.dispose();
      _legacyClient = null;
      _routeHolder?.release();
      _routeHolder = null;
    });
    return _UpdateDialogStateData(askPassword: _key.initialAskPassword);
  }

  Future<void> start({
    required Spi spi,
    required _Way way,
    required String user,
    required String? password,
    String? agentNodeId,
    RouteGraph? agentGraph,
  }) async {
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor)) return;
    final DirectMonitorEndpoint? legacyDirect;
    if (way == _Way.legacy) {
      legacyDirect = SpiRouteQuery.directMonitorEndpointsOf(spi).firstOrNull;
      if (legacyDirect == null) {
        state = state.copyWith(
          phase: _Phase.idle,
          error: l10n.funcUnavailableFmt(l10n.monitorUpdateNow),
        );
        return;
      }
    } else {
      legacyDirect = null;
    }
    state = state.copyWith(phase: _Phase.starting, error: null);
    _legacyClient?.dispose();
    _legacyClient = null;
    _routeHolder?.release();
    _routeHolder = null;
    // Bind the very first update request to the agent shown in the dialog (when
    // supplied from Overview) and freeze its RouteGraph snapshot so neither
    // retries nor mid-restart sync edits under the same node ID can silently
    // switch startUpdate or status polling to a different agent.
    if (way == _Way.agent && _pinnedAgentNodeIds == null && agentNodeId != null) {
      final frozenGraph = agentGraph ?? RouteDialService.snapshotGraph(spi);
      _pinnedGraph ??= frozenGraph;
      _pinnedAgentNodeIds = SpiRouteQuery.equivalentMonitorAgentNodeIds(
        spi,
        agentNodeId,
        graph: frozenGraph,
      );
    }
    final typedPassword = password == null || password.isEmpty ? null : password;
    Future<void> trigger(String? pwd) async {
      _legacyClient?.dispose();
      _legacyClient = null;
      _routeHolder?.release();
      _routeHolder = null;
      if (way == _Way.legacy) {
        final direct = legacyDirect!;
        final client = _legacyClient = MonitorHttpClient.toUpdate(
          direct.node,
          pwd: direct.pwd,
          legacyUser: user.isEmpty ? null : user,
        );
        final out = await client.exec(
          rust.monitorStartUpdateScript(),
          stdin: pwd == null ? null : '$pwd\n',
        );
        if (out.exitCode == rust.monitorUpdateSudoRefusedExit()) {
          throw const MonitorHttpErr(type: MonitorHttpErrType.sudoRefused);
        }
        if (out.exitCode != 0) {
          throw CommandFailed(
            'update',
            ExecResult(
              exitCode: out.exitCode,
              stdout: out.stdout,
              stderr: out.stderr,
            ),
          );
        }
      } else {
        final holder = _routeHolder = RouteMonitorHolder(
          (cancel) => RouteDialService.acquireMonitor(
            spi,
            graph: _pinnedGraph,
            allowedNodeIds: _pinnedAgentNodeIds,
            cancel: cancel,
          ),
        );
        final lease = await holder.current();
        // Bind retries and reconnects during polling to the exact frozen
        // RouteGraph and agent that received this update request (plus its
        // derived legacy fallback URL, if any), never an independent agent or
        // a later sync edit under the same node ID.
        final frozenGraph =
            _pinnedGraph ??
            lease.connection.dialedGraph ??
            RouteDialService.snapshotGraph(spi);
        _pinnedGraph = frozenGraph;
        _pinnedAgentNodeIds ??= SpiRouteQuery.equivalentMonitorAgentNodeIds(
          spi,
          lease.destination.id,
          graph: frozenGraph,
        );
        await holder.run((c) => c.startUpdate(password: pwd));
      }
    }

    String? attemptedPassword;
    var triedKnown = false;
    try {
      if (typedPassword != null) {
        attemptedPassword = typedPassword;
        await trigger(typedPassword);
        SudoPassword.remember(spi.id, typedPassword);
      } else if (state.askPassword) {
        final known = SudoPassword.known(spi.id);
        if (known != null) {
          triedKnown = true;
          attemptedPassword = known;
          await trigger(known);
        } else {
          await trigger(null);
        }
      } else {
        try {
          await trigger(null);
        } on MonitorHttpErr catch (e) {
          if (e.type != MonitorHttpErrType.sudoRefused) rethrow;
          final known = SudoPassword.known(spi.id);
          if (known == null) rethrow;
          triedKnown = true;
          attemptedPassword = known;
          await trigger(known);
        }
      }
    } on MonitorHttpErr catch (e) {
      if (!ref.mounted) return;
      if (e.type == MonitorHttpErrType.sudoRefused) {
        if (attemptedPassword != null) {
          SudoPassword.forget(spi.id, onlyIf: attemptedPassword);
        }
        // Asked for now where it was not known to be needed (an old agent
        // does not say), and wrong where it was given.
        state = state.copyWith(
          phase: _Phase.idle,
          error: (typedPassword != null || (state.askPassword && !triedKnown))
              ? l10n.monitorUpdateSudoRefused
              : null,
          askPassword: true,
        );
      } else {
        state = state.copyWith(phase: _Phase.idle, error: e.message ?? '$e');
      }
      return;
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(phase: _Phase.idle, error: '$e');
      return;
    }
    if (!ref.mounted) return;
    state = state.copyWith(phase: _Phase.running);
    _since = DateTime.now();
    _timer = Timer.periodic(_every, (_) => unawaited(_poll(spi)));
  }

  Future<void> _poll(Spi spi) async {
    final legacyClient = _legacyClient;
    final routeHolder = _routeHolder;
    if ((legacyClient == null && routeHolder == null) ||
        _polling ||
        !ref.mounted ||
        state.phase != _Phase.running) {
      return;
    }
    _polling = true;
    try {
      final update = routeHolder != null
          ? await routeHolder.run((c) => c.update())
          : await legacyClient!.update();
      if (!ref.mounted) return;
      final run = update.run;
      state = state.copyWith(
        away: false,
        run: run ?? state.run,
        version: update.version,
      );
      if (run != null && run.state != MonitorUpdateRunState.running) _end(spi, null);
    } on MonitorHttpErr catch (e) {
      // An agent too old to have `/update` answers 404 until the new one is
      // up; anything else is an agent not answering, mid-restart.
      if (ref.mounted) state = state.copyWith(away: e.type != MonitorHttpErrType.notFound);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(away: true);
    } finally {
      _polling = false;
    }
    final since = _since;
    if (ref.mounted && state.phase == _Phase.running && since != null && DateTime.now().difference(since) > _giveUp) {
      _end(spi, l10n.monitorUpdateNoAnswer);
    }
  }

  void _end(Spi spi, String? error) {
    _timer?.cancel();
    _timer = null;
    state = state.copyWith(phase: _Phase.ended, error: error);
    // The server reconnects now rather than when its back-off allows: its
    // agent is a new one.
    TryLimiter.reset(spi.id);
    unawaited(ref.read(serverConnectionsProvider).refresh(spi: spi));
  }
}

class _UpdateDialog extends ConsumerStatefulWidget {
  const _UpdateDialog({
    required this.spi,
    required this.reason,
    required this.access,
    this.agentNodeId,
    this.agentGraph,
  });

  final Spi spi;
  final MonitorUpdateReason reason;
  final MonitorAccess? access;
  final String? agentNodeId;
  final RouteGraph? agentGraph;

  @override
  ConsumerState<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<_UpdateDialog> {
  late final MonitorUpdate? _update = switch (widget.reason) {
    MonitorOutdated(:final update) => update,
    MonitorTooOld() => null,
  };
  late final MonitorInstall _install = _update?.install ?? MonitorInstall.other;
  late final String? _command = switch (_install) {
    MonitorInstall.container || MonitorInstall.nix => null,
    _ => _update?.command ?? rust.monitorUpgradeCommand(),
  };
  late final _Way _way = _pickWay();

  late final _user = TextEditingController(text: 'admin');
  final _password = TextEditingController();
  late final _stateKey = _UpdateDialogKey(initialAskPassword: _update?.needsPassword ?? false);

  ServerState? _readServerState() {
    try {
      return ref.read(serverProvider(widget.spi.id));
    } catch (_) {
      return null;
    }
  }

  _Way _pickWay() {
    final hasMonitor = SpiRouteQuery.hasEnabledKind(
      widget.spi,
      NodeKind.monitor,
    );
    final hasSsh = SpiRouteQuery.hasEnabledKind(widget.spi, NodeKind.ssh);
    if (_command == null) return _Way.shown;
    final server = _readServerState();
    final access = widget.access ?? server?.agentAccess;
    final effectiveTransport =
        server?.effectiveTransport ?? SpiRouteQuery.primaryTransportOf(widget.spi);
    final monitorActive = effectiveTransport == ServerTransport.monitorHttp;
    if (_update != null &&
        _install == MonitorInstall.script &&
        hasMonitor &&
        (access?.ok == true ||
            (access == null && (!hasSsh || monitorActive)))) {
      return _Way.agent;
    }
    if (widget.reason is MonitorTooOld &&
        hasMonitor &&
        SpiRouteQuery.directMonitorEndpointsOf(widget.spi).isNotEmpty &&
        (!hasSsh || monitorActive)) {
      return _Way.legacy;
    }
    if (hasSsh) return _Way.ssh;
    return _Way.shown;
  }

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(_updateDialogProvider(_stateKey));
    final (why, doc) = switch (widget.reason) {
      MonitorTooOld() => (l10n.monitorAgentTooOldBody, Urls.monitorUpgradeDoc),
      MonitorOutdated(:final running, :final latest) => (l10n.monitorAgentOutdatedBody(latest, running), Urls.monitorInstallDoc),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(why),
                UIs.height13,
                ...switch (s.phase) {
                  _Phase.idle || _Phase.starting => _buildHow(s),
                  _Phase.running || _Phase.ended => _buildProgress(s),
                },
              ],
            ),
          ),
        ),
        UIs.height13,
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 7,
          children: [
            TextButton(onPressed: () => doc.launchUrl(), child: Text(libL10n.doc)),
            TextButton(onPressed: context.popSheet, child: Text(libL10n.close)),
            ?_buildAction(s),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildHow(_UpdateDialogStateData s) {
    final command = _command;
    if (command == null) {
      return [Text(_install == MonitorInstall.nix ? l10n.monitorUpdateNix : l10n.monitorUpdateDocker)];
    }
    final error = s.error;
    return [
      if (_way == _Way.agent || _way == _Way.legacy) ...[
        Text(l10n.monitorUpdateAgentHint, style: UIs.text12Grey),
        if (_way == _Way.legacy) ...[
          UIs.height7,
          Input(
            controller: _user,
            type: TextInputType.text,
            label: l10n.monitorUpdateLegacyUser,
            icon: Icons.person,
            suggestion: false,
            noWrap: true,
          ),
          Text(l10n.monitorUpdateLegacyHint, style: UIs.text12Grey),
        ],
        if (s.askPassword) ...[
          UIs.height7,
          Input(
            controller: _password,
            type: TextInputType.visiblePassword,
            obscureText: true,
            label: l10n.monitorUpdateSudoPassword,
            icon: Icons.password,
            suggestion: false,
            noWrap: true,
          ),
          Text(l10n.monitorUpdateSudoHint, style: UIs.text12Grey),
        ],
      ] else ...[
        Text(l10n.monitorUpdateRunHint, style: UIs.text12Grey),
        UIs.height7,
        _CommandBox(command),
        UIs.height13,
        Text(_way == _Way.ssh ? l10n.monitorUpdateSshHint : l10n.monitorUpdateNoSsh, style: UIs.text12Grey),
      ],
      if (_install == MonitorInstall.other && _way != _Way.agent) ...[
        UIs.height7,
        Text(l10n.monitorUpdateDocker, style: UIs.text12Grey),
      ],
      if (error != null) ...[
        UIs.height7,
        Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
      ],
    ];
  }

  List<Widget> _buildProgress(_UpdateDialogStateData s) {
    final scheme = Theme.of(context).colorScheme;
    final run = s.run;
    final (Widget icon, String text) = switch ((s.phase, run?.state)) {
      (_Phase.ended, MonitorUpdateRunState.done) => (
        const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
        l10n.monitorUpdateDone(s.version ?? ''),
      ),
      (_Phase.ended, _) => (Icon(Icons.error_outline, color: scheme.error, size: 20), s.error ?? l10n.monitorUpdateFailed),
      _ => (
        const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        s.away ? l10n.monitorUpdateRestarting : l10n.monitorUpdating,
      ),
    };
    final lines = run?.lines ?? const <String>[];
    return [
      Row(children: [icon, UIs.width7, Expanded(child: Text(text))]),
      if (lines.isNotEmpty) ...[
        UIs.height13,
        Container(
          constraints: const BoxConstraints(maxHeight: 220),
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(9)),
          padding: const EdgeInsets.all(9),
          child: SingleChildScrollView(
            reverse: true,
            child: SelectableText(lines.join('\n'), style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
          ),
        ),
      ],
      UIs.height7,
      Text(l10n.monitorUpdateAfter, style: UIs.text12Grey),
    ];
  }

  Widget? _buildAction(_UpdateDialogStateData s) {
    if (s.phase != _Phase.idle && s.phase != _Phase.starting) return null;
    final command = _command;
    if (command == null) return null;
    return switch (_way) {
      _Way.agent || _Way.legacy => FilledButton.icon(
        icon: s.phase == _Phase.starting
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.system_update_alt, size: 18),
        label: Text(l10n.monitorUpdateNow),
        onPressed: s.phase == _Phase.starting
            ? null
            : () => unawaited(
                ref.read(_updateDialogProvider(_stateKey).notifier).start(
                  spi: widget.spi,
                  way: _way,
                  user: _user.text.trim(),
                  password: s.askPassword ? _password.text : null,
                  agentNodeId: widget.agentNodeId,
                  agentGraph: widget.agentGraph,
                ),
              ),
      ),
      _Way.ssh => FilledButton.icon(
        icon: const Icon(Icons.terminal, size: 18),
        label: Text(l10n.monitorUpdateInTerminal),
        onPressed: () {
          final page = context;
          context.popSheet();
          SSHPage.route.go(
            page,
            SshPageArgs(
              source: ServerSource(widget.spi),
              initCmd: command,
              initCmdSudo: command.contains('sudo '),
            ),
          );
        },
      ),
      _Way.shown => null,
    };
  }
}

class _CommandBox extends StatelessWidget {
  const _CommandBox(this.command);

  final String command;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(9),
      ),
      padding: const EdgeInsets.fromLTRB(13, 9, 5, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SelectableText(
              command,
              maxLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            tooltip: libL10n.copy,
            onPressed: () => Pfs.copy(command),
          ),
        ],
      ),
    );
  }
}
