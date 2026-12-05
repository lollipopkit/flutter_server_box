import 'dart:convert';

import 'package:fl_pi_llm/fl_pi_llm.dart'
    show LlmCommandRisk, LlmEffect, LlmPermissionRules;
import 'package:meta/meta.dart';
import 'package:server_box/core/local/device.dart';

/// How much of a command the local check could actually establish.
///
/// An allowlist, not a blocklist: [readOnly] is the only verdict that says
/// something positive about the command. [unknown] is what nothing matched —
/// which is a reason to withhold auto-running, and not a claim about what the
/// command does. Saying "changes the system" there contradicts the model's own
/// description of a `sleep`, and the contradiction is the app's fault.
///
/// [unvettedHost] is the same withholding for an unrelated reason: the command
/// was recognised as read-only and the *host* is what nobody has accepted yet.
/// A value of its own rather than a flag beside [unknown], so a badge can read
/// the verdict and say what it means — two causes under one name is how the
/// contradiction above happened in the first place.
///
/// Never serialised: [AgentCommand.risk] is computed from the call every time,
/// so adding a value here migrates nothing.
enum AgentCommandRisk { readOnly, unknown, unvettedHost, caution, destructive }

/// The closed set of server-side tools the app-wide Agent offers.
enum AgentToolKind {
  shell('run_shell_command', isTargeted: true),
  readFile('read_file', isTargeted: true),
  writeFile('write_file', isTargeted: true),
  sshConnect('ssh_connect'),
  sshDisconnect('ssh_disconnect'),
  serverbox('serverbox');

  const AgentToolKind(this.wire, {this.isTargeted = false});

  /// The tool name sent on the wire to and from the model.
  final String wire;

  /// Only the tools that name a machine are floored on an unvetted host.
  ///
  /// `serverbox` acts on the app — listing its servers, opening a page — and
  /// carries a `session_id` for `add_server` without running anything on that
  /// host, so flooring it labelled app-level calls "unvetted host". The floor
  /// belongs to the tools whose risk is a question of where they run.
  final bool isTargeted;

  static AgentToolKind? fromWire(String name) => switch (name) {
    'run_shell_command' => shell,
    'read_file' => readFile,
    'write_file' => writeFile,
    'ssh_connect' => sshConnect,
    'ssh_disconnect' => sshDisconnect,
    'serverbox' => serverbox,
    _ => null,
  };
}

/// A command proposal returned by an Agent tool call.
@immutable
class AgentCommand {
  /// [arguments] is frozen, nested values too: what was reviewed is what
  /// runs, whatever the caller does with its map afterwards.
  AgentCommand({
    required this.command,
    this.id = 'run-shell-command',
    this.description = '',
    this.kind = AgentToolKind.shell,
    Map<String, Object?> arguments = const {},
    this.modelSafeToRun = false,
    this.modelDestructive = false,
    this.targetIsLocal = false,
  }) : _toolName = null,
       arguments = _freeze(arguments);

  const AgentCommand._(
    this._toolName, {
    required this.command,
    required this.id,
    required this.description,
    required this.kind,
    required this.arguments,
    required this.modelSafeToRun,
    required this.modelDestructive,
    required this.targetIsLocal,
  });

  /// The call the model made to tool [kind] with [args], as the app reviews
  /// and runs it.
  factory AgentCommand.forTool({
    required AgentToolKind kind,
    required Map<String, Object?> args,
    String? id,
    bool targetIsLocal = false,
  }) => AgentCommand.fromToolCall(
    id: id ?? kind.wire,
    name: kind.wire,
    args: args,
    targetIsLocal: targetIsLocal,
  );

  /// The call the model made to tool [name] with [args], as the app reviews
  /// and runs it.
  ///
  /// What the call is *about*, in one line, is a different argument for every
  /// tool. The two flags are read leniently: `as bool?` throws on `"true"` or
  /// `1`, and a model that spelled one loosely would otherwise lose the whole
  /// call.
  factory AgentCommand.fromToolCall({
    required String id,
    required String name,
    required Map<String, Object?> args,
    bool targetIsLocal = false,
  }) {
    final kind = AgentToolKind.fromWire(name);
    final command = switch (kind) {
      AgentToolKind.readFile || AgentToolKind.writeFile => args['path'],
      AgentToolKind.serverbox => args['action'],
      AgentToolKind.sshConnect => args['host'],
      AgentToolKind.sshDisconnect => args['session_id'],
      AgentToolKind.shell || null => args['command'],
    };
    return AgentCommand._(
      name,
      id: id.isEmpty ? 'tool-call' : id,
      command: command is String ? command.trim() : '',
      description: switch (args['description'] ?? args['explanation']) {
        final String d => d.trim(),
        _ => '',
      },
      kind: kind,
      arguments: _freeze(args),
      modelSafeToRun: lenientBool(args['safe_to_run']) ?? false,
      // False when the model left it out; the local list still answers.
      modelDestructive: lenientBool(args['destructive']) ?? false,
      targetIsLocal: targetIsLocal,
    );
  }

  /// A deep, unmodifiable copy of a tool call's JSON arguments.
  static Map<String, Object?> _freeze(Map<String, Object?> args) =>
      Map.unmodifiable({
        for (final MapEntry(:key, :value) in args.entries)
          key: _freezeValue(value),
      });

  static Object? _freezeValue(Object? value) => switch (value) {
    final Map<Object?, Object?> m => Map<Object?, Object?>.unmodifiable({
      for (final MapEntry(:key, :value) in m.entries) key: _freezeValue(value),
    }),
    final List<Object?> l => List<Object?>.unmodifiable(l.map(_freezeValue)),
    _ => value,
  };

  /// `true`, `"yes"`, `1` and their opposites; null for anything else.
  static bool? lenientBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final text = value.trim().toLowerCase();
      if (text == 'true' || text == 'yes' || text == '1') return true;
      if (text == 'false' || text == 'no' || text == '0') return false;
    }
    return null;
  }

  final String id;
  final String command;
  final String description;
  final AgentToolKind? kind;
  final String? _toolName;
  final Map<String, Object?> arguments;

  String get toolName => _toolName ?? kind?.wire ?? 'run_shell_command';

  /// This is advisory only. Local risk classification must also consider the
  /// command safe before the app may auto-run it.
  final bool modelSafeToRun;

  /// The model's own answer to "would this destroy something".
  ///
  /// Not the opposite of [modelSafeToRun], and not redundant with it. That one
  /// is a floor — it withholds auto-running, and most commands that change
  /// anything set it false — while this one is a ceiling, and asks. Between
  /// them sits everything ordinary: `mkdir`, `systemctl restart`, a package
  /// install. Reading `!modelSafeToRun` as "dangerous" would put a
  /// confirmation in front of all of those and teach people to tap through it.
  ///
  /// Taken together with [classifyRisk] rather than instead of it: the local
  /// list sees a shape, `rm -rf /var/lib/postgresql`, and the model sees what
  /// it is about to do to a machine it has been reading for several turns.
  /// Either one is enough — see [risk].
  final bool modelDestructive;

  String? argumentString(String name) {
    final value = arguments[name];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  String? get serverId => argumentString('server_id');

  /// The ad-hoc SSH connection this call is about, if it is about one rather
  /// than about a configured server.
  String? get sessionId => argumentString('session_id');

  String? get path => argumentString('path');

  String? get action => argumentString('action');

  String get displayValue => switch (kind) {
    AgentToolKind.readFile || AgentToolKind.writeFile => path ?? command,
    AgentToolKind.serverbox => action ?? command,
    AgentToolKind.sshConnect => _sshTarget ?? command,
    AgentToolKind.sshDisconnect => sessionId ?? command,
    AgentToolKind.shell || null => command,
  };

  String? get _sshTarget {
    final host = argumentString('host');
    if (host == null) return null;
    final user = argumentString('user');
    final port = arguments['port'];
    final portSuffix = port is num ? ':${port.toInt()}' : '';
    return '${user == null ? '' : '$user@'}$host$portSuffix';
  }

  /// What the call would be worth on a machine the user has already accepted:
  /// a property of the call itself, and nothing to do with where it runs.
  AgentCommandRisk get intrinsicRisk => switch (kind) {
    AgentToolKind.readFile => AgentCommandRisk.readOnly,
    AgentToolKind.writeFile => AgentCommandRisk.caution,
    // Reaching a machine nobody has vetted, with credentials, is the most
    // consequential thing the Agent can propose — whatever it plans to do
    // there afterwards.
    AgentToolKind.sshConnect => AgentCommandRisk.destructive,
    AgentToolKind.sshDisconnect => AgentCommandRisk.caution,
    AgentToolKind.serverbox => switch (action) {
      'list_servers' || 'get_status' => AgentCommandRisk.readOnly,
      _ => AgentCommandRisk.caution,
    },
    AgentToolKind.shell || null => classifyRisk(command),
  };

  /// What the app asks about, decided by two readers that answer separately.
  ///
  /// [classifyRisk] matches a shape and knows nothing about the machine;
  /// [modelDestructive] is the model's own reading of a call it has context
  /// for and no pattern would catch. Either one saying so is enough, because
  /// the cost of asking is a tap and the cost of not asking is whatever the
  /// command does — there is no argument for making them agree first.
  AgentCommandRisk get risk {
    final local = (kind?.isTargeted ?? false)
        ? _unvettedFloor(intrinsicRisk)
        : intrinsicRisk;
    return modelDestructive ? AgentCommandRisk.destructive : local;
  }

  /// Nothing runs unattended on a host met this conversation.
  ///
  /// Auto-running is a convenience for machines already accepted into the app;
  /// on one the user has only just handed a password to, a read-only command
  /// still deserves the half-second it takes to look at it.
  ///
  /// Lifts to [AgentCommandRisk.unvettedHost], which is neither a claim about
  /// the command nor a shrug: the command really is read-only, and the host is
  /// what has not been vetted. `caution` would say "changes the system" over a
  /// command the model has just described as not doing that, and `unknown`
  /// would say nothing was recognised when something was. All the lift does is
  /// withhold a read's [claimedEffect].
  AgentCommandRisk _unvettedFloor(AgentCommandRisk risk) {
    if (sessionId == null) return risk;
    return risk == AgentCommandRisk.readOnly
        ? AgentCommandRisk.unvettedHost
        : risk;
  }

  /// True when the resolved server target is a configured `Spi.local` server.
  final bool targetIsLocal;

  /// This device holds the app's own stores, the user's keys and their
  /// files: a read-only command there is still one they did not see.
  bool get onThisDevice => serverId == LocalDevice.id || targetIsLocal;

  /// What the call is said to do, for the permissions: a read only when the
  /// model calls it safe, nothing about it says otherwise and it is not on
  /// this device; a danger when either reader says so. The command's shape is
  /// weighed again there.
  LlmEffect get claimedEffect => switch (risk) {
    AgentCommandRisk.destructive => LlmEffect.danger,
    AgentCommandRisk.readOnly when modelSafeToRun && !onThisDevice =>
      LlmEffect.read,
    _ => LlmEffect.change,
  };

  /// The command's shape as `fl_pi_llm::permissions::risk` reads it: the
  /// same reading the monitor agent's Agent mode asks by.
  @visibleForTesting
  static AgentCommandRisk classifyRisk(String command) =>
      switch (LlmPermissionRules.classify(command)) {
        LlmCommandRisk.readOnly => AgentCommandRisk.readOnly,
        LlmCommandRisk.unknown => AgentCommandRisk.unknown,
        LlmCommandRisk.caution => AgentCommandRisk.caution,
        LlmCommandRisk.destructive => AgentCommandRisk.destructive,
      };
}

@immutable
class AgentCommandResult {
  const AgentCommandResult({
    required this.command,
    required this.stdout,
    required this.stderr,
    required this.duration,
    this.exitCode,
    this.cancelled = false,
    this.timedOut = false,
    this.truncated = false,
    this.mayStillRun = false,
  });

  final String command;
  final int? exitCode;
  final String stdout;
  final String stderr;
  final Duration duration;
  final bool cancelled;
  final bool timedOut;
  final bool truncated;

  /// Stopped, but not confirmed to have stopped on the server — see
  /// `ExecResult.mayStillRun`.
  final bool mayStillRun;

  bool get succeeded => !cancelled && !timedOut && exitCode == 0;

  String get displayOutput {
    final buffer = StringBuffer();
    if (stdout.trim().isNotEmpty) buffer.write(stdout.trimRight());
    if (stderr.trim().isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer.write(stderr.trimRight());
    }
    return buffer.toString();
  }

  String toToolMessage() {
    return jsonEncode({
      'command': command,
      'exit_code': exitCode,
      'cancelled': cancelled,
      if (mayStillRun) 'may_still_run': true,
      'timed_out': timedOut,
      'output_truncated': truncated,
      'duration_ms': duration.inMilliseconds,
      'stdout': stdout,
      'stderr': stderr,
    });
  }
}
