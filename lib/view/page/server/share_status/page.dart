import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/res/chart_series.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/metric_model.dart';
import 'package:server_box/view/page/server/share_status/data.dart';
import 'package:server_box/view/page/server/share_status/poster.dart';

/// A server's status as a poster to share, or as text to paste.
final class ServerStatusSharePage extends ConsumerStatefulWidget {
  const ServerStatusSharePage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: ServerStatusSharePage.new,
    path: '/server/share_status',
  );

  @override
  ConsumerState<ServerStatusSharePage> createState() => _State();
}

enum _PreviewMode { poster, text }

/// The ranges a poster offers: what this app has watched, and three windows
/// an agent keeping history answers for.
const _ranges = [
  HistoryRange.live,
  HistoryRange.h1,
  HistoryRange.h24,
  HistoryRange.d7,
];

/// The options go beside the poster from this width: the poster, its margins
/// and [_sideWidth] side by side.
const _sideFrom = StatusPosterCard.width + 32 + _sideWidth;
const _sideWidth = 340.0;

/// How wide the saved image is, in pixels.
const _imageWidth = 2160.0;

final class _State extends ConsumerState<ServerStatusSharePage> {
  final _poster = GlobalKey();
  final _shown = PosterSection.values.toSet()
    ..removeAll(PosterSection.offByDefault);
  var _previewMode = _PreviewMode.poster;
  late StatusLayoutStyle _style;
  var _chartMode = DetailChartMode.matrix;
  var _posterTheme = ThemeMode.system;
  var _range = HistoryRange.live;
  final _windows = <HistoryRange, HistoryRangeAnswer>{};
  final _busy = <HistoryRange>{};
  var _hideName = false;
  var _hideSystem = false;
  var _hideHost = false;
  var _sharing = false;
  VoidCallback? _sheetRefresh;
  late StatusPoster _latestPoster;
  var _latestStored = false;

  static const _coreSections = {
    PosterSection.cpu,
    PosterSection.mem,
    PosterSection.net,
    PosterSection.disk,
  };

  String get _id => widget.args.spi.id;

  @override
  void initState() {
    super.initState();
    _style = ref.read(statusLayoutStyleProvider);
  }

  @override
  Widget build(BuildContext context) {
    final srv = ref.watch(serverProvider(_id));
    final stored = srv.capabilities.storedHistory;
    // A server that stops keeping history (its agent switched off) leaves
    // only what this app watched.
    if (!stored) _range = HistoryRange.live;
    final window = _range == HistoryRange.live
        ? MetricWindow.live(srv.status.history)
        : MetricWindow.of(_windows[_range]?.samples ?? const []);
    final (posterTheme, posterPalette) = _resolvePosterThemeAndPalette(context);
    final poster = StatusPoster.of(
      srv,
      window,
      live: _range == HistoryRange.live,
      palette: posterPalette,
    );
    _latestPoster = poster;
    _latestStored = stored;
    if (_sheetRefresh != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sheetRefresh?.call());
    }

    final preview = _buildPreviewStage(context, srv, poster, posterTheme);

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(l10n.shareStatus),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 11),
            child: SegmentedTabs<_PreviewMode>(
              segments: [
                SegmentedTab(value: _PreviewMode.poster, label: libL10n.image),
                SegmentedTab(
                  value: _PreviewMode.text,
                  label: l10n.sharePlainText,
                ),
              ],
              selected: _previewMode,
              onSelected: (v) => setState(() => _previewMode = v),
            ),
          ),
        ],
      ),
      // By the room the page has, which a window resized or split changes
      // while it is open.
      body: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= _sideFrom
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: preview),
                  SizedBox(
                    width: _sideWidth,
                    child: _side(poster, stored),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(child: preview),
                  _phoneDock(poster, stored),
                ],
              ),
      ),
    );
  }

  (ThemeData, SeriesPalette) _resolvePosterThemeAndPalette(
    BuildContext context,
  ) {
    final base = Theme.of(context);
    final desired = switch (_posterTheme) {
      ThemeMode.system => base.brightness,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
    };
    if (desired == base.brightness) {
      return (base, ChartPalette.series);
    }
    final seed = getIt.isRegistered<SettingStore>()
        ? Color(Stores.setting.colorSeed.fetch())
        : base.colorScheme.primary;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: desired,
    );
    final theme = ThemeData(
      useMaterial3: true,
      brightness: desired,
      colorScheme: scheme,
      fontFamily: base.textTheme.bodyMedium?.fontFamily,
    );
    return (theme, SeriesPalette.fan(seed, dark: desired == Brightness.dark));
  }

  Widget _buildPreviewStage(
    BuildContext context,
    ServerState srv,
    StatusPoster poster,
    ThemeData posterTheme,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final loading = _busy.contains(_range);
    final summaryText = poster.summary(
      shown: _shown,
      range: _range.label,
      hideName: _hideName,
      hideSystem: _hideSystem,
      hideHost: _hideHost,
    );

    final stageBody = _previewMode == _PreviewMode.text
        ? ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.42),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: SelectableText(
                summaryText,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  height: 1.6,
                  color: scheme.onSurface,
                ),
              ),
            ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Theme(
                data: posterTheme,
                child: RepaintBoundary(
                  key: _poster,
                  child: StatusPosterCard(
                    poster: poster,
                    shown: _shown,
                    range: _range.label,
                    hideName: _hideName,
                    hideSystem: _hideSystem,
                    hideHost: _hideHost,
                    dot: serverStateDot(srv),
                    style: _style,
                    chartMode: _chartMode,
                  ),
                ),
              ),
            ),
          );

    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _DotCanvasPainter(
              color: scheme.primary.withValues(alpha: 0.08),
            ),
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 13, 15, 22),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _stageMetaPills(scheme),
                const SizedBox(height: 11),
                stageBody,
              ],
            ),
          ),
        ),
        if (loading)
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(minHeight: 3),
          ),
      ],
    );
  }

  Widget _stageMetaPills(ColorScheme scheme) {
    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.42),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontFamily: 'monospace',
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    if (_previewMode == _PreviewMode.text) {
      return pill(l10n.sharePlainText);
    }
    final modeLabel = _chartMode == DetailChartMode.matrix
        ? '2×2'
        : l10n.trayChart;
    return Wrap(
      spacing: 7,
      runSpacing: 5,
      alignment: WrapAlignment.center,
      children: [
        pill('${_style.label} · $modeLabel'),
        pill('PNG · ${_imageWidth.toInt()}px'),
      ],
    );
  }

  /// Every option at once, beside the poster: a wide window has the height
  /// the bottom sheet on phones exists to save.
  Widget _side(StatusPoster poster, bool stored) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      shape: Border(
        left: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.48)),
      ),
      child: SafeArea(
        left: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(17, 13, 17, 15),
                children: _buildInspectorSections(
                  poster,
                  stored,
                  onChanged: () => setState(() {}),
                ),
              ),
            ),
            const Divider(height: 1),
            _actions(poster),
          ],
        ),
      ),
    );
  }

  Widget _phoneDock(StatusPoster poster, bool stored) {
    final scheme = Theme.of(context).colorScheme;
    final availableCount = [
      for (final s in PosterSection.values)
        if (poster.sections.containsKey(s)) s,
    ];
    final selectedCount = availableCount.where(_shown.contains).length;
    final privacyCount = [
      _hideName,
      _hideSystem,
      _hideHost,
    ].where((v) => v).length;

    Widget quickPill({
      required String label,
      required VoidCallback onTap,
      bool active = false,
      IconData? icon,
    }) => InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? scheme.primaryContainer
              : scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(999),
          border: active
              ? null
              : Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            if (icon != null)
              Icon(
                icon,
                size: 14,
                color: active
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: active
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    final ready = _range == HistoryRange.live || _windows.containsKey(_range);

    return Material(
      color: scheme.surfaceContainer,
      shape: Border(
        top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.48)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 11),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 9,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 7,
                  children: [
                    quickPill(
                      label: _style.label,
                      icon: _style.icon,
                      active: true,
                      onTap: () => setState(() {
                        _style = _style == StatusLayoutStyle.bento
                            ? StatusLayoutStyle.crisp
                            : StatusLayoutStyle.bento;
                      }),
                    ),
                    quickPill(
                      label: _chartMode == DetailChartMode.matrix
                          ? '2×2'
                          : l10n.trayChart,
                      icon: _chartMode == DetailChartMode.matrix
                          ? Icons.grid_view_rounded
                          : Icons.show_chart_rounded,
                      onTap: () => setState(() {
                        _chartMode = _chartMode == DetailChartMode.matrix
                            ? DetailChartMode.focus
                            : DetailChartMode.matrix;
                      }),
                    ),
                    if (stored)
                      quickPill(
                        label: _range.label,
                        icon: Icons.schedule,
                        active: _range != HistoryRange.live,
                        onTap: () {
                          final idx = _ranges.indexOf(_range);
                          _selectRange(_ranges[(idx + 1) % _ranges.length]);
                        },
                      ),
                    quickPill(
                      label: privacyCount > 0
                          ? '${l10n.privacy} ($privacyCount)'
                          : l10n.privacy,
                      icon: Icons.visibility_off_outlined,
                      active: privacyCount > 0,
                      onTap: _openCustomizeSheet,
                    ),
                    quickPill(
                      label: '${libL10n.content} ($selectedCount)',
                      icon: Icons.tune,
                      onTap: _openCustomizeSheet,
                    ),
                  ],
                ),
              ),
              Row(
                spacing: 9,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: ready ? () => _copy(poster) : null,
                    icon: const Icon(Icons.content_copy, size: 17),
                    label: Text(libL10n.copy),
                  ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: !ready || _sharing
                          ? null
                          : () => _share(poster),
                      icon: Icon(
                        isDesktop ? Icons.save_alt : Icons.share,
                        size: 17,
                      ),
                      label: Text(isDesktop ? libL10n.save : libL10n.share),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCustomizeSheet() {
    context
        .showSheet<void>(
          title: l10n.shareStatus,
          child: StatefulBuilder(
            builder: (ctx, setSheetState) {
              _sheetRefresh = () {
                if (ctx.mounted) setSheetState(() {});
              };
              void refresh() {
                if (mounted) setState(() {});
                if (ctx.mounted) setSheetState(() {});
              }

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buildInspectorSections(
                    _latestPoster,
                    _latestStored,
                    onChanged: refresh,
                  ),
                ),
              );
            },
          ),
          actions: [Btn.ok()],
        )
        .whenComplete(() => _sheetRefresh = null);
  }

  List<Widget> _buildInspectorSections(
    StatusPoster poster,
    bool stored, {
    required VoidCallback onChanged,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final available = [
      for (final s in PosterSection.values)
        if (poster.sections.containsKey(s)) s,
    ];
    final allSelected =
        available.isNotEmpty && available.every(_shown.contains);

    Widget head(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );

    return [
      head(libL10n.appearanceSettings),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 7,
        children: [
          SegmentedTabs<StatusLayoutStyle>(
            expand: true,
            trackColor: scheme.surfaceContainerHighest,
            segments: [
              SegmentedTab(
                value: StatusLayoutStyle.bento,
                label: StatusLayoutStyle.bento.label,
              ),
              SegmentedTab(
                value: StatusLayoutStyle.crisp,
                label: StatusLayoutStyle.crisp.label,
              ),
            ],
            selected: _style,
            onSelected: (v) {
              _style = v;
              onChanged();
            },
          ),
          SegmentedTabs<DetailChartMode>(
            expand: true,
            trackColor: scheme.surfaceContainerHighest,
            segments: [
              const SegmentedTab(value: DetailChartMode.matrix, label: '2×2'),
              SegmentedTab(
                value: DetailChartMode.focus,
                label: l10n.trayChart,
              ),
            ],
            selected: _chartMode,
            onSelected: (v) {
              _chartMode = v;
              onChanged();
            },
          ),
          SegmentedTabs<ThemeMode>(
            expand: true,
            trackColor: scheme.surfaceContainerHighest,
            segments: [
              SegmentedTab(value: ThemeMode.system, label: libL10n.auto),
              SegmentedTab(value: ThemeMode.dark, label: libL10n.dark),
              SegmentedTab(value: ThemeMode.light, label: libL10n.bright),
            ],
            selected: _posterTheme,
            onSelected: (v) {
              _posterTheme = v;
              onChanged();
            },
          ),
        ],
      ),
      if (stored) ...[
        const SizedBox(height: 17),
        head(libL10n.time),
        _rangeTab(onChanged: onChanged),
      ],
      const SizedBox(height: 17),
      head(
        '${libL10n.content} (${available.where(_shown.contains).length}/${available.length})',
        trailing: available.toSet().difference(_coreSections).isNotEmpty
            ? TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  if (allSelected) {
                    _shown
                      ..clear()
                      ..addAll(_coreSections);
                  } else {
                    _shown.addAll(available);
                  }
                  onChanged();
                },
                child: Text(
                  allSelected ? libL10n.reset : libL10n.all,
                  style: const TextStyle(fontSize: 12),
                ),
              )
            : null,
      ),
      _contentTab(poster, onChanged: onChanged),
      const SizedBox(height: 17),
      head(l10n.privacy),
      _privacyTab(onChanged: onChanged),
    ];
  }

  Widget _actions(StatusPoster poster) {
    // Not over a window still loading, or one that failed: the badge would
    // name a range the figures are not of.
    final ready = _range == HistoryRange.live || _windows.containsKey(_range);
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
      child: Row(
        spacing: 9,
        children: [
          FilledButton.tonalIcon(
            onPressed: ready ? () => _copy(poster) : null,
            icon: const Icon(Icons.content_copy, size: 17),
            label: Text(libL10n.copy),
          ),
          Expanded(
            child: FilledButton.icon(
              onPressed: !ready || _sharing ? null : () => _share(poster),
              icon: Icon(isDesktop ? Icons.save_alt : Icons.share, size: 17),
              label: Text(isDesktop ? libL10n.save : libL10n.share),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contentTab(StatusPoster poster, {required VoidCallback onChanged}) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final s in PosterSection.values)
          if (poster.sections.containsKey(s))
            FilterChip(
              avatar: Icon(s.icon, size: 16),
              label: Text(s.label),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              selected: _shown.contains(s),
              onSelected: (on) {
                on ? _shown.add(s) : _shown.remove(s);
                onChanged();
              },
            ),
      ],
    );
  }

  Widget _rangeTab({required VoidCallback onChanged}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        SegmentedTabs<HistoryRange>(
          expand: true,
          trackColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          segments: [
            for (final r in _ranges) SegmentedTab(value: r, label: r.label),
          ],
          selected: _range,
          onSelected: (r) {
            _selectRange(r);
            onChanged();
          },
        ),
        if (_busy.contains(_range)) const LinearProgressIndicator(),
      ],
    );
  }

  Widget _privacyTab({required VoidCallback onChanged}) {
    return Column(
      children: [
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.visibility_off, size: 20),
          title: Text(l10n.hideServerName),
          value: _hideName,
          onChanged: (v) {
            _hideName = v;
            onChanged();
          },
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.badge, size: 20),
          title: Text(l10n.hideSystemVersion),
          value: _hideSystem,
          onChanged: (v) {
            _hideSystem = v;
            onChanged();
          },
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.dns_outlined, size: 20),
          title: Text(l10n.hideHostAndIp),
          value: _hideHost,
          onChanged: (v) {
            _hideHost = v;
            onChanged();
          },
        ),
      ],
    );
  }

  /// Asks the agent for the window once; it is kept until the page is left.
  Future<void> _selectRange(HistoryRange range) async {
    setState(() => _range = range);
    _sheetRefresh?.call();
    final minutes = range.minutes;
    if (minutes == null ||
        _windows.containsKey(range) ||
        _busy.contains(range)) {
      return;
    }
    setState(() => _busy.add(range));
    _sheetRefresh?.call();
    try {
      final to = DateTime.now();
      final samples = await ref
          .read(serverProvider(_id).notifier)
          .fetchHistoryRange(
            minutes: minutes,
            maxPoints: kHistoryRangePoints,
            from: to.subtract(Duration(minutes: minutes)),
            to: to,
          );
      if (!mounted) return;
      if (samples.isEmpty) {
        // No history to draw: kept uncached, so the buttons stay off and
        // asking again asks the agent again.
        Toast.error(l10n.noData);
        // A newer selection is the user's: only this one goes back.
        if (_range == range) setState(() => _range = HistoryRange.live);
        return;
      }
      setState(() => _windows[range] = (samples: samples, at: to));
    } catch (e, s) {
      Loggers.app.warning('Share status history ${range.label}', e, s);
      if (!mounted) return;
      Toast.error('$e');
      if (_range == range) setState(() => _range = HistoryRange.live);
    } finally {
      if (mounted) {
        setState(() => _busy.remove(range));
        _sheetRefresh?.call();
      }
    }
  }

  void _copy(StatusPoster poster) {
    final text = poster.summary(
      shown: _shown,
      range: _range.label,
      hideName: _hideName,
      hideSystem: _hideSystem,
      hideHost: _hideHost,
    );
    Pfs.copy(text);
    Toast.success(libL10n.success);
  }

  Future<void> _share(StatusPoster poster) async {
    final prevMode = _previewMode;
    setState(() => _sharing = true);
    try {
      if (_previewMode != _PreviewMode.poster) {
        setState(() => _previewMode = _PreviewMode.poster);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
      final png = await _png();
      if (png == null || !mounted) return;
      final name =
          'serverbox-${_hideName ? 'status' : _fileSafe(poster.name)}-'
          '${DateTime.now().millisecondsSinceEpoch ~/ 1000}.png';
      if (isDesktop) {
        // A folder, then the file written here, as the rescue page's export
        // does: macOS's save panel needs a sandbox entitlement this app,
        // unsandboxed, does not declare.
        final uri = await FilePicker.pickDirectory(dialogTitle: libL10n.save);
        if (uri == null || !uri.isScheme('file')) return;
        final path = p.join(uri.toFilePath(), name);
        await File(path).writeAsBytes(png);
        Toast.success(libL10n.saved);
        await Pfs.revealPath(path);
        return;
      }
      // One directory, emptied each time: the share sheet reads the file
      // after this returns, so it cannot be removed here.
      final dir = Directory('${Directory.systemTemp.path}/serverbox-poster');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(png);
      await Pfs.sharePaths(paths: [file.path]);
    } catch (e, s) {
      Loggers.app.warning('Share status', e, s);
      if (mounted) context.showErrSheet(e, s);
    } finally {
      if (mounted) {
        setState(() {
          _sharing = false;
          if (prevMode != _PreviewMode.poster) _previewMode = prevMode;
        });
      }
    }
  }

  /// The poster at [_imageWidth] pixels across, whatever it is scaled to here.
  Future<Uint8List?> _png() async {
    final boundary =
        _poster.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(
      pixelRatio: _imageWidth / StatusPosterCard.width,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}

final class _DotCanvasPainter extends CustomPainter {
  const _DotCanvasPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 16.0;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotCanvasPainter oldDelegate) =>
      oldDelegate.color != color;
}

String _fileSafe(String name) {
  final safe = name.replaceAll(RegExp(r'[^\w.-]+'), '_');
  return safe.isEmpty ? 'status' : safe;
}
