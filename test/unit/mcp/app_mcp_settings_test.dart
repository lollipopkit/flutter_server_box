import 'package:fl_lib/fl_lib.dart' show HighlightTheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/keybinding.dart';
import 'package:server_box/data/model/app/motion.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tray.dart';
import 'package:server_box/data/model/server/server_picker_sort.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/provider/app/keybindings.dart';
import 'package:server_box/data/provider/app_mcp/app_mcp_settings.dart';
import 'package:server_box/data/res/setting_range.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

void main() {
  late ProviderContainer container;
  late Map<String, McpPreference> prefs;

  setUp(() async {
    await openTestDb();
    container = ProviderContainer();
    prefs = mcpPreferences(container);
  });

  tearDown(() async {
    container.dispose();
    await closeTestDb();
  });

  group('mcpPreferences', () {
    test('reads and writes boolean preferences and rejects non-booleans', () {
      final pref = prefs[Stores.setting.editorSoftWrap.key]!;
      expect(pref.schema, {'type': 'boolean'});

      final initial = pref.read() as bool;
      expect(pref.write(!initial), isTrue);
      expect(pref.read(), !initial);
      expect(pref.write('true'), isFalse);
      expect(pref.write(1), isFalse);
      expect(pref.write(null), isFalse);
      expect(pref.read(), !initial);
    });

    test('validates integer enum choices for retry count and update interval', () {
      final retry = prefs[Stores.setting.maxRetryCount.key]!;
      expect(retry.write(5), isTrue);
      expect(retry.read(), 5);
      expect(retry.write(-1), isFalse);
      expect(retry.write(10), isFalse);
      expect(retry.write('5'), isFalse);

      final interval = prefs[Stores.setting.serverStatusUpdateInterval.key]!;
      expect(interval.write(0), isTrue);
      expect(interval.read(), 0);
      expect(interval.write(1), isFalse);
      expect(interval.write(10), isTrue);
      expect(interval.write(11), isFalse);
    });

    test('validates bounded doubles and timeout integer range', () {
      final fontSize = prefs[Stores.setting.termFontSize.key]!;
      expect(fontSize.write(SettingRange.fontSize.min), isTrue);
      expect(fontSize.read(), SettingRange.fontSize.min);
      expect(fontSize.write(SettingRange.fontSize.max), isTrue);
      expect(fontSize.write(SettingRange.fontSize.min - 1), isFalse);
      expect(fontSize.write(SettingRange.fontSize.max + 1), isFalse);

      final lineHeight = prefs[Stores.setting.termLineHeight.key]!;
      expect(lineHeight.write(TerminalLook.minLineHeight), isTrue);
      expect(lineHeight.write(TerminalLook.maxLineHeight), isTrue);
      expect(lineHeight.write(TerminalLook.minLineHeight - 0.1), isFalse);
      expect(lineHeight.write(TerminalLook.maxLineHeight + 0.1), isFalse);

      final timeout = prefs[Stores.setting.timeout.key]!;
      expect(timeout.write(SettingRange.timeout.min), isTrue);
      expect(timeout.write(SettingRange.timeout.max), isTrue);
      expect(timeout.write(SettingRange.timeout.min - 1), isFalse);
      expect(timeout.write(SettingRange.timeout.min.toDouble() + 0.5), isFalse);
    });

    test('encodes and validates terminal theme, palette, and sort fields', () {
      final termTheme = prefs[Stores.setting.termTheme.key]!;
      expect(termTheme.write(TerminalThemeMode.dark.name), isTrue);
      expect(termTheme.read(), TerminalThemeMode.dark.name);
      expect(termTheme.write('invalid_theme'), isFalse);

      final lightPalette = prefs[Stores.setting.termPaletteLightId.key]!;
      final builtinId = TerminalPalettes.builtin.first.id;
      expect(lightPalette.write(builtinId), isTrue);
      expect(lightPalette.read(), builtinId);
      expect(lightPalette.write('nonexistent-palette-id'), isFalse);

      final sortBy = prefs[Stores.setting.sshPageSortBy.key]!;
      final field = ServerPickerSortField.values.first.name;
      expect(sortBy.write(field), isTrue);
      expect(sortBy.read(), field);
      expect(sortBy.write('unknown'), isFalse);
    });

    test('validates locale, layout style, grid metric, motion, and editor themes', () {
      final locale = prefs[Stores.setting.locale.key]!;
      expect(locale.write(''), isTrue);
      expect(locale.write('en'), isTrue);
      expect(locale.read(), 'en');
      expect(locale.write('xx_INVALID'), isFalse);

      final layout = prefs[Stores.setting.statusLayoutStyle.key]!;
      expect(layout.write('bento'), isTrue);
      expect(layout.write('crisp'), isTrue);
      expect(layout.write('compact'), isFalse);

      final gridMetric = prefs[Stores.setting.serverGridMetric.key]!;
      expect(gridMetric.write('mem'), isTrue);
      expect(gridMetric.write('net'), isFalse);

      final motion = prefs[Stores.setting.motionPref.key]!;
      expect(motion.write(MotionPref.reduce.name), isTrue);
      expect(motion.read(), MotionPref.reduce.name);
      expect(motion.write('warp'), isFalse);

      final editorTheme = prefs[Stores.setting.editorTheme.key]!;
      final validTheme = HighlightTheme.values.first.themeMapKey;
      expect(editorTheme.write(validTheme), isTrue);
      expect(editorTheme.write('not-a-theme'), isFalse);
    });

    test('validates homeTabs uniqueness, non-empty, and valid enum names', () {
      final homeTabs = prefs[Stores.setting.homeTabs.key]!;
      expect(homeTabs.write([]), isFalse);
      expect(homeTabs.write(['server', 'server']), isFalse);
      expect(homeTabs.write(['notATab']), isFalse);

      final valid = [AppTab.server.name, AppTab.ssh.name];
      expect(homeTabs.write(valid), isTrue);
      expect(homeTabs.read(), valid);
    });

    test('normalizes trayMetrics order to TrayMetric.values and rejects duplicates', () {
      final trayMetrics = prefs[Stores.setting.trayMetrics.key]!;
      final reversed = TrayMetric.values.reversed.take(2).map((m) => m.name).toList();
      expect(trayMetrics.write(reversed), isTrue);
      final expectedOrder = TrayMetric.values
          .map((m) => m.name)
          .where(reversed.contains)
          .toList();
      expect(trayMetrics.read(), expectedOrder);

      expect(trayMetrics.write([TrayMetric.values.first.name, TrayMetric.values.first.name]), isFalse);
      expect(trayMetrics.write(['invalid']), isFalse);
    });

    test('validates distNameMap as Map<String, String>', () {
      final distMap = prefs[Stores.setting.distNameMap.key]!;
      expect(distMap.write({'ubuntu': 'Ubuntu Linux'}), isTrue);
      expect(distMap.read(), {'ubuntu': 'Ubuntu Linux'});
      expect(distMap.write({'ubuntu': 123}), isFalse);
      expect(distMap.write('not a map'), isFalse);
    });

    test('reads and updates single keybinding and rejects invalid shapes/chords', () {
      final kb = prefs['keybindings']!;
      final editable = KbCommand.values.firstWhere((c) => !c.fixed);

      final before = kb.read() as Map;
      expect(before.containsKey(editable.id), isTrue);

      expect(kb.write({editable.id: 'Ctrl+Shift+K'}), isTrue);
      expect(container.read(keybindingsProvider).chordOf(editable), 'Ctrl+Shift+K');

      // Empty string unbinds
      expect(kb.write({editable.id: ''}), isTrue);
      expect(container.read(keybindingsProvider).chordOf(editable), '');

      // Invalid payloads
      expect(kb.write(<String, String>{}), isFalse);
      expect(kb.write({editable.id: 'not-a-valid-chord-xyz'}), isFalse);
      expect(kb.write({'nonexistent.cmd': 'ctrl+k'}), isFalse);
      expect(kb.write({editable.id: 42}), isFalse);
    });
  });

  group('mcpPreferenceSchema', () {
    test('lists every preference key in enum and oneOf', () {
      final schema = mcpPreferenceSchema(container);
      expect(schema['type'], 'object');
      expect(schema['required'], ['key', 'value']);
      expect(schema['additionalProperties'], isFalse);

      final properties = schema['properties']! as Map<String, Object>;
      final keySchema = properties['key']! as Map<String, Object>;
      final enumKeys = keySchema['enum']! as List<String>;
      expect(enumKeys, unorderedEquals(prefs.keys));

      final oneOf = schema['oneOf']! as List<Object>;
      expect(oneOf.length, prefs.length);
    });
  });
}
