import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/structured_formatter.dart';

enum _StructuredMode { structured, formatted }

const _kMaxInlineValueChars = 512;
const _kMaxCsvCellChars = 256;
const _kMaxMonospaceLineChars = 1024;

String _boundedPreviewText(String value, int maxChars) {
  if (value.length <= maxChars) return value;
  var cut = maxChars;
  if (cut > 0) {
    final prev = value.codeUnitAt(cut - 1);
    if (prev >= 0xD800 && prev <= 0xDBFF) cut--;
  }
  return '${value.substring(0, cut)}…';
}

Future<void> _showFullValueSheet(
  BuildContext context, {
  required String title,
  required String value,
}) async {
  await context.showSheet<void>(
    title: title,
    child: SizedBox(
      height: 360,
      child: _VirtualizedMonospaceView(text: value),
    ),
    actions: [
      Btn.cancel(),
      Btn.text(
        text: libL10n.copy,
        onTap: () {
          Pfs.copy(value);
          Toast.show(libL10n.copy);
          context.popSheet();
        },
      ),
    ],
  );
}

final _structuredPreviewProvider = NotifierProvider.autoDispose
    .family<_StructuredPreviewNotifier, _StructuredPreviewState, Object>(
      _StructuredPreviewNotifier.new,
    );

final class _StructuredPreviewState {
  const _StructuredPreviewState({
    this.result,
    this.loading = true,
    this.mode = _StructuredMode.structured,
    this.expanded = const {},
  });

  final StructuredParseResult? result;
  final bool loading;
  final _StructuredMode mode;

  /// Keys of expanded tree branches (e.g. `0/2/1`) so large trees stay
  /// virtualized inside a single `ListView.builder`.
  final Set<String> expanded;

  _StructuredPreviewState copyWith({
    StructuredParseResult? result,
    bool? loading,
    _StructuredMode? mode,
    Set<String>? expanded,
  }) => _StructuredPreviewState(
    result: result ?? this.result,
    loading: loading ?? this.loading,
    mode: mode ?? this.mode,
    expanded: expanded ?? this.expanded,
  );
}

final class _StructuredPreviewNotifier
    extends Notifier<_StructuredPreviewState> {
  _StructuredPreviewNotifier(this.key);

  final Object key;

  @override
  _StructuredPreviewState build() => const _StructuredPreviewState();

  Future<void> load({
    required String nativePath,
    required StructuredFormat format,
    Future<StructuredParseResult> Function(StructuredParseRequest)? loader,
  }) async {
    final req = StructuredParseRequest(path: nativePath, format: format);
    final res = loader != null
        ? await loader(req)
        : await compute(parseStructuredFile, req);
    if (!ref.mounted) return;
    final expanded = <String>{};
    // Auto-expand only small root sets so initial build stays instant.
    if (res.roots.length <= 8) {
      for (var i = 0; i < res.roots.length; i++) {
        if (res.roots[i].isBranch && res.roots[i].children.length <= 32) {
          expanded.add('$i');
        }
      }
    }
    state = state.copyWith(result: res, loading: false, expanded: expanded);
  }

  void setMode(_StructuredMode mode) => state = state.copyWith(mode: mode);

  void toggleExpanded(String branchKey) {
    final next = {...state.expanded};
    if (!next.remove(branchKey)) next.add(branchKey);
    state = state.copyWith(expanded: next);
  }
}

/// Read-only formatted / virtualized tree / table preview for JSON, JSONL,
/// YAML, XML, CSV, TSV, and HTML files.
class StructuredPreviewView extends ConsumerStatefulWidget {
  const StructuredPreviewView({
    super.key,
    required this.nativePath,
    required this.format,
    this.onOpenEditor,
    this.loader,
  });

  final String nativePath;
  final StructuredFormat format;
  final VoidCallback? onOpenEditor;
  final Future<StructuredParseResult> Function(StructuredParseRequest)? loader;

  @override
  ConsumerState<StructuredPreviewView> createState() =>
      _StructuredPreviewViewState();
}

class _StructuredPreviewViewState extends ConsumerState<StructuredPreviewView> {
  final _stateKey = Object();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(_structuredPreviewProvider(_stateKey).notifier)
          .load(
            nativePath: widget.nativePath,
            format: widget.format,
            loader: widget.loader,
          );
    });
  }

  List<_FlatTreeRow> _flattenTree(
    List<StructuredNode> roots,
    Set<String> expanded,
  ) {
    final rows = <_FlatTreeRow>[];
    void visit(List<StructuredNode> nodes, int depth, String prefix) {
      for (var i = 0; i < nodes.length; i++) {
        final node = nodes[i];
        final key = prefix.isEmpty ? '$i' : '$prefix/$i';
        final isExpanded = node.isBranch && expanded.contains(key);
        rows.add(
          _FlatTreeRow(
            key: key,
            node: node,
            depth: depth,
            expanded: isExpanded,
          ),
        );
        if (isExpanded) {
          visit(node.children, depth + 1, key);
        }
      }
    }

    visit(roots, 0, '');
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_structuredPreviewProvider(_stateKey));
    if (st.loading) return const Center(child: SizedLoading.medium);
    final res = st.result;
    if (res == null || res.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 36,
                color: Theme.of(context).colorScheme.error,
              ),
              UIs.height13,
              Text(
                res?.error ?? libL10n.fail,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (widget.onOpenEditor != null) ...[
                UIs.height13,
                FilledButton.tonalIcon(
                  onPressed: widget.onOpenEditor,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(libL10n.edit),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final hasFormattedToggle =
        res.prettyText != null && (res.roots.isNotEmpty || res.html != null);

    return Column(
      children: [
        if (hasFormattedToggle)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                SegmentedTabs<_StructuredMode>(
                  selected: st.mode,
                  onSelected: (v) => ref
                      .read(_structuredPreviewProvider(_stateKey).notifier)
                      .setMode(v),
                  segments: [
                    SegmentedTab(
                      value: _StructuredMode.structured,
                      label: res.html != null
                          ? libL10n.preview
                          : l10n.filePreviewTree,
                    ),
                    SegmentedTab(
                      value: _StructuredMode.formatted,
                      label: res.html != null
                          ? libL10n.source
                          : l10n.filePreviewFormatted,
                    ),
                  ],
                ),
                const Spacer(),
                if (res.truncated)
                  Flexible(
                    child: Text(
                      l10n.filePreviewTruncated(kStructuredMaxTreeNodes),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(child: _buildContent(context, res, st)),
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    StructuredParseResult res,
    _StructuredPreviewState st,
  ) {
    if (st.mode == _StructuredMode.formatted && res.prettyText != null) {
      return _VirtualizedMonospaceView(text: res.prettyText!);
    }
    if (res.table case final table?) {
      return _CsvTableView(table: table);
    }
    if (res.html case final html?) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (html.title != null && html.title!.isNotEmpty) ...[
              SelectableText(
                html.title!,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              UIs.height13,
            ],
            SelectableText(
              html.readableText.isEmpty ? libL10n.empty : html.readableText,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }
    if (res.roots.isEmpty) {
      return Center(child: Text(libL10n.empty));
    }
    final rows = _flattenTree(res.roots, st.expanded);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: rows.length,
      itemBuilder: (context, index) => _buildTreeRow(context, rows[index]),
    );
  }

  Widget _buildTreeRow(BuildContext context, _FlatTreeRow row) {
    final cs = Theme.of(context).colorScheme;
    final node = row.node;
    final indent = (row.depth * 16.0).clamp(0.0, 224.0);

    if (!node.isBranch) {
      final fullValue = node.value;
      final isLongValue =
          fullValue != null && fullValue.length > _kMaxInlineValueChars;
      final displayValue = fullValue == null
          ? null
          : _boundedPreviewText(fullValue, _kMaxInlineValueChars);
      return InkWell(
        onTap: fullValue == null
            ? null
            : () {
                if (isLongValue) {
                  _showFullValueSheet(
                    context,
                    title: node.label,
                    value: fullValue,
                  );
                } else {
                  Pfs.copy(fullValue);
                  Toast.show(libL10n.copy);
                }
              },
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(indent + 20, 4, 8, 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final avail = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 220.0;
              final maxLabelWidth = (avail * 0.45).clamp(0.0, 220.0);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    flex: displayValue == null ? 1 : 0,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: displayValue == null
                            ? constraints.maxWidth
                            : maxLabelWidth,
                      ),
                      child: Text(
                        node.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ),
                  if (displayValue != null) ...[
                    Text(
                      ': ',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        displayValue,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          color: _valueColor(cs, node.typeTag),
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      );
    }

    return InkWell(
      onTap: () => ref
          .read(_structuredPreviewProvider(_stateKey).notifier)
          .toggleExpanded(row.key),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: EdgeInsets.fromLTRB(indent, 4, 8, 4),
        child: Row(
          children: [
            Icon(
              row.expanded
                  ? Icons.keyboard_arrow_down
                  : Icons.keyboard_arrow_right,
              size: 18,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(width: 2),
            Flexible(
              child: Text(
                node.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: cs.primary,
                ),
              ),
            ),
            if (node.typeTag != null) ...[
              const SizedBox(width: 6),
              Text(
                node.typeTag!,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Color _valueColor(ColorScheme cs, String? tag) => switch (tag) {
    'num' => cs.tertiary,
    'bool' => cs.secondary,
    'null' || 'ref' => cs.onSurfaceVariant,
    _ => cs.onSurface,
  };
}

final class _FlatTreeRow {
  const _FlatTreeRow({
    required this.key,
    required this.node,
    required this.depth,
    required this.expanded,
  });

  final String key;
  final StructuredNode node;
  final int depth;
  final bool expanded;
}

class _CsvTableView extends StatefulWidget {
  const _CsvTableView({required this.table});

  final StructuredTable table;

  @override
  State<_CsvTableView> createState() => _CsvTableViewState();
}

class _CsvTableViewState extends State<_CsvTableView> {
  final _hCtrl = ScrollController();

  @override
  void dispose() {
    _hCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final table = widget.table;
    final cs = Theme.of(context).colorScheme;
    var maxCols = table.headers.length;
    for (final row in table.rows) {
      if (row.length > maxCols) maxCols = row.length;
    }
    final colCount = maxCols.clamp(0, kStructuredMaxTableCols);
    if (colCount == 0) {
      return Center(child: Text(libL10n.empty));
    }
    final headers = List<String>.generate(
      colCount,
      (i) => i < table.headers.length ? table.headers[i] : 'Col ${i + 1}',
      growable: false,
    );
    final totalWidth = (colCount * 160.0).clamp(
      320.0,
      kStructuredMaxTableCols * 160.0,
    );
    return Column(
      children: [
        if (table.truncated)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.filePreviewTruncated(table.rows.length),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          ),
        Expanded(
          child: Scrollbar(
            controller: _hCtrl,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _hCtrl,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: totalWidth,
                child: Column(
                  children: [
                    Container(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          for (final h in headers)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  h,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Divider(
                      height: Hairline.thickness,
                      color: Hairline.color(context),
                    ),
                    Expanded(
                      child: ListView.separated(
                        itemCount: table.rows.length,
                        separatorBuilder: (context, _) => Divider(
                          height: Hairline.thickness,
                          color: Hairline.color(context),
                        ),
                        itemBuilder: (context, rowIdx) {
                          final row = table.rows[rowIdx];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              children: [
                                for (var c = 0; c < colCount; c++)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: _buildCsvCell(
                                        context,
                                        header: headers[c],
                                        value: c < row.length ? row[c] : '',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildCsvCell(
    BuildContext context, {
    required String header,
    required String value,
  }) {
    const style = TextStyle(fontFamily: 'monospace', fontSize: 12.5);
    if (value.length <= _kMaxCsvCellChars) {
      return SelectableText(value, style: style);
    }
    return InkWell(
      onTap: () => _showFullValueSheet(context, title: header, value: value),
      borderRadius: BorderRadius.circular(4),
      child: Text(
        _boundedPreviewText(value, _kMaxCsvCellChars),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// Line-virtualized monospace text view so multi-hundred-KB formatted documents
/// never block the UI thread laying out a single huge text paragraph.
class _VirtualizedMonospaceView extends StatefulWidget {
  const _VirtualizedMonospaceView({required this.text});

  final String text;

  @override
  State<_VirtualizedMonospaceView> createState() =>
      _VirtualizedMonospaceViewState();
}

class _VirtualizedMonospaceViewState extends State<_VirtualizedMonospaceView> {
  late List<String> _lines = _splitBoundedLines(widget.text);

  static List<String> _splitBoundedLines(String text) {
    final result = <String>[];
    for (final line in const LineSplitter().convert(text)) {
      if (line.length <= _kMaxMonospaceLineChars) {
        result.add(line);
        continue;
      }
      var i = 0;
      while (i < line.length) {
        var end = i + _kMaxMonospaceLineChars;
        if (end >= line.length) {
          end = line.length;
        } else {
          final prev = line.codeUnitAt(end - 1);
          if (prev >= 0xD800 && prev <= 0xDBFF && end > i + 1) end--;
        }
        result.add(line.substring(i, end));
        i = end;
      }
    }
    return result;
  }

  @override
  void didUpdateWidget(_VirtualizedMonospaceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _lines = _splitBoundedLines(widget.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: _lines.length,
        itemBuilder: (context, i) => Text(
          _lines[i],
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13,
            height: 1.45,
          ),
        ),
      ),
    );
  }
}
