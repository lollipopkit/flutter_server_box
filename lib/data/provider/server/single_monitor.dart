part of 'single.dart';

/// Status from a `monitor` agent's HTTP API.
mixin _MonitorStatus on _ScriptStatus {
  /// The agent's source, cached: it owns a `Dio` session and a login token,
  /// so reusing it across refreshes avoids re-authenticating. Rebuilt when the
  /// agent's connection config changes. SSH and local read through a
  /// [ScriptDataSource] made per refresh, as what it reads through is this
  /// notifier's.
  MonitorHttpDataSource? _monitorSource;

  /// How often a connected monitor agent's `/capabilities` is re-queried.
  ///
  /// Capabilities describe agent permissions, version, and platform — config
  /// that rarely changes. Querying on every 3s metrics poll doubled monitor
  /// HTTP traffic and triggered a second full `ServerState` emission per tick.
  static const _capabilitiesRefreshInterval = Duration(minutes: 2);

  DateTime? _lastCapabilitiesAt;

  /// Whether [spi] has Monitor routes that require route-layer dialing
  /// (multiple Monitor routes or any Monitor route traversing a `via` hop).
  bool _usesRouteMonitorDial(Spi spi) {
    if (spi.routes.isEmpty || !getIt.isRegistered<NodeStore>()) return false;
    var monitorCount = 0;
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final n = Stores.node.fetchOne(r.nodeId);
      if (n is! MonitorNode) continue;
      monitorCount++;
      if (n.via != null || monitorCount > 1) return true;
    }
    return false;
  }

  /// Resolves the live [MonitorHttpDataSource] for [credential], dialing via
  /// [RouteDialService.dialSpi] when [credential.spi] uses multi-URL or
  /// via-hop Monitor routes so `MonitorHttpClient.transportOpener` and route
  /// racing/failover are used (#2107).
  Future<MonitorHttpDataSource> _ensureMonitorSource(
    ServerConnectCredentialMonitorHttp credential,
  ) async {
    final existing = _monitorSource;
    if (existing != null && existing.matches(credential)) return existing;
    existing?.close();
    _monitorSource = null;
    _lastCapabilitiesAt = null;
    if (_usesRouteMonitorDial(credential.spi)) {
      try {
        final result = await RouteDialService.dialSpi(
          credential.spi,
          allowed: const {NodeKind.monitor},
          preferNodeId: state.activeRouteNodeId,
          timeout: _timeout,
        );
        final conn = result.connection as MonitorConnection;
        final src = MonitorHttpDataSource.fromConnection(
          conn,
          credential: credential,
        );
        _monitorSource = src;
        return src;
      } on RouteDialException catch (e) {
        Error.throwWithStackTrace(e.primaryError, e.primaryStackTrace);
      }
    }
    return _monitorSource = MonitorHttpDataSource(credential);
  }

  /// Publishes the active Monitor route after a successful status poll or exec.
  void _recordWinningMonitorRoute(Spi spi, MonitorHttpDataSource source) {
    if (source.routeConnection case final conn?) {
      recordActiveRoute(spi, conn.route, conn.destination);
      return;
    }
    if (spi.routes.isEmpty || !getIt.isRegistered<NodeStore>()) return;
    for (final r in spi.routes) {
      if (!r.enabled) continue;
      final n = Stores.node.fetchOne(r.nodeId);
      if (n is MonitorNode) {
        recordActiveRoute(spi, r, n);
        return;
      }
    }
  }

  /// Status polling via a `monitor` instance's HTTP API (see `Spi.monitorHttp`).
  ///
  /// Returns [_RefreshFailed] on error so [_refreshStatus] can fall back to the
  /// server's other configured transport before counting a retry failure.
  Future<_RefreshOutcome> _refreshStatusMonitorHttp(
    MonitorHttpCredential monitor,
    int operation,
  ) async {
    final spi = state.spi;
    final sid = spi.id;

    if (state.conn != ServerConn.finished) {
      updateConnection(ServerConn.loading);
    }

    try {
      final source = await _ensureMonitorSource(
        ServerConnectCredentialMonitorHttp(spi: spi, monitor: monitor),
      );
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
      final status = await source.fetchStatus(_copyStatus(state.status));
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
      // Timed by the source, which is the only place that can tell the request
      // apart from the mapping it does on the answer. Timed from here it would
      // be the sum of the two, plus — had the stopwatch run past this line —
      // a synchronous SQLite write and a full rebuild pass.
      updateStatus(
        status,
        latency: switch (source.lastRequestMs) {
          final ms? => (ms: ms, transport: ServerTransport.monitorHttp),
          null => null,
        },
      );
      // Alongside the status rather than once at connect: what the agent
      // allows is its own config, which can change under a running app, so we
      // re-check on a slower cadence rather than on every 3s metrics poll.
      final now = _clock();
      final lastCapsAt = _lastCapabilitiesAt;
      final elapsed = lastCapsAt == null ? null : now.difference(lastCapsAt);
      final capsDue =
          state.agentCapabilities == null ||
          elapsed == null ||
          elapsed.isNegative ||
          elapsed >= _capabilitiesRefreshInterval;
      if (capsDue) {
        try {
          final caps = await source.capabilities();
          // The server may have been edited while this was in flight, in which
          // case this answer describes the agent it used to point at — and the
          // platform it reports decides which script gets installed.
          if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
          _lastCapabilitiesAt = _clock();
          if (state.agentAccess != caps.access ||
              state.agentVersion != caps.version ||
              state.agentCapabilities != caps) {
            state = state.copyWith(
              agentAccess: caps.access,
              agentVersion: caps.version,
              agentCapabilities: caps,
            );
          }
          // The agent knows what it is running on. Over SSH this takes a
          // command and its output; here it arrives with the answer the app
          // was already asking for, and it decides which script gets
          // installed on the machine.
          final platform = caps.platform;
          if (platform != null && state.status.system != platform) {
            // The script that was written is the other platform's, and the
            // command about to run it is this platform's.
            _forgetInstalledScript(extended: false);
            updateStatus(_copyStatus(state.status, system: platform));
          }
        } catch (e, s) {
          Loggers.app.warning('Ask ${spi.name} what it allows', e, s);
        }
      }

      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
      _recordWinningMonitorRoute(spi, source);
      _finishRefreshOver(ServerTransport.monitorHttp);
      TryLimiter.reset(sid);
      _registerMonitorSession(spi);
      return const _RefreshSucceeded();
    } catch (e, s) {
      // A failure belongs to the server it was fetched for. Edit a server's
      // address and the poll still running against the old one eventually
      // times out; without this it counted that timeout against the retry
      // limiter and marked the server failed — overwriting the answer the
      // corrected address had already produced, so a fixed server went back
      // to looking broken a few seconds later.
      if (!ref.mounted || !_isRefreshCurrent(operation, spi)) {
        return const _RefreshStopped();
      }
      final err = e is MonitorHttpErr
          ? e
          : MonitorHttpErr(
              type: MonitorHttpErrType.unknown,
              message: e.toString(),
            );
      return _RefreshFailed(
        err: err,
        cause: e,
        stack: s,
        logMessage: 'Get status via monitor for ${spi.name} failed',
      );
    }
  }

  /// Lists the agent's connection with the SSH ones, once it answers.
  void _registerMonitorSession(Spi spi) {
    final id = _statusSessionId;
    if (TermSessionManager.contains(id)) {
      // One address for the row whichever transport answers.
      TermSessionManager.updateStatus(id, TermSessionStatus.connected, title: spi.name, subtitle: spi.displayAddr);
      return;
    }
    TermSessionManager.add(
      id: id,
      title: spi.name,
      subtitle: spi.displayAddr,
      serverId: spi.id,
      startTimeMs: DateTime.now().millisecondsSinceEpoch,
      disconnect: () => _disconnectStatusSession(spi.id),
      status: TermSessionStatus.connected,
      hasTerminal: false,
    );
  }
}
