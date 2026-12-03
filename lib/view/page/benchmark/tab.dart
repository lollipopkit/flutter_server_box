// ignore_for_file: invalid_use_of_protected_member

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
import 'package:server_box/data/store/benchmark.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/benchmark/compare.dart';
import 'package:server_box/view/page/benchmark/history_tile.dart';
import 'package:server_box/view/page/benchmark/result.dart';
import 'package:server_box/view/page/benchmark/run.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/server_picker.dart';

enum _HistoryFilter { all, completed, issues }

/// The benchmark tab: pick a machine, run one, read results, and compare runs
/// across servers.
class BenchmarkTabPage extends ConsumerStatefulWidget {
  const BenchmarkTabPage({super.key});

  @override
  ConsumerState<BenchmarkTabPage> createState() => _BenchmarkTabPageState();
}

class _BenchmarkTabPageState extends ConsumerState<BenchmarkTabPage> {
  /// The machine the right column runs against.
  String? _selectedId;

  /// A past run being read, or null for the selected machine's own column.
  String? _viewingRunId;

  /// Two runs being compared in the right column, or null.
  (String, String)? _comparingIds;

  /// Explicit options seeded by "Re-run" from a past result.
  YabsOptions? _seedOptions;

  /// Active status filter for the history list.
  ///
  /// Held in a [ValueNotifier] so the history sheet (mounted on the root
  /// navigator) rebuilds when a chip is tapped or an item is deleted.
  final _filter = ValueNotifier(_HistoryFilter.all);

  /// Bumped whenever the history list changes, so an open history sheet
  /// redraws after a deletion.
  final _sheetRev = ValueNotifier<int>(0);

  /// The bar's search controller.
  final _search = InlineSearchController();

  late final _listListenable = Listenable.merge([_search, _filter, _sheetRev]);

  /// Redraws the elapsed clock of a run in flight.
  Timer? _tick;

  /// Cached runs list; null means re-read from [BenchmarkStore.all].
  List<BenchmarkRun>? _history;

  /// Which servers had a run in flight when [_history] was last read.
  Set<String> _running = const {};

  /// How many runs there were then. See [BenchmarkStore.listRevision].
  int _total = 0;

  /// Total log length across running runs, so phase pills update as polls land.
  int _runningLogBytes = 0;

  @override
  void initState() {
    super.initState();
    _syncRevision();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    if (!mounted) return;
    final rev = Stores.benchmark.listRevision();
    if (rev.total != _total ||
        !setEquals(rev.running, _running) ||
        rev.runningLogBytes != _runningLogBytes) {
      _total = rev.total;
      _running = rev.running;
      _runningLogBytes = rev.runningLogBytes;
      _history = null;
      _sheetRev.value++;
    } else if (rev.running.isEmpty) {
      return;
    } else {
      _sheetRev.value++;
    }
    setState(() {});
  }

  void _syncRevision() {
    final rev = Stores.benchmark.listRevision();
    _total = rev.total;
    _running = rev.running;
    _runningLogBytes = rev.runningLogBytes;
    _history = null;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _search.dispose();
    _filter.dispose();
    _sheetRev.dispose();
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

  Spi? get _selected {
    final id = _selectedId;
    return id == null ? null : _byId[id];
  }

  List<BenchmarkRun> get _allRuns => _history ??= Stores.benchmark.all();

  List<BenchmarkRun> get _comparableRuns => [
    for (final r in _allRuns)
      if (r.status == BenchmarkStatus.completed && r.result != null) r,
  ];

  String? get _detailId {
    if (_comparingIds case final pair?) return 'compare:${pair.$1}:${pair.$2}';
    return _viewingRunId;
  }

  @override
  Widget build(BuildContext context) {
    final servers = _servers;
    final byId = _byId;
    if (_selectedId == null || !byId.containsKey(_selectedId)) {
      _selectedId = _runningIdAmong(servers) ?? servers.firstOrNull?.id;
    }

    return PaneSettings.listenAll((paneWidth, paneCollapsed) {
      return AdaptivePanes.detail(
        listWidth: paneWidth,
        onListWidthChanged: PaneSettings.saveWidth,
        collapsed: paneCollapsed,
        onCollapsedChanged: PaneSettings.saveCollapsed,
        collapseTooltip: libL10n.fold,
        expandTooltip: libL10n.open,
        detailId: _detailId,
        onCloseDetail: () => setState(() {
          _viewingRunId = null;
          _comparingIds = null;
        }),
        detailBuilder: (_) => _buildDetail(),
        listBuilder: (_, split) =>
            split ? _buildList(servers, true) : _buildSingle(servers),
      );
    });
  }

  String? _runningIdAmong(List<Spi> servers) {
    for (final spi in servers) {
      if (_running.contains(spi.id)) return spi.id;
    }
    return null;
  }
}

// --- Widgets ---

extension _Widgets on _BenchmarkTabPageState {
  Widget _buildList(List<Spi> servers, bool split, {bool inSheet = false}) {
    return ListenBuilder(
      listenable: _listListenable,
      builder: () => _buildListWith(servers, split, inSheet: inSheet),
    );
  }

  Widget _buildSingle(List<Spi> servers) {
    final spi = _selected;
    if (spi == null) return _buildList(servers, false);
    final canCompare = _comparableRuns.length >= 2;
    return BenchmarkRunPage(
      key: ValueKey(spi.id),
      args: SpiRequiredArgs(spi),
      seedOptions: _seedOptions,
      onStarted: _clearSeedOptions,
      appBar: SwitcherBar(
        switcher: SessionSwitcherLabel(
          name: spi.name,
          icon: Icons.dns_outlined,
          onTap: () => _pickServer(false),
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
    bool split, {
    bool inSheet = false,
  }) {
    final byId = _byId;
    final needle = _search.needle;
    final all = _allRuns;
    final canCompare = _comparableRuns.length >= 2;

    final history = [
      for (final run in all)
        if (_matchesFilter(run) &&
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
                  onTap: () => _pickServer(split),
                ),
            ],
          ),
        ),
      ),
      body: servers.isEmpty
          ? _centered(l10n.benchmarkNoServers)
          : Column(
              children: [
                if (all.isNotEmpty) _buildFilterBar(all.length),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    children: [
                      if (history.isEmpty)
                        _centered(
                          needle.isEmpty && _filter.value == _HistoryFilter.all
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
                                _comparingIds == null &&
                                _viewingRunId == run.id,
                            onTap: () => _openRun(run, split, inSheet: inSheet),
                            onCompare: canCompare
                                ? () => _openCompare(
                                    split: split,
                                    inSheet: inSheet,
                                    primary: run,
                                  )
                                : null,
                            onDelete: () => _onDelete(run),
                          ),
                      UIs.height13,
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterBar(int totalCount) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 5, 13, 3),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            _filterChip(
              scheme,
              label: '${libL10n.all} ($totalCount)',
              selected: _filter.value == _HistoryFilter.all,
              onTap: () => _filter.value = _HistoryFilter.all,
            ),
            _filterChip(
              scheme,
              label: libL10n.success,
              selected: _filter.value == _HistoryFilter.completed,
              onTap: () => _filter.value = _HistoryFilter.completed,
            ),
            _filterChip(
              scheme,
              label: l10n.benchmarkFilterIssues,
              selected: _filter.value == _HistoryFilter.issues,
              onTap: () => _filter.value = _HistoryFilter.issues,
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(
    ColorScheme scheme, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected
          ? scheme.secondaryContainer
          : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  bool _matchesFilter(BenchmarkRun run) => switch (_filter.value) {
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

  Widget _buildDetail() {
    if (_comparingIds case final pair?) {
      final runA = _allRuns.firstWhereOrNull((r) => r.id == pair.$1);
      final runB = _allRuns.firstWhereOrNull((r) => r.id == pair.$2);
      if (runA != null && runB != null) {
        return BenchmarkComparePage(
          args: BenchmarkCompareArgs(initialA: runA, initialB: runB),
          onChanged: (aId, bId) =>
              setState(() => _comparingIds = (aId, bId)),
        );
      }
    }
    if (_viewingRunId case final id?) {
      final run = _allRuns.firstWhereOrNull((run) => run.id == id);
      if (run != null) {
        final canCompare = _comparableRuns.length >= 2;
        return BenchmarkResultPage(
          args: run,
          serverName: _byId[run.serverId]?.name,
          showCompare: canCompare,
          onCompare: (r) => _openCompare(split: true, primary: r),
          onRerun: (r) => _rerun(r),
        );
      }
    }
    final spi = _selected;
    if (spi == null) return const EmptyPane(icon: Icons.speed_outlined);
    return BenchmarkRunPage(
      key: ValueKey(spi.id),
      args: SpiRequiredArgs(spi),
      seedOptions: _seedOptions,
      onStarted: _clearSeedOptions,
      inPane: true,
    );
  }
}

// --- Actions ---

extension _Actions on _BenchmarkTabPageState {
  Future<void> _pickServer(bool split) async {
    final spi = await pickServer(
      context,
      selectedId: _selectedId,
      trailingOf: (spi) => _running.contains(spi.id)
          ? const Icon(Icons.timelapse, size: 17)
          : null,
    );
    if (spi == null || !mounted) return;
    setState(() {
      _selectedId = spi.id;
      _viewingRunId = null;
      _comparingIds = null;
      _seedOptions = null;
    });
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
      setState(() {
        _comparingIds = null;
        _viewingRunId = run.id;
      });
      return;
    }
    if (inSheet) context.popSheet();
    final rerunOptions = await BenchmarkResultPage.route.go(context, run);
    if (rerunOptions != null && mounted) {
      _rerun(run, options: rerunOptions);
    }
  }

  Future<void> _openCompare({
    required bool split,
    bool inSheet = false,
    BenchmarkRun? primary,
  }) async {
    final comparable = _comparableRuns;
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
      setState(() {
        _viewingRunId = null;
        _comparingIds = (runA.id, runB!.id);
      });
      return;
    }
    unawaited(
      BenchmarkComparePage.route.go(
        context,
        BenchmarkCompareArgs(initialA: runA, initialB: runB),
      ),
    );
  }

  void _clearSeedOptions() {
    if (_seedOptions != null && mounted) {
      setState(() => _seedOptions = null);
    }
  }

  void _rerun(BenchmarkRun run, {YabsOptions? options}) {
    final targetId = _byId.containsKey(run.serverId)
        ? run.serverId
        : _selectedId;
    setState(() {
      _selectedId = targetId;
      _seedOptions = (targetId != null && _running.contains(targetId))
          ? null
          : (options ?? run.options);
      _viewingRunId = null;
      _comparingIds = null;
    });
  }

  Future<void> _onDelete(BenchmarkRun run) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.benchmarkDeleteConfirm),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    if (run.serverId == _selectedId) {
      ref.read(benchmarkProvider(run.serverId).notifier).remove(run.id);
    } else {
      Stores.benchmark.remove(run.id);
    }
    setState(() {
      _syncRevision();
      _sheetRev.value++;
      if (_viewingRunId == run.id) _viewingRunId = null;
      if (_comparingIds case final pair?
          when pair.$1 == run.id || pair.$2 == run.id) {
        _comparingIds = null;
      }
    });
  }
}
