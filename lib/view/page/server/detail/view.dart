import 'dart:async';
import 'dart:math' as math;

import 'package:extended_image/extended_image.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/app/server_detail_card.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart'
    show Spi;
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/bmc/bmc.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/metric.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/provider/server/web_apps.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/panel.dart';
import 'package:server_box/view/page/plugin/run.dart';
import 'package:server_box/view/page/server/card/chart_hero.dart';
import 'package:server_box/view/page/server/card/name_hero.dart';
import 'package:server_box/view/page/server/card/notices.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/detail/bar_actions.dart';
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/focus_parts.dart';
import 'package:server_box/view/page/server/detail/info_card.dart';
import 'package:server_box/view/page/server/detail/metric_devices.dart';
import 'package:server_box/view/page/server/detail/metric_model.dart';
import 'package:server_box/view/page/server/detail/readout.dart';
import 'package:server_box/view/page/server/detail/window_gaps.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/state_ui.dart';
import 'package:server_box/view/page/server/text_scale.dart';
import 'package:server_box/view/page/server/trust_cert.dart';
import 'package:server_box/view/page/server/widget/server_func_btns.dart';
import 'package:server_box/view/page/web_apps/status.dart';
import 'package:server_box/view/widget/built_from.dart';
import 'package:server_box/view/widget/connection_trace_sheet.dart';
import 'package:server_box/view/widget/grant_permission_sheet.dart';
import 'package:server_box/view/widget/plugin_server_card.dart';
import 'package:server_box/view/widget/status/element_flight.dart';
import 'package:server_box/view/widget/status/sizes.dart';

part 'bmc.dart';
part 'extra_cards.dart';
part 'notices.dart';
part 'range.dart';
part 'readings.dart';
part 'web_apps.dart';

class ServerDetailPage extends ConsumerStatefulWidget {
  final SpiRequiredArgs args;

  /// Whether this is a page of its own or the inside of one.
  ///
  /// The server tab grows a card into this rather than pushing it, so there is
  /// already a bar over it carrying the way back and the switcher between
  /// machines — and a second one under it would be the page saying its own
  /// name twice.
  final bool bare;

  /// How far the card that is becoming this page has got, or null when this
  /// page was not arrived at that way.
  ///
  /// What it drives is everything the card has no counterpart for — the facts
  /// beside the readings, the tables under them. Those used to be built the
  /// moment the movement ended, so a card grew into a page and then the page
  /// filled in, which is two arrivals for one tap. On this they come in while
  /// the chart is still growing.
  final Animation<double>? entrance;

  /// Whether what the card draws is this page's to draw.
  ///
  /// False while the card is still the one drawing it: the two are the same
  /// widgets in the same boxes, so both on screen at once is the same thing
  /// drawn twice. The block is still laid out — what is beside and below it is
  /// placed against it — but nothing of it is painted.
  ///
  /// Which blocks that is depends on the machine — the readings, or the notice
  /// a card that failed carries instead — and is asked per block, of the card's
  /// own definitions; see `_handed`.
  final bool readingsShowing;

  /// Shared-element flight anchor for the focus chart when hosted in place by
  /// the wide Status split pane.
  final FlightAnchorBinding? chartAnchor;

  /// Whether the focus chart is hidden while its shared element flies in the
  /// overlay.
  final bool hideChart;

  /// Whether the bar over a [bare] page carries the `Focus | 2×2` and range
  /// controls, which this page then leaves out. The bar decides, so the two
  /// never both leave them out.
  final bool barHostsControls;

  /// Whether the host of a [bare] page pins a top function strip over the
  /// scroll view, so this page reserves room for it.
  final bool hostTopFuncStrip;

  const ServerDetailPage({
    super.key,
    required this.args,
    this.bare = false,
    this.barHostsControls = false,
    this.hostTopFuncStrip = false,
    this.entrance,
    this.readingsShowing = true,
    this.chartAnchor,
    this.hideChart = false,
  });

  @override
  ConsumerState<ServerDetailPage> createState() => _ServerDetailPageState();

  static const route = AppRouteArg(
    page: ServerDetailPage.new,
    path: '/servers/detail',
  );
}

/// What the grid keeps clear below its last card, so the bar is never over
/// something that cannot be scrolled out from under it.
///
/// Kept even when this page is not the one drawing the bar:
/// [ServerDetailPage.hostTopFuncStrip] means the tab floats it above, over the
/// same content.
const _kFuncBarInset = kFuncBarInset;

/// The entries the function row draws for [srv], and whether any can be used.
///
/// One answer for the page and for the tab that hosts it: a machine with
/// nothing to show yet keeps the row, greyed, so the positions stay put while
/// it connects — see `_buildNothingYet`.
({List<ServerFuncEntry> entries, bool any}) serverDetailFuncBtns(
  ServerState srv,
) => serverDetailFuncBtnsOf(
  srv.spi,
  srv.agentAccess,
  hasContent: serverDetailHasContent(srv),
);

/// [serverDetailFuncBtns] from the three things it reads, for a caller that
/// selects them rather than watching the whole state.
({List<ServerFuncEntry> entries, bool any}) serverDetailFuncBtnsOf(
  Spi spi,
  MonitorAccess? access, {
  required bool hasContent,
}) {
  final entries = serverFuncBtnsFor(spi, access);
  if (!hasContent) {
    return (
      entries: [for (final e in entries) (btn: e.btn, available: false, reason: null)],
      any: false,
    );
  }
  return (entries: entries, any: entries.any((e) => e.available));
}

const _detailUnset = Object();

final class _DetailViewState {
  const _DetailViewState({
    required this.range,
    this.custom,
    this.customAnswer,
    this.customBusy = false,
    this.revision = 0,
  });

  final HistoryRange range;
  final ({DateTime from, DateTime to})? custom;
  final HistoryRangeAnswer? customAnswer;
  final bool customBusy;
  final int revision;

  _DetailViewState copyWith({
    HistoryRange? range,
    Object? custom = _detailUnset,
    Object? customAnswer = _detailUnset,
    bool? customBusy,
    int? revision,
  }) => _DetailViewState(
    range: range ?? this.range,
    custom: identical(custom, _detailUnset)
        ? this.custom
        : custom as ({DateTime from, DateTime to})?,
    customAnswer: identical(customAnswer, _detailUnset)
        ? this.customAnswer
        : customAnswer as HistoryRangeAnswer?,
    customBusy: customBusy ?? this.customBusy,
    revision: revision ?? this.revision,
  );
}

final _detailViewProvider = NotifierProvider.autoDispose
    .family<_DetailViewNotifier, _DetailViewState, (Object, String)>(
      _DetailViewNotifier.new,
    );

final class _DetailViewNotifier extends Notifier<_DetailViewState> {
  _DetailViewNotifier(this.key);

  final (Object, String) key;

  final rangeWindows = <HistoryRange, HistoryRangeAnswer>{};
  final rangeBusy = <HistoryRange>{};
  final devicePick = <ServerMetricKind, Set<String>>{};
  final cardsOpen = <String, bool>{};
  final cardsFull = <String>{};

  _DetailViewState? _draft;

  _DetailViewState get current => _draft ?? state;

  @override
  _DetailViewState build() {
    final initialRange =
        ref.read(detailRangeProvider(key.$2)) ?? HistoryRange.live;
    return _DetailViewState(range: initialRange);
  }

  void setRange(HistoryRange value) {
    final next = current.copyWith(range: value);
    if (_draft != null) {
      _draft = next;
    } else {
      state = next;
    }
  }

  void setCustom(({DateTime from, DateTime to})? value) {
    final next = current.copyWith(custom: value);
    if (_draft != null) {
      _draft = next;
    } else {
      state = next;
    }
  }

  void setCustomAnswer(HistoryRangeAnswer? value) {
    final next = current.copyWith(customAnswer: value);
    if (_draft != null) {
      _draft = next;
    } else {
      state = next;
    }
  }

  void setCustomBusy(bool value) {
    final next = current.copyWith(customBusy: value);
    if (_draft != null) {
      _draft = next;
    } else {
      state = next;
    }
  }

  void batch(VoidCallback update) {
    if (_draft != null) {
      update();
      return;
    }
    _draft = state;
    try {
      update();
      final next = _draft!;
      state = next.copyWith(revision: next.revision + 1);
    } finally {
      _draft = null;
    }
  }
}

class _ServerDetailPageState extends ConsumerState<ServerDetailPage> {
  final _stateKey = Object();

  (Object, String) get _viewKey => (_stateKey, widget.args.spi.id);
  _DetailViewNotifier get _viewNotifier =>
      ref.read(_detailViewProvider(_viewKey).notifier);

  /// The cards that are not one of the metrics the page is built around.
  ///
  /// Core telemetry (CPU, memory, swap, disk, network) lives in the chart at
  /// the top and the rows under it; hardware and subsystem modules such as GPU,
  /// sensors, and battery are rendered by their plugins. What stays here is the
  /// built-in web-apps and custom-command cards.
  late final _cardBuildMap =
      <ServerDetailCards, Widget? Function(ServerState)>{
        ServerDetailCards.webApps: _buildWebApps,
        ServerDetailCards.custom: _buildCustomCmd,
      };

  late Size _size;

  /// Which cards the user has switched off, by [ServerDetailCards.name].
  ///
  /// There is no order any more: the metrics are the page and the rest follow
  /// in the order they are declared in. What is left of the setting is whether
  /// a card is drawn at all.
  final _cardsOff = <String>{};

  /// Cached [MetricWindow] snapshots so multiple consumers in the same frame
  /// (and UI-only rebuilds between polls) avoid re-copying every history FIFO.
  StatusHistory? _cachedLiveHistory;
  int _cachedLiveRev = -1;
  MetricWindow? _cachedLiveWindow;
  List<StatusHistorySample>? _cachedRangeSamples;
  MetricWindow? _cachedRangeWindow;

  /// Active visual preset from [statusLayoutStyleProvider], updated at the top
  /// of [build] for part-file builders (`extra_cards.dart`, `bmc.dart`, etc.).
  StatusLayoutStyle _layoutStyle = StatusLayoutStyle.bento;

  /// Which of a metric's devices the chart draws, where the reader has said.
  /// Absent means [MetricDevices.defaults], which is what a page opens on.
  Map<ServerMetricKind, Set<String>> get _devicePick =>
      _viewNotifier.devicePick;

  /// The window the chart draws when the reader named one outright, and what
  /// came back for it.
  ///
  /// Wins over [_range] while it is set: the presets are the common windows,
  /// not the only ones an agent can answer for, and what it keeps is the
  /// agent's to say — see `MonitorCapabilities.historyFrom`.
  ({DateTime from, DateTime to})? get _custom => _viewNotifier.current.custom;
  set _custom(({DateTime from, DateTime to})? value) =>
      _viewNotifier.setCustom(value);

  HistoryRangeAnswer? get _customAnswer => _viewNotifier.current.customAnswer;
  set _customAnswer(HistoryRangeAnswer? value) =>
      _viewNotifier.setCustomAnswer(value);

  bool get _customBusy => _viewNotifier.current.customBusy;
  set _customBusy(bool value) => _viewNotifier.setCustomBusy(value);

  /// Which server, and which request, the history on this page belongs to.
  ///
  /// Bumped when a request supersedes another and when the page is handed a
  /// different server: both make every answer still in flight one about
  /// something that is no longer on screen. Without it the slower of two
  /// window requests overwrites the newer one, and switching servers in a pane
  /// draws the previous machine's readings under this machine's name.
  int _historyGeneration = 0;
  late final PluginService _pluginService;

  /// The window the chart draws, and what has been fetched for it.
  HistoryRange get _range => _viewNotifier.current.range;
  set _range(HistoryRange value) => _viewNotifier.setRange(value);

  /// What a range answered, and when it was asked.
  ///
  /// The instant is what the axis is anchored to: a window kept for the length
  /// of a visit would otherwise slide forward against a chart that is not
  /// being refetched, and the gap at its end would grow without anything
  /// having happened.
  Map<HistoryRange, HistoryRangeAnswer> get _rangeWindows =>
      _viewNotifier.rangeWindows;
  Set<HistoryRange> get _rangeBusy => _viewNotifier.rangeBusy;

  final _settings = Stores.setting;

  /// Shared by the grid and the bar floating over it, which is how the bar
  /// knows to get out of the way.
  final _scrollCtrl = ScrollController();

  /// The card the rows promote a metric into, so that tapping one can bring it
  /// back on screen — see `_revealFocus`.
  final _focusCardKey = GlobalKey();

  /// The expanded CPU cores card, scrolled to the top of the viewport when
  /// unfolded — see `_toggleCpuCores`.
  final _coresCardKey = GlobalKey();
  Timer? _coreScrollTimer;
  late final _collapse = _settings.collapseUIDefault.fetch();

  /// Which cards are open, by their `cardKey`.
  ///
  /// Held by the page rather than by each card, because a card does not
  /// outlive a refresh: it is rebuilt by anything that changes the list or how
  /// it is laid out (a status arriving and with it the logo, the error card
  /// appearing, a window resize changing the column count), and a card that
  /// decided for itself would re-apply its default each time — which is what
  /// made the About card spring open on every poll.
  Map<String, bool> get _cardsOpen => _viewNotifier.cardsOpen;

  /// Whether the card [key] is open, opened on first use if [initially].
  bool _cardExpanded(String key, bool initially) =>
      _cardsOpen.putIfAbsent(key, () => initially);

  void _toggleCard(String key) => _cardsOpen[key] = !(_cardsOpen[key] ?? false);

  /// Which cards list every row rather than the first [kReadoutCardRows], by
  /// their `cardKey`; kept here for the reason [_cardsOpen] is.
  Set<String> get _cardsFull => _viewNotifier.cardsFull;

  /// Servers whose PVE `virtHostProvider` has already been subscribed during
  /// this visit, so transient SSH reconnects do not tear down the session.
  final _virtSubscribed = <String>{};

  void _toggleFull(String key) =>
      _cardsFull.contains(key) ? _cardsFull.remove(key) : _cardsFull.add(key);

  /// Applies [update] and notifies [_detailViewProvider] listeners.
  void _rebuild(VoidCallback update) {
    if (mounted) _viewNotifier.batch(update);
  }

  @override
  void dispose() {
    _pluginService.releaseProbeFocus(widget.args.spi.id);
    _coreScrollTimer?.cancel();
    _coreScrollTimer = null;
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _size = MediaQuery.sizeOf(context);
  }

  /// The page is a widget, not a route: choosing another server in a pane
  /// hands this same state a different one. Everything here that is about a
  /// particular machine has to go with it — the windows fetched for it, the
  /// devices picked out of it — and every request still in flight has to stop
  /// counting.
  @override
  void didUpdateWidget(ServerDetailPage old) {
    super.didUpdateWidget(old);
    if (widget.args.spi.id == old.args.spi.id) return;
    _pluginService.releaseProbeFocus(old.args.spi.id);
    _pluginService.acquireProbeFocus(widget.args.spi.id);
    _coreScrollTimer?.cancel();
    _coreScrollTimer = null;
    _historyGeneration++;
    final nextRange =
        ref.read(detailRangeProvider(widget.args.spi.id)) ?? HistoryRange.live;
    if (nextRange != HistoryRange.live) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_selectRange(nextRange));
      });
    }
    // What `initState` does for the server the page opened on: this one's
    // buffer is empty until its own poll fills it, and the agent has the part
    // that happened before the page arrived.
    unawaited(
      ref.read(serverProvider(widget.args.spi.id).notifier).seedHistory(),
    );
  }

  @override
  void initState() {
    super.initState();
    _cardsOff.addAll(_settings.detailCardDisabled.fetch());
    final serverId = widget.args.spi.id;
    _pluginService = ref.read(pluginServiceProvider);
    _pluginService.acquireProbeFocus(serverId);
    final initialRange = ref.read(detailRangeProvider(serverId));
    if (initialRange != null && initialRange != HistoryRange.live) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_selectRange(initialRange));
      });
    }

    // Prefill the trend buffer from whatever history the source already has,
    // so the chart cards aren't blank on a freshly opened page. A no-op for
    // sources without ServerCapabilities.storedHistory (i.e. SSH), which
    // simply accumulate from here on.
    unawaited(
      ref.read(serverProvider(serverId).notifier).seedHistory(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final serverId = widget.args.spi.id;
    ref.watch(_detailViewProvider(_viewKey));
    // Every pick, the current one too: a window whose request failed is
    // asked again, while one cached or in flight is not (`_selectRange`).
    ref.listen<HistoryRange?>(detailRangeProvider(serverId), (_, next) {
      if (next != null) unawaited(_selectRange(next));
    });
    ref.listen<int>(detailRangePickerRequestProvider(serverId), (prev, next) {
      if (prev != null && next != prev) {
        unawaited(_showRangePicker(ref.read(serverProvider(serverId))));
      }
    });
    final serverState = ref.watch(serverProvider(serverId));
    final style = ref.watch(statusLayoutStyleProvider);
    final hasContent = _hasContent(serverState);
    final targetOs = knownServerOs(
      serverState.status,
      isLocal: SpiRouteQuery.isLocalServer(serverState.spi),
    );
    final hasShellAccess = ServerCapabilities.ofSpi(
      serverState.spi,
      granted: serverState.agentAccess,
    ).shell;
    final cardPlugins = ref.watch(
      pluginsProvider.select(
        (s) => s.asData?.value.serverCards ?? const ServerCardPlugins(),
      ),
    );
    final cardPlacements = ref.watch(pluginCardPlacementsProvider);
    final hasUiPlugins = ref.watch(
      pluginsProvider.select(
        (s) =>
            s.asData?.value.runnableUi
                .forServer(targetOs: targetOs, hasShellAccess: hasShellAccess)
                .isNotEmpty ??
            false,
      ),
    );
    _layoutStyle = style;
    if (!hasContent) {
      return _buildNothingYet(serverState);
    }
    return _buildMainPage(
      serverState,
      style,
      cardPlugins,
      cardPlacements,
      hasUiPlugins,
      targetOs: targetOs,
      hasShellAccess: hasShellAccess,
    );
  }

  /// The page around the readings, or nothing when something else is the page.
  ///
  /// [ServerDetailPage.bare] is the server tab having grown a card into this:
  /// the bar is already up there and so is the window's own inset, so a second
  /// of each would be a page inside a page.
  Widget _hosted(ServerState srv, Widget body) {
    if (widget.bare) return body;
    final crispLight = _layoutStyle == StatusLayoutStyle.crisp && !context.isDark;
    return Scaffold(
      backgroundColor: crispLight
          ? Theme.of(context).colorScheme.surfaceContainerLowest
          : null,
      // Says the machine's name and nothing about its state, so it is built
      // when that is edited rather than on every poll.
      appBar: PreferredSize(
        preferredSize: CustomAppBar.calcPreferredSize(),
        child: BuiltFrom(
          [srv.spi, PaneScope.closeDetailOf(context) != null, context.isDark],
          builder: (_) => _buildAppBar(srv),
        ),
      ),
      // The tab's body carries this already, and a page pushed on its own is
      // outside that. It was a scaler handed to five of this page's texts
      // instead, which replaces the system's for those five: on a phone with
      // its text turned down they were a fifth larger than the rest of the
      // card they were in.
      body: SafeArea(child: ServerTextScale(child: body)),
    );
  }

  bool _hasContent(ServerState state) => serverDetailHasContent(state);

  static CrispSubsystemTab _categoryOf(ServerDetailCards card) => switch (card) {
    ServerDetailCards.webApps => CrispSubsystemTab.network,
    _ => CrispSubsystemTab.hardware,
  };

  static CrispSubsystemTab _categoryOfPlugin(ffi.PluginInfo plugin) =>
      switch (plugin.declaredHostSlot) {
        PluginHostSlot.storage => CrispSubsystemTab.storage,
        PluginHostSlot.network => CrispSubsystemTab.network,
        PluginHostSlot.compute => CrispSubsystemTab.compute,
        PluginHostSlot.system ||
        PluginHostSlot.hardware ||
        null => CrispSubsystemTab.hardware,
      };

  Widget _buildMainPage(
    ServerState srv,
    StatusLayoutStyle style,
    ServerCardPlugins cardPlugins,
    Map<String, String> cardPlacements,
    bool hasUiPlugins, {
    required String? targetOs,
    required bool hasShellAccess,
  }) {
    final (entries: funcBtns, any: buildFuncs) = serverDetailFuncBtns(srv);
    final showFuncBar = buildFuncs || hasUiPlugins;
    final logo = _buildLogo(srv);
    final filteredCardPlugins = cardPlugins.forServer(
      targetOs: targetOs,
      hasShellAccess: hasShellAccess,
    );

    final inlineBySlot = <PluginHostSlot, List<ffi.PluginInfo>>{
      for (final slot in PluginHostSlot.values) slot: <ffi.PluginInfo>[],
    };
    final standalonePlugins = <ffi.PluginInfo>[];
    for (final plugin in filteredCardPlugins) {
      switch (plugin.effectiveCardPlacement(cardPlacements)) {
        case PluginCardPlacement.hidden:
          break;
        case PluginCardPlacement.inline:
          final slot = plugin.declaredHostSlot;
          if (slot != null) {
            inlineBySlot[slot]!.add(plugin);
          } else {
            standalonePlugins.add(plugin);
          }
        case PluginCardPlacement.card:
          standalonePlugins.add(plugin);
      }
    }

    // Pair cards in balanced 2-column order matching the Bento/Crisp layout.
    // Inline plugins blend into their declared native host card; when a host
    // card has no native data on this server (or is switched off), its inline
    // plugins automatically fall back to standalone cards so nothing is lost.
    final fallbackStandalone = <ffi.PluginInfo>[];
    final computeInline = inlineBySlot[PluginHostSlot.compute]!;
    final storageInline = inlineBySlot[PluginHostSlot.storage]!;
    final networkInline = inlineBySlot[PluginHostSlot.network]!;
    final hardwareInline = inlineBySlot[PluginHostSlot.hardware]!;
    final systemInline = inlineBySlot[PluginHostSlot.system]!;

    final topProcsCard = style == StatusLayoutStyle.bento
        ? _buildBentoTopProcsCard(srv, inlinePlugins: computeInline)
        : null;
    // Both Bento (_buildBentoTopProcsCard) and Crisp (_buildCrispComputeSection)
    // host compute inline slots whenever live topProcs exist; only fall back to
    // standalone cards when the host has no topProcs.
    if (srv.status.topProcs.isEmpty) fallbackStandalone.addAll(computeInline);

    final storageCard = _buildStorageCard(srv, inlinePlugins: storageInline);
    if (storageCard == null) fallbackStandalone.addAll(storageInline);

    final netCard = _buildNetInterfaces(srv, inlinePlugins: networkInline);
    if (netCard == null) fallbackStandalone.addAll(networkInline);

    final sensorsResult = !_cardsOff.contains(ServerDetailCards.sensor.name)
        ? _buildSensorsWithServices(
            srv,
            withWebApps: style == StatusLayoutStyle.bento,
            inlinePlugins: hardwareInline,
          )
        : null;
    if (sensorsResult == null) fallbackStandalone.addAll(hardwareInline);
    final inlinedWebApps = sensorsResult?.inlinedWebApps ?? false;

    final infoCards = _buildInfoCards(
      srv,
      style: style,
      inlinePlugins: systemInline,
    );
    if (infoCards.isEmpty) fallbackStandalone.addAll(systemInline);

    final taggedCards = <({CrispSubsystemTab tab, Widget card})>[
      if (topProcsCard case final card?)
        (
          tab: CrispSubsystemTab.compute,
          card: RepaintBoundary(
            key: const ValueKey('detail_card_top_procs'),
            child: card,
          ),
        ),
      if (storageCard case final card?)
        (
          tab: CrispSubsystemTab.storage,
          card: RepaintBoundary(
            key: const ValueKey('detail_card_storage'),
            child: card,
          ),
        ),
      if (netCard case final card?)
        (
          tab: CrispSubsystemTab.network,
          card: RepaintBoundary(
            key: const ValueKey('detail_card_net'),
            child: card,
          ),
        ),
      if (sensorsResult case final sr?)
        (
          tab: CrispSubsystemTab.hardware,
          card: RepaintBoundary(
            key: const ValueKey('detail_card_sensors'),
            child: sr.card,
          ),
        ),
      if (!_cardsOff.contains(ServerDetailCards.bmc.name))
        if (_buildBmc(srv) case final card?)
          (
            tab: CrispSubsystemTab.hardware,
            card: RepaintBoundary(
              key: const ValueKey('detail_card_bmc'),
              child: card,
            ),
          ),
      if (!_cardsOff.contains(ServerDetailCards.pve.name))
        if (_buildPve(srv) case final card?)
          (
            tab: CrispSubsystemTab.compute,
            card: RepaintBoundary(
              key: const ValueKey('detail_card_pve'),
              child: card,
            ),
          ),
      for (var i = 0; i < infoCards.length; i++)
        (
          tab: CrispSubsystemTab.hardware,
          card: RepaintBoundary(
            key: ValueKey('detail_card_info_$i'),
            child: infoCards[i],
          ),
        ),
      for (final key in [
        if (!inlinedWebApps) ServerDetailCards.webApps,
        ServerDetailCards.custom,
      ])
        if (!_cardsOff.contains(key.name))
          if (_cardBuildMap[key]?.call(srv) case final card?)
            (
              tab: _categoryOf(key),
              card: RepaintBoundary(
                key: ValueKey('detail_card_${key.name}'),
                child: card,
              ),
            ),
      for (final plugin in [...fallbackStandalone, ...standalonePlugins])
        (
          tab: _categoryOfPlugin(plugin),
          card: RepaintBoundary(
            key: ValueKey('detail_card_plugin_${plugin.id}'),
            child: PluginServerCard(
              key: ValueKey('plugin_card_${plugin.id}'),
              plugin: plugin,
              serverId: srv.spi.id,
              style: style,
            ),
          ),
        ),
    ];
    final noAccess = buildFuncs ? null : _buildNoRemoteAccessCard(srv);
    if (noAccess != null) {
      taggedCards.add((
        tab: CrispSubsystemTab.hardware,
        card: RepaintBoundary(
          key: const ValueKey('detail_card_no_access'),
          child: noAccess,
        ),
      ));
    }

    final byWidth = <bool, Widget>{};

    final showTopStrip =
        widget.hostTopFuncStrip &&
        (hasUiPlugins ||
            (serverDetailHasContent(srv) ? buildFuncs : funcBtns.isNotEmpty));
    final topStripH = showTopStrip ? topFuncStripHeightOf(context) : 0.0;
    final body = Stack(
      children: [
        LayoutBuilder(
          builder: (_, cons) => byWidth.putIfAbsent(
            cons.maxWidth >= ServerCardSizes.columnsWidth,
            () => _buildReadings(
              srv,
              logo: logo,
              taggedCards: taggedCards,
              computeInlinePlugins: computeInline,
              topInset: topStripH,
              bottomInset: !widget.bare && showFuncBar ? _kFuncBarInset : 0,
              wide: cons.maxWidth >= ServerCardSizes.columnsWidth,
              style: style,
            ),
          ),
        ),
        if (serverNeverSampled(srv))
          Positioned(
            top: topStripH,
            left: 0,
            right: 0,
            child: const RepaintBoundary(
              child: LinearProgressIndicator(
                minHeight: 3,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
        if (showFuncBar && !widget.bare)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: RepaintBoundary(
              child: HideOnScroll(
                controller: _scrollCtrl,
                child: BuiltFrom(
                  [srv.spi, targetOs, hasShellAccess, ...funcBtns],
                  builder: (_) => ServerFuncBar(
                    spi: srv.spi,
                    btns: funcBtns,
                    targetOs: targetOs,
                    hasShellAccess: hasShellAccess,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final crispBareSurface =
        widget.bare && style == StatusLayoutStyle.crisp && !context.isDark;
    return _hosted(
      srv,
      crispBareSurface
          ? ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              // Ink paints on the nearest Material: without this one, the
              // host's, under this colour, where no press would show.
              child: Material(type: MaterialType.transparency, child: body),
            )
          : body,
    );
  }

  /// Something the card this page grew out of has no counterpart for, coming
  /// in while that card is still growing.
  ///
  /// Moved rather than laid out differently: what this wraps sits where it
  /// will end up from the first frame, so the readings it is measured against
  /// never shift because it arrived. Nothing at all when the page was not
  /// arrived at that way — see [ServerDetailPage.entrance].
  ///
  /// The curve leaves at rest and gathers pace, which is what keeps it out of
  /// the way of the cards the grid is still fading out underneath.
  Widget _entering(Widget child, {required Offset from}) {
    final entrance = widget.entrance;
    if (entrance == null) return child;
    // Faded in where it is, with less motion asked for.
    if (context.reduceMotion) from = Offset.zero;
    return AnimatedBuilder(
      key: child.key,
      animation: entrance,
      // Its own layer, so what happens each frame is an offset and an alpha on
      // a picture that is already drawn. Without it the whole column — every
      // card of facts, every table — is rasterised again for each frame of the
      // movement.
      child: child is RepaintBoundary ? child : RepaintBoundary(child: child),
      builder: (_, child) {
        final t = Curves.easeInOutCubic.transform(
          entrance.value.clamp(0.0, 1.0),
        );
        // The same two layers once it has arrived, rather than the child
        // handed back bare: that is a different parent at 1 from the one at
        // anything less, so every card of facts and every table was
        // unmounted, built and laid out again on the last frame of the way in
        // and the first of the way back. At 1 neither costs anything — full
        // opacity paints the child directly, and a translation by zero is an
        // offset.
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: from * (1 - t), child: child),
        );
      },
    );
  }

  /// [child] as the card that became this page has it, or has not.
  ///
  /// [byCard] is the card drawing the same widgets in the same boxes, so this
  /// is laid out — what is beside and below it is placed against it — and
  /// painted only once the card hands it over, which is
  /// [ServerDetailPage.readingsShowing]. Otherwise it is something the card
  /// has no counterpart for, and comes in while the card is still growing —
  /// see [_entering].
  ///
  /// Asked per block rather than once for the page. Held for a card that was
  /// not drawing it, a block appeared at the handover from nothing: a machine
  /// that failed after answering keeps its readings on this page and off its
  /// card, and they arrived in one cut the moment the card stopped moving.
  Widget _handed(Widget child, {required bool byCard, required Offset from}) {
    if (!byCard) return _entering(child, from: from);
    return Opacity(
      opacity: widget.readingsShowing ? 1 : 0,
      child: IgnorePointer(ignoring: !widget.readingsShowing, child: child),
    );
  }

  /// The readings: one metric drawn in full with the rest as rows, and beside
  /// them what the machine is and everything that is a table rather than a
  /// trend.
  ///
  /// Two columns only where both fit. Below that the facts go under the rows
  /// rather than beside them, because a 330pt column takes the chart down to
  /// something too narrow to read a shape in.
  /// Full-width Bento & Crisp detail workspace (`maxWidth: 1120`).
  Widget _buildReadings(
    ServerState srv, {
    required Widget? logo,
    required List<({CrispSubsystemTab tab, Widget card})> taggedCards,
    List<ffi.PluginInfo> computeInlinePlugins = const [],
    required double topInset,
    required double bottomInset,
    required bool wide,
    required StatusLayoutStyle style,
  }) {
    final cardNotice = ServerNotice.onCard(srv) != null;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final serverId = srv.spi.id;

    final availableTabs = <CrispSubsystemTab>{
      CrispSubsystemTab.compute,
      for (final item in taggedCards) item.tab,
    };

    Widget buildCrispFilterBar() => Consumer(
      builder: (_, innerRef, _) {
        final active = innerRef.watch(detailCrispTabProvider(serverId));
        final effective =
            active == CrispSubsystemTab.all || availableTabs.contains(active)
            ? active
            : CrispSubsystemTab.all;
        final mode = innerRef.watch(detailChartModeProvider(serverId));
        return CrispSubsystemFilterBar(
          active: effective,
          available: availableTabs,
          trailing: mode == DetailChartMode.matrix
              ? '2×2'
              : _rangeLabel(wide: wide).toUpperCase(),
          onChanged: (tab) => innerRef
              .read(detailCrispTabProvider(serverId).notifier)
              .select(tab),
        );
      },
    );

    final sharedWindow = _window(srv);
    final sharedViews = serverDetailMetrics(
      srv,
      sharedWindow,
      deviceSeries: (kind) => _deviceSeries(srv, sharedWindow, kind),
    );

    Widget buildCrispLowerBody() => Consumer(
      builder: (_, innerRef, _) {
        final active = innerRef.watch(detailCrispTabProvider(serverId));
        final effective =
            active == CrispSubsystemTab.all || availableTabs.contains(active)
            ? active
            : CrispSubsystemTab.all;
        bool show(CrispSubsystemTab tab) =>
            effective == CrispSubsystemTab.all || effective == tab;

        List<Widget> cardsFor(CrispSubsystemTab tab) => [
          for (final item in taggedCards)
            if (item.tab == tab) item.card,
        ];

        final computeCards = cardsFor(CrispSubsystemTab.compute);
        final storageCards = cardsFor(CrispSubsystemTab.storage);
        final networkCards = cardsFor(CrispSubsystemTab.network);
        final hardwareCards = cardsFor(CrispSubsystemTab.hardware);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (show(CrispSubsystemTab.compute)) ...[
              _buildCrispComputeSection(
                srv,
                wide: wide,
                inlinePlugins: computeInlinePlugins,
                precomputedWindow: sharedWindow,
                precomputedViews: sharedViews,
              ),
              if (computeCards.isNotEmpty) ...[
                UIs.height13,
                ServerDetailCardGrid(cards: computeCards),
              ],
              UIs.height13,
            ],
            if (show(CrispSubsystemTab.storage) && storageCards.isNotEmpty) ...[
              ServerDetailCardGrid(cards: storageCards),
              UIs.height7,
            ],
            if (show(CrispSubsystemTab.network) && networkCards.isNotEmpty) ...[
              ServerDetailCardGrid(cards: networkCards),
              UIs.height7,
            ],
            if (show(CrispSubsystemTab.hardware) && hardwareCards.isNotEmpty)
              ServerDetailCardGrid(cards: hardwareCards),
          ],
        );
      },
    );

    final bottomPad = bottomInset + 17 + MediaQuery.paddingOf(context).bottom;
    final headerChildren = <Widget>[
      if (!widget.bare)
        _entering(
          DetailHostStrip(srv: srv, style: style),
          from: const Offset(0, -10),
        ),
      if (logo != null)
        _entering(
          Align(
            alignment: Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: logo,
            ),
          ),
          from: const Offset(0, -16),
        ),
      if (_buildErrCard(srv) case final errCard?)
        _handed(errCard, byCard: cardNotice, from: const Offset(0, 16)),
      if (_buildStaleCard(srv) case final stale?)
        _handed(
          stale,
          byCard: serverCardStaleSince(srv) != null,
          from: const Offset(0, 16),
        ),
      _entering(
        _buildMetrics(
          srv,
          wide: wide,
          style: style,
          crispFilterBar: isCrisp ? buildCrispFilterBar() : null,
          precomputedWindow: sharedWindow,
          precomputedViews: sharedViews,
        ),
        from: const Offset(0, 14),
      ),
      if (isCrisp) UIs.height13,
    ];

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (_, cons) {
          final maxW = cons.maxWidth.isFinite ? cons.maxWidth : 1120.0;
          final extraSide = maxW > 1120.0 ? (maxW - 1120.0) / 2 : 0.0;
          final sidePad = extraSide > 13.0 ? extraSide : 13.0;
          return CustomScrollView(
            controller: _scrollCtrl,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  sidePad,
                  topInset + 10,
                  sidePad,
                  bottomPad,
                ),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: headerChildren,
                      ),
                    ),
                    if (!isCrisp)
                      SliverServerDetailCardGrid(
                        cards: [
                          for (final item in taggedCards)
                            _entering(item.card, from: const Offset(0, 20)),
                        ],
                      )
                    else
                      SliverToBoxAdapter(
                        child: _entering(
                          buildCrispLowerBody(),
                          from: const Offset(0, 20),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// What the machine is, beside what it is doing.
  ///
  /// Two cards rather than one: the About rows come from the machine and
  /// change (uptime, the delay), the Hardware ones are what it is built of and
  /// do not. Kept out of the metric rows entirely, where they would be the
  /// only lines that never move.
  List<Widget> _buildInfoCards(
    ServerState srv, {
    required StatusLayoutStyle style,
    List<ffi.PluginInfo> inlinePlugins = const [],
  }) {
    final showAbout = !_cardsOff.contains(ServerDetailCards.about.name);
    final combined = ServerDetailInfoCard.combinedRows(
      srv,
      includeAbout: showAbout,
    );
    if (combined.isEmpty) return const [];

    final hasHardware =
        srv.status.cpu.brandLabel != null ||
        srv.status.cpu.coresCount > 0 ||
        srv.status.mem.total > 0 ||
        srv.status.swap.total > 0 ||
        srv.status.diskUsage != null;
    final title = showAbout && hasHardware
        ? 'System & Hardware'
        : showAbout
        ? libL10n.about
        : l10n.hardware;

    return [
      ServerDetailInfoCard(
        icon: Icons.developer_board,
        title: title,
        rows: combined,
        style: style,
        footer: inlinePlugins.isEmpty
            ? null
            : PluginInlineSlotGroup(
                plugins: inlinePlugins,
                serverId: srv.spi.id,
                style: style,
              ),
        footerDeps: inlinePlugins.isEmpty
            ? const []
            : [srv.spi.id, ServerCardPlugins(inlinePlugins)],
      ),
    ];
  }

  CustomAppBar _buildAppBar(ServerState srv) {
    // At the root of a detail pane there is nothing to pop, so no back button
    // is drawn and there is no way to hand the width back to the list. Null
    // everywhere else, where the implicit back button is the way out.
    final closeDetail = PaneScope.closeDetailOf(context);
    return CustomAppBar(
      leading: closeDetail == null
          ? null
          : Btn.icon(
              icon: const Icon(Icons.close),
              text: libL10n.close,
              onTap: closeDetail,
            ),
      // Where the card's name lands when this page was pushed from it; hosted
      // in the tab, the card grew into the page and nothing flies.
      title: ServerNameHero(
        id: srv.spi.id,
        enabled: !widget.bare,
        child: Text(
          srv.spi.name,
          style: TextStyle(
            fontSize: 20,
            color: context.isDark ? Colors.white : Colors.black,
          ),
        ),
      ),
      actions: [
        for (final action in ServerPageAction.of(
          context,
          srv.spi,
          onDeleted: context.pop,
        ))
          Btn.icon(
            icon: Icon(action.icon),
            text: action.label,
            onTap: action.onTap,
          ),
      ],
    );
  }

  /// The large image at the top of a server's page, as published.
  ///
  /// **Not tinted, and that is the difference from the mark.** The small one
  /// beside a server's name in a list is drawn in the row's colour, because a
  /// column of full-colour logos at the size of a line of text reads as noise
  /// (`DistIconOf`). Here there is one image, at a size where the colours are
  /// what makes it recognisable, and nothing to be consistent with.
  ///
  /// The consequence is worth keeping in mind before unifying the two: what
  /// may be drawn here is a wider set than what may be drawn there. Recolouring
  /// is a modification, and at least one project — Rocky Linux — forbids
  /// altering its mark "in any way", which is why no mark ships for it.
  ///
  /// Its height is stated in [ServerCardSizes], because the card that grows
  /// into this page keeps the image's room without drawing it.
  Widget? _buildLogo(ServerState srv) {
    final logoUrl = srv.getLogoUrl(context);
    // Null, not an empty placeholder: the wrapping Padding was laid out either
    // way, leaving a band of dead space above the first card on every server
    // without a logo configured.
    if (logoUrl == null) return null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ServerCardSizes.logoPad),
      child: LayoutBuilder(
        builder: (_, cons) {
          // A share of the width, capped, and the width comes down with the
          // cap. Without the cap the image is a band as wide as its column
          // and a third of it tall: in two columns that is `aside` and fine,
          // but in one it is the whole window — widest on the machines where
          // the picture is least worth the room. Without the width following
          // the cap, the box stays a band and the `fit` inside it centres a
          // small image in a large empty one.
          final height = math.min(
            cons.maxWidth * ServerCardSizes.logoHeightRatio,
            ServerCardSizes.logoMaxHeight,
          );
          final width = math.min(
            cons.maxWidth,
            height / ServerCardSizes.logoHeightRatio,
          );
          return SizedBox(
            width: cons.maxWidth,
            child: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: logoUrl.isSvgUrl
                    ? SvgPicture.network(
                        logoUrl,
                        fit: BoxFit.contain,
                        // Named for the reader that speaks the page aloud.
                        semanticsLabel: srv.spi.name,
                      )
                    : ExtendedImage(
                        image: serverLogoImage(
                          ExtendedNetworkImageProvider(logoUrl, cache: true),
                          width: width,
                          height: height,
                          devicePixelRatio: MediaQuery.devicePixelRatioOf(
                            context,
                          ),
                        ),
                        // As `ExtendedImage.network` has it: the failure
                        // below is drawn by `loadStateChanged`.
                        enableLoadState: true,
                        fit: BoxFit.contain,
                        // The outline rather than a broken-image box, which is
                        // what a 404 reads as: GitHub answers a missing file
                        // with an HTML page, and the decoder has nothing to
                        // say about why.
                        loadStateChanged: (state) => switch (state
                            .extendedImageLoadState) {
                          LoadState.failed => Center(
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              size: height * 0.4,
                              color: Theme.of(context).disabledColor,
                            ),
                          ),
                          _ => null,
                        },
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// [source] decoded no larger than a [width] by [height] box, in proportion.
///
/// `ResizeImagePolicy.fit`, not the default `exact` — Flutter's own words
/// for that are "the output image will have the specified width and height
/// regardless of whether it matches the source image's intrinsic aspect
/// ratio", i.e. `BoxFit.fill`. A published logo is whatever shape its
/// project drew: Debian's is a 1460x1935 portrait, which `exact` stretched to
/// four times its width. Both dimensions bound it: the URL is the user's, and
/// one bound alone lets a tall image decode as tall as it is.
@visibleForTesting
ImageProvider serverLogoImage(
  ImageProvider source, {
  required double width,
  required double height,
  required double devicePixelRatio,
}) => ExtendedResizeImage(
  source,
  width: math.max(1, (width * devicePixelRatio).round()),
  height: math.max(1, (height * devicePixelRatio).round()),
  policy: ResizeImagePolicy.fit,
  // Bounded by the box alone: a byte budget would shrink it again.
  maxBytes: null,
);

extension _ViewUtils on String {
  bool get isSvgUrl {
    final uri = Uri.tryParse(this);
    final path = uri?.path.toLowerCase() ?? toLowerCase();
    return path.endsWith('.svg');
  }
}
