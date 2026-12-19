import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/decoder.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/ssh/system_detector.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/app/scripts/shell_func.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/net_speed.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/status/temp.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/monitor_http_source.dart';
import 'package:server_box/data/provider/server/script_source.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/persistent_shell.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/src/rust/api/script.dart' as ffi;

part 'single.g.dart';
part 'single.freezed.dart';
part 'single_history.dart';
part 'single_local.dart';
part 'single_monitor.dart';
part 'single_script.dart';
part 'single_ssh.dart';

@freezed
abstract class ServerState with _$ServerState {
  const factory ServerState({
    required Spi spi,
    required ServerStatus status,
    @Default(ServerConn.disconnected) ServerConn conn,

    /// How long the last successful status read took, in milliseconds.
    ///
    /// The read, not the connect: a handshake happens once and then never
    /// again, so showing it would pin a number taken minutes ago — and over a
    /// jump chain it measures the whole chain rather than this server.
    ///
    /// What the read *is* differs by transport, and the two figures are not
    /// interchangeable. Over SSH it is the status script running on the
    /// machine, so it carries that machine's load as well as the network; over
    /// a monitor agent it is one HTTP request for a sample the agent had
    /// already taken, so it carries little but the network. A server reachable
    /// both ways reports whichever transport led that poll. What neither
    /// includes is the work of turning the answer into a [ServerStatus], which
    /// happens on the isolate drawing frames and is not the machine's doing.
    ///
    /// Null when there has been no successful read since the server was last
    /// reachable. Every path that gives up on a connection clears it, and so
    /// does publishing a status that carries an error, because a latency left
    /// behind reads as a live measurement of a machine that is no longer
    /// answering — and survives an edit pointing the server at a different
    /// host.
    int? latencyMs,
    SSHClient? client,

    /// What the agent said it allows, or null before it has been asked.
    ///
    /// Asked rather than configured: whether this app can reach the machine
    /// without SSH is the agent's decision, it re-checks that decision when a
    /// request arrives, and it already answers the question over an
    /// authenticated endpoint. Putting the same question to the user meant
    /// asking them to assert something the server knows — and being wrong
    /// either way, since a "yes" the agent refuses is a row of dead buttons
    /// and a "no" it would have allowed hides features that are there.
    MonitorAccess? agentAccess,

    /// The agent's version, as it reported it, or null for a server with no
    /// agent — and for an agent built before it said so.
    String? agentVersion,

    /// What the agent said it can answer for: how long it keeps readings and
    /// the oldest one it still has.
    ///
    /// What a window picker may offer is this, rather than a list of fixed
    /// windows the app decided on: an agent keeping three days and one keeping
    /// ninety are both ordinary, and offering "30 d" to the first draws an
    /// empty chart and calls it a machine that was idle.
    MonitorCapabilities? agentCapabilities,

    /// The transport that answered the last successful status poll, or null
    /// when none has answered since this server last disconnected or failed.
    ///
    /// Used so dual-transport features (terminal, files, exec) can follow an
    /// active failover without paying the dead primary's connect timeout again.
    ServerTransport? activeTransport,

    /// Destination node id of the active winning route, or null before any
    /// route has answered or after disconnect / network change (#2107).
    String? activeRouteNodeId,

    /// Whether the active winning route traverses a hop (`destination.via != null`).
    @Default(false) bool activeRouteHasVia,

    /// Whether [client] itself was dialled through an upstream hop
    /// (`destination.via != null`). Bound to [client]'s lifetime so network
    /// changes or Monitor failover do not erase it while [client] remains open
    /// for terminal adoption (#2107).
    @Default(false) bool clientViaHop,
  }) = _ServerState;

  const ServerState._();

  /// What this server can do. The UI reads this instead of testing which
  /// transport is in use — see [ServerCapabilities].
  ///
  /// Across every way it is reachable, not just the one that leads: a server
  /// carrying both SSH and an agent really can do both sets of things, and
  /// hiding half of them behind a preference about *ordering* would take
  /// features away for no reason the user could see.
  ServerCapabilities get capabilities =>
      ServerCapabilities.ofSpi(spi, granted: agentAccess);

  /// The transport currently carrying this server, falling back to the
  /// configured primary before any poll has answered.
  ServerTransport get effectiveTransport =>
      activeTransport ?? SpiRouteQuery.primaryTransportOf(spi);

  /// Short display name for [effectiveTransport] (`monitor` / `SSH` / `localhost`),
  /// marked when the active winning route traverses a `via` hop (#2107).
  String get transportLabel {
    final base = switch (effectiveTransport) {
      ServerTransport.monitorHttp => 'monitor',
      ServerTransport.ssh => 'SSH',
      ServerTransport.local => 'localhost',
    };
    return activeRouteHasVia ? '$base (via)' : base;
  }

  /// [transportLabel] with the agent version appended only when the effective
  /// transport is actually Monitor (never `SSH v1.x.x` after a failover).
  String get transportBadge => switch (effectiveTransport) {
    ServerTransport.monitorHttp => switch (agentVersion) {
      final v? when v.isNotEmpty => '$transportLabel v$v',
      _ => transportLabel,
    },
    ServerTransport.ssh || ServerTransport.local => transportLabel,
  };

  /// Whether running a command would have to open a connection first, i.e.
  /// whether a caller is about to make the user wait.
  ///
  /// Read off [capabilities] rather than off the transport:
  /// [ServerCapabilities.persistentSession] is already the question "is there a
  /// connection here at all", and a transport that answers no never waits for
  /// one. Testing [client] alone got this wrong for exactly that transport —
  /// it is always null there, and always will be.
  bool get execWillConnect =>
      effectiveTransport != ServerTransport.monitorHttp &&
      capabilities.persistentSession &&
      (client?.isClosed ?? true);
}

/// How long a status read took, and over which transport: one sample, never
/// published apart.
typedef StatusLatency = ({int ms, ServerTransport transport});

/// Factory for opening an [SSHClient] for [spi], defaulting to [RouteDialService.dialSsh].
typedef SshClientFactory = Future<SSHClient> Function(
  Spi spi, {
  required Duration timeout,
  SSHKeyboardInteractiveHandler? onKeyboardInteractive,
  NonInteractiveSsh? unattended,
});

/// What the status mixins (`single_*.dart`) take from [ServerNotifier]: the
/// connection state and the generation every refresh checks against.
mixin _ServerCore on _$ServerNotifier {
  /// The status connection's entry in [TermSessionManager].
  String get _statusSessionId => TermSessionManager.statusSessionId(state.spi.id);
  String get _shellTryId;

  int get _operationGeneration;
  Duration get _timeout;
  DateTime Function() get _clock;
  Future<({SSHClient client, bool alreadyAuthenticated, ServerRoute? route, Node? destination})>
  _dialSshForServer(
    Spi spi, {
    required Duration timeout,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    bool? allowBrowserAuth,
  });
  void recordActiveRoute(
    Spi spi,
    ServerRoute route,
    Node destination, {
    bool primaryFailed = false,
  });
  bool _isRefreshCurrent(int operation, Spi spi);
  bool _beginRefresh(Spi spi);
  void updateConnection(ServerConn conn);
  void updateStatus(
    ServerStatus status, {
    StatusLatency? latency,
    bool publishMetrics = false,
  });
  ServerStatus _copyStatus(
    ServerStatus source, {
    Err? err,
    bool setErr = false,
    SystemType? system,
  });
  void _setClient(SSHClient? client, {bool viaHop = false});
  void _markSshVerified();

  /// A refresh over [transport] succeeded. A latency taken over another
  /// transport goes: it is no reading of this one.
  void _finishRefreshOver(ServerTransport transport) {
    final wasConnected = state.conn == ServerConn.finished;
    final same = state.activeTransport == transport;
    state = state.copyWith(
      conn: ServerConn.finished,
      activeTransport: transport,
      latencyMs: same ? state.latencyMs : null,
      // A route recorded for the other transport describes none of this one.
      activeRouteNodeId: same ? state.activeRouteNodeId : null,
      // Polling a retained hop SSH client after `onNetworkChanged` keeps
      // `activeRouteNodeId` cleared for the next dial while restoring `(via)`.
      activeRouteHasVia:
          transport == ServerTransport.ssh && state.client != null
          ? state.clientViaHop
          : (same && state.activeRouteHasVia),
    );
    unawaited(
      ref.read(pluginHookDispatcherProvider).onServerRefreshed(
        container: ref.container,
        serverId: state.spi.id,
        justConnected: !wasConnected,
        transport: transport.name,
      ),
    );
    if (transport == ServerTransport.ssh &&
        state.status.system != SystemType.windows) {
      final client = state.client;
      if (client != null && !client.isClosed) {
        unawaited(
          ref.read(pluginServiceProvider).runScheduledSshProbes(
            container: ref.container,
            serverId: state.spi.id,
            targetOs: resolveCanonicalServerOs(state.status),
            exec: SshExec(client),
          ),
        );
      }
    } else if (transport == ServerTransport.local) {
      unawaited(
        ref.read(pluginServiceProvider).runScheduledLocalProbes(
          container: ref.container,
          serverId: state.spi.id,
          targetOs: resolveCanonicalServerOs(state.status, isLocal: true),
        ),
      );
    }
  }

  SSHClient _adoptConnectedClient(SSHClient client, {bool viaHop = false}) {
    final concurrent = state.client;
    if (concurrent != null && !concurrent.isClosed) {
      client.close();
      return concurrent;
    }
    _setClient(client, viaHop: viaHop);
    _markSshVerified();
    return client;
  }
  void _setFailedState(ServerStatus status);
  void _disconnectStatusSession(String serverId);
  Future<CommandExec> ensureScriptExec({VoidCallback? onSshDial, bool unattended = false});
}

/// Result of attempting a single transport during [_refreshStatus].
sealed class _RefreshOutcome {
  const _RefreshOutcome();
}

final class _RefreshSucceeded extends _RefreshOutcome {
  const _RefreshSucceeded();
}

/// The refresh ended without failing the server — superseded by an edit or
/// disconnect, kept as stale status by `keepStatusWhenErr`, or a live SSH
/// session whose status command timed out while keep-alive still answered.
final class _RefreshStopped extends _RefreshOutcome {
  const _RefreshStopped();
}

/// A transport failed to refresh status. Deferred to [_refreshStatus] so a
/// dual-transport server tries its fallback before incrementing [TryLimiter]
/// or transitioning to [ServerConn.failed].
final class _RefreshFailed extends _RefreshOutcome {
  const _RefreshFailed({
    required this.err,
    this.cause,
    this.stack,
    this.countAttempt = true,
    this.closeClient = false,
    this.failedClient,
    this.removeSession = false,
    this.logMessage,
  });

  final Err err;
  final Object? cause;
  final StackTrace? stack;
  final bool countAttempt;
  final bool closeClient;

  /// The specific SSH client instance this failure observed, when any. Used so
  /// cleanup only closes that client and never kills a replacement client that
  /// another caller (e.g. `ensureShellClient`) connected concurrently.
  final SSHClient? failedClient;
  final bool removeSession;
  final String? logMessage;
}

@Riverpod(keepAlive: true)
class ServerNotifier extends _$ServerNotifier
    with
        _ServerCore,
        _ScriptStatus,
        _MonitorStatus,
        _History,
        _LocalStatus,
        _SshStatus {
  ServerNotifier({
    SshClientFactory? sshClientFactory,
    DateTime Function()? clock,
  })  : _customSshClientFactory = sshClientFactory,
        _clock = clock ?? DateTime.now;

  /// How long background polls stay on a working fallback transport before
  /// probing the failed primary again. Avoids paying a full SSH / jump-host
  /// connect timeout on every 3-second poll while the primary is unreachable.
  static const primaryRetryCooldown = Duration(seconds: 60);

  /// Freshness window for skipping redundant SSH keep-alive pings when reusing
  /// an open client for `ensureExec` on a dual-transport server.
  static const sshLivenessWindow = Duration(seconds: 3);

  static const _sshProbeTimeout = Duration(seconds: 2);

  final SshClientFactory? _customSshClientFactory;

  @override
  final DateTime Function() _clock;
  DateTime? _primaryCooldownUntil;
  DateTime? _sshVerifiedAt;
  bool _deleted = false;

  /// Whether this server has been removed from [serversProvider] while its
  /// provider remained alive for active watchers.
  bool get isDeleted => _deleted;

  @override
  void _markSshVerified() => _sshVerifiedAt = _clock();

  bool _isSshRecentlyVerified() {
    final at = _sshVerifiedAt;
    return at != null && _clock().difference(at) < sshLivenessWindow;
  }

  @override
  Future<({SSHClient client, bool alreadyAuthenticated, ServerRoute? route, Node? destination})>
  _dialSshForServer(
    Spi spi, {
    required Duration timeout,
    SSHKeyboardInteractiveHandler? onKeyboardInteractive,
    NonInteractiveSsh? unattended,
    bool? allowBrowserAuth,
  }) async {
    if (_customSshClientFactory case final custom?) {
      final client = await custom(
        spi,
        timeout: timeout,
        onKeyboardInteractive: onKeyboardInteractive,
        unattended: unattended,
      );
      return (
        client: client,
        alreadyAuthenticated: false,
        route: null,
        destination: null,
      );
    }
    final conn = await RouteDialService.dialSsh(
      spi,
      preferNodeId: state.activeRouteNodeId,
      timeout: timeout,
      onKeyboardInteractive: onKeyboardInteractive,
      unattended: unattended,
      allowBrowserAuth: allowBrowserAuth,
    );
    return (
      client: conn.client,
      alreadyAuthenticated: true,
      route: conn.route,
      destination: conn.destination,
    );
  }

  @override
  int _operationGeneration = 0;

  /// The SSH client this notifier owns, kept beside [state].
  ///
  /// The dispose listener cannot close it through [state]: it runs while the
  /// element is being invalidated, and reading the state then rebuilds the
  /// provider — a rebuild whose result no longer carries this client, so the
  /// connection was left open. Every path that installs or drops a client keeps
  /// this in step with [ServerState.client].
  SSHClient? _client;

  int _cachedTimeout = 5;

  @override
  ServerState build(String serverId) {
    ref.onDispose(() {
      // Supersedes whatever is in flight, so it ends at its next
      // [_isRefreshCurrent] — which compares this before reading `state`,
      // and reading `state` after disposal throws.
      _operationGeneration++;
      unawaited(_disposePersistentShell());
      _closeMonitorSource();
      try {
        _client?.close();
      } catch (_) {}
    });

    // Cache timeout in memory; the DB read per poll is replaced by this.
    _cachedTimeout = Stores.setting.timeout.fetch();
    final timeoutListenable = Stores.setting.timeout.listenable();
    void timeoutListener() {
      _cachedTimeout = Stores.setting.timeout.fetch();
    }

    timeoutListenable.addListener(timeoutListener);
    ref.onDispose(() => timeoutListenable.removeListener(timeoutListener));

    final serverNotifier = ref.read(serversProvider);
    final spi = serverNotifier.servers[serverId];
    if (spi == null) {
      // The server is gone — deleted, or removed by a sync pull — while this
      // notifier was still alive and something was still watching it. Riverpod
      // refreshes an *active* element after an invalidation, so the delete path
      // cannot avoid this rebuild; throwing here turned deleting a server into
      // an unhandled error and left this provider stuck in an error state for
      // every watcher still on screen.
      //
      // Keep what it last had instead: the record's readings, marked
      // disconnected. Nothing polls it again — `refresh` walks the servers that
      // still exist — and a restore that reuses the id is picked up by the
      // lookup above on the next rebuild.
      final last = stateOrNull;
      if (last == null) {
        throw StateError('Server $serverId not found');
      }
      _deleted = true;
      _watchServerInventory(serverId);
      return last.copyWith(
        conn: ServerConn.disconnected,
        client: null,
        clientViaHop: false,
        latencyMs: null,
        activeTransport: null,
        activeRouteNodeId: null,
        activeRouteHasVia: false,
      );
    }

    _deleted = false;
    _lastRouteSignature = SpiRouteQuery.routeSignatureOf(spi);
    _watchServerInventory(serverId);
    return ServerState(spi: spi, status: InitStatus.status);
  }

  String? _lastRouteSignature;

  void _watchServerInventory(String serverId) {
    ref.listen(serversProvider, (prev, next) {
      final prevSpi = prev?.servers[serverId];
      final nextSpi = next.servers[serverId];
      if (nextSpi == null) {
        if (prevSpi != null) {
          _deleted = true;
          closeConnection();
          ref.invalidateSelf();
        }
        return;
      }
      if (prevSpi != nextSpi || prev?.routeRevision != next.routeRevision) {
        updateSpi(nextSpi);
      }
    });
  }

  @override
  void _disconnectStatusSession(String serverId) {
    final sessionId = TermSessionManager.statusSessionId(serverId);
    if (!ref.mounted ||
        !ref.read(serversProvider).servers.containsKey(serverId)) {
      TermSessionManager.remove(sessionId);
      return;
    }
    closeConnection();
    ref.read(serversProvider.notifier).markManualDisconnected(serverId);
    TermSessionManager.remove(sessionId);
  }

  @override
  Duration get _timeout =>
      Duration(seconds: _cachedTimeout <= 0 ? 5 : _cachedTimeout);

  @override
  void updateConnection(ServerConn conn) {
    state = state.copyWith(conn: conn);
  }

  /// Update server status.
  ///
  /// [latency] rides along rather than being published on its own: a status
  /// and the time it took to fetch are one answer, and two assignments to
  /// [state] are two rebuilds of every card watching this server. It carries
  /// the transport that took it, published as [ServerState.activeTransport]
  /// in the same update, so a sample taken over the fallback is never shown
  /// under the primary's badge while the refresh is still finishing.
  /// Null leaves the previous pair alone — most callers here are clearing an
  /// error rather than reporting a read.
  ///
  /// A [status] carrying an error drops it instead, whatever was passed. A
  /// read that errored is not a reading, and the paths that report one are not
  /// the paths that clear the connection: a status read that timed out leaves
  /// the session up, so nothing else was going to, and the last good figure
  /// sat in the About card beside the error that replaced it.
  @override
  void updateStatus(
    ServerStatus status, {
    StatusLatency? latency,
    bool publishMetrics = false,
  }) {
    final sample = status.err != null ? null : latency;
    final transport = sample?.transport ?? state.activeTransport;
    final same = transport == state.activeTransport;
    state = state.copyWith(
      status: status,
      latencyMs: status.err != null ? null : (sample?.ms ?? state.latencyMs),
      activeTransport: transport,
      // A route recorded for the other transport describes none of this one.
      activeRouteNodeId: same ? state.activeRouteNodeId : null,
      activeRouteHasVia:
          sample != null &&
              transport == ServerTransport.ssh &&
              state.client != null
          ? state.clientViaHop
          : (same && state.activeRouteHasVia),
    );
    _rememberDist(status);
    if (publishMetrics) {
      publishCoreServerMetrics(
        ref,
        state.spi.id,
        status,
        serverName: state.spi.name,
        isLocal: transport == ServerTransport.local,
      );
    }
  }

  /// Files what this poll said the machine is running.
  ///
  /// Here rather than in the parser, because this is the one place that knows
  /// *which server* a status belongs to. Written on every poll but only
  /// reaches the database when the answer changed, so a server polled every
  /// few seconds writes once and then never again.
  ///
  /// The reading is what lets a row draw the right mark without a live status
  /// — the pickers, the known-hosts page and the order page all hold only an
  /// id. See [ServerDistStore].
  void _rememberDist(ServerStatus status) {
    final dist = status.dist;
    if (dist == null) return;
    try {
      Stores.serverDist.put(state.spi.id, dist);
    } catch (e, s) {
      // A cache, so a failure to write one is not a failure to poll: the row
      // draws the neutral mark and the next poll tries again.
      Loggers.app.warning('Caching the distribution of ${state.spi.name}', e, s);
    }
  }

  @override
  ServerStatus _copyStatus(
    ServerStatus source, {
    Err? err,
    bool setErr = false,
    SystemType? system,
  }) {
    final status = ServerStatus(
      cpu: Cpus.copy(source.cpu),
      mem: source.mem,
      disk: source.disk.toList(),
      tcp: source.tcp,
      netSpeed: NetSpeed.copy(source.netSpeed),
      swap: source.swap,
      temps: Temperatures.copy(source.temps),
      system: system ?? source.system,
      diskIO: DiskIO.copy(source.diskIO),
      lastSampleAt: source.lastSampleAt,
      err: setErr ? err : source.err,
      // Shared, unlike the rolling values above. It is append-only, so a
      // reader never sees it torn, and copying three hundred samples across
      // ten series every refresh would buy nothing.
      history: source.history,
    );
    status.diskUsage = source.diskUsage;
    status.blockDevices = source.blockDevices;
    status.swapAreas = source.swapAreas;
    status.osId = source.osId;
    status.osIdLike = source.osIdLike;
    // Carried, for the reason the mappers do not clear it: it refreshes on the
    // extended cadence, so most rebuilds of this object happen on a poll that
    // said nothing about addresses.
    status.ips = source.ips;
    status.loadAvg = source.loadAvg;
    status.cpuFreqMhz = source.cpuFreqMhz;
    status.kernel = source.kernel;
    status.arch = source.arch;
    status.topProcs = source.topProcs;
    status.procSample = source.procSample;
    status.tcpStates = source.tcpStates;
    status.ifaceAddrs = source.ifaceAddrs;
    status.ifaceSpeeds = source.ifaceSpeeds;
    status.more.addAll(source.more);
    // Carried like `more`: a section that failed stays failed until the pass
    // that parses it again clears it, and most passes touch only some of them.
    status.sectionErrs.addAll(source.sectionErrs);
    status.customCmds.addAll(source.customCmds);
    return status;
  }

  @override
  void _setClient(SSHClient? client, {bool viaHop = false}) {
    if (!identical(state.client, client)) {
      unawaited(_disposePersistentShell());
      _usePersistentShellForStatus = true;
      _systemDetected = false;
      // A different connection may be to a machine that has been rebooted
      // since, and a reboot takes `/tmp` — where the script lives — with it.
      // The next refresh re-runs the extended function against the new script.
      _forgetInstalledScript(extended: true);
    }
    _client = client;
    state = state.copyWith(
      client: client,
      clientViaHop: client != null && viaHop,
    );
  }

  /// The record behind this server was edited.
  ///
  /// Editing is one code path for every field a server has, and most of them
  /// say nothing about the connection or about what runs over it. Dropping the
  /// client here regardless is what made adding a tag — or renaming a server,
  /// or turning off auto-connect — cost the session: the connection went, and
  /// [ServersNotifier.updateServer] then declined to reconnect, because by its
  /// own reckoning nothing had happened that called for one.
  void updateSpi(Spi spi) {
    _deleted = false;
    final old = state.spi;
    final nextSig = SpiRouteQuery.routeSignatureOf(spi);
    final reconnect =
        spi.id != old.id ||
        spi.dialMode != old.dialMode ||
        !listEquals(spi.routes, old.routes) ||
        (_lastRouteSignature != null && nextSig != _lastRouteSignature);
    _lastRouteSignature = nextSig;
    // What was written to the machine and what was read back from it. Both are
    // about the commands rather than the connection — the script directory and
    // the custom commands in it, and the extended output cached for five
    // minutes, which an edited address may have made another machine's.
    final rewrite =
        reconnect ||
        spi.custom != old.custom ||
        spi.customSystemType != old.customSystemType ||
        !listEquals(spi.disabledCmdTypes, old.disabledCmdTypes);

    if (rewrite) _forgetInstalledScript(extended: true);
    // An override, or one taken away, is a different answer to detection.
    if (spi.customSystemType != old.customSystemType) _systemDetected = false;

    if (!reconnect) {
      state = state.copyWith(spi: spi);
      // Installed now, not eventually. Clearing the flag is enough while the
      // server is between connections — the next one writes the script on its
      // way up — but on a connection that is staying open nothing else asks:
      // the install runs once, when the connection is made, and the status
      // poll after it just runs what is already there. So an edited command
      // would not take effect until the next reconnect.
      //
      // Not awaited and not fatal: the edit is saved either way, and the
      // failure a write can hit here is the one `ensureScriptExec` already
      // reports on the pages that call it.
      if (rewrite && state.client != null) {
        unawaited(() async {
          try {
            await ensureScriptExec();
          } catch (e, st) {
            Loggers.app.warning('Reinstalling script for ${spi.name}', e, st);
          }
        }());
      }
      return;
    }

    _operationGeneration++;
    _primaryCooldownUntil = null;
    _sshVerifiedAt = null;
    unawaited(_disposePersistentShell());
    _closeMonitorSource();
    state.client?.close();
    _client = null;
    _usePersistentShellForStatus = true;
    state = state.copyWith(
      spi: spi,
      client: null,
      clientViaHop: false,
      conn: ServerConn.disconnected,
      // The edit may have pointed this server at another machine entirely.
      latencyMs: null,
      activeTransport: null,
      activeRouteNodeId: null,
      activeRouteHasVia: false,
      // Including at another agent, whose retention and oldest reading are
      // not this one's. Kept, they decide which windows the range picker
      // offers until the next capabilities fetch lands.
      agentAccess: null,
      agentVersion: null,
      agentCapabilities: null,
    );
  }

  /// Publishes [caps] fetched outside the status poller (for example by a
  /// terminal or file browser fallback) when [spi] is still current.
  void recordAgentCapabilities(Spi spi, MonitorCapabilities caps) {
    if (!ref.mounted || state.spi != spi) return;
    _lastCapabilitiesAt = _clock();
    state = state.copyWith(
      agentAccess: caps.access,
      agentVersion: caps.version,
      agentCapabilities: caps,
    );
    final platform = caps.platform;
    if (platform != null && state.status.system != platform) {
      _forgetInstalledScript(extended: false);
      updateStatus(_copyStatus(state.status, system: platform));
    }
  }

  /// Records a transport chosen outside the status poller (such as a file
  /// browser or terminal failover) so sibling features and transfer refs
  /// follow the same active transport without re-hitting a dead primary.
  ///
  /// [primaryFailed] indicates the caller just observed the configured primary
  /// fail before falling back. A success on the already-active fallback without
  /// re-trying the primary leaves an expired cooldown untouched so a recovered
  /// primary is probed on the next refresh.
  void recordActiveTransport(
    Spi spi,
    ServerTransport transport, {
    bool primaryFailed = false,
  }) {
    if (!ref.mounted || state.spi != spi) return;
    final primary = SpiRouteQuery.primaryTransportOf(spi);
    final fallback = SpiRouteQuery.fallbackTransportOf(spi);
    if (fallback != null && transport == fallback) {
      final now = _clock();
      final until = _primaryCooldownUntil;
      final enteringFallback = state.activeTransport != fallback;
      if (primaryFailed ||
          (enteringFallback && (until == null || !now.isBefore(until)))) {
        _primaryCooldownUntil = now.add(primaryRetryCooldown);
      }
    } else if (transport == primary) {
      _primaryCooldownUntil = null;
    }
    if (state.activeTransport != transport) {
      // Clear latencyMs when switching transports: SSH script timing and
      // Monitor HTTP timing are not interchangeable and must not be paired
      // with the other transport's badge, nor its route.
      state = state.copyWith(
        activeTransport: transport,
        latencyMs: null,
        activeRouteNodeId: null,
        activeRouteHasVia: false,
      );
    }
  }

  /// Records the winning [route] and [destination] from a route-layer dial so
  /// subsequent operations stick to the working route, label it by destination
  /// kind (marked when it has a `via`), and apply primary retry cooldown when
  /// a lower-priority route won (#2107).
  @override
  void recordActiveRoute(
    Spi spi,
    ServerRoute route,
    Node destination, {
    bool primaryFailed = false,
  }) {
    if (!ref.mounted || state.spi != spi) return;
    final transport = switch (destination.kind) {
      NodeKind.monitor => ServerTransport.monitorHttp,
      NodeKind.local => ServerTransport.local,
      _ => ServerTransport.ssh,
    };
    final firstEnabledId =
        spi.routes.where((r) => r.enabled).firstOrNull?.nodeId;
    final isPrimaryRoute =
        firstEnabledId == null || route.nodeId == firstEnabledId;
    if (!isPrimaryRoute) {
      final now = _clock();
      final until = _primaryCooldownUntil;
      final enteringFallback = state.activeRouteNodeId != route.nodeId;
      if (primaryFailed ||
          (enteringFallback && (until == null || !now.isBefore(until)))) {
        _primaryCooldownUntil = now.add(primaryRetryCooldown);
      }
    } else {
      _primaryCooldownUntil = null;
    }
    final hasVia = destination.via != null;
    final switchingTransport = state.activeTransport != transport;
    if (switchingTransport ||
        state.activeRouteNodeId != route.nodeId ||
        state.activeRouteHasVia != hasVia) {
      state = state.copyWith(
        activeTransport: transport,
        activeRouteNodeId: route.nodeId,
        activeRouteHasVia: hasVia,
        latencyMs: switchingTransport ? null : state.latencyMs,
      );
    }
  }

  /// Clears active-route stickiness and primary cooldown on a device network
  /// change so the next dial plans again from the top of `spi.routes` (#2107).
  void onNetworkChanged() {
    if (!ref.mounted) return;
    _primaryCooldownUntil = null;
    if (state.activeTransport != null ||
        state.activeRouteNodeId != null ||
        state.activeRouteHasVia) {
      state = state.copyWith(
        activeTransport: null,
        activeRouteNodeId: null,
        activeRouteHasVia: false,
      );
    }
  }

  void _closeMonitorSource() {
    _openingMonitorSource = null;
    _openingMonitorRoutes = null;
    _openingMonitorDigest = null;
    _monitorSource?.close();
    _monitorSource = null;
    _lastCapabilitiesAt = null;
  }

  void _closeCurrentClient({SSHClient? onlyIf}) {
    final client = state.client;
    if (onlyIf != null && !identical(client, onlyIf)) return;
    _sshVerifiedAt = null;
    unawaited(_disposePersistentShell());
    _forgetInstalledScript(extended: false);
    if (client == null) return;
    client.close();
    _client = null;
    state = state.copyWith(client: null, clientViaHop: false);
  }

  @override
  void _setFailedState(
    ServerStatus status, {
    bool closeClient = false,
    SSHClient? onlyCloseClient,
  }) {
    final client = state.client;
    final shouldClose =
        closeClient &&
        (onlyCloseClient == null || identical(client, onlyCloseClient));
    unawaited(_disposePersistentShell());
    // A server that went away may come back without what was on it: a reboot
    // clears `/tmp`, where the script lives by default.
    _forgetInstalledScript(extended: false);
    if (shouldClose) {
      _sshVerifiedAt = null;
      client?.close();
      _client = null;
    }
    state = state.copyWith(
      status: status,
      client: shouldClose ? null : client,
      clientViaHop: shouldClose ? false : state.clientViaHop,
      conn: ServerConn.failed,
      latencyMs: null,
      activeTransport: null,
      activeRouteNodeId: null,
      activeRouteHasVia: false,
    );
  }

  void closeConnection() {
    _operationGeneration++;
    _primaryCooldownUntil = null;
    _sshVerifiedAt = null;
    unawaited(_disposePersistentShell());
    _closeMonitorSource();
    state.client?.close();
    _client = null;
    _forgetInstalledScript(extended: false);
    state = state.copyWith(
      client: null,
      clientViaHop: false,
      conn: ServerConn.disconnected,
      latencyMs: null,
      activeTransport: null,
      activeRouteNodeId: null,
      activeRouteHasVia: false,
    );
  }

  /// The generation of the refresh in flight, or null when there is none.
  ///
  /// Not a bare flag: editing a server bumps the generation, and the refresh
  /// that the edit kicks off must not be dropped because the one it superseded
  /// is still waiting for a socket to time out. That older refresh publishes
  /// nothing — every await re-checks — but it held the flag for the length of
  /// a connect timeout, which is exactly how long someone sat looking at a
  /// server still marked failed after they had fixed its address.
  int? _refreshingOperation;

  /// [interactive] means a person is waiting on this one — the Retry button on
  /// a failed card or on the detail page — as opposed to the poll timer. It
  /// decides both whether keyboard-interactive auth may raise a prompt and
  /// whether the wait is shown before the work starts.
  Future<void> refresh({bool interactive = false}) async {
    final operation = _operationGeneration;
    // Two refreshes of the *same* generation are the overlap worth stopping.
    if (_refreshingOperation == operation) return;

    _refreshingOperation = operation;
    final spi = state.spi;
    if (interactive) {
      TryLimiter.reset(spi.id);
      TryLimiter.reset(_shellTryId);
      _primaryCooldownUntil = null;
    }
    // Alongside the first poll rather than after it: the card in the list
    // draws the same trend as the page, and built up from live samples alone
    // its first point waited for two agent cycles — rates need a pair.
    // Guarded by the retry limiter so an exhausted host does not keep hitting
    // `/metrics/history` while refusing to poll `/metrics`.
    if (TryLimiter.canTry(spi.id)) {
      unawaited(seedHistory());
    }
    try {
      // Somebody pressed Retry, and the first thing they are owed is that it
      // registered. Both paths raise a connecting/loading state of their own,
      // but the monitor path can fail *synchronously* — an address that is not
      // HTTPS is refused by `MonitorHttpClient._addr` before a request goes
      // out — so the attempt began and ended inside one microtask drain and no
      // frame ever carried the loading state. The button appeared dead.
      //
      // Only from a resting state: `finished` refreshing in place must not
      // blink a spinner over the readings it already has.
      if (interactive && state.conn < ServerConn.connecting) {
        updateConnection(ServerConn.connecting);
        // Waited on rather than assumed. Yielding to the microtask queue is
        // not enough — a frame is scheduled on the event queue, and the whole
        // failure would still land before it ran.
        await SchedulerBinding.instance.endOfFrame;
        if (!_isRefreshCurrent(operation, spi)) return;
      }
      await _refreshStatus(interactive: interactive, operation: operation);
    } finally {
      // Only if it is still ours: a newer refresh may have taken over while
      // this one was finding out it had been superseded.
      if (_refreshingOperation == operation) _refreshingOperation = null;
    }
  }

  /// Whether the refresh identified by [operation] is still the current one
  /// and still targets [spi].
  ///
  /// [_refreshingOperation] stops two refreshes of the same generation
  /// overlapping, but nothing stops one that outlives what started it:
  /// editing the server or closing the connection bumps the generation, and
  /// an in-flight refresh that then finishes would publish a status for a
  /// server that no longer exists in that form. Every await in both paths
  /// re-checks this — including the ones a `catch` is reached from, which
  /// skip whatever check follows the await that threw.
  @override
  bool _isRefreshCurrent(int operation, Spi spi) =>
      operation == _operationGeneration && state.spi == spi;

  /// The start every transport's refresh shares: stop at the retry limit,
  /// otherwise clear the previous error. False when the refresh stops here.
  ///
  /// The move to `connecting` stays with each transport, since SSH connects
  /// inside that branch.
  @override
  bool _beginRefresh(Spi spi) {
    if (!TryLimiter.canTry(spi.id)) {
      if (state.conn != ServerConn.failed) {
        updateConnection(ServerConn.failed);
      }
      return false;
    }
    if (state.status.err != null) {
      updateStatus(_copyStatus(state.status, err: null, setErr: true));
    }
    return true;
  }

  bool _inPrimaryCooldown(Spi spi) {
    final until = _primaryCooldownUntil;
    if (until == null || !_clock().isBefore(until)) return false;
    final fallback = SpiRouteQuery.fallbackTransportOf(spi);
    return fallback != null && state.activeTransport == fallback;
  }

  /// [interactive] only reaches the SSH path: it gates prompting the user for
  /// keyboard-interactive auth, which has no counterpart over monitor's HTTP
  /// API (credentials there are configured up front, never prompted for).
  Future<void> _refreshStatus({
    required bool interactive,
    required int operation,
  }) async {
    final spi = state.spi;
    if (SpiRouteQuery.isLocalServer(spi)) {
      await _refreshStatusLocal(interactive: interactive, operation: operation);
      return;
    }
    if (!_beginRefresh(spi)) return;

    final primary = SpiRouteQuery.primaryTransportOf(spi);
    final fallback = SpiRouteQuery.fallbackTransportOf(spi);
    final preferFallback = !interactive && _inPrimaryCooldown(spi);
    final candidates = SpiRouteQuery.orderedTransportsOf(
      spi,
      prefer: preferFallback ? fallback : null,
    );
    final first = candidates.isEmpty ? primary : candidates.first;
    final second = candidates.length > 1 ? candidates[1] : null;
    if (second == null) {
      final outcome = await _tryRefreshTransport(
        first,
        interactive: interactive,
        operation: operation,
        hasFallback: false,
      );
      if (outcome is _RefreshFailed) {
        _commitRefreshFailure(outcome, operation: operation, spi: spi);
      }
      return;
    }

    final firstOutcome = await _tryRefreshTransport(
      first,
      interactive: interactive,
      operation: operation,
      hasFallback: true,
    );
    switch (firstOutcome) {
      case _RefreshSucceeded():
        if (!preferFallback) _primaryCooldownUntil = null;
        return;
      case _RefreshStopped():
        return;
      case _RefreshFailed():
        break;
    }

    if (!ref.mounted || !_isRefreshCurrent(operation, spi)) return;
    if (isTransportFailoverBlocked(firstOutcome.err) ||
        (firstOutcome.cause != null &&
            isTransportFailoverBlocked(firstOutcome.cause!))) {
      _commitRefreshFailure(firstOutcome, operation: operation, spi: spi);
      return;
    }
    if (firstOutcome.closeClient) {
      _closeCurrentClient(onlyIf: firstOutcome.failedClient);
    } else if (first == ServerTransport.ssh) {
      _forgetInstalledScript(extended: false);
    }

    Loggers.app.info(
      'Status refresh over ${first.name} for ${spi.name} failed, '
      'falling back to ${second.name}',
      firstOutcome.cause ?? firstOutcome.err,
      firstOutcome.stack,
    );

    final secondOutcome = await _tryRefreshTransport(
      second,
      interactive: interactive,
      operation: operation,
      hasFallback: true,
    );
    switch (secondOutcome) {
      case _RefreshSucceeded():
        _primaryCooldownUntil = preferFallback
            ? null
            : _clock().add(primaryRetryCooldown);
        return;
      case _RefreshStopped():
        return;
      case _RefreshFailed():
        _primaryCooldownUntil = null;
        if (!ref.mounted || !_isRefreshCurrent(operation, spi)) return;
        // Surface the primary transport's failure so interactiveAuth /
        // passwordChangeRequired and user-ordered diagnostics stay intact,
        // unless the fallback hit an actionable security rejection (such as a
        // Monitor certChanged/certUnconfirmed error) that the user must review.
        final primaryFailure = preferFallback ? secondOutcome : firstOutcome;
        final fallbackFailure = preferFallback ? firstOutcome : secondOutcome;
        final fallbackActionable =
            isTransportFailoverBlocked(fallbackFailure.err) ||
            (fallbackFailure.cause != null &&
                isTransportFailoverBlocked(fallbackFailure.cause!));
        final surfacedFailure = fallbackActionable
            ? fallbackFailure
            : primaryFailure;
        final secondaryFailure = fallbackActionable
            ? primaryFailure
            : fallbackFailure;
        if (secondOutcome.closeClient &&
            !identical(surfacedFailure, secondOutcome)) {
          _closeCurrentClient(onlyIf: secondOutcome.failedClient);
        }
        Loggers.app.warning(
          secondaryFailure.logMessage ??
              'Secondary status refresh for ${spi.name} also failed: '
                  '${secondaryFailure.err.message}',
          secondaryFailure.cause ?? secondaryFailure.err,
          secondaryFailure.stack,
        );
        // When the surfaced failure already closed its dead client before
        // running the fallback, do not repeat closeClient against a replacement
        // client that may have connected concurrently.
        _commitRefreshFailure(
          surfacedFailure,
          operation: operation,
          spi: spi,
          skipCloseClient:
              identical(surfacedFailure, firstOutcome) &&
              firstOutcome.closeClient,
        );
    }
  }

  Future<_RefreshOutcome> _tryRefreshTransport(
    ServerTransport transport, {
    required bool interactive,
    required int operation,
    required bool hasFallback,
  }) => switch (transport) {
    ServerTransport.ssh => _refreshStatusSsh(
      interactive: interactive,
      operation: operation,
      hasFallback: hasFallback,
    ),
    ServerTransport.monitorHttp => _refreshStatusMonitorHttp(operation),
    ServerTransport.local => Future.value(const _RefreshStopped()),
  };

  void _commitRefreshFailure(
    _RefreshFailed failure, {
    required int operation,
    required Spi spi,
    bool skipCloseClient = false,
  }) {
    if (!ref.mounted || !_isRefreshCurrent(operation, spi)) {
      Loggers.app.info('${spi.name}: dropping a superseded failure');
      return;
    }
    if (failure.countAttempt) TryLimiter.inc(spi.id);
    _setFailedState(
      _copyStatus(state.status, err: failure.err, setErr: true),
      closeClient: failure.closeClient && !skipCloseClient,
      onlyCloseClient: failure.failedClient,
    );
    if (failure.removeSession) {
      TermSessionManager.remove(_statusSessionId);
    } else if (!SpiRouteQuery.isLocalServer(spi)) {
      TermSessionManager.updateStatus(
        _statusSessionId,
        TermSessionStatus.disconnected,
      );
    }
    Loggers.app.warning(
      failure.logMessage ?? '${spi.name}: ${failure.err.message}',
      failure.cause ?? failure.err,
      failure.stack,
    );
  }

  /// Retry-limiter key for connecting the shell, kept apart from the one the
  /// status poll uses.
  ///
  /// Opening a shell and polling status are separate failure domains, and a
  /// shell is opened long after the poll that established the server is
  /// reachable. Sharing one key meant a host whose sshd refuses would burn the
  /// limiter and stop the status page from refreshing too.
  @override
  String get _shellTryId => '${state.spi.id}#shell';

  /// Something that can run a command on this server.
  ///
  /// The one place that decides *how* a command reaches a server. Callers —
  /// the process list, services, containers, snippets, power control —
  /// take a [CommandExec] and never learn which transport answered, which is
  /// what keeps a second transport from being a condition inside each of
  /// them.
  ///
  /// A server with only an agent runs its commands through it, never through
  /// sshd: the agent is how that server is reachable at all, and reaching for
  /// SSH would mean asking for credentials the user chose not to give this
  /// app. A server carrying both falls through to the other on failure.
  ///
  /// Throws whatever the transport throws when it cannot be reached.
  ///
  /// [onSshDial] runs at the moment this is about to open an SSH connection,
  /// and is how a caller that has somewhere to show one finds out — which
  /// transport *leads* does not answer that, because a server carrying both
  /// falls through to sshd when the agent does not reply. Not called when a
  /// client is already open, since nothing is dialled and nothing prompts.
  Future<CommandExec> ensureExec({VoidCallback? onSshDial}) => _ensureExec(onSshDial: onSshDial);

  Future<CommandExec> ensureUnattendedExec() => _ensureExec(unattended: NonInteractiveSsh());

  Future<CommandExec> _ensureExec({VoidCallback? onSshDial, NonInteractiveSsh? unattended}) async {
    final gen = _operationGeneration;
    final spi = state.spi;
    final primary = SpiRouteQuery.primaryTransportOf(spi);
    final fallback = SpiRouteQuery.fallbackTransportOf(spi);
    final candidates = SpiRouteQuery.orderedTransportsOf(
      spi,
      prefer: _inPrimaryCooldown(spi) ? fallback : null,
    );
    if (candidates.isEmpty) {
      candidates.add(primary);
    }

    void checkCurrent() {
      if (!ref.mounted || !_isRefreshCurrent(gen, spi)) {
        throw const ServerChangedConcurrently();
      }
    }

    final result = await tryServerTransports<CommandExec>(
      candidates,
      logContext: 'Exec for ${spi.name}',
      shouldFallback: (_) {
        checkCurrent();
        return true;
      },
      run: (transport, {required hasNext}) async {
        final exec = await _execOver(
          transport,
          spi: spi,
          gen: gen,
          onSshDial: onSshDial,
          unattended: unattended,
          // Probe every candidate on a dual-transport server (including the
          // final fallback) so a dead agent or half-open SSH client fails here
          // instead of being published as the active transport. Keep the lazy
          // Monitor-only path when Monitor is the sole candidate.
          probe: hasNext || candidates.length > 1,
        );
        checkCurrent();
        return exec;
      },
      onSuccess: (transport, _) {
        if (candidates.length > 1) {
          final primaryFailed =
              fallback != null &&
              transport == fallback &&
              candidates.first == primary;
          recordActiveTransport(
            spi,
            transport,
            primaryFailed: primaryFailed,
          );
        }
      },
    );
    return result.value;
  }

  Future<CommandExec> _execOver(
    ServerTransport transport, {
    required Spi spi,
    required int gen,
    bool probe = false,
    NonInteractiveSsh? unattended,
    VoidCallback? onSshDial,
  }) async {
    switch (transport) {
      case ServerTransport.ssh:
        final existing = state.client;
        if (probe &&
            existing != null &&
            !existing.isClosed &&
            !_isSshRecentlyVerified()) {
          final alive = await _answersPing(
            existing,
            timeout: _timeout < _sshProbeTimeout ? _timeout : _sshProbeTimeout,
          );
          if (!ref.mounted || !_isRefreshCurrent(gen, spi)) {
            throw const ServerChangedConcurrently();
          }
          if (identical(state.client, existing)) {
            if (alive) {
              _markSshVerified();
            } else {
              Loggers.app.info(
                'Existing SSH client for ${spi.name} failed keep-alive probe; reconnecting',
              );
              _closeCurrentClient();
            }
          }
        }
        return SshExec(
          unattended == null
              ? await ensureShellClient(onSshDial: onSshDial)
              : await _ensureShellClient(unattended: unattended),
          sudoPassword: () => SudoPassword.known(spi.id),
        );
      case ServerTransport.monitorHttp:
        if (!ref.mounted || !_isRefreshCurrent(gen, spi)) {
          throw const ServerChangedConcurrently();
        }
        final source = await _ensureMonitorSource(spi);
        if (!ref.mounted || !_isRefreshCurrent(gen, spi)) {
          throw const ServerChangedConcurrently();
        }
        // A GET the agent answers only to an authenticated caller, so it
        // covers both halves of "can this reach the machine": the agent is up,
        // the login still works, and the agent actually grants remote access.
        // Never the caller's command — that is what must not be attempted twice.
        if (probe) {
          final caps = await source.capabilities();
          if (!ref.mounted || !_isRefreshCurrent(gen, spi)) {
            throw const ServerChangedConcurrently();
          }
          recordAgentCapabilities(spi, caps);
          if (!caps.access.ok) {
            throw const MonitorHttpErr(
              type: MonitorHttpErrType.notGranted,
              message: 'Monitor agent refused remote access',
            );
          }
          _recordWinningMonitorRoute(spi, source);
        }
        return source.exec;
      case ServerTransport.local:
        if (!LocalServer.isSupported) {
          throw const LocalServerErr(type: LocalServerErrType.unsupported);
        }
        return LocalServer.exec();
    }
  }

  bool isExecCurrent(CommandExec exec, Spi spi) {
    if (state.spi != spi) return false;
    if (exec is SshExec) {
      return identical(state.client, exec.client) && !exec.client.isClosed;
    }
    if (exec is MonitorExec) {
      final currentExec = _monitorSource?.exec;
      return currentExec is MonitorExec &&
          identical(currentExec.client, exec.client);
    }
    // Nothing is held open, so the only way one stops being current is the
    // server stopping being this device — which the check above already saw.
    if (exec is ProcessExec) return SpiRouteQuery.isLocalServer(spi);
    return false;
  }

  /// A [CommandExec] with the generated script present on the server.
  ///
  /// What the process list wants, rather than plain [ensureExec]: it runs one
  /// of the script's functions, and the script only gets there because
  /// something put it there. The SSH status flow writes it while fetching and
  /// says so through [_scriptWritten]; a monitor server's status arrives as
  /// JSON and never touches the machine, so nothing has written it yet.
  ///
  /// Asked of the flag rather than of the transport: an SSH client can exist
  /// without a status fetch ever having run — the SFTP button and the AI agent
  /// tool both open one — and assuming otherwise runs a script that is not
  /// there.
  ///
  /// Throws a [ScriptErr] when the script cannot be written, since the
  /// alternative is a page reporting an empty list on a server that has plenty
  /// of processes. [onSshDial] as for [ensureExec].
  ///
  /// [unattended]: connecting asks the person nothing, as
  /// [ensureUnattendedExec].
  @override
  Future<CommandExec> ensureScriptExec({VoidCallback? onSshDial, bool unattended = false}) async {
    // Before the connect: a server edited or reconnected while it is pending
    // must not have this one's script written for it.
    final gen = _operationGeneration;
    final origSpi = state.spi;
    final exec = unattended ? await ensureUnattendedExec() : await ensureExec(onSshDial: onSshDial);
    if (!ref.mounted || !_isRefreshCurrent(gen, origSpi)) {
      throw const ServerChangedConcurrently();
    }
    if (_scriptWritten) return exec;

    final system = origSpi.customSystemType ?? state.status.system;
    final result = await exec.run(
      ShellFuncManager.installPayload(
        ShellFuncManager.allScript(
          systemType: system,
          disabledCmdTypes: origSpi.disabledCmdTypes,
        ),
        systemType: system,
      ),
      // The same shape the SSH path uses: the install command reads the script
      // on stdin, so its content never has to survive shell quoting.
      entry: ShellFuncManager.getInstallShellCmd(
        origSpi.id,
        systemType: system,
        customDir: origSpi.custom?.scriptDir,
      ),
    );
    if (!result.succeeded) {
      // The same fallback the SSH path takes: the default directory may be
      // read-only or mounted `noexec`, and the next attempt should try the
      // other one rather than the one that just failed. Skipped when the user
      // named a directory — that one is their decision, not ours to move.
      if (ref.mounted && _isRefreshCurrent(gen, origSpi) && origSpi.custom?.scriptDir == null) {
        ShellFuncManager.switchScriptDir(origSpi.id, systemType: system);
      }
      throw ScriptErr(
        type: ScriptErrType.writeScript,
        message: 'Write script to ${origSpi.name}: ${result.combined}',
      );
    }
    if (ref.mounted && _isRefreshCurrent(gen, origSpi)) {
      _scriptSystem = system;
    }
    return exec;
  }

  /// The [SSHClient] for this server, connecting on first use.
  ///
  /// The SSH path already holds a client from its connect-and-fetch flow, so
  /// this returns that one.
  ///
  /// Throws [SSHErr] when the server has no SSH configuration, or when the
  /// retry limiter has given up on it.
  ///
  /// Throws [ServerChangedConcurrently] when the server is edited or
  /// disconnected while the connection is being established.
  Future<SSHClient> ensureShellClient({VoidCallback? onSshDial}) =>
      _ensureShellClient(onSshDial: onSshDial);

  Future<SSHClient> _ensureShellClient({
    VoidCallback? onSshDial,
    NonInteractiveSsh? unattended,
  }) async {
    final existing = state.client;
    if (existing != null && !existing.isClosed) return existing;

    final spi = state.spi;
    final gen = _operationGeneration;
    final origSpi = spi;
    if (!SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh)) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'No SSH credential configured for ${spi.name}',
      );
    }
    if (!TryLimiter.canTry(_shellTryId)) {
      throw SSHErr(
        type: SSHErrType.connect,
        message: 'Reconnect limit reached for ${spi.name}',
      );
    }

    // Past the early return and the try limiter, so this fires exactly when a
    // connection is going to be made — which is what raises the host key and
    // keyboard-interactive prompts, and so what a caller wanting to show them
    // somewhere is waiting for.
    onSshDial?.call();

    // Held so the `catch` can close it. Authentication is awaited before
    // `_setClient`, so a failure there would otherwise leak a connected client
    // that nothing holds a reference to.
    SSHClient? client;
    var userCancelled = false;
    try {
      final dialed = await _dialSshForServer(
        spi,
        timeout: _timeout,
        unattended: unattended,
        onKeyboardInteractive: (server, request, cancel) =>
            KeyboardInteractiveAuth.handle(
              server,
              request,
              onInteractionRequired: unattended?.decline,
              onCancelled: () => userCancelled = true,
              cancel: cancel,
            ),
      );
      client = dialed.client;
      if (!dialed.alreadyAuthenticated) {
        await client.authenticated;
      }
      // A dismissed prompt ends the attempt even when another method got in.
      if (userCancelled) throw const SshAuthCancelled();
      // Checked after, as every await in the refresh paths already does.
      // Authenticating takes as long as the far side and the user take, and
      // editing the server or disconnecting it bumps the generation — so
      // without this the client that eventually arrived was installed into the
      // state of a server that is now somewhere else, and the next caller ran
      // its commands on the old host.
      if (!_isRefreshCurrent(gen, origSpi)) {
        try {
          client.close();
        } catch (_) {}
        throw const ServerChangedConcurrently();
      }
      TryLimiter.reset(_shellTryId);
      final adopted = _adoptConnectedClient(
        client,
        viaHop: dialed.destination?.via != null,
      );
      // The route is this dial's only when its client is the one kept.
      if (identical(adopted, client) &&
          dialed.route != null &&
          dialed.destination != null) {
        recordActiveRoute(spi, dialed.route!, dialed.destination!);
      }
      return adopted;
    } catch (err, s) {
      // Authentication is awaited before _setClient, so a failure would leak
      // the newly created client if we only close state.client.
      if (client != null) {
        try {
          client.close();
        } catch (_) {}
      }
      final Object e = userCancelled ? const SshAuthCancelled() : err;
      // Not counted when it is this server that moved: the limiter is keyed on
      // an id an edit keeps, so charging a superseded attempt to it would stop
      // the *corrected* server reconnecting. `_failSsh` skips it for the same
      // reason.
      if (!_isRefreshCurrent(gen, origSpi)) {
        Loggers.app.info('Discarded superseded shell connect for ${spi.name}: $e');
        // The person's own answer stays theirs; a failure is the old server's.
        if (e is SSHAuthAbortError ||
            e is SshInteractionRequired ||
            isSshAuthCancelled(e)) {
          Error.throwWithStackTrace(e, s);
        }
        throw const ServerChangedConcurrently();
      }
      // The person's own answer: neither a failed attempt for the limiter nor
      // something another transport answers.
      if (isSshAuthCancelled(e)) Error.throwWithStackTrace(e, s);
      // A question only the person can answer is not a failed attempt: the
      // limiter would otherwise lock them out of their own server.
      if (e is SshInteractionRequired || unattended?.needsUser == true) {
        throw SshInteractionRequired();
      }
      TryLimiter.inc(_shellTryId);
      Loggers.app.warning('Connect shell for ${spi.name}', e, s);
      Error.throwWithStackTrace(e, s);
    }
  }
}

extension IndividualServerStateExtension on ServerState {
  bool get canViewDetails => conn == ServerConn.finished;

  String get id => spi.id;
}
