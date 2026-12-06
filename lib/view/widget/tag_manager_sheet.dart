import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/provider/tag_registry.dart';

/// Compact numeric badge showing how many items carry a tag.
final class TagCountPill extends StatelessWidget {
  const TagCountPill({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: count == 0
              ? scheme.onSurfaceVariant.withValues(alpha: 0.6)
              : scheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Compact metadata pill used beside a tag name (e.g. Built-in / Hidden).
final class _TagBadgePill extends StatelessWidget {
  const _TagBadgePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

/// Compact selectable chip used across tag filter and picker sheets.
final class TagOptionChip extends StatelessWidget {
  const TagOptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingIcon,
    this.showHashPrefix = true,
    this.hidden = false,
    this.count,
    this.showZeroCount = false,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? leadingIcon;
  final bool showHashPrefix;
  final bool hidden;
  final int? count;
  final bool showZeroCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = compact
        ? (selected ? scheme.primaryContainer : Colors.transparent)
        : (selected ? scheme.secondaryContainer : scheme.surfaceContainerHigh);
    final fg = compact
        ? (selected
              ? scheme.onPrimaryContainer
              : (hidden
                    ? scheme.onSurfaceVariant.withValues(alpha: 0.72)
                    : scheme.onSurfaceVariant))
        : (selected
              ? scheme.onSecondaryContainer
              : (hidden
                    ? scheme.onSurfaceVariant.withValues(alpha: 0.72)
                    : scheme.onSurface));
    final border = compact
        ? (selected ? Colors.transparent : Hairline.color(context))
        : (selected
              ? scheme.primary.withValues(alpha: 0.45)
              : Hairline.color(context));
    final muted = compact
        ? (selected
              ? scheme.onPrimaryContainer.withValues(alpha: 0.72)
              : scheme.onSurfaceVariant.withValues(alpha: 0.72))
        : (selected
              ? scheme.onSecondaryContainer.withValues(alpha: 0.72)
              : scheme.onSurfaceVariant.withValues(alpha: 0.72));
    final showCount = count != null && (showZeroCount || count! > 0);
    final ShapeBorder shape = compact
        ? StadiumBorder(
            side: selected
                ? BorderSide.none
                : BorderSide(color: border, width: Hairline.thickness),
          )
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: border),
          );

    final chip = Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5)
                : const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected && !compact)
                  Icon(Icons.check, size: 14, color: fg)
                else if (leadingIcon != null)
                  Icon(leadingIcon, size: compact ? 12 : 14, color: muted)
                else if (showHashPrefix)
                  Text(
                    '#',
                    style: TextStyle(
                      fontSize: compact ? 11.5 : 12.5,
                      fontWeight: FontWeight.w500,
                      color: muted,
                    ),
                  ),
                if ((selected && !compact) ||
                    leadingIcon != null ||
                    showHashPrefix)
                  const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
                if (hidden) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.visibility_off_outlined, size: 13, color: muted),
                ],
                if (showCount) ...[
                  const SizedBox(width: 5),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 11.5,
                      color: muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (!hidden) return chip;
    return Tooltip(message: l10n.tagHidden, child: chip);
  }
}

/// Opens the multi-select tag picker for an entity editor, backed by
/// [tagRegistryProvider] for [scope] with direct entry into
/// [showTagManagerSheet] on the same [SheetStack].
Future<void> showManagedTagPicker(
  BuildContext context, {
  required TagScope scope,
  required ValueNotifier<Set<String>> tags,
}) {
  return showResizableSheet<void>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _ManagedTagPickerSheet(scope: scope, tags: tags),
  );
}

/// Opens a single-tag picker backed by [tagRegistryProvider] for [scope],
/// returning the picked/created tag name (or `''` when [allowClear] is true
/// and "None" is tapped), or `null` when dismissed.
Future<String?> showManagedTagSinglePicker(
  BuildContext context, {
  required TagScope scope,
  String? title,
  String current = '',
  bool allowClear = false,
}) {
  return showResizableSheet<String>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _ManagedTagSinglePickerSheet(
      scope: scope,
      title: title,
      current: current,
      allowClear: allowClear,
    ),
  );
}

/// Opens the Tag Manager page on the current [SheetStack] (or a new sheet if
/// none is open).
Future<void> showTagManagerSheet(
  BuildContext context, {
  required TagScope scope,
}) {
  return showResizableSheet<void>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _TagManagerSheet(scope: scope),
  );
}

/// Opens the Create or Rename Tag form page on the current [SheetStack].
Future<void> showTagFormSheet(
  BuildContext context, {
  required TagScope scope,
  String? renameFrom,
}) {
  return showResizableSheet<void>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _TagFormSheet(scope: scope, renameFrom: renameFrom),
  );
}

Future<void> _showTagDeleteSheet(
  BuildContext context, {
  required TagScope scope,
  required TagEntry entry,
  required int count,
}) {
  return showResizableSheet<void>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _TagDeleteSheet(scope: scope, entry: entry, count: count),
  );
}

final class _TagManagerSheet extends ConsumerWidget {
  const _TagManagerSheet({required this.scope});

  final TagScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(tagRegistryProvider(scope));
    final counts = ref.watch(tagUsageCountsProvider(scope));
    final notifier = ref.read(tagRegistryProvider(scope).notifier);
    final scheme = Theme.of(context).colorScheme;
    final header = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildUngroupedRow(context, scheme, registry, counts, notifier),
        const Divider(height: 1),
      ],
    );

    return SheetScaffold(
      title: Row(
        children: [
          Expanded(
            child: Text(
              l10n.tagManage,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Btn.row(
            mainAxisSize: MainAxisSize.min,
            icon: Icon(Icons.add, size: 18, color: scheme.primary),
            text: libL10n.create,
            textStyle: TextStyle(
              color: scheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            onTap: () => unawaited(showTagFormSheet(context, scope: scope)),
          ),
        ],
      ),
      contentPadding: EdgeInsets.zero,
      child: registry.entries.isEmpty
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        libL10n.empty,
                        style: UIs.textGrey,
                        textAlign: TextAlign.center,
                      ),
                      UIs.height13,
                      Btn.row(
                        mainAxisSize: MainAxisSize.min,
                        icon: Icon(Icons.add, size: 18, color: scheme.primary),
                        text: l10n.tagNewHint,
                        textStyle: TextStyle(
                          color: scheme.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        onTap: () => unawaited(
                          showTagFormSheet(context, scope: scope),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : ReorderableListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              buildDefaultDragHandles: false,
              header: header,
              itemCount: registry.entries.length,
              onReorderItem: notifier.reorder,
              itemBuilder: (context, index) {
                final entry = registry.entries[index];
                final count = counts.byTag[entry.name] ?? 0;
                return _TagManageRow(
                  key: ValueKey(entry.name),
                  index: index,
                  entry: entry,
                  count: count,
                  onToggle: (enabled) {
                    notifier.setEnabled(entry.name, enabled);
                    Toast.show(
                      enabled
                          ? l10n.tagEnabledToast(entry.name)
                          : l10n.tagHiddenToast(entry.name),
                    );
                  },
                  onRename: () => unawaited(
                    showTagFormSheet(
                      context,
                      scope: scope,
                      renameFrom: entry.name,
                    ),
                  ),
                  onDelete: () => unawaited(
                    _showTagDeleteSheet(
                      context,
                      scope: scope,
                      entry: entry,
                      count: count,
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildUngroupedRow(
    BuildContext context,
    ColorScheme scheme,
    TagRegistryState registry,
    TagUsageCounts counts,
    TagRegistryNotifier notifier,
  ) {
    final dim = !registry.showUngrouped;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Icon(
              Icons.label_off_outlined,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    l10n.ungrouped,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: dim ? scheme.onSurfaceVariant : scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _TagBadgePill(label: l10n.tagBuiltIn),
                const SizedBox(width: 6),
                TagCountPill(count: counts.ungrouped),
              ],
            ),
          ),
          SwitchX(
            value: registry.showUngrouped,
            onChanged: notifier.setShowUngrouped,
          ),
        ],
      ),
    );
  }
}

final class _TagManageRow extends StatelessWidget {
  const _TagManageRow({
    super.key,
    required this.index,
    required this.entry,
    required this.count,
    required this.onToggle,
    required this.onRename,
    required this.onDelete,
  });

  final int index;
  final TagEntry entry;
  final int count;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hidden = !entry.enabled;
    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Icon(
                  Icons.drag_handle_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      '#${entry.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: hidden
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  TagCountPill(count: count),
                ],
              ),
            ),
            Btn.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              text: libL10n.rename,
              onTap: onRename,
            ),
            Btn.icon(
              icon: const Icon(Icons.delete_outline, size: 18),
              text: libL10n.delete,
              onTap: onDelete,
            ),
            UIs.width7,
            SwitchX(value: entry.enabled, onChanged: onToggle),
          ],
        ),
      ),
    );
  }
}

final class _TagFormSheet extends ConsumerStatefulWidget {
  const _TagFormSheet({required this.scope, this.renameFrom});

  final TagScope scope;
  final String? renameFrom;

  @override
  ConsumerState<_TagFormSheet> createState() => _TagFormSheetState();
}

final class _TagFormSheetState extends ConsumerState<_TagFormSheet> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.renameFrom ?? '',
  );
  bool _busy = false;

  bool get _isRename => widget.renameFrom != null;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String? _validationError(TagRegistryState registry) {
    final value = sanitizeTagName(_ctrl.text);
    if (value.isEmpty) return null;
    final duplicate = registry.entries.any(
      (e) => e.name == value && e.name != widget.renameFrom,
    );
    if (duplicate) return l10n.tagDuplicate;
    return null;
  }

  bool _canSubmit(TagRegistryState registry) {
    if (_busy) return false;
    final value = sanitizeTagName(_ctrl.text);
    if (value.isEmpty) return false;
    if (_isRename && value == widget.renameFrom) return false;
    return _validationError(registry) == null;
  }

  Future<void> _submit() async {
    final registry = ref.read(tagRegistryProvider(widget.scope));
    if (!_canSubmit(registry)) return;
    final value = sanitizeTagName(_ctrl.text);
    final notifier = ref.read(tagRegistryProvider(widget.scope).notifier);

    if (!_isRename) {
      if (notifier.createTag(value) && mounted) {
        context.popSheet();
      }
      return;
    }

    setState(() => _busy = true);
    try {
      final ok = await notifier.renameTag(widget.renameFrom!, value);
      if (ok && mounted) {
        context.popSheet();
      }
    } catch (e, s) {
      if (mounted) {
        context.showErrSheet(e, s);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registry = ref.watch(tagRegistryProvider(widget.scope));

    return _ctrl.listenVal((_) {
      final error = _validationError(registry);
      final canSubmit = _canSubmit(registry);
      return PopScope(
        canPop: !_busy,
        child: SheetScaffold(
          title: Text(_isRename ? libL10n.rename : l10n.tagNewHint),
          actions: [
            Btn.cancel(onTap: _busy ? null : context.popSheet),
            Btn.text(
              text: _isRename ? libL10n.save : libL10n.create,
              onTap: canSubmit ? () => unawaited(_submit()) : null,
            ),
          ],
          child: Input(
            controller: _ctrl,
            autoFocus: true,
            enabled: !_busy,
            noWrap: true,
            icon: MingCute.hashtag_line,
            maxLines: 1,
            suggestion: false,
            hint: l10n.tagNewHint,
            errorText: error,
            action: TextInputAction.done,
            onSubmitted: (_) => unawaited(_submit()),
          ),
        ),
      );
    });
  }
}

final class _TagDeleteSheet extends ConsumerStatefulWidget {
  const _TagDeleteSheet({
    required this.scope,
    required this.entry,
    required this.count,
  });

  final TagScope scope;
  final TagEntry entry;
  final int count;

  @override
  ConsumerState<_TagDeleteSheet> createState() => _TagDeleteSheetState();
}

final class _TagDeleteSheetState extends ConsumerState<_TagDeleteSheet> {
  bool _busy = false;

  void _hideInstead() {
    ref
        .read(tagRegistryProvider(widget.scope).notifier)
        .setEnabled(widget.entry.name, false);
    Toast.show(l10n.tagHiddenToast(widget.entry.name));
    context.popSheet();
  }

  Future<void> _confirmDelete() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(tagRegistryProvider(widget.scope).notifier)
          .deleteTag(widget.entry.name);
      if (mounted) context.popSheet();
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.count > 0
        ? l10n.tagDeleteInUseTip(widget.entry.name, widget.count)
        : widget.entry.enabled
        ? l10n.tagDeleteUnusedTip(widget.entry.name)
        : l10n.tagDeleteHiddenTip(widget.entry.name);

    return PopScope(
      canPop: !_busy,
      child: SheetScaffold(
        title: Text('${libL10n.delete} #${widget.entry.name}'),
        actions: [
          Btn.cancel(onTap: _busy ? null : context.popSheet),
          if (widget.entry.enabled)
            Btn.text(
              text: l10n.tagHideInstead,
              onTap: _busy ? null : _hideInstead,
            ),
          Btn.text(
            text: libL10n.delete,
            textStyle: UIs.textRed,
            onTap: _busy ? null : () => unawaited(_confirmDelete()),
          ),
        ],
        child: Text(message),
      ),
    );
  }
}

final class _ManagedTagPickerSheet extends ConsumerStatefulWidget {
  const _ManagedTagPickerSheet({required this.scope, required this.tags});

  final TagScope scope;
  final ValueNotifier<Set<String>> tags;

  @override
  ConsumerState<_ManagedTagPickerSheet> createState() =>
      _ManagedTagPickerSheetState();
}

final class _ManagedTagPickerSheetState
    extends ConsumerState<_ManagedTagPickerSheet> {
  final _ctrl = TextEditingController();

  String get _needle => sanitizeTagName(_ctrl.text);

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onTyped);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onTyped);
    _ctrl.dispose();
    super.dispose();
  }

  void _onTyped() => setState(() {});

  void _toggle(String tag) {
    final next = {...widget.tags.value};
    if (!next.remove(tag)) next.add(tag);
    widget.tags.value = next;
  }

  void _submitNeedle() {
    final name = _needle;
    if (name.isEmpty) return;
    final registry = ref.read(tagRegistryProvider(widget.scope));
    if (!registry.allNameSet.contains(name)) {
      ref.read(tagRegistryProvider(widget.scope).notifier).createTag(name);
    }
    if (!widget.tags.value.contains(name)) {
      widget.tags.value = {...widget.tags.value, name};
    }
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      tagRegistryProvider(widget.scope),
      (prev, next) => syncTagSelectionOnRegistryChange(widget.tags, prev, next),
    );
    final registry = ref.watch(tagRegistryProvider(widget.scope));
    final counts = ref.watch(tagUsageCountsProvider(widget.scope));
    final scheme = Theme.of(context).colorScheme;
    final needle = _needle;
    final query = needle.toLowerCase();

    return widget.tags.listenVal((selected) {
      final allTags = [
        ...registry.allNames,
        for (final t in selected)
          if (!registry.allNameSet.contains(t)) t,
      ];
      final exactExists = needle.isNotEmpty && allTags.contains(needle);
      final visibleTags = query.isEmpty
          ? allTags
          : [
              for (final tag in allTags)
                if (tag.toLowerCase().contains(query)) tag,
            ];

      return SheetScaffold(
        title: Row(
          children: [
            Expanded(child: Text(libL10n.tag)),
            Btn.row(
              mainAxisSize: MainAxisSize.min,
              icon: Icon(Icons.tune_rounded, size: 17, color: scheme.primary),
              text: libL10n.manage,
              textStyle: TextStyle(
                color: scheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              onTap: () =>
                  unawaited(showTagManagerSheet(context, scope: widget.scope)),
            ),
          ],
        ),
        header: Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Input(
            controller: _ctrl,
            hint: l10n.tagNewHint,
            icon: MingCute.hashtag_line,
            noWrap: true,
            autoCorrect: false,
            suggestion: false,
            suffix: _ctrl.text.isEmpty
                ? null
                : Btn.icon(
                    icon: const Icon(Icons.close, size: 18),
                    text: libL10n.clear,
                    onTap: _ctrl.clear,
                  ),
            onSubmitted: (_) => _submitNeedle(),
          ),
        ),
        contentPadding: const EdgeInsets.fromLTRB(17, 4, 17, 12),
        actions: [Btn.text(text: libL10n.done, onTap: context.popSheet)],
        child: visibleTags.isEmpty && needle.isEmpty
            ? SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    libL10n.empty,
                    style: UIs.textGrey,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : SingleChildScrollView(
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (needle.isNotEmpty && !exactExists)
                        _TagCreateChip(
                          label: l10n.tagCreateFmt(needle),
                          onTap: _submitNeedle,
                        ),
                      for (final tag in visibleTags)
                        TagOptionChip(
                          key: ValueKey(tag),
                          label: tag,
                          selected: selected.contains(tag),
                          hidden:
                              registry.allNameSet.contains(tag) &&
                              !registry.isEnabled(tag),
                          count: counts.byTag[tag] ?? 0,
                          onTap: () => _toggle(tag),
                        ),
                    ],
                  ),
                ),
              ),
      );
    });
  }
}

final class _ManagedTagSinglePickerSheet extends ConsumerStatefulWidget {
  const _ManagedTagSinglePickerSheet({
    required this.scope,
    this.title,
    required this.current,
    required this.allowClear,
  });

  final TagScope scope;
  final String? title;
  final String current;
  final bool allowClear;

  @override
  ConsumerState<_ManagedTagSinglePickerSheet> createState() =>
      _ManagedTagSinglePickerSheetState();
}

final class _ManagedTagSinglePickerSheetState
    extends ConsumerState<_ManagedTagSinglePickerSheet> {
  final _ctrl = TextEditingController();
  late String _current = widget.current;

  String get _needle => sanitizeTagName(_ctrl.text);

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onTyped);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onTyped);
    _ctrl.dispose();
    super.dispose();
  }

  void _onTyped() => setState(() {});

  void _onRegistryChanged(TagRegistryState? prev, TagRegistryState next) {
    final resolved = resolveSingleTagOnRegistryChange(_current, prev, next);
    if (resolved != _current) {
      setState(() => _current = resolved);
    }
  }

  void _submitNeedle() {
    final name = _needle;
    if (name.isEmpty) return;
    context.popSheet(name);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tagRegistryProvider(widget.scope), _onRegistryChanged);
    final registry = ref.watch(tagRegistryProvider(widget.scope));
    final counts = ref.watch(tagUsageCountsProvider(widget.scope));
    final needle = _needle;
    final query = needle.toLowerCase();

    final allTags = <String>[
      ...registry.allNames,
      if (_current.isNotEmpty && !registry.allNameSet.contains(_current))
        _current,
    ];
    final exactExists = needle.isNotEmpty && allTags.contains(needle);
    final visibleTags = query.isEmpty
        ? allTags
        : [
            for (final tag in allTags)
              if (tag.toLowerCase().contains(query)) tag,
          ];

    final scheme = Theme.of(context).colorScheme;
    return SheetScaffold(
      title: Row(
        children: [
          Expanded(child: Text(widget.title ?? libL10n.tag)),
          Btn.row(
            mainAxisSize: MainAxisSize.min,
            icon: Icon(Icons.tune_rounded, size: 17, color: scheme.primary),
            text: libL10n.manage,
            textStyle: TextStyle(
              color: scheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            onTap: () =>
                unawaited(showTagManagerSheet(context, scope: widget.scope)),
          ),
        ],
      ),
      header: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Input(
          controller: _ctrl,
          hint: l10n.tagNewHint,
          icon: MingCute.hashtag_line,
          noWrap: true,
          autoCorrect: false,
          suggestion: false,
          suffix: _ctrl.text.isEmpty
              ? null
              : Btn.icon(
                  icon: const Icon(Icons.close, size: 18),
                  text: libL10n.clear,
                  onTap: _ctrl.clear,
                ),
          onSubmitted: (_) => _submitNeedle(),
        ),
      ),
      contentPadding: const EdgeInsets.fromLTRB(17, 4, 17, 16),
      child: visibleTags.isEmpty && needle.isEmpty && !widget.allowClear
          ? SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  libL10n.empty,
                  style: UIs.textGrey,
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : SingleChildScrollView(
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (needle.isNotEmpty && !exactExists)
                      _TagCreateChip(
                        label: l10n.tagCreateFmt(needle),
                        onTap: _submitNeedle,
                      ),
                    if (widget.allowClear && query.isEmpty)
                      TagOptionChip(
                        label: libL10n.none,
                        leadingIcon: Icons.label_off_outlined,
                        showHashPrefix: false,
                        selected: _current.isEmpty,
                        onTap: () => context.popSheet(''),
                      ),
                    for (final tag in visibleTags)
                      TagOptionChip(
                        key: ValueKey(tag),
                        label: tag,
                        selected: tag == _current,
                        hidden:
                            registry.allNameSet.contains(tag) &&
                            !registry.isEnabled(tag),
                        count: counts.byTag[tag] ?? 0,
                        onTap: () => context.popSheet(tag),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

final class _TagCreateChip extends StatelessWidget {
  const _TagCreateChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      child: Material(
        color: scheme.primaryContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 15, color: scheme.onPrimaryContainer),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
