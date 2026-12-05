import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/server/monitor/monitor_agent.dart';

void main() {
  group('agent events', () {
    test('a data frame is its JSON object', () {
      expect(MonitorHttpClient.sseData('data: {"type":"resync"}'), {'type': 'resync'});
      // Split over lines, as the format allows.
      expect(MonitorHttpClient.sseData('data: {"type":\ndata: "flow"}'), {'type': 'flow'});
    });

    test('comments and anything else are nothing', () {
      expect(MonitorHttpClient.sseData(': ok'), isNull);
      expect(MonitorHttpClient.sseData(': ping'), isNull);
      expect(MonitorHttpClient.sseData('data: not json'), isNull);
      expect(MonitorHttpClient.sseData('data: [1]'), isNull);
    });
  });

  group('agent tasks', () {
    final flow = {
      'id': 'f1',
      'title': 'Disk usage',
      'status': 'waiting',
      'line': 'Checking /var',
      'areas': ['files'],
      'mode': 'manual',
      'createdAt': '2026-10-12T08:00:00.123456789+00:00',
      'updatedAt': '2026-10-12T08:01:00+00:00',
      'startedAt': null,
      'finishedAt': null,
      'waiting': 'sudo',
    };

    test('a list reads as the agent wrote it', () {
      final list = MonitorAgentFlows.fromJson({
        'flows': [flow],
        'configured': true,
        'maxRunning': 3,
        'hostname': 'h',
        'defaultMode': 'auto',
        'bypassAllowed': false,
      });
      expect(list.configured, isTrue);
      expect(list.next, isNull, reason: 'an agent that does not page lists it all');
      expect(list.defaultMode, LlmPermissionMode.auto);
      final f = list.flows.single;
      expect((f.id, f.title, f.status, f.waiting), ('f1', 'Disk usage', MonitorAgentStatus.waiting, MonitorAgentAsk.sudo));
      expect(f.status.active, isTrue);
      expect(f.updatedAt.toUtc(), DateTime.utc(2026, 10, 12, 8, 1));
    });

    test('a page says where the next one starts', () {
      final page = MonitorAgentFlows.fromJson({'flows': [flow], 'configured': true, 'next': '2026-10-12T08:01:00+00:00|f1'});
      expect(page.next, '2026-10-12T08:01:00+00:00|f1');
    });

    test('an unknown status is a finished one, not an active one', () {
      expect(MonitorAgentStatus.of('later'), MonitorAgentStatus.done);
      expect(MonitorAgentStatus.of('cancelled').active, isFalse);
    });

    test('a detail carries its entries, what it waits on and its output', () {
      final d = MonitorAgentDetail.fromJson({
        'flow': flow,
        'entries': [
          {'id': '7', 'parentId': null, 'type': 'message', 'seq': 7, 'timestamp': 1, 'message': {'role': 'user', 'content': [{'type': 'text', 'text': 'hi'}]}},
        ],
        'pending': {
          'id': 'p1',
          'kind': 'danger',
          'toolCallId': 'c1',
          'title': 'Remove',
          'command': 'rm -rf /tmp/x',
          'alternatives': ['rm -ri /tmp/x'],
          'confirmText': 'host',
        },
        'output': {'toolCallId': 'c1', 'lines': [[1, 'a'], [2, 'b']], 'omitted': 3},
      });
      expect(d.entries.single.id, '7');
      final p = d.pending!;
      expect((p.kind, p.command, p.confirmText), (MonitorAgentAsk.danger, 'rm -rf /tmp/x', 'host'));
      expect(p.alternatives, ['rm -ri /tmp/x']);
      expect(d.output!.lines, ['a', 'b']);
      expect(d.output!.omitted, 3);
    });

    test('a plan lists its steps; a question its options', () {
      final plan = MonitorAgentPending.fromJson({
        'id': 'p',
        'kind': 'confirm',
        'steps': [
          {'text': 'Look', 'command': 'df -h'},
          {'text': 'Think'},
        ],
      });
      expect(plan.kind, MonitorAgentAsk.confirm);
      expect(plan.command, isNull);
      expect(plan.steps.map((s) => (s.text, s.command)), [('Look', 'df -h'), ('Think', null)]);
      final ask = MonitorAgentPending.fromJson({
        'id': 'q',
        'kind': 'clarify',
        'options': [
          {'label': 'A', 'hint': 'first'},
          {'label': 'B'},
        ],
      });
      expect(ask.kind, MonitorAgentAsk.clarify);
      expect(ask.options.map((o) => (o.label, o.hint)), [('A', 'first'), ('B', null)]);
      expect(MonitorAgentAsk.of('later'), MonitorAgentAsk.unknown);
      expect(MonitorAgentAsk.of(null), MonitorAgentAsk.unknown);
      expect(MonitorAgentPending.fromJson({'id': 'u', 'kind': 'future'}).kind, MonitorAgentAsk.unknown);
      expect(MonitorAgentFlow.fromJson({...flow, 'waiting': null}).waiting, isNull);
      expect(MonitorAgentFlow.fromJson({...flow, 'waiting': 'future'}).waiting, MonitorAgentAsk.unknown);
    });
  });

  group('agent permissions', () {
    // As `monitor/src/agent_mode/permissions.rs` writes it.
    const answer = {
      'permissions': {
        'defaultMode': 'auto',
        'disableBypass': true,
        'rules': {
          'allow': ['systemctl status *'],
          'ask': [],
          'deny': ['rm -rf *'],
        },
        'autoMode': {
          'soft_deny': [r'$defaults', 'no reboots'],
        },
      },
      'defaults': {
        'environment': ['a'],
        'allow': ['b', 'c'],
        'soft_deny': ['d'],
        'hard_deny': ['e'],
      },
    };

    test('is read as the agent wrote it', () {
      final view = LlmPermissionsView.fromJson(answer);
      final p = view.permissions;
      expect(p.defaultMode, LlmPermissionMode.auto);
      expect(p.disableBypass, isTrue);
      expect(p.allow, ['systemctl status *']);
      expect(p.deny, ['rm -rf *']);
      expect(p.autoMode, {
        LlmAutoRuleKind.softDeny: [r'$defaults', 'no reboots'],
      });
      expect(view.defaults[LlmAutoRuleKind.allow], ['b', 'c']);
    });

    test('goes back in the shape the agent takes', () {
      final p = LlmPermissionsView.fromJson(answer).permissions;
      // The agent refuses unknown fields; an absent auto list is the
      // built-in one, so only those set are sent.
      expect(p.toJson(), {
        'defaultMode': 'auto',
        'disableBypass': true,
        'rules': {
          'allow': ['systemctl status *'],
          'ask': <String>[],
          'deny': ['rm -rf *'],
        },
        'autoMode': {
          'soft_deny': [r'$defaults', 'no reboots'],
        },
      });
    });

    test('what this app does not know goes back as it came', () {
      final p = LlmPermissions.fromJson(const {
        'defaultMode': 'plan',
        'judgeModel': 'x',
        'rules': {'allow': [], 'ask': [], 'deny': [], 'sudo': ['apt *']},
        'autoMode': {'extra': ['y']},
      });
      expect(p.defaultMode, isNull);
      final sent = p.copyWith(allow: ['ls *']).toJson();
      expect(sent['defaultMode'], 'plan');
      expect(sent['judgeModel'], 'x');
      expect(sent['rules'], {
        'allow': ['ls *'],
        'ask': <String>[],
        'deny': <String>[],
        'sudo': ['apt *'],
      });
      expect(sent['autoMode'], {
        'extra': ['y'],
      });
      expect(p.copyWith(defaultMode: LlmPermissionMode.auto).toJson()['defaultMode'], 'auto');
    });

    test('an agent that has none is the defaults', () {
      final p = LlmPermissionsView.fromJson(const {}).permissions;
      expect(p.defaultMode, LlmPermissionMode.manual);
      expect(p.disableBypass, isFalse);
      expect(p.autoMode, isEmpty);
    });
  });

  group('agent answers', () {
    test('encodes every answer variant with pendingId and wire keys', () {
      expect(const MonitorAgentRunAnswer().toJson('p1'), {
        'id': 'p1',
        'action': 'run',
      });
      expect(const MonitorAgentRunAnswer(confirm: 'prod').toJson('p1'), {
        'id': 'p1',
        'action': 'run',
        'confirm': 'prod',
      });
      expect(const MonitorAgentAlwaysAnswer().toJson('p1'), {
        'id': 'p1',
        'action': 'always',
      });
      expect(const MonitorAgentCancelAnswer().toJson('p1'), {
        'id': 'p1',
        'action': 'cancel',
      });
      expect(const MonitorAgentAlternativeAnswer(2).toJson('p1'), {
        'id': 'p1',
        'action': 'alternative',
        'index': 2,
      });
      expect(const MonitorAgentPickAnswer(0).toJson('p1'), {
        'id': 'p1',
        'action': 'pick',
        'index': 0,
      });
      expect(
        const MonitorAgentPasswordAnswer('sec', remember: true).toJson('p1'),
        {
          'id': 'p1',
          'action': 'password',
          'password': 'sec',
          'remember': true,
        },
      );
    });
  });
}
