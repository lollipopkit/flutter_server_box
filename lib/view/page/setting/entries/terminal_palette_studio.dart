import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/incoming.dart';
import 'package:server_box/core/utils/drop_zones.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:xterm_plus/ui.dart' hide TerminalThemes;

const _unset = Object();

final class _PaletteStudioState {
  const _PaletteStudioState({
    this.editDark,
    this.expanded = false,
    this.dragging = false,
  });

  /// Null until explicitly chosen, meaning follow the ambient brightness.
  final bool? editDark;
  final bool expanded;
  final bool dragging;

  _PaletteStudioState copyWith({
    Object? editDark = _unset,
    bool? expanded,
    bool? dragging,
  }) => _PaletteStudioState(
    editDark: identical(editDark, _unset) ? this.editDark : editDark as bool?,
    expanded: expanded ?? this.expanded,
    dragging: dragging ?? this.dragging,
  );
}

final _paletteStudioProvider = NotifierProvider.autoDispose
    .family<_PaletteStudioNotifier, _PaletteStudioState, Object>(
      _PaletteStudioNotifier.new,
    );

final class _PaletteStudioNotifier extends Notifier<_PaletteStudioState> {
  _PaletteStudioNotifier(this.key);

  final Object key;

  @override
  _PaletteStudioState build() => const _PaletteStudioState();

  void setEditDark(bool isDark) {
    if (state.editDark != isDark) state = state.copyWith(editDark: isDark);
  }

  void toggleExpanded() {
    state = state.copyWith(expanded: !state.expanded);
  }

  void setDragging(bool dragging) {
    if (state.dragging != dragging) state = state.copyWith(dragging: dragging);
  }
}

/// Inline terminal palette studio embedded inside Settings -> Terminal -> Theme.
///
/// Renders a live mini-terminal preview (with an in-place Dark/Bright slot
/// switcher when `termTheme` is `followApp`), a 1-tap responsive palette grid
/// with right-click / `ContextMenuButton` actions, and direct file-picker /
/// drag-and-drop Import & Export controls built on `fl_lib` widgets.
final class TerminalPaletteStudio extends ConsumerStatefulWidget {
  const TerminalPaletteStudio({super.key, required this.setting});

  final SettingStore setting;

  @override
  ConsumerState<TerminalPaletteStudio> createState() =>
      _TerminalPaletteStudioState();
}

final class _TerminalPaletteStudioState
    extends ConsumerState<TerminalPaletteStudio> {
  final _stateKey = Object();
  late final _listenable = TerminalPalettes.listenableOf(widget.setting);
  bool _ioBusy = false;
  bool _enteredDropZone = false;
  final _pendingDrops = Queue<({List<DropItem> items, bool targetIsDark})>();

  @override
  void dispose() {
    if (_enteredDropZone) {
      _enteredDropZone = false;
      DropZones.leave(this);
    }
    _discardPendingDrops();
    super.dispose();
  }

  void _discardPendingDrops() {
    if (_pendingDrops.isEmpty) return;
    if (isAndroid) {
      final paths = [
        for (final drop in _pendingDrops)
          for (final item in drop.items)
            if (item.path.isNotEmpty) item.path,
      ];
      if (paths.isNotEmpty) {
        unawaited(discardIncomingAfter(paths, null));
      }
    }
    _pendingDrops.clear();
  }

  void _drainPendingDrops() {
    if (_ioBusy || _pendingDrops.isEmpty) return;
    if (!mounted) {
      _discardPendingDrops();
      return;
    }
    final next = _pendingDrops.removeFirst();
    unawaited(_importDroppedItems(next.items, targetIsDark: next.targetIsDark));
  }

  bool _slotIsDark(
    TerminalThemeMode mode, {
    required bool? editDark,
    required bool contextIsDark,
  }) => switch (mode) {
    TerminalThemeMode.dark => true,
    TerminalThemeMode.light => false,
    TerminalThemeMode.followApp => editDark ?? contextIsDark,
  };

  @override
  Widget build(BuildContext context) {
    final studio = ref.watch(_paletteStudioProvider(_stateKey));
    final notifier = ref.read(_paletteStudioProvider(_stateKey).notifier);
    final content = ListenableBuilder(
      listenable: _listenable,
      builder: (context, _) {
        final mode = widget.setting.termTheme.fetch();
        final isDark = _slotIsDark(
          mode,
          editDark: studio.editDark,
          contextIsDark: context.isDark,
        );
        final palettes = TerminalPalettes.installedOf(widget.setting);
        final active = TerminalPalettes.resolve(widget.setting, isDark: isDark);
        final half = active.half(isDark: isDark);
        final previewBg = TerminalLook.previewBackgroundOf(
          context,
          active,
          isDark: isDark,
        );

        return Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildToolbar(context, isDark: isDark),
              UIs.height7,
              _buildLivePreview(
                context,
                mode: mode,
                isDark: isDark,
                active: active,
                half: half,
                background: previewBg,
              ),
              const SizedBox(height: 11),
              _buildPaletteGrid(
                context,
                palettes: palettes,
                active: active,
                isDark: isDark,
                expanded: studio.expanded,
              ),
            ],
          ),
        );
      },
    );

    if (kIsWeb) return content;

    return DropTarget(
      onDragEntered: (_) {
        if (!_enteredDropZone) {
          _enteredDropZone = true;
          notifier.setDragging(true);
          DropZones.enter(this);
        }
      },
      onDragExited: (_) {
        if (_enteredDropZone) {
          _enteredDropZone = false;
          notifier.setDragging(false);
          DropZones.leave(this);
        }
      },
      onDragDone: (details) {
        if (_enteredDropZone) {
          _enteredDropZone = false;
          notifier.setDragging(false);
          DropZones.leave(this);
        }
        if (details.files.isEmpty) return;
        final mode = widget.setting.termTheme.fetch();
        final currentEditDark = ref.read(_paletteStudioProvider(_stateKey)).editDark;
        unawaited(
          _importDroppedItems(
            details.files,
            targetIsDark: _slotIsDark(
              mode,
              editDark: currentEditDark,
              contextIsDark: context.isDark,
            ),
          ),
        );
      },
      child: Stack(
        children: [
          content,
          if (studio.dragging)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: UIs.primaryColor.withValues(alpha: 0.08),
                    border: Border.all(color: UIs.primaryColor, width: 2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Center(
                    child: CardX(
                      margin: EdgeInsets.zero,
                      radius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.download_outlined,
                              size: 16,
                              color: UIs.primaryColor,
                            ),
                            UIs.width7,
                            Text(
                              l10n.termPaletteDragHere,
                              style: UIs.text13.copyWith(
                                color: UIs.primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, {required bool isDark}) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: TipText(
            l10n.termPalette,
            l10n.termPaletteTip,
            textStyle: UIs.text15Bold,
          ),
        ),
        UIs.width7,
        Tooltip(
          message: l10n.termPaletteDragHere,
          child: Btn.row(
            text: libL10n.import,
            icon: Icon(Icons.download_outlined, size: 15, color: scheme.primary),
            textStyle: UIs.text13.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w500,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            onTap: () => unawaited(_pickAndImportFile(targetIsDark: isDark)),
          ),
        ),
      ],
    );
  }

  Widget _buildLivePreview(
    BuildContext context, {
    required TerminalThemeMode mode,
    required bool isDark,
    required TerminalPalette active,
    required TerminalTheme half,
    required Color background,
  }) {
    final selColor = half.selection.a < 0.99
        ? half.selection
        : half.selection.withValues(alpha: 0.45);
    final cursorColor = half.cursor.a < 0.99
        ? half.cursor
        : half.cursor.withValues(alpha: 0.55);
    final ansi = terminalAnsi16(half);
    final mono = TerminalLook.styleOf(context).copyWith(fontSize: 11.5);
    final baseMono = TextStyle(
      fontFamily: mono.fontFamily,
      fontFamilyFallback: mono.fontFamilyFallback,
      fontSize: 11.5,
      height: 1.45,
      color: half.foreground,
    );

    return AnimatedContainer(
      duration: context.motion(Durations.short3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Hairline.color(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 7, 9, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    active.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: half.foreground,
                    ),
                  ),
                ),
                if (mode == TerminalThemeMode.followApp)
                  Theme(
                    data: TerminalLook.chromeThemeOf(
                      context,
                      brightness: isDark ? Brightness.dark : Brightness.light,
                    ),
                    child: SegmentedTabs<bool>(
                      trackColor: half.foreground.withValues(alpha: 0.12),
                      selected: isDark,
                      onSelected: (nextDark) => ref
                          .read(_paletteStudioProvider(_stateKey).notifier)
                          .setEditDark(nextDark),
                      segments: [
                        SegmentedTab(
                          value: true,
                          label: libL10n.dark,
                          icon: Icons.dark_mode_outlined,
                        ),
                        SegmentedTab(
                          value: false,
                          label: libL10n.bright,
                          icon: Icons.light_mode_outlined,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 0, 11, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  TextSpan(
                    style: baseMono,
                    children: [
                      TextSpan(
                        text: 'lk@pve',
                        style: TextStyle(color: half.green),
                      ),
                      const TextSpan(text: ':'),
                      TextSpan(
                        text: '~',
                        style: TextStyle(color: half.blue),
                      ),
                      const TextSpan(text: r'$ '),
                      TextSpan(
                        text: 'systemctl',
                        style: TextStyle(color: half.cyan),
                      ),
                      const TextSpan(text: ' status '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: selColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text('server_box', style: baseMono),
                        ),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  TextSpan(
                    style: baseMono,
                    children: [
                      TextSpan(
                        text: '●',
                        style: TextStyle(color: half.green),
                      ),
                      const TextSpan(text: ' active '),
                      TextSpan(
                        text: '21d 15h ',
                        style: TextStyle(color: half.yellow),
                      ),
                      TextSpan(
                        text: '0.5.0 ',
                        style: TextStyle(color: half.magenta),
                      ),
                      TextSpan(
                        text: '0 err ',
                        style: TextStyle(color: half.red),
                      ),
                      TextSpan(
                        text: '30 ',
                        style: TextStyle(color: half.black),
                      ),
                      TextSpan(
                        text: '90',
                        style: TextStyle(color: half.brightBlack),
                      ),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Container(
                          width: 6.5,
                          height: 12.5,
                          margin: const EdgeInsets.only(left: 3),
                          decoration: BoxDecoration(
                            color: cursorColor,
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 5,
            child: Row(
              children: [
                for (final color in ansi)
                  Expanded(child: ColoredBox(color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaletteGrid(
    BuildContext context, {
    required List<TerminalPalette> palettes,
    required TerminalPalette active,
    required bool isDark,
    required bool expanded,
  }) {
    return LayoutBuilder(
      builder: (context, cons) {
        final width = cons.maxWidth;
        final cols = width >= 620
            ? 4
            : width >= 420
            ? 3
            : 2;
        final spacing = cols == 2 ? 7.0 : 9.0;
        final cardWidth = ((width - spacing * (cols - 1)) / cols).clamp(
          110.0,
          double.infinity,
        );
        final collapseLimit = cols * 2;
        final shouldCollapse = !expanded && palettes.length > collapseLimit;
        final visible = _visiblePalettes(
          palettes,
          active: active,
          limit: shouldCollapse ? collapseLimit : null,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final palette in visible)
                  SizedBox(
                    width: cardWidth,
                    child: _PaletteCard(
                      palette: palette,
                      isDark: isDark,
                      selected: palette.id == active.id,
                      onSelect: () => TerminalPalettes.idPropOf(
                        widget.setting,
                        isDark: isDark,
                      ).put(palette.id),
                      actions: () => _cardActions(palette),
                    ),
                  ),
              ],
            ),
            if (palettes.length > collapseLimit)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Center(
                  child: Btn.text(
                    text: shouldCollapse
                        ? l10n.termPaletteShowAll(palettes.length)
                        : l10n.termPaletteCollapse,
                    onTap: () => ref
                        .read(_paletteStudioProvider(_stateKey).notifier)
                        .toggleExpanded(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  List<TerminalPalette> _visiblePalettes(
    List<TerminalPalette> palettes, {
    required TerminalPalette active,
    required int? limit,
  }) {
    if (limit == null || palettes.length <= limit) return palettes;
    final head = palettes.take(limit).toList();
    if (head.any((p) => p.id == active.id)) return head;
    head[limit - 1] = active;
    return head;
  }

  List<ContextMenuAction> _cardActions(TerminalPalette palette) => [
    ContextMenuAction(
      text: libL10n.export,
      icon: Icons.upload_outlined,
      onTap: () => unawaited(_exportPalette(palette)),
    ),
    ContextMenuAction(
      text: l10n.termPaletteApplyBoth,
      icon: Icons.sync,
      onTap: () {
        TerminalPalettes.selectBoth(widget.setting, palette.id);
        Toast.success('${palette.name} · ${l10n.termPaletteApplyBoth}');
      },
    ),
    if (!palette.builtin)
      ContextMenuAction(
        text: libL10n.delete,
        icon: Icons.delete_outline,
        destructive: true,
        onTap: () => unawaited(_deletePalette(palette)),
      ),
  ];

  Future<void> _pickAndImportFile({required bool targetIsDark}) async {
    if (_ioBusy) return;
    _ioBusy = true;
    try {
      final path = await Pfs.pickFilePath();
      if (path == null) return;
      await _importFileUnlocked(path, targetIsDark: targetIsDark);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    } finally {
      _ioBusy = false;
      _drainPendingDrops();
    }
  }

  Future<void> _importDroppedItems(
    List<DropItem> items, {
    required bool targetIsDark,
  }) async {
    if (_ioBusy) {
      _pendingDrops.add((items: items, targetIsDark: targetIsDark));
      return;
    }
    final paths = [
      for (final item in items)
        if (item.path.isNotEmpty) item.path,
    ];
    _ioBusy = true;
    try {
      for (final item in items) {
        if (!mounted) break;
        if (item.path.isEmpty) continue;
        final bookmark = item.extraAppleBookmark;
        var accessed = false;
        try {
          if (isMacOS && bookmark != null && bookmark.isNotEmpty) {
            accessed = await DesktopDrop.instance
                .startAccessingSecurityScopedResource(bookmark: bookmark);
          }
          await _importFileUnlocked(item.path, targetIsDark: targetIsDark);
        } finally {
          if (accessed && bookmark != null) {
            await DesktopDrop.instance.stopAccessingSecurityScopedResource(
              bookmark: bookmark,
            );
          }
        }
      }
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    } finally {
      _ioBusy = false;
      if (isAndroid && paths.isNotEmpty) {
        unawaited(discardIncomingAfter(paths, null));
      }
      _drainPendingDrops();
    }
  }

  Future<void> _importFileUnlocked(
    String path, {
    required bool targetIsDark,
  }) async {
    final file = File(path);
    final bytes = await _readBoundedBytes(
      file,
      TerminalPalettes.maxImportBytes,
    );
    final candidates = TerminalPaletteCodec.parseCandidatesBytes(
      bytes,
      fileName: path.getFileName(),
    );
    await _finishImportCandidates(candidates, targetIsDark: targetIsDark);
  }

  Future<void> _finishImportCandidates(
    List<TerminalPaletteParseResult> candidates, {
    required bool targetIsDark,
  }) async {
    final List<TerminalPaletteParseResult> chosen;
    if (candidates.length == 1) {
      chosen = candidates;
    } else {
      final remaining =
          TerminalPalettes.maxCustomPalettes -
          TerminalPalettes.customCountOf(widget.setting);
      if (remaining <= 0) {
        throw FormatException(
          l10n.termPaletteLimitReached(TerminalPalettes.maxCustomPalettes),
        );
      }
      if (!mounted) return;
      final selected = await _pickCandidatesSheet(
        candidates,
        maxSelect: remaining,
      );
      if (selected == null || selected.isEmpty) return;
      chosen = selected;
    }

    final installed = TerminalPalettes.installImportedBatch(
      widget.setting,
      chosen,
      targetIsDark: targetIsDark,
    );
    if (installed.isEmpty) return;

    final last = chosen.last;
    final appliedIsDark = last.filledOppositeHalf
        ? (last.filledHalfIsDark ?? targetIsDark)
        : targetIsDark;
    if (mounted &&
        widget.setting.termTheme.fetch() == TerminalThemeMode.followApp) {
      ref
          .read(_paletteStudioProvider(_stateKey).notifier)
          .setEditDark(appliedIsDark);
    }

    if (installed.length == 1) {
      if (last.filledOppositeHalf && appliedIsDark != targetIsDark) {
        final slotLabel = appliedIsDark
            ? l10n.termPaletteDark
            : l10n.termPaletteLight;
        Toast.success('${installed.first.name} · $slotLabel');
      } else {
        Toast.success(installed.first.name);
      }
    } else {
      final previewNames = installed.map((p) => p.name).take(2).join(', ');
      final suffix = installed.length > 2 ? '…' : '';
      Toast.success('${installed.length} · $previewNames$suffix');
    }
  }

  Future<List<TerminalPaletteParseResult>?> _pickCandidatesSheet(
    List<TerminalPaletteParseResult> candidates, {
    required int maxSelect,
  }) {
    final selectLimit = maxSelect.clamp(0, candidates.length);
    final selected = ValueNotifier<Set<int>>({
      for (var i = 0; i < selectLimit; i++) i,
    });

    void toggleIndex(int index) {
      final next = {...selected.value};
      if (!next.remove(index)) {
        if (next.length >= selectLimit) {
          Toast.show(
            l10n.termPaletteLimitReached(TerminalPalettes.maxCustomPalettes),
          );
          return;
        }
        next.add(index);
      }
      selected.value = next;
    }

    return context
        .showSheet<List<TerminalPaletteParseResult>>(
          title: l10n.termPalette,
          child: ValBuilder(
            listenable: selected,
            builder: (picked) {
              final allPicked = picked.length == selectLimit;
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.selected(picked.length),
                            style: UIs.text13Grey,
                          ),
                        ),
                        Btn.text(
                          text: allPicked ? libL10n.clear : libL10n.all,
                          onTap: () {
                            selected.value = allPicked
                                ? <int>{}
                                : {for (var i = 0; i < selectLimit; i++) i};
                          },
                        ),
                      ],
                    ),
                    UIs.height7,
                    for (var i = 0; i < candidates.length; i++)
                      _CandidateTile(
                        candidate: candidates[i],
                        selected: picked.contains(i),
                        onTap: () => toggleIndex(i),
                      ),
                  ],
                ),
              );
            },
          ),
          actions: [
            Btn.cancel(),
            ValBuilder(
              listenable: selected,
              builder: (picked) => Btn.text(
                text: picked.isEmpty
                    ? libL10n.import
                    : '${libL10n.import} (${picked.length})',
                onTap: picked.isEmpty
                    ? null
                    : () => context.popSheet([
                        for (var i = 0; i < candidates.length; i++)
                          if (picked.contains(i)) candidates[i],
                      ]),
              ),
            ),
          ],
        )
        .whenComplete(selected.dispose);
  }

  Future<void> _exportPalette(TerminalPalette palette) async {
    if (_ioBusy) return;
    _ioBusy = true;
    try {
      await exportTerminalPaletteFile(
        palette,
        share: (path) => Pfs.sharePaths(paths: [path], title: palette.name),
        cleanup: isMobile,
      );
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    } finally {
      _ioBusy = false;
      _drainPendingDrops();
    }
  }

  Future<void> _deletePalette(TerminalPalette palette) async {
    if (palette.builtin) return;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} ${palette.name}')),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true) return;
    try {
      TerminalPalettes.removeCustom(widget.setting, palette);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    }
  }
}

final class _PaletteCard extends StatelessWidget {
  const _PaletteCard({
    required this.palette,
    required this.isDark,
    required this.selected,
    required this.onSelect,
    required this.actions,
  });

  final TerminalPalette palette;
  final bool isDark;
  final bool selected;
  final VoidCallback onSelect;
  final List<ContextMenuAction> Function() actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final half = palette.half(isDark: isDark);
    final cardBg = TerminalLook.paletteBackgroundOf(
      context,
      palette,
      isDark: isDark,
    );
    final selColor = half.selection.a < 0.99
        ? half.selection
        : half.selection.withValues(alpha: 0.45);
    final accents = [
      half.red,
      half.green,
      half.yellow,
      half.blue,
      half.magenta,
      half.cyan,
    ];

    final card = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: selected ? scheme.primary : Hairline.color(context),
          width: selected ? 1.8 : Hairline.thickness,
        ),
      ),
      child: CardX(
        margin: EdgeInsets.zero,
        radius: BorderRadius.circular(9),
        color: scheme.surfaceContainerLow,
        child: InkWell(
          onTap: onSelect,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 48,
                color: cardBg,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text.rich(
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          TextSpan(
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.2,
                              color: half.foreground,
                            ),
                            children: [
                              TextSpan(
                                text: '~ ',
                                style: TextStyle(color: half.green),
                              ),
                              TextSpan(
                                text: 'ssh ',
                                style: TextStyle(color: half.blue),
                              ),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selColor,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  child: Text(
                                    'pve',
                                    style: TextStyle(
                                      fontSize: 10,
                                      height: 1.2,
                                      color: half.foreground,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          spacing: 3,
                          children: [
                            for (final c in accents)
                              Container(
                                width: 9,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: c,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (selected)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check,
                            size: 11,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Divider(
                height: Hairline.thickness,
                thickness: Hairline.thickness,
                color: Hairline.color(context),
              ),
              SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, right: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          palette.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected ? scheme.primary : scheme.onSurface,
                          ),
                        ),
                      ),
                      ContextMenuButton(
                        tooltip: palette.name,
                        actions: actions,
                        child: const Padding(
                          padding: EdgeInsets.all(5),
                          child: Icon(Icons.more_horiz, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return card.onSecondary(
      (at) => showContextMenu(context, actions(), at: at),
    );
  }
}

final class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  final TerminalPaletteParseResult candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = candidate.filledHalfIsDark ?? true;
    final half = candidate.palette.half(isDark: isDark);
    final accents = [
      half.red,
      half.green,
      half.yellow,
      half.blue,
      half.magenta,
      half.cyan,
    ];
    final tag = candidate.filledOppositeHalf
        ? (isDark ? libL10n.dark : libL10n.bright)
        : '${libL10n.dark} / ${libL10n.bright}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? scheme.primary : Hairline.color(context),
            width: selected ? 1.5 : Hairline.thickness,
          ),
        ),
        child: CardX(
          margin: EdgeInsets.zero,
          radius: BorderRadius.circular(9),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 36,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: half.background,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Hairline.color(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text.rich(
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          TextSpan(
                            style: TextStyle(
                              fontSize: 9,
                              height: 1.0,
                              color: half.foreground,
                            ),
                            children: [
                              TextSpan(
                                text: r'$ ',
                                style: TextStyle(color: half.green),
                              ),
                              TextSpan(
                                text: 'ls ',
                                style: TextStyle(color: half.blue),
                              ),
                              TextSpan(
                                text: '-la',
                                style: TextStyle(color: half.yellow),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          spacing: 2,
                          children: [
                            for (final c in accents)
                              Container(
                                width: 7,
                                height: 3.5,
                                decoration: BoxDecoration(
                                  color: c,
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          candidate.palette.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(tag, style: UIs.text11Grey),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  IgnorePointer(
                    child: Checkbox(
                      value: selected,
                      onChanged: (_) {},
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Uint8List> _readBoundedBytes(File file, int maxBytes) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in file.openRead(0, maxBytes + 1)) {
    builder.add(chunk);
    if (builder.length > maxBytes) {
      throw FormatException(l10n.termPaletteFileTooLarge);
    }
  }
  return builder.takeBytes();
}

/// Writes [palette] to a temporary directory, invokes [share] with the file
/// path, and deletes the temporary directory in `finally` when [cleanup] is
/// true (mobile, where the share sheet is finished by the time `sharePaths`
/// returns; on desktop the file manager reveals the file so it must outlive
/// the call) or when writing/sharing fails.
Future<void> exportTerminalPaletteFile(
  TerminalPalette palette, {
  required Future<void> Function(String path) share,
  required bool cleanup,
  Directory? tempRoot,
}) async {
  Directory? dir;
  var succeeded = false;
  try {
    dir = await (tempRoot ?? Directory.systemTemp).createTemp('sbx-palette-');
    final file = File(dir.path.joinPath('${palette.id}.json'));
    await file.writeAsString(TerminalPaletteCodec.toJsonString(palette));
    await share(file.path);
    succeeded = true;
  } finally {
    if ((cleanup || !succeeded) && dir != null) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
