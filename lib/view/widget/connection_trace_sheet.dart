import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/connections.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/generated/l10n/l10n.dart';

/// One flattened hop row for the waterfall timeline view.
@immutable
final class TraceTimelineRow {
  const TraceTimelineRow({
    required this.attemptIndex,
    required this.routeIndex,
    required this.hop,
    required this.startMs,
    required this.transportMs,
    required this.verifyMs,
    required this.authMs,
  });

  final int attemptIndex;
  final int routeIndex;
  final DialHopTrace hop;
  final int startMs;
  final int transportMs;
  final int verifyMs;
  final int authMs;

  int get totalMs => transportMs + verifyMs + authMs;
}

/// Flattens [trace] into timeline rows preserving parallel (`race`) overlap
/// (including `startOffsetMs`) and sequential (`sequential`) ordering.
({List<TraceTimelineRow> rows, int maxEndMs}) buildTraceTimelineRows(
  DialTrace trace,
) {
  final isRace = trace.mode == DialMode.race;
  final rows = <TraceTimelineRow>[];
  var cursor = 0;
  var maxEnd = math.max(trace.totalDurationMs, 0);

  for (var aIdx = 0; aIdx < trace.attempts.length; aIdx++) {
    final attempt = trace.attempts[aIdx];
    final attemptStart = isRace ? math.max(attempt.startOffsetMs, 0) : cursor;
    var hopCursor = attemptStart;
    for (final hop in attempt.hops) {
      final tMs = math.max(hop.transportMs ?? 0, 0);
      final vMs = math.max(hop.verifyMs ?? 0, 0);
      final aMs = math.max(hop.authMs ?? 0, 0);
      rows.add(
        TraceTimelineRow(
          attemptIndex: aIdx,
          routeIndex: attempt.routeIndex,
          hop: hop,
          startMs: hopCursor,
          transportMs: tMs,
          verifyMs: vMs,
          authMs: aMs,
        ),
      );
      hopCursor += tMs + vMs + aMs;
      if (hopCursor > maxEnd) maxEnd = hopCursor;
    }
    final attemptEnd = math.max<int>(
      attemptStart + math.max<int>(attempt.durationMs, 0),
      hopCursor,
    );
    if (attemptEnd > maxEnd) maxEnd = attemptEnd;
    if (!isRace) {
      cursor = attemptEnd;
    }
  }

  return (rows: rows, maxEndMs: math.max(maxEnd, 1));
}

/// Matches [stat] to the closest in-memory [DialTrace] with the same outcome
/// whose dial start time aligns with [stat.timestamp] (recorded when the
/// connection attempt began), or `null` when none matches.
DialTrace? matchTraceForConnectionStat(
  ConnectionStat stat,
  List<DialTrace> traces,
) {
  final statStartMs = stat.timestamp.toUtc().millisecondsSinceEpoch;
  final statDurationMs = math.max(stat.durationMs, 0);
  final expectSuccess = stat.result.isSuccess;
  DialTrace? best;
  var bestOffset = 0;
  var bestDurDiff = 0;

  for (final trace in traces) {
    if (trace.succeeded != expectSuccess) continue;
    final traceStartMs = trace.timestamp.toUtc().millisecondsSinceEpoch;
    final offsetMs = traceStartMs - statStartMs;
    if (offsetMs < -5000 || offsetMs > statDurationMs + 5000) continue;
    final absOffset = offsetMs.abs();
    final durDiff = (math.max(trace.totalDurationMs, 0) - statDurationMs).abs();
    if (best == null ||
        absOffset < bestOffset ||
        (absOffset == bestOffset && durDiff < bestDurDiff)) {
      best = trace;
      bestOffset = absOffset;
      bestDurDiff = durDiff;
    }
  }
  return best;
}

/// Chooses the default highlighted attempt and hop when opening [trace]: the
/// winning attempt when succeeded, otherwise the first non-cancelled failure.
({int attemptIndex, int hopPosition})? defaultSelectedTraceTarget(
  DialTrace trace,
) {
  if (trace.attempts.isEmpty) return null;
  var targetAttemptIdx = -1;
  if (trace.succeeded) {
    targetAttemptIdx = trace.attempts.indexWhere((a) => a.succeeded);
  }
  if (targetAttemptIdx < 0) {
    targetAttemptIdx = trace.attempts.indexWhere(
      (a) => !a.succeeded && !a.cancelled && !a.verifiedOnly,
    );
  }
  if (targetAttemptIdx < 0) targetAttemptIdx = 0;
  final attempt = trace.attempts[targetAttemptIdx];
  if (attempt.hops.isEmpty) {
    return (attemptIndex: targetAttemptIdx, hopPosition: 0);
  }
  if (attempt.failingHopPosition case final failPos?) {
    if (attempt.hops.any((h) => h.position == failPos)) {
      return (attemptIndex: targetAttemptIdx, hopPosition: failPos);
    }
  }
  final failedHop = attempt.hops
      .where((h) => h.outcome == DialHopOutcome.failed)
      .firstOrNull;
  return (
    attemptIndex: targetAttemptIdx,
    hopPosition: failedHop?.position ?? attempt.hops.last.position,
  );
}

/// Formats a millisecond duration concisely for trace chips and rows.
String formatTraceDuration(int ms) {
  final clamped = math.max(ms, 0);
  if (clamped >= 1000) {
    return '${(clamped / 1000).toStringAsFixed(2)}s';
  }
  return '${clamped}ms';
}

/// Opens a sheet visualizing recent redacted [DialTrace] attempts for
/// [serverId], with a summary fallback when memory traces are absent.
///
/// When [onOpenServer] is provided, tapping the Open action pops the sheet
/// first and runs [onOpenServer] on the caller's still-mounted context so
/// nested pane/tab navigators are preserved.
Future<void> showConnectionTraceSheet(
  BuildContext context, {
  required String serverId,
  required String serverName,
  ConnectionStat? fallbackStat,
  Err? fallbackError,
  DialTrace? preferredTrace,
  DialTraceBuffer? buffer,
  VoidCallback? onOpenServer,
}) async {
  final shouldOpen = await showResizableSheet<bool>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _ConnectionTraceSheet(
      serverId: serverId,
      serverName: serverName,
      fallbackStat: fallbackStat,
      fallbackError: fallbackError,
      preferredTrace: preferredTrace,
      buffer: buffer ?? DialTraceBuffer.shared,
      hasOpenServer: onOpenServer != null,
    ),
  );
  if (shouldOpen == true && context.mounted) {
    onOpenServer?.call();
  }
}

class _ConnectionTraceSheet extends ConsumerStatefulWidget {
  const _ConnectionTraceSheet({
    required this.serverId,
    required this.serverName,
    required this.buffer,
    required this.hasOpenServer,
    this.fallbackStat,
    this.fallbackError,
    this.preferredTrace,
  });

  final String serverId;
  final String serverName;
  final ConnectionStat? fallbackStat;
  final Err? fallbackError;
  final DialTrace? preferredTrace;
  final DialTraceBuffer buffer;
  final bool hasOpenServer;

  @override
  ConsumerState<_ConnectionTraceSheet> createState() =>
      _ConnectionTraceSheetState();
}

class _ConnectionTraceSheetState extends ConsumerState<_ConnectionTraceSheet> {
  List<DialTrace> _traces = const [];
  DialTrace? _selectedTrace;
  DialTrace? _lastNewest;
  int _selectedAttemptIdx = 0;
  int _selectedHopPos = 0;
  bool _showingFallbackForUnmatched = false;
  bool _explicitSelection = false;
  int _lastServerGen = 0;
  int _lastGlobalGen = 0;
  bool _retrying = false;
  late String Function(String raw) _redact;

  @override
  void initState() {
    super.initState();
    widget.buffer.version.addListener(_onBufferChanged);
    _refreshFromBuffer(isInitial: true, initialPreferred: widget.preferredTrace);
  }

  @override
  void didUpdateWidget(covariant _ConnectionTraceSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.buffer != widget.buffer) {
      oldWidget.buffer.version.removeListener(_onBufferChanged);
      widget.buffer.version.addListener(_onBufferChanged);
      _refreshFromBuffer(
        isInitial: true,
        initialPreferred: widget.preferredTrace,
      );
    } else if (oldWidget.serverId != widget.serverId ||
        oldWidget.preferredTrace != widget.preferredTrace ||
        oldWidget.fallbackStat != widget.fallbackStat ||
        oldWidget.fallbackError != widget.fallbackError) {
      _refreshFromBuffer(
        isInitial: true,
        initialPreferred: widget.preferredTrace,
      );
    }
  }

  @override
  void dispose() {
    widget.buffer.version.removeListener(_onBufferChanged);
    super.dispose();
  }

  void _onBufferChanged() {
    if (!mounted) return;
    setState(() => _refreshFromBuffer(isInitial: false));
  }

  void _refreshFromBuffer({
    required bool isInitial,
    DialTrace? initialPreferred,
  }) {
    final traces = widget.buffer.forServer(widget.serverId);
    final serverGen = widget.buffer.generationOf(widget.serverId);
    final globalGen = widget.buffer.globalGeneration;
    final wasClearedOrRemoved =
        !isInitial &&
        (serverGen != _lastServerGen || globalGen != _lastGlobalGen);
    _lastServerGen = serverGen;
    _lastGlobalGen = globalGen;
    _traces = traces;
    _redact = DialTraceExporter.storedTextRedactor(
      maxChars: DialTraceExporter.maxStoredErrorChars,
    );

    final newest = traces.firstOrNull;
    final validPreferred =
        isInitial &&
            initialPreferred != null &&
            initialPreferred.serverId == widget.serverId
        ? initialPreferred
        : null;
    if (validPreferred != null) {
      _showingFallbackForUnmatched = false;
      _explicitSelection = true;
      _lastNewest = newest;
      _selectTrace(validPreferred);
      return;
    }

    if (newest == null) {
      if (!isInitial &&
          _explicitSelection &&
          _selectedTrace != null &&
          !wasClearedOrRemoved) {
        return;
      }
      _selectedTrace = null;
      _lastNewest = null;
      _selectedAttemptIdx = 0;
      _selectedHopPos = 0;
      _showingFallbackForUnmatched = false;
      _explicitSelection = false;
      return;
    }

    final hasFallback =
        widget.fallbackStat != null || widget.fallbackError != null;
    if (isInitial && hasFallback && validPreferred == null) {
      _showingFallbackForUnmatched = true;
      _explicitSelection = false;
      _selectedTrace = null;
      _lastNewest = newest;
      _selectedAttemptIdx = 0;
      _selectedHopPos = 0;
      return;
    }

    if (_showingFallbackForUnmatched) {
      final hasNewTrace = !identical(_lastNewest, newest);
      _lastNewest = newest;
      if (hasNewTrace) {
        _showingFallbackForUnmatched = false;
        _explicitSelection = false;
        _selectTrace(newest);
      }
      return;
    }

    if (_explicitSelection && _selectedTrace != null) {
      _lastNewest = newest;
      return;
    }

    final shouldFollowNewest =
        _selectedTrace == null ||
        (_lastNewest != null &&
            !identical(_lastNewest, newest) &&
            identical(_selectedTrace, _lastNewest)) ||
        !traces.any((t) => identical(t, _selectedTrace));
    _lastNewest = newest;
    if (shouldFollowNewest) {
      _selectTrace(newest);
    }
  }

  void _selectTrace(DialTrace trace) {
    _selectedTrace = trace;
    final target = defaultSelectedTraceTarget(trace);
    _selectedAttemptIdx = target?.attemptIndex ?? 0;
    _selectedHopPos = target?.hopPosition ?? 0;
  }

  Future<void> _retry(Spi spi) async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await ref.read(serverConnectionsProvider).refresh(spi: spi);
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  void _copyTrace() {
    final text = DialTraceExporter.exportForServer(
      widget.serverId,
      fallbackError: widget.fallbackError,
      fallbackMessage: widget.fallbackStat?.errorMessage,
      includeTrace: _selectedTrace,
      includeFallbackWithTraces: _selectedTrace == null,
      buffer: widget.buffer,
    );
    Pfs.copy(text);
    Toast.success(libL10n.success);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      serversProvider.select((s) => s.servers[widget.serverId]),
      (_, _) => setState(
        () => _redact = DialTraceExporter.storedTextRedactor(
          maxChars: DialTraceExporter.maxStoredErrorChars,
        ),
      ),
    );
    final spi = ref.watch(
      serversProvider.select((s) => s.servers[widget.serverId]),
    );
    final trace = _selectedTrace;
    final hasAnyHops =
        trace != null && trace.attempts.any((a) => a.hops.isNotEmpty);

    return SheetScaffold(
      title: Text(spi?.name ?? widget.serverName),
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      actions: [
        if (spi != null)
          Btn.elevated(
            text: libL10n.retry,
            icon: const Icon(Icons.refresh, size: 16),
            mainAxisSize: MainAxisSize.min,
            gap: 6,
            onTap: _retrying ? null : () => _retry(spi),
          ),
        Btn.text(
          text: l10n.copyConnectionTrace,
          onTap: _copyTrace,
        ),
        if (widget.hasOpenServer && spi != null)
          Btn.text(
            text: libL10n.open,
            onTap: () => context.popSheet(true),
          ),
        Btn.text(
          text: libL10n.close,
          onTap: () => context.popSheet(),
        ),
      ],
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (trace == null) ...[
              _FallbackView(
                stat: widget.fallbackStat,
                error: widget.fallbackError,
                redact: _redact,
              ),
              if (_traces.isNotEmpty) ...[
                const SizedBox(height: 10),
                _TraceHistoryStrip(
                  traces: _traces,
                  selected: null,
                  onSelect: (t) => setState(() {
                    _showingFallbackForUnmatched = false;
                    _explicitSelection = !identical(t, _traces.firstOrNull);
                    _selectTrace(t);
                  }),
                ),
              ],
            ] else ...[
              _SummaryRow(trace: trace),
              if (_traces.any((t) => !identical(t, trace))) ...[
                const SizedBox(height: 10),
                _TraceHistoryStrip(
                  traces: _traces,
                  selected: trace,
                  onSelect: (t) => setState(() {
                    _showingFallbackForUnmatched = false;
                    _explicitSelection = !identical(t, _traces.firstOrNull);
                    _selectTrace(t);
                  }),
                ),
              ],
              if (trace.attempts.isEmpty) ...[
                const SizedBox(height: 12),
                CardX(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 20,
                    ),
                    child: Center(
                      child: Text(
                        l10n.traceEmpty,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                if (hasAnyHops) ...[
                  const SizedBox(height: 12),
                  _TopologyCard(
                    trace: trace,
                    serverName: spi?.name ?? widget.serverName,
                    selectedAttemptIdx: _selectedAttemptIdx,
                    selectedHopPos: _selectedHopPos,
                    onSelect: (aIdx, hPos) => setState(() {
                      _selectedAttemptIdx = aIdx;
                      _selectedHopPos = hPos;
                    }),
                  ),
                  const SizedBox(height: 10),
                  _WaterfallCard(
                    trace: trace,
                    selectedAttemptIdx: _selectedAttemptIdx,
                    selectedHopPos: _selectedHopPos,
                    onSelect: (aIdx, hPos) => setState(() {
                      _selectedAttemptIdx = aIdx;
                      _selectedHopPos = hPos;
                    }),
                  ),
                ],
                const SizedBox(height: 10),
                _SelectedDetailCard(
                  trace: trace,
                  attemptIndex: _selectedAttemptIdx,
                  hopPosition: _selectedHopPos,
                  redact: _redact,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.trace});

  final DialTrace trace;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final statusColor = trace.succeeded
        ? StatePalette.running
        : StatePalette.failed;
    final modeText = trace.mode == DialMode.race
        ? l10n.traceModeRace
        : l10n.traceModeSequential;
    final netText = trace.networks.map(_networkLabel).join(' · ');

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _StatusChip(
          label: trace.succeeded ? libL10n.success : libL10n.fail,
          color: statusColor,
          dot: true,
        ),
        _NeutralChip(label: modeText, scheme: scheme),
        if (netText.isNotEmpty) _NeutralChip(label: netText, scheme: scheme),
        _NeutralChip(
          label: formatTraceDuration(trace.totalDurationMs),
          scheme: scheme,
          mono: true,
        ),
        _NeutralChip(
          label: _formatClock(trace.timestamp),
          scheme: scheme,
          mono: true,
        ),
      ],
    );
  }
}

class _TraceHistoryStrip extends StatelessWidget {
  const _TraceHistoryStrip({
    required this.traces,
    required this.selected,
    required this.onSelect,
  });

  final List<DialTrace> traces;
  final DialTrace? selected;
  final ValueChanged<DialTrace> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, item) in traces.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            _HistoryPill(
              trace: item,
              selected: identical(item, selected),
              scheme: scheme,
              onTap: () => onSelect(item),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryPill extends StatelessWidget {
  const _HistoryPill({
    required this.trace,
    required this.selected,
    required this.scheme,
    required this.onTap,
  });

  final DialTrace trace;
  final bool selected;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dotColor = trace.succeeded
        ? StatePalette.running
        : StatePalette.failed;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? scheme.primary : Hairline.color(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _TraceDot(dotColor),
              const SizedBox(width: 6),
              Text(
                '${_formatClock(trace.timestamp)} · ${formatTraceDuration(trace.totalDurationMs)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  fontFeatures: kTabularFigures,
                  color: selected
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopologyCard extends StatelessWidget {
  const _TopologyCard({
    required this.trace,
    required this.serverName,
    required this.selectedAttemptIdx,
    required this.selectedHopPos,
    required this.onSelect,
  });

  final DialTrace trace;
  final String serverName;
  final int selectedAttemptIdx;
  final int selectedHopPos;
  final void Function(int attemptIndex, int hopPosition) onSelect;

  static const _originWidth = 72.0;
  static const _originHeight = 44.0;
  static const _nodeWidth = 118.0;
  static const _nodeHeight = 44.0;
  static const _destWidth = 128.0;
  static const _branchGap = 28.0;
  static const _colGap = 28.0;
  static const _destGap = 108.0;
  static const _destCurveGap = 24.0;
  static const _destGroupGap = 16.0;
  static const _rowHeight = 64.0;
  static const _padX = 12.0;
  static const _padY = 16.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final attempts = trace.attempts;
    final maxInterCols = attempts.fold<int>(
      0,
      (m, a) => math.max<int>(m, math.max<int>(0, a.hops.length - 1)),
    );
    final interStartX = _padX + _originWidth + _branchGap;
    final destX = maxInterCols == 0
        ? _padX + _originWidth + _destGap
        : interStartX +
              maxInterCols * _nodeWidth +
              (maxInterCols - 1) * _colGap +
              _destGap;
    final canvasWidth = destX + _destWidth + _padX;

    // Group terminal destinations by nullable NodeKind so identical destination
    // kinds converge without merging unknown hop-less attempts into SSH, and
    // order rows contiguously per destination group to prevent card overlaps.
    final destGroups = <NodeKind?, List<int>>{};
    for (var aIdx = 0; aIdx < attempts.length; aIdx++) {
      final a = attempts[aIdx];
      final destKind = a.hops.isNotEmpty ? a.hops.last.kind : a.destinationKind;
      (destGroups[destKind] ??= <int>[]).add(aIdx);
    }

    final rowYByAttempt = <int, double>{};
    final destRectByKind = <NodeKind?, Rect>{};
    final portYByAttempt = <int, double>{};
    var rowCursorY = _padY;
    var destCursorBottom = _padY;
    for (final entry in destGroups.entries) {
      final indices = entry.value;
      for (var i = 0; i < indices.length; i++) {
        rowYByAttempt[indices[i]] = rowCursorY + _nodeHeight / 2;
        rowCursorY += i + 1 < indices.length ? _rowHeight : _nodeHeight;
      }
      final minCy = rowYByAttempt[indices.first]!;
      final maxCy = rowYByAttempt[indices.last]!;
      final h = math.max<double>(
        _nodeHeight,
        math.min(maxCy - minCy + _nodeHeight, indices.length * 46.0 + 16.0),
      );
      final desiredTop = (minCy + maxCy) / 2 - h / 2;
      final minTop = destRectByKind.isEmpty
          ? _padY
          : destCursorBottom + _destGroupGap;
      final top = math.max<double>(minTop, desiredTop);
      destRectByKind[entry.key] = Rect.fromLTWH(destX, top, _destWidth, h);
      destCursorBottom = top + h;
      for (var i = 0; i < indices.length; i++) {
        portYByAttempt[indices[i]] = top + h * (i + 1) / (indices.length + 1);
      }
      rowCursorY += _rowHeight - _nodeHeight + _destGroupGap;
    }

    final lastRowBottom = rowYByAttempt.isEmpty
        ? _padY + _nodeHeight
        : rowYByAttempt.values.reduce(math.max) + _nodeHeight / 2;
    final canvasHeight = math.max<double>(lastRowBottom, destCursorBottom) + _padY;
    final originY = canvasHeight / 2;

    final edges = <_TraceEdge>[];
    final nodeWidgets = <Widget>[];
    final routeBadges = <Widget>[];
    final joinX = destX - _destCurveGap;
    final badgeMaxWidth = _destGap - _destCurveGap - 8.0;
    final badgeCenterX = (destX - _destGap + joinX) / 2;

    for (var aIdx = 0; aIdx < attempts.length; aIdx++) {
      final attempt = attempts[aIdx];
      final cy = rowYByAttempt[aIdx]!;
      var prevRight = _padX + _originWidth;
      var prevY = originY;

      final interCount = math.max(0, attempt.hops.length - 1);
      for (var hIdx = 0; hIdx < interCount; hIdx++) {
        final hop = attempt.hops[hIdx];
        final nx = interStartX + hIdx * (_nodeWidth + _colGap);
        final ny = cy - _nodeHeight / 2;
        final isSelected =
            aIdx == selectedAttemptIdx && hop.position == selectedHopPos;

        edges.add(
          _TraceEdge(
            from: Offset(prevRight, prevY),
            to: Offset(nx, cy),
            color: _outcomeColor(hop.outcome),
            dashed:
                hop.outcome == DialHopOutcome.cancelled ||
                hop.outcome == DialHopOutcome.notReached,
            selected: isSelected,
          ),
        );
        prevRight = nx + _nodeWidth;
        prevY = cy;

        nodeWidgets.add(
          _buildHopNode(
            context,
            scheme: scheme,
            attemptIndex: aIdx,
            hop: hop,
            rect: Rect.fromLTWH(nx, ny, _nodeWidth, _nodeHeight),
            isSelected: isSelected,
          ),
        );
      }

      // Edge from Device or last intermediate hop into the converged target.
      final termHop = attempt.hops.isNotEmpty ? attempt.hops.last : null;
      final destKind = termHop?.kind ?? attempt.destinationKind;
      final termPos = termHop?.position ?? 0;
      final termOutcome = termHop?.outcome;
      final termDur = termHop == null
          ? math.max<int>(attempt.durationMs, 0)
          : math.max<int>(termHop.transportMs ?? 0, 0) +
                math.max<int>(termHop.verifyMs ?? 0, 0) +
                math.max<int>(termHop.authMs ?? 0, 0);
      final termColor = termOutcome != null
          ? _outcomeColor(termOutcome)
          : (attempt.succeeded
                ? StatePalette.running
                : attempt.cancelled
                ? StatePalette.idle
                : StatePalette.failed);
      final termDashed = termOutcome != null
          ? (termOutcome == DialHopOutcome.cancelled ||
                termOutcome == DialHopOutcome.notReached)
          : attempt.cancelled;
      final termSelected =
          aIdx == selectedAttemptIdx && termPos == selectedHopPos;
      final portY = portYByAttempt[aIdx] ?? destRectByKind[destKind]!.center.dy;

      // Keep direct/short edges flat along their empty row lane until joinX.
      final Offset? via = (interCount == 0 && prevY != cy)
          ? Offset(interStartX, cy)
          : null;
      edges.add(
        _TraceEdge(
          from: Offset(prevRight, prevY),
          via: via,
          joinX: joinX,
          to: Offset(destX, portY),
          color: termColor,
          dashed: termDashed,
          selected: termSelected,
        ),
      );

      final showDur =
          termDur > 0 &&
          (termOutcome == DialHopOutcome.ok ||
              termOutcome == DialHopOutcome.failed ||
              (termOutcome == null && !attempt.cancelled));
      final badgeText = showDur
          ? '#${attempt.routeIndex + 1} · ${formatTraceDuration(termDur)}'
          : '#${attempt.routeIndex + 1}';
      final badgeTargetPos = switch (attempt.failingHopPosition) {
        final failPos? when attempt.hops.any((h) => h.position == failPos) =>
          failPos,
        _ =>
          attempt.hops
                  .where((h) => h.outcome == DialHopOutcome.failed)
                  .firstOrNull
                  ?.position ??
              termPos,
      };
      final badgeTargetHop = attempt.hops
          .where((h) => h.position == badgeTargetPos)
          .firstOrNull;
      final badgeColor = badgeTargetHop != null
          ? _outcomeColor(badgeTargetHop.outcome)
          : termColor;
      final badgeIsNotReached =
          badgeTargetHop?.outcome == DialHopOutcome.notReached;
      final badgeSelected =
          aIdx == selectedAttemptIdx && badgeTargetPos == selectedHopPos;
      final badgeBg = Color.alphaBlend(
        badgeColor.withValues(alpha: badgeSelected ? 0.24 : 0.14),
        scheme.surfaceContainerLowest,
      );
      final badgeBorder = badgeSelected ? scheme.primary : badgeColor;

      routeBadges.add(
        Positioned(
          left: badgeCenterX - badgeMaxWidth / 2,
          top: cy - 10,
          width: badgeMaxWidth,
          height: 20,
          child: Center(
            child: Semantics(
              button: true,
              selected: badgeSelected,
              child: Material(
                color: badgeBg,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelect(aIdx, badgeTargetPos),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: badgeBorder,
                        width: badgeSelected ? 1.6 : 0.9,
                      ),
                    ),
                    child: Text(
                      badgeText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                        fontFeatures: kTabularFigures,
                        color: badgeIsNotReached
                            ? scheme.onSurfaceVariant
                            : badgeColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    for (final entry in destGroups.entries) {
      final kind = entry.key;
      final indices = entry.value;
      final rect = destRectByKind[kind]!;
      final targetsSelected = indices.any((aIdx) {
        final a = attempts[aIdx];
        final termPos = a.hops.isNotEmpty ? a.hops.last.position : 0;
        return aIdx == selectedAttemptIdx && termPos == selectedHopPos;
      });
      final anyOk = indices.any((aIdx) {
        final a = attempts[aIdx];
        return a.hops.isNotEmpty
            ? a.hops.last.outcome == DialHopOutcome.ok
            : a.succeeded;
      });
      final anyFail = indices.any((aIdx) {
        final a = attempts[aIdx];
        return a.hops.isNotEmpty
            ? a.hops.last.outcome == DialHopOutcome.failed
            : (!a.succeeded && !a.cancelled);
      });
      final borderColor = targetsSelected
          ? scheme.primary
          : anyOk
          ? StatePalette.running
          : anyFail
          ? StatePalette.failed
          : scheme.outlineVariant;
      final iconColor = anyOk
          ? StatePalette.running
          : anyFail
          ? StatePalette.failed
          : StatePalette.idle;

      nodeWidgets.add(
        Positioned(
          key: ValueKey('trace-dest-${kind?.name ?? 'unknown'}'),
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          child: Semantics(
            button: true,
            selected: targetsSelected,
            child: Material(
              color: targetsSelected
                  ? scheme.surfaceContainerHigh
                  : scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  final pickAttempt = indices.contains(selectedAttemptIdx)
                      ? selectedAttemptIdx
                      : indices.firstWhere(
                          (i) => attempts[i].succeeded,
                          orElse: () => indices.firstWhere(
                            (i) {
                              final a = attempts[i];
                              return a.hops.isNotEmpty
                                  ? a.hops.last.outcome == DialHopOutcome.failed
                                  : (!a.succeeded && !a.cancelled);
                            },
                            orElse: () => indices.first,
                          ),
                        );
                  final a = attempts[pickAttempt];
                  onSelect(
                    pickAttempt,
                    a.hops.isNotEmpty ? a.hops.last.position : 0,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: borderColor,
                      width: targetsSelected ? 2 : 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        kind == null ? Icons.help_outline : _kindIcon(kind),
                        size: 15,
                        color: iconColor,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              serverName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              kind == null
                                  ? l10n.traceNetUnknown
                                  : _kindLabel(l10n, kind),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                height: 1.15,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return _SectionCard(
      title: l10n.traceTopology,
      trailing: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          _LegendSwatch(
            color: StatePalette.running,
            label: l10n.traceOutcomeOk,
          ),
          _LegendSwatch(color: StatePalette.failed, label: libL10n.fail),
          _LegendSwatch(
            color: StatePalette.idle,
            label: l10n.traceOutcomeSkip,
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: canvasWidth,
          height: canvasHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TraceEdgePainter(
                    edges: edges,
                    dotColor: scheme.outline.withValues(alpha: 0.16),
                  ),
                ),
              ),
              Positioned(
                left: _padX,
                top: originY - _originHeight / 2,
                width: _originWidth,
                height: _originHeight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        l10n.traceThisDevice,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (trace.networks.isNotEmpty)
                        Text(
                          _networkLabel(trace.networks.first),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 9,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ...routeBadges,
              ...nodeWidgets,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHopNode(
    BuildContext context, {
    required ColorScheme scheme,
    required int attemptIndex,
    required DialHopTrace hop,
    required Rect rect,
    required bool isSelected,
  }) {
    final dur =
        math.max<int>(hop.transportMs ?? 0, 0) +
        math.max<int>(hop.verifyMs ?? 0, 0) +
        math.max<int>(hop.authMs ?? 0, 0);
    final sub = switch (hop.outcome) {
      DialHopOutcome.notReached => l10n.traceNotReached,
      DialHopOutcome.cancelled when dur == 0 => l10n.traceCancelled,
      _ => dur > 0 ? formatTraceDuration(dur) : _outcomeLabel(hop.outcome),
    };
    final borderColor = isSelected
        ? scheme.primary
        : hop.outcome == DialHopOutcome.failed
        ? StatePalette.failed
        : hop.outcome == DialHopOutcome.ok
        ? StatePalette.running
        : scheme.outlineVariant;

    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            selected: isSelected,
            child: Material(
              color: isSelected
                  ? scheme.surfaceContainerHigh
                  : scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelect(attemptIndex, hop.position),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: borderColor,
                      width: isSelected ? 2 : 1.1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _kindIcon(hop.kind),
                        size: 14,
                        color: _outcomeColor(hop.outcome),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _kindLabel(l10n, hop.kind),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                height: 1.15,
                                fontFeatures: kTabularFigures,
                                color: hop.outcome == DialHopOutcome.failed
                                    ? StatePalette.failed
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (hop.failedStage case final stage?)
            Positioned(
              right: 4,
              top: -7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    StatePalette.failed.withValues(alpha: 0.14),
                    scheme.surfaceContainerLowest,
                  ),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: StatePalette.failed, width: 0.8),
                ),
                child: Text(
                  _stageLabel(stage),
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                    color: StatePalette.failed,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TraceEdge {
  const _TraceEdge({
    required this.from,
    required this.to,
    required this.color,
    required this.dashed,
    required this.selected,
    this.via,
    this.joinX,
  });

  final Offset from;
  final Offset? via;
  final double? joinX;
  final Offset to;
  final Color color;
  final bool dashed;
  final bool selected;
}

class _TraceEdgePainter extends CustomPainter {
  const _TraceEdgePainter({required this.edges, required this.dotColor});

  final List<_TraceEdge> edges;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()..color = dotColor;
    for (double x = 8; x < size.width; x += 16) {
      for (double y = 8; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), 1, dotPaint);
      }
    }

    for (final edge in edges) {
      final path = Path()..moveTo(edge.from.dx, edge.from.dy);
      var cur = edge.from;
      if (edge.via case final v?) {
        final mx = (cur.dx + v.dx) / 2;
        path.cubicTo(mx, cur.dy, mx, v.dy, v.dx, v.dy);
        cur = v;
      }
      if (edge.joinX case final jx? when jx > cur.dx) {
        path.lineTo(jx, cur.dy);
        cur = Offset(jx, cur.dy);
      }
      final mx = (cur.dx + edge.to.dx) / 2;
      path.cubicTo(mx, cur.dy, mx, edge.to.dy, edge.to.dx, edge.to.dy);

      final paint = Paint()
        ..color = edge.color.withValues(alpha: edge.dashed ? 0.55 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge.selected ? 2.2 : 1.4
        ..strokeCap = StrokeCap.round;

      if (!edge.dashed) {
        canvas.drawPath(path, paint);
      } else {
        for (final metric in path.computeMetrics()) {
          var dist = 0.0;
          while (dist < metric.length) {
            final next = math.min(dist + 4, metric.length);
            canvas.drawPath(metric.extractPath(dist, next), paint);
            dist += 8;
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TraceEdgePainter old) =>
      old.edges != edges || old.dotColor != dotColor;
}

class _WaterfallCard extends StatelessWidget {
  const _WaterfallCard({
    required this.trace,
    required this.selectedAttemptIdx,
    required this.selectedHopPos,
    required this.onSelect,
  });

  final DialTrace trace;
  final int selectedAttemptIdx;
  final int selectedHopPos;
  final void Function(int attemptIndex, int hopPosition) onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = buildTraceTimelineRows(trace);
    final lines = ChartPalette.lines;
    final transportColor = lines[1];
    final verifyColor = StatePalette.warn;
    final authColor = lines[2];

    return _SectionCard(
      title: l10n.traceTimeline,
      trailing: Wrap(
        spacing: 8,
        runSpacing: 4,
        alignment: WrapAlignment.end,
        children: [
          _LegendSwatch(color: transportColor, label: l10n.traceStageTransport),
          _LegendSwatch(color: verifyColor, label: l10n.traceStageVerify),
          _LegendSwatch(color: authColor, label: l10n.traceStageAuth),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, row) in data.rows.indexed)
            _WaterfallRow(
              row: row,
              maxEndMs: data.maxEndMs,
              selected:
                  row.attemptIndex == selectedAttemptIdx &&
                  row.hop.position == selectedHopPos,
              drawTopBorder: i > 0,
              transportColor: transportColor,
              verifyColor: verifyColor,
              authColor: authColor,
              scheme: scheme,
              onTap: () => onSelect(row.attemptIndex, row.hop.position),
            ),
        ],
      ),
    );
  }
}

class _WaterfallRow extends StatelessWidget {
  const _WaterfallRow({
    required this.row,
    required this.maxEndMs,
    required this.selected,
    required this.drawTopBorder,
    required this.transportColor,
    required this.verifyColor,
    required this.authColor,
    required this.scheme,
    required this.onTap,
  });

  final TraceTimelineRow row;
  final int maxEndMs;
  final bool selected;
  final bool drawTopBorder;
  final Color transportColor;
  final Color verifyColor;
  final Color authColor;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hop = row.hop;
    final failed = hop.outcome == DialHopOutcome.failed;
    final muted =
        hop.outcome == DialHopOutcome.notReached ||
        hop.outcome == DialHopOutcome.cancelled;
    final labelText =
        '#${row.routeIndex + 1}.${hop.position + 1} ${_kindLabel(l10n, hop.kind)}';
    final durationText = switch (hop.outcome) {
      DialHopOutcome.notReached => '—',
      DialHopOutcome.cancelled when row.totalMs == 0 => l10n.traceCancelled,
      _ => formatTraceDuration(row.totalMs),
    };

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? scheme.primary.withValues(alpha: 0.1) : null,
            border: Border(
              top: drawTopBorder
                  ? BorderSide(color: Hairline.color(context))
                  : BorderSide.none,
              left: BorderSide(
                color: selected ? scheme.primary : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            children: [
              _TraceDot(_outcomeColor(hop.outcome)),
              const SizedBox(width: 7),
              SizedBox(
                width: 96,
                child: Text(
                  labelText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, cons) {
                    final trackW = cons.maxWidth;
                    final left =
                        (row.startMs / maxEndMs).clamp(0.0, 1.0) * trackW;
                    final total = row.totalMs;
                    final rawW = total > 0
                        ? math.max((total / maxEndMs) * trackW, 4.0)
                        : 0.0;
                    final barW = math.min(rawW, math.max(0.0, trackW - left));

                    return Container(
                      height: 18,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Stack(
                        children: [
                          if (hop.outcome == DialHopOutcome.notReached)
                            Positioned(
                              left: math.min(left, math.max(0.0, trackW - 10)),
                              top: 8,
                              width: math.min(10, trackW),
                              height: 2,
                              child: Container(color: StatePalette.idle),
                            )
                          else if (barW > 0)
                            Positioned(
                              left: left,
                              top: 3,
                              width: barW,
                              height: 12,
                              child: Opacity(
                                opacity: muted ? 0.45 : 1,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: Row(
                                    children: [
                                      if (row.transportMs > 0)
                                        Expanded(
                                          flex: row.transportMs,
                                          child: Container(
                                            color: transportColor,
                                          ),
                                        ),
                                      if (row.verifyMs > 0)
                                        Expanded(
                                          flex: row.verifyMs,
                                          child: Container(color: verifyColor),
                                        ),
                                      if (row.authMs > 0)
                                        Expanded(
                                          flex: row.authMs,
                                          child: Container(color: authColor),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (failed)
                            Positioned(
                              left: (left + barW - 4).clamp(
                                0.0,
                                math.max(0.0, trackW - 8),
                              ),
                              top: 5,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: StatePalette.failed,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: scheme.surface,
                                    width: 1.2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52, maxWidth: 80),
                child: Text(
                  durationText,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: failed ? FontWeight.w600 : FontWeight.w400,
                    fontFeatures: kTabularFigures,
                    color: failed
                        ? StatePalette.failed
                        : muted
                        ? scheme.onSurfaceVariant
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedDetailCard extends StatelessWidget {
  const _SelectedDetailCard({
    required this.trace,
    required this.attemptIndex,
    required this.hopPosition,
    required this.redact,
  });

  final DialTrace trace;
  final int attemptIndex;
  final int hopPosition;
  final String Function(String raw) redact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final attempt = trace.attempts[attemptIndex.clamp(0, trace.attempts.length - 1)];
    final hop =
        attempt.hops.where((h) => h.position == hopPosition).firstOrNull ??
        attempt.hops.firstOrNull;
    final lines = ChartPalette.lines;
    final isConfigBlockedAttempt =
        attempt.failingStage == DialStage.config &&
        hop != null &&
        hop.outcome == DialHopOutcome.notReached &&
        !attempt.hops.any((h) => h.outcome == DialHopOutcome.failed);
    final inheritAttemptFailure =
        hop == null ||
        hop.outcome == DialHopOutcome.failed ||
        isConfigBlockedAttempt;
    final rawErr = inheritAttemptFailure
        ? (hop?.error ?? attempt.error)
        : hop.error;
    final errText = rawErr == null || rawErr.isEmpty ? null : redact(rawErr);
    final failedStage = inheritAttemptFailure
        ? (hop?.failedStage ?? attempt.failingStage)
        : hop.failedStage;
    final failureClass = inheritAttemptFailure
        ? (hop?.failureClass ?? attempt.failureClass)
        : hop.failureClass;
    final isFailedStyle = hop != null
        ? (hop.outcome == DialHopOutcome.failed || isConfigBlockedAttempt)
        : (!attempt.succeeded && !attempt.cancelled);
    final outcomeColor = hop != null
        ? _outcomeColor(hop.outcome)
        : (attempt.succeeded
              ? StatePalette.running
              : attempt.cancelled
              ? StatePalette.idle
              : StatePalette.failed);
    final outcomeText = hop != null
        ? _outcomeLabel(hop.outcome)
        : (attempt.succeeded
              ? libL10n.success
              : attempt.cancelled
              ? l10n.traceCancelled
              : libL10n.fail);

    final title = hop != null
        ? '#${attempt.routeIndex + 1} · ${hop.position + 1} ${_kindLabel(l10n, hop.kind)}'
        : '#${attempt.routeIndex + 1}';

    return _SectionCard(
      title: title,
      trailing: _StatusChip(label: outcomeText, color: outcomeColor),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (hop?.transportMs case final ms?)
                  _StageChip(
                    color: lines[1],
                    label:
                        '${l10n.traceStageTransport} ${formatTraceDuration(ms)}',
                  ),
                if (hop?.verifyMs case final ms?)
                  _StageChip(
                    color: StatePalette.warn,
                    label:
                        '${l10n.traceStageVerify} ${formatTraceDuration(ms)}',
                  ),
                if (hop?.authMs case final ms?)
                  _StageChip(
                    color: lines[2],
                    label: '${l10n.traceStageAuth} ${formatTraceDuration(ms)}',
                  ),
                if (failedStage != null)
                  _StatusChip(
                    label: _stageLabel(failedStage),
                    color: StatePalette.failed,
                  ),
                if (failureClass != null)
                  _StatusChip(
                    label: _failureClassLabel(failureClass),
                    color: StatePalette.warn,
                  ),
              ],
            ),
            if (errText != null && errText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isFailedStyle
                        ? StatePalette.failed.withValues(alpha: 0.35)
                        : Hairline.color(context),
                  ),
                ),
                child: SelectableText(
                  errText,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.4,
                    color: isFailedStyle
                        ? StatePalette.failed
                        : scheme.onSurface,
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

class _FallbackView extends StatelessWidget {
  const _FallbackView({
    required this.redact,
    this.stat,
    this.error,
  });

  final ConnectionStat? stat;
  final Err? error;
  final String Function(String raw) redact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawMsg = (stat != null && stat!.errorMessage.isNotEmpty)
        ? stat!.errorMessage
        : error?.message;
    final msg = rawMsg == null || rawMsg.isEmpty ? null : redact(rawMsg);

    return CardX(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.timeline_outlined,
              size: 28,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.traceEmpty,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            if (stat != null) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  _StatusChip(
                    label: stat!.result.displayName,
                    color: stat!.result.isSuccess
                        ? StatePalette.running
                        : StatePalette.failed,
                  ),
                  _NeutralChip(
                    label: formatTraceDuration(stat!.durationMs),
                    scheme: scheme,
                    mono: true,
                  ),
                  _NeutralChip(
                    label: _formatClock(stat!.timestamp),
                    scheme: scheme,
                    mono: true,
                  ),
                ],
              ),
            ],
            if (msg != null && msg.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: StatePalette.failed.withValues(alpha: 0.35),
                  ),
                ),
                child: SelectableText(
                  msg,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: StatePalette.failed,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CardX(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Hairline.color(context)),
              ),
            ),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing!,
                    ),
                  ),
                ],
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    this.dot = false,
  });

  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            _TraceDot(color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeutralChip extends StatelessWidget {
  const _NeutralChip({
    required this.label,
    required this.scheme,
    this.mono = false,
  });

  final String label;
  final ColorScheme scheme;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          height: 1.1,
          fontFeatures: mono ? kTabularFigures : null,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TraceDot(color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                fontFeatures: kTabularFigures,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendSwatch extends StatelessWidget {
  const _LegendSwatch({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _TraceDot extends StatelessWidget {
  const _TraceDot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 6.5,
    height: 6.5,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

Color _outcomeColor(DialHopOutcome outcome) => switch (outcome) {
  DialHopOutcome.ok => StatePalette.running,
  DialHopOutcome.failed => StatePalette.failed,
  DialHopOutcome.cancelled || DialHopOutcome.notReached => StatePalette.idle,
};

String _outcomeLabel(DialHopOutcome outcome) => switch (outcome) {
  DialHopOutcome.ok => l10n.traceOutcomeOk,
  DialHopOutcome.failed => libL10n.fail,
  DialHopOutcome.cancelled => l10n.traceCancelled,
  DialHopOutcome.notReached => l10n.traceNotReached,
};

String _stageLabel(DialStage stage) => switch (stage) {
  DialStage.config => l10n.traceStageConfig,
  DialStage.transport => l10n.traceStageTransport,
  DialStage.verify => l10n.traceStageVerify,
  DialStage.auth => l10n.traceStageAuth,
};

String _networkLabel(DialNetworkKind kind) => switch (kind) {
  DialNetworkKind.wifi => l10n.traceNetWifi,
  DialNetworkKind.cellular => l10n.traceNetCellular,
  DialNetworkKind.ethernet => l10n.traceNetEthernet,
  DialNetworkKind.vpn => l10n.traceNetVpn,
  DialNetworkKind.bluetooth => l10n.traceNetBluetooth,
  DialNetworkKind.satellite => l10n.traceNetSatellite,
  DialNetworkKind.other => l10n.traceNetOther,
  DialNetworkKind.none => l10n.traceNetNone,
  DialNetworkKind.unknown => l10n.traceNetUnknown,
};

String _failureClassLabel(DialFailureClass cls) => switch (cls) {
  DialFailureClass.unreachable => l10n.traceFailUnreachable,
  DialFailureClass.verificationMismatch => l10n.traceFailVerifyMismatch,
  DialFailureClass.firstContact => l10n.traceFailFirstContact,
  DialFailureClass.authentication => l10n.traceFailAuth,
  DialFailureClass.proxyDenial => l10n.traceFailProxyDenial,
  DialFailureClass.userDecision => l10n.traceFailUserDecision,
  DialFailureClass.configuration => l10n.traceFailConfig,
};

String _kindLabel(AppLocalizations loc, NodeKind kind) => switch (kind) {
  NodeKind.ssh => 'SSH',
  NodeKind.monitor => 'Monitor',
  NodeKind.proxy => loc.sshProxy,
  NodeKind.tailscale => 'Tailscale',
  NodeKind.tailcat => 'Tailcat',
  NodeKind.command => loc.sshRouteCommand,
  NodeKind.cloudflare => 'CF Access',
  NodeKind.local => loc.traceNodeLocal,
};

IconData _kindIcon(NodeKind kind) => switch (kind) {
  NodeKind.ssh => Icons.terminal,
  NodeKind.monitor => Icons.monitor_heart_outlined,
  NodeKind.proxy => Icons.public,
  NodeKind.tailscale || NodeKind.tailcat => Icons.hub_outlined,
  NodeKind.cloudflare => Icons.cloud_outlined,
  NodeKind.command => Icons.code,
  NodeKind.local => Icons.computer,
};

String _formatClock(DateTime dt) {
  final local = dt.toLocal();
  final h = local.hour.toString().padLeft(2, '0');
  final m = local.minute.toString().padLeft(2, '0');
  final s = local.second.toString().padLeft(2, '0');
  return '$h:$m:$s';
}
