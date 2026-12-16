import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/refresh_interval.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/admin/proc.dart';
import 'package:server_box/data/model/admin/proc_kill.dart';
import 'package:server_box/data/model/app/scripts/shell_func.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/widget/actions_sink.dart';
import 'package:server_box/view/widget/search_pill.dart';

/// Below this the table gives way to one stacked row per process: the fixed
/// columns would leave the command nothing to be read in.
const _kWideWidth = 700.0;
const _kRssWidth = 840.0;
const _kIoWidth = 1100.0;

const _kPad = 13.0;
const _kGap = 13.0;
const _kColPid = 76.0;
const _kColUser = 100.0;
const _kColCpu = 92.0;
const _kColMem = 80.0;
const _kColRss = 96.0;
const _kColIo = 88.0;
const _kColAction = 34.0;

/// The CPU series colour, so a bar here and the line on the detail page read
/// as the same quantity. See [ChartPalette].
Color get _kCpuColor => ChartPalette.cpu;

const _processCommandTimeout = Duration(seconds: 30);

class ProcessPage extends ConsumerStatefulWidget {
  final SpiRequiredArgs args;

  /// Where the bar's buttons go when a host draws the bar — a workspace pane.
  /// Null draws the page's own.
  final ActionsSink? actionsSink;

  const ProcessPage({super.key, required this.args, this.actionsSink});

  @override
  ConsumerState<ProcessPage> createState() => _ProcessPageState();

  static const route = AppRouteArg(page: ProcessPage.new, path: '/process');
}

const _unset = Object();

final class _ProcessUiState {
  const _ProcessUiState({
    this.result = ProcTable.empty,
    this.loadErrorMessage,
    this.hasLoaded = false,
    this.isRefreshing = false,
    this.procSortMode = ProcSortMode.cpu,
    this.sortAscending = false,
    this.query = '',
    this.showKernelThreads = false,
    this.expanded,
  });

  final PsView result;
  final String? loadErrorMessage;
  final bool hasLoaded;
  final bool isRefreshing;
  final ProcSortMode procSortMode;
  final bool sortAscending;
  final String query;
  final bool showKernelThreads;
  final ProcRow? expanded;

  _ProcessUiState copyWith({
    PsView? result,
    Object? loadErrorMessage = _unset,
    bool? hasLoaded,
    bool? isRefreshing,
    ProcSortMode? procSortMode,
    bool? sortAscending,
    String? query,
    bool? showKernelThreads,
    Object? expanded = _unset,
  }) {
    return _ProcessUiState(
      result: result ?? this.result,
      loadErrorMessage: identical(loadErrorMessage, _unset)
          ? this.loadErrorMessage
          : loadErrorMessage as String?,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      procSortMode: procSortMode ?? this.procSortMode,
      sortAscending: sortAscending ?? this.sortAscending,
      query: query ?? this.query,
      showKernelThreads: showKernelThreads ?? this.showKernelThreads,
      expanded: identical(expanded, _unset)
          ? this.expanded
          : expanded as ProcRow?,
    );
  }
}

final _processUiProvider = NotifierProvider.autoDispose
    .family<_ProcessUiNotifier, _ProcessUiState, Object>(
      _ProcessUiNotifier.new,
    );

final class _ProcessUiNotifier extends Notifier<_ProcessUiState> {
  _ProcessUiNotifier(Object _);

  @override
  _ProcessUiState build() => const _ProcessUiState();

  void setRefreshing(bool value) {
    if (!ref.mounted || state.isRefreshing == value) return;
    state = state.copyWith(isRefreshing: value);
  }

  void setLoadError(String message) {
    if (!ref.mounted) return;
    state = state.copyWith(
      result: ProcTable.empty,
      loadErrorMessage: message,
      hasLoaded: true,
    );
  }

  void setParseFailed(PsView failed) {
    if (!ref.mounted) return;
    state = state.copyWith(
      result: failed,
      loadErrorMessage: null,
      hasLoaded: true,
    );
  }

  void setParsed(PsView parsed) {
    if (!ref.mounted) return;
    state = state.copyWith(
      result: parsed,
      procSortMode: parsed.sort,
      sortAscending: parsed.ascending,
      loadErrorMessage: null,
      hasLoaded: true,
    );
  }

  void setSorted(PsView sorted) {
    if (!ref.mounted) return;
    state = state.copyWith(
      result: sorted,
      procSortMode: sorted.sort,
      sortAscending: sorted.ascending,
    );
  }

  void setQuery(String value) => state = state.copyWith(query: value);

  void setShowKernelThreads(bool value) =>
      state = state.copyWith(showKernelThreads: value);

  void toggleKernelThreads() =>
      state = state.copyWith(showKernelThreads: !state.showKernelThreads);

  void setExpanded(ProcRow? row) => state = state.copyWith(expanded: row);
}

class _ProcessPageState extends ConsumerState<ProcessPage>
    with WidgetsBindingObserver {
  final _stateKey = Object();
  Timer? _timer;
  Completer<void>? _refreshCompleter;
  final _searchCtrl = TextEditingController();
  PsView? _lastValidResult;
  List<ProcRow>? _kernelCountProcs;
  int _cachedKernelCount = 0;
  List<ProcRow>? _visibleSourceProcs;
  String? _visibleQuery;
  bool? _visibleShowKernel;
  List<ProcRow> _cachedVisibleProcs = const [];

  late final _provider = serverProvider(widget.args.spi.id);

  _ProcessUiNotifier get _uiNotifier =>
      ref.read(_processUiProvider(_stateKey).notifier);

  _ProcessUiState get _ui => ref.read(_processUiProvider(_stateKey));

  @override
  void dispose() {
    _timer?.cancel();
    _searchCtrl.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_refresh);
    _startRefreshTimer();
  }

  void _startRefreshTimer() {
    _timer?.cancel();
    final duration = serverStatusRefreshInterval();
    if (duration != null) {
      _timer = Timer.periodic(duration, (_) => _refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    switch (state) {
      case AppLifecycleState.resumed:
        _startRefreshTimer();
        _refresh();
        break;
      case AppLifecycleState.paused:
        _timer?.cancel();
        _timer = null;
        break;
      default:
        break;
    }
  }

  Future<void> _refresh({bool userTriggered = false}) async {
    if (!mounted) return;
    if (_ui.isRefreshing) {
      await _refreshCompleter?.future;
      return;
    }
    final refreshCompleter = Completer<void>();
    _refreshCompleter = refreshCompleter;
    _uiNotifier.setRefreshing(true);
    // Taken for this sample only: a refresh that ends without a valid table
    // leaves no baseline, so the next rate never averages over the gap.
    final previous = _lastValidResult;
    _lastValidResult = null;
    try {
      final serverState = ref.read(_provider);
      final systemType = serverState.status.system;
      if (!_canRunProcessCmd(serverState)) {
        _uiNotifier.setLoadError(libL10n.disconnected);
        if (userTriggered && mounted) {
          Toast.show(libL10n.disconnected);
        }
        return;
      }
      final exec = await ref.read(_provider.notifier).ensureScriptExec();
      final result = (await exec
              .run(
                ShellFunc.process.exec(
                  serverState.spi.id,
                  systemType: systemType,
                  customDir: serverState.spi.custom?.scriptDir,
                ),
              )
              .timeout(_processCommandTimeout))
          .combined;
      if (!mounted) return;
      if (result.trim().isEmpty) {
        _uiNotifier.setLoadError(libL10n.empty);
        if (userTriggered) Toast.show(libL10n.empty);
        return;
      }

      final uiBeforeParse = _ui;
      final parsed = await ProcTable.parse(
        result,
        systemType,
        sort: uiBeforeParse.procSortMode,
        ascending: uiBeforeParse.sortAscending,
        previous: previous,
      );
      if (!mounted) return;
      if (parsed.issue != null) {
        _uiNotifier.setParseFailed(ProcTable.failed(parsed.issue));
        return;
      }
      // The order the table could answer: the one asked for, or the one
      // it fell back to.
      _lastValidResult = parsed;
      _uiNotifier.setParsed(parsed);
    } on TimeoutException catch (e, s) {
      Loggers.app.warning('Process page command timed out', e, s);
      if (mounted && (userTriggered || !_ui.hasLoaded)) {
        Toast.error(libL10n.error);
      }
      if (mounted) _uiNotifier.setLoadError(libL10n.error);
    } catch (e, s) {
      Loggers.app.warning('Process page refresh failed', e, s);
      if (mounted && (userTriggered || !_ui.hasLoaded)) {
        Toast.error(libL10n.error);
      }
      if (mounted) _uiNotifier.setLoadError(libL10n.error);
    } finally {
      if (mounted) _uiNotifier.setRefreshing(false);
      if (!refreshCompleter.isCompleted) refreshCompleter.complete();
      if (identical(_refreshCompleter, refreshCompleter)) {
        _refreshCompleter = null;
      }
    }
  }

  Future<void> _selectSort(ProcSortMode mode) async {
    final current = _ui;
    if (!current.result.sorts.contains(mode)) return;
    final system = ref.read(_provider).status.system;
    // The same order again turns it round; another starts at its own default.
    final ascending = current.procSortMode == mode
        ? !current.sortAscending
        : null;
    final source = current.result;
    final sorted = await source.sortedBy(system, mode, ascending: ascending);
    // A refresh that landed meanwhile already holds the newer table.
    if (!mounted || !identical(_ui.result, source)) return;
    _uiNotifier.setSorted(sorted);
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_processUiProvider(_stateKey));
    final system = ref.watch(_provider.select((s) => s.status.system));
    final barActions = _barActions(ui);
    final sink = widget.actionsSink;
    sink?.publish(this, barActions);
    return Scaffold(
      appBar: sink != null
          ? null
          : CustomAppBar(
              title: TwoLineText(
                up: libL10n.process,
                down: widget.args.spi.name,
              ),
              actions: [for (final a in barActions) a.button()],
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _ProcessLayout.fromWidth(
            constraints.maxWidth,
            ui.result.columns,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              layout.wide ? _buildWideToolbar(ui) : _buildNarrowToolbar(ui),
              Divider(height: 1, color: Hairline.color(context)),
              Expanded(child: _buildContent(ui, layout, system)),
            ],
          );
        },
      ),
    );
  }

  String _parseFailureMessage(PsParseFailure failure) => switch (failure) {
    PsParseFailure.unsupportedOutput =>
      context.l10n.processParseUnsupportedOutput,
    PsParseFailure.invalidRows => context.l10n.processParseInvalidRows,
    PsParseFailure.invalidWindowsJson =>
      context.l10n.processParseInvalidWindowsJson,
    PsParseFailure.invalidWindowsRows =>
      context.l10n.processParseInvalidWindowsRows,
  };
}

// --- Widget builders ---

extension _ProcessPageWidgets on _ProcessPageState {
  List<BarAction> _barActions(_ProcessUiState ui) {
    final parseIssue = ui.result.issue;
    return [
      if (parseIssue != null)
        BarAction(
          icon: Icons.error_outline,
          label: _parseFailureMessage(parseIssue.failure),
          onTap: () => context.showSheet(
            title: libL10n.error,
            child: Text(_parseFailureMessage(parseIssue.failure)),
            actions: [
              Btn.text(
                onTap: () => Pfs.copy(parseIssue.diagnostics),
                text: libL10n.copy,
              ),
            ],
          ),
        ),
      BarAction(
        icon: Icons.refresh,
        label: libL10n.refresh,
        loading: ui.isRefreshing,
        onTap: () => _refresh(userTriggered: true),
      ),
    ];
  }

  /// Search, the machine's load, how many processes, and the kernel-thread
  /// switch, on one line. Each keeps its own width: shrunk to share the line
  /// they wrapped inside themselves and the bar grew a second row.
  Widget _buildWideToolbar(_ProcessUiState ui) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad, vertical: 9),
      child: Row(
        children: [
          SizedBox(width: 260, child: _searchPill()),
          const SizedBox(width: 17),
          // One flexible child for the whole middle: a `Flexible` load beside
          // a `Spacer` split the free space between them, and what the load
          // did not use was left after the switch, not before it.
          Expanded(
            child: Row(
              children: [
                if (_loadText(ui) case final load?) ...[
                  Flexible(child: load),
                  const SizedBox(width: 13),
                ],
                Text(_countText(ui), maxLines: 1, style: _metaStyle),
              ],
            ),
          ),
          ?_buildKernelSwitch(ui, shrinkLabel: false),
        ],
      ),
    );
  }

  Widget _buildNarrowToolbar(_ProcessUiState ui) {
    final load = _loadText(ui);
    final kernelSwitch = _buildKernelSwitch(ui, shrinkLabel: true);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_kPad, 7, _kPad, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _searchPill(),
          const SizedBox(height: 9),
          Row(
            children: [
              if (load != null) Expanded(child: load) else const Spacer(),
              Text(_countText(ui), maxLines: 1, style: _metaStyle),
            ],
          ),
          if (ui.result.procs.isNotEmpty) ...[
            const SizedBox(height: 9),
            _buildSortChips(ui),
          ],
          if (kernelSwitch != null) ...[
            const SizedBox(height: 5),
            // At the end, as in the wide bar.
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: kernelSwitch,
            ),
          ],
        ],
      ),
    );
  }

  /// `load 1.42 · 0.98 · 0.71`, the minute figure in bold: the other two say
  /// whether it is rising.
  Widget? _loadText(_ProcessUiState ui) {
    final load = ui.result.load;
    if (load == null) return null;
    String fmt(double value) => value.toStringAsFixed(2);
    return Text.rich(
      TextSpan(
        style: _metaStyle,
        children: [
          const TextSpan(text: 'load '),
          TextSpan(
            text: fmt(load.one),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          TextSpan(text: ' · ${fmt(load.five)} · ${fmt(load.fifteen)}'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _countText(_ProcessUiState ui) {
    final shown =
        ui.result.procs.length - (ui.showKernelThreads ? 0 : _kernelCount(ui));
    return context.l10n.processCount(shown);
  }

  /// Null where there is nothing to hide: every machine that is not Linux, and
  /// a Linux container, whose PID namespace has no kernel threads in it.
  /// [shrinkLabel] when the switch has a line of its own: the wide bar's row
  /// lays it out unbounded, where a flexible child is an error.
  Widget? _buildKernelSwitch(
    _ProcessUiState ui, {
    required bool shrinkLabel,
  }) {
    final count = _kernelCount(ui);
    if (count == 0) return null;
    final label = Text(
      context.l10n.processShowKernelThreads(count),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _metaStyle,
    );
    final toggle = SwitchX(
      value: ui.showKernelThreads,
      onChanged: _uiNotifier.setShowKernelThreads,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: _uiNotifier.toggleKernelThreads,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shrinkLabel) Flexible(child: label) else label,
          const SizedBox(width: 7),
          toggle,
        ],
      ),
    );
  }

  /// The four orders worth one tap; the rest are behind the menu at the end,
  /// which also stays put when a chip is not offered.
  Widget _buildSortChips(_ProcessUiState ui) {
    const primary = [
      ProcSortMode.cpu,
      ProcSortMode.mem,
      ProcSortMode.rss,
      ProcSortMode.pid,
    ];
    final chips = primary.where(ui.result.sorts.contains).toList();
    final more = ProcSortMode.values
        .where((mode) => !primary.contains(mode))
        .where(ui.result.sorts.contains)
        .toList();
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final mode in chips) ...[
                  _SortChip(
                    label: _sortLabel(mode),
                    active: ui.procSortMode == mode,
                    ascending: ui.sortAscending,
                    onTap: () => _selectSort(mode),
                  ),
                  const SizedBox(width: 7),
                ],
                if (more.contains(ui.procSortMode))
                  _SortChip(
                    label: _sortLabel(ui.procSortMode),
                    active: true,
                    ascending: ui.sortAscending,
                    onTap: () => _selectSort(ui.procSortMode),
                  ),
              ],
            ),
          ),
        ),
        if (more.isNotEmpty)
          ContextMenuButton(
            tooltip: libL10n.sort,
            actions: () => [
              for (final mode in more)
                ContextMenuAction(
                  text: _sortLabel(mode),
                  checked: mode == ui.procSortMode,
                  onTap: () => _selectSort(mode),
                ),
            ],
            child: const Padding(
              padding: EdgeInsets.all(7),
              child: Icon(Icons.filter_list, size: 18),
            ),
          ),
      ],
    );
  }

  Widget _buildContent(
    _ProcessUiState ui,
    _ProcessLayout layout,
    SystemType system,
  ) {
    if (!ui.hasLoaded && ui.result.procs.isEmpty) return UIs.centerLoading;
    final procs = _visibleProcs(ui);
    if (procs.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _refresh(userTriggered: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: CenterGreyTitle(
                ui.result.procs.isEmpty
                    ? (ui.loadErrorMessage ?? libL10n.empty)
                    : libL10n.empty,
              ).paddingSymmetric(horizontal: _kPad),
            ),
          ],
        ),
      );
    }

    final list = RefreshIndicator(
      onRefresh: () => _refresh(userTriggered: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 40),
        itemCount: procs.length,
        itemBuilder: (_, index) {
          final row = procs[index];
          return layout.wide
              ? _buildWideRow(ui, row, layout, system)
              : _buildNarrowRow(ui, row, system);
        },
      ),
    );
    if (!layout.wide) return list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(ui, layout),
        Expanded(child: list),
      ],
    );
  }

  Widget _buildHeader(_ProcessUiState ui, _ProcessLayout layout) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(String label, ProcSortMode mode, {bool end = false}) =>
        _SortHeader(
          label: label,
          active: ui.procSortMode == mode,
          ascending: ui.sortAscending,
          alignEnd: end,
          onTap: ui.result.sorts.contains(mode)
              ? () => _selectSort(mode)
              : null,
        );
    return ColoredBox(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _kPad, vertical: 3),
        child: _tableLine(
          layout,
          pid: cell('PID', ProcSortMode.pid),
          name: cell(libL10n.name, ProcSortMode.name),
          user: cell(libL10n.user, ProcSortMode.user),
          cpu: cell('CPU', ProcSortMode.cpu, end: true),
          mem: cell('MEM', ProcSortMode.mem, end: true),
          rss: cell('RSS', ProcSortMode.rss, end: true),
          read: cell('R/s', ProcSortMode.read, end: true),
          write: cell('W/s', ProcSortMode.write, end: true),
          action: const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _tableLine(
    _ProcessLayout layout, {
    required Widget pid,
    required Widget name,
    required Widget user,
    required Widget cpu,
    required Widget mem,
    required Widget rss,
    required Widget read,
    required Widget write,
    required Widget action,
  }) {
    Widget fixed(double width, Widget child) => Padding(
      padding: const EdgeInsets.only(left: _kGap),
      child: SizedBox(width: width, child: child),
    );
    return Row(
      children: [
        SizedBox(width: _kColPid, child: pid),
        const SizedBox(width: _kGap),
        Expanded(child: name),
        if (layout.showUser) fixed(_kColUser, user),
        if (layout.showCpu) fixed(_kColCpu, cpu),
        if (layout.showMem) fixed(_kColMem, mem),
        if (layout.showRss) fixed(_kColRss, rss),
        if (layout.showRead) fixed(_kColIo, read),
        if (layout.showWrite) fixed(_kColIo, write),
        fixed(_kColAction, action),
      ],
    );
  }

  Widget _buildWideRow(
    _ProcessUiState ui,
    ProcRow row,
    _ProcessLayout layout,
    SystemType system,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final expanded = _isExpanded(ui, row);
    final canStop = row.killable && ui.result.signals.isNotEmpty;
    final dim = TextStyle(color: scheme.onSurfaceVariant);
    Widget end(String text, {TextStyle? style}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: const TextStyle(
        fontSize: 13,
        fontFeatures: [FontFeature.tabularFigures()],
      ).merge(style),
    );

    final line = Hover(
      builder: (hovered) => Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _kPad,
              vertical: 7,
            ),
            child: _tableLine(
              layout,
              pid: Text('${row.proc.pid}', style: _monoStyle(13)),
              name: Text(
                row.proc.command.isEmpty ? '—' : row.proc.command,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _monoStyle(13).copyWith(
                  color: row.isKernelThread ? scheme.onSurfaceVariant : null,
                ),
              ),
              user: Text(
                row.proc.user ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
              cpu: _CpuCell(percent: row.proc.cpu),
              mem: end(
                _formatPercent(row.proc.mem),
                style: _isIdle(row.proc.mem) ? dim : null,
              ),
              rss: end(_formatRss(row)),
              read: end(_formatNullableSpeed(row.proc.readSpeed)),
              write: end(_formatNullableSpeed(row.proc.writeSpeed)),
              action: expanded
                  ? Icon(
                      Icons.expand_less,
                      size: 18,
                      color: UIs.textGrey.color,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          // Over the action column rather than in it: the button is taller
          // than the text, and the hovered row grew to hold it. Here it has
          // the row's full height, padding included.
          if (hovered && canStop && !expanded)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: _kPad,
              width: _kColAction,
              child: Center(
                child: Btn.icon(
                  text: '${libL10n.stop} (SIGTERM)',
                  icon: Icon(
                    Icons.stop_circle_outlined,
                    size: 18,
                    color: scheme.error,
                  ),
                  onTap: () =>
                      _confirmKill(row, system, _defaultSignal(ui)),
                ),
              ),
            ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: expanded ? scheme.surfaceContainerLow : null,
        border: Border(bottom: BorderSide(color: Hairline.color(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(onTap: () => _toggleExpanded(row), child: line),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                _kPad + _kColPid + _kGap,
                2,
                _kPad,
                13,
              ),
              child: _buildDetail(ui, row, system, wide: true),
            ),
        ],
      ),
    );
  }

  /// Name and CPU on the first line, where the eye runs down the page; PID,
  /// user, memory and RSS under them. Behind both, a bar as wide as the CPU
  /// share, which is what makes a busy row findable before any number is read.
  Widget _buildNarrowRow(
    _ProcessUiState ui,
    ProcRow row,
    SystemType system,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final expanded = _isExpanded(ui, row);
    final share = ((row.proc.cpu ?? 0) / 100).clamp(0.0, 1.0);
    final barColor = _kCpuColor.withValues(alpha: 0.2);
    final secondary = [
      if (row.proc.mem != null) _formatPercent(row.proc.mem),
      if (row.rssKb != null) _formatRss(row),
    ].join(' · ');

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kPad, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _monoStyle(14).copyWith(
                    fontWeight: FontWeight.w500,
                    color: row.isKernelThread
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                row.proc.cpu == null ? '' : _formatPercent(row.proc.cpu),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  ['${row.proc.pid}', ?row.proc.user].join('   '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Text(
                secondary,
                style: UIs.text12Grey.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: expanded ? scheme.surfaceContainerLow : null,
        border: Border(bottom: BorderSide(color: Hairline.color(context))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _toggleExpanded(row),
            child: expanded || share <= 0
                ? content
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [barColor, barColor, Colors.transparent],
                        stops: [0, share, share],
                      ),
                    ),
                    child: content,
                  ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(_kPad, 0, _kPad, 13),
              child: _buildDetail(ui, row, system, wide: false),
            ),
        ],
      ),
    );
  }

  /// The whole command line, what the row had no room for, and the actions.
  ///
  /// Stopping is offered here and on a hovered row, not on every row: a red
  /// button on each of a hundred lines was the loudest thing on the page and
  /// one slip from stopping the wrong process.
  Widget _buildDetail(
    _ProcessUiState ui,
    ProcRow row,
    SystemType system, {
    required bool wide,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final meta = <(String, String)>[
      if (row.proc.ppid case final ppid?) ('PPID', '$ppid'),
      if (row.proc.elapsedSeconds case final seconds?)
        (
          context.l10n.processStarted,
          DateTime.now().subtract(Duration(seconds: seconds)).simple(),
        ),
      if (row.proc.threads case final threads?) (context.l10n.processThreads, '$threads'),
      if (row.proc.nice case final nice?) ('nice', '$nice'),
      if (row.proc.stat case final stat? when stat.isNotEmpty)
        (context.l10n.status, _stateLabel(stat)),
      if (row.proc.time case final time? when time.isNotEmpty) ('TIME', time),
      if (row.proc.vsz != null) ('VSZ', _formatVsz(row)),
      if (row.proc.tty case final tty? when tty != '?' && tty != '??')
        ('TTY', tty),
      if (!wide && row.proc.readSpeed != null)
        ('R/s', _formatNullableSpeed(row.proc.readSpeed)),
      if (!wide && row.proc.writeSpeed != null)
        ('W/s', _formatNullableSpeed(row.proc.writeSpeed)),
    ];
    final signals = row.killable ? ui.result.signals : const <ProcSignal>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(7),
          ),
          child: SelectableText(
            row.proc.command.isEmpty ? '—' : row.proc.command,
            style: _monoStyle(12).copyWith(
              color: scheme.onSurface,
              height: 1.5,
            ),
          ),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 9),
          Wrap(
            spacing: 17,
            runSpacing: 4,
            children: [
              for (final (label, value) in meta)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$label '),
                      TextSpan(
                        text: value,
                        style: TextStyle(color: scheme.onSurface),
                      ),
                    ],
                  ),
                  style: UIs.text12Grey.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 9),
        Wrap(
          spacing: 9,
          runSpacing: 7,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => Pfs.copy(row.proc.command),
              icon: const Icon(Icons.content_copy, size: 15),
              label: Text(libL10n.copy),
            ),
            for (final signal in signals)
              _buildStopButton(ui, row, system, signal, wide: wide),
          ],
        ),
      ],
    );
  }

  Widget _buildStopButton(
    _ProcessUiState ui,
    ProcRow row,
    SystemType system,
    ProcSignal signal, {
    required bool wide,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final label = _signalLabel(signal, system, withName: wide);
    final polite = signal == ProcSignal.term || system == SystemType.windows;
    final onPressed = ui.isRefreshing
        ? null
        : () => _confirmKill(row, system, signal);
    if (!polite) {
      return Btn.text(
        onTap: onPressed,
        textStyle: onPressed == null
            ? null
            : TextStyle(color: scheme.onSurfaceVariant),
        text: label,
      );
    }
    if (wide) {
      return Btn.row(
        mainAxisSize: MainAxisSize.min,
        onTap: onPressed,
        icon: Icon(Icons.stop_circle_outlined, size: 17, color: scheme.error),
        text: label,
        textStyle: TextStyle(color: scheme.error),
      );
    }
    return FilledButton.tonalIcon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: scheme.errorContainer,
        foregroundColor: scheme.onErrorContainer,
      ),
      icon: const Icon(Icons.stop_circle_outlined, size: 17),
      label: Text(label),
    );
  }

  TextStyle _monoStyle(double size) => TextStyle(
    fontFamily: 'monospace',
    fontSize: size,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get _metaStyle => TextStyle(
    fontSize: 12,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

// --- Utils ---

extension _ProcessPageUtils on _ProcessPageState {
  int _kernelCount(_ProcessUiState ui) {
    final procs = ui.result.procs;
    if (identical(_kernelCountProcs, procs)) return _cachedKernelCount;
    var count = 0;
    for (final p in procs) {
      if (p.isKernelThread) count++;
    }
    _kernelCountProcs = procs;
    return _cachedKernelCount = count;
  }

  List<ProcRow> _visibleProcs(_ProcessUiState ui) {
    final procs = ui.result.procs;
    if (identical(_visibleSourceProcs, procs) &&
        _visibleQuery == ui.query &&
        _visibleShowKernel == ui.showKernelThreads) {
      return _cachedVisibleProcs;
    }
    final needle = ui.query.trim().toLowerCase();
    final out = <ProcRow>[];
    for (final row in procs) {
      if (!ui.showKernelThreads && row.isKernelThread) continue;
      if (needle.isEmpty ||
          '${row.proc.pid}' == needle ||
          row.proc.command.toLowerCase().contains(needle) ||
          (row.proc.user?.toLowerCase().contains(needle) ?? false)) {
        out.add(row);
      }
    }
    _visibleSourceProcs = procs;
    _visibleQuery = ui.query;
    _visibleShowKernel = ui.showKernelThreads;
    return _cachedVisibleProcs = out;
  }

  bool _isExpanded(_ProcessUiState ui, ProcRow row) {
    final expanded = ui.expanded;
    return expanded != null && _isSameProcess(expanded, row);
  }

  void _toggleExpanded(ProcRow row) {
    final ui = _ui;
    _uiNotifier.setExpanded(_isExpanded(ui, row) ? null : row);
  }

  String _sortLabel(ProcSortMode mode) => switch (mode) {
    ProcSortMode.cpu => 'CPU',
    ProcSortMode.mem => 'MEM',
    ProcSortMode.rss => 'RSS',
    ProcSortMode.read => 'R/s',
    ProcSortMode.write => 'W/s',
    ProcSortMode.pid => 'PID',
    ProcSortMode.user => libL10n.user,
    ProcSortMode.name => libL10n.name,
  };

  ProcSignal _defaultSignal(_ProcessUiState ui) => ui.result.signals.first;

  /// `Stop (SIGTERM)` and `Force kill (SIGKILL)` where there is room, without
  /// the signal where there is not. On Windows the one stop there is is a
  /// forced one, and it is called that.
  String _signalLabel(
    ProcSignal signal,
    SystemType system, {
    required bool withName,
  }) {
    final force = signal == ProcSignal.kill;
    final label = force ? context.l10n.processForceKill : libL10n.stop;
    if (!withName || system == SystemType.windows) return label;
    return '$label (${force ? 'SIGKILL' : 'SIGTERM'})';
  }

  /// `S (sleeping)`: the letter is what `ps` and `top` print, the word is what
  /// the letter means. ps(1)'s own terms, left untranslated like the letter.
  String _stateLabel(String stat) {
    final word = switch (stat[0]) {
      'R' => 'running',
      'S' => 'sleeping',
      'D' => 'disk sleep',
      'I' => 'idle',
      'T' => 'stopped',
      't' => 'tracing stop',
      'Z' => 'zombie',
      'X' => 'dead',
      'W' => 'paging',
      _ => null,
    };
    return word == null ? stat : '$stat ($word)';
  }

  bool _isIdle(double? percent) => percent == null || percent < 1;

  String _formatPercent(double? value) =>
      value == null ? '—' : '${value.toStringAsFixed(1)}%';

  String _formatRss(ProcRow row) {
    final rssKb = row.rssKb;
    if (rssKb == null) return '—';
    return (rssKb * 1024).bytes2Str;
  }

  /// Busybox prints a large VSZ with a unit suffix (`12m`), which is not a
  /// number of KiB and is shown as it came.
  String _formatVsz(ProcRow row) {
    final raw = row.proc.vsz!;
    final kib = int.tryParse(raw);
    return kib == null ? raw : (kib * 1024).bytes2Str;
  }

  String _formatNullableSpeed(double? bytes) =>
      bytes == null ? '—' : '${bytes.bytes2Str}/s';

  /// Whether the server has answered at all. Not whether a connection is
  /// already open: `ensureExec` opens one when there is none, which is what a
  /// server reached over its monitor agent always needs.
  bool _canRunProcessCmd(ServerState serverState) {
    final conn = serverState.conn;
    return conn == ServerConn.connected || conn == ServerConn.finished;
  }

  bool _isSameProcess(ProcRow expected, ProcRow current) {
    if (expected.proc.pid != current.proc.pid) return false;
    if (expected.proc.startId != null || current.proc.startId != null) {
      return expected.proc.startId != null && expected.proc.startId == current.proc.startId;
    }
    if (expected.proc.start != null || current.proc.start != null) {
      return expected.proc.start != null && expected.proc.start == current.proc.start;
    }
    return expected.proc.command == current.proc.command;
  }
}

// --- Actions ---

extension _ProcessPageActions on _ProcessPageState {
  Future<void> _confirmKill(
    ProcRow row,
    SystemType system,
    ProcSignal signal,
  ) async {
    final action = _signalLabel(signal, system, withName: true);
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('$action ${row.name} (${row.proc.pid})')),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted) return;

    final command = ProcKill.command(row.proc, system, signal);
    if (command == null) {
      Toast.show(libL10n.notAvailable);
      return;
    }
    // POSIX shell syntax, so it is fed to one rather than to whatever the
    // account's login shell happens to be. Windows builds a PowerShell
    // command instead, which has to run as the command.
    final entry = system == SystemType.windows ? null : 'sh';

    var (outcome, _) = await context.showLoadingSheet(
      fn: () => _runKill((exec) => exec.run(command, entry: entry)),
    );
    if (!mounted || outcome == null) return;

    // Someone else's process. Asked again as root, the way a user would with
    // `sudo kill`, rather than reported as a failure they can do nothing about.
    if (outcome == ProcKillOutcome.denied && system != SystemType.windows) {
      outcome = await _killWithSudo(command);
      if (!mounted || outcome == null) return;
    }

    switch (outcome) {
      case ProcKillOutcome.succeeded:
        _uiNotifier.setExpanded(null);
        await _refresh(userTriggered: true);
      case ProcKillOutcome.targetChanged:
        Toast.show(context.l10n.processKillTargetChanged);
        await _refresh(userTriggered: true);
      case ProcKillOutcome.denied:
        Toast.error(libL10n.permissionDenied);
      case ProcKillOutcome.failed:
        Toast.error(libL10n.fail);
    }
  }

  /// Null when the user declined the password prompt.
  Future<ProcKillOutcome?> _killWithSudo(String command) async {
    final spi = widget.args.spi;
    final result = await SudoPassword.retry(
      context,
      spi.id,
      label: SpiRouteQuery.primarySshUserOf(spi),
      attempt: (password) async => (await context.showLoadingSheet(
        fn: () => _runExec(
          (exec) => PrivilegedExec.run(
            exec,
            command,
            isRoot:
                password == null &&
                exec is SshExec &&
                sshClientUsername(exec.client) == 'root',
            password: password,
          ),
        ),
      )).$1,
      rejected: (r) => r.sudoRejected,
    );
    if (!mounted || result == null) return null;
    if (result.sudoRejected) {
      Toast.error(libL10n.permissionDenied);
      return null;
    }
    return ProcKill.outcome(result.stdout);
  }

  Future<ProcKillOutcome> _runKill(
    Future<ExecResult> Function(CommandExec exec) run,
  ) async {
    final result = await _runExec(run);
    return ProcKill.outcome(result.stdout);
  }

  Future<ExecResult> _runExec(
    Future<ExecResult> Function(CommandExec exec) run,
  ) async {
    final exec = await ref.read(_provider.notifier).ensureExec();
    return run(exec).timeout(_processCommandTimeout);
  }
}

class _ProcessLayout {
  const _ProcessLayout({
    required this.wide,
    required this.showUser,
    required this.showCpu,
    required this.showMem,
    required this.showRss,
    required this.showRead,
    required this.showWrite,
  });

  factory _ProcessLayout.fromWidth(
    double width,
    ProcColumns columns,
  ) {
    final wide = width >= _kWideWidth;
    return _ProcessLayout(
      wide: wide,
      showUser: wide && columns.user,
      showCpu: wide && columns.cpu,
      showMem: wide && columns.mem,
      showRss:
          wide &&
          columns.rss &&
          (width >= _kRssWidth ||
              (!columns.user && !columns.mem)),
      showRead: wide && width >= _kIoWidth && columns.read,
      showWrite: wide && width >= _kIoWidth && columns.write,
    );
  }

  final bool wide;
  final bool showUser;
  final bool showCpu;
  final bool showMem;
  final bool showRss;
  final bool showRead;
  final bool showWrite;
}

/// A percentage over a bar as wide as it, right-aligned under its header, in
/// the CPU chart's colour. Below 1% the number is grey: most of a process list
/// is idle, and the few that are not should be the ones that read as text.
class _CpuCell extends StatelessWidget {
  const _CpuCell({required this.percent});

  final double? percent;

  @override
  Widget build(BuildContext context) {
    final value = percent;
    final scheme = Theme.of(context).colorScheme;
    if (value == null) {
      return Text('—', textAlign: TextAlign.end, style: UIs.textGrey);
    }
    final idle = value < 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${value.toStringAsFixed(1)}%',
          maxLines: 1,
          style: TextStyle(
            fontSize: 13,
            fontWeight: idle ? null : FontWeight.w500,
            color: idle ? scheme.onSurfaceVariant : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: (value / 100).clamp(0.0, 1.0),
            minHeight: 3,
            backgroundColor: scheme.surfaceContainerHighest,
            color: _kCpuColor,
          ),
        ),
      ],
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: active ? scheme.primaryContainer : Colors.transparent,
      shape: StadiumBorder(
        side: active
            ? BorderSide.none
            : BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          child: Text(
            active ? '$label ${ascending ? '↑' : '↓'}' : label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w500 : null,
              color: active ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _SortHeader extends StatelessWidget {
  const _SortHeader({
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
    this.alignEnd = false,
  });

  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback? onTap;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = active ? scheme.primary : scheme.onSurfaceVariant;
    final semanticsLabel = active
        ? '$label, ${ascending ? libL10n.ascending : libL10n.descending}'
        : label;
    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      selected: active,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            mainAxisAlignment: alignEnd
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.66,
                    color: color,
                  ),
                ),
              ),
              if (active) ...[
                const SizedBox(width: 2),
                Icon(
                  ascending ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 13,
                  color: color,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

extension on _ProcessPageState {
  Widget _searchPill() => SearchPill(
    controller: _searchCtrl,
    hint: context.l10n.processSearchHint,
    onChanged: _uiNotifier.setQuery,
  );
}
