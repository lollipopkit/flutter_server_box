import 'dart:convert';

/// Semantic tone matching `sbm_plugin_sdk::UiTone`.
enum PluginUiTone {
  neutral,
  primary,
  success,
  warning,
  danger,
  info;

  static PluginUiTone? tryParse(Object? raw) => switch (raw) {
    'neutral' => PluginUiTone.neutral,
    'primary' => PluginUiTone.primary,
    'success' => PluginUiTone.success,
    'warning' => PluginUiTone.warning,
    'danger' => PluginUiTone.danger,
    'info' => PluginUiTone.info,
    _ => null,
  };
}

/// Option item shared by [PluginUiTabs], [PluginUiSelect], and [PluginUiChipGroup].
final class PluginUiOption {
  final String value;
  final String label;

  const PluginUiOption({required this.value, required this.label});

  static PluginUiOption fromMap(Map<String, Object?> map) => PluginUiOption(
    value: map['value'] as String? ?? '',
    label: map['label'] as String? ?? '',
  );
}

/// Sort option item used by [PluginUiSort].
final class PluginUiSortOption {
  final String value;
  final String label;
  final String? icon;
  final bool? defaultDesc;

  const PluginUiSortOption({
    required this.value,
    required this.label,
    this.icon,
    this.defaultDesc,
  });

  static PluginUiSortOption fromMap(Map<String, Object?> map) =>
      PluginUiSortOption(
        value: map['value'] as String? ?? '',
        label: map['label'] as String? ?? '',
        icon: map['icon'] as String?,
        defaultDesc: map['defaultDesc'] as bool?,
      );
}

/// Native confirmation prompt displayed before executing a remote action.
final class PluginUiConfirmSpec {
  final String title;
  final String message;
  final String? confirmLabel;
  final bool destructive;

  const PluginUiConfirmSpec({
    required this.title,
    required this.message,
    this.confirmLabel,
    this.destructive = false,
  });

  static PluginUiConfirmSpec fromMap(Map<String, Object?> map) =>
      PluginUiConfirmSpec(
        title: map['title'] as String? ?? '',
        message: map['message'] as String? ?? '',
        confirmLabel: map['confirmLabel'] as String?,
        destructive: map['destructive'] as bool? ?? false,
      );
}

/// Declarative action executed locally (0ms in Riverpod) or remotely (`ui.action`).
sealed class PluginUiActionSpec {
  const PluginUiActionSpec();

  static PluginUiActionSpec? tryParse(Object? raw) {
    if (raw is! Map<String, Object?>) return null;
    return fromMap(raw);
  }

  static PluginUiActionSpec fromMap(Map<String, Object?> map) {
    return switch (map['kind']) {
      'set' => PluginUiActionSet(
        key: map['key'] as String? ?? '',
        value: map['value'],
      ),
      'toggle' => PluginUiActionToggle(key: map['key'] as String? ?? ''),
      'openSheet' => PluginUiActionOpenSheet(
        sheet: map['sheet'] as String? ?? '',
        set: _objectMap(map['set']),
        fromRow: _stringMap(map['fromRow']),
      ),
      'closeSheet' => const PluginUiActionCloseSheet(),
      'pushPage' => PluginUiActionPushPage(
        page: map['page'] as String? ?? '',
        set: _objectMap(map['set']),
        fromRow: _stringMap(map['fromRow']),
      ),
      'popPage' => const PluginUiActionPopPage(),
      'copy' => PluginUiActionCopy(text: map['text'] as String? ?? ''),
      'remote' => PluginUiActionRemote(
        action: map['action'] as String? ?? '',
        sendKeys: _stringList(map['sendKeys']),
        args: _objectMap(map['args']),
        fromRow: _stringMap(map['fromRow']),
        confirm: map['confirm'] is Map<String, Object?>
            ? PluginUiConfirmSpec.fromMap(map['confirm']! as Map<String, Object?>)
            : null,
      ),
      final kind => throw FormatException('Unsupported UI action kind: $kind'),
    };
  }
}

final class PluginUiActionSet extends PluginUiActionSpec {
  final String key;
  final Object? value;
  const PluginUiActionSet({required this.key, required this.value});
}

final class PluginUiActionToggle extends PluginUiActionSpec {
  final String key;
  const PluginUiActionToggle({required this.key});
}

final class PluginUiActionOpenSheet extends PluginUiActionSpec {
  final String sheet;
  final Map<String, Object?> set;
  final Map<String, String> fromRow;
  const PluginUiActionOpenSheet({
    required this.sheet,
    this.set = const {},
    this.fromRow = const {},
  });
}

final class PluginUiActionCloseSheet extends PluginUiActionSpec {
  const PluginUiActionCloseSheet();
}

final class PluginUiActionPushPage extends PluginUiActionSpec {
  final String page;
  final Map<String, Object?> set;
  final Map<String, String> fromRow;
  const PluginUiActionPushPage({
    required this.page,
    this.set = const {},
    this.fromRow = const {},
  });
}

final class PluginUiActionPopPage extends PluginUiActionSpec {
  const PluginUiActionPopPage();
}

final class PluginUiActionCopy extends PluginUiActionSpec {
  final String text;
  const PluginUiActionCopy({required this.text});
}

final class PluginUiActionRemote extends PluginUiActionSpec {
  final String action;
  final List<String> sendKeys;
  final Map<String, Object?> args;
  final Map<String, String> fromRow;
  final PluginUiConfirmSpec? confirm;
  const PluginUiActionRemote({
    required this.action,
    this.sendKeys = const [],
    this.args = const {},
    this.fromRow = const {},
    this.confirm,
  });
}

/// Overflow menu action inside [PluginUiItemList].
final class PluginUiItemMenuAction {
  final String label;
  final String? icon;
  final bool destructive;
  final PluginUiActionSpec action;

  const PluginUiItemMenuAction({
    required this.label,
    this.icon,
    this.destructive = false,
    required this.action,
  });

  static PluginUiItemMenuAction fromMap(Map<String, Object?> map) =>
      PluginUiItemMenuAction(
        label: map['label'] as String? ?? '',
        icon: map['icon'] as String?,
        destructive: map['destructive'] as bool? ?? false,
        action: PluginUiActionSpec.fromMap(
          map['action'] as Map<String, Object?>? ?? const {},
        ),
      );
}

/// AppBar action button declared on [PluginUiSpec].
final class PluginUiHeaderAction {
  final String id;
  final String label;
  final String icon;
  final PluginUiActionSpec action;

  const PluginUiHeaderAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.action,
  });

  static PluginUiHeaderAction fromMap(Map<String, Object?> map) =>
      PluginUiHeaderAction(
        id: map['id'] as String? ?? '',
        label: map['label'] as String? ?? '',
        icon: map['icon'] as String? ?? '',
        action: PluginUiActionSpec.fromMap(
          map['action'] as Map<String, Object?>? ?? const {},
        ),
      );
}

/// Floating action button (narrow) / primary toolbar button (wide) on [PluginUiSpec].
final class PluginUiFabSpec {
  final String label;
  final String icon;
  final PluginUiActionSpec action;

  const PluginUiFabSpec({
    required this.label,
    required this.icon,
    required this.action,
  });

  static PluginUiFabSpec fromMap(Map<String, Object?> map) => PluginUiFabSpec(
    label: map['label'] as String? ?? '',
    icon: map['icon'] as String? ?? '',
    action: PluginUiActionSpec.fromMap(
      map['action'] as Map<String, Object?>? ?? const {},
    ),
  );
}

/// Column definition for a virtualized, sortable, responsive [PluginUiDataTable].
final class PluginUiDataColumn {
  final String key;
  final String label;
  final int flex;
  final bool numeric;
  final bool monospace;
  final bool badge;
  final bool progress;
  final bool sortable;
  final bool hideOnNarrow;

  const PluginUiDataColumn({
    required this.key,
    required this.label,
    this.flex = 1,
    this.numeric = false,
    this.monospace = false,
    this.badge = false,
    this.progress = false,
    this.sortable = false,
    this.hideOnNarrow = false,
  });

  static PluginUiDataColumn fromMap(Map<String, Object?> map) =>
      PluginUiDataColumn(
        key: map['key'] as String? ?? '',
        label: map['label'] as String? ?? '',
        flex: ((map['flex'] as num?)?.toInt() ?? 1).clamp(1, 12),
        numeric: map['numeric'] as bool? ?? false,
        monospace: map['monospace'] as bool? ?? false,
        badge: map['badge'] as bool? ?? false,
        progress: map['progress'] as bool? ?? false,
        sortable: map['sortable'] as bool? ?? false,
        hideOnNarrow: map['hideOnNarrow'] as bool? ?? false,
      );
}

/// Declarative native UI node mirroring `sbm_plugin_sdk::UiNode`.
sealed class PluginUiNode {
  const PluginUiNode();

  static PluginUiNode parseJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('UI root must be a JSON object');
    }
    return fromMap(decoded);
  }

  static PluginUiNode fromMap(Map<String, Object?> map) {
    final type = map['type'];
    return switch (type) {
      'column' => PluginUiColumn(
        spacing: (map['spacing'] as num?)?.toDouble(),
        children: _children(map['children']),
      ),
      'row' => PluginUiRow(
        spacing: (map['spacing'] as num?)?.toDouble(),
        justify: map['justify'] as String?,
        children: _children(map['children']),
      ),
      'grid' => PluginUiGrid(
        columns: (map['columns'] as num?)?.toInt() ?? 2,
        spacing: (map['spacing'] as num?)?.toDouble(),
        children: _children(map['children']),
      ),
      'card' => PluginUiCard(
        title: map['title'] as String?,
        subtitle: map['subtitle'] as String?,
        children: _children(map['children']),
      ),
      'settingsGroup' => PluginUiSettingsGroup(
        title: map['title'] as String?,
        children: _children(map['children']),
      ),
      'listTile' => PluginUiListTile(
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        leadingIcon:
            map['leading_icon'] as String? ?? map['leadingIcon'] as String?,
        trailingText:
            map['trailing_text'] as String? ?? map['trailingText'] as String?,
        actionId: map['action_id'] as String? ?? map['actionId'] as String?,
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'kvRow' => PluginUiKvRow(
        label: map['label'] as String? ?? '',
        value: map['value'] as String? ?? '',
        valueKey: map['valueKey'] as String?,
        monospace: map['monospace'] as bool? ?? false,
      ),
      'stat' => PluginUiStat(
        label: map['label'] as String? ?? '',
        value: map['value'] as String? ?? '',
        valueKey: map['valueKey'] as String?,
        delta: map['delta'] as String?,
        deltaKey: map['deltaKey'] as String?,
        tone: PluginUiTone.tryParse(map['tone']),
      ),
      'badge' => PluginUiBadge(
        text: map['text'] as String? ?? '',
        textKey: map['textKey'] as String?,
        icon: map['icon'] as String?,
        tone: PluginUiTone.tryParse(map['tone']),
      ),
      'text' => PluginUiText(
        text: map['text'] as String? ?? '',
        textKey: map['textKey'] as String?,
        style: map['style'] as String?,
        monospace: map['monospace'] as bool? ?? false,
        tone: PluginUiTone.tryParse(map['tone']),
      ),
      'markdown' => PluginUiMarkdown(data: map['data'] as String? ?? ''),
      'logView' => PluginUiLogView(
        lines: _stringList(map['lines']),
        linesKey: map['linesKey'] as String?,
      ),
      'progress' => PluginUiProgress(
        value: (map['value'] as num?)?.toDouble(),
        valueKey: map['valueKey'] as String?,
        label: map['label'] as String?,
      ),
      'button' => PluginUiButton(
        id: map['id'] as String? ?? '',
        label: map['label'] as String? ?? '',
        icon: map['icon'] as String?,
        primary: map['primary'] as bool? ?? false,
        destructive: map['destructive'] as bool? ?? false,
        disabled: map['disabled'] as bool? ?? false,
        disabledKey: map['disabledKey'] as String?,
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'input' => PluginUiInput(
        id: map['id'] as String? ?? '',
        label: map['label'] as String?,
        placeholder: map['placeholder'] as String?,
        value: map['value'] as String? ?? '',
        bind: map['bind'] as String?,
        obscure: map['obscure'] as bool? ?? false,
      ),
      'switch' => PluginUiSwitch(
        id: map['id'] as String? ?? '',
        label: map['label'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        value: map['value'] as bool? ?? false,
        bind: map['bind'] as String?,
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'table' => PluginUiTable(
        columns: _stringList(map['columns']),
        rows: (map['rows'] as List<Object?>? ?? const [])
            .whereType<List<Object?>>()
            .map(
              (r) => r.map((e) => e?.toString() ?? '').toList(growable: false),
            )
            .toList(growable: false),
      ),
      'tabs' => PluginUiTabs(
        id: map['id'] as String? ?? '',
        selected: map['selected'] as String? ?? '',
        bind: map['bind'] as String?,
        options: _options(map['options']),
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'select' => PluginUiSelect(
        id: map['id'] as String? ?? '',
        label: map['label'] as String?,
        value: map['value'] as String? ?? '',
        bind: map['bind'] as String?,
        options: _options(map['options']),
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'chipGroup' => PluginUiChipGroup(
        id: map['id'] as String? ?? '',
        selected: _stringList(map['selected']),
        bind: map['bind'] as String?,
        multi: map['multi'] as bool? ?? false,
        options: _options(map['options']),
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'searchBar' => PluginUiSearchBar(
        id: map['id'] as String? ?? '',
        bind: map['bind'] as String? ?? '',
        placeholder: map['placeholder'] as String?,
      ),
      'sort' => PluginUiSort(
        id: map['id'] as String? ?? '',
        bind: map['bind'] as String?,
        descBind: map['descBind'] as String?,
        value: map['value'] as String?,
        descending: map['descending'] as bool? ?? false,
        options: [
          for (final raw in map['options'] as List<Object?>? ?? const [])
            if (raw is Map<String, Object?>) PluginUiSortOption.fromMap(raw),
        ],
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'dataTable' => PluginUiDataTable(
        id: map['id'] as String? ?? '',
        itemsKey: map['itemsKey'] as String? ?? '',
        itemKey: map['itemKey'] as String? ?? 'id',
        columns: [
          for (final c in map['columns'] as List<Object?>? ?? const [])
            if (c is Map<String, Object?>) PluginUiDataColumn.fromMap(c),
        ],
        sortKeyBind: map['sortKeyBind'] as String?,
        sortDescBind: map['sortDescBind'] as String?,
        rowAction: PluginUiActionSpec.tryParse(map['rowAction']),
        emptyText: map['emptyText'] as String?,
        dense: map['dense'] as bool? ?? false,
      ),
      'cond' => PluginUiCond(
        key: map['key'] as String? ?? '',
        hasEquals: map.containsKey('equals'),
        equals: map['equals'],
        truthy: map['truthy'] as bool?,
        then: _children(map['then']),
        otherwise: _children(map['otherwise']),
      ),
      'sectionHeader' => PluginUiSectionHeader(
        label: map['label'] as String? ?? '',
        countKey: map['countKey'] as String?,
      ),
      'banner' => PluginUiBanner(
        icon: map['icon'] as String?,
        label: map['label'] as String? ?? '',
        title: map['title'] as String? ?? '',
        titleKey: map['titleKey'] as String?,
        trailing: map['trailing'] as String?,
        trailingKey: map['trailingKey'] as String?,
        monospace: map['monospace'] as bool? ?? false,
        tone: PluginUiTone.tryParse(map['tone']),
        action: PluginUiActionSpec.tryParse(map['action']),
      ),
      'expand' => PluginUiExpand(
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        subtitleKey: map['subtitleKey'] as String?,
        icon: map['icon'] as String?,
        children: _children(map['children']),
      ),
      'itemList' => PluginUiItemList(
        id: map['id'] as String? ?? '',
        itemsKey: map['itemsKey'] as String? ?? '',
        itemKey: map['itemKey'] as String? ?? 'id',
        titleField: map['titleField'] as String? ?? 'title',
        subtitleField: map['subtitleField'] as String?,
        subtitlePrefix: map['subtitlePrefix'] as String?,
        subtitleMonospace: map['subtitleMonospace'] as bool? ?? false,
        badgeField: map['badgeField'] as String?,
        tagField: map['tagField'] as String?,
        metaField: map['metaField'] as String?,
        enabledField: map['enabledField'] as String?,
        toggleAction: PluginUiActionSpec.tryParse(map['toggleAction']),
        rowAction: PluginUiActionSpec.tryParse(map['rowAction']),
        menuActions: [
          for (final a in map['menuActions'] as List<Object?>? ?? const [])
            if (a is Map<String, Object?>) PluginUiItemMenuAction.fromMap(a),
        ],
        emptyText: map['emptyText'] as String?,
        emptyIcon: map['emptyIcon'] as String?,
      ),
      'sparkline' => PluginUiSparkline(
        metricKey: map['metricKey'] as String?,
        labels: _labelPairs(map['labels']),
        windowSecs: (map['windowSecs'] as num?)?.toInt(),
        values: _doubleList(map['values']),
        valuesKey: map['valuesKey'] as String?,
        tone: PluginUiTone.tryParse(map['tone']),
        height: (map['height'] as num?)?.toDouble(),
        label: map['label'] as String?,
      ),
      'timeSeriesChart' => PluginUiTimeSeriesChart(
        title: map['title'] as String?,
        series: [
          for (final s in map['series'] as List<Object?>? ?? const [])
            if (s is Map<String, Object?>) PluginUiChartSeries.fromMap(s),
        ],
        windowSecs: (map['windowSecs'] as num?)?.toInt(),
        unit: map['unit'] as String?,
        yMax: (map['yMax'] as num?)?.toDouble(),
        height: (map['height'] as num?)?.toDouble(),
        areaFill: map['areaFill'] as bool? ?? true,
      ),
      'heatGrid' => PluginUiHeatGrid(
        title: map['title'] as String?,
        cells: [
          for (final c in map['cells'] as List<Object?>? ?? const [])
            if (c is Map<String, Object?>) PluginUiHeatCell.fromMap(c),
        ],
        cellsKey: map['cellsKey'] as String?,
        metricPrefix: map['metricPrefix'] as String?,
        maxValue: (map['maxValue'] as num?)?.toDouble(),
        columns: (map['columns'] as num?)?.toInt(),
      ),
      'divider' => const PluginUiDivider(),
      'hidden' => const PluginUiHidden(),
      'empty' => PluginUiEmpty(
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String?,
        subtitleKey: map['subtitleKey'] as String?,
        icon: map['icon'] as String?,
        actionLabel: map['actionLabel'] as String?,
        action: map['action'] is Map<String, Object?>
            ? PluginUiActionSpec.fromMap(map['action']! as Map<String, Object?>)
            : null,
      ),
      _ => throw FormatException('Unsupported UI node type: $type'),
    };
  }

  static List<PluginUiOption> _options(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) PluginUiOption.fromMap(item),
    ];
  }

  static List<PluginUiNode> _children(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is Map<String, Object?>) fromMap(item),
    ];
  }

  static List<(String, String)> _labelPairs(Object? raw) {
    if (raw is! List<Object?>) return const [];
    final out = <(String, String)>[];
    for (final item in raw) {
      if (item is List<Object?> && item.length == 2) {
        final k = item[0]?.toString() ?? '';
        final v = item[1]?.toString() ?? '';
        if (k.isNotEmpty) out.add((k, v));
      }
    }
    return out;
  }

  static List<double> _doubleList(Object? raw) {
    if (raw is! List<Object?>) return const [];
    return [
      for (final item in raw)
        if (item is num && item.toDouble().isFinite) item.toDouble(),
    ];
  }
}

final class PluginUiColumn extends PluginUiNode {
  final double? spacing;
  final List<PluginUiNode> children;
  const PluginUiColumn({this.spacing, required this.children});
}

final class PluginUiRow extends PluginUiNode {
  final double? spacing;
  final String? justify;
  final List<PluginUiNode> children;
  const PluginUiRow({this.spacing, this.justify, required this.children});
}

final class PluginUiGrid extends PluginUiNode {
  final int columns;
  final double? spacing;
  final List<PluginUiNode> children;
  const PluginUiGrid({
    required this.columns,
    this.spacing,
    required this.children,
  });
}

final class PluginUiCard extends PluginUiNode {
  final String? title;
  final String? subtitle;
  final List<PluginUiNode> children;
  const PluginUiCard({this.title, this.subtitle, required this.children});
}

final class PluginUiSettingsGroup extends PluginUiNode {
  final String? title;
  final List<PluginUiNode> children;
  const PluginUiSettingsGroup({this.title, required this.children});
}

final class PluginUiListTile extends PluginUiNode {
  final String title;
  final String? subtitle;
  final String? leadingIcon;
  final String? trailingText;
  final String? actionId;
  final PluginUiActionSpec? action;
  const PluginUiListTile({
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.trailingText,
    this.actionId,
    this.action,
  });
}

final class PluginUiKvRow extends PluginUiNode {
  final String label;
  final String value;
  final String? valueKey;
  final bool monospace;
  const PluginUiKvRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.monospace = false,
  });
}

final class PluginUiStat extends PluginUiNode {
  final String label;
  final String value;
  final String? valueKey;
  final String? delta;
  final String? deltaKey;
  final PluginUiTone? tone;
  const PluginUiStat({
    required this.label,
    required this.value,
    this.valueKey,
    this.delta,
    this.deltaKey,
    this.tone,
  });
}

final class PluginUiBadge extends PluginUiNode {
  final String text;
  final String? textKey;
  final String? icon;
  final PluginUiTone? tone;
  const PluginUiBadge({
    required this.text,
    this.textKey,
    this.icon,
    this.tone,
  });
}

final class PluginUiText extends PluginUiNode {
  final String text;
  final String? textKey;
  final String? style;
  final bool monospace;
  final PluginUiTone? tone;
  const PluginUiText({
    required this.text,
    this.textKey,
    this.style,
    this.monospace = false,
    this.tone,
  });
}

final class PluginUiMarkdown extends PluginUiNode {
  final String data;
  const PluginUiMarkdown({required this.data});
}

final class PluginUiLogView extends PluginUiNode {
  final List<String> lines;
  final String? linesKey;
  const PluginUiLogView({required this.lines, this.linesKey});
}

final class PluginUiProgress extends PluginUiNode {
  final double? value;
  final String? valueKey;
  final String? label;
  const PluginUiProgress({this.value, this.valueKey, this.label});
}

final class PluginUiButton extends PluginUiNode {
  final String id;
  final String label;
  final String? icon;
  final bool primary;
  final bool destructive;
  final bool disabled;
  final String? disabledKey;
  final PluginUiActionSpec? action;
  const PluginUiButton({
    required this.id,
    required this.label,
    this.icon,
    this.primary = false,
    this.destructive = false,
    this.disabled = false,
    this.disabledKey,
    this.action,
  });
}

final class PluginUiInput extends PluginUiNode {
  final String id;
  final String? label;
  final String? placeholder;
  final String value;
  final String? bind;
  final bool obscure;
  const PluginUiInput({
    required this.id,
    this.label,
    this.placeholder,
    required this.value,
    this.bind,
    this.obscure = false,
  });
}

final class PluginUiSwitch extends PluginUiNode {
  final String id;
  final String label;
  final String? subtitle;
  final bool value;
  final String? bind;
  final PluginUiActionSpec? action;
  const PluginUiSwitch({
    required this.id,
    required this.label,
    this.subtitle,
    required this.value,
    this.bind,
    this.action,
  });
}

final class PluginUiTable extends PluginUiNode {
  final List<String> columns;
  final List<List<String>> rows;
  const PluginUiTable({required this.columns, required this.rows});
}

final class PluginUiTabs extends PluginUiNode {
  final String id;
  final String selected;
  final String? bind;
  final List<PluginUiOption> options;
  final PluginUiActionSpec? action;
  const PluginUiTabs({
    required this.id,
    required this.selected,
    this.bind,
    required this.options,
    this.action,
  });
}

final class PluginUiSelect extends PluginUiNode {
  final String id;
  final String? label;
  final String value;
  final String? bind;
  final List<PluginUiOption> options;
  final PluginUiActionSpec? action;
  const PluginUiSelect({
    required this.id,
    this.label,
    required this.value,
    this.bind,
    required this.options,
    this.action,
  });
}

final class PluginUiChipGroup extends PluginUiNode {
  final String id;
  final List<String> selected;
  final String? bind;
  final bool multi;
  final List<PluginUiOption> options;
  final PluginUiActionSpec? action;
  const PluginUiChipGroup({
    required this.id,
    required this.selected,
    this.bind,
    this.multi = false,
    required this.options,
    this.action,
  });
}

final class PluginUiSearchBar extends PluginUiNode {
  final String id;
  final String bind;
  final String? placeholder;
  const PluginUiSearchBar({
    required this.id,
    required this.bind,
    this.placeholder,
  });
}

final class PluginUiSort extends PluginUiNode {
  final String id;
  final String? bind;
  final String? descBind;
  final String? value;
  final bool descending;
  final List<PluginUiSortOption> options;
  final PluginUiActionSpec? action;
  const PluginUiSort({
    required this.id,
    this.bind,
    this.descBind,
    this.value,
    this.descending = false,
    required this.options,
    this.action,
  });
}

final class PluginUiDataTable extends PluginUiNode {
  final String id;
  final String itemsKey;
  final String itemKey;
  final List<PluginUiDataColumn> columns;
  final String? sortKeyBind;
  final String? sortDescBind;
  final PluginUiActionSpec? rowAction;
  final String? emptyText;
  final bool dense;

  const PluginUiDataTable({
    required this.id,
    required this.itemsKey,
    required this.itemKey,
    required this.columns,
    this.sortKeyBind,
    this.sortDescBind,
    this.rowAction,
    this.emptyText,
    this.dense = false,
  });
}

final class PluginUiCond extends PluginUiNode {
  final String key;
  final bool hasEquals;
  final Object? equals;
  final bool? truthy;
  final List<PluginUiNode> then;
  final List<PluginUiNode> otherwise;
  const PluginUiCond({
    required this.key,
    this.hasEquals = false,
    this.equals,
    this.truthy,
    required this.then,
    this.otherwise = const [],
  });
}

final class PluginUiSectionHeader extends PluginUiNode {
  final String label;
  final String? countKey;
  const PluginUiSectionHeader({required this.label, this.countKey});
}

final class PluginUiBanner extends PluginUiNode {
  final String? icon;
  final String label;
  final String title;
  final String? titleKey;
  final String? trailing;
  final String? trailingKey;
  final bool monospace;
  final PluginUiTone? tone;
  final PluginUiActionSpec? action;

  const PluginUiBanner({
    this.icon,
    required this.label,
    required this.title,
    this.titleKey,
    this.trailing,
    this.trailingKey,
    this.monospace = false,
    this.tone,
    this.action,
  });
}

final class PluginUiExpand extends PluginUiNode {
  final String title;
  final String? subtitle;
  final String? subtitleKey;
  final String? icon;
  final List<PluginUiNode> children;

  const PluginUiExpand({
    required this.title,
    this.subtitle,
    this.subtitleKey,
    this.icon,
    required this.children,
  });
}

final class PluginUiItemList extends PluginUiNode {
  final String id;
  final String itemsKey;
  final String itemKey;
  final String titleField;
  final String? subtitleField;
  final String? subtitlePrefix;
  final bool subtitleMonospace;
  final String? badgeField;
  final String? tagField;
  final String? metaField;
  final String? enabledField;
  final PluginUiActionSpec? toggleAction;
  final PluginUiActionSpec? rowAction;
  final List<PluginUiItemMenuAction> menuActions;
  final String? emptyText;
  final String? emptyIcon;

  const PluginUiItemList({
    required this.id,
    required this.itemsKey,
    required this.itemKey,
    required this.titleField,
    this.subtitleField,
    this.subtitlePrefix,
    this.subtitleMonospace = false,
    this.badgeField,
    this.tagField,
    this.metaField,
    this.enabledField,
    this.toggleAction,
    this.rowAction,
    this.menuActions = const [],
    this.emptyText,
    this.emptyIcon,
  });
}

/// Single series inside [PluginUiTimeSeriesChart].
final class PluginUiChartSeries {
  final String label;
  final String? metricKey;
  final List<(String, String)> labels;
  final List<double> values;
  final String? valuesKey;
  final PluginUiTone? tone;

  const PluginUiChartSeries({
    required this.label,
    this.metricKey,
    this.labels = const [],
    this.values = const [],
    this.valuesKey,
    this.tone,
  });

  static PluginUiChartSeries fromMap(Map<String, Object?> map) =>
      PluginUiChartSeries(
        label: map['label'] as String? ?? '',
        metricKey: map['metricKey'] as String?,
        labels: PluginUiNode._labelPairs(map['labels']),
        values: PluginUiNode._doubleList(map['values']),
        valuesKey: map['valuesKey'] as String?,
        tone: PluginUiTone.tryParse(map['tone']),
      );
}

/// One cell in [PluginUiHeatGrid].
final class PluginUiHeatCell {
  final String label;
  final double value;
  final String? display;
  final PluginUiTone? tone;

  const PluginUiHeatCell({
    required this.label,
    required this.value,
    this.display,
    this.tone,
  });

  static PluginUiHeatCell fromMap(Map<String, Object?> map) {
    final rawVal = map['value'];
    final parsed = switch (rawVal) {
      final num n => n.toDouble(),
      final String s => double.tryParse(s) ?? 0.0,
      _ => 0.0,
    };
    final safeVal = parsed.isFinite ? parsed.clamp(0.0, 1.0) : 0.0;
    return PluginUiHeatCell(
      label: map['label']?.toString() ?? '',
      value: safeVal,
      display: map['display']?.toString(),
      tone: PluginUiTone.tryParse(map['tone']),
    );
  }
}

final class PluginUiSparkline extends PluginUiNode {
  final String? metricKey;
  final List<(String, String)> labels;
  final int? windowSecs;
  final List<double> values;
  final String? valuesKey;
  final PluginUiTone? tone;
  final double? height;
  final String? label;

  const PluginUiSparkline({
    this.metricKey,
    this.labels = const [],
    this.windowSecs,
    this.values = const [],
    this.valuesKey,
    this.tone,
    this.height,
    this.label,
  });
}

final class PluginUiTimeSeriesChart extends PluginUiNode {
  final String? title;
  final List<PluginUiChartSeries> series;
  final int? windowSecs;
  final String? unit;
  final double? yMax;
  final double? height;
  final bool areaFill;

  const PluginUiTimeSeriesChart({
    this.title,
    required this.series,
    this.windowSecs,
    this.unit,
    this.yMax,
    this.height,
    this.areaFill = true,
  });
}

final class PluginUiHeatGrid extends PluginUiNode {
  final String? title;
  final List<PluginUiHeatCell> cells;
  final String? cellsKey;
  final String? metricPrefix;
  final double? maxValue;
  final int? columns;

  const PluginUiHeatGrid({
    this.title,
    this.cells = const [],
    this.cellsKey,
    this.metricPrefix,
    this.maxValue,
    this.columns,
  });
}

final class PluginUiDivider extends PluginUiNode {
  const PluginUiDivider();
}

final class PluginUiHidden extends PluginUiNode {
  const PluginUiHidden();
}

final class PluginUiEmpty extends PluginUiNode {
  final String title;
  final String? subtitle;
  final String? subtitleKey;
  final String? icon;
  final String? actionLabel;
  final PluginUiActionSpec? action;
  const PluginUiEmpty({
    required this.title,
    this.subtitle,
    this.subtitleKey,
    this.icon,
    this.actionLabel,
    this.action,
  });
}

/// Pure host-evaluated pipeline step inside [PluginUiDerived].
sealed class PluginUiDerivedOp {
  const PluginUiDerivedOp();

  static PluginUiDerivedOp fromMap(Map<String, Object?> map) =>
      switch (map['op']) {
        'search' => PluginUiDerivedSearch(
          queryKey: map['queryKey'] as String? ?? '',
          fields: _stringList(map['fields']),
        ),
        'filterEq' => PluginUiDerivedFilterEq(
          field: map['field'] as String? ?? '',
          value: map['value'] as String?,
          valueKey: map['valueKey'] as String?,
          ignoreValues: _stringList(map['ignoreValues']),
        ),
        'sort' => PluginUiDerivedSort(
          field: map['field'] as String?,
          fieldKey: map['fieldKey'] as String?,
          desc: map['desc'] as bool?,
          descKey: map['descKey'] as String?,
          numeric: map['numeric'] as bool? ?? false,
        ),
        'count' => const PluginUiDerivedCount(),
        'sum' => PluginUiDerivedSum(field: map['field'] as String? ?? ''),
        'findBy' => PluginUiDerivedFindBy(
          field: map['field'] as String? ?? '',
          valueKey: map['valueKey'] as String? ?? '',
        ),
        final op => throw FormatException('Unsupported derived op: $op'),
      };
}

final class PluginUiDerivedSearch extends PluginUiDerivedOp {
  final String queryKey;
  final List<String> fields;
  const PluginUiDerivedSearch({required this.queryKey, required this.fields});
}

final class PluginUiDerivedFilterEq extends PluginUiDerivedOp {
  final String field;
  final String? value;
  final String? valueKey;
  final List<String> ignoreValues;
  const PluginUiDerivedFilterEq({
    required this.field,
    this.value,
    this.valueKey,
    this.ignoreValues = const [],
  });
}

final class PluginUiDerivedSort extends PluginUiDerivedOp {
  final String? field;
  final String? fieldKey;
  final bool? desc;
  final String? descKey;
  final bool numeric;
  const PluginUiDerivedSort({
    this.field,
    this.fieldKey,
    this.desc,
    this.descKey,
    this.numeric = false,
  });
}

final class PluginUiDerivedCount extends PluginUiDerivedOp {
  const PluginUiDerivedCount();
}

final class PluginUiDerivedSum extends PluginUiDerivedOp {
  final String field;
  const PluginUiDerivedSum({required this.field});
}

final class PluginUiDerivedFindBy extends PluginUiDerivedOp {
  final String field;
  final String valueKey;
  const PluginUiDerivedFindBy({required this.field, required this.valueKey});
}

/// Reactive derived state node evaluated in the Riverpod dependency DAG.
final class PluginUiDerived {
  final String id;
  final String source;
  final List<PluginUiDerivedOp> ops;

  const PluginUiDerived({
    required this.id,
    required this.source,
    required this.ops,
  });

  static PluginUiDerived fromMap(Map<String, Object?> map) => PluginUiDerived(
    id: map['id'] as String? ?? '',
    source: map['source'] as String? ?? '',
    ops: [
      for (final op in map['ops'] as List<Object?>? ?? const [])
        if (op is Map<String, Object?>) PluginUiDerivedOp.fromMap(op),
    ],
  );
}

final class PluginUiSheetSpec {
  final String title;
  final PluginUiNode body;
  final String? submitLabel;
  final PluginUiActionSpec? submitAction;
  final bool destructive;

  const PluginUiSheetSpec({
    required this.title,
    required this.body,
    this.submitLabel,
    this.submitAction,
    this.destructive = false,
  });

  static PluginUiSheetSpec fromMap(Map<String, Object?> map) =>
      PluginUiSheetSpec(
        title: map['title'] as String? ?? '',
        body: PluginUiNode.fromMap(
          map['body'] as Map<String, Object?>? ?? const {},
        ),
        submitLabel: map['submitLabel'] as String?,
        submitAction: PluginUiActionSpec.tryParse(map['submitAction']),
        destructive: map['destructive'] as bool? ?? false,
      );
}

final class PluginUiPageSpec {
  final String title;
  final PluginUiNode body;

  const PluginUiPageSpec({required this.title, required this.body});

  static PluginUiPageSpec fromMap(Map<String, Object?> map) => PluginUiPageSpec(
    title: map['title'] as String? ?? '',
    body: PluginUiNode.fromMap(
      map['body'] as Map<String, Object?>? ?? const {},
    ),
  );
}

final class PluginUiPollSpec {
  final int intervalMs;
  final String action;

  const PluginUiPollSpec({required this.intervalMs, required this.action});

  static PluginUiPollSpec fromMap(Map<String, Object?> map) => PluginUiPollSpec(
    intervalMs: (map['intervalMs'] as num?)?.toInt() ?? 5000,
    action: map['action'] as String? ?? '',
  );
}

/// Top-level reactive specification returned once per mount / hot reload by `ui.spec`.
final class PluginUiSpec {
  final int version;
  final Map<String, Object?> initialState;
  final List<PluginUiDerived> derived;
  final Map<String, PluginUiDerived> derivedById;
  final PluginUiNode root;
  final Map<String, PluginUiSheetSpec> sheets;
  final Map<String, PluginUiPageSpec> pages;
  final String? initAction;
  final PluginUiPollSpec? poll;
  final String? refreshAction;
  final List<PluginUiHeaderAction> headerActions;
  final PluginUiFabSpec? fab;

  PluginUiSpec({
    this.version = 1,
    this.initialState = const {},
    this.derived = const [],
    required this.root,
    this.sheets = const {},
    this.pages = const {},
    this.initAction,
    this.poll,
    this.refreshAction,
    this.headerActions = const [],
    this.fab,
  }) : derivedById = {for (final d in derived) d.id: d};

  static PluginUiSpec parseJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('UI spec must be a JSON object');
    }
    return fromMap(decoded);
  }

  static PluginUiSpec fromMap(Map<String, Object?> map) {
    final sheetsRaw = map['sheets'];
    final sheets = <String, PluginUiSheetSpec>{};
    if (sheetsRaw is Map<String, Object?>) {
      for (final e in sheetsRaw.entries) {
        if (e.value is Map<String, Object?>) {
          sheets[e.key] = PluginUiSheetSpec.fromMap(
            e.value! as Map<String, Object?>,
          );
        }
      }
    }
    final pagesRaw = map['pages'];
    final pages = <String, PluginUiPageSpec>{};
    if (pagesRaw is Map<String, Object?>) {
      for (final e in pagesRaw.entries) {
        if (e.value is Map<String, Object?>) {
          pages[e.key] = PluginUiPageSpec.fromMap(
            e.value! as Map<String, Object?>,
          );
        }
      }
    }
    return PluginUiSpec(
      version: (map['version'] as num?)?.toInt() ?? 1,
      initialState: _objectMap(map['initialState']),
      derived: [
        for (final d in map['derived'] as List<Object?>? ?? const [])
          if (d is Map<String, Object?>) PluginUiDerived.fromMap(d),
      ],
      root: PluginUiNode.fromMap(
        map['root'] as Map<String, Object?>? ?? const {},
      ),
      sheets: sheets,
      pages: pages,
      initAction: map['initAction'] as String?,
      poll: map['poll'] is Map<String, Object?>
          ? PluginUiPollSpec.fromMap(map['poll']! as Map<String, Object?>)
          : null,
      refreshAction: map['refreshAction'] as String?,
      headerActions: [
        for (final a in map['headerActions'] as List<Object?>? ?? const [])
          if (a is Map<String, Object?>) PluginUiHeaderAction.fromMap(a),
      ],
      fab: map['fab'] is Map<String, Object?>
          ? PluginUiFabSpec.fromMap(map['fab']! as Map<String, Object?>)
          : null,
    );
  }
}

/// Host-side UI effect emitted alongside a state patch by `ui.action`.
sealed class PluginUiEffect {
  const PluginUiEffect();

  static PluginUiEffect fromMap(Map<String, Object?> map) =>
      switch (map['type']) {
        'toast' => PluginUiEffectToast(
          message: map['message'] as String? ?? '',
          tone: PluginUiTone.tryParse(map['tone']) ?? PluginUiTone.neutral,
        ),
        'openSheet' => PluginUiEffectOpenSheet(
          sheet: map['sheet'] as String? ?? '',
        ),
        'closeSheet' => const PluginUiEffectCloseSheet(),
        'pushPage' => PluginUiEffectPushPage(
          page: map['page'] as String? ?? '',
        ),
        'popPage' => const PluginUiEffectPopPage(),
        'copy' => PluginUiEffectCopy(text: map['text'] as String? ?? ''),
        'trigger' => PluginUiEffectTrigger(
          action: map['action'] as String? ?? '',
        ),
        'runJob' => PluginUiEffectRunJob(
          method: map['method'] as String? ?? '',
          args: _objectMap(map['args']),
          title: map['title'] as String?,
        ),
        final type => throw FormatException('Unsupported UI effect: $type'),
      };
}

final class PluginUiEffectToast extends PluginUiEffect {
  final String message;
  final PluginUiTone tone;
  const PluginUiEffectToast({required this.message, required this.tone});
}

final class PluginUiEffectOpenSheet extends PluginUiEffect {
  final String sheet;
  const PluginUiEffectOpenSheet({required this.sheet});
}

final class PluginUiEffectCloseSheet extends PluginUiEffect {
  const PluginUiEffectCloseSheet();
}

final class PluginUiEffectPushPage extends PluginUiEffect {
  final String page;
  const PluginUiEffectPushPage({required this.page});
}

final class PluginUiEffectPopPage extends PluginUiEffect {
  const PluginUiEffectPopPage();
}

final class PluginUiEffectCopy extends PluginUiEffect {
  final String text;
  const PluginUiEffectCopy({required this.text});
}

final class PluginUiEffectTrigger extends PluginUiEffect {
  final String action;
  const PluginUiEffectTrigger({required this.action});
}

final class PluginUiEffectRunJob extends PluginUiEffect {
  final String method;
  final Map<String, Object?> args;
  final String? title;
  const PluginUiEffectRunJob({
    required this.method,
    this.args = const {},
    this.title,
  });
}

/// Sparse state patch + host side effects returned by `ui.action`.
final class PluginUiActionResult {
  final Map<String, Object?> patch;
  final List<PluginUiEffect> effects;

  const PluginUiActionResult({
    this.patch = const {},
    this.effects = const [],
  });

  static PluginUiActionResult parseJson(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('UI action result must be a JSON object');
    }
    return fromMap(decoded);
  }

  static PluginUiActionResult fromMap(Map<String, Object?> map) =>
      PluginUiActionResult(
        patch: _objectMap(map['patch']),
        effects: [
          for (final e in map['effects'] as List<Object?>? ?? const [])
            if (e is Map<String, Object?>) PluginUiEffect.fromMap(e),
        ],
      );
}

List<String> _stringList(Object? raw) {
  if (raw is! List<Object?>) return const [];
  return [for (final e in raw) e?.toString() ?? ''];
}

Map<String, Object?> _objectMap(Object? raw) {
  if (raw is! Map<String, Object?>) return const {};
  return Map<String, Object?>.unmodifiable(raw);
}

Map<String, String> _stringMap(Object? raw) {
  if (raw is! Map<String, Object?>) return const {};
  return Map<String, String>.unmodifiable({
    for (final e in raw.entries)
      if (e.value is String) e.key: e.value! as String,
  });
}
