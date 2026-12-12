import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/monitor/apps.dart';
import 'package:server_box/view/page/monitor/audit.dart';
import 'package:server_box/view/page/monitor/common.dart';
import 'package:server_box/view/page/monitor/live.dart';
import 'package:server_box/view/page/monitor/notices.dart';
import 'package:server_box/view/page/monitor/overview.dart';
import 'package:server_box/view/page/server/add_menu.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/swap_switcher.dart';

const _unset = Object();

final class _MonitorTabState {
  final MonitorSection section;
  final String? serverId;

  const _MonitorTabState({
    this.section = MonitorSection.overview,
    this.serverId,
  });

  _MonitorTabState copyWith({
    MonitorSection? section,
    Object? serverId = _unset,
  }) => _MonitorTabState(
    section: section ?? this.section,
    serverId: identical(serverId, _unset) ? this.serverId : serverId as String?,
  );
}

final _monitorTabProvider =
    NotifierProvider.autoDispose<_MonitorTabNotifier, _MonitorTabState>(
      _MonitorTabNotifier.new,
    );

final class _MonitorTabNotifier extends Notifier<_MonitorTabState> {
  @override
  _MonitorTabState build() => const _MonitorTabState();

  void selectSection(MonitorSection section) =>
      state = state.copyWith(section: section);

  void selectServer(String? serverId) =>
      state = state.copyWith(serverId: serverId);

  void open(MonitorSection section, String serverId) =>
      state = _MonitorTabState(section: section, serverId: serverId);
}

/// Every server reached through a `monitor` agent, from the agents' side: how
/// each agent is and what it says is wrong now, the web apps they deployed,
/// their notifications, and, one server at a time, the audit log and what is
/// signed in and open.
///
/// Two columns: the sections and the servers, and the section under a head
/// saying which servers it is for. One column is the section, with the
/// section and the server behind the bar's switcher and its server button.
class MonitorTabPage extends ConsumerWidget {
  const MonitorTabPage({super.key});

  static bool _isAgent(Spi spi) =>
      SpiRouteQuery.hasEnabledKind(spi, NodeKind.monitor);

  // Not kept alive: the home page disposes a tab off screen, and with it the
  // agents it polled.

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here, on this page's element: the pane builders run on theirs.
    final all = ref.watch(serversProvider);
    final servers = <Spi>[
      for (final id in all.serverOrder)
        if (all.servers[id] case final spi? when _isAgent(spi)) spi,
    ];
    ref.listen(serversProvider, (_, next) {
      final cur = ref.read(_monitorTabProvider).serverId;
      if (cur == null) return;
      final spi = next.servers[cur];
      if (spi == null || !_isAgent(spi)) {
        ref.read(_monitorTabProvider.notifier).selectServer(null);
      }
    });
    final tabState = ref.watch(_monitorTabProvider);
    final section = tabState.section;
    final serverId =
        tabState.serverId != null && servers.any((s) => s.id == tabState.serverId)
        ? tabState.serverId
        : null;
    final offered = {
      for (final spi in servers)
        // Joined, so it compares by value: see `MonitorOverviewNotifier.build`.
        spi.id: ref
            .watch(serverProvider(spi.id).select((s) => ([...?s.agentCapabilities?.features]..sort()).join(',')))
            .split(',')
            .toSet(),
    };
    final scope = _scope(section, serverId, servers, offered);

    return PaneSettings.listenAll((paneWidth, paneCollapsed) {
      return AdaptivePanes.detail(
        listWidth: paneWidth,
        onListWidthChanged: PaneSettings.saveWidth,
        collapsed: paneCollapsed,
        onCollapsedChanged: PaneSettings.saveCollapsed,
        collapseTooltip: libL10n.fold,
        expandTooltip: libL10n.open,
        // Never a detail of its own to open: the section is the column beside
        // the rail, and the whole tab with one column.
        detailId: null,
        onCloseDetail: () {},
        detailBuilder: (_) => _buildSection(
          ref,
          section,
          serverId,
          servers,
          scope,
          (actions, {search, searchHint}) => MonitorPaneHeader(
            title: section.label,
            subtitle: _subtitle(section, serverId, servers, scope),
            actions: actions,
            search: search,
            searchHint: searchHint,
          ),
        ),
        listBuilder: (_, split) => split
            ? _buildRail(context, ref, section, serverId, servers, scope)
            : _buildSection(
                ref,
                section,
                serverId,
                servers,
                scope,
                (actions, {search, searchHint}) =>
                    _narrowBar(context, ref, section, serverId, servers, scope, actions, search, searchHint),
              ),
      );
    });
  }

  /// The servers the section shows: every one, the one chosen, or for a
  /// scoped section the one it reads (null when none offers it).
  List<Spi> _scope(
    MonitorSection section,
    String? serverId,
    List<Spi> servers,
    Map<String, Set<String>> offered,
  ) {
    final chosen = serverId == null ? servers : servers.where((s) => s.id == serverId).toList();
    if (!section.scoped) return chosen;
    final feature = section.feature!;
    final first = chosen.firstWhereOrNull((s) => offered[s.id]?.contains(feature) ?? false);
    return [?first];
  }

  String _subtitle(MonitorSection section, String? serverId, List<Spi> servers, List<Spi> scope) {
    if (section.scoped || serverId != null) return scope.firstOrNull?.name ?? '';
    return l10n.monitorAgentsCount(servers.length);
  }

  /// The section on screen, crossing to the next when another section or
  /// server is chosen.
  Widget _buildSection(
    WidgetRef ref,
    MonitorSection section,
    String? serverId,
    List<Spi> servers,
    List<Spi> scope,
    MonitorBar bar,
  ) => SwapSwitcher(
    child: KeyedSubtree(
      key: ValueKey((section, serverId, servers.isEmpty)),
      child: _buildSectionBody(ref, section, servers, scope, bar),
    ),
  );

  Widget _buildSectionBody(
    WidgetRef ref,
    MonitorSection section,
    List<Spi> servers,
    List<Spi> scope,
    MonitorBar bar,
  ) {
    if (servers.isEmpty) {
      return Scaffold(
        appBar: bar(const []),
        body: EmptyPane(icon: Icons.monitor_heart_outlined, label: l10n.monitorNoAgents),
      );
    }
    void open(MonitorSection target, String serverId) =>
        ref.read(_monitorTabProvider.notifier).open(target, serverId);
    if (section.scoped) {
      final spi = scope.firstOrNull;
      if (spi == null) {
        return Scaffold(
          appBar: bar(const []),
          body: EmptyPane(icon: section.icon, label: l10n.monitorNotOffered),
        );
      }
      return switch (section) {
        MonitorSection.audit => MonitorAuditView(key: ValueKey('audit/${spi.id}'), spi: spi, bar: bar),
        _ => MonitorLiveView(key: ValueKey('live/${spi.id}'), spi: spi, bar: bar),
      };
    }
    return switch (section) {
      MonitorSection.overview => MonitorOverviewView(servers: scope, bar: bar, onOpen: open),
      MonitorSection.apps => MonitorAppsView(servers: scope, bar: bar),
      _ => MonitorNoticesView(servers: scope, bar: bar),
    };
  }

  /// One column: the section on the left, opening the rest; which server
  /// beside the section's own actions.
  PreferredSizeWidget _narrowBar(
    BuildContext context,
    WidgetRef ref,
    MonitorSection section,
    String? serverId,
    List<Spi> servers,
    List<Spi> scope,
    List<BarAction> actions,
    InlineSearchController? search,
    String? searchHint,
  ) {
    final server = section.scoped || serverId != null ? scope.firstOrNull?.name : null;
    return SwitcherBar(
      search: search,
      searchHint: searchHint,
      switcher: SessionSwitcherLabel(
        name: section.label,
        icon: section.icon,
        onTap: () => _pickSection(context, ref, section),
      ),
      actions: [
        if (search != null) BarAction(icon: Icons.search, label: libL10n.search, onTap: search.start),
        if (servers.length > 1)
          BarAction(
            icon: Icons.dns_outlined,
            label: server ?? libL10n.all,
            color: server == null ? null : Theme.of(context).colorScheme.primary,
            onTap: () => _pickServer(context, ref, section, serverId, scope),
          ),
        ...actions,
      ],
    );
  }

  Widget _buildRail(
    BuildContext context,
    WidgetRef ref,
    MonitorSection currentSection,
    String? serverId,
    List<Spi> servers,
    List<Spi> scope,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(_monitorTabProvider.notifier);
    var alerts = 0;
    var unread = 0;
    final firing = <String, int>{};
    for (final spi in servers) {
      final state = ref.watch(monitorOverviewProvider(spi.id));
      firing[spi.id] = state.alerts?.alerts.length ?? 0;
      if (serverId != null && spi.id != serverId) continue;
      alerts += firing[spi.id]!;
      unread += state.notices?.unread ?? 0;
    }
    Widget? count(int n, {Color? color}) => n <= 0
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: (color ?? scheme.primary).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              '$n',
              style: TextStyle(color: color ?? scheme.primary, fontWeight: FontWeight.w600, fontSize: 12),
            ),
          );
    final shown = currentSection.scoped ? scope.firstOrNull?.id : serverId;
    // A row of its own at the top, as every rail has: what acts on all of it
    // — every agent read again, another server added. It is also what keeps
    // the first entry off the window's edge where nothing above it is inset,
    // as on iPhone Duo with its status bar at the side.
    return WindowControlsInset(
      safeArea: true,
      child: SideBarList(
        actions: [
          BarAction(
            icon: Icons.refresh,
            label: libL10n.refresh,
            onTap: () => unawaited(_refreshAll(ref, servers)),
          ),
          BarAction.menu(icon: Icons.add, label: libL10n.add, menu: () => addServerMenu(context, ref)),
        ],
        padding: const EdgeInsets.only(bottom: 13),
        children: [
          for (final section in MonitorSection.values)
            SideBarTile(
              key: ValueKey(section),
              title: section.label,
              icon: section.icon,
              trailing: switch (section) {
                MonitorSection.overview => count(alerts, color: scheme.error),
                MonitorSection.notices => count(unread),
                _ => null,
              },
              selected: currentSection == section,
              onTap: () => notifier.selectSection(section),
            ),
          if (servers.length > 1) ...[
            SideBarSection(libL10n.servers),
            // A scoped section reads one server: "all" would only pick one.
            if (!currentSection.scoped)
              SideBarTile(
                title: libL10n.all,
                icon: Icons.dns_outlined,
                selected: serverId == null,
                onTap: () => notifier.selectServer(null),
              ),
            for (final spi in servers)
              SideBarTile(
                key: ValueKey(spi.id),
                title: spi.name,
                leading: Center(
                  child: MonitorDot(
                    monitorConnColor(ref.watch(serverProvider(spi.id).select((s) => s.conn)), scheme),
                  ),
                ),
                trailing: count(firing[spi.id] ?? 0, color: scheme.error),
                selected: shown == spi.id,
                onTap: () => notifier.selectServer(spi.id),
              ),
          ],
        ],
      ),
    );
  }

  /// Every agent read again: the counts in the rail are theirs.
  Future<void> _refreshAll(WidgetRef ref, List<Spi> servers) => Future.wait([
    for (final spi in servers) ref.read(monitorOverviewProvider(spi.id).notifier).refresh(),
  ]);

  Future<void> _pickSection(BuildContext context, WidgetRef ref, MonitorSection current) => showRowsSheet<void>(
    context,
    rows: (ctx) => [
      for (final section in MonitorSection.values)
        SheetChoiceTile(
          icon: section.icon,
          title: section.label,
          selected: current == section,
          onTap: () {
            Navigator.of(ctx).pop();
            ref.read(_monitorTabProvider.notifier).selectSection(section);
          },
        ),
    ],
  );

  Future<void> _pickServer(
    BuildContext context,
    WidgetRef ref,
    MonitorSection section,
    String? serverId,
    List<Spi> scope,
  ) async {
    final pick = await pickServerOr<()>(
      context,
      where: (_, spi) => _isAgent(spi),
      selectedId: section.scoped ? scope.firstOrNull?.id : serverId,
      // A section read from one server at a time has no "all".
      extras: [
        if (!section.scoped)
          ServerPickerExtra(
            icon: Icons.dns_outlined,
            title: libL10n.all,
            value: (),
            selected: serverId == null,
          ),
      ],
    );
    if (pick == null || !context.mounted) return;
    ref.read(_monitorTabProvider.notifier).selectServer(switch (pick) {
      PickedServer(:final spi) => spi.id,
      PickedExtra() => null,
    });
  }
}
