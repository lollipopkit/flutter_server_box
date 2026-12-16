import 'dart:async';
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

final class _ShareStatusState {
  const _ShareStatusState({
    required this.shown,
    required this.style,
    this.previewMode = _PreviewMode.poster,
    this.chartMode = DetailChartMode.matrix,
    this.posterTheme = ThemeMode.system,
    this.range = HistoryRange.live,
    this.windows = const {},
    this.busy = const {},
    this.hideName = false,
    this.hideSystem = false,
    this.hideHost = false,
    this.sharing = false,
  });

  final Set<PosterSection> shown;
  final _PreviewMode previewMode;
  final StatusLayoutStyle style;
  final DetailChartMode chartMode;
  final ThemeMode posterTheme;
  final HistoryRange range;
  final Map<HistoryRange, HistoryRangeAnswer> windows;
  final Set<HistoryRange> busy;
  final bool hideName;
  final bool hideSystem;
  final bool hideHost;
  final bool sharing;

  _ShareStatusState copyWith({
    Set<PosterSection>? shown,
    _PreviewMode? previewMode,
    StatusLayoutStyle? style,
    DetailChartMode? chartMode,
    ThemeMode? posterTheme,
    HistoryRange? range,
    Map<HistoryRange, HistoryRangeAnswer>? windows,
    Set<HistoryRange>? busy,
    bool? hideName,
    bool? hideSystem,
    bool? hideHost,
    bool? sharing,
  }) => _ShareStatusState(
    shown: shown ?? this.shown,
    previewMode: previewMode ?? this.previewMode,
    style: style ?? this.style,
    chartMode: chartMode ?? this.chartMode,
    posterTheme: posterTheme ?? this.posterTheme,
    range: range ?? this.range,
    windows: windows ?? this.windows,
    busy: busy ?? this.busy,
    hideName: hideName ?? this.hideName,
    hideSystem: hideSystem ?? this.hideSystem,
    hideHost: hideHost ?? this.hideHost,
    sharing: sharing ?? this.sharing,
  );
}

final _shareStatusProvider = NotifierProvider.autoDispose
    .family<_ShareStatusNotifier, _ShareStatusState, (Object, String)>(
      _ShareStatusNotifier.new,
    );

final class _ShareStatusNotifier extends Notifier<_ShareStatusState> {
  _ShareStatusNotifier(this.key);

  final (Object, String) key;

  String get _serverId => key.$2;

  static const _coreSections = {
    PosterSection.cpu,
    PosterSection.mem,
    PosterSection.net,
    PosterSection.disk,
  };

  @override
  _ShareStatusState build() {
    final defaultShown = PosterSection.values.toSet()
      ..removeAll(PosterSection.offByDefault);
    return _ShareStatusState(
      shown: defaultShown,
      style: ref.read(statusLayoutStyleProvider),
    );
  }

  void setPreviewMode(_PreviewMode v) => state = state.copyWith(previewMode: v);

  void setStyle(StatusLayoutStyle v) => state = state.copyWith(style: v);

  void toggleStyle() => state = state.copyWith(
    style: state.style == StatusLayoutStyle.bento
        ? StatusLayoutStyle.crisp
        : StatusLayoutStyle.bento,
  );

  void setChartMode(DetailChartMode v) => state = state.copyWith(chartMode: v);

  void toggleChartMode() => state = state.copyWith(
    chartMode: state.chartMode == DetailChartMode.matrix
        ? DetailChartMode.focus
        : DetailChartMode.matrix,
  );

  void setPosterTheme(ThemeMode v) => state = state.copyWith(posterTheme: v);

  void setHideName(bool v) => state = state.copyWith(hideName: v);

  void setHideSystem(bool v) => state = state.copyWith(hideSystem: v);

  void setHideHost(bool v) => state = state.copyWith(hideHost: v);

  void toggleSection(PosterSection s, bool on) {
    final next = {...state.shown};
    if (on) {
      next.add(s);
    } else {
      next.remove(s);
    }
    state = state.copyWith(shown: next);
  }

  void toggleAllSections(List<PosterSection> available, bool allSelected) {
    final next = allSelected
        ? {..._coreSections}
        : {...state.shown, ...available};
    state = state.copyWith(shown: next);
  }

  void beginSharing() => state = state.copyWith(
    sharing: true,
    previewMode: _PreviewMode.poster,
  );

  void endSharing(_PreviewMode restoreMode) => state = state.copyWith(
    sharing: false,
    previewMode: restoreMode,
  );

  /// Asks the agent for the window once; it is kept until the page is left.
  Future<void> selectRange(HistoryRange range) async {
    state = state.copyWith(range: range);
    final minutes = range.minutes;
    if (minutes == null ||
        state.windows.containsKey(range) ||
        state.busy.contains(range)) {
      return;
    }
    state = state.copyWith(busy: {...state.busy, range});
    try {
      final to = DateTime.now();
      final samples = await ref
          .read(serverProvider(_serverId).notifier)
          .fetchHistoryRange(
            minutes: minutes,
            maxPoints: kHistoryRangePoints,
            from: to.subtract(Duration(minutes: minutes)),
            to: to,
          );
      if (!ref.mounted) return;
      if (samples.isEmpty) {
        // No history to draw: kept uncached, so the buttons stay off and
        // asking again asks the agent again.
        Toast.error(l10n.noData);
        // A newer selection is the user's: only this one goes back.
        if (state.range == range) {
          state = state.copyWith(range: HistoryRange.live);
        }
        return;
      }
      state = state.copyWith(
        windows: {...state.windows, range: (samples: samples, at: to)},
      );
    } catch (e, s) {
      Loggers.app.warning('Share status history ${range.label}', e, s);
      if (!ref.mounted) return;
      Toast.error('$e');
      if (state.range == range) {
        state = state.copyWith(range: HistoryRange.live);
      }
    } finally {
      if (ref.mounted) {
        final nextBusy = {...state.busy}..remove(range);
        state = state.copyWith(busy: nextBusy);
      }
    }
  }
}

final class _State extends ConsumerState<ServerStatusSharePage> {
  final _stateKey = Object();
  final _poster = GlobalKey();

  String get _id => widget.args.spi.id;
  (Object, String) get _providerKey => (_stateKey, _id);
  _ShareStatusNotifier get _notifier =>
      ref.read(_shareStatusProvider(_providerKey).notifier);

  @override
  Widget build(BuildContext context) {
    final srv = ref.watch(serverProvider(_id));
    final s = ref.watch(_shareStatusProvider(_providerKey));
    final stored = srv.capabilities.storedHistory;
    // A server that stops keeping history (its agent switched off) leaves
    // only what this app watched.
    final activeRange = stored ? s.range : HistoryRange.live;
    final window = activeRange == HistoryRange.live
        ? MetricWindow.live(srv.status.history)
        : MetricWindow.of(s.windows[activeRange]?.samples ?? const []);
    final (posterTheme, posterPalette) =
        _resolvePosterThemeAndPalette(context, s.posterTheme);
    final poster = StatusPoster.of(
      srv,
      window,
      live: activeRange == HistoryRange.live,
      palette: posterPalette,
    );

    final preview = _buildPreviewStage(
      context,
      srv,
      s,
      activeRange,
      poster,
      posterTheme,
    );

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
              selected: s.previewMode,
              onSelected: _notifier.setPreviewMode,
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
                    child: _side(context, s, activeRange, poster, stored),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(child: preview),
                  _phoneDock(s, activeRange, poster, stored),
                ],
              ),
      ),
    );
  }

  (ThemeData, SeriesPalette) _resolvePosterThemeAndPalette(
    BuildContext context,
    ThemeMode posterTheme,
  ) {
    final base = Theme.of(context);
    final desired = switch (posterTheme) {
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
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
    ThemeData posterTheme,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final loading = s.busy.contains(activeRange);
    final summaryText = poster.summary(
      shown: s.shown,
      range: activeRange.label,
      hideName: s.hideName,
      hideSystem: s.hideSystem,
      hideHost: s.hideHost,
    );

    final stageBody = s.previewMode == _PreviewMode.text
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
                    shown: s.shown,
                    range: activeRange.label,
                    hideName: s.hideName,
                    hideSystem: s.hideSystem,
                    hideHost: s.hideHost,
                    dot: serverStateDot(srv),
                    style: s.style,
                    chartMode: s.chartMode,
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
                _stageMetaPills(scheme, s),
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

  Widget _stageMetaPills(ColorScheme scheme, _ShareStatusState s) {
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

    if (s.previewMode == _PreviewMode.text) {
      return pill(l10n.sharePlainText);
    }
    final modeLabel = s.chartMode == DetailChartMode.matrix
        ? '2×2'
        : l10n.trayChart;
    return Wrap(
      spacing: 7,
      runSpacing: 5,
      alignment: WrapAlignment.center,
      children: [
        pill('${s.style.label} · $modeLabel'),
        pill('PNG · ${_imageWidth.toInt()}px'),
      ],
    );
  }

  /// Every option at once, beside the poster: a wide window has the height
  /// the bottom sheet on phones exists to save.
  Widget _side(
    BuildContext context,
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
    bool stored,
  ) {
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
                  context,
                  s,
                  activeRange,
                  poster,
                  stored,
                ),
              ),
            ),
            const Divider(height: 1),
            _actions(s, activeRange, poster),
          ],
        ),
      ),
    );
  }

  Widget _phoneDock(
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
    bool stored,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final availableCount = [
      for (final sec in PosterSection.values)
        if (poster.sections.containsKey(sec)) sec,
    ];
    final selectedCount = availableCount.where(s.shown.contains).length;
    final privacyCount = [
      s.hideName,
      s.hideSystem,
      s.hideHost,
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

    final ready =
        activeRange == HistoryRange.live || s.windows.containsKey(activeRange);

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
                      label: s.style.label,
                      icon: s.style.icon,
                      active: true,
                      onTap: _notifier.toggleStyle,
                    ),
                    quickPill(
                      label: s.chartMode == DetailChartMode.matrix
                          ? '2×2'
                          : l10n.trayChart,
                      icon: s.chartMode == DetailChartMode.matrix
                          ? Icons.grid_view_rounded
                          : Icons.show_chart_rounded,
                      onTap: _notifier.toggleChartMode,
                    ),
                    if (stored)
                      quickPill(
                        label: activeRange.label,
                        icon: Icons.schedule,
                        active: activeRange != HistoryRange.live,
                        onTap: () {
                          final idx = _ranges.indexOf(activeRange);
                          unawaited(
                            _notifier.selectRange(
                              _ranges[(idx + 1) % _ranges.length],
                            ),
                          );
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
                    onPressed: ready ? () => _copy(s, activeRange, poster) : null,
                    icon: const Icon(Icons.content_copy, size: 17),
                    label: Text(libL10n.copy),
                  ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: !ready || s.sharing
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
    context.showSheet<void>(
      title: l10n.shareStatus,
      child: Consumer(
        builder: (ctx, sheetRef, _) {
          final srv = sheetRef.watch(serverProvider(_id));
          final s = sheetRef.watch(_shareStatusProvider(_providerKey));
          final stored = srv.capabilities.storedHistory;
          final activeRange = stored ? s.range : HistoryRange.live;
          final window = activeRange == HistoryRange.live
              ? MetricWindow.live(srv.status.history)
              : MetricWindow.of(s.windows[activeRange]?.samples ?? const []);
          final (_, palette) =
              _resolvePosterThemeAndPalette(ctx, s.posterTheme);
          final poster = StatusPoster.of(
            srv,
            window,
            live: activeRange == HistoryRange.live,
            palette: palette,
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _buildInspectorSections(
                ctx,
                s,
                activeRange,
                poster,
                stored,
              ),
            ),
          );
        },
      ),
      actions: [Btn.ok()],
    );
  }

  List<Widget> _buildInspectorSections(
    BuildContext context,
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
    bool stored,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final available = [
      for (final sec in PosterSection.values)
        if (poster.sections.containsKey(sec)) sec,
    ];
    final allSelected =
        available.isNotEmpty && available.every(s.shown.contains);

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
            selected: s.style,
            onSelected: _notifier.setStyle,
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
            selected: s.chartMode,
            onSelected: _notifier.setChartMode,
          ),
          SegmentedTabs<ThemeMode>(
            expand: true,
            trackColor: scheme.surfaceContainerHighest,
            segments: [
              SegmentedTab(value: ThemeMode.system, label: libL10n.auto),
              SegmentedTab(value: ThemeMode.dark, label: libL10n.dark),
              SegmentedTab(value: ThemeMode.light, label: libL10n.bright),
            ],
            selected: s.posterTheme,
            onSelected: _notifier.setPosterTheme,
          ),
        ],
      ),
      if (stored) ...[
        const SizedBox(height: 17),
        head(libL10n.time),
        _rangeTab(context, s, activeRange),
      ],
      const SizedBox(height: 17),
      head(
        '${libL10n.content} (${available.where(s.shown.contains).length}/${available.length})',
        trailing:
            available.toSet().difference(_ShareStatusNotifier._coreSections).isNotEmpty
            ? TextButtonTheme(
                data: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                child: Btn.text(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  onTap: () =>
                      _notifier.toggleAllSections(available, allSelected),
                  text: allSelected ? libL10n.reset : libL10n.all,
                  textStyle: const TextStyle(fontSize: 12),
                ),
              )
            : null,
      ),
      _contentTab(s, poster),
      const SizedBox(height: 17),
      head(l10n.privacy),
      _privacyTab(s),
    ];
  }

  Widget _actions(
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
  ) {
    // Not over a window still loading, or one that failed: the badge would
    // name a range the figures are not of.
    final ready =
        activeRange == HistoryRange.live || s.windows.containsKey(activeRange);
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
      child: Row(
        spacing: 9,
        children: [
          FilledButton.tonalIcon(
            onPressed: ready ? () => _copy(s, activeRange, poster) : null,
            icon: const Icon(Icons.content_copy, size: 17),
            label: Text(libL10n.copy),
          ),
          Expanded(
            child: FilledButton.icon(
              onPressed: !ready || s.sharing ? null : () => _share(poster),
              icon: Icon(isDesktop ? Icons.save_alt : Icons.share, size: 17),
              label: Text(isDesktop ? libL10n.save : libL10n.share),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contentTab(_ShareStatusState s, StatusPoster poster) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final sec in PosterSection.values)
          if (poster.sections.containsKey(sec))
            FilterChip(
              avatar: Icon(sec.icon, size: 16),
              label: Text(sec.label),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              selected: s.shown.contains(sec),
              onSelected: (on) => _notifier.toggleSection(sec, on),
            ),
      ],
    );
  }

  Widget _rangeTab(
    BuildContext context,
    _ShareStatusState s,
    HistoryRange activeRange,
  ) {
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
          selected: activeRange,
          onSelected: (r) => unawaited(_notifier.selectRange(r)),
        ),
        if (s.busy.contains(activeRange)) const LinearProgressIndicator(),
      ],
    );
  }

  Widget _privacyTab(_ShareStatusState s) {
    return Column(
      children: [
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.visibility_off, size: 20),
          title: Text(l10n.hideServerName),
          trailing: SwitchX(
            value: s.hideName,
            onChanged: _notifier.setHideName,
          ),
          onTap: () => _notifier.setHideName(!s.hideName),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.badge, size: 20),
          title: Text(l10n.hideSystemVersion),
          trailing: SwitchX(
            value: s.hideSystem,
            onChanged: _notifier.setHideSystem,
          ),
          onTap: () => _notifier.setHideSystem(!s.hideSystem),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.dns_outlined, size: 20),
          title: Text(l10n.hideHostAndIp),
          trailing: SwitchX(
            value: s.hideHost,
            onChanged: _notifier.setHideHost,
          ),
          onTap: () => _notifier.setHideHost(!s.hideHost),
        ),
      ],
    );
  }

  void _copy(
    _ShareStatusState s,
    HistoryRange activeRange,
    StatusPoster poster,
  ) {
    final text = poster.summary(
      shown: s.shown,
      range: activeRange.label,
      hideName: s.hideName,
      hideSystem: s.hideSystem,
      hideHost: s.hideHost,
    );
    Pfs.copy(text);
    Toast.success(libL10n.success);
  }

  Future<void> _share(StatusPoster poster) async {
    final current = ref.read(_shareStatusProvider(_providerKey));
    final prevMode = current.previewMode;
    _notifier.beginSharing();
    try {
      if (prevMode != _PreviewMode.poster) {
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) return;
      }
      final png = await _png();
      if (png == null || !mounted) return;
      final hideName = ref.read(_shareStatusProvider(_providerKey)).hideName;
      final name =
          'serverbox-${hideName ? 'status' : _fileSafe(poster.name)}-'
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
      if (mounted) _notifier.endSharing(prevMode);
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
