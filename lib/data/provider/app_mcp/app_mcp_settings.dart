import 'package:fl_lib/fl_lib.dart'
    show HighlightTheme, LocaleX, RNodes, StorePropDefault;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/data/model/app/keybinding.dart';
import 'package:server_box/data/model/app/motion.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tray.dart';
import 'package:server_box/data/model/server/server_picker_sort.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/provider/app/keybindings.dart';
import 'package:server_box/data/res/setting_range.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';

/// Wire representation and checked write for one user preference.
class McpPreference {
  const McpPreference(this.schema, this.read, this.write);

  final Map<String, Object> schema;
  final Object Function() read;
  final bool Function(Object?) write;
}

Map<String, McpPreference> mcpPreferences(ProviderContainer container) {
  final preferences = <String, McpPreference>{};
  void add<T extends Object>(
    StorePropDefault<T> prop,
    Map<String, Object> schema,
    T? Function(Object?) decode, {
    Object Function(T)? encode,
  }) {
    preferences[prop.key] = McpPreference(
      schema,
      () {
        final value = prop.get();
        return encode?.call(value) ?? value;
      },
      (raw) {
        final value = decode(raw);
        if (value == null) return false;
        prop.putSync(value);
        if (identical(prop, Stores.setting.textFactor) ||
            identical(prop, Stores.setting.locale)) {
          RNodes.app.notify();
        }
        return true;
      },
    );
  }

  final s = Stores.setting;
  for (final prop in [
    s.editorHighlight,
    s.editorSoftWrap,
    s.closeAfterSave,
    s.sftpShowFoldersFirst,
    s.showHiddenFiles,
    s.sftpOpenLastPath,
    s.trayCompact,
    s.showDistMark,
    s.tmuxShowSelector,
    s.collapseUIDefault,
    s.serverOverview,
    s.serverTabConnBadge,
    s.termMetricsBar,
    s.sshPageSortAsc,
    s.remoteDesktopSortAsc,
  ]) {
    add(prop, {'type': 'boolean'}, (v) => v is bool ? v : null);
  }

  void integer(StorePropDefault<int> prop, List<int> choices) => add(prop, {
    'type': 'integer',
    'enum': choices,
  }, (v) => v is int && choices.contains(v) ? v : null);
  integer(s.maxRetryCount, List.generate(10, (i) => i));
  integer(s.serverStatusUpdateInterval, [0, for (int i = 2; i <= 10; i++) i]);
  void string(StorePropDefault<String> prop, [List<String>? options]) => add(
    prop,
    {'type': 'string', 'enum': ?options},
    (v) => v is String && (options == null || options.contains(v)) ? v : null,
  );
  add(
    s.termTheme,
    {
      'type': 'string',
      'enum': [for (final m in TerminalThemeMode.values) m.name],
    },
    (v) => v is String ? TerminalThemeMode.fromStored(v) : null,
    encode: (m) => m.name,
  );
  void paletteId(StorePropDefault<String> prop) => add(
    prop,
    {
      'type': 'string',
      'description':
          'Built-in palette id (${TerminalPalettes.builtin.map((p) => p.id).join(', ')}) or any installed custom palette id.',
    },
    (v) => v is String &&
            TerminalPalettes.installedOf(s).any((p) => p.id == v)
        ? v
        : null,
  );
  paletteId(s.termPaletteLightId);
  paletteId(s.termPaletteDarkId);
  add(s.termFollowAppBg, {'type': 'boolean'}, (v) => v is bool ? v : null);
  for (final prop in [s.sshPageSortBy, s.remoteDesktopSortBy]) {
    add(
      prop,
      {
        'type': 'string',
        'enum': [for (final f in ServerPickerSortField.values) f.name],
      },
      (v) =>
          v is String && ServerPickerSortField.values.any((f) => f.name == v)
              ? v
              : null,
    );
  }

  void bounded(StorePropDefault<double> prop, ({double min, double max}) r) =>
      add(
        prop,
        {'type': 'number', 'minimum': r.min, 'maximum': r.max},
        (v) => v is num && SettingRange.contains(r, v) ? v.toDouble() : null,
      );
  bounded(s.termFontSize, SettingRange.fontSize);
  bounded(s.editorFontSize, SettingRange.fontSize);
  bounded(s.textFactor, SettingRange.textFactor);
  add(
    s.termLineHeight,
    {
      'type': 'number',
      'minimum': TerminalLook.minLineHeight,
      'maximum': TerminalLook.maxLineHeight,
    },
    (v) =>
        v is num &&
            v >= TerminalLook.minLineHeight &&
            v <= TerminalLook.maxLineHeight
        ? v.toDouble()
        : null,
  );

  string(s.locale, [
    '',
    ...AppLocalizations.supportedLocales.map((l) => l.code),
  ]);
  string(s.statusLayoutStyle, const ['bento', 'crisp']);
  string(s.serverGridMetric, const ['cpu', 'mem', 'disk', 'temp']);
  const timeout = SettingRange.timeout;
  add(s.timeout, {
    'type': 'integer',
    'minimum': timeout.min,
    'maximum': timeout.max,
  }, (v) => v is int && SettingRange.contains(timeout, v) ? v : null);
  final tabs = AppTab.values.map((t) => t.name).toList();
  add(
    s.homeTabs,
    {
      'type': 'array',
      'minItems': 1,
      'uniqueItems': true,
      'items': {'type': 'string', 'enum': tabs},
    },
    (v) =>
        v is List &&
            v.isNotEmpty &&
            v.every(tabs.contains) &&
            v.toSet().length == v.length
        ? AppTab.parseAppTabsFromObj(v)
        : null,
    encode: (value) => value.map((t) => t.name).toList(),
  );
  final shortcuts = {
    for (final cmd in KbCommand.values)
      if (!cmd.fixed) cmd.id: cmd,
  };
  preferences['keybindings'] = McpPreference(
    {
      'type': 'object',
      'maxProperties': 1,
      'minProperties': 1,
      'propertyNames': {'enum': shortcuts.keys.toList()},
      'additionalProperties': {'type': 'string'},
      'description':
          'One shortcut: its command and a chord such as "ctrl+shift+k", or "" to unbind it.',
    },
    () {
      final state = container.read(keybindingsProvider);
      return {for (final cmd in shortcuts.values) cmd.id: state.chordOf(cmd)};
    },
    (raw) {
      if (raw is! Map || raw.length != 1) return false;
      final cmd = shortcuts[raw.keys.single];
      final chord = raw.values.single;
      if (cmd == null ||
          chord is! String ||
          (chord.isNotEmpty && KbChord.activator(chord) == null)) {
        return false;
      }
      container.read(keybindingsProvider.notifier).bind(cmd, chord);
      return true;
    },
  );
  string(s.editorFontFamily);
  final editorThemes = [for (final t in HighlightTheme.values) t.themeMapKey];
  string(s.editorTheme, editorThemes);
  string(s.editorDarkTheme, editorThemes);
  string(s.trayChart, [
    '',
    for (final m in TrayMetric.values)
      if (m.chartable) m.name,
  ]);
  add(
    s.motionPref,
    {'type': 'string', 'enum': MotionPref.values.map((p) => p.name).toList()},
    MotionPref.parse,
    encode: (p) => p.name,
  );

  final metrics = TrayMetric.values.map((m) => m.name).toList();
  add(
    s.trayMetrics,
    {
      'type': 'array',
      'uniqueItems': true,
      'items': {'type': 'string', 'enum': metrics},
    },
    (v) =>
        v is List && v.every(metrics.contains) && v.toSet().length == v.length
        ? metrics.where(v.contains).toList()
        : null,
  );
  add(
    s.distNameMap,
    {
      'type': 'object',
      'additionalProperties': {'type': 'string'},
    },
    (v) => v is Map<String, dynamic> && v.values.every((e) => e is String)
        ? Map<String, String>.from(v)
        : null,
  );
  return preferences;
}

/// `app_setting_set`'s input: one preference and a value its own schema takes.
Map<String, Object> mcpPreferenceSchema(ProviderContainer container) {
  final preferences = mcpPreferences(container);
  return {
    'type': 'object',
    'required': ['key', 'value'],
    'additionalProperties': false,
    'properties': {
      'key': {'type': 'string', 'enum': preferences.keys.toList()},
      'value': <String, Object>{},
    },
    'oneOf': [
      for (final entry in preferences.entries)
        {
          'properties': {
            'key': {'const': entry.key},
            'value': entry.value.schema,
          },
        },
    ],
  };
}
