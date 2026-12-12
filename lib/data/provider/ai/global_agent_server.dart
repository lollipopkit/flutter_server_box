part of 'global_agent_tools.dart';

extension GlobalAgentServerTools on GlobalAgentToolService {
  /// Connects to a host the app does not know about.
  ///
  /// Three things are deliberately not in the model's hands here. The password
  /// is asked for by the app, so it never enters the conversation. The host
  /// key is asked about by [RouteDialService.dialSsh]'s own prompt — this
  /// passes no handler for it, because agreement inside a conversation is not
  /// agreement by the user, and the model has no way to express the latter.
  /// And the `Spi` is given a real id now rather than when the host is saved,
  /// so the key the user accepts is filed where a saved server would look for
  /// it.
  Future<AgentToolExecutionResult> sshConnect(AgentCommand proposal) async {
    final watch = Stopwatch()..start();
    try {
      final host = proposal.argumentString('host');
      final user = proposal.argumentString('user');
      if (host == null) throw const LlmException('host is required');
      if (user == null) throw const LlmException('user is required');
      final rawPort = proposal.arguments['port'];
      final port = rawPort is num ? rawPort.toInt() : 22;
      if (port <= 0 || port > 65535) {
        throw LlmException('port $port is not a port');
      }

      // Before the dialogs, not after: this may be running while the Agent tab
      // is not the one on screen, and a password prompt with no visible sign of
      // what asked for it is a prompt nobody should answer.
      _ref.read(agentShellProvider.notifier).show();

      final credential = await promptAdHocSshCredential(
        user: user,
        host: host,
        port: port,
      );
      if (credential == null) {
        return AgentToolExecutionResult(
          toolName: proposal.toolName,
          summary:
              'The user did not provide credentials for $user@$host:$port.',
          succeeded: false,
          cancelled: true,
          duration: watch.elapsed,
          data: {'host': host, 'port': port, 'user': user},
        );
      }

      final draft = AdHocSshSession.draftFor(
        host: host,
        port: port,
        user: user,
        credential: credential,
      );
      String? fingerprint;
      final SshConnection conn;
      try {
        final dialed = await RouteDialService.dialGraph(
          draft.graph,
          allowed: const {NodeKind.ssh},
          timeout: Duration(seconds: Stores.setting.timeout.fetch()),
          hostCertAuthorities: loadHostCertAuthorities(),
          onKeyboardInteractive: (server, request, cancel) =>
              KeyboardInteractiveAuth.handle(server, request, cancel: cancel),
          // Wraps rather than replaces the default, which is what writes the
          // key to storage. Only called when the user was actually asked, so a
          // host already known reports no fingerprint.
          onHostKeyAccepted: (storageKey, hex) async {
            fingerprint = hex;
            await persistHostKeyFingerprint(storageKey, hex);
          },
          returnHostKeyMismatchDirectly: false,
          awaitSshHandshake: true,
        );
        conn = dialed.connection as SshConnection;
        unawaited(conn.client.done.catchError((_) {}).whenComplete(conn.release));
      } catch (e, s) {
        Loggers.app.warning('Agent ssh_connect', e, s);
        throw LlmException('Cannot connect to $user@$host:$port: $e');
      }

      final session = AdHocSshSession(
        id: ShortId.generate(),
        spi: draft.spi,
        sshNode: draft.node,
        sshCredential: draft.credential,
        client: conn.client,
        nodeId: conn.route.nodeId,
        fingerprint: fingerprint,
      );
      _ref.read(adHocSshSessionsProvider.notifier).add(session);
      return AgentToolExecutionResult(
        toolName: proposal.toolName,
        summary: 'Connected to $user@$host:$port.',
        succeeded: true,
        duration: watch.elapsed,
        // The password is not here, and must not be added: this map is written
        // into the conversation and sent back to the model on every later turn.
        data: {
          'session_id': session.id,
          'host': host,
          'port': port,
          'user': user,
          'accepted_host_key': ?fingerprint,
        },
      );
    } finally {
      watch.stop();
    }
  }

  AgentToolExecutionResult sshDisconnect(AgentCommand proposal) {
    final watch = Stopwatch()..start();
    try {
      final sessionId = proposal.sessionId;
      if (sessionId == null) {
        throw const LlmException('session_id is required');
      }
      final session = _ref.read(adHocSshSessionsProvider)[sessionId];
      _ref.read(adHocSshSessionsProvider.notifier).close(sessionId);
      return AgentToolExecutionResult(
        toolName: proposal.toolName,
        // Closing one that has already gone is not a failure — it is the state
        // the call was asking for.
        summary: session == null
            ? 'No connection with id $sessionId was open.'
            : 'Closed the connection to ${session.label}.',
        succeeded: true,
        duration: watch.elapsed,
        data: {'session_id': sessionId},
      );
    } finally {
      watch.stop();
    }
  }

  /// Keeps an ad-hoc connection as a configured server.
  ///
  /// The `Spi` saved is the one the session has been using, name aside, so the
  /// host key the user accepted at `ssh_connect` stays filed under the same id
  /// and they are not asked about the same machine twice.
  ///
  /// The connection is closed before the server is added rather than handed
  /// over. `addServer` refreshes, which connects; leaving the ad-hoc client
  /// open would mean two SSH connections to one host, one of which nothing
  /// would ever close. The cost is a single reconnect.
  Future<AgentToolExecutionResult> _addServer(
    AgentCommand proposal,
    Stopwatch watch,
  ) async {
    final sessionId = proposal.sessionId;
    if (sessionId == null) {
      throw const LlmException('session_id is required for add_server');
    }
    final session = _ref.read(adHocSshSessionsProvider)[sessionId];
    if (session == null) {
      throw LlmException(
        'No open connection with id $sessionId. Ad-hoc connections are not '
        'kept across app restarts; open a new one with ssh_connect.',
      );
    }

    final sessionNode = session.sshNode;
    final sessionCred = session.sshCredential;
    final existing = sessionNode != null && sessionCred != null
        ? _ref.read(serversProvider.notifier).findByDirectSsh(
            host: sessionNode.host,
            port: sessionNode.port,
            user: sessionCred.user,
          )
        : _ref
              .read(serversProvider)
              .servers
              .values
              .where((spi) => spi.id == session.spi.id)
              .firstOrNull;
    if (existing != null) {
      throw LlmException(
        '${session.label} is already configured as "${existing.name}" '
        '(id ${existing.id}). Use that server instead of adding it again.',
      );
    }

    // Held from here: a session closed while the save is pending must not
    // take the key the saved server is about to use.
    final sessions = _ref.read(adHocSshSessionsProvider.notifier)
      ..hold(sessionId);
    try {
      _ref.read(agentShellProvider.notifier).show();
      final saved = await promptSaveAdHocServer(
        suggestedName: proposal.argumentString('name') ?? session.spi.name,
        suggestedMonitorAddr: proposal.argumentString('monitor_addr'),
      );
      if (saved == null) {
        return AgentToolExecutionResult(
          toolName: proposal.toolName,
          summary: 'The user chose not to save ${session.label}.',
          succeeded: false,
          cancelled: true,
          duration: watch.elapsed,
          data: {'session_id': sessionId},
        );
      }

      final monitorAddr = saved.monitorAddr?.trim();
      final hasMonitor = monitorAddr != null && monitorAddr.isNotEmpty;
      final ownedNodes = <Node>[?sessionNode];
      final ownedCreds = <route.Credential>[?sessionCred];
      final routes = List<ServerRoute>.from(session.spi.routes);
      if (hasMonitor) {
        final uri = Uri.tryParse(monitorAddr);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          throw LlmException('Invalid monitor address: $monitorAddr');
        }
        final monCredId = RouteIds.monitorCredential(session.spi.id);
        final monNodeId = RouteIds.monitorNode(session.spi.id);
        ownedCreds.add(
          route.MonitorCredential(
            id: monCredId,
            ownerServerId: session.spi.id,
            pwd: saved.monitorPwd,
          ),
        );
        ownedNodes.add(
          MonitorNode(
            id: monNodeId,
            ownerServerId: session.spi.id,
            url: uri,
            credentialId: monCredId,
          ),
        );
        routes.add(ServerRoute(nodeId: monNodeId));
      }
      final spi = session.spi.copyWith(name: saved.name, routes: routes);

      // Re-check connection equivalence inside the serialized commit so a
      // concurrent save while the prompt was open cannot add a duplicate.
      final duplicate = await _ref
          .read(serversProvider.notifier)
          .addServerIfUnique(
            spi,
            ownedCredentials: ownedCreds.isEmpty ? null : ownedCreds,
            ownedNodes: ownedNodes.isEmpty ? null : ownedNodes,
          );
      if (duplicate != null) {
        throw LlmException(
          '${session.label} is already configured as "${duplicate.name}" '
          '(id ${duplicate.id}). Use that server instead of adding it again.',
        );
      }

      // The host key the user accepted stays: the saved server carries the same
      // `Spi.id`, and asking about the same machine twice is the one thing this
      // whole id arrangement exists to avoid.
      sessions.commitHeld(sessionId);

      return AgentToolExecutionResult(
        toolName: proposal.toolName,
        serverId: spi.id,
        summary: 'Saved ${session.label} as "${spi.name}".',
        succeeded: true,
        duration: watch.elapsed,
        // No credential of any kind: this is written into the conversation.
        data: {
          'id': spi.id,
          'name': spi.name,
          'session_id': sessionId,
          'session_closed': true,
          'has_monitor': hasMonitor,
        },
      );
    } finally {
      sessions.releaseHeld(sessionId);
    }
  }

  Future<AgentToolExecutionResult> runServerBox(AgentCommand proposal) async {
    final watch = Stopwatch()..start();
    try {
      final action = proposal.action;
      switch (action) {
        case 'list_servers':
          return AgentToolExecutionResult(
            toolName: proposal.toolName,
            summary: 'Listed configured servers.',
            succeeded: true,
            duration: watch.elapsed,
            data: serverContexts()
                .map(
                  (server) => {
                    'id': server.id,
                    'name': server.name,
                    'connection': server.connection,
                    'system': server.system,
                  },
                )
                .toList(growable: false),
          );
        case 'get_status':
          final state = _server(proposal.serverId);
          return AgentToolExecutionResult(
            toolName: proposal.toolName,
            serverId: state.spi.id,
            summary:
                'Read the current ServerBox status for ${state.spi.name}.',
            succeeded: true,
            duration: watch.elapsed,
            data: _statusJson(state),
          );
        case 'connect':
        case 'refresh':
          final state = _server(proposal.serverId);
          // Same reason as the shell path: connecting is what asks about a host
          // key, and the question needs something on screen to have come from.
          _ref.read(agentShellProvider.notifier).show();
          await _ref
              .read(serverConnectionsProvider)
              .refresh(spi: state.spi)
              .timeout(GlobalAgentToolService._operationTimeout);
          final refreshed = _ref.read(serverProvider(state.spi.id));
          return AgentToolExecutionResult(
            toolName: proposal.toolName,
            serverId: state.spi.id,
            summary: action == 'connect'
                ? 'Connected to ${state.spi.name} and refreshed its status.'
                : 'Refreshed ${state.spi.name}.',
            succeeded: !(refreshed.conn < ServerConn.connected),
            duration: watch.elapsed,
            data: _statusJson(refreshed),
          );
        case 'open_server':
          final state = _server(proposal.serverId);
          // The request is set before the tab switch, not after: a tab that has
          // never been visited does not exist yet, and the one that is about to
          // be built drains this as it appears.
          _ref.read(serverDetailRequestProvider.notifier).go(state.spi.id);
          _ref.read(homeTabRequestProvider.notifier).go(AppTab.server);
          // The conversation comes along, or the page it just opened is the last
          // the user sees of this turn — and whatever the Agent proposes next
          // would be waiting on a tab nobody is looking at.
          _ref.read(agentShellProvider.notifier).show();
          return AgentToolExecutionResult(
            toolName: proposal.toolName,
            serverId: state.spi.id,
            summary: 'Opened ${state.spi.name} in the app.',
            succeeded: true,
            duration: watch.elapsed,
            data: _statusJson(state),
          );
        case 'add_server':
          return await _addServer(proposal, watch);
        case 'disconnect':
          final state = _server(proposal.serverId);
          _ref.read(serverConnectionsProvider).closeOneServer(state.spi.id);
          final disconnected = _ref.read(serverProvider(state.spi.id));
          return AgentToolExecutionResult(
            toolName: proposal.toolName,
            serverId: state.spi.id,
            summary: 'Disconnected ${state.spi.name}.',
            succeeded: disconnected.conn == ServerConn.disconnected,
            duration: watch.elapsed,
            data: _statusJson(disconnected),
          );
        default:
          throw LlmException('Unsupported serverbox action: $action');
      }
    } finally {
      watch.stop();
    }
  }

  Map<String, dynamic> _statusJson(ServerState state) {
    final status = state.status;
    final cpuUsedPercent = _jsonSafePercent(status.cpu.usedPercent());
    final memoryUsedPercent = _jsonSafePercent(
      switch (status.mem.usedPercent) {
        final ratio? => ratio * 100,
        null => null,
      },
    );
    return {
      'id': state.spi.id,
      'name': state.spi.name,
      'connection': state.conn.name,
      'system': status.system.name,
      'cpu_used_percent': cpuUsedPercent,
      'memory_used_percent': memoryUsedPercent,
      'network': {
        'download': status.netSpeed.cachedVals.speedIn,
        'upload': status.netSpeed.cachedVals.speedOut,
      },
      'disks': [
        for (final disk in status.disk)
          {
            'path': disk.path,
            'mount': disk.mount,
            'used_percent': disk.usedPercent,
          },
      ],
      if (status.err != null) 'error': status.err.toString(),
    };
  }

  /// `null` stays `null`: a CPU with no usable sampling window yet has no
  /// reading, and reporting it as 0 would tell the agent the machine is idle.
  double? _jsonSafePercent(num? value) {
    if (value == null) return null;
    final percent = value.toDouble();
    if (!percent.isFinite) return null;
    return double.parse(percent.toStringAsFixed(1));
  }
}
