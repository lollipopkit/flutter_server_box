import 'dart:async';
import 'dart:collection';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/progress_line.dart';

/// Where the index column appears: room for it beside the 600-wide pane.
const _indexFrom = 860.0;

/// How far a device's own rows sit in from its row.
const virtPaneIndent = 26.0;

/// Between the rows of a group.
///
/// Outside each row rather than a separator between them, so a row whose
/// height changes — a fold, a loading row — carries its own gap with it.
const virtPaneRowGap = 7.0;

/// [rows] with [virtPaneRowGap] under each, as a group draws what it is given.
///
/// For a stack the group's own per-row padding does not reach: it wraps each
/// element of `VirtPaneGroup.rows`, and a `Reveal` is one element, as the rows inside
/// an add block are. Both have to space themselves or their rows draw against
/// one another with nothing between them.
List<Widget> _gapped(List<Widget> rows) => [
  for (final row in rows)
    Padding(padding: const EdgeInsets.only(bottom: virtPaneRowGap), child: row),
];

final class _VirtPaneUiState {
  const _VirtPaneUiState({
    this.open = const {},
    this.indexWidth = 206,
  });

  final Set<String> open;
  final double indexWidth;

  _VirtPaneUiState copyWith({
    Set<String>? open,
    double? indexWidth,
  }) => _VirtPaneUiState(
    open: open ?? this.open,
    indexWidth: indexWidth ?? this.indexWidth,
  );
}

final _virtPaneUiProvider = NotifierProvider.autoDispose
    .family<_VirtPaneUiNotifier, _VirtPaneUiState, Object>(
      _VirtPaneUiNotifier.new,
    );

final class _VirtPaneUiNotifier extends Notifier<_VirtPaneUiState> {
  _VirtPaneUiNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _VirtPaneUiState build() => const _VirtPaneUiState();

  bool addOpen(String key) {
    if (state.open.contains(key)) return false;
    state = state.copyWith(open: {...state.open, key});
    return true;
  }

  bool removeOpen(String key) {
    if (!state.open.contains(key)) return false;
    state = state.copyWith(open: {...state.open}..remove(key));
    return true;
  }

  void toggleOpen(String key) {
    if (state.open.contains(key)) {
      removeOpen(key);
    } else {
      addOpen(key);
    }
  }

  void clearOpen() {
    if (state.open.isEmpty) return;
    state = state.copyWith(open: const {});
  }

  void setIndexWidth(double width) {
    if (state.indexWidth == width) return;
    state = state.copyWith(indexWidth: width);
  }
}

final class _PaneOpenSet extends SetBase<String> {
  _PaneOpenSet(this._pane);

  final VirtPaneRows<StatefulWidget> _pane;

  @override
  bool add(String value) => _pane._addPaneOpen(value);

  @override
  bool contains(Object? element) => _pane._readPaneOpen().contains(element);

  @override
  Iterator<String> get iterator => _pane._readPaneOpen().iterator;

  @override
  int get length => _pane._readPaneOpen().length;

  @override
  String? lookup(Object? element) => _pane._readPaneOpen().lookup(element);

  @override
  bool remove(Object? value) =>
      value is String && _pane._removePaneOpen(value);

  @override
  void clear() => _pane._clearPaneOpen();

  @override
  Set<String> toSet() => Set<String>.of(_pane._readPaneOpen());
}

/// The design's sectioned pane, as every view of it draws it — a guest's
/// Hardware, Settings and Backup views, a pool, a network: groups under a
/// title and a rule, the index of them beside where there is room, and the
/// rows the design has (a field, a stepper, a switch, a device that opens).
mixin VirtPaneRows<W extends StatefulWidget> on State<W> {
  final _paneUiKey = Object();
  ValueNotifier<_VirtPaneUiState>? _fallbackUi;

  ValueNotifier<_VirtPaneUiState> _getFallbackUi() =>
      _fallbackUi ??= ValueNotifier(const _VirtPaneUiState());

  @override
  void dispose() {
    _fallbackUi?.dispose();
    super.dispose();
  }

  /// Open device rows, by key; `config` for the configuration file.
  late final Set<String> paneOpen = _PaneOpenSet(this);
  final _groupKeys = <String, GlobalKey>{};

  static const _indexMin = 160.0;
  static const _indexMax = 320.0;

  Set<String> _readPaneOpen() => switch (this) {
    final ConsumerState cs => cs.ref.read(_virtPaneUiProvider(_paneUiKey)).open,
    _ => _getFallbackUi().value.open,
  };

  bool _addPaneOpen(String key) => switch (this) {
    final ConsumerState cs =>
      cs.ref.read(_virtPaneUiProvider(_paneUiKey).notifier).addOpen(key),
    _ => () {
      final f = _getFallbackUi();
      if (f.value.open.contains(key)) return false;
      f.value = f.value.copyWith(open: {...f.value.open, key});
      return true;
    }(),
  };

  bool _removePaneOpen(String key) => switch (this) {
    final ConsumerState cs =>
      cs.ref.read(_virtPaneUiProvider(_paneUiKey).notifier).removeOpen(key),
    _ => () {
      final f = _getFallbackUi();
      if (!f.value.open.contains(key)) return false;
      f.value = f.value.copyWith(open: {...f.value.open}..remove(key));
      return true;
    }(),
  };

  void _togglePaneOpen(String key) {
    switch (this) {
      case final ConsumerState cs:
        cs.ref.read(_virtPaneUiProvider(_paneUiKey).notifier).toggleOpen(key);
      default:
        final f = _getFallbackUi();
        final open = f.value.open;
        f.value = f.value.copyWith(
          open: open.contains(key)
              ? ({...open}..remove(key))
              : {...open, key},
        );
    }
  }

  void _clearPaneOpen() {
    switch (this) {
      case final ConsumerState cs:
        cs.ref.read(_virtPaneUiProvider(_paneUiKey).notifier).clearOpen();
      default:
        final f = _getFallbackUi();
        if (f.value.open.isEmpty) return;
        f.value = f.value.copyWith(open: const {});
    }
  }

  void _dragIndexWidth(double delta) {
    switch (this) {
      case final ConsumerState cs:
        final cur = cs.ref.read(_virtPaneUiProvider(_paneUiKey)).indexWidth;
        cs.ref
            .read(_virtPaneUiProvider(_paneUiKey).notifier)
            .setIndexWidth((cur + delta).clamp(_indexMin, _indexMax));
      default:
        final f = _getFallbackUi();
        final next = (f.value.indexWidth + delta).clamp(_indexMin, _indexMax);
        if (next != f.value.indexWidth) {
          f.value = f.value.copyWith(indexWidth: next);
        }
    }
  }

  /// [groups] under their titles, with the index beside them where there
  /// is room; a pull runs [onRefresh].
  Widget buildPaneGroups(
    List<VirtPaneGroup> groups, {
    required Future<void> Function() onRefresh,
    List<Widget> header = const [],
  }) {
    Widget buildWithWidth(double indexWidth) {
      return LayoutBuilder(
        builder: (context, cons) {
          final pane = RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(13, 0, 13, 17),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...header,
                        for (final g in groups)
                          Column(
                            key: _groupKeys.putIfAbsent(g.key, GlobalKey.new),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              GroupTitle(
                                g.title,
                                right: g.right.isEmpty ? null : g.right,
                                rightColor: g.warn ? StatePalette.warn : null,
                              ),
                              if (g.note case final note?)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    3,
                                    0,
                                    3,
                                    virtPaneRowGap,
                                  ),
                                  child: Text(note, style: UIs.text12Grey),
                                ),
                              ..._gapped(g.rows),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
          if (cons.maxWidth < _indexFrom || groups.length < 3) return pane;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: indexWidth, child: _buildIndex(groups)),
              PaneDivider(
                onDrag: (dx) {
                  // Towards the index is narrower whichever side it is on.
                  final d = Directionality.of(context) == TextDirection.rtl
                      ? -dx
                      : dx;
                  _dragIndexWidth(d);
                },
              ),
              Expanded(child: pane),
            ],
          );
        },
      );
    }

    if (this case final ConsumerState cs) {
      final ui = cs.ref.watch(_virtPaneUiProvider(_paneUiKey));
      return buildWithWidth(ui.indexWidth);
    }
    return ValueListenableBuilder<_VirtPaneUiState>(
      valueListenable: _getFallbackUi(),
      builder: (_, ui, _) => buildWithWidth(ui.indexWidth),
    );
  }

  Widget _buildIndex(List<VirtPaneGroup> groups) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 13),
      children: [
        for (final g in groups)
          InkWell(
            key: ValueKey('hw:index:${g.key}'),
            borderRadius: BorderRadius.circular(13),
            onTap: () => scrollToPaneGroup(g.key),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          g.dot ??
                          (g.warn ? StatePalette.warn : ChartPalette.accent),
                    ),
                  ),
                  UIs.width7,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.title, style: UIs.text12Bold),
                        Text(
                          g.indexNote,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// The group's own list only: `Scrollable.ensureVisible` would move every
  /// scrollable above it too.
  void scrollToPaneGroup(String key) {
    final ctx = _groupKeys[key]?.currentContext;
    final object = ctx?.findRenderObject();
    if (ctx == null || object == null) return;
    Scrollable.maybeOf(ctx)?.position.ensureVisible(
      object,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// A failure where the groups would be, with a way to ask again.
  Widget buildPaneError(Object e, {required VoidCallback onRetry}) {
    return ListView(
      padding: const EdgeInsets.all(13),
      children: [
        VirtCard(
          icon: Icons.error_outline,
          title: e is VirtErr ? e.title : libL10n.error,
          trailing: Btn.icon(
            text: libL10n.retry,
            icon: const Icon(Icons.refresh, size: 18),
            onTap: onRetry,
          ),
          children: [
            if (e is VirtErr)
              if (e.detail case final d?) Text(d, style: UIs.text12Grey)
              else UIs.placeholder
            else
              Text('$e', style: UIs.text12Grey),
          ],
        ),
      ],
    );
  }

  // --- Rows, as the design draws them ---

  Color get _rowColor =>
      Theme.of(context).cardTheme.color ??
      Theme.of(context).colorScheme.surfaceContainerLow;

  Widget paneBox({
    required Widget child,
    Key? key,
    EdgeInsets padding = const EdgeInsets.symmetric(
      horizontal: 13,
      vertical: 9,
    ),
    Color? color,
    VoidCallback? onTap,
    bool indent = false,
  }) {
    return Padding(
      key: key,
      padding: EdgeInsets.only(left: indent ? virtPaneIndent : 0),
      child: Material(
        color: color ?? _rowColor,
        borderRadius: BorderRadius.circular(13),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }

  /// A row that is typed into, in the same box as the rows around it.
  ///
  /// fl_lib's `Input(noWrap: true)` draws a bare field, which between boxed
  /// rows read as loose text rather than a row of the pane. The field's own
  /// content padding (7 above and below) already gives most of a [paneBox]'s 9,
  /// so the box adds the 2 left: a field with its risen label is then as tall
  /// as a [paneField] row beside it.
  ///
  /// Several [inputs] share one row side by side (a range's two ends, a
  /// host's address and name), 13 apart; one already in an `Expanded` or
  /// `Flexible` keeps its flex, the rest take equal shares. [trailing] sits
  /// after them (a Remove button), with the right edge of a [paneStep] row.
  Widget paneInputRow(
    List<Widget> inputs, {
    bool indent = false,
    Key? key,
    Widget? trailing,
  }) {
    return paneBox(
      key: key,
      indent: indent,
      padding: EdgeInsets.fromLTRB(13, 2, trailing == null ? 13 : 7, 2),
      child: paneInputLine(inputs, trailing: trailing),
    );
  }

  /// The inside of an [paneInputRow], for a box that stacks more than one line
  /// of fields.
  Widget paneInputLine(List<Widget> inputs, {Widget? trailing}) {
    if (inputs.length == 1 && trailing == null) return inputs.single;
    return Row(
      children: [
        for (final (i, input) in inputs.indexed) ...[
          if (i > 0) UIs.width13,
          if (input is Flexible) input else Expanded(child: input),
        ],
        ?trailing,
      ],
    );
  }

  Widget paneIcon(IconData icon, {Color? color}) => Icon(
    icon,
    size: 19,
    color: color ?? Theme.of(context).colorScheme.outline,
  );

  Widget paneField(
    IconData icon,
    String label,
    String value, {
    Key? key,
    bool mono = false,
    bool indent = false,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    return paneBox(
      key: key,
      indent: indent,
      onTap: onTap,
      child: Row(
        children: [
          paneIcon(icon),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: UIs.text11Grey),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontFamily: mono ? 'monospace' : null,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  /// How full something is: what it is, the figure, the bar, and what is
  /// left — the design's meter row.
  Widget paneMeter(
    IconData icon,
    String label,
    String value,
    double? fraction, {
    String? note,
    Key? key,
    bool indent = false,
  }) {
    final f = fraction?.clamp(0.0, 1.0);
    return paneBox(
      key: key,
      indent: indent,
      child: Row(
        children: [
          paneIcon(icon),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(label, style: UIs.text11Grey),
                    UIs.width7,
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                if (f != null) ...[
                  const SizedBox(height: 5),
                  ProgressLine(value: f),
                ],
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(note, style: UIs.text11Grey),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget paneStep(
    IconData icon,
    String label,
    String value, {
    required String key,
    required VoidCallback? onDec,
    required VoidCallback? onInc,
    bool indent = false,
  }) {
    return paneBox(
      key: ValueKey('hw:step:$key'),
      indent: indent,
      padding: const EdgeInsets.fromLTRB(13, 5, 7, 5),
      child: Row(
        children: [
          paneIcon(icon),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: UIs.text11Grey),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Btn.icon(
                    key: ValueKey('hw:step:$key:dec'),
                    text: l10n.virtHwLess,
                    icon: const Icon(Icons.remove, size: 17),
                    onTap: onDec,
                  ),
                  Btn.icon(
                    key: ValueKey('hw:step:$key:inc'),
                    text: l10n.virtHwMore,
                    icon: const Icon(Icons.add, size: 17),
                    onTap: onInc,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget paneToggle(
    IconData icon,
    String label,
    bool value, {
    required String key,
    required ValueChanged<bool>? onChanged,
    String? note,
    bool indent = false,
  }) {
    return paneBox(
      key: ValueKey('hw:toggle:$key'),
      indent: indent,
      onTap: onChanged == null ? null : () => onChanged(!value),
      child: Row(
        children: [
          paneIcon(icon),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: UIs.text13),
                if (note != null) Text(note, style: UIs.text11Grey),
              ],
            ),
          ),
          SwitchX(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget paneSeg(
    IconData icon,
    String label,
    List<String> options,
    String? selected, {
    required String key,
    required ValueChanged<String>? onSelected,
    bool indent = false,
  }) {
    return paneBox(
      key: ValueKey('hw:seg:$key'),
      indent: indent,
      padding: const EdgeInsets.fromLTRB(13, 7, 7, 7),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        spacing: 13,
        runSpacing: 7,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              paneIcon(icon),
              UIs.width13,
              Text(label, style: UIs.text13),
            ],
          ),
          SegmentedTabs<String?>(
            selected: selected,
            onSelected: (v) {
              if (v != null && v != selected) onSelected?.call(v);
            },
            segments: [
              for (final o in options) SegmentedTab(value: o, label: o),
            ],
          ),
        ],
      ),
    );
  }

  Widget paneChoice(List<VirtPaneChoice> options, {bool indent = false}) {
    final scheme = Theme.of(context).colorScheme;
    return paneBox(
      indent: indent,
      padding: const EdgeInsets.all(5),
      child: Column(
        children: [
          for (final o in options)
            Material(
              key: ValueKey(o.key),
              color: o.selected
                  ? scheme.secondaryContainer
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: o.onTap,
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Row(
                    children: [
                      paneIcon(
                        o.icon,
                        color: o.selected ? scheme.onSecondaryContainer : null,
                      ),
                      UIs.width13,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UIs.text13.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (o.sub case final sub? when sub.isNotEmpty)
                              Text(sub, style: UIs.text11Grey),
                          ],
                        ),
                      ),
                      if (o.selected) const Icon(Icons.check, size: 17),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A notice among the rows, as the design's callout: a title, what it
  /// means, in the warning colour or the primary one.
  Widget paneCallout(
    String title,
    String body, {
    bool warn = true,
    bool indent = false,
    Key? key,
  }) {
    final color = warn ? StatePalette.warn : Theme.of(context).colorScheme.primary;
    return paneBox(
      key: key,
      indent: indent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(warn ? Icons.warning_amber_rounded : Icons.info_outline, size: 19, color: color),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: UIs.text13Bold.copyWith(color: color)),
                const SizedBox(height: 2),
                Text(body, style: UIs.text12Grey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The rows a [paneDisc] opened, unfolded under it rather than put on screen
  /// between two frames.
  ///
  /// A [Reveal] per device rather than one around all of them, so a fold moves
  /// one group of rows and the rest of the pane stays where it is.
  ///
  /// Spaced by [_gapped], since a `Reveal` is one element of the group's row
  /// list and the group's per-row padding stops at its edge.
  Widget paneReveal(String key, List<Widget> rows) {
    if (this case final ConsumerState cs) {
      final open = cs.ref.watch(
        _virtPaneUiProvider(_paneUiKey).select((s) => s.open.contains(key)),
      );
      return Reveal(open: open, children: _gapped(rows));
    }
    return ValueListenableBuilder<_VirtPaneUiState>(
      valueListenable: _getFallbackUi(),
      builder: (_, ui, _) =>
          Reveal(open: ui.open.contains(key), children: _gapped(rows)),
    );
  }

  /// A device's row, which opens and closes its own rows under it.
  ///
  /// [badge] sits after the label (a snapshot's "current"), and [marked]
  /// draws the icon in the primary colour while the row is closed.
  Widget paneDisc(
    String key,
    IconData icon,
    String label,
    String summary, {
    VoidCallback? onTap,
    Widget? badge,
    bool marked = false,
  }) {
    Widget buildRow(bool open) {
      final scheme = Theme.of(context).colorScheme;
      return paneBox(
        key: ValueKey('hw:disc:$key'),
        padding: const EdgeInsets.all(13),
        color: open ? scheme.surfaceContainerHigh : null,
        onTap: onTap ?? () => _togglePaneOpen(key),
        // Most of the row for the label, not all of it: a long name (a
        // snapshot's, deep in the tree, on a phone) ellipsises before the
        // summary is gone. The summary takes whatever the label leaves.
        child: LayoutBuilder(
          builder: (context, cons) => Row(
            children: [
              paneIcon(icon, color: open || marked ? scheme.primary : null),
              UIs.width13,
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cons.maxWidth * 0.6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text13.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (badge != null) ...[UIs.width7, badge],
                  ],
                ),
              ),
              UIs.width13,
              Expanded(
                child: Text(
                  summary,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey,
                ),
              ),
              UIs.width7,
              Icon(
                open ? Icons.expand_less : Icons.expand_more,
                size: 17,
                color: scheme.outline,
              ),
            ],
          ),
        ),
      );
    }

    if (this case final ConsumerState cs) {
      final open = cs.ref.watch(
        _virtPaneUiProvider(_paneUiKey).select((s) => s.open.contains(key)),
      );
      return buildRow(open);
    }
    return ValueListenableBuilder<_VirtPaneUiState>(
      valueListenable: _getFallbackUi(),
      builder: (_, ui, _) => buildRow(ui.open.contains(key)),
    );
  }

  Widget paneText(String text, {bool indent = false, bool error = false}) {
    return Padding(
      padding: EdgeInsets.only(left: (indent ? virtPaneIndent : 0) + 13, right: 13),
      child: Text(
        text,
        style: error
            ? UIs.text12.copyWith(color: Theme.of(context).colorScheme.error)
            : UIs.text12Grey,
      ),
    );
  }

  /// A group with nothing more to it yet: what it is for, and the way to add.
  Widget paneEmpty(
    String text,
    String action, {
    required String key,
    required VoidCallback? onTap,
    IconData icon = Icons.add,
  }) {
    return DashedBorder(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 7, 7, 7),
        child: Row(
          children: [
            Expanded(child: Text(text, style: UIs.text12Grey)),
            Btn.row(
              key: ValueKey(key),
              text: action,
              icon: Icon(icon, size: 17),
              onTap: onTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget paneActions(List<VirtPaneAction> actions, {bool indent = false}) {
    final error = Theme.of(context).colorScheme.error;
    return Padding(
      padding: EdgeInsets.only(left: indent ? virtPaneIndent : 0),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 7,
        runSpacing: 7,
        children: [
          for (final a in actions)
            if (a.primary)
              Btn.elevated(
                key: a.key == null ? null : ValueKey<String>(a.key!),
                text: a.text,
                mainAxisSize: MainAxisSize.min,
                onTap: a.onTap,
              )
            else
              Btn.row(
                key: a.key == null ? null : ValueKey<String>(a.key!),
                text: a.text,
                // Its own width: at the row's, each took a line of its own,
                // left-aligned, instead of sitting together at the end.
                mainAxisSize: MainAxisSize.min,
                icon: Icon(
                  a.icon ?? Icons.check,
                  size: 17,
                  color: a.danger ? error : null,
                ),
                textStyle: a.danger ? TextStyle(color: error) : null,
                onTap: a.onTap,
              ),
        ],
      ),
    );
  }

  /// One boot device: its place, what it is, and the arrows that move it.
  /// Tapped, it is booted from or not.
  Widget paneReorder({
    required String key,
    required String ord,
    required bool first,
    required (IconData, String, String) device,
    required VoidCallback onToggle,
    required VoidCallback? onUp,
    required VoidCallback? onDown,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, label, summary) = device;
    return Opacity(
      opacity: ord == '–' ? 0.5 : 1,
      child: paneBox(
        key: ValueKey('hw:$key'),
        padding: const EdgeInsets.fromLTRB(13, 5, 7, 5),
        onTap: onToggle,
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 19),
              height: 19,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: first ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                ord,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: first ? scheme.onPrimary : null,
                ),
              ),
            ),
            UIs.width7,
            paneIcon(icon),
            UIs.width7,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: UIs.text13.copyWith(fontWeight: FontWeight.w500),
                  ),
                  if (summary.isNotEmpty)
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text11Grey,
                    ),
                ],
              ),
            ),
            Btn.icon(
              key: ValueKey('hw:$key:up'),
              text: l10n.virtHwMoveUp,
              icon: const Icon(Icons.arrow_upward, size: 17),
              onTap: onUp,
            ),
            Btn.icon(
              key: ValueKey('hw:$key:down'),
              text: l10n.virtHwMoveDown,
              icon: const Icon(Icons.arrow_downward, size: 17),
              onTap: onDown,
            ),
          ],
        ),
      ),
    );
  }
}

/// The guest views' pane: the rows above, and every change made through
/// [applyHwChange] against the one hardware read those views share — the same
/// pending changes, the same revision sent back, the same conflict.
mixin VirtEditPane<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W> {
  String get editServerId;
  VirtGuest get editGuest;
  VirtCapabilities get editCaps;

  VirtHostNotifier get editNotifier =>
      ref.read(virtHostProvider(editServerId).notifier);

  VirtHardwareProvider get editHwProvider =>
      virtHardwareProvider(editServerId, editGuest.id);

  bool get editIsLxc => editGuest.kind == VirtGuestKind.lxc;

  VirtHostKind? get editHostKind => ref.read(virtHostProvider(editServerId)).kind;

  bool get editIsPve => editHostKind == VirtHostKind.pve;

  /// The pane: [groupsOf]'s groups under their titles, with the index
  /// beside them where there is room, once the hardware is read.
  Widget buildEditPane(
    List<VirtPaneGroup> Function(VirtHardware hw, bool busy) groupsOf,
  ) {
    final async = ref.watch(editHwProvider);
    final busy = ref.watch(
      virtHostProvider(
        editServerId,
      ).select((s) => s.isBusy(editGuest.id)),
    );
    final hw = async.value;
    if (async.error case final e?) {
      return buildPaneError(e, onRetry: () => ref.invalidate(editHwProvider));
    }
    if (hw == null) return const Center(child: SizedLoading.medium);
    return buildPaneGroups(
      groupsOf(hw, busy),
      onRefresh: () => ref.refresh(editHwProvider.future),
    );
  }

  // --- Pending ---

  static const _cpuKeys = {
    'cpu', 'cores', 'sockets', 'vcpus', 'cpulimit', 'cpuunits', 'numa',
    'affinity',
  };
  static const _memKeys = {'memory', 'balloon', 'swap', 'shares'};
  static const _bootKeys = {'boot', 'bootdisk'};
  static const _settingsKeys = {
    'name', 'hostname', 'description', 'onboot', 'protection',
  };
  static final _nicKey = RegExp(
    r'^net\d+$|^([0-9a-f]{2}:){5}[0-9a-f]{2}$',
    caseSensitive: false,
  );
  static final _diskKey = RegExp(
    r'^((ide|sata|scsi|virtio|mp|unused|efidisk|tpmstate)\d+|rootfs|(vd|sd|hd|xvd)[a-z]+)$',
  );

  /// Which part of the pane a pending change is shown in: beside the field
  /// or device it changes, so what waits for a restart is read where it is
  /// set. A key none of them has — an option this app does not edit — is
  /// [VirtPendingPlace.other], shown with the configuration file.
  VirtPendingPlace placeOfPending(VirtHardware hw, String key) {
    if (_cpuKeys.contains(key)) return VirtPendingPlace.cpu;
    if (_memKeys.contains(key)) return VirtPendingPlace.memory;
    if (_bootKeys.contains(key)) return VirtPendingPlace.boot;
    if (_settingsKeys.contains(key)) return VirtPendingPlace.settings;
    if (hw.nic(key) != null || _nicKey.hasMatch(key)) return VirtPendingPlace.nic;
    if (hw.disk(key) != null || _diskKey.hasMatch(key)) {
      return VirtPendingPlace.disk;
    }
    return VirtPendingPlace.other;
  }

  /// The pending changes [where] picks, one row each.
  List<Widget> buildPendingRows(
    VirtHardware hw,
    bool busy,
    bool Function(VirtPendingField p) where, {
    bool indent = false,
  }) => [
    for (final p in hw.pending)
      if (where(p)) _pendingRow(hw, p, busy, indent: indent),
  ];

  /// One pending change: what the guest runs with now, what the next start
  /// gets, and — where the host keeps such a list (PVE) — dropping it.
  Widget _pendingRow(
    VirtHardware hw,
    VirtPendingField p,
    bool busy, {
    bool indent = false,
  }) {
    final value = p.delete
        ? '${p.current ?? ''} → ${libL10n.delete}'
        : '${p.current ?? '—'} → ${p.pending ?? '—'}';
    return paneBox(
      key: ValueKey('hw:pending:${p.key}'),
      indent: indent,
      color: StatePalette.warn.withValues(alpha: 0.1),
      padding: const EdgeInsets.fromLTRB(13, 5, 5, 5),
      child: Row(
        children: [
          paneIcon(Icons.schedule, color: StatePalette.warn),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${p.key} · ${l10n.virtHwLater}',
                  style: UIs.text11.copyWith(color: StatePalette.warn),
                ),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12,
                ),
              ],
            ),
          ),
          if (editCaps.hardwareRevert)
            Btn.icon(
              key: ValueKey('hw:revert:${p.key}'),
              text: l10n.virtHwRevert,
              icon: const Icon(Icons.undo, size: 17),
              onTap: busy ? null : () => applyHwChange(hw, VirtHwRevert([p.key])),
            ),
        ],
      ),
    );
  }

  String? hwIssueText(VirtHardware hw, VirtHwIssue? issue) =>
      virtHwIssueText(issue, limits: hw.limits, pve: editIsPve);

  /// Makes [change] and, when the host took it, drops the draft with
  /// [clear].
  Future<void> saveHwChange(
    VirtHardware hw,
    VirtHwChange change,
    void Function() clear,
  ) async {
    if (await applyHwChange(hw, change) && mounted) {
      clear();
    }
  }

  /// Makes [change], says what came of it, and reads the hardware again.
  /// True when the host took it.
  Future<bool> applyHwChange(VirtHardware hw, VirtHwChange change) async =>
      await applyHwChangeFor(hw, change) == VirtApplied.done;

  /// [applyHwChange], saying why it did not: a caller holding a draft keeps it
  /// through a failure that retrying could get past, and not through a
  /// conflict, which says its base is gone.
  Future<VirtApplied> applyHwChangeFor(VirtHardware hw, VirtHwChange change) async {
    final issue = virtHwIssue(hw, change, host: editHostKind);
    if (issue != null) {
      Toast.warn(hwIssueText(hw, issue) ?? libL10n.fail);
      return VirtApplied.refused;
    }
    final VirtHwOutcome outcome;
    try {
      outcome = await editNotifier.changeHardware(editGuest.id, hw, change);
    } on VirtErr catch (e) {
      final conflict = e.type == VirtErrType.conflict;
      if (conflict) {
        Toast.warn(e.title, body: l10n.virtErrConflictTip);
      } else {
        Toast.error(e.title, body: e.detail);
      }
      return conflict ? VirtApplied.conflict : VirtApplied.failed;
    } catch (e, s) {
      Loggers.app.warning('Virtualization hardware', e, s);
      Toast.error(libL10n.fail, body: '$e');
      return VirtApplied.failed;
    }
    if (!mounted) return VirtApplied.done;
    final before = {for (final p in hw.pending) p.key};
    VirtHardware? after;
    try {
      after = await ref.read(editHwProvider.future);
    } catch (_) {
      // The view shows why it cannot read.
    }
    final waits =
        outcome.liveError != null ||
        (after?.pending.any((p) => !before.contains(p.key)) ?? false);
    if (outcome.volumeKept) {
      Toast.warn(l10n.virtHwVolumeKept);
    } else if (waits && change is! VirtHwRevert) {
      Toast.info(l10n.virtHwAppliesOnRestart, body: outcome.liveError);
    } else {
      Toast.success(libL10n.success);
    }
    return VirtApplied.done;
  }
}

/// How [applyHwChange] ended.
enum VirtApplied {
  done,

  /// Not sent: the change itself is not one the guest takes.
  refused,

  /// The host has changed since the read the change was made from.
  conflict,

  /// Anything else: the host could not be reached, or said no.
  failed,
}

enum VirtPendingPlace { cpu, memory, disk, nic, boot, settings, other }

/// One group of the pane: its heading and rows, and its line in the index.
final class VirtPaneGroup {
  const VirtPaneGroup({
    required this.key,
    required this.title,
    required this.right,
    required this.warn,
    required this.indexNote,
    required this.rows,
    this.dot,
    this.note,
  });

  final String key;
  final String title;

  /// Beside the rule: what the group amounts to, or that it waits.
  final String right;

  /// [right] is a change waiting for the next start.
  final bool warn;
  final String indexNote;
  final List<Widget> rows;

  /// The index's dot, where the group's own colour says more than state
  /// does: red for the group that deletes.
  final Color? dot;

  /// A line under the title about the whole group, as the design's group
  /// note: what every row of it has in common.
  final String? note;
}

final class VirtPaneAction {
  const VirtPaneAction(
    this.text, {
    this.icon,
    this.key,
    this.primary = false,
    this.danger = false,
    required this.onTap,
  });

  final String text;
  final IconData? icon;
  final String? key;
  final bool primary;
  final bool danger;
  final VoidCallback? onTap;
}

final class VirtPaneChoice {
  const VirtPaneChoice({
    required this.key,
    required this.icon,
    required this.label,
    this.sub,
    required this.selected,
    required this.onTap,
  });

  final String key;
  final IconData icon;
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback? onTap;
}

/// Makes [change] through the host's notifier and says what came of it.
/// True when the host took it.
Future<bool> virtManage(
  WidgetRef ref,
  String serverId,
  VirtResourceChange change, {
  bool quiet = false,
}) async =>
    await virtManageFor(ref, serverId, change, quiet: quiet) == VirtApplied.done;

/// [virtManage], saying why it did not: a draft is kept through a failure
/// that retrying could get past, and dropped on a conflict, which says the
/// read it was made from is gone.
Future<VirtApplied> virtManageFor(
  WidgetRef ref,
  String serverId,
  VirtResourceChange change, {
  bool quiet = false,
}) async {
  // Read before the await: the page may be left while the host works, and
  // a disposed ref throws — which would report a change that was made as
  // failed.
  final pending =
      (change is VirtNetworkCreate || change is VirtNetworkDelete) &&
      (ref.read(virtHostProvider(serverId)).data?.capabilities.networkApply ??
          false);
  try {
    await ref.read(virtHostProvider(serverId).notifier).manage(change);
    if (!quiet) {
      Toast.success(pending ? l10n.virtNetPendingSaved : libL10n.success);
    }
    return VirtApplied.done;
  } on VirtErr catch (e) {
    if (e.type == VirtErrType.conflict) {
      Toast.warn(e.title, body: e.detail);
      return VirtApplied.conflict;
    }
    Toast.error(e.title, body: e.detail);
  } catch (e, s) {
    Loggers.app.warning('Virtualization storage or network', e, s);
    Toast.error(libL10n.fail, body: '$e');
  }
  return VirtApplied.failed;
}
