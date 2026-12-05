part of 'tools.dart';

final class ShellCommandTool extends ServerAgentTool {
  const ShellCommandTool()
    : super(
        kind: AgentToolKind.shell,
        name: 'run_shell_command',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'server_id',
            'session_id',
            'command',
            'description',
            'safe_to_run',
            'destructive',
          ],
          'properties': {
            ..._targetSchemaProperties,
            'command': {
              'type': 'string',
              'description': 'A complete, non-interactive shell command.',
            },
            'description': {
              'type': 'string',
              'description': 'A concise explanation of the action and its risk.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description':
                  'True only for clearly read-only, idempotent, non-destructive commands.',
            },
            'destructive': {
              'type': 'boolean',
              'description':
                  'True when running this could lose data or take a service down: '
                  'deleting, overwriting, formatting, killing, rebooting, or '
                  'anything else that cannot simply be undone. The app has its own '
                  'list of such commands and asks when either of you says so, so '
                  'say so for what a list cannot see — a path that matters, a '
                  'script whose name says nothing about what it does.',
            },
          },
        },
      );

  @override
  String get description =>
      'Run one complete, non-interactive shell command on a configured '
      'server or on an ad-hoc SSH connection.';

  @override
  String get l10nName => l10n.agentToolShell;

  @override
  IconData get icon => Icons.terminal;

  @override
  String? shellCommand(Map<String, Object?> args) => commandOf(args).command;
}

final class ReadFileTool extends ServerAgentTool {
  const ReadFileTool()
    : super(
        kind: AgentToolKind.readFile,
        name: 'read_file',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'server_id',
            'session_id',
            'path',
            'description',
            'safe_to_run',
          ],
          'properties': {
            ..._targetSchemaProperties,
            'path': {
              'type': 'string',
              'description': 'The absolute remote file path to read.',
            },
            'description': {
              'type': 'string',
              'description': 'Why this file is needed.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description': 'True because this tool only reads an existing file.',
            },
          },
        },
      );

  @override
  String get description =>
      'Read a UTF-8 text file from a configured server or an '
      'ad-hoc SSH connection.';

  @override
  String get l10nName => l10n.agentToolReadFile;

  @override
  IconData get icon => Icons.description_outlined;
}

final class WriteFileTool extends ServerAgentTool {
  const WriteFileTool()
    : super(
        kind: AgentToolKind.writeFile,
        name: 'write_file',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'server_id',
            'session_id',
            'path',
            'content',
            'description',
            'safe_to_run',
          ],
          'properties': {
            ..._targetSchemaProperties,
            'path': {
              'type': 'string',
              'description':
                  'The absolute remote file path to create or replace.',
            },
            'content': {
              'type': 'string',
              'description': 'The complete UTF-8 content to write.',
            },
            'description': {
              'type': 'string',
              'description': 'What is being changed and why.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description':
                  'Always false because this tool changes a remote file.',
            },
          },
        },
      );

  @override
  String get description =>
      'Replace a UTF-8 text file after user review, on a '
      'configured server or an ad-hoc SSH connection.';

  @override
  String get l10nName => l10n.agentToolWriteFile;

  @override
  IconData get icon => Icons.edit_document;
}

final class SshConnectTool extends ServerAgentTool {
  const SshConnectTool()
    : super(
        kind: AgentToolKind.sshConnect,
        name: 'ssh_connect',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': ['host', 'port', 'user', 'description', 'safe_to_run'],
          'properties': {
            'host': {
              'type': 'string',
              'description': 'Hostname or IP address to connect to.',
            },
            'port': {'type': 'integer', 'description': 'SSH port, usually 22.'},
            'user': {'type': 'string', 'description': 'The SSH user name.'},
            'description': {
              'type': 'string',
              'description': 'Why this host needs connecting to.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description':
                  'Always false: this reaches a machine the app does not know.',
            },
          },
        },
      );

  @override
  String get description =>
      'Open an SSH connection to a host that is not configured in the app, '
      'and return an id for it. The app asks the user for the credential '
      'and for host key approval; never ask for one in conversation.';

  @override
  String get l10nName => l10n.agentToolSshConnect;

  @override
  IconData get icon => Icons.lan_outlined;
}

final class SshDisconnectTool extends ServerAgentTool {
  const SshDisconnectTool()
    : super(
        kind: AgentToolKind.sshDisconnect,
        name: 'ssh_disconnect',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': ['session_id', 'description', 'safe_to_run'],
          'properties': {
            'session_id': {
              'type': 'string',
              'description': 'The id returned by ssh_connect.',
            },
            'description': {
              'type': 'string',
              'description': 'Why the connection is no longer needed.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description': 'Always false because this ends a connection.',
            },
          },
        },
      );

  @override
  String get description =>
      'Close an ad-hoc SSH connection opened by ssh_connect.';

  @override
  String get l10nName => l10n.agentToolSshDisconnect;

  @override
  IconData get icon => Icons.lan_outlined;
}

final class ServerBoxTool extends ServerAgentTool {
  const ServerBoxTool()
    : super(
        kind: AgentToolKind.serverbox,
        name: 'serverbox',
        parametersSchema: const {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'action',
            'server_id',
            'session_id',
            'name',
            'monitor_addr',
            'description',
            'safe_to_run',
          ],
          'properties': {
            'action': {
              'type': 'string',
              'enum': [
                'list_servers',
                'get_status',
                'connect',
                'refresh',
                'disconnect',
                'open_server',
                'add_server',
              ],
              'description':
                  'The ServerBox operation to perform. open_server moves the app '
                  'to that server\'s page so the user can see it; it changes '
                  'nothing on the server itself. add_server keeps an ad-hoc '
                  'connection as a configured server.',
            },
            'session_id': {
              'type': 'string',
              'description':
                  'For add_server: the ad-hoc connection to keep, from '
                  'ssh_connect. Use an empty string for every other action.',
            },
            'name': {
              'type': 'string',
              'description':
                  'For add_server: a suggested name. The user confirms or changes '
                  'it. Use an empty string for every other action.',
            },
            'monitor_addr': {
              'type': 'string',
              'description':
                  'For add_server: the Monitor\'s base URL if one was '
                  'installed, e.g. http://127.0.0.1:3770. Never its credentials — '
                  'the app asks the user for those. Use an empty string otherwise.',
            },
            'server_id': {
              'type': 'string',
              'description':
                  'The exact server ID, or an empty string only when listing all '
                  'servers or adding an ad-hoc connection.',
            },
            'description': {
              'type': 'string',
              'description': 'Why this ServerBox operation is needed.',
            },
            'safe_to_run': {
              'type': 'boolean',
              'description':
                  'True only for list_servers and get_status; false for connection changes.',
            },
          },
        },
      );

  @override
  String get description =>
      'Inspect configured servers, manage their existing ServerBox '
      'connection state, show one to the user, and keep an ad-hoc '
      'connection as a new one.';

  @override
  String get l10nName => BuildData.name;

  @override
  IconData get icon => Icons.dns_outlined;
}
