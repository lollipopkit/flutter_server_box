part of 'single.dart';

/// Status over SSH: connect, install the script, read and apply it.
mixin _SshStatus on _ScriptStatus {
  PersistentShell? _persistentShell;
  bool _usePersistentShellForStatus = true;

  /// Whether the platform was detected over the current client. Per client,
  /// apart from [_scriptSystem]: `ensureScriptExec` may write the script
  /// before any poll has detected what the machine runs.
  bool _systemDetected = false;

  /// Builds a deferred SSH failure outcome, dropping superseded refreshes
  /// before touching any retry counter or connection state.
  _RefreshOutcome _sshFailure(
    SSHErrType type,
    Object? e, {
    StackTrace? stack,
    required int operation,
    required Spi spi,
    bool closeClient = false,
    SSHClient? failedClient,
    bool countAttempt = true,
    bool removeSession = false,
    String? message,
  }) {
    if (!ref.mounted || !_isRefreshCurrent(operation, spi)) {
      Loggers.app.info('SSH ${spi.name}: dropping a superseded failure');
      return const _RefreshStopped();
    }
    final err = SSHErr(type: type, message: message ?? '$e', cause: e);
    return _RefreshFailed(
      err: err,
      cause: e,
      stack: stack,
      closeClient: closeClient,
      failedClient: closeClient ? (failedClient ?? state.client) : null,
      countAttempt: countAttempt,
      removeSession: removeSession,
      logMessage: 'SSH ${spi.name}: ${err.message}',
    );
  }

  /// Whether [client]'s server answers a keep-alive within [timeout].
  Future<bool> _answersPing(SSHClient client, {Duration? timeout}) async {
    if (client.isClosed) return false;
    try {
      await client.ping().timeout(timeout ?? _timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// One SSH refresh: connect and install the script when there is no live
  /// client, then read the status and apply it.
  Future<_RefreshOutcome> _refreshStatusSsh({
    required bool interactive,
    required int operation,
    required bool hasFallback,
  }) async {
    final spi = state.spi;

    if (state.client?.isClosed ?? true) {
      // Keep finished status intact while probing the primary on a
      // dual-transport server so the card does not flicker during cooldown
      // re-probes.
      if (state.conn != ServerConn.finished || !hasFallback) {
        updateConnection(ServerConn.connecting);
      }
      final connectStop = await _connectSsh(
        spi,
        interactive: interactive,
        operation: operation,
      );
      if (connectStop != null) return connectStop;
      if (state.conn != ServerConn.finished) {
        updateConnection(ServerConn.connected);
      }
      TermSessionManager.updateStatus(_statusSessionId, TermSessionStatus.connected);
    } else if (!TermSessionManager.contains(_statusSessionId)) {
      TermSessionManager.add(
        id: _statusSessionId,
        title: spi.name,
        subtitle: SpiRouteQuery.displayAddrOf(spi),
        serverId: spi.id,
        startTimeMs: DateTime.now().millisecondsSinceEpoch,
        disconnect: () => _disconnectStatusSession(spi.id),
        status: TermSessionStatus.connected,
        hasTerminal: false,
      );
    }
    final prepStop = await _prepareScriptSsh(spi, operation: operation);
    if (prepStop != null) return prepStop;

    // Keep finished status to prevent UI from refreshing to loading state
    if (state.conn != ServerConn.finished) {
      updateConnection(ServerConn.loading);
    }

    final read = await _readStatusSsh(spi, operation: operation);
    if (read.stop case final stop?) return stop;
    final applyStop = await _applyStatusSsh(
      spi,
      read.raw,
      latencyMs: read.latencyMs,
      interactive: interactive,
      operation: operation,
    );
    if (applyStop != null) return applyStop;

    if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
    _markSshVerified();
    // A successful refresh leaves the connection ready for the next poll.
    _finishRefreshOver(ServerTransport.ssh);
    TermSessionManager.updateStatus(
      _statusSessionId,
      TermSessionStatus.connected,
      title: spi.name,
      subtitle: SpiRouteQuery.displayAddrOf(spi),
    );
    // Reset retries only after status preparation succeeds.
    TryLimiter.reset(spi.id);
    TryLimiter.reset(_shellTryId);
    return const _RefreshSucceeded();
  }

  static bool _isCloudflareLoginRequired(Object error) => switch (error) {
    CloudflareAccessErr(type: CloudflareAccessErrType.loginRequired) => true,
    SSHErr(:final cause?) => _isCloudflareLoginRequired(cause),
    _ => false,
  };

  /// Wakes [spi] when it has a WOL config, connects, records the attempt and
  /// registers the terminal session. Null when the refresh goes on.
  Future<_RefreshOutcome?> _connectSsh(
    Spi spi, {
    required bool interactive,
    required int operation,
  }) async {
    var keyboardInteractiveRequested = false;
    var userCancelled = false;

    final wol = spi.wolCfg;
    if (wol != null) {
      try {
        await wol.wake();
      } catch (e) {
        Loggers.app.warning('Wake on lan failed', e);
      }
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
    }

    // Two clocks on purpose. [startedAt] is when this happened and is stored
    // as such; [elapsed] is how long it took. Reading the wall clock twice and
    // subtracting gets the second answer wrong whenever the first one moves
    // — an NTP step during a connect is not rare, since a reconnect is what
    // a device does on waking, and it lands in `durationMs` as a negative.
    final startedAt = DateTime.now();
    final elapsed = Stopwatch()..start();
    final preDialClient = state.client;
    SSHClient? client;
    try {
      final dialed = await _dialSshForServer(
        spi,
        timeout: _timeout,
        allowBrowserAuth: interactive,
        onKeyboardInteractive: (server, request, cancel) {
          keyboardInteractiveRequested = true;
          if (!interactive) return null;
          return KeyboardInteractiveAuth.handle(
            server,
            request,
            onCancelled: () => userCancelled = true,
            cancel: cancel,
          );
        },
      );
      client = dialed.client;
      if (!dialed.alreadyAuthenticated) {
        await client.authenticated;
      }
      // A dismissed prompt ends the attempt even when another method got in.
      if (userCancelled) throw const SshAuthCancelled();
      if (!_isRefreshCurrent(operation, spi)) {
        client.close();
        return const _RefreshStopped();
      }
      // The route is this dial's only when its client is the one kept.
      if (identical(
            _adoptConnectedClient(
              client,
              viaHop: dialed.destination?.via != null,
            ),
            client,
          ) &&
          dialed.route != null &&
          dialed.destination != null) {
        recordActiveRoute(spi, dialed.route!, dialed.destination!);
      }

      final spentTime = elapsed.elapsedMilliseconds;
      if (dialed.destination?.via == null) {
        Loggers.app.info('Connected to ${spi.name} in $spentTime ms.');
      } else {
        Loggers.app.info('Jump to ${spi.name} in $spentTime ms.');
      }
      _recordConnection(spi, startedAt, ConnectionResult.success, durationMs: spentTime);
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();

      TermSessionManager.add(
        id: _statusSessionId,
        title: spi.name,
        subtitle: SpiRouteQuery.displayAddrOf(spi),
        serverId: spi.id,
        startTimeMs: startedAt.millisecondsSinceEpoch,
        disconnect: () => _disconnectStatusSession(spi.id),
        status: TermSessionStatus.connecting,
        hasTerminal: false,
      );
      return null;
    } catch (e, s) {
      if (client != null && !identical(state.client, client)) {
        try {
          client.close();
        } catch (_) {}
      }
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
      final cfLoginRequired = _isCloudflareLoginRequired(e);
      final needsPrompt =
          (keyboardInteractiveRequested && !interactive) ||
          (cfLoginRequired && !interactive);
      // The person's answer, not the server's: blocks failover (via the
      // cause) and is not charged to the retry limiter.
      final cancelled = isSshAuthCancelled(e) || userCancelled;

      _recordConnection(
        spi,
        startedAt,
        ConnectionResult.fromError(e),
        durationMs: elapsed.elapsedMilliseconds,
        error: e,
      );
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();

      final errType = needsPrompt
          ? SSHErrType.interactiveAuth
          : cancelled || e is SSHAuthError
          ? SSHErrType.auth
          : SSHErrType.connect;
      // Clear either the client adopted by this dial or a closed pre-dial
      // client that is still current, while never closing a live replacement
      // installed concurrently by ensureShellClient.
      final failedClient = client != null && identical(state.client, client)
          ? client
          : (preDialClient != null &&
                  preDialClient.isClosed &&
                  identical(state.client, preDialClient)
              ? preDialClient
              : null);
      final cause = cancelled ? const SshAuthCancelled() : e;
      final err = cancelled && e is SSHErr
          ? e
          : SSHErr(type: errType, message: e.toString(), cause: cause);
      return _RefreshFailed(
        err: err,
        cause: cause,
        stack: s,
        countAttempt: !needsPrompt && !cancelled,
        closeClient: failedClient != null,
        failedClient: failedClient,
        // Removed, not just marked dead: there is no session to reconnect to
        removeSession: true,
        logMessage: 'Connect to ${spi.name} failed',
      );
    }
  }

  void _recordConnection(
    Spi spi,
    DateTime at,
    ConnectionResult result, {
    required int durationMs,
    Object? error,
  }) {
    try {
      Stores.connectionStats.recordConnection(
        ConnectionStat(
          serverId: spi.id,
          serverName: spi.name,
          timestamp: at,
          result: result,
          errorMessage: error?.toString() ?? '',
          durationMs: durationMs,
        ),
      );
    } catch (e) {
      Loggers.app.warning('Failed to record the connection', e);
    }
  }

  /// Detects the system once per client, then writes the status script and
  /// the custom commands unless they are already there for that system.
  /// Null when the refresh goes on.
  Future<_RefreshOutcome?> _prepareScriptSsh(Spi spi, {required int operation}) async {
    final client = state.client!;
    try {
      if (!_systemDetected) {
        final detected = await SystemDetector.detect(client, spi);
        if (!_isRefreshCurrent(operation, spi) || !identical(state.client, client)) {
          return const _RefreshStopped();
        }
        updateStatus(_copyStatus(state.status, system: detected));
        _systemDetected = true;
      }
      final detectedSystemType = state.status.system;
      if (_scriptSystem == detectedSystemType) return null;

      Loggers.app.info(
        'Writing script for ${spi.name} (${detectedSystemType.name})',
      );

      final scriptPayload = ShellFuncManager.installPayload(
        ShellFuncManager.allScript(
          systemType: detectedSystemType,
          disabledCmdTypes: spi.disabledCmdTypes,
        ),
        systemType: detectedSystemType,
      );
      final writeScriptResult = await SshExec(client).run(
        ShellFuncManager.getInstallShellCmd(
          spi.id,
          systemType: detectedSystemType,
          customDir: spi.custom?.scriptDir,
        ),
        stdin: scriptPayload,
        isWindows: detectedSystemType == SystemType.windows,
        logLabel: 'WriteScript<${spi.name}>',
      );
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();

      if (writeScriptResult.stdout.isNotEmpty) {
        Loggers.app.info(
          'Script write stdout for ${spi.name}: ${writeScriptResult.stdout}',
        );
      }

      if (writeScriptResult.stderr.isNotEmpty) {
        Loggers.app.warning(
          'Script write stderr for ${spi.name}: ${writeScriptResult.stderr}',
        );
      }

      if (!writeScriptResult.succeeded) {
        final serverMsg = _passwordChangeOutput(
          writeScriptResult.stderr,
          writeScriptResult.stdout,
        );
        if (serverMsg != null) {
          return _sshFailure(
            SSHErrType.passwordChangeRequired,
            CommandFailed('script installation', writeScriptResult),
            operation: operation,
            spi: spi,
            closeClient: true,
            failedClient: client,
            countAttempt: false,
            message: serverMsg,
          );
        }
        if (spi.custom?.scriptDir == null) {
          ShellFuncManager.switchScriptDir(
            spi.id,
            systemType: detectedSystemType,
          );
        }
        throw CommandFailed('script installation', writeScriptResult);
      } else {
        Loggers.app.info('Script written successfully for ${spi.name}');
        _scriptSystem = detectedSystemType;
      }
      return null;
    } on SSHAuthAbortError catch (e) {
      return _sshFailure(
        SSHErrType.auth,
        e,
        operation: operation,
        spi: spi,
        closeClient: true,
        failedClient: client,
      );
    } on SSHAuthFailError catch (e) {
      return _sshFailure(
        SSHErrType.auth,
        e,
        operation: operation,
        spi: spi,
        closeClient: true,
        failedClient: client,
      );
    } catch (e, s) {
      return _sshFailure(
        SSHErrType.writeScript,
        e,
        stack: s,
        operation: operation,
        spi: spi,
        closeClient: true,
        failedClient: client,
      );
    }
  }

  /// Runs the status command. [stop] is non-null when the refresh stops here.
  Future<({String raw, int? latencyMs, _RefreshOutcome? stop})> _readStatusSsh(
    Spi spi, {
    required int operation,
  }) async {
    final initialClient = state.client;
    // The status command and nothing after it: the extended commands take
    // seconds by design and run once every few minutes, so including them
    // would report one poll in five as an unreachable machine.
    try {
      final statusCmd = ShellFunc.status.exec(
        spi.id,
        systemType: state.status.system,
        customDir: spi.custom?.scriptDir,
      );
      final read = await _runStatusCommand(statusCmd);
      final raw = read.raw;
      if (!_isRefreshCurrent(operation, spi)) {
        return (raw: '', latencyMs: null, stop: const _RefreshStopped());
      }

      // Output carrying no segment marker parses into an empty status: the
      // page keeps whatever its rolling state still holds (cpu, net speeds)
      // and blanks the rest, with nothing saying why. It is what a host
      // answers once the script is gone from under it — the default script
      // directory is /tmp — so it is reported as a failure, which puts the
      // connection back through the connect path and reinstalls the script.
      //
      // Was `raw.split(separator).isEmpty`, which `String.split` never
      // returns: unparseable output reached the parser as if it were fine.
      //
      // Custom commands carry their own separator, and with every built-in
      // command disabled they are the only output there is.
      //
      // Empty output is only a failure if the server was asked for anything.
      // A host with every status command disabled legitimately returns nothing.
      final hasSegment = ffi.containsScriptSegment(raw: raw);
      if (!hasSegment && _hasEnabledStatusCommands(spi, state.status.system)) {
        final serverMsg = _passwordChangeOutput(raw, '');
        if (serverMsg != null) {
          return (
            raw: '',
            latencyMs: null,
            stop: _sshFailure(
              SSHErrType.passwordChangeRequired,
              null,
              operation: operation,
              spi: spi,
              closeClient: true,
              failedClient: initialClient,
              countAttempt: false,
              message: serverMsg,
            ),
          );
        }
        if (Stores.setting.keepStatusWhenErr.fetch()) {
          // Keep previous server status when error occurs.
          //
          // The latency goes with it, deliberately: this setting asks for the
          // last good reading to stay on screen, and the delay is part of that
          // reading rather than a separate claim about right now.
          if (state.conn != ServerConn.failed && state.status.more.isNotEmpty) {
            return (raw: '', latencyMs: null, stop: const _RefreshStopped());
          }
        }
        return (
          raw: '',
          latencyMs: null,
          stop: _sshFailure(
            SSHErrType.segments,
            null,
            operation: operation,
            spi: spi,
            message: raw.isEmpty
                ? 'Empty response from server'
                : 'No status segments in response, raw:\n$raw',
          ),
        );
      }
      return (raw: raw, latencyMs: read.elapsedMs, stop: null);
    } on TimeoutException catch (e, s) {
      Loggers.app.warning('Get status from ${spi.name} timed out', e, s);
      // Reached by throwing out of an await, so it skips the check that
      // follows that await: a read that timed out against the address this
      // server used to have must not stamp its error onto the one it has now.
      if (!_isRefreshCurrent(operation, spi)) {
        return (raw: '', latencyMs: null, stop: const _RefreshStopped());
      }
      // A slow command and a dead connection both end here, and only the
      // second one is worth dropping. sshd answers a keep-alive itself, however
      // busy the command is; no answer is a connection the network dropped —
      // after a suspension, typically — which `ensureExec` and
      // `ensureShellClient` would otherwise go on handing out.
      //
      // Only the client this read ran on, and only while it is still the
      // current one: a replacement installed meanwhile is the next poll's.
      final client = initialClient;
      if (client != null && !identical(state.client, client)) {
        return (raw: '', latencyMs: null, stop: const _RefreshStopped());
      }
      if (client != null && !await _answersPing(client)) {
        if (!_isRefreshCurrent(operation, spi) ||
            !identical(state.client, client)) {
          return (raw: '', latencyMs: null, stop: const _RefreshStopped());
        }
        return (
          raw: '',
          latencyMs: null,
          stop: _sshFailure(
            SSHErrType.getStatus,
            e,
            operation: operation,
            spi: spi,
            closeClient: true,
            failedClient: client,
            // The server did nothing wrong: the next refresh reconnects, and
            // the limiter is for when that fails.
            countAttempt: false,
          ),
        );
      }
      if (!_isRefreshCurrent(operation, spi) ||
          (client != null && !identical(state.client, client))) {
        return (raw: '', latencyMs: null, stop: const _RefreshStopped());
      }
      // Not _sshFailure: a timed-out status read leaves the connection itself
      // intact, so the session stays connected and the attempt isn't counted
      updateStatus(
        _copyStatus(
          state.status,
          err: SSHErr(type: SSHErrType.getStatus, message: e.toString(), cause: e),
          setErr: true,
        ),
      );
      if (state.client != null && state.conn != ServerConn.finished) {
        updateConnection(ServerConn.connected);
      }
      TermSessionManager.updateStatus(
        _statusSessionId,
        TermSessionStatus.connected,
      );
      return (raw: '', latencyMs: null, stop: const _RefreshStopped());
    } catch (e, s) {
      return (
        raw: '',
        latencyMs: null,
        stop: _sshFailure(
          SSHErrType.getStatus,
          e,
          stack: s,
          operation: operation,
          spi: spi,
        ),
      );
    }
  }

  /// Adds the extended status and parses both into the server's status.
  /// Null when the refresh goes on.
  Future<_RefreshOutcome?> _applyStatusSsh(
    Spi spi,
    String raw, {
    required int? latencyMs,
    required bool interactive,
    required int operation,
  }) async {
    try {
      // Segments the status function no longer carries, refreshed on their own
      // schedule and concatenated here: the parser splits by separator, so one
      // combined output parses exactly as the two runs would have
      final client = state.client;
      final extended = await _refreshExtendedRaw(
        force: interactive,
        operation: operation,
        // Timing discarded: the extended commands take seconds by design, and
        // what is wanted from them is their output.
        run: client == null
            ? null
            : (cmd) async => (await _runStatusCommandWithExec(
                client,
                cmd,
                isWindows: state.status.system == SystemType.windows,
              )).raw,
      );
      final status = await _parseScriptStatus(spi, extended, raw);
      // The last two awaits are the longest in this method — the extended
      // commands take seconds by design. A refresh that started before the
      // server was edited arrives here holding the old host's status.
      if (!_isRefreshCurrent(operation, spi)) return const _RefreshStopped();
      updateStatus(
        status,
        latency: latencyMs == null
            ? null
            : (ms: latencyMs, transport: ServerTransport.ssh),
      );
      return null;
    } catch (e, trace) {
      return _sshFailure(
        SSHErrType.getStatus,
        e,
        stack: trace,
        operation: operation,
        spi: spi,
        message: 'Parse failed: $e\n\n$raw',
      );
    }
  }

  /// The status command's output, and how long the command itself took.
  ///
  /// Timed here rather than around the call, because this is the only place
  /// that knows which of the steps it takes is the request. The persistent
  /// shell opens its session on the first `run` after every connect — a
  /// channel open plus the remote shell's startup — and timed with the command
  /// that made the first reading of every connection a multiple of the ones
  /// after it, with nothing on screen explaining the drop.
  ///
  /// [elapsedMs] is null when there was nothing to time.
  Future<({String raw, int? elapsedMs})> _runStatusCommand(
    String statusCmd,
  ) async {
    final client = state.client;
    final spi = state.spi;

    if (client == null) {
      Loggers.app.warning(
        'Client for ${spi.name} is null, skipping status fetch',
      );
      return (raw: '', elapsedMs: null);
    }

    if (state.status.system == SystemType.windows) {
      return _runStatusCommandWithExec(client, statusCmd, isWindows: true);
    }

    if (!_usePersistentShellForStatus) {
      return _runStatusCommandWithExec(client, statusCmd);
    }

    try {
      final shell = _getPersistentShell();
      await shell.ensureSession();
      final elapsed = Stopwatch()..start();
      final result = await shell.run(statusCmd, timeout: _timeout);
      elapsed.stop();
      return (raw: result.output, elapsedMs: elapsed.elapsedMilliseconds);
    } on TimeoutException catch (e, s) {
      _usePersistentShellForStatus = false;
      await _disposePersistentShell();
      Loggers.app.warning(
        'Persistent shell status command timed out for ${spi.name}; fallback to exec for this connection',
        e,
        s,
      );
      return _runStatusCommandWithExec(client, statusCmd);
    }
  }

  /// The whole call is timed, unlike the persistent shell's: `run` opens a
  /// channel per command here, so that cost is part of every reading rather
  /// than of the first one.
  Future<({String raw, int? elapsedMs})> _runStatusCommandWithExec(
    SSHClient client,
    String statusCmd, {
    bool isWindows = false,
  }) async {
    final spi = state.spi;
    // Windows PowerShell serializes progress and information records (including
    // Write-Host) as CLIXML on stderr when invoked with -EncodedCommand. Status
    // parsing is a stdout protocol: merging stderr lets those records land in
    // whichever SrvBoxSep section happened to be current when the SSH chunks
    // arrived, so an <Objs> document could become the system name or an IP.
    final elapsed = Stopwatch()..start();
    final execResult = await client
        .run(statusCmd, stderr: false)
        .timeout(const Duration(seconds: 30));
    elapsed.stop();
    return (
      raw: SSHDecoder.decode(
        execResult,
        isWindows: isWindows,
        context: 'GetStatus<${spi.name}>',
      ),
      elapsedMs: elapsed.elapsedMilliseconds,
    );
  }

  PersistentShell _getPersistentShell() {
    final client = state.client;
    if (client == null) {
      throw const SSHErr(
        type: SSHErrType.connect,
        message: 'SSH client is not connected',
      );
    }

    final shell = _persistentShell;
    if (shell != null) {
      return shell;
    }

    final newShell = PersistentShell(client);
    _persistentShell = newShell;
    return newShell;
  }

  Future<void> _disposePersistentShell() async {
    final shell = _persistentShell;
    _persistentShell = null;
    await shell?.close();
  }
}

String? _passwordChangeOutput(String primary, String secondary) {
  final first = primary.trim();
  final second = secondary.trim();
  final combined = first.isEmpty
      ? second
      : second.isEmpty
      ? first
      : '$first\n$second';
  if (combined.isEmpty || !isPasswordChangeRequiredMessage(combined)) {
    return null;
  }
  return combined;
}
