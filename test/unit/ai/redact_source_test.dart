import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/agent/redact_source.dart';

import '../../helpers/llm_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  setUpAll(loadLlmLibForTest);

  setUp(openTestDb);
  tearDown(closeTestDb);

  group('redactRulesJson', () {
    test('reads current store values when overrides are omitted', () async {
      await Stores.setting.agentRedactOff.set(['rule_a']);
      await Stores.setting.agentRedactAllow.set(['example.com']);
      await Stores.setting.agentRedactRules.set([
        {'name': 'tok', 'pattern': r'TOK_[0-9]+', 'label': 'TOK'},
      ]);

      final decoded = jsonDecode(redactRulesJson()) as Map<String, dynamic>;
      expect(decoded['enabled'], isTrue);
      expect(decoded['off'], ['rule_a']);
      expect(decoded['allow'], ['example.com']);
      expect(decoded['custom'], [
        {'name': 'tok', 'pattern': r'TOK_[0-9]+', 'label': 'TOK'},
      ]);
    });

    test('uses explicit overrides instead of store values', () async {
      await Stores.setting.agentRedactOff.set(['stored_off']);
      final decoded = jsonDecode(
        redactRulesJson(
          off: const ['x'],
          allow: const ['y'],
          custom: const [
            {'name': 'c', 'pattern': 'abc', 'label': 'C'},
          ],
        ),
      ) as Map<String, dynamic>;

      expect(decoded['enabled'], isTrue);
      expect(decoded['off'], ['x']);
      expect(decoded['allow'], ['y']);
      expect(decoded['custom'], [
        {'name': 'c', 'pattern': 'abc', 'label': 'C'},
      ]);
    });
  });

  group('LocalRedactSource', () {
    test('enabled and setEnabled read and write agentRedact setting', () async {
      final src = LocalRedactSource();
      final initial = src.enabled;
      await src.setEnabled(!initial);
      expect(src.enabled, !initial);
      expect(Stores.setting.agentRedact.fetch(), !initial);

      await src.setEnabled(initial);
      expect(src.enabled, initial);
    });

    test('load returns stored rules as JSON', () async {
      await Stores.setting.agentRedactOff.set(['jwt']);
      await Stores.setting.agentRedactAllow.set(['127.0.0.1']);

      final src = LocalRedactSource();
      final raw = await src.load();
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, dynamic>;
      expect(decoded['enabled'], isTrue);
      expect(decoded['off'], ['jwt']);
      expect(decoded['allow'], ['127.0.0.1']);
      expect(decoded['custom'], isEmpty);
    });

    test('save validates and persists valid rules', () async {
      final src = LocalRedactSource();
      final payload = jsonEncode({
        'off': ['aws_key'],
        'allow': ['localhost'],
        'custom': [
          {'name': 'my_secret', 'pattern': r'SECRET_[A-Z0-9]+', 'label': 'SEC'},
          'ignored_non_map',
        ],
      });

      final err = await src.save(payload);
      expect(err, isNull);
      expect(Stores.setting.agentRedactOff.fetch(), ['aws_key']);
      expect(Stores.setting.agentRedactAllow.fetch(), ['localhost']);
      expect(Stores.setting.agentRedactRules.fetch(), [
        {'name': 'my_secret', 'pattern': r'SECRET_[A-Z0-9]+', 'label': 'SEC'},
      ]);
    });

    test('save(null) clears stored rules', () async {
      await Stores.setting.agentRedactOff.set(['jwt']);
      await Stores.setting.agentRedactAllow.set(['foo']);
      await Stores.setting.agentRedactRules.set([
        {'name': 'k', 'pattern': 'abc', 'label': 'K'},
      ]);

      final src = LocalRedactSource();
      final err = await src.save(null);
      expect(err, isNull);
      expect(Stores.setting.agentRedactOff.fetch(), isEmpty);
      expect(Stores.setting.agentRedactAllow.fetch(), isEmpty);
      expect(Stores.setting.agentRedactRules.fetch(), isEmpty);
    });

    test('save rejects invalid regex and leaves stored rules untouched', () async {
      await Stores.setting.agentRedactOff.set(['kept']);
      await Stores.setting.agentRedactAllow.set(['kept.local']);

      final src = LocalRedactSource();
      final bad = jsonEncode({
        'off': ['changed'],
        'allow': ['changed.local'],
        'custom': [
          {'name': 'broken', 'pattern': '[unclosed', 'label': 'BAD'},
        ],
      });

      final err = await src.save(bad);
      expect(err, isNotNull);
      expect(err, isNotEmpty);
      // Store was not overwritten on validation failure.
      expect(Stores.setting.agentRedactOff.fetch(), ['kept']);
      expect(Stores.setting.agentRedactAllow.fetch(), ['kept.local']);
      expect(Stores.setting.agentRedactRules.fetch(), isEmpty);
    });
  });
}
