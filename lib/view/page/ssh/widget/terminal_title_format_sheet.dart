import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/terminal_title.dart';

/// Opens the interactive terminal AppBar title format customizer sheet.
///
/// Supports both a visual block builder (reorderable fields + separator picker)
/// and a raw template editor backed by the same `Stores.setting.termTitleFormat`
/// preference.
Future<void> showTerminalTitleFormatSheet(
  BuildContext context, {
  String? sampleServer,
  String? sampleProto,
  String? sampleDir,
  String? sampleUser,
  String? sampleBin,
  String? sampleOscTitle,
}) {
  return context.showSheet<void>(
    title: l10n.termTitleFormat,
    child: _TerminalTitleFormatEditor(
      sampleServer: sampleServer ?? 'pve',
      sampleProto: sampleProto ?? 'SSH',
      sampleDir: sampleDir ?? '/root/proj/sbm',
      sampleUser: sampleUser ?? (sampleDir == null ? 'root' : null),
      sampleBin: sampleBin ?? 'cargo',
      sampleOscTitle: sampleOscTitle ?? 'cargo build --release — pve:~/proj/sbm',
    ),
  );
}

enum _EditorMode { blocks, template }

final class _TerminalTitleFormatEditor extends StatefulWidget {
  const _TerminalTitleFormatEditor({
    required this.sampleServer,
    required this.sampleProto,
    required this.sampleDir,
    required this.sampleUser,
    required this.sampleBin,
    required this.sampleOscTitle,
  });

  final String sampleServer;
  final String sampleProto;
  final String sampleDir;
  final String? sampleUser;
  final String sampleBin;
  final String sampleOscTitle;

  @override
  State<_TerminalTitleFormatEditor> createState() =>
      _TerminalTitleFormatEditorState();
}

final class _TerminalTitleFormatEditorState
    extends State<_TerminalTitleFormatEditor> {
  late String _template;
  late _EditorMode _mode;
  late List<String> _tokens;
  late String _separator;
  late final TextEditingController _ctrl;
  int? _hoverTargetIndex;

  @override
  void initState() {
    super.initState();
    final stored = Stores.setting.termTitleFormat.fetch();
    _template = stored.trim().isEmpty
        ? TerminalTitleFormat.defaultTemplate
        : stored;
    final parsed = TerminalTitleFormat.tryParseVisual(_template);
    if (parsed != null && parsed.tokens.isNotEmpty) {
      _mode = _EditorMode.blocks;
      _tokens = List<String>.of(parsed.tokens);
      _separator = parsed.separator;
    } else {
      _mode = _EditorMode.template;
      final extracted = TerminalTitleFormat.extractFieldKeys(_template);
      _tokens = extracted.isNotEmpty ? extracted : ['dir', 'bin'];
      _separator = TerminalTitleFormat.separators.first;
    }
    _ctrl = TextEditingController(text: _template);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _commitTemplate(String next, {bool syncVisual = true}) {
    _template = next;
    Stores.setting.termTitleFormat.put(next);
    if (_ctrl.text != next) {
      _ctrl.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }
    if (syncVisual) {
      final parsed = TerminalTitleFormat.tryParseVisual(next);
      if (parsed != null && parsed.tokens.isNotEmpty) {
        _tokens = List<String>.of(parsed.tokens);
        _separator = parsed.separator;
      }
    }
    setState(() {});
  }

  void _commitVisual() {
    if (_tokens.isEmpty) return;
    final next = TerminalTitleFormat.buildVisualTemplate(_tokens, _separator);
    _commitTemplate(next, syncVisual: false);
  }

  void _switchMode(_EditorMode next) {
    if (_mode == next) return;
    if (next == _EditorMode.blocks) {
      // Populate visual draft without overwriting a freeform template in
      // storage until the user actually edits a block or separator.
      final parsed = TerminalTitleFormat.tryParseVisual(_template);
      if (parsed != null && parsed.tokens.isNotEmpty) {
        _tokens = List<String>.of(parsed.tokens);
        _separator = parsed.separator;
      } else {
        final extracted = TerminalTitleFormat.extractFieldKeys(_template);
        _tokens = extracted.isNotEmpty ? extracted : ['dir', 'bin'];
        _separator = TerminalTitleFormat.separators.first;
      }
    }
    setState(() => _mode = next);
  }

  void _toggleField(String key) {
    final idx = _tokens.indexOf(key);
    if (idx >= 0) {
      // Keep at least one field so the title template is never persisted empty.
      if (_tokens.length <= 1) return;
      _tokens.removeAt(idx);
    } else {
      _tokens.add(key);
    }
    _commitVisual();
  }

  void _removeTokenAt(int index) {
    if (_tokens.length <= 1 || index < 0 || index >= _tokens.length) return;
    _tokens.removeAt(index);
    _commitVisual();
  }

  void _reorderTokens(int from, int to) {
    if (from == to || from < 0 || from >= _tokens.length) return;
    final moved = _tokens.removeAt(from);
    _tokens.insert(to.clamp(0, _tokens.length), moved);
    _commitVisual();
  }

  void _insertTemplateVar(String key) {
    final token = '{$key}';
    final sel = _ctrl.selection;
    final text = _ctrl.text;
    final String next;
    final int caret;
    if (sel.isValid && sel.start >= 0 && sel.end <= text.length) {
      next = text.replaceRange(sel.start, sel.end, token);
      caret = sel.start + token.length;
    } else {
      final trimmed = text.trimRight();
      next = trimmed.isEmpty ? token : '$trimmed $token';
      caret = next.length;
    }
    _template = next;
    Stores.setting.termTitleFormat.put(next);
    _ctrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: caret),
    );
    setState(() {});
  }

  String _fieldLabel(String key) => switch (key) {
    'dir' => l10n.termTitleVarDir,
    'full_dir' => l10n.termTitleVarFullDir,
    'bin' => l10n.termTitleVarBin,
    'title' => l10n.termTitleVarOsc,
    'server' => l10n.termTitleVarServer,
    'proto' => l10n.termTitleVarProto,
    _ => key,
  };

  String _formatSample(String tpl) => TerminalTitleFormat.format(
    template: tpl,
    serverName: widget.sampleServer,
    protocol: widget.sampleProto,
    workingDir: widget.sampleDir,
    userName: widget.sampleUser,
    binaryName: widget.sampleBin,
    oscTitle: widget.sampleOscTitle,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    final isDefault = _template == TerminalTitleFormat.defaultTemplate;

    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: SegmentedTabs<_EditorMode>(
                    expand: true,
                    segments: [
                      SegmentedTab(
                        value: _EditorMode.blocks,
                        label: l10n.termTitleModeBlocks,
                      ),
                      SegmentedTab(
                        value: _EditorMode.template,
                        label: l10n.termTitleModeTemplate,
                      ),
                    ],
                    selected: _mode,
                    onSelected: _switchMode,
                  ),
                ),
                if (!isDefault) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      _commitTemplate(TerminalTitleFormat.defaultTemplate);
                    },
                    child: Text(libL10n.reset),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _buildPreviewCard(scheme, hairline),
            const SizedBox(height: 14),
            if (_mode == _EditorMode.blocks)
              _buildVisualBuilder(scheme, hairline)
            else
              _buildTemplateEditor(scheme, hairline),
            const SizedBox(height: 14),
            Text(
              l10n.termTitleFormatPresets,
              style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            _buildPresets(scheme, hairline),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard(ColorScheme scheme, Color hairline) {
    final rendered = _formatSample(_template);
    final statusPreview = '78% · ${widget.sampleBin} · ${l10n.programProgress}';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline, width: Hairline.thickness),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          rendered,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            SizedBox.square(
                              dimension: 10,
                              child: CircularProgressIndicator(
                                value: 0.78,
                                strokeWidth: 1.8,
                                color: scheme.primary,
                                backgroundColor: scheme.primary.withValues(
                                  alpha: 0.24,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                statusPreview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: UIs.text11Grey.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    MingCute.more_2_line,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            LinearProgressIndicator(
              value: 0.78,
              minHeight: 2,
              backgroundColor: Colors.transparent,
              color: scheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualBuilder(ColorScheme scheme, Color hairline) {
    final sepLabel = _separator.trim().isEmpty ? '␣' : _separator.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.termTitleOrder,
          style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: hairline, width: Hairline.thickness),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: _tokens.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        l10n.termTitleEmptyTrack,
                        style: UIs.text12Grey,
                      ),
                    ),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var i = 0; i < _tokens.length; i++) ...[
                        if (i > 0)
                          Text(
                            sepLabel,
                            style: UIs.text12Grey.copyWith(
                              fontFamily: 'monospace',
                            ),
                          ),
                        _buildDraggableToken(i, _tokens[i]),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.termTitleFormatVars,
          style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final key in TerminalTitleFormat.fieldKeys)
              _buildFieldChip(
                key,
                used: _tokens.contains(key),
                locked: _tokens.length <= 1 && _tokens.contains(key),
                scheme: scheme,
                hairline: hairline,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l10n.termTitleSeparator,
          style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final sep in TerminalTitleFormat.separators)
              _buildSeparatorButton(sep, scheme, hairline),
          ],
        ),
      ],
    );
  }

  void _clearHoverTarget() {
    if (_hoverTargetIndex != null && mounted) {
      setState(() => _hoverTargetIndex = null);
    }
  }

  Widget _buildDraggableToken(int index, String key) {
    final pill = _TokenPill(
      label: _fieldLabel(key),
      highlighted: _hoverTargetIndex == index,
      onRemove: _tokens.length > 1 ? () => _removeTokenAt(index) : null,
    );
    final feedback = Material(
      color: Colors.transparent,
      child: Opacity(opacity: 0.9, child: pill),
    );
    final childWhenDragging = Opacity(opacity: 0.35, child: pill);
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != index,
      onMove: (_) {
        if (_hoverTargetIndex != index) {
          setState(() => _hoverTargetIndex = index);
        }
      },
      onLeave: (_) {
        if (_hoverTargetIndex == index) {
          setState(() => _hoverTargetIndex = null);
        }
      },
      onAcceptWithDetails: (details) {
        _hoverTargetIndex = null;
        _reorderTokens(details.data, index);
      },
      builder: (context, _, _) => isDesktop
          ? Draggable<int>(
              data: index,
              feedback: feedback,
              childWhenDragging: childWhenDragging,
              onDragEnd: (_) => _clearHoverTarget(),
              onDraggableCanceled: (_, _) => _clearHoverTarget(),
              child: pill,
            )
          : LongPressDraggable<int>(
              data: index,
              feedback: feedback,
              childWhenDragging: childWhenDragging,
              onDragEnd: (_) => _clearHoverTarget(),
              onDraggableCanceled: (_, _) => _clearHoverTarget(),
              child: pill,
            ),
    );
  }

  Widget _buildFieldChip(
    String key, {
    required bool used,
    required bool locked,
    required ColorScheme scheme,
    required Color hairline,
  }) {
    return Material(
      color: used ? scheme.surfaceContainerLow : scheme.surfaceContainerHigh,
      shape: StadiumBorder(
        side: BorderSide(color: hairline, width: Hairline.thickness),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: locked ? null : () => _toggleField(key),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Opacity(
            opacity: used ? 0.55 : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _fieldLabel(key),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '{$key}',
                  style: UIs.text11Grey.copyWith(fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSeparatorButton(
    String sep,
    ColorScheme scheme,
    Color hairline,
  ) {
    final selected = _separator == sep;
    final label = sep.trim().isEmpty ? l10n.termTitleSepSpace : sep.trim();
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: selected
            ? BorderSide.none
            : BorderSide(color: hairline, width: Hairline.thickness),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          _separator = sep;
          _commitVisual();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFamily: sep.trim().isEmpty ? null : 'monospace',
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTemplateEditor(ColorScheme scheme, Color hairline) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Input(
          controller: _ctrl,
          hint: TerminalTitleFormat.defaultTemplate,
          suggestion: false,
          onChanged: (v) => _commitTemplate(v, syncVisual: true),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.termTitleFormatVars,
          style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final key in TerminalTitleFormat.fieldKeys)
              Material(
                color: scheme.surfaceContainerHigh,
                shape: StadiumBorder(
                  side: BorderSide(color: hairline, width: Hairline.thickness),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _insertTemplateVar(key),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '{$key}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(_fieldLabel(key), style: UIs.text11Grey),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPresets(ColorScheme scheme, Color hairline) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline, width: Hairline.thickness),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < TerminalTitleFormat.presets.length; i++) ...[
              if (i > 0)
                Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  color: hairline,
                ),
              _buildPresetRow(TerminalTitleFormat.presets[i], scheme),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPresetRow(String preset, ColorScheme scheme) {
    final selected = _template.trim() == preset;
    return Material(
      color: selected ? scheme.surfaceContainerHigh : Colors.transparent,
      child: InkWell(
        onTap: () => _commitTemplate(preset),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 16,
                color: selected ? scheme.primary : scheme.outline,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  preset,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _formatSample(preset),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: UIs.text11Grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _TokenPill extends StatelessWidget {
  const _TokenPill({
    required this.label,
    required this.highlighted,
    this.onRemove,
  });

  final String label;
  final bool highlighted;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 30),
      child: Container(
        padding: EdgeInsets.only(
          left: 8,
          right: onRemove == null ? 10 : 4,
          top: 4,
          bottom: 4,
        ),
        decoration: ShapeDecoration(
          color: scheme.primaryContainer,
          shape: StadiumBorder(
            side: highlighted
                ? BorderSide(color: scheme.primary, width: 1.5)
                : BorderSide.none,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.drag_indicator,
              size: 14,
              color: scheme.onPrimaryContainer.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.onPrimaryContainer,
              ),
            ),
            if (onRemove != null) ...[
              const SizedBox(width: 2),
              Semantics(
                button: true,
                label: libL10n.delete,
                child: Tooltip(
                  message: libL10n.delete,
                  child: InkWell(
                    onTap: onRemove,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        MingCute.close_line,
                        size: 13,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
