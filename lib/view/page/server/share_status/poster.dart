import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/server/detail/detail_parts.dart';
import 'package:server_box/view/page/server/detail/readout.dart';
import 'package:server_box/view/page/server/share_status/data.dart';

/// The poster: what is shared as an image, drawn as it is saved.
///
/// [width] is fixed rather than the screen's, so the image is the same shape
/// from a phone and from a desktop window. Visual styling follows the server
/// detail page's [StatusLayoutStyle] (`bento` or `crisp`) and [DetailChartMode].
class StatusPosterCard extends StatelessWidget {
  const StatusPosterCard({
    super.key,
    required this.poster,
    required this.shown,
    required this.range,
    required this.hideName,
    required this.hideSystem,
    this.hideHost = false,
    required this.dot,
    this.style = StatusLayoutStyle.bento,
    this.chartMode = DetailChartMode.matrix,
  });

  static const width = 404.0;

  final StatusPoster poster;
  final Set<PosterSection> shown;
  final String range;
  final bool hideName;
  final bool hideSystem;
  final bool hideHost;

  /// The server's state, as the list draws it.
  final Color dot;

  final StatusLayoutStyle style;
  final DetailChartMode chartMode;

  bool get _isCrisp => style == StatusLayoutStyle.crisp;

  static const _matrixOrder = [
    PosterSection.cpu,
    PosterSection.mem,
    PosterSection.gpu,
    PosterSection.net,
    PosterSection.disk,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blocks = [
      for (final s in PosterSection.values)
        if (shown.contains(s))
          if (poster.sections[s] case final b?) (s, b),
    ];

    final matrixEntries = <(PosterSection, PosterBlock)>[];
    if (chartMode == DetailChartMode.matrix) {
      for (final s in _matrixOrder) {
        if (matrixEntries.length >= 4) break;
        if (!shown.contains(s)) continue;
        final b = poster.sections[s];
        if (b == null) continue;
        if (b.sparkline != null || b.value.isNotEmpty || b.pair != null) {
          matrixEntries.add((s, b));
        }
      }
    }
    final useMatrix = matrixEntries.length >= 2;
    final matrixSet = useMatrix
        ? {for (final e in matrixEntries) e.$1}
        : const <PosterSection>{};

    // Sections already fully represented in the 2×2 matrix don't need to repeat
    // below, except disk (when mount rows are present), GPU (when model name
    // or VRAM note is present), and memory (when paired with swap and
    // multi-segment breakdown is available).
    final detailBlocks = [
      for (final entry in blocks)
        if (!matrixSet.contains(entry.$1) ||
            (entry.$1 == PosterSection.disk && entry.$2.rows.isNotEmpty) ||
            (entry.$1 == PosterSection.gpu &&
                (entry.$2.title != null || entry.$2.note != null)) ||
            (entry.$1 == PosterSection.mem &&
                entry.$2.segments.length > 1 &&
                shown.contains(PosterSection.swap)))
          entry,
    ];

    return Container(
      width: width,
      padding: _isCrisp
          ? const EdgeInsets.fromLTRB(16, 16, 16, 13)
          : const EdgeInsets.all(15),
      // Square: the image is the poster, and rounded corners would leave
      // transparent pixels around it.
      color: scheme.surface,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: scheme.onSurface, fontSize: 13),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(scheme),
            if (useMatrix) ...[
              if (!_isCrisp) const SizedBox(height: 9),
              _matrixGrid(scheme, matrixEntries),
            ],
            ..._detailList(scheme, detailBlocks, hasAbove: useMatrix),
            _foot(scheme),
          ],
        ),
      ),
    );
  }

  Widget _head(ColorScheme scheme) {
    final hairline = scheme.outlineVariant.withValues(alpha: 0.52);
    final subStyle = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    final transportLabel = poster.latencyMs != null
        ? '${poster.transport} · ${poster.latencyMs}ms'
        : poster.transport;
    final transportTone = poster.stale ? ReadoutVerdict.warn : ReadoutVerdict.ok;
    final showHost = !hideHost &&
        poster.host != null &&
        poster.host!.isNotEmpty &&
        poster.host != poster.name;
    final showIp = !hideHost && poster.publicIp != null && poster.publicIp!.isNotEmpty;
    final uptimeText = poster.uptime ?? poster.line;

    return Container(
      padding: _isCrisp
          ? const EdgeInsets.only(bottom: 11)
          : const EdgeInsets.fromLTRB(2, 2, 2, 4),
      decoration: _isCrisp
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(color: scheme.onSurface, width: 1.5),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              Expanded(
                child: Text(
                  hideName ? libL10n.server : poster.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(_isCrisp ? 4 : 999),
                ),
                child: Text(
                  _isCrisp ? range.toUpperCase() : range,
                  style: TextStyle(
                    fontSize: _isCrisp ? 10 : 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                    letterSpacing: _isCrisp ? 0.5 : 0,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 7,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!hideSystem && poster.system != null)
                Text(poster.system!, style: subStyle),
              if (showHost) _FactChip(text: poster.host!, crisp: _isCrisp, hairline: hairline),
              if (showIp) _FactChip(text: poster.publicIp!, crisp: _isCrisp, hairline: hairline),
              if (uptimeText != null && uptimeText.isNotEmpty)
                Text(uptimeText, style: subStyle),
              _FactChip(
                text: transportLabel,
                crisp: _isCrisp,
                hairline: hairline,
                tone: transportTone,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _matrixGrid(
    ColorScheme scheme,
    List<(PosterSection, PosterBlock)> entries,
  ) {
    final rows = <Widget>[];
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);
    for (var i = 0; i < entries.length; i += 2) {
      final left = entries[i];
      final right = i + 1 < entries.length ? entries[i + 1] : null;
      if (_isCrisp) {
        rows.add(
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: hairline)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      padding: right != null
                          ? const EdgeInsets.fromLTRB(0, 10, 11, 10)
                          : const EdgeInsets.symmetric(vertical: 10),
                      decoration: right != null
                          ? BoxDecoration(
                              border: Border(right: BorderSide(color: hairline)),
                            )
                          : null,
                      child: _MatrixTile(entry: left, crisp: true),
                    ),
                  ),
                  if (right != null)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(11, 10, 0, 10),
                        child: _MatrixTile(entry: right, crisp: true),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      } else {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: 7));
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Expanded(child: _MatrixTile(entry: left, crisp: false)),
                if (right != null)
                  Expanded(child: _MatrixTile(entry: right, crisp: false)),
              ],
            ),
          ),
        );
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  List<Widget> _detailList(
    ColorScheme scheme,
    List<(PosterSection, PosterBlock)> blocks, {
    required bool hasAbove,
  }) {
    if (blocks.isEmpty) return const [];
    final rows = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final entry = blocks[i];
      final next = i + 1 < blocks.length ? blocks[i + 1] : null;
      if (!_isCrisp && entry.$1.half && next != null && next.$1.half) {
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Expanded(child: _Section(entry, crisp: false)),
                Expanded(child: _Section(next, crisp: false)),
              ],
            ),
          ),
        );
        i++;
      } else {
        rows.add(_Section(entry, crisp: _isCrisp));
      }
    }
    return [
      for (final (i, row) in rows.indexed) ...[
        if (!_isCrisp && (hasAbove || i > 0)) const SizedBox(height: 7),
        row,
      ],
    ];
  }

  Widget _foot(ColorScheme scheme) {
    final style = TextStyle(
      fontSize: 11,
      fontFamily: 'monospace',
      color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
    );
    return Padding(
      padding: _isCrisp
          ? const EdgeInsets.only(top: 10)
          : const EdgeInsets.fromLTRB(2, 11, 2, 0),
      child: Row(
        children: [
          Container(
            width: 15,
            height: 15,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(_isCrisp ? 3 : 4),
            ),
            child: Text(
              'S',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                height: 1,
                color: scheme.onPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              StatusPoster.appVersion,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            poster.at.ymdhms(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ],
      ),
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({
    required this.text,
    required this.crisp,
    required this.hairline,
    this.tone,
  });

  final String text;
  final bool crisp;
  final Color hairline;
  final ReadoutVerdict? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final toneColor = tone?.color(scheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: toneColor != null
            ? toneColor.withValues(alpha: 0.14)
            : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(crisp ? 4 : 6),
        border: toneColor == null ? Border.all(color: hairline, width: 0.8) : null,
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10.5,
          fontFamily: 'monospace',
          fontWeight: toneColor != null ? FontWeight.w600 : FontWeight.w400,
          color: toneColor ?? scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _MatrixTile extends StatelessWidget {
  const _MatrixTile({required this.entry, required this.crisp});

  final (PosterSection, PosterBlock) entry;
  final bool crisp;

  @override
  Widget build(BuildContext context) {
    final (section, b) = entry;
    final scheme = Theme.of(context).colorScheme;
    final accent = b.accent ?? scheme.primary;
    final headline = switch (b.pair) {
      final pair? => pair.a.value,
      null when b.value.isNotEmpty => b.value,
      null when b.rows.isNotEmpty => b.rows.first.value.split(' · ').last,
      _ => '-',
    };
    final sub = switch (b.pair) {
      final pair? => '↑ ${pair.b.value}',
      null => b.aside ?? b.note ?? (b.rows.isNotEmpty ? b.rows.first.name : ''),
    };
    final spark = b.sparkline != null
        ? MetricChartSpec(
            series: b.sparkline!.series,
            format: b.sparkline!.format,
            times: b.sparkline!.times,
            binaryScale: b.sparkline!.binaryScale,
            height: 36,
            axis: 0,
            areaFill: !crisp,
          )
        : null;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Row(
          spacing: 5,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            Expanded(
              child: Text(
                crisp ? section.label.toUpperCase() : section.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: crisp ? 10 : 11,
                  fontWeight: crisp ? FontWeight.w700 : FontWeight.w600,
                  letterSpacing: crisp ? 0.6 : 0,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (b.verdict case final v?)
              Flexible(
                child: _VerdictPill(
                  text: v.text,
                  tone: v.tone,
                  crisp: crisp,
                ),
              ),
          ],
        ),
        Text(
          headline,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            height: 1.1,
            letterSpacing: -0.3,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        if (spark != null)
          crisp
              ? IgnorePointer(child: MetricChart(spark))
              : Container(
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 3),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: IgnorePointer(child: MetricChart(spark)),
                )
        else if (b.segments.isNotEmpty)
          _SegmentedBar(segments: b.segments, crisp: crisp)
        else if (b.percent case final p?)
          _Bar(p, color: accent, crisp: crisp),
        if (sub.isNotEmpty)
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontFamily: 'monospace',
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );

    if (crisp) return content;

    return Container(
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.38)),
      ),
      child: content,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.entry, {required this.crisp});

  final (PosterSection, PosterBlock) entry;
  final bool crisp;

  @override
  Widget build(BuildContext context) {
    final (section, b) = entry;
    final scheme = Theme.of(context).colorScheme;
    final accent = b.accent ?? scheme.primary;
    final sub = TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant);
    const big = TextStyle(
      fontSize: 25,
      fontWeight: FontWeight.w600,
      height: 1.15,
      letterSpacing: -0.4,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);

    final chartSpec = b.chart != null
        ? MetricChartSpec(
            series: b.chart!.series,
            format: b.chart!.format,
            times: b.chart!.times,
            binaryScale: b.chart!.binaryScale,
            height: b.chart!.height,
            areaFill: !crisp,
          )
        : null;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Row(
          spacing: 6,
          children: [
            if (!crisp) Icon(section.icon, size: 15, color: accent),
            Expanded(
              child: Text(
                crisp
                    ? [section.label, ?b.title].join(' · ').toUpperCase()
                    : [section.label, ?b.title].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: crisp
                    ? TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: scheme.onSurfaceVariant,
                      )
                    : TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
              ),
            ),
            if (b.verdict case final v?)
              Flexible(
                child: _VerdictPill(
                  text: v.text,
                  tone: v.tone,
                  crisp: crisp,
                ),
              )
            else if (b.aside case final aside?)
              Flexible(
                child: Text(
                  aside,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sub.copyWith(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
          ],
        ),
        if (b.pair case final pair?)
          Row(
            children: [
              for (final r in [pair.a, pair.b])
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.value, style: big.copyWith(fontSize: 19)),
                      Text(r.name, style: sub),
                    ],
                  ),
                ),
            ],
          )
        else if (b.value.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.value, style: big),
                    if (b.percent == null && b.segments.isEmpty && b.note != null)
                      Text(b.note!, style: sub),
                  ],
                ),
              ),
              if (b.bars.isNotEmpty) _Cores(b.bars, color: accent),
            ],
          )
        else if (b.note != null && b.percent == null && b.segments.isEmpty)
          Text(b.note!, style: sub),
        if (b.segments.isNotEmpty) ...[
          _SegmentedBar(segments: b.segments, crisp: crisp),
          if (b.note case final note?) Text(note, style: sub),
        ] else if (b.percent case final p?) ...[
          _Bar(p, color: accent, crisp: crisp),
          if (b.note case final note?) Text(note, style: sub),
        ],
        for (final r in b.rows)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      r.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      r.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: sub.copyWith(fontFamily: 'monospace', fontSize: 11),
                    ),
                  ),
                ],
              ),
              if (r.percent case final p?)
                _Bar(
                  p,
                  color: p >= 0.85 ? ReadoutVerdict.warn.color(scheme) : accent,
                  crisp: crisp,
                ),
            ],
          ),
        // A picture: a tooltip under the pointer would be saved with it.
        if (chartSpec != null)
          crisp
              ? IgnorePointer(child: MetricChart(chartSpec))
              : Container(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  child: IgnorePointer(child: MetricChart(chartSpec)),
                ),
      ],
    );

    if (crisp) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: hairline)),
        ),
        child: body,
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.38)),
      ),
      child: body,
    );
  }
}

class _VerdictPill extends StatelessWidget {
  const _VerdictPill({
    required this.text,
    required this.tone,
    required this.crisp,
  });

  final String text;
  final ReadoutVerdict tone;
  final bool crisp;

  @override
  Widget build(BuildContext context) {
    final color = tone.color(Theme.of(context).colorScheme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(crisp ? 4 : 999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _SegmentedBar extends StatelessWidget {
  const _SegmentedBar({required this.segments, required this.crisp});

  final List<PosterBarSegment> segments;
  final bool crisp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = crisp ? 3.5 : 5.5;
    return ClipRRect(
      borderRadius: BorderRadius.circular(crisp ? 0 : 3),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (_, cons) {
            final totalW = cons.maxWidth;
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(color: scheme.surfaceContainerHighest),
                ),
                Row(
                  children: [
                    for (final s in segments)
                      if (s.fraction > 0)
                        SizedBox(
                          width: totalW * s.fraction.clamp(0.0, 1.0),
                          height: height,
                          child: ColoredBox(color: s.color),
                        ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, {required this.color, required this.crisp});

  final double value;
  final Color color;
  final bool crisp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(crisp ? 0 : 3),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: crisp ? 3.5 : 5,
        color: color,
        backgroundColor: scheme.surfaceContainerHighest,
      ),
    );
  }
}

/// A column a core, filled to its load now.
class _Cores extends StatelessWidget {
  const _Cores(this.loads, {required this.color});

  final List<double> loads;
  final Color color;

  /// More than this and the columns get too thin to read; the average says
  /// the rest.
  static const _max = 16;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warnColor = ReadoutVerdict.warn.color(scheme);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 4,
      children: [
        for (final load in loads.take(_max))
          Container(
            width: 5,
            height: 30,
            alignment: Alignment.bottomCenter,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(2),
            ),
            child: FractionallySizedBox(
              heightFactor: load.clamp(0.08, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: load >= 0.85 ? warnColor : color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
