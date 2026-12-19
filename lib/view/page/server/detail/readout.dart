import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/built_from.dart';

/// What a card's chip says about the thing the card names.
///
/// A verdict, not a state: the chip exists so that a card of six S.M.A.R.T.
/// devices can be read without reading the six rows. Colour is never the only
/// carrier — the chip always has words in it, and the rows have their own.
enum ReadoutVerdict {
  ok,
  warn,
  bad,

  /// Nothing to say about this one — a RAID set has no SMART data rather than
  /// bad SMART data, and a stopped guest is not a guest with a problem.
  idle;

  Color color(ColorScheme scheme) => switch (this) {
    ok => const Color(0xFF22C55E),
    warn => const Color(0xFFF59E0B),
    bad => scheme.error,
    idle => scheme.outline,
  };
}

/// How wide a column of cards wants to be.
///
/// Under this they stop being readable: a card is a table of a name and a
/// reading, and at half of it the names wrap and the readings ellipsise. The
/// grid takes one column instead, which is what a phone gets.
const _kCardColumnWidth = 340.0;

/// How many rows a card lists before its footer takes over.
///
/// A card is a summary: enough to recognise the answer, a last line saying
/// how much was left out, and a row listing the rest on demand.
const kReadoutCardRows = 6;

/// One card: a conclusion, a few lines of detail, and a last line saying
/// what is not on screen.
///
/// Every card below the metric rows is this shape, because what they have in
/// common is that none of them is a value with a line behind it — a table, a
/// set of guests, a one-off reading — and what is wanted first from all of
/// them is the verdict rather than the table.
///
/// The glyph at the end of the title row says what tapping does, and there
/// are only three answers: `expand_more` opens the detail in place,
/// `chevron_right` leaves for a page of its own, and nothing at all means
/// there is nothing to open. [onTap] chooses the second; [rows] with no
/// [onTap] the first.
///
/// Whether it is open is not the card's to keep — see [expanded].
class ServerDetailReadoutCard extends StatelessWidget {
  const ServerDetailReadoutCard({
    super.key,
    required this.icon,
    required this.title,
    this.style = StatusLayoutStyle.bento,
    this.showIcon = false,
    this.meta,
    this.mark,
    this.verdict,
    this.headline,
    this.header,
    this.rows = const [],
    this.extra = const [],
    this.footer = '',
    this.inlineFooter,
    this.onTap,
    this.expanded = false,
    this.onToggle,
    this.full = false,
    this.onFull,
  });

  final IconData icon;
  final String title;
  final StatusLayoutStyle style;

  /// Whether to render the leading [icon] in Bento mode.
  final bool showIcon;

  /// Subtle right-aligned count/meta text on the header row (e.g. "3 mounts · 3 drives").
  final String? meta;

  /// Drawn after [title], on its line — a [BetaTag], or whatever else says
  /// something about the name rather than about the card's reading.
  ///
  /// Beside the name and not appending to it: a suffix is part of what the
  /// title is, so it ellipsises with it and reads as part of the feature's
  /// name. A card expanded every time the page opens would also be saying it
  /// in the one place nobody goes looking for it.
  final Widget? mark;

  /// The chip beside the title.
  final ({String text, ReadoutVerdict tone})? verdict;

  /// The conclusion under the title, and what it is out of.
  final ({String value, String note})? headline;

  /// Optional column header rendered directly above [rows] when expanded,
  /// excluded from [kReadoutCardRows] counting and Crisp row dividers.
  final Widget? header;

  /// The detail, of which the first [kReadoutCardRows] are shown unless
  /// [full].
  final List<Widget> rows;

  /// Below [rows] and never cut off with them.
  final List<Widget> extra;

  /// The last line, saying what is not on screen.
  final String footer;

  /// Optional persistent footer rendered below the collapsible body (e.g.
  /// blended inline plugin slots) so collapsing the card never unmounts it.
  final Widget? inlineFooter;

  /// Where the card leads, for one that leaves for a page of its own.
  final VoidCallback? onTap;

  /// Whether the detail is showing, for a card that opens in place.
  ///
  /// Held by whoever builds the card rather than by the card, because a card
  /// does not outlive a refresh — see `_cardsOpen` on the server page.
  final bool expanded;

  /// What pressing the title does to a card that opens in place.
  final VoidCallback? onToggle;

  /// Whether every one of [rows] is showing, held like [expanded].
  final bool full;

  /// What pressing the row under cut-off [rows] does.
  final VoidCallback? onFull;

  /// Whether a card with these opens in place: it has something to open, and
  /// is not a way to somewhere else.
  static bool expandable({
    VoidCallback? onTap,
    Widget? header,
    List<Widget> rows = const [],
    List<Widget> extra = const [],
  }) =>
      onTap == null && (header != null || rows.isNotEmpty || extra.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final verdict = this.verdict;
    final headline = this.headline;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(alpha: 0.48);
    final expandable = ServerDetailReadoutCard.expandable(
      onTap: onTap,
      header: header,
      rows: rows,
      extra: extra,
    );
    final open =
        (expandable && expanded) ||
        (onTap != null && (header != null || extra.isNotEmpty));

    final collapsedOnly = !open && headline == null && footer.isEmpty;
    final hasTrailing =
        (meta != null && meta!.isNotEmpty) ||
        verdict != null ||
        onTap != null ||
        expandable;
    final head = Padding(
      padding: isCrisp
          ? EdgeInsets.fromLTRB(
              4,
              collapsedOnly ? 10 : 11,
              4,
              collapsedOnly ? 10 : (headline == null ? 9 : 7),
            )
          : EdgeInsets.fromLTRB(
              16,
              collapsedOnly ? 13 : 14,
              14,
              collapsedOnly ? 13 : (headline == null ? 10 : 8),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (_, cons) => Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (!isCrisp && showIcon) ...[
                  Icon(icon, size: 16, color: scheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          isCrisp ? title.toUpperCase() : title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: isCrisp
                              ? TextStyle(
                                  fontSize: 11,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: scheme.onSurface,
                                )
                              : const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                ),
                        ),
                      ),
                      if (mark case final mark?) ...[
                        const SizedBox(width: 7),
                        mark,
                      ],
                    ],
                  ),
                ),
                if (hasTrailing) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: cons.maxWidth.isFinite
                          ? cons.maxWidth * 0.55
                          : double.infinity,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (meta case final metaText?
                            when metaText.isNotEmpty)
                          Flexible(
                            child: Text(
                              metaText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              style: UIs.text11Grey.copyWith(
                                height: 1.2,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        if (verdict != null) ...[
                          if (meta != null && meta!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: cons.maxWidth.isFinite
                                    ? (cons.maxWidth * 0.55 - 28).clamp(
                                        0.0,
                                        cons.maxWidth * 0.36,
                                      )
                                    : double.infinity,
                              ),
                              child: _verdictChip(
                                verdict,
                                scheme,
                                crisp: isCrisp,
                              ),
                            ),
                          ] else
                            Flexible(
                              child: _verdictChip(
                                verdict,
                                scheme,
                                crisp: isCrisp,
                              ),
                            ),
                        ],
                        if (onTap != null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right,
                            size: 17,
                            color: UIs.textGrey.color,
                          ),
                        ] else if (expandable) ...[
                          const SizedBox(width: 4),
                          AnimatedRotation(
                            turns: open ? 0.5 : 0,
                            duration: context.motion(Durations.short3),
                            child: Icon(
                              Icons.expand_more,
                              size: 16,
                              color: UIs.textGrey.color?.withValues(
                                alpha: open ? 0.45 : 0.8,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (headline != null) ...[
            const SizedBox(height: 5),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  flex: 2,
                  child: Text(
                    headline.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCrisp ? 20 : 21,
                      fontWeight: isCrisp ? FontWeight.w600 : FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (headline.note.isNotEmpty) ...[
                  const SizedBox(width: 9),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        headline.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UIs.text12Grey,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );

    final shownRows = full ? rows : rows.take(kReadoutCardRows).toList();
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onTap != null || expandable)
          InkWell(
            onTap: onTap ?? onToggle,
            borderRadius: isCrisp ? BorderRadius.circular(6) : null,
            child: head,
          )
        else
          head,
        // The rows themselves are already laid out; what animates is how
        // much of them the card shows.
        AnimatedSize(
          duration: context.motion(Durations.short4),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ?header,
                    for (final (i, row) in shownRows.indexed) ...[
                      if (isCrisp && i > 0)
                        Divider(height: 1, thickness: 0.6, color: hairline),
                      row,
                    ],
                    if (rows.length > kReadoutCardRows)
                      InkWell(
                        onTap: onFull,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            isCrisp ? 4 : 17,
                            7,
                            isCrisp ? 4 : 17,
                            7,
                          ),
                          child: Text(
                            full ? libL10n.fold : l10n.showAllFmt(rows.length),
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ...extra,
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
        if (footer.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              isCrisp ? 4 : 17,
              7,
              isCrisp ? 4 : 17,
              isCrisp ? 10 : 13,
            ),
            child: Text(footer, style: UIs.text11Grey),
          ),
        ?inlineFooter,
      ],
    );

    if (isCrisp) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: hairline, width: 1),
          ),
        ),
        child: content,
      );
    }

    return CardX(
      radius: BorderRadius.circular(14),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: footer.isEmpty && inlineFooter == null && open ? 8 : 0,
        ),
        child: content,
      ),
    );
  }
}

Widget _verdictChip(
  ({String text, ReadoutVerdict tone}) verdict,
  ColorScheme scheme, {
  bool crisp = false,
}) {
  final color = verdict.tone.color(scheme);
  if (crisp) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            verdict.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Text(
      verdict.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11, color: color),
    ),
  );
}

/// One line of a card's detail: what it is, what it is at, and — where the
/// line leads somewhere — that it does.
///
/// The dot is a second carrier for the verdict the value already states in
/// words ("PASSED", "running"), not the only one.
///
/// Kept between polls while it says the same thing, unless it leads
/// somewhere: where it leads is a closure over the status it was built
/// from, and a kept row would open the one from however many polls ago. See
/// [BuiltFrom].
class ServerDetailReadoutRow extends StatelessWidget {
  const ServerDetailReadoutRow({
    super.key,
    required this.k,
    required this.v,
    this.sub,
    this.dot,
    this.onTap,
    this.style = StatusLayoutStyle.bento,
  });

  final String k;
  final String v;
  final String? sub;
  final Color? dot;
  final VoidCallback? onTap;
  final StatusLayoutStyle style;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    if (onTap != null) return _body(onTap);
    return BuiltFrom(
      [k, v, sub, dot, style],
      builder: (_) => _body(null),
    );
  }

  Widget _body(VoidCallback? onTap) {
    final sub = this.sub;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final body = Padding(
      padding: EdgeInsets.fromLTRB(
        isCrisp ? 4 : 17,
        7,
        isCrisp ? (onTap == null ? 4 : 2) : (onTap == null ? 17 : 9),
        7,
      ),
      child: Row(
        children: [
          if (dot != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text13,
                ),
                if (sub != null)
                  // One line, cut where it runs out. A row that wraps is two
                  // rows tall for one reading, and in a column of them the
                  // next name is no longer where the eye expects it.
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text11Grey,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 13),
          // Its half of the row, filled and set to the right, so nothing is
          // left over: a loose value left room that landed after the last
          // child, short of the edge the readings line up on, and spread
          // between the children instead it came between a dot and its name.
          Expanded(
            child: Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: UIs.text13Grey,
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 17, color: UIs.textGrey.color),
        ],
      ),
    );
    if (onTap == null) return body;
    return InkWell(onTap: onTap, child: body);
  }
}

/// The cards laid out in as many columns as there is room for.
///
/// Round-robin rather than shortest-column-first: a card's height is not
/// known before it is laid out, and the balanced version moves a card to the
/// other column when the machine it describes grows a row — which on a page
/// that refreshes every few seconds is a card that will not stay still.
class ServerDetailCardGrid extends StatelessWidget {
  const ServerDetailCardGrid({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return UIs.placeholder;
    return LayoutBuilder(
      builder: (_, cons) {
        const gap = 13.0;
        final columns = ((cons.maxWidth + gap) / (_kCardColumnWidth + gap))
            .floor()
            .clamp(1, 2);
        if (columns == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cards,
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var col = 0; col < columns; col++) ...[
              if (col > 0) const SizedBox(width: gap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = col; i < cards.length; i += columns) cards[i],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Sliver counterpart of [ServerDetailCardGrid] that lazily virtualizes
/// single-column card lists on mobile via [SliverList.builder] while keeping
/// the balanced 2-column layout on wide viewports.
class SliverServerDetailCardGrid extends StatelessWidget {
  const SliverServerDetailCardGrid({super.key, required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverLayoutBuilder(
      builder: (_, cons) {
        const gap = 13.0;
        final columns = ((cons.crossAxisExtent + gap) /
                (_kCardColumnWidth + gap))
            .floor()
            .clamp(1, 2);
        if (columns == 1) {
          final keyIndex = <Key, int>{};
          for (var i = 0; i < cards.length; i++) {
            final k = cards[i].key;
            if (k != null) keyIndex[k] = i;
          }
          return SliverList.builder(
            itemCount: cards.length,
            itemBuilder: (_, i) => cards[i],
            findChildIndexCallback: keyIndex.isEmpty
                ? null
                : (key) => keyIndex[key],
          );
        }
        return SliverToBoxAdapter(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: gap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = col; i < cards.length; i += columns)
                        cards[i],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// How much of a list is on screen, said whether or not any of it is
/// missing.
///
/// A card that lists three of six devices and says nothing about the other
/// three is read as a host with three devices — and one that goes quiet
/// when it is showing everything leaves the reader counting rows to find
/// out. [what] is the noun the card is a list of.
/// [full] is the card's own.
String readoutCountNote(int total, String what, {bool full = false}) =>
    full || total <= kReadoutCardRows
    ? l10n.countOfFmt(total, what)
    : l10n.shownOfFmt(kReadoutCardRows, total, what);

/// The footer line: the parts a card has, in the order it has them.
String readoutFooter(List<String> parts) =>
    parts.where((e) => e.isNotEmpty).join(' · ');

/// A command's output split into the lines a card row draws.
///
/// **One trailing line ending is dropped first.** The output is served exactly
/// as the command printed it, so an `echo` ends in `\n`; counting that as a
/// second line would make every such row tappable and open a dialog holding
/// the one line the row already shows. Only the ending at the very end goes —
/// leading and inner blank lines stay, and a `\r\n` ending goes as a whole.
List<String> readoutCommandLines(String output) {
  var text = output;
  if (text.endsWith('\r\n')) {
    text = text.substring(0, text.length - 2);
  } else if (text.endsWith('\n')) {
    text = text.substring(0, text.length - 1);
  }
  return text.split('\n');
}
