import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/benchmark.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/benchmark/compare.dart';
import 'package:server_box/view/page/benchmark/history_tile.dart';
import 'package:server_box/view/page/benchmark/result.dart';
import 'package:server_box/view/page/benchmark/run.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/server_picker.dart';

enum _HistoryFilter { all, completed, issues }

const _unset = Object();

final _benchmarkTabProvider = NotifierProvider.autoDispose
    .family<_BenchmarkTabNotifier, _BenchmarkTabState, Object>(
      _BenchmarkTabNotifier.new,
    );

final class _BenchmarkTabState {
  const _BenchmarkTabState({
    this.selectedId,
    this.viewingRunId,
    this.comparingIds,
    this.seedOptions,
    this.filter = _HistoryFilter.all,
    this.history = const [],
    this.running = const {},
    this.tick = 0,
  });

  final String? selectedId;
  final String? viewingRunId;
  final (String, String)? comparingIds;
  final YabsOptions? seedOptions;
  final _HistoryFilter filter;
  final List<BenchmarkRun> history;
  final Set<String> running;
  final int tick;

  String? get detailId {
    if (comparingIds case final pair?) return 'compare:${pair.$1}:${pair.$2}';
    return viewingRunId;
  }

  List<BenchmarkRun> get comparableRuns => [
    for (final r in history)
      if (r.status == BenchmarkStatus.completed && r.result != null) r,
  ];

  _BenchmarkTabState copyWith({
    Object? selectedId = _unset,
    Object? viewingRunId = _unset,
    Object? comparingIds = _unset,
    Object? seedOptions = _unset,
    _HistoryFilter? filter,
    List<BenchmarkRun>? history,
    Set<String>? running,
    int? tick,
  }) => _BenchmarkTabState(
    selectedId: identical(selectedId, _unset)
        ? this.selectedId
        : selectedId as String?,
    viewingRunId: identical(viewingRunId, _unset)
        ? this.viewingRunId
        : viewingRunId as String?,
    comparingIds: identical(comparingIds, _unset)
        ? this.comparingIds
        : comparingIds as (String, String)?,
    seedOptions: identical(seedOptions, _unset)
        ? this.seedOptions
        : seedOptions as YabsOptions?,
    filter: filter ?? this.filter,
    history: history ?? this.history,
    running: running ?? this.running,
    tick: tick ?? this.tick,
  );
}

final class _BenchmarkTabNotifier extends Notifier<_BenchmarkTabState> {
  _BenchmarkTabNotifier(this.key);

  final Object key;
  Timer? _tick;
  var _total = 0;
  var _runningLogBytes = 0;
  Set<String> _running = const {};

  @override
  _BenchmarkTabState build() {
    final rev = Stores.benchmark.listRevision();
    _total = rev.total;
    _running = rev.running;
    _runningLogBytes = rev.runningLogBytes;

    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    ref.onDispose(() {
      _tick?.cancel();
      _tick = null;
    });

    return _BenchmarkTabState(
      history: Stores.benchmark.all(),
      running: rev.running,
    );
  }

  void _onTick() {
    if (!ref.mounted) return;
    final rev = Stores.benchmark.listRevision();
    if (rev.total != _total ||
        !setEquals(rev.running, _running) ||
        rev.runningLogBytes != _runningLogBytes) {
      _total = rev.total;
      _running = rev.running;
      _runningLogBytes = rev.runningLogBytes;
      state = state.copyWith(
        history: Stores.benchmark.all(),
        running: rev.running,
        tick: state.tick + 1,
      );
    } else if (rev.running.isNotEmpty) {
      state = state.copyWith(tick: state.tick + 1);
    }
  }

  void setFilter(_HistoryFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void closeDetail() {
    state = state.copyWith(viewingRunId: null, comparingIds: null);
  }

  void selectServer(String serverId) {
    state = state.copyWith(
      selectedId: serverId,
      viewingRunId: null,
      comparingIds: null,
      seedOptions: null,
    );
  }

  void ensureSelected(String serverId, Set<String> availableIds) {
    final current = state.selectedId;
    if (current != null && availableIds.contains(current)) return;
    state = state.copyWith(selectedId: serverId);
  }

  void viewRun(String runId) {
    state = state.copyWith(comparingIds: null, viewingRunId: runId);
  }

  void setComparing(String aId, String bId) {
    state = state.copyWith(viewingRunId: null, comparingIds: (aId, bId));
  }

  void clearSeedOptions() {
    if (state.seedOptions != null) {
      state = state.copyWith(seedOptions: null);
    }
  }

  void rerun({required String? targetId, required YabsOptions options}) {
    state = state.copyWith(
      selectedId: targetId,
      seedOptions: (targetId != null && state.running.contains(targetId))
          ? null
          : options,
      viewingRunId: null,
      comparingIds: null,
    );
  }

  void onRunDeleted(String runId) {
    final rev = Stores.benchmark.listRevision();
    _total = rev.total;
    _running = rev.running;
    _runningLogBytes = rev.runningLogBytes;
    final clearCompare = switch (state.comparingIds) {
      final pair? when pair.$1 == runId || pair.$2 == runId => true,
      _ => false,
    };
    state = state.copyWith(
      history: Stores.benchmark.all(),
      running: rev.running,
      tick: state.tick + 1,
      viewingRunId: state.viewingRunId == runId ? null : _unset,
      comparingIds: clearCompare ? null : _unset,
    );
  }
}

/// The benchmark tab: pick a machine, run one, read results, and compare runs
/// across servers.
class BenchmarkTabPage extends ConsumerStatefulWidget {
  const BenchmarkTabPage({super.key});

  @override
  ConsumerState<BenchmarkTabPage> createState() => _BenchmarkTabPageState();
}

class _BenchmarkTabPageState extends ConsumerState<BenchmarkTabPage> {
  final _stateKey = Object();

  /// The bar's search controller.
  final _search = InlineSearchController();

  _BenchmarkTabState get _st => ref.read(_benchmarkTabProvider(_stateKey));
  _BenchmarkTabNotifier get _notifier =>
      ref.read(_benchmarkTabProvider(_stateKey).notifier);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Spi> get _servers {
    final order = ref.watch(serversProvider.select((s) => s.serverOrder));
    final byId = _byId;
    return [for (final id in order) ?byId[id]];
  }

  Map<String, Spi> get _byId => {
    for (final spi in Stores.server.fetch()) spi.id: spi,
  };

  Map<String, String> get _serverNames => {
    for (final spi in Stores.server.fetch()) spi.id: spi.name,
  };

  String? _effectiveSelectedId(
    List<Spi> servers,
    Map<String, Spi> byId,
    _BenchmarkTabState st,
  ) {
    if (st.selectedId != null && byId.containsKey(st.selectedId)) {
      return st.selectedId;
    }
    return _runningIdAmong(servers, st.running) ?? servers.firstOrNull?.id;
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_benchmarkTabProvider(_stateKey));
    final servers = _servers;
    final byId = _byId;
    final selectedId = _effectiveSelectedId(servers, byId, st);
    if (selectedId != null && st.selectedId != selectedId) {
      final availableIds = byId.keys.toSet();
      Future.microtask(() {
        if (!mounted) return;
        _notifier.ensureSelected(selectedId, availableIds);
      });
    }
    final selected = selectedId == null ? null : byId[selectedId];

    return PaneSettings.listenAll((paneWidth, paneCollapsed) {
      return AdaptivePanes.detail(
        listWidth: paneWidth,
        onListWidthChanged: PaneSettings.saveWidth,
        collapsed: paneCollapsed,
        onCollapsedChanged: PaneSettings.saveCollapsed,
        collapseTooltip: libL10n.fold,
        expandTooltip: libL10n.open,
        detailId: st.detailId,
        onCloseDetail: _notifier.closeDetail,
        detailBuilder: (_) => _buildDetail(st, byId, selected, selectedId),
        listBuilder: (_, split) => split
            ? _buildList(servers, true)
            : _buildSingle(servers, st, selected, selectedId),
      );
    });
  }

  String? _runningIdAmong(List<Spi> servers, Set<String> running) {
    for (final spi in servers) {
      if (running.contains(spi.id)) return spi.id;
    }
    return null;
  }
}

// --- Widgets ---

extension _Widgets on _BenchmarkTabPageState {
  Widget _buildList(List<Spi> servers, bool split, {bool inSheet = false}) {
    return Consumer(
      builder: (_, ref, _) {
        final st = ref.watch(_benchmarkTabProvider(_stateKey));
        return ListenBuilder(
          listenable: _search,
          builder: () => _buildListWith(servers, split, st, inSheet: inSheet),
        );
      },
    );
  }

  Widget _buildSingle(
    List<Spi> servers,
    _BenchmarkTabState st,
    Spi? selected,
    String? selectedId,
  ) {
    final spi = selected;
    if (spi == null) return _buildList(servers, false);
    final canCompare = st.comparableRuns.length >= 2;
    return BenchmarkRunPage(
      key: ValueKey(spi.id),
      args: SpiRequiredArgs(spi),
      seedOptions: st.seedOptions,
      onStarted: _notifier.clearSeedOptions,
      appBar: SwitcherBar(
        switcher: SessionSwitcherLabel(
          name: spi.name,
          icon: Icons.dns_outlined,
          onTap: () => _pickServer(false, selectedId),
        ),
        actions: [
          if (canCompare)
            BarAction(
              icon: Icons.compare_arrows,
              label: l10n.benchmarkCompare,
              onTap: () => _openCompare(split: false),
            ),
          BarAction(
            icon: Icons.history,
            label: l10n.history,
            onTap: () => _showHistorySheet(servers),
          ),
        ],
      ),
    );
  }

  Widget _buildListWith(
    List<Spi> servers,
    bool split,
    _BenchmarkTabState st, {
    bool inSheet = false,
  }) {
    final byId = _byId;
    final needle = _search.needle;
    final all = st.history;
    final canCompare = st.comparableRuns.length >= 2;
    final selectedId = _effectiveSelectedId(servers, byId, st);

    final history = [
      for (final run in all)
        if (_matchesFilter(run, st.filter) &&
            (needle.isEmpty ||
                (byId[run.serverId]?.name.toLowerCase().contains(needle) ??
                    false)))
          run,
    ];

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(SideBarActions.height),
        child: WindowControlsInset(
          safeArea: true,
          child: SideBarActions(
            search: _search,
            searchHint: libL10n.server,
            actions: [
              BarAction(
                icon: Icons.search,
                label: libL10n.search,
                onTap: _search.start,
              ),
              if (canCompare && !inSheet)
                BarAction(
                  icon: Icons.compare_arrows,
                  label: l10n.benchmarkCompare,
                  onTap: () => _openCompare(split: split),
                ),
              if (servers.isNotEmpty && !inSheet)
                BarAction(
                  icon: Icons.play_arrow,
                  label: l10n.benchmark,
                  onTap: () => _pickServer(split, selectedId),
                ),
            ],
          ),
        ),
      ),
      body: servers.isEmpty
          ? _centered(l10n.benchmarkNoServers)
          : Column(
              children: [
                if (all.isNotEmpty) _buildFilterBar(all.length, st.filter),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    children: [
                      if (history.isEmpty)
                        _centered(
                          needle.isEmpty && st.filter == _HistoryFilter.all
                              ? l10n.benchmarkNoRuns
                              : libL10n.empty,
                        )
                      else
                        for (final run in history)
                          BenchmarkHistoryTile(
                            run: run,
                            serverName: byId[run.serverId]?.name,
                            selected:
                                split &&
                                st.comparingIds == null &&
                                st.viewingRunId == run.id,
                            onTap: () => _openRun(run, split, inSheet: inSheet),
                            onCompare: canCompare
                                ? () => _openCompare(
                                    split: split,
                                    inSheet: inSheet,
                                    primary: run,
                                  )
                                : null,
                            onDelete: () => _onDelete(run, selectedId),
                          ),
                      UIs.height13,
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterBar(int totalCount, _HistoryFilter filter) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 5, 13, 3),
      child: SegmentedTabs<_HistoryFilter>(
        expand: true,
        selected: filter,
        segments: [
          SegmentedTab(
            value: _HistoryFilter.all,
            icon: Icons.list_rounded,
            label: '${libL10n.all} ($totalCount)',
          ),
          SegmentedTab(
            value: _HistoryFilter.completed,
            icon: Icons.check_circle_outline,
            label: libL10n.success,
          ),
          SegmentedTab(
            value: _HistoryFilter.issues,
            icon: Icons.error_outline,
            label: l10n.benchmarkFilterIssues,
          ),
        ],
        onSelected: _notifier.setFilter,
      ),
    );
  }

  bool _matchesFilter(BenchmarkRun run, _HistoryFilter filter) =>
      switch (filter) {
        _HistoryFilter.all => true,
        _HistoryFilter.completed => run.status == BenchmarkStatus.completed,
        _HistoryFilter.issues =>
          run.status == BenchmarkStatus.failed ||
              run.status == BenchmarkStatus.cancelled,
      };

  Widget _centered(String text) {
    return Padding(
      padding: const EdgeInsets.all(27),
      child: Text(text, style: UIs.textGrey, textAlign: TextAlign.center),
    );
  }

  Widget _buildDetail(
    _BenchmarkTabState st,
    Map<String, Spi> byId,
    Spi? selected,
    String? selectedId,
  ) {
    if (st.comparingIds case final pair?) {
      final runA = st.history.firstWhereOrNull((r) => r.id == pair.$1);
      final runB = st.history.firstWhereOrNull((r) => r.id == pair.$2);
      if (runA != null && runB != null) {
        return BenchmarkComparePage(
          args: BenchmarkCompareArgs(initialA: runA, initialB: runB),
          onChanged: _notifier.setComparing,
        );
      }
    }
    if (st.viewingRunId case final id?) {
      final run = st.history.firstWhereOrNull((run) => run.id == id);
      if (run != null) {
        final canCompare = st.comparableRuns.length >= 2;
        return BenchmarkResultPage(
          args: run,
          serverName: byId[run.serverId]?.name,
          showCompare: canCompare,
          onCompare: (r) => _openCompare(split: true, primary: r),
          onRerun: (r) => _rerun(r, selectedId),
        );
      }
    }
    final spi = selected;
    if (spi == null) return const EmptyPane(icon: Icons.speed_outlined);
    return BenchmarkRunPage(
      key: ValueKey(spi.id),
      args: SpiRequiredArgs(spi),
      seedOptions: st.seedOptions,
      onStarted: _notifier.clearSeedOptions,
      onPickServer: () => _pickServer(true, selectedId),
      inPane: true,
    );
  }
}

// --- Actions ---

extension _Actions on _BenchmarkTabPageState {
  Future<void> _pickServer(bool split, String? selectedId) async {
    final spi = await pickServer(
      context,
      selectedId: selectedId,
      trailingOf: (spi) => _st.running.contains(spi.id)
          ? const Icon(Icons.timelapse, size: 17)
          : null,
    );
    if (spi == null || !mounted) return;
    _notifier.selectServer(spi.id);
  }

  Future<void> _showHistorySheet(List<Spi> servers) async {
    await showResizableSheet<void>(
      context,
      builder: (_) => _buildList(servers, false, inSheet: true),
    );
  }

  Future<void> _openRun(
    BenchmarkRun run,
    bool split, {
    bool inSheet = false,
  }) async {
    if (split) {
      _notifier.viewRun(run.id);
      return;
    }
    if (inSheet) context.popSheet();
    final rerunOptions = await BenchmarkResultPage.route.go(context, run);
    if (rerunOptions != null && mounted) {
      final byId = _byId;
      final selectedId = _st.selectedId ?? byId.keys.firstOrNull;
      _rerun(run, selectedId, options: rerunOptions);
    }
  }

  Future<void> _openCompare({
    required bool split,
    bool inSheet = false,
    BenchmarkRun? primary,
  }) async {
    final comparable = _st.comparableRuns;
    if (comparable.length < 2) {
      Toast.show(l10n.benchmarkNoComparable);
      return;
    }
    final runA = primary ?? comparable.first;
    final others = [
      for (final r in comparable)
        if (r.id != runA.id) r,
    ];
    if (others.isEmpty) return;

    BenchmarkRun? runB;
    if (primary == null || others.length == 1) {
      if (inSheet) context.popSheet();
      runB = others.first;
    } else {
      // Push picker as the next page on SheetStack so cancelling returns to the
      // history list rather than tearing down both sheets.
      runB = await showBenchmarkRunPickerSheet(
        context,
        runs: others,
        serverNames: _serverNames,
      );
      if (runB == null || !mounted) return;
      if (inSheet) context.popSheet();
    }

    if (split) {
      _notifier.setComparing(runA.id, runB.id);
      return;
    }
    unawaited(
      BenchmarkComparePage.route.go(
        context,
        BenchmarkCompareArgs(initialA: runA, initialB: runB),
      ),
    );
  }

  void _rerun(BenchmarkRun run, String? currentSelectedId, {YabsOptions? options}) {
    final targetId = _byId.containsKey(run.serverId)
        ? run.serverId
        : currentSelectedId;
    _notifier.rerun(targetId: targetId, options: options ?? run.options);
  }

  Future<void> _onDelete(BenchmarkRun run, String? currentSelectedId) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.benchmarkDeleteConfirm),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    if (run.serverId == currentSelectedId) {
      ref.read(benchmarkProvider(run.serverId).notifier).remove(run.id);
    } else {
      Stores.benchmark.remove(run.id);
    }
    _notifier.onRunDeleted(run.id);
  }
}
