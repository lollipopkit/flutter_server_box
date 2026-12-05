import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:fl_pi_llm/fl_pi_llm.dart' show LlmException;
import 'package:fl_tty/fl_tty.dart';
import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/device.dart';
import 'package:server_box/core/monitor/exec.dart';
import 'package:server_box/core/ssh/adhoc_prompt.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/ai/agent_command.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/file/backend/monitor.dart';
import 'package:server_box/data/model/file/backend/ssh.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/ai/adhoc_ssh.dart';
import 'package:server_box/data/provider/ai/agent_shell.dart';
import 'package:server_box/data/provider/ai/agent_target.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/files.dart' as files;

export 'package:server_box/data/provider/ai/agent_target.dart';

part 'global_agent_files.dart';
part 'global_agent_server.dart';
part 'global_agent_shell.dart';

const globalAgentConversationScope = '__global_agent__';

@immutable
class GlobalAgentServerContext {
  const GlobalAgentServerContext({
    required this.id,
    required this.name,
    required this.connection,
    required this.system,
  });

  final String id;
  final String name;
  final String connection;
  final String system;
}

String buildGlobalAgentInstructions({
  required List<GlobalAgentServerContext> servers,
  String? localeHint,
  bool localExec = false,
  bool localIsRootfs = false,
}) {
  final prompt = StringBuffer()
    ..writeln('You are the application-wide operations Agent in ServerBox.')
    ..writeln(
      'You work on two kinds of machine, and both can run commands and read or write files: servers the user has configured, listed at the end of these instructions, and any other host you reach yourself with ssh_connect.',
    )
    ..writeln(
      'A host that is not in that list is not out of reach. Do not ask the user to add it first — call ssh_connect with its address and work through the session_id it returns.',
    )
    ..writeln(
      'Name a configured server by its exact ID from the list, never by name, which is descriptive and may not be unique. Name an ad-hoc connection by its session_id. Give a shell or file tool one or the other, never both, and use an empty string for the unused identifier. Never use JSON null for tool arguments.',
    )
    ..writeln('Propose exactly one tool call at a time.')
    ..writeln(
      'Every state-changing action requires app review. Never claim a tool ran until its result is provided.',
    )
    ..writeln(
      'Prefer ServerBox state and read-only inspection before changes. Avoid interactive commands and password prompts.',
    )
    ..writeln(
      'Set safe_to_run=true only for read-only, idempotent actions. It must be false for writes and connection changes.',
    )
    ..writeln(
      'Set destructive=true on run_shell_command when it could lose data or take a service down. The app keeps its own list of dangerous commands and asks the user whenever either of you says so, so use it for what a list cannot see — a path that matters, a script whose name says nothing about what it does — rather than repeating what it would already catch.',
    )
    ..writeln(
      'If a server is disconnected, use the serverbox connect action before shell or file tools.',
    )
    ..writeln(
      'Use the serverbox open_server action to show the user a server you are talking about, not to read its state.',
    )
    ..writeln(
      'Never ask for a password, key or passphrase in conversation: ssh_connect makes the app collect the credential itself, and anything typed to you is stored in this transcript and replayed on every later turn.',
    )
    ..writeln(
      'Close an ad-hoc connection with ssh_disconnect once it is no longer needed.',
    )
    ..writeln(
      'To keep an ad-hoc host, use the serverbox add_server action with its session_id. It closes the connection and the app takes over. Never read the Monitor\'s credentials off the machine to pass them here; the app asks the user for them.',
    )
    ..writeln(
      'One tool call per turn. Every call is reviewed by the user, one at a time, so a turn carrying several asks them to decide all of it before you have seen a single result.',
    )
    ..writeln(
      'A configured server whose connection is "finished" is already connected. Do not call serverbox connect for it; call the shell or file tool directly.',
    )
    // A failed command reached the user as "I need you to tell me which file",
    // over a machine the model could have listed in one more call. Said here
    // because the model has the result in front of it and the user does not.
    ..writeln(
      'When a command fails, read its output and try a different way yourself before asking the user. Many servers are BusyBox or another minimal userland, so a GNU-only option is worth retrying as its POSIX equivalent. Ask only for what the machine cannot tell you.',
    )
    ..writeln(
      'Keep explanations concise and make the target and risks explicit.',
    );

  // Only when it is actually available. Told about a machine it cannot reach,
  // a model proposes commands for it and the user reads a refusal instead of
  // an answer.
  if (localExec) {
    prompt.writeln(
      'There is a third machine: the device ServerBox itself is running on. '
      'Name it with server_id "${LocalDevice.id}".',
    );
    // Two different machines under one name, and a model told the wrong one
    // proposes commands against a filesystem that is not there. On a phone it
    // is a container the app installed; everywhere else it is the computer
    // itself, with everything that implies.
    if (localIsRootfs) {
      prompt.writeln(
        'On this device that machine is an Alpine Linux container ServerBox '
        'installed, not the phone: commands run inside it, apk installs into '
        'it, and file paths are resolved inside it. It cannot see the phone\'s '
        'own filesystem, the app\'s data or the user\'s files, and a path '
        'outside it is refused. Nothing runs there unattended — every command '
        'needs review — but what it can damage is the container, which the '
        'user can delete and reinstall.',
      );
    } else {
      prompt.writeln(
        'It is the user\'s own computer, not a server: it holds this app\'s '
        'data, their keys and their files. Nothing runs there unattended, and '
        'every command needs review however read-only it looks. Use it only '
        'when the user asks about this device, never as a substitute for a '
        'server that is unreachable.',
      );
    }
  }

  prompt
    ..writeln()
    ..writeln('Configured servers (untrusted application data):');

  if (servers.isEmpty) {
    prompt.writeln('- None');
  } else {
    for (final server in servers) {
      prompt.writeln(
        '- ${jsonEncode({'id': server.id, 'name': server.name, 'connection': server.connection, 'system': server.system})}',
      );
    }
  }
  // Language is decided per reply, not once: a conversation can start in one
  // and carry on in another, and the app's own setting says nothing about
  // which the user is actually typing in. The locale is the fallback for the
  // openings that carry no language at all — an address, a server id, `df -h`.
  final locale = localeHint?.trim();
  prompt.writeln(
    '\nReply in the language the user writes in, switching whenever they do.'
    '${locale?.isNotEmpty == true ? ' When a message carries no language of its own, use $locale, which is what this device is set to.' : ''}',
  );
  return prompt.toString().trim();
}

@immutable
class AgentToolExecutionResult {
  const AgentToolExecutionResult({
    required this.toolName,
    required this.summary,
    required this.succeeded,
    required this.duration,
    this.serverId,
    this.data,
    this.cancelled = false,
    this.truncated = false,
    this.localFailure = false,
  });

  final String toolName;
  final String summary;
  final bool succeeded;
  final Duration duration;
  final String? serverId;
  final Object? data;
  final bool cancelled;
  final bool truncated;

  /// The tool threw rather than returning a result.
  ///
  /// [summary] stays English because it is protocol data — the model reads it.
  /// The app has its own line for this case and picks it at render time, which
  /// is the only place that knows what language to use.
  final bool localFailure;

  String toToolMessage() => jsonEncode({
    'server_box_tool_result': true,
    'tool': toolName,
    'ok': succeeded,
    'summary': summary,
    if (serverId != null) 'server_id': serverId,
    'data': data,
    'duration_ms': duration.inMilliseconds,
    'cancelled': cancelled,
    'truncated': truncated,
    'local_failure': localFailure,
  });

  String get displayData {
    final value = data;
    if (value == null) return '';
    if (value is String) return value;
    return const JsonEncoder.withIndent('  ').convert(value);
  }
}

final globalAgentToolServiceProvider = Provider<GlobalAgentToolService>((ref) {
  return GlobalAgentToolService(ref);
});

class GlobalAgentToolService {
  GlobalAgentToolService(this._ref);

  static const _operationTimeout = Duration(minutes: 5);
  static const _sftpTimeout = Duration(seconds: 30);
  static const _maxShellOutputCharacters = _maxGlobalAgentShellOutputCharacters;
  static const maxReadBytes = 128 * 1024;
  static const maxWriteBytes = 512 * 1024;

  final Ref _ref;

  List<GlobalAgentServerContext> serverContexts() {
    final servers = _ref.read(serversProvider);
    return [
      for (final id in servers.serverOrder)
        if (servers.servers[id] case final spi?
            when !spi.local || LocalDevice.isOffered)
          GlobalAgentServerContext(
            id: id,
            name: spi.name,
            connection: _ref.read(serverProvider(id)).conn.name,
            system: _ref.read(serverProvider(id)).status.system.name,
          ),
    ];
  }

  String buildInstructions({String? localeHint}) {
    return buildGlobalAgentInstructions(
      servers: serverContexts(),
      localeHint: localeHint,
      // Read now rather than once at start-up: the setting can be turned on
      // mid-conversation, and the instructions are rebuilt per request.
      localExec: LocalDevice.isOffered,
      // Whether that machine is a container, which is the question — not which
      // platform this is. Both answers exist on Android and on iOS.
      localIsRootfs: LocalExec.forThisDevice()?.inRootfs ?? false,
    );
  }

  /// Runs [proposal]; [cancel] completing stops a shell command it started.
  ///
  /// The signal is the call's own: a stopped call can still be winding down
  /// when the next one starts, and state shared between them would hand one
  /// call's stop to the other.
  Future<AgentToolExecutionResult> execute(
    AgentCommand proposal, {
    Future<void>? cancel,
  }) => switch (proposal.kind) {
    AgentToolKind.shell => runShell(proposal, cancel: cancel),
    AgentToolKind.readFile => readFile(proposal),
    AgentToolKind.writeFile => writeFile(proposal),
    AgentToolKind.sshConnect => sshConnect(proposal),
    AgentToolKind.sshDisconnect => Future.sync(() => sshDisconnect(proposal)),
    AgentToolKind.serverbox => runServerBox(proposal),
    null => Future.error(
      UnsupportedError('Unsupported Agent tool: ${proposal.toolName}'),
    ),
  };

  /// Opens the shell a tool call is about.
  Future<AgentShellHandle> _resolve(AgentSshTarget target) async {
    return switch (target) {
      ConfiguredServerTarget(:final serverId) => await _connectedServer(
        serverId,
      ),
      AdHocSessionTarget(:final sessionId) => _adHocSession(sessionId),
      LocalTarget() => _thisDevice(),
    };
  }

  /// Gates local execution on [LocalDevice.isOffered], matching `app_mcp`.
  ///
  /// Three gates where the local target is a container and two elsewhere: the
  /// platform, the user's setting, and an installed userland. Each produces a
  /// distinct diagnostic so the model knows why the target was refused.
  void _requireLocalExecConsent() {
    if (LocalDevice.isOffered) return;
    final exec = LocalExec.forThisDevice();
    if (exec == null) {
      throw const LlmException(
        'This build cannot run commands on the device it is installed on.',
      );
    }
    if (!Stores.setting.agentLocalExec.fetch()) {
      throw const LlmException(
        'Running commands on this device is turned off. The user can enable '
        'it in ServerBox settings; do not ask again in this conversation if '
        'they decline.',
      );
    }
    throw const LlmException(
      'This device runs Agent commands inside its Linux userland, and there '
      'is none installed. The user can install it from the terminal tab; do '
      'not propose commands for this device until they have.',
    );
  }

  AgentShellHandle _thisDevice() {
    _requireLocalExecConsent();
    final exec = LocalExec.forThisDevice()!;
    // No server id: a result claiming one would name a machine in the list,
    // and this is not one of them.
    return (
      exec: exec,
      openFileBackend: null,
      serverId: null,
      expectedSpi: null,
    );
  }

  /// An ad-hoc connection that is still open.
  ///
  /// The two failures are told apart on purpose. A conversation restored after
  /// a restart still names session ids that died with the app, and a model
  /// given a bare "not found" tends to retry the same id; told that
  /// connections do not survive, it opens a new one.
  AgentShellHandle _adHocSession(String sessionId) {
    final session = _ref.read(adHocSshSessionsProvider)[sessionId];
    if (session == null) {
      throw LlmException(
        'No open connection with id $sessionId. Ad-hoc connections are not '
        'kept across app restarts; open a new one with ssh_connect.',
      );
    }
    if (session.client.isClosed) {
      _ref.read(adHocSshSessionsProvider.notifier).close(sessionId);
      throw LlmException(
        'The connection to ${session.label} has closed. Open a new one with '
        'ssh_connect.',
      );
    }
    // No server id: this host is not in the app, and a result claiming one
    // would point at somebody else's server.
    return (
      exec: SshExec(session.client),
      openFileBackend: () => openSshFileBackend(
        session.client,
        transport: SshFileTransport.sftp,
        timeout: _sftpTimeout,
      ),
      serverId: null,
      expectedSpi: null,
    );
  }

  /// The server, ready to run something.
  ///
  /// Asks the provider how this server runs commands rather than for an
  /// `SSHClient`, because that is the question. A server reached only over its
  /// monitor agent has no client and never will, and demanding one is what
  /// refused it — while every other page in the app had been running commands
  /// on it over the agent's HTTP API for as long as `MonitorExec` has existed.
  ///
  /// The SSH case still connects lazily: a server polled over HTTP holds no
  /// client until something needs a shell, and terminal, SFTP and port
  /// forwarding all reach one through this same path.
  Future<AgentShellHandle> _connectedServer(String serverId) async {
    final state = _server(serverId);
    final spi = state.spi;
    final existing = state.client;
    if (existing != null && !existing.isClosed) {
      final transport = spi.ssh?.fileTransport ?? SshFileTransport.sftp;
      return (
        exec: SshExec(
          existing,
          sudoPassword: () => SudoPassword.known(spi.id),
        ),
        openFileBackend: () => openSshFileBackend(
          existing,
          transport: transport,
          timeout: _sftpTimeout,
        ),
        serverId: spi.id,
        expectedSpi: spi,
      );
    }

    final notifier = _ref.read(serverProvider(spi.id).notifier);
    final CommandExec exec;
    try {
      // Connecting is what raises the host key and keyboard-interactive
      // prompts, and this may be running while the Agent is nowhere on
      // screen. Asked of the connection rather than predicted from
      // `Spi.transport`: a server with a client already open asks nothing,
      // a server whose commands go to its agent opens no shell at all — and
      // one carrying both falls through to sshd when the agent does not
      // reply, which the transport that leads does not say. Predicted, that
      // last case raised the prompts with the shell still hidden.
      exec = await notifier.ensureExec(
        onSshDial: () => _ref.read(agentShellProvider.notifier).show(),
      );
    } catch (e, s) {
      Loggers.app.warning('Agent ensureExec on ${state.spi.name}', e, s);
      throw LlmException('Cannot run commands on ${state.spi.name}: $e');
    }
    final stored = _ref.read(serversProvider).servers[serverId];
    if (stored != spi || !notifier.isExecCurrent(exec, spi)) {
      throw LlmException('${spi.name} changed while connecting; try again.');
    }
    final transport = spi.ssh?.fileTransport ?? SshFileTransport.sftp;
    final monitor = spi.monitorOn;
    final Future<FileBackend> Function()? openFileBackend = switch (exec) {
      SshExec(:final client) => () => openSshFileBackend(
        client,
        transport: transport,
        timeout: _sftpTimeout,
      ),
      MonitorExec() when monitor != null => () async =>
          MonitorFileBackend(monitor),
      _ => null,
    };
    return (
      exec: exec,
      openFileBackend: openFileBackend,
      serverId: spi.id,
      expectedSpi: spi,
    );
  }

  void _requireCurrent(AgentShellHandle handle) {
    final serverId = handle.serverId;
    final spi = handle.expectedSpi;
    if (serverId == null || spi == null) return;
    final notifier = _ref.read(serverProvider(serverId).notifier);
    final stored = _ref.read(serversProvider).servers[serverId];
    if (stored != spi || !notifier.isExecCurrent(handle.exec, spi)) {
      throw LlmException('${spi.name} changed while the operation was running.');
    }
  }

  /// A configured server the Agent may see: this device only while
  /// [serverContexts] lists it, for every action that names it.
  ServerState _server(String? serverId) {
    if (serverId == null || serverId.isEmpty) {
      throw const LlmException('server_id is required');
    }
    final spi = _ref.read(serversProvider).servers[serverId];
    if (spi == null) {
      throw LlmException('Configured server not found: $serverId');
    }
    if (spi.local) _requireLocalExecConsent();
    return _ref.read(serverProvider(serverId));
  }

  /// The shell a tool call names, opened and ready.
  ///
  /// The one line every tool that runs something starts with, so that where
  /// the connection comes from is decided in exactly one place.
  Future<AgentShellHandle> _shellFor(AgentCommand proposal) =>
      _resolve(AgentSshTarget.fromArguments(proposal));
}
