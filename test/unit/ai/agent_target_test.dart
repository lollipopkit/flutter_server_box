import 'package:fl_pi_llm/fl_pi_llm.dart' show LlmException;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/local/device.dart';
import 'package:server_box/data/model/ai/agent_command.dart';
import 'package:server_box/data/provider/ai/agent_target.dart';

void main() {
  group('AgentSshTarget.fromArguments', () {
    test('resolves ConfiguredServerTarget when server_id is provided', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'server_id': 'srv-42', 'command': 'uptime'},
      );

      final target = AgentSshTarget.fromArguments(proposal);
      expect(target, isA<ConfiguredServerTarget>());
      expect((target as ConfiguredServerTarget).serverId, 'srv-42');
    });

    test('trims whitespace around server_id', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.readFile,
        args: const {'server_id': '  srv-trim  ', 'path': '/etc/hosts'},
      );

      final target = AgentSshTarget.fromArguments(proposal);
      expect(target, isA<ConfiguredServerTarget>());
      expect((target as ConfiguredServerTarget).serverId, 'srv-trim');
    });

    test('resolves LocalTarget when server_id equals LocalDevice.id', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'server_id': LocalDevice.id, 'command': 'uname -a'},
      );

      final target = AgentSshTarget.fromArguments(proposal);
      expect(target, isA<LocalTarget>());
    });

    test('resolves AdHocSessionTarget when session_id is provided', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'session_id': 'sess-abc', 'command': 'ls'},
      );

      final target = AgentSshTarget.fromArguments(proposal);
      expect(target, isA<AdHocSessionTarget>());
      expect((target as AdHocSessionTarget).sessionId, 'sess-abc');
    });

    test('throws LlmException when both server_id and session_id are set', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {
          'server_id': 'srv-1',
          'session_id': 'sess-1',
          'command': 'whoami',
        },
      );

      expect(
        () => AgentSshTarget.fromArguments(proposal),
        throwsA(
          isA<LlmException>().having(
            (e) => e.message,
            'message',
            allOf(contains('server_id'), contains('session_id')),
          ),
        ),
      );
    });

    test('throws LlmException when neither server_id nor session_id is set', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'command': 'whoami'},
      );

      expect(
        () => AgentSshTarget.fromArguments(proposal),
        throwsA(isA<LlmException>()),
      );
    });

    test('treats blank server_id and blank session_id as missing', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'server_id': '   ', 'session_id': '', 'command': 'whoami'},
      );

      expect(
        () => AgentSshTarget.fromArguments(proposal),
        throwsA(isA<LlmException>()),
      );
    });

    test('ignores blank session_id when server_id is valid', () {
      final proposal = AgentCommand.forTool(
        kind: AgentToolKind.shell,
        args: const {'server_id': 'srv-ok', 'session_id': '  ', 'command': 'id'},
      );

      final target = AgentSshTarget.fromArguments(proposal);
      expect(target, isA<ConfiguredServerTarget>());
      expect((target as ConfiguredServerTarget).serverId, 'srv-ok');
    });
  });
}
