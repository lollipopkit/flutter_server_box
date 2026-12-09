import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/container/ps.dart';
import 'package:server_box/data/model/container/status.dart';
import 'package:server_box/view/page/container/resource_common.dart';
import 'package:server_box/view/page/container/resource_item_rows.dart';

/// The container list: one card holding every compose project and every
/// container, as a table where the columns fit and as stacked rows where they
/// do not.
///
/// A table rather than cards because the question this page is opened with is
/// which container is busy, and that is answered by reading one column down
/// the page rather than by reading each container in turn.
class ContainerItemsView extends StatelessWidget {
  final List<ContainerPs> items;
  final ContainerItemTrailingBuilder trailingBuilder;
  final Widget? emptyState;

  /// Quick actions offered on a container that is not running, where its
  /// absent metrics leave the stacked row half empty. The table has no room
  /// for them and shows a dash per column instead.
  final ContainerQuickActionHandler? onQuickAction;

  const ContainerItemsView({
    required this.items,
    required this.trailingBuilder,
    this.emptyState,
    this.onQuickAction,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ContainerResourceList(
        children: [
          emptyState ??
              EmptyResourceCard(
                icon: OctIcons.container,
                message: context.libL10n.empty,
              ),
        ],
      );
    }

    return _ContainerTable(
      groups: _groupContainers(items),
      showGroupHeaders: true,
      trailingBuilder: trailingBuilder,
      onQuickAction: onQuickAction,
    );
  }
}

class _ContainerGroup {
  final String? project;
  final List<ContainerPs> items;

  const _ContainerGroup({required this.project, required this.items});
}

final _groupedContainersCache = Expando<List<_ContainerGroup>>();

List<_ContainerGroup> _groupContainers(List<ContainerPs> items) {
  final cached = _groupedContainersCache[items];
  if (cached != null) return cached;
  final grouped = <String?, List<ContainerPs>>{};
  for (final item in items) {
    grouped.putIfAbsent(item.project, () => []).add(item);
  }
  final keys = grouped.keys.toList()
    ..sort((a, b) {
      if (a == null) return 1;
      if (b == null) return -1;
      final lowerCmp = a.toLowerCase().compareTo(b.toLowerCase());
      if (lowerCmp != 0) return lowerCmp;
      return a.compareTo(b);
    });
  final result = keys
      .map((key) {
        final groupItems = grouped[key]!..sort(_compareContainerItems);
        return _ContainerGroup(project: key, items: groupItems);
      })
      .toList(growable: false);
  return _groupedContainersCache[items] = result;
}

int _compareContainerItems(ContainerPs a, ContainerPs b) {
  for (final fields in [
    (a.name, b.name),
    (a.id, b.id),
    (a.image, b.image),
    (a.rawStatus, b.rawStatus),
  ]) {
    final comparison = _compareContainerText(fields.$1, fields.$2);
    if (comparison != 0) return comparison;
  }
  return 0;
}

int _compareContainerText(String? a, String? b) {
  final aValue = a?.trim() ?? '';
  final bValue = b?.trim() ?? '';
  final lowerComparison = aValue.toLowerCase().compareTo(bValue.toLowerCase());
  if (lowerComparison != 0) return lowerComparison;
  return aValue.compareTo(bValue);
}

final _containerCollapsedGroupsProvider = NotifierProvider.autoDispose
    .family<_ContainerCollapsedGroupsNotifier, Set<String>, Object>(
      _ContainerCollapsedGroupsNotifier.new,
    );

final class _ContainerCollapsedGroupsNotifier extends Notifier<Set<String>> {
  _ContainerCollapsedGroupsNotifier(Object _);

  @override
  Set<String> build() => const <String>{};

  void toggle(String key) {
    final next = {...state};
    if (!next.remove(key)) next.add(key);
    state = next;
  }
}

/// Every container on the server in one card: a column header, a bar per
/// compose project, and a line per container.
class _ContainerTable extends ConsumerStatefulWidget {
  final List<_ContainerGroup> groups;
  final bool showGroupHeaders;
  final ContainerItemTrailingBuilder trailingBuilder;
  final ContainerQuickActionHandler? onQuickAction;

  const _ContainerTable({
    required this.groups,
    required this.showGroupHeaders,
    required this.trailingBuilder,
    required this.onQuickAction,
  });

  @override
  ConsumerState<_ContainerTable> createState() => _ContainerTableState();
}

sealed class _ContainerFlatEntry {
  const _ContainerFlatEntry();
}

final class _ColumnHeaderEntry extends _ContainerFlatEntry {
  const _ColumnHeaderEntry();
}

final class _GroupHeaderEntry extends _ContainerFlatEntry {
  final _ContainerGroup group;
  final bool collapsed;

  const _GroupHeaderEntry(this.group, {required this.collapsed});
}

final class _ItemRowEntry extends _ContainerFlatEntry {
  final ContainerPs item;

  const _ItemRowEntry(this.item);
}

class _ContainerTableState extends ConsumerState<_ContainerTable> {
  final _stateKey = Object();

  @override
  Widget build(BuildContext context) {
    final collapsedSet = ref.watch(
      _containerCollapsedGroupsProvider(_stateKey),
    );
    return LayoutBuilder(
      builder: (_, constraints) {
        final horizontal = containerResourceGutter(constraints.maxWidth);
        final contentWidth = constraints.maxWidth - horizontal * 2;
        final wide = contentWidth >= kContainerTableWideWidth;
        final entries = <_ContainerFlatEntry>[
          if (wide) const _ColumnHeaderEntry(),
          for (final group in widget.groups) ...[
            if (widget.showGroupHeaders &&
                (widget.groups.length > 1 || group.project != null))
              _GroupHeaderEntry(
                group,
                collapsed:
                    group.project != null &&
                    collapsedSet.contains(group.project),
              ),
            if (group.project == null || !collapsedSet.contains(group.project))
              for (final item in group.items) _ItemRowEntry(item),
          ],
        ];

        return ContainerResourceBuilderList(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final child = switch (entries[index]) {
              _ColumnHeaderEntry() => _buildColumnHeader(context),
              _GroupHeaderEntry(:final group, :final collapsed) =>
                _ContainerGroupHeader(
                  project: group.project ?? context.l10n.dockerProjectOther,
                  items: group.items,
                  collapsible: group.project != null,
                  expanded: !collapsed,
                  onToggle: group.project == null
                      ? null
                      : () => ref
                            .read(
                              _containerCollapsedGroupsProvider(
                                _stateKey,
                              ).notifier,
                            )
                            .toggle(group.project!),
                ),
              _ItemRowEntry(:final item) =>
                wide
                    ? ContainerTableRow(
                        item: item,
                        trailing: widget.trailingBuilder(item),
                      )
                    : ContainerCompactRow(
                        item: item,
                        trailing: widget.trailingBuilder(item),
                        onQuickAction: widget.onQuickAction,
                      ),
            };
            return ContainerRowCardSegment(
              index: index,
              itemCount: entries.length,
              child: child,
            );
          },
        );
      },
    );
  }

  Widget _buildColumnHeader(BuildContext context) {
    Widget label(String text, {bool trailing = true}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: trailing ? TextAlign.end : TextAlign.start,
      style: UIs.text11Grey,
    );

    return Container(
      key: const ValueKey('container-table-header'),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: containerHairlineOf(context))),
      ),
      child: containerTableLine(
        name: label(libL10n.name, trailing: false),
        cpu: label('CPU'),
        mem: label('Mem'),
        net: label('Net ↓ / ↑'),
        disk: label('Disk R / W'),
        uptime: label(libL10n.uptime),
        menu: const SizedBox.shrink(),
      ),
    );
  }
}

class _ContainerGroupHeader extends StatelessWidget {
  final String project;
  final List<ContainerPs> items;
  final bool collapsible;
  final bool expanded;
  final VoidCallback? onToggle;

  const _ContainerGroupHeader({
    required this.project,
    required this.items,
    required this.collapsible,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final running = items.where((e) => e.status.isRunning).length;
    final stopped = items.where((e) => e.status.isStopped).length;
    final unknown = items
        .where((e) => e.status == ContainerStatus.unknown)
        .length;
    final summary = [
      if (running > 0) '$running ${context.libL10n.running}',
      if (stopped > 0) '$stopped ${context.libL10n.stopped}',
      if (unknown > 0) '$unknown ${libL10n.unknown}',
    ].join(' · ');

    final bar = Container(
      key: ValueKey('container-group-header-$project'),
      color: scheme.surfaceContainer,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(
        children: [
          Icon(Icons.folder_open, size: 15, color: UIs.textGrey.color),
          UIs.width7,
          // One Expanded holding both labels, rather than a Flexible label
          // beside a Spacer: those two share the free space one to one, which
          // left the buttons stranded half way across the bar.
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    project,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                UIs.width7,
                Flexible(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text11Grey,
                  ),
                ),
              ],
            ),
          ),
          if (collapsible)
            AnimatedRotation(
              key: ValueKey('container-group-arrow-$project'),
              turns: expanded ? 0 : 0.5,
              duration: context.motion(const Duration(milliseconds: 200)),
              child: Icon(
                Icons.expand_less,
                size: 15,
                color: UIs.textGrey.color,
              ),
            ),
        ],
      ),
    );

    if (!collapsible) return bar;
    return InkWell(onTap: onToggle, child: bar);
  }
}
