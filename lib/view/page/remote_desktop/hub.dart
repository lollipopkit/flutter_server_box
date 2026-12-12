import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/src/rust/api/remote_desktop.dart' as ffi;
import 'package:server_box/view/page/ssh/present_server.dart';

const _directFilter = '__direct__';

final class _HubFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? serverId) => state = serverId;
}

final _hubFilterProvider =
    NotifierProvider.autoDispose<_HubFilterNotifier, String?>(
      _HubFilterNotifier.new,
    );

/// Flattened overview of all configured remote desktops across servers.
///
/// Replaces an empty desktop surface and eliminates the server-first drilldown
/// when profiles already exist: running sessions sit at the top, saved
/// desktops follow in a responsive card grid with one-tap connect and edit.
class RemoteDesktopHub extends ConsumerWidget {
  const RemoteDesktopHub({
    super.key,
    required this.profiles,
    required this.sessions,
    required this.servers,
    required this.onConnectProfile,
    required this.onEditProfile,
    required this.onSelectSession,
    required this.onAddProfile,
    this.appBar,
  });

  final List<RemoteDesktopProfile> profiles;
  final RemoteDesktopSessionsState sessions;
  final Map<String, Spi> servers;
  final ValueChanged<RemoteDesktopProfile> onConnectProfile;
  final ValueChanged<RemoteDesktopProfile> onEditProfile;
  final ValueChanged<String> onSelectSession;
  final VoidCallback? onAddProfile;
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filterServerId = ref.watch(_hubFilterProvider);
    final filterNotifier = ref.read(_hubFilterProvider.notifier);
    final validProfiles = [
      for (final p in profiles)
        if (p.serverId == null || servers.containsKey(p.serverId)) p,
    ];
    final savedById = {for (final p in validProfiles) p.id: p};
    final hasDirect =
        validProfiles.any((p) => p.serverId == null) ||
        sessions.ordered.any((s) => s.profile.serverId == null);
    final serverIds = {
      for (final p in validProfiles) ?p.serverId,
      for (final s in sessions.ordered)
        if (s.profile.serverId case final sid? when servers.containsKey(sid))
          sid,
    }.toList();
    final filterKeys = [
      if (hasDirect) _directFilter,
      ...serverIds,
    ];
    final filter = filterKeys.contains(filterServerId) ? filterServerId : null;
    bool matchesFilter(String? sid) => switch (filter) {
      null => true,
      _directFilter => sid == null,
      final id => sid == id,
    };
    final filtered = [
      for (final p in validProfiles)
        if (matchesFilter(p.serverId)) p,
    ];
    final running = [
      for (final s in sessions.ordered)
        if (matchesFilter(s.profile.serverId)) s,
    ];
    final visibleRunningIds = {for (final s in running) s.id};
    final saved = [
      for (final p in filtered)
        if (!visibleRunningIds.contains(p.id)) p,
    ];

    return Scaffold(
      appBar: appBar ??
          CustomAppBar(
            title: Text(l10n.remoteDesktop),
            actions: [
              if (onAddProfile != null)
                Btn.icon(
                  text: libL10n.add,
                  icon: const Icon(Icons.add, size: 18),
                  onTap: onAddProfile,
                ),
            ],
          ),
      body: validProfiles.isEmpty && running.isEmpty
          ? EmptyPane(
              icon: Icons.desktop_windows_outlined,
              label: l10n.remoteDesktopNoProfiles,
              action: onAddProfile == null
                  ? null
                  : FilledButton.icon(
                      onPressed: onAddProfile,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.remoteDesktopAddProfile),
                    ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView(
                  padding: context.padBottom(
                    const EdgeInsets.fromLTRB(13, 9, 13, 28),
                  ),
                  children: [
                    if (filterKeys.length > 1) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChip(
                              key: const ValueKey('rd:hub:filter:all'),
                              label: '${libL10n.all} (${validProfiles.length})',
                              selected: filter == null,
                              onTap: () => filterNotifier.select(null),
                            ),
                            if (hasDirect) ...[
                              const SizedBox(width: 7),
                              _FilterChip(
                                key: const ValueKey('rd:hub:filter:direct'),
                                label: l10n.remoteDesktopDirect,
                                selected: filter == _directFilter,
                                onTap: () =>
                                    filterNotifier.select(_directFilter),
                              ),
                            ],
                            for (final sid in serverIds) ...[
                              const SizedBox(width: 7),
                              _FilterChip(
                                key: ValueKey('rd:hub:filter:$sid'),
                                label: servers[sid]?.name ?? sid,
                                selected: filter == sid,
                                onTap: () => filterNotifier.select(sid),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 11),
                    ],
                    if (running.isNotEmpty) ...[
                      _SectionHeader(
                        title: libL10n.running,
                        count: running.length,
                      ),
                      _CardGrid(
                        children: [
                          for (final s in running)
                            _DesktopCard(
                              key: ValueKey('rd:hub:session:${s.id}'),
                              profile: s.profile,
                              server: servers[s.profile.serverId],
                              fallbackServerId: s.profile.serverId,
                              connectionState: s.connectionState,
                              onPrimaryTap: () => onSelectSession(s.id),
                              onEdit: savedById[s.id] == null
                                  ? null
                                  : () => onEditProfile(savedById[s.id]!),
                            ),
                        ],
                      ),
                      const SizedBox(height: 13),
                    ],
                    if (saved.isNotEmpty) ...[
                      _SectionHeader(
                        title: l10n.remoteDesktop,
                        count: saved.length,
                      ),
                      _CardGrid(
                        children: [
                          for (final p in saved)
                            _DesktopCard(
                              key: ValueKey('rd:hub:profile:${p.id}'),
                              profile: p,
                              server: servers[p.serverId],
                              fallbackServerId: p.serverId,
                              connectionState: null,
                              onPrimaryTap: () => onConnectProfile(p),
                              onEdit: () => onEditProfile(p),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
        shape: StadiumBorder(
          side: selected
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(3, 2, 3, 7),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const Spacer(),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final cols = constraints.maxWidth >= 560 ? 2 : 1;
        if (cols == 1) {
          return Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 9),
                children[i],
              ],
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < children.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 9),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: 9),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DesktopCard extends ConsumerWidget {
  const _DesktopCard({
    super.key,
    required this.profile,
    required this.server,
    required this.fallbackServerId,
    required this.connectionState,
    required this.onPrimaryTap,
    required this.onEdit,
  });

  final RemoteDesktopProfile profile;
  final Spi? server;
  final String? fallbackServerId;
  final ffi.RemoteDesktopConnectionState? connectionState;
  final VoidCallback onPrimaryTap;
  final VoidCallback? onEdit;

  String _routeLabel(BuildContext context, ServerTransport? effectiveTransport) {
    if (profile.serverId == null) return context.l10n.remoteDesktopDirect;
    final name = server?.name ?? fallbackServerId ?? '';
    final prefix = switch (effectiveTransport ??
        (server == null ? null : SpiRouteQuery.primaryTransportOf(server!))) {
      ServerTransport.monitorHttp => 'Monitor',
      ServerTransport.local => 'Local',
      ServerTransport.ssh || null => 'SSH',
    };
    return '$prefix · $name';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serverId = profile.serverId;
    final effectiveTransport = serverId == null
        ? null
        : ref.watchPresentEffectiveTransport(serverId);
    final scheme = Theme.of(context).colorScheme;
    final isRdp = profile.protocol == RemoteDesktopProtocol.rdp;
    final running = connectionState != null;
    final dotColor = switch (connectionState) {
      ffi.RemoteDesktopConnectionState.connected => Colors.green,
      ffi.RemoteDesktopConnectionState.connecting ||
      ffi.RemoteDesktopConnectionState.reconnecting => Colors.orange,
      ffi.RemoteDesktopConnectionState.disconnected => scheme.error,
      null => scheme.outline.withValues(alpha: 0.4),
    };

    return CardX(
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onPrimaryTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      isRdp
                          ? Icons.desktop_windows_outlined
                          : Icons.connected_tv_outlined,
                      size: 18,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: dotColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                profile.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${profile.host}:${profile.port}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text12Grey,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isRdp
                          ? scheme.primary.withValues(alpha: 0.12)
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      profile.protocol.name.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: isRdp
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Icon(
                    profile.serverId == null
                        ? Icons.lan_outlined
                        : Icons.shield_outlined,
                    size: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _routeLabel(context, effectiveTransport),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text12Grey,
                    ),
                  ),
                  if (onEdit != null) ...[
                    IconButton(
                      key: ValueKey('rd:hub:edit:${profile.id}'),
                      tooltip: libL10n.edit,
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: onEdit,
                    ),
                    const SizedBox(width: 2),
                  ],
                  running
                      ? FilledButton.tonalIcon(
                          onPressed: onPrimaryTap,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.play_arrow, size: 15),
                          label: Text(l10n.connect),
                        )
                      : FilledButton.icon(
                          onPressed: onPrimaryTap,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          icon: const Icon(Icons.play_arrow, size: 15),
                          label: Text(l10n.connect),
                        ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
