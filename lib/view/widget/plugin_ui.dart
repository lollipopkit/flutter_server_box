import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/view/widget/group_title.dart';

/// Resolves a semantic [PluginUiTone] to the active Material color scheme.
Color resolvePluginUiTone(BuildContext context, PluginUiTone? tone) {
  final cs = Theme.of(context).colorScheme;
  return switch (tone) {
    PluginUiTone.primary => cs.primary,
    PluginUiTone.success => Colors.green,
    PluginUiTone.warning => Colors.orange,
    PluginUiTone.danger => cs.error,
    PluginUiTone.info => cs.tertiary,
    PluginUiTone.neutral || null => cs.onSurface,
  };
}

/// Resolves a plugin semantic icon name to a Material [IconData].
IconData resolvePluginUiIcon(String name) => switch (name) {
  'timer' || 'schedule' => Icons.timer_outlined,
  'alarm' => Icons.alarm,
  'add_alarm' || 'alarm_add' => Icons.add_alarm,
  'alarm_off' => Icons.alarm_off,
  'notes' => Icons.notes,
  'more' || 'more_horiz' => Icons.more_horiz,
  'terminal' => Icons.terminal,
  'dns' || 'server' => Icons.dns_outlined,
  'memory' => Icons.memory,
  'storage' => Icons.storage_outlined,
  'folder' => Icons.folder_outlined,
  'refresh' => Icons.refresh,
  'play' || 'play_arrow' => Icons.play_arrow_rounded,
  'pause' => Icons.pause_rounded,
  'stop' => Icons.stop_rounded,
  'power' || 'power_settings_new' => Icons.power_settings_new,
  'settings' => Icons.settings_outlined,
  'settings_applications' || 'services' => Icons.settings_applications_outlined,
  'description' => Icons.description_outlined,
  'warning' => Icons.warning_amber_rounded,
  'error' => Icons.error_outline,
  'check' || 'check_circle' => Icons.check_circle_outline,
  'info' => Icons.info_outlined,
  'code' => Icons.code,
  'search' => Icons.search,
  'add' => Icons.add,
  'close' => Icons.close,
  'delete' => Icons.delete_outline,
  'edit' => Icons.edit_outlined,
  'copy' => Icons.copy_outlined,
  'person' || 'user' => Icons.person_outline,
  'person_add' => Icons.person_add_outlined,
  'group' => Icons.group_outlined,
  'group_add' => Icons.group_add_outlined,
  'visibility' => Icons.visibility_outlined,
  'shield' => Icons.shield_outlined,
  'key' => Icons.key_outlined,
  'lock' => Icons.lock_outline,
  'tune' => Icons.tune,
  'layers' => Icons.layers_outlined,
  'network' || 'wifi' => Icons.wifi,
  _ => Icons.extension_outlined,
};

/// Callback fired when a user interacts with a declarative plugin UI node.
typedef PluginUiActionCallback =
    void Function(String actionId, Map<String, Object?> payload);

final class _InputBinding {
  final TextEditingController controller;
  final FocusNode focusNode;
  String lastPluginValue;

  _InputBinding(String initial)
    : controller = TextEditingController(text: initial),
      focusNode = FocusNode(),
      lastPluginValue = initial;

  void dispose() {
    controller.clear();
    controller.dispose();
    focusNode.dispose();
  }
}

/// Renders a validated [PluginUiNode] tree using native `fl_lib` widgets so
/// plugins share ServerBox's typography, spacing, theming, and interactions.
class PluginUiView extends StatefulWidget {
  final PluginUiNode root;
  final PluginUiActionCallback? onAction;
  final bool busy;

  const PluginUiView({
    super.key,
    required this.root,
    this.onAction,
    this.busy = false,
  });

  @override
  State<PluginUiView> createState() => _PluginUiViewState();
}

class _PluginUiViewState extends State<PluginUiView> {
  final Map<String, _InputBinding> _inputs = {};

  @override
  void initState() {
    super.initState();
    _syncInputBindings(widget.root);
  }

  @override
  void didUpdateWidget(covariant PluginUiView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.root, widget.root)) {
      _syncInputBindings(widget.root);
    }
  }

  @override
  void dispose() {
    for (final b in _inputs.values) {
      b.dispose();
    }
    _inputs.clear();
    super.dispose();
  }

  void _collectInputs(PluginUiNode node, Map<String, String> out) {
    switch (node) {
      case PluginUiInput(:final id, :final value):
        out[id] = value;
      case PluginUiColumn(:final children) ||
          PluginUiRow(:final children) ||
          PluginUiGrid(:final children) ||
          PluginUiCard(:final children) ||
          PluginUiSettingsGroup(:final children) ||
          PluginUiExpand(:final children):
        for (final c in children) {
          _collectInputs(c, out);
        }
      default:
        break;
    }
  }

  /// Synchronizes controllers outside `build()`, disposes removed fields so
  /// sensitive values never linger, and updates unfocused fields when the
  /// plugin provides a new value.
  void _syncInputBindings(PluginUiNode root) {
    final current = <String, String>{};
    _collectInputs(root, current);

    final staleIds = [
      for (final id in _inputs.keys)
        if (!current.containsKey(id)) id,
    ];
    for (final id in staleIds) {
      _inputs.remove(id)?.dispose();
    }

    for (final entry in current.entries) {
      final existing = _inputs[entry.key];
      if (existing == null) {
        _inputs[entry.key] = _InputBinding(entry.value);
      } else if (existing.lastPluginValue != entry.value) {
        existing.lastPluginValue = entry.value;
        if (!existing.focusNode.hasFocus &&
            existing.controller.text != entry.value) {
          existing.controller.text = entry.value;
        }
      }
    }
  }

  Map<String, Object?> _formSnapshot() => {
    for (final entry in _inputs.entries) entry.key: entry.value.controller.text,
  };

  void _emit(String id, [Map<String, Object?> extra = const {}]) {
    if (widget.busy) return;
    widget.onAction?.call(id, {'values': _formSnapshot(), ...extra});
  }

  static List<PluginUiOption> _dedupeOptions(List<PluginUiOption> options) {
    final seen = <String>{};
    return [
      for (final opt in options)
        if (seen.add(opt.value)) opt,
    ];
  }

  static double _clampSpacing(double? spacing, double fallback) {
    if (spacing == null || !spacing.isFinite) return fallback;
    return spacing.clamp(0.0, 64.0);
  }

  @override
  Widget build(BuildContext context) => _buildNode(context, widget.root);

  Widget _buildNode(BuildContext context, PluginUiNode node) => switch (node) {
    PluginUiColumn(:final spacing, :final children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: _clampSpacing(spacing, 8),
      children: [for (final c in children) _buildNode(context, c)],
    ),
    PluginUiRow(:final spacing, :final children) => Wrap(
      spacing: _clampSpacing(spacing, 8),
      runSpacing: _clampSpacing(spacing, 8),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [for (final c in children) _buildNode(context, c)],
    ),
    PluginUiGrid(:final columns, :final spacing, :final children) => LayoutBuilder(
      builder: (ctx, constraints) {
        final gap = _clampSpacing(spacing, 8);
        final maxCols = columns.clamp(1, 6);
        final effectiveCols = constraints.hasBoundedWidth && constraints.maxWidth < 360
            ? (maxCols > 2 ? 2 : maxCols)
            : maxCols;
        if (!constraints.hasBoundedWidth || effectiveCols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: [for (final c in children) _buildNode(ctx, c)],
          );
        }
        // Group children into explicit rows with Expanded cells to avoid
        // IEEE-754 rounding wrap breaks across 3/5/6-column grids.
        final rowWidgets = <Widget>[];
        for (var i = 0; i < children.length; i += effectiveCols) {
          final end = i + effectiveCols < children.length
              ? i + effectiveCols
              : children.length;
          final missing = effectiveCols - (end - i);
          rowWidgets.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: [
                for (var j = i; j < end; j++)
                  Expanded(child: _buildNode(ctx, children[j])),
                for (var k = 0; k < missing; k++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: rowWidgets,
        );
      },
    ),
    PluginUiCard(:final title, :final subtitle, :final children) => CardX(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (title != null && title.isNotEmpty)
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(subtitle, style: UIs.text12Grey),
            for (final c in children) _buildNode(context, c),
          ],
        ),
      ),
    ),
    PluginUiSettingsGroup(:final title, :final children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null && title.isNotEmpty) GroupTitle(title),
        CardX(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: Hairline.thickness,
                    thickness: Hairline.thickness,
                    color: Hairline.color(context),
                  ),
                _buildNode(context, children[i]),
              ],
            ],
          ),
        ),
      ],
    ),
    PluginUiListTile(
      :final title,
      :final subtitle,
      :final leadingIcon,
      :final trailingText,
      :final actionId,
    ) =>
      ListTile(
        leading: leadingIcon == null ? null : Icon(_resolveIcon(leadingIcon)),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: trailingText == null
            ? null
            : Text(trailingText, style: UIs.text13Grey),
        onTap: actionId == null ? null : () => _emit(actionId),
      ),
    PluginUiKvRow(:final label, :final value, :final monospace) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: UIs.text13Grey),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: SelectableText(
              value,
              textAlign: TextAlign.end,
              style: monospace
                  ? const TextStyle(fontFamily: 'monospace', fontSize: 13)
                  : Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    ),
    PluginUiStat(:final label, :final value, :final delta, :final tone) =>
      CardX(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Text(label, style: UIs.text12Grey),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _toneColor(context, tone),
                ),
              ),
              if (delta != null && delta.isNotEmpty)
                Text(delta, style: UIs.text12Grey),
            ],
          ),
        ),
      ),
    PluginUiBadge(:final text, :final icon, :final tone) => Container(
      padding: EdgeInsets.fromLTRB(icon != null ? 9 : 8, 4, 11, 4),
      decoration: BoxDecoration(
        color: tone == null
            ? Theme.of(context).colorScheme.surfaceContainer
            : _toneColor(context, tone).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              _resolveIcon(icon),
              size: 14,
              color: tone == null
                  ? Theme.of(context).colorScheme.onSurfaceVariant
                  : _toneColor(context, tone),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: tone == null ? FontWeight.normal : FontWeight.w500,
                color: tone == null
                    ? Theme.of(context).colorScheme.onSurface
                    : _toneColor(context, tone),
              ),
            ),
          ),
        ],
      ),
    ),
    PluginUiText(:final text, :final style, :final monospace, :final tone) =>
      SelectableText(
        text,
        style: _textStyle(context, style, monospace, tone),
      ),
    PluginUiMarkdown(:final data) => MarkdownBody(data: data, selectable: true),
    PluginUiLogView(:final lines) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: SelectableText(
        lines.join('\n'),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
      ),
    ),
    PluginUiProgress(:final value, :final label) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (label != null && label.isNotEmpty)
          Text(label, style: UIs.text12Grey),
        LinearProgressIndicator(value: value?.clamp(0.0, 1.0)),
      ],
    ),
    PluginUiButton(
      :final id,
      :final label,
      :final icon,
      :final primary,
      :final destructive,
      :final disabled,
    ) =>
      _buildButton(context, id, label, icon, primary, destructive, disabled),
    PluginUiInput(
      :final id,
      :final label,
      :final placeholder,
      :final obscure,
    ) =>
      () {
        final binding = _inputs[id]!;
        return Input(
          controller: binding.controller,
          node: binding.focusNode,
          label: label,
          hint: placeholder,
          obscureText: obscure,
          onSubmitted: (v) => _emit(id, {'value': v}),
        );
      }(),
    PluginUiSwitch(:final id, :final label, :final subtitle, :final value) =>
      ListTile(
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: SwitchX(
          value: value,
          onChanged: widget.busy ? null : (next) => _emit(id, {'value': next}),
        ),
        onTap: widget.busy ? null : () => _emit(id, {'value': !value}),
      ),
    PluginUiTable(:final columns, :final rows) =>
      columns.isEmpty
          ? const SizedBox.shrink()
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 36,
                dataRowMinHeight: 34,
                dataRowMaxHeight: 44,
                horizontalMargin: 12,
                columnSpacing: 16,
                columns: [
                  for (final col in columns)
                    DataColumn(label: Text(col, style: UIs.text12Grey)),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        for (var i = 0; i < columns.length; i++)
                          DataCell(
                            SelectableText(
                              i < row.length ? row[i] : '',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    PluginUiTabs(:final id, :final selected, :final options) => () {
      final unique = _dedupeOptions(options);
      if (unique.isEmpty) return const SizedBox.shrink();
      final effective = unique.any((o) => o.value == selected)
          ? selected
          : unique.first.value;
      return IgnorePointer(
        ignoring: widget.busy,
        child: LayoutBuilder(
          builder: (_, constraints) => SegmentedTabs<String>(
            expand: constraints.hasBoundedWidth,
            segments: [
              for (final opt in unique)
                SegmentedTab(value: opt.value, label: opt.label),
            ],
            selected: effective,
            onSelected: (next) {
              if (next != effective) _emit(id, {'value': next});
            },
          ),
        ),
      );
    }(),
    PluginUiSelect(:final id, :final label, :final value, :final options) => () {
      final unique = _dedupeOptions(options);
      return CardX(
        child: ListTile(
          title: Text(label ?? id),
          trailing: Text(
            unique
                .firstWhere(
                  (o) => o.value == value,
                  orElse: () => PluginUiOption(value: value, label: value),
                )
                .label,
            style: UIs.text13Grey,
          ),
          onTap: (unique.isEmpty || widget.busy)
              ? null
              : () async {
                  final picked = await context.showPickSingleSheet<String>(
                    title: label ?? id,
                    items: [for (final o in unique) o.value],
                    initial: value,
                    display: (v) => unique
                        .firstWhere(
                          (o) => o.value == v,
                          orElse: () => PluginUiOption(value: v, label: v),
                        )
                        .label,
                  );
                  if (!mounted) return;
                  if (picked != null && picked != value) {
                    _emit(id, {'value': picked});
                  }
                },
        ),
      );
    }(),
    PluginUiChipGroup(:final id, :final selected, :final multi, :final options) =>
      () {
        final unique = _dedupeOptions(options);
        if (unique.isEmpty) return const SizedBox.shrink();
        final validValues = {for (final o in unique) o.value};
        final filtered = [
          for (final s in selected)
            if (validValues.contains(s)) s,
        ];
        final selectedSet = multi
            ? filtered.toSet()
            : {if (filtered.isNotEmpty) filtered.first};
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final opt in unique)
              if (multi)
                FilterChip(
                  label: Text(opt.label),
                  selected: selectedSet.contains(opt.value),
                  onSelected: widget.busy
                      ? null
                      : (checked) {
                          final next = [
                            for (final o in unique)
                              if (o.value == opt.value
                                  ? checked
                                  : selectedSet.contains(o.value))
                                o.value,
                          ];
                          _emit(id, {'selected': next});
                        },
                )
              else
                ChoiceChip(
                  label: Text(opt.label),
                  selected: selectedSet.contains(opt.value),
                  onSelected: widget.busy
                      ? null
                      : (checked) {
                          if (checked && !selectedSet.contains(opt.value)) {
                            _emit(id, {'value': opt.value});
                          }
                        },
                ),
          ],
        );
      }(),
    PluginUiSectionHeader(:final label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
      child: LayoutBuilder(
        builder: (ctx, cons) {
          final maxLabelW = cons.maxWidth.isFinite
              ? (cons.maxWidth * 0.72).clamp(80.0, 600.0)
              : 240.0;
          return Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxLabelW),
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.88,
                    color: UIs.textGrey.color,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(child: Divider(height: 1, color: Hairline.color(ctx))),
            ],
          );
        },
      ),
    ),
    PluginUiBanner(
      :final icon,
      :final label,
      :final title,
      :final trailing,
      :final monospace,
      :final tone,
    ) =>
      CardX(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  _resolveIcon(icon),
                  size: 20,
                  color: _toneColor(context, tone ?? PluginUiTone.primary),
                ),
                const SizedBox(width: 11),
              ],
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text12Grey,
                    ),
                    if (title.isNotEmpty)
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: monospace ? 'monospace' : null,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null && trailing.isNotEmpty) ...[
                const SizedBox(width: 9),
                Flexible(
                  flex: 2,
                  child: Text(
                    trailing,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _toneColor(context, tone ?? PluginUiTone.primary),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    PluginUiExpand(:final title, :final subtitle, :final icon, :final children) =>
      CardX(
        child: ExpandTile(
          leading: icon != null
              ? Icon(_resolveIcon(icon), size: 18, color: UIs.textGrey.color)
              : null,
          title: Text(title, style: const TextStyle(fontSize: 14)),
          subtitle: subtitle != null
              ? Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey,
                )
              : null,
          childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 13),
          children: [for (final c in children) _buildNode(context, c)],
        ),
      ),
    PluginUiItemList() => const SizedBox.shrink(),
    PluginUiDivider() => Divider(
      height: Hairline.thickness,
      thickness: Hairline.thickness,
      color: Hairline.color(context),
    ),
    PluginUiSearchBar() || PluginUiDataTable() || PluginUiCond() =>
      const SizedBox.shrink(),
    PluginUiEmpty(:final title, :final icon) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Icon(
            _resolveIcon(icon ?? 'extension'),
            size: 36,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          Text(title, style: UIs.text13Grey, textAlign: TextAlign.center),
        ],
      ),
    ),
  };

  Widget _buildButton(
    BuildContext context,
    String id,
    String label,
    String? icon,
    bool primary,
    bool destructive,
    bool disabled,
  ) {
    final onTap = (disabled || widget.busy) ? null : () => _emit(id);
    final errColor = Theme.of(context).colorScheme.error;
    if (primary) {
      final style = destructive
          ? FilledButton.styleFrom(
              backgroundColor: errColor,
              foregroundColor: Theme.of(context).colorScheme.onError,
            )
          : null;
      return icon != null
          ? FilledButton.icon(
              style: style,
              onPressed: onTap,
              icon: Icon(_resolveIcon(icon), size: 18),
              label: Text(label),
            )
          : FilledButton(style: style, onPressed: onTap, child: Text(label));
    }
    if (icon != null) {
      return Btn.row(
        icon: Icon(_resolveIcon(icon), size: 18, color: destructive ? errColor : null),
        text: label,
        onTap: onTap,
        textStyle: destructive ? TextStyle(color: errColor) : null,
      );
    }
    return Btn.text(
      text: label,
      onTap: onTap,
      textStyle: destructive ? TextStyle(color: errColor) : null,
    );
  }

  TextStyle _textStyle(
    BuildContext context,
    String? style,
    bool monospace,
    PluginUiTone? tone,
  ) {
    final base = switch (style) {
      'title' => Theme.of(context).textTheme.titleMedium,
      'headline' => Theme.of(context).textTheme.titleLarge,
      'caption' => UIs.text12Grey,
      _ => Theme.of(context).textTheme.bodyMedium,
    };
    return (base ?? const TextStyle()).copyWith(
      fontFamily: monospace ? 'monospace' : null,
      color: tone == null ? null : _toneColor(context, tone),
    );
  }

  Color _toneColor(BuildContext context, PluginUiTone? tone) =>
      resolvePluginUiTone(context, tone);

  IconData _resolveIcon(String name) => resolvePluginUiIcon(name);
}
