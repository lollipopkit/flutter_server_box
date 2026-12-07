import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/service/self_addr.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/status/gpu.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/built_from.dart';

/// One line of an info card: what it is, what it is at, and whether it stays
/// off screen until asked for — see [SecretText].
typedef ServerInfoRow = ({String k, String v, bool secret});

/// A card of facts about the machine: a title, then a name and a value a line.
///
/// Built again when one of its rows says something else. What a machine is
/// built of never does, and what it is called and running changes with its
/// uptime: once a minute, on a page rebuilt every few seconds.
class ServerDetailInfoCard extends StatelessWidget {
  const ServerDetailInfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.rows,
    this.meta,
    this.style = StatusLayoutStyle.bento,
  });

  final IconData icon;
  final String title;
  final List<ServerInfoRow> rows;
  final String? meta;
  final StatusLayoutStyle style;

  /// The About card's rows: how the app reaches the machine, what the machine
  /// says of itself, and its public address.
  static List<ServerInfoRow> aboutRows(ServerState srv) {
    final ss = srv.status;
    final publicIp = SelfAddr.pick(ss.ips);
    // One row, not two: how the app reaches this machine and how long that
    // took are the same fact — a delay means nothing without knowing whether
    // it timed an HTTP request or a shell script on a loaded box.
    final connection = [
      _transportName(srv),
      if (srv.agentVersion case final version?) 'v$version',
    ].join(' ');
    return <ServerInfoRow>[
      (
        k: libL10n.conn,
        v: srv.latencyMs == null
            ? connection
            : '$connection · ${srv.latencyMs}ms',
        secret: false,
      ),
      for (final e in ss.more.entries) (k: e.key.i18n, v: e.value, secret: false),
      if (ss.kernel case final k? when k.isNotEmpty)
        (k: 'Kernel', v: k, secret: false),
      if (ss.arch case final a? when a.isNotEmpty)
        (k: 'Arch', v: a, secret: false),
      if (publicIp != null)
        (k: l10n.publicIp, v: publicIp.address, secret: true),
    ];
  }

  /// The Hardware card's rows: what the machine is built of.
  static List<ServerInfoRow> hardwareRows(ServerState srv) {
    final ss = srv.status;
    final cores = ss.cpu.coresCount;
    final usage = ss.diskUsage;
    return <ServerInfoRow>[
      if (ss.cpu.brandLabel case final brand?)
        (k: 'CPU', v: brand, secret: false),
      if (cores > 0) (k: l10n.cores, v: '×$cores', secret: false),
      if (ss.mem.total > 0)
        (k: libL10n.memory, v: (ss.mem.total * 1024).bytes2Str, secret: false),
      if (ss.swap.total > 0)
        (k: 'Swap', v: (ss.swap.total * 1024).bytes2Str, secret: false),
      if (usage != null)
        (k: libL10n.disk, v: usage.size.kb2Str, secret: false),
      // What the machine has, not what it is doing with it: the load is the
      // GPU row above, and which cards are in the box belongs with the CPU
      // and the memory.
      if (ss.gpus.isNotEmpty) (k: 'GPU', v: _modelsOf(ss.gpus), secret: false),
    ];
  }

  /// Interleaved About + Hardware rows ordered cleanly for 2-column scanning:
  /// `(OS, Kernel)`, `(Hostname, Arch)`, `(CPU, Memory)`, `(Uptime, Transport)`,
  /// followed by remaining hardware/address entries.
  static List<ServerInfoRow> combinedRows(
    ServerState srv, {
    required bool includeAbout,
  }) {
    if (!includeAbout) return hardwareRows(srv);
    final ss = srv.status;

    final out = <ServerInfoRow>[];
    final usedMore = <StatusCmdType>{};
    void addMore(StatusCmdType key) {
      final v = ss.more[key]?.trim();
      if (v != null && v.isNotEmpty) {
        out.add((k: key.i18n, v: v, secret: false));
        usedMore.add(key);
      }
    }

    final connection = [
      _transportName(srv),
      if (srv.agentVersion case final version?) 'v$version',
    ].join(' ');
    final transportRow = (
      k: libL10n.conn,
      v: srv.latencyMs == null
          ? connection
          : '$connection · ${srv.latencyMs}ms',
      secret: false,
    );
    final cores = ss.cpu.coresCount;
    final brand = ss.cpu.brandLabel;
    final brandHasCores =
        brand != null &&
        RegExp(
          r'(?:^|\s)×\d+\b|\(\s*[x×]\s*\d+\s*\)|\(\d+t\)',
          caseSensitive: false,
        ).hasMatch(brand);
    final cpuValue = [
      ?brand,
      if (cores > 0 && !brandHasCores) '(${cores}t)',
    ].join(' ');
    final memValue = ss.mem.total > 0
        ? (ss.mem.total * 1024).bytes2Str
        : null;

    addMore(StatusCmdType.sys);
    if (ss.kernel case final k? when k.isNotEmpty) {
      out.add((k: 'Kernel', v: k, secret: false));
    }
    addMore(StatusCmdType.host);
    if (ss.arch case final a? when a.isNotEmpty) {
      out.add((k: 'Arch', v: a, secret: false));
    }
    if (cpuValue.isNotEmpty) out.add((k: 'CPU', v: cpuValue, secret: false));
    if (memValue != null) {
      out.add((k: libL10n.memory, v: memValue, secret: false));
    }
    addMore(StatusCmdType.uptime);
    out.add(transportRow);

    for (final e in ss.more.entries) {
      if (!usedMore.contains(e.key) && e.value.trim().isNotEmpty) {
        out.add((k: e.key.i18n, v: e.value, secret: false));
      }
    }
    if (ss.swap.total > 0) {
      out.add((k: 'Swap', v: (ss.swap.total * 1024).bytes2Str, secret: false));
    }
    if (ss.diskUsage case final usage?) {
      out.add((k: libL10n.disk, v: usage.size.kb2Str, secret: false));
    }
    if (ss.gpus.isNotEmpty) {
      out.add((k: 'GPU', v: _modelsOf(ss.gpus), secret: false));
    }
    final publicIp = SelfAddr.pick(ss.ips);
    if (publicIp != null) {
      out.add((k: l10n.publicIp, v: publicIp.address, secret: true));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: BuiltFrom([icon, title, meta, style, ...rows], builder: _card),
    );
  }

  Widget _card(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.48 : 0.22,
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    Widget rowWidget(ServerInfoRow row) => Padding(
      key: ValueKey('info-${row.k}'),
      padding: EdgeInsets.symmetric(vertical: isCrisp ? 6 : 6),
      child: Row(
        children: [
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: Text(
                row.k,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: row.secret
                ? Align(
                    alignment: Alignment.centerRight,
                    child: SecretText(row.v),
                  )
                : Text(
                    row.v,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
        ],
      ),
    );

    final inner = LayoutBuilder(
      builder: (_, cons) {
        final minTwoColWidth = 460.0 * scale.clamp(1.0, 1.45);
        final twoCols = cons.maxWidth >= minTwoColWidth && rows.length >= 4;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isCrisp ? title.toUpperCase() : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: isCrisp
                        ? TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: scheme.onSurface,
                          )
                        : const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                  ),
                ),
                if (meta case final metaText? when metaText.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      metaText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: UIs.text11Grey.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (twoCols)
              for (var i = 0; i < rows.length; i += 2) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 0.6, color: hairline),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: rowWidget(rows[i])),
                    const SizedBox(width: 20),
                    Expanded(
                      child: i + 1 < rows.length
                          ? rowWidget(rows[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ]
            else
              for (final (i, row) in rows.indexed) ...[
                if (i > 0)
                  Divider(height: 1, thickness: 0.6, color: hairline),
                rowWidget(row),
              ],
          ],
        );
      },
    );

    if (isCrisp) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(4, 11, 4, 4),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: hairline, width: 1)),
        ),
        child: inner,
      );
    }

    return CardX(
      radius: BorderRadius.circular(14),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.28),
            width: 0.9,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: inner,
        ),
      ),
    );
  }
}

/// How the app reaches this machine — the transport that leads, which is
/// the one a poll uses unless it fails over.
String _transportName(ServerState srv) {
  return switch (srv.spi.transport) {
    ServerTransport.monitorHttp => 'monitor',
    ServerTransport.ssh => 'SSH',
    ServerTransport.local => 'localhost',
  };
}

/// The models in a set of cards, counted rather than repeated: two of the
/// same card is one line about a machine, and four lines of the same name is
/// four lines of nothing.
String _modelsOf(List<GpuItem> gpus) {
  final counts = <String, int>{};
  for (final gpu in gpus) {
    counts[gpu.name] = (counts[gpu.name] ?? 0) + 1;
  }
  return [
    for (final e in counts.entries) e.value > 1 ? '${e.key} ×${e.value}' : e.key,
  ].join(', ');
}

/// A value that is on screen only once someone asks for it.
///
/// A public address is not a secret — anything the server talks to already has
/// it — but it is the one line on this page that identifies the machine to
/// someone reading over a shoulder or watching a screen share, and it is on a
/// card people open for the uptime. Hidden by default costs one tap and
/// removes that.
///
/// **The row that holds this is keyed by its label**, because it is one child
/// of a list whose length is `ss.more.entries.length + 1`. Matched by index, a
/// later poll that adds a `more` entry lines it up against a different
/// subtree, the element is rebuilt from scratch, and an address the user
/// revealed hides itself again mid-session. By label rather than by value, so
/// that an address changing does not count as a different row — see
/// [ServerDetailInfoCard].
///
/// The placeholder has the same number of characters as the address, not the
/// same width — `•` is not the width of a digit in a proportional face, so
/// revealing does re-flow the row a little. Monospacing the placeholder alone
/// would swap that for a bullet run that does not look like the text it stands
/// for, which is worse on a card people are scanning.
final _secretShownProvider = NotifierProvider.autoDispose
    .family<_SecretShownNotifier, bool, Object>(_SecretShownNotifier.new);

final class _SecretShownNotifier extends Notifier<bool> {
  _SecretShownNotifier(this.key);

  final Object key;

  @override
  bool build() => false;

  void toggle() => state = !state;
}

class SecretText extends ConsumerStatefulWidget {
  const SecretText(this.value, {super.key});

  final String value;

  @override
  ConsumerState<SecretText> createState() => _SecretTextState();
}

class _SecretTextState extends ConsumerState<SecretText> {
  final _stateKey = Object();

  @override
  Widget build(BuildContext context) {
    final shown = ref.watch(_secretShownProvider(_stateKey));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Flexible, and one line: an IPv6 address is 39 characters, masked or
        // not, and at its own width it pushed the button out of the card.
        Flexible(
          child: Text(
            shown ? widget.value : '•' * widget.value.length,
            style: UIs.text13Grey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
          ),
        ),
        _button(
          icon: shown
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          tooltip: shown ? libL10n.close : libL10n.open,
          onPressed: () =>
              ref.read(_secretShownProvider(_stateKey).notifier).toggle(),
        ),
        // The value itself, whether or not it is on screen: a narrow window
        // cuts it short, and copying it is how to get the rest.
        _button(
          icon: Icons.copy_outlined,
          tooltip: libL10n.copy,
          onPressed: () {
            Pfs.copy(widget.value);
            Toast.success(libL10n.success);
          },
        ),
      ],
    );
  }

  static Widget _button({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      iconSize: 15,
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}
