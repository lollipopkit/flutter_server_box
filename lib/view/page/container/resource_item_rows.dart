import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/app/menu/container.dart';
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/view/page/container/resource_common.dart';
import 'package:server_box/view/page/container/resource_metrics.dart';

/// The column widths the header and every row share.
///
/// Sharing them is the whole point: this is a table rather than a list of
/// cards so that a column of percentages can be read straight down without
/// reading any of the names beside them.
const _kColCpu = 84.0;
const _kColMem = 84.0;
const _kColNet = 104.0;
const _kColDisk = 104.0;
const _kColUptime = 88.0;

/// Below this the fixed columns leave the name nothing to live in, and the
/// table gives way to one stacked row per container.
const kContainerTableWideWidth = 780.0;

Widget containerTableLine({
  required Widget name,
  required Widget cpu,
  required Widget mem,
  required Widget net,
  required Widget disk,
  required Widget uptime,
  required Widget menu,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: name),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColCpu, child: cpu),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColMem, child: mem),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColNet, child: net),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColDisk, child: disk),
      const SizedBox(width: containerColGap),
      SizedBox(width: _kColUptime, child: uptime),
      const SizedBox(width: containerColGap),
      SizedBox(width: containerColMenu, child: menu),
    ],
  );
}

/// One container as a table line, its numbers under the header's columns.
class ContainerTableRow extends StatelessWidget {
  final ContainerPs item;
  final Widget trailing;

  const ContainerTableRow({
    required this.item,
    required this.trailing,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final id = item.id ?? item.name ?? 'unknown';
    final running = item.status.isRunning;
    final data = ContainerResourceData.from(item);
    final badge = containerStateBadge(item);

    return Padding(
      key: ValueKey('container-table-row-$id'),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      child: containerTableLine(
        name: Row(
          children: [
            StatusDot(running: running),
            const SizedBox(width: 9),
            Flexible(
              flex: 2,
              child: Text(
                item.name ?? libL10n.unknown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: running ? null : scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              flex: 3,
              child: Text(
                item.ports == null
                    ? (item.image ?? libL10n.unknown)
                    : '${item.image ?? libL10n.unknown} · ${item.ports}',
                key: ValueKey('container-identity-$id'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: containerMonoGrey(11),
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 9),
              StateBadge(
                key: ValueKey('container-state-badge-$id'),
                label: badge,
              ),
            ],
          ],
        ),
        cpu: PercentCell(
          key: ValueKey('container-metric-$id-cpu'),
          percent: data.cpuPercent,
        ),
        mem: PercentCell(
          key: ValueKey('container-metric-$id-memory'),
          percent: data.memoryPercent,
        ),
        net: PairCell(
          key: ValueKey('container-metric-$id-network'),
          values: data.network,
        ),
        disk: PairCell(
          key: ValueKey('container-metric-$id-disk'),
          values: data.disk,
        ),
        uptime: Text(
          containerUptimeLabel(item),
          key: ValueKey('container-status-$id'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: 12,
            color: scheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        menu: trailing,
      ),
    );
  }
}

/// The same container stacked, for a column too narrow for the table: the
/// four metrics become one line, and the actions a stopped one needs take the
/// place of the numbers it has none of.
class ContainerCompactRow extends StatelessWidget {
  final ContainerPs item;
  final Widget trailing;
  final ContainerQuickActionHandler? onQuickAction;

  const ContainerCompactRow({
    required this.item,
    required this.trailing,
    required this.onQuickAction,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final id = item.id ?? item.name ?? 'unknown';
    final running = item.status.isRunning;
    final metrics = running
        ? ContainerResourceData.from(item).compactLine()
        : null;

    // The menu button is 38pt tall against a 20pt name, so leaving it inside
    // the first line made the line 38 and pushed the name 9pt down — the row
    // then had 18 above its text and 9 below it. Keeping it in the outer row,
    // top-aligned, lets its own tap padding overlap the row's instead of
    // adding to it, and the column's padding is what spaces the text.
    return Row(
      key: ValueKey('container-row-$id'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 9, 0, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusDot(running: running),
                    UIs.width7,
                    Expanded(
                      child: Text(
                        item.name ?? libL10n.unknown,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: running ? null : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  item.ports == null
                      ? (item.image ?? libL10n.unknown)
                      : '${item.image ?? libL10n.unknown} · ${item.ports}',
                  key: ValueKey('container-identity-$id'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: containerMonoGrey(11),
                ),
                if (metrics != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    metrics,
                    key: ValueKey('container-metrics-line-$id'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else if (!running) ...[
                  const SizedBox(height: 5),
                  _ContainerQuickActions(
                    item: item,
                    onQuickAction: onQuickAction,
                    includeRemove: false,
                  ),
                ],
              ],
            ),
          ),
        ),
        UIs.width7,
        Padding(
          padding: const EdgeInsets.only(right: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                containerUptimeLabel(item),
                key: ValueKey('container-status-$id'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text11Grey.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ],
    );
  }
}

/// Start / Logs, offered where a stopped container's metrics would be.
///
/// Remove is left off: it is the one action here that cannot be undone, and
/// it would sit a chip's width from Start.
class _ContainerQuickActions extends StatelessWidget {
  final ContainerPs item;
  final ContainerQuickActionHandler? onQuickAction;
  final bool includeRemove;

  const _ContainerQuickActions({
    required this.item,
    required this.onQuickAction,
    required this.includeRemove,
  });

  @override
  Widget build(BuildContext context) {
    final handler = onQuickAction;
    if (handler == null) return UIs.placeholder;

    final scheme = context.theme.colorScheme;
    final offered = ContainerMenu.items(item.status);
    final actions = [
      if (offered.contains(ContainerMenu.start)) ContainerMenu.start,
      if (offered.contains(ContainerMenu.logs)) ContainerMenu.logs,
      if (includeRemove && offered.contains(ContainerMenu.rm)) ContainerMenu.rm,
    ];
    if (actions.isEmpty) return UIs.placeholder;

    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final action in actions)
          ActionChip(
            key: ValueKey(
              'container-quick-${action.name}-${item.id ?? item.name}',
            ),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            avatar: Icon(
              action.icon,
              size: 15,
              color: action == ContainerMenu.rm ? scheme.error : null,
            ),
            label: Text(action.toStr),
            labelStyle: TextStyle(
              fontSize: 12,
              color: action == ContainerMenu.rm ? scheme.error : null,
            ),
            backgroundColor: action == ContainerMenu.start
                ? scheme.primaryContainer
                : null,
            side: action == ContainerMenu.start ? BorderSide.none : null,
            onPressed: () => handler(action, item),
          ),
      ],
    );
  }
}
