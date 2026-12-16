part of 'tab.dart';

typedef _ServerFilterResult = ({
  List<Spi> servers,
  List<String> tags,
  bool showUngrouped,
  String activeTag,
});

Color _okColor(ColorScheme scheme) => scheme.brightness == Brightness.dark
    ? const Color(0xFF34D399)
    : const Color(0xFF15803D);

Color _warnColor(ColorScheme scheme) => scheme.brightness == Brightness.dark
    ? const Color(0xFFF5B942)
    : const Color(0xFFB45309);

Color? _protocolColor(String label, ColorScheme scheme) {
  final dark = scheme.brightness == Brightness.dark;
  return switch (label) {
    'tmux' => dark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
    'Mosh' => dark ? const Color(0xFF34D399) : const Color(0xFF15803D),
    'Monitor' => scheme.primary,
    _ => null,
  };
}

String _spiProtocol(Spi spi, {ServerTransport? effectiveTransport}) {
  if (SpiRouteQuery.isLocalServer(spi)) return 'Local';
  final transport = effectiveTransport ?? SpiRouteQuery.primaryTransportOf(spi);
  if (transport == ServerTransport.monitorHttp) return 'Monitor';
  if (spi.sshUsage?.moshEnabled == true) {
    return 'Mosh';
  }
  return 'SSH';
}

/// Shortens long local shell paths (such as Homebrew Cellar or Windows Program
/// Files paths) so tiles remain legible without premature truncation.
String _shortShellLabel(String path) {
  final trimmed = path.trim();
  if (trimmed.length <= 24) return trimmed;
  final parts = trimmed
      .split(RegExp(r'[/\\]'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return trimmed;
  final bin = parts.last;
  if (trimmed.contains('/Cellar/')) return '$bin · Homebrew';
  final sep = trimmed.contains(r'\') && !trimmed.contains('/') ? r'\' : '/';
  if (parts.length >= 2) {
    return '$bin · …$sep${parts[parts.length - 2]}$sep$bin';
  }
  return bin;
}

/// Removes verbose HTTP schemes from monitor addresses for compact cards.
String _shortServerAddr(Spi spi) {
  final raw = SpiRouteQuery.displayAddrOf(spi);
  if (raw.startsWith('https://')) return raw.substring(8);
  if (raw.startsWith('http://')) return raw.substring(7);
  return raw;
}

_ServerFilterResult _filterServers({
  required WidgetRef ref,
  required String selectedTag,
  required String needle,
}) {
  final state = ref.watch(serversProvider);
  final registry = ref.watch(tagRegistryProvider(TagScope.server));
  final orderedIds = _sshSortPref.read().apply(
    state.serverOrder,
    state.servers,
  );
  final all = <Spi>[
    for (final id in orderedIds) ?state.servers[id],
  ];

  final tagCounts = <String, int>{};
  var ungroupedCount = 0;
  for (final spi in all) {
    final itemTags = spi.tags;
    if (itemTags == null || itemTags.isEmpty) {
      ungroupedCount++;
    } else {
      for (final tag in itemTags.toSet()) {
        tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
      }
    }
  }

  final tags = <String>[
    for (final tag in registry.enabledNames)
      if (tagCounts.containsKey(tag)) tag,
    for (final tag in tagCounts.keys)
      if (registry.isEnabled(tag) && !registry.enabledNames.contains(tag)) tag,
  ];
  final showUngrouped =
      registry.hasUngroupedFilter &&
      ungroupedCount > 0 &&
      (tags.isNotEmpty || ungroupedCount < all.length);

  final activeTag = switch (selectedTag) {
    final t when isAllTagFilter(t) => t,
    final t when isUngroupedTagFilter(t) =>
      showUngrouped ? t : TagSwitcher.kDefaultTag,
    final t when tags.contains(t) => t,
    _ => TagSwitcher.kDefaultTag,
  };

  final filtered = <Spi>[
    for (final spi in all)
      if (matchesTagFilter(activeTag, spi.tags) &&
          (needle.isEmpty ||
              spi.name.toLowerCase().contains(needle) ||
              SpiRouteQuery.displayAddrOf(spi).toLowerCase().contains(needle)))
        spi,
  ];

  return (
    servers: filtered,
    tags: tags,
    showUngrouped: showUngrouped,
    activeTag: activeTag,
  );
}

/// Terminal launchpad: shown as tab 0 on narrow screens and as the actionable
/// empty-state canvas beside the rail on wide windows.
class _Launchpad extends StatelessWidget {
  const _Launchpad({
    required this.compact,
    required this.sessions,
    required this.sortVersion,
    required this.search,
    required this.tag,
    required this.onOpen,
    required this.onLocal,
    required this.onRootfsOpen,
    required this.onRootfsAdd,
    required this.onRootfsRemove,
    required this.onEdit,
    required this.onSelectSession,
    required this.onCloseSessionId,
  });

  final bool compact;
  final SessionTabsController<_SshSession> sessions;
  final Listenable sortVersion;
  final InlineSearchController search;
  final ValueNotifier<String> tag;
  final void Function(Spi spi) onOpen;
  final VoidCallback onLocal;
  final void Function(String profileId) onRootfsOpen;
  final VoidCallback onRootfsAdd;
  final void Function(LinuxProfile profile) onRootfsRemove;
  final void Function(Spi spi) onEdit;
  final void Function(int index) onSelectSession;
  final void Function(String id) onCloseSessionId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([sortVersion, tag, Rootfs.changed]),
      builder: (context, _) => Consumer(
        builder: (context, ref, _) {
        final needle = search.needle;
        final filtered = _filterServers(
          ref: ref,
          selectedTag: tag.value,
          needle: needle,
        );
        if (filtered.activeTag != tag.value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && tag.value != filtered.activeTag) {
              tag.value = filtered.activeTag;
            }
          });
        }

        final hasDevice = LocalShellBackend.isSupported || Rootfs.isAvailable;
        final unfiltered = needle.isEmpty && isAllTagFilter(filtered.activeTag);

        return sessions.listenSessions(() {
          final running = sessions.tabs;
          final liveCounts = sessions.liveCountsByServer();
          final showRunning = compact && running.isNotEmpty && unfiltered;
          final showDevice = hasDevice && unfiltered;

          if (filtered.servers.isEmpty &&
              !showRunning &&
              !showDevice &&
              filtered.tags.isEmpty &&
              !filtered.showUngrouped) {
            return EmptyPane(
              icon: needle.isEmpty ? Icons.terminal_outlined : Icons.search_off,
              label: needle.isEmpty ? null : needle,
            );
          }

          final children = <Widget>[
            if (showRunning) ...[
              GroupTitle(
                libL10n.running,
                right: '${running.length}',
                padding: const EdgeInsets.fromLTRB(3, 4, 3, 7),
              ),
              _GroupedCardList(
                children: [
                  for (var i = 0; i < running.length; i++)
                    _listenTab(
                      running[i],
                      () => _RunningLaunchTile(
                        tab: running[i],
                        onTap: () => onSelectSession(i + 1),
                        onClose: () => onCloseSessionId(running[i].id),
                      ),
                    ),
                ],
              ),
            ],
            if (showDevice) ...[
              _buildDeviceHeading(first: !showRunning),
              if (compact)
                _buildCompactDeviceCard(context)
              else
                _buildWideDeviceGrid(context),
            ],
            if (filtered.servers.isNotEmpty ||
                filtered.tags.isNotEmpty ||
                filtered.showUngrouped) ...[
              GroupTitle(
                libL10n.servers,
                right: '${filtered.servers.length}',
                padding: EdgeInsets.fromLTRB(
                  3,
                  (!showRunning && !showDevice) ? 4 : 16,
                  3,
                  7,
                ),
              ),
              if (filtered.tags.isNotEmpty || filtered.showUngrouped)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _TagFilterStrip(
                    filtered: filtered,
                    onSelect: (t) => tag.value = t,
                  ),
                ),
              if (filtered.servers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: EmptyPane(
                    icon: needle.isEmpty ? Icons.dns_outlined : Icons.search_off,
                    label: needle.isEmpty ? null : needle,
                  ),
                )
              else if (compact)
                _GroupedCardList(
                  children: [
                    for (final spi in filtered.servers)
                      _ServerLaunchTile(
                        key: ValueKey(spi.id),
                        spi: spi,
                        liveCount: liveCounts[spi.id] ?? 0,
                        onTap: () => onOpen(spi),
                        onJumpLive: () {
                          final idx = sessions.firstIndexForServer(spi.id);
                          if (idx != null) onSelectSession(idx);
                        },
                        onEdit: () => onEdit(spi),
                      ),
                  ],
                )
              else
                _buildWideServerGrid(context, filtered.servers, liveCounts),
            ],
          ];

          return ListView(
            padding: context.padBottom(
              compact
                  ? const EdgeInsets.fromLTRB(14, 12, 14, 20)
                  : const EdgeInsets.fromLTRB(28, 28, 28, 32),
            ),
            children: [
              if (compact)
                ...children
              else
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 840),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
            ],
          );
        });
        },
      ),
    );
  }

  Widget _buildDeviceHeading({required bool first}) {
    final top = first ? 4.0 : 16.0;
    if (!Rootfs.isAvailable) {
      return GroupTitle(
        libL10n.device,
        padding: EdgeInsets.fromLTRB(3, top, 3, 7),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(3, top, 3, 7),
      child: Row(
        children: [
          Flexible(
            child: MarkedTitle(
              LocalShellBackend.isSupported
                  ? '${libL10n.device} & Linux'.toUpperCase()
                  : 'LINUX',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.9,
                color: UIs.textGrey.color,
              ),
              mark: Feature.linux.mark(),
            ),
          ),
          const SizedBox(width: 9),
          const Expanded(child: Divider(height: 1)),
        ],
      ),
    );
  }

  Widget _buildCompactDeviceCard(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return _GroupedCardList(
      children: [
        if (LocalShellBackend.isSupported)
          Stores.setting.localShell.listenable().listenVal(
            (_) => ListTile(
              leading: const SideRowMark(
                size: 26,
                child: Icon(Icons.terminal, size: 15),
              ),
              title: Text(
                libL10n.device,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Text(
                _shortShellLabel(LocalShellBackend.shellPath),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
              ),
              trailing: Icon(Icons.chevron_right, size: 18, color: muted),
              onTap: onLocal,
            ),
          ),
        if (Rootfs.isAvailable) ...[
          for (final profile in Rootfs.profiles)
            _LinuxLaunchTile(
              key: ValueKey(profile.id),
              profile: profile,
              onTap: () => onRootfsOpen(profile.id),
              onRemove: () => onRootfsRemove(profile),
            ),
          ListTile(
            leading: SideRowMark(
              size: 26,
              child: Icon(
                Rootfs.profiles.isEmpty ? Icons.add : Icons.tune,
                size: 15,
              ),
            ),
            title: Text(
              Rootfs.profiles.isEmpty
                  ? libL10n.install
                  : '${libL10n.manage} Linux',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            subtitle: Rootfs.profiles.isEmpty
                ? Text(
                    l10n.rootfsSubtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: UIs.text12Grey,
                  )
                : null,
            trailing: Icon(Icons.chevron_right, size: 18, color: muted),
            onTap: onRootfsAdd,
          ),
        ],
      ],
    );
  }

  Widget _buildWideDeviceGrid(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cards = <Widget>[
      if (LocalShellBackend.isSupported)
        Stores.setting.localShell.listenable().listenVal(
          (_) => _QuickLaunchCard(
            leading: const Icon(Icons.terminal, size: 15),
            title: libL10n.device,
            subtitle: _shortShellLabel(LocalShellBackend.shellPath),
            badge: const _ProtoPill(label: 'Local'),
            onTap: onLocal,
          ),
        ),
      if (Rootfs.isAvailable) ...[
        for (final profile in Rootfs.profiles)
          _QuickLaunchCard(
            key: ValueKey(profile.id),
            leading:
                linuxDistIcon(profile.distro, size: 16) ??
                SideInitialMark(label: profile.label),
            title: profile.label,
            subtitle: _describeRootfs(profile),
            badge: Rootfs.isOutdated(profile)
                ? _ProtoPill(label: libL10n.update, color: _warnColor(scheme))
                : null,
            onTap: () => onRootfsOpen(profile.id),
            onLongPress: () => onRootfsRemove(profile),
          ),
        _QuickLaunchCard(
          leading: Icon(
            Rootfs.profiles.isEmpty ? Icons.add : Icons.tune,
            size: 15,
          ),
          title: Rootfs.profiles.isEmpty
              ? libL10n.install
              : '${libL10n.manage} Linux',
          subtitle: Rootfs.profiles.isEmpty ? l10n.rootfsSubtitle : 'Linux',
          monoSubtitle: false,
          onTap: onRootfsAdd,
        ),
      ],
    ];
    return _ResponsiveQuickGrid(children: cards);
  }

  Widget _buildWideServerGrid(
    BuildContext context,
    List<Spi> servers,
    Map<String, int> liveCounts,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return _ResponsiveQuickGrid(
      children: [
        for (final spi in servers)
          _QuickLaunchCard(
            key: ValueKey(spi.id),
            leading:
                distIcon(spi.id, size: 16) ?? SideInitialMark(label: spi.name),
            title: spi.name,
            subtitle: _shortServerAddr(spi),
            revealSubtitleOnHover: !SpiRouteQuery.isLocalServer(spi),
            badge: switch (liveCounts[spi.id] ?? 0) {
              final count when count > 0 => _LiveCountPill(
                count: count,
                onTap: () {
                  final idx = sessions.firstIndexForServer(spi.id);
                  if (idx != null) onSelectSession(idx);
                },
              ),
              _ => Consumer(
                builder: (_, ref, _) {
                  final proto = _spiProtocol(
                    spi,
                    effectiveTransport: ref.watchPresentEffectiveTransport(spi.id),
                  );
                  return _ProtoPill(
                    label: proto,
                    color: _protocolColor(proto, scheme),
                  );
                },
              ),
            },
            onTap: () => onOpen(spi),
            onLongPress: () => onEdit(spi),
          ),
      ],
    );
  }
}

/// Wide-screen left rail: persistent [SearchPill] + sort header, running
/// sessions, device/Linux targets, and tag-filterable servers.
class _SideBar extends StatelessWidget {
  const _SideBar({
    required this.sessions,
    required this.sortVersion,
    required this.search,
    required this.tag,
    required this.sortAction,
    required this.onOpen,
    required this.onLocal,
    required this.onRootfsOpen,
    required this.onRootfsAdd,
    required this.onRootfsRemove,
    required this.onEdit,
    required this.onSelect,
    required this.onCloseId,
    required this.onDuplicate,
    required this.isFloating,
    required this.onFloatTab,
    required this.onMoveTab,
  });

  final SessionTabsController<_SshSession> sessions;
  final Listenable sortVersion;
  final InlineSearchController search;
  final ValueNotifier<String> tag;
  final BarAction sortAction;
  final void Function(Spi spi) onOpen;
  final VoidCallback onLocal;
  final void Function(String profileId) onRootfsOpen;
  final VoidCallback onRootfsAdd;
  final void Function(LinuxProfile profile) onRootfsRemove;
  final void Function(Spi spi) onEdit;
  final void Function(int index) onSelect;
  final void Function(String id) onCloseId;
  final void Function(Spi spi) onDuplicate;
  final bool Function(SessionTab<_SshSession> tab) isFloating;
  final void Function(SessionTab<_SshSession> tab) onFloatTab;
  final void Function(SessionTab<_SshSession> tab) onMoveTab;

  List<ContextMenuAction> _runningMenu(SessionTab<_SshSession> tab) {
    final spi = tab.data.spi;
    final floating = isFloating(tab);
    final canFloat = tab.data.pageKey.currentState != null;
    final canMove = tab.data.isReadyForHandOff;
    return [
      if (spi != null)
        ContextMenuAction(
          icon: Icons.add,
          text: l10n.termNewShellHere,
          onTap: () => onDuplicate(spi),
        ),
      ContextMenuAction(
        icon: floating
            ? Icons.picture_in_picture_alt
            : Icons.picture_in_picture_alt_outlined,
        text: floating ? l10n.floatReturnToTab : l10n.floatOverTabs,
        enabled: canFloat,
        onTap: () => onFloatTab(tab),
      ),
      if (spi != null)
        ContextMenuAction(
          icon: Icons.space_dashboard_outlined,
          text: l10n.workspaceMoveTo,
          enabled: canMove,
          onTap: () => onMoveTab(tab),
        ),
      ContextMenuAction(
        icon: Icons.close,
        text: libL10n.close,
        destructive: true,
        onTap: () => onCloseId(tab.id),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([sortVersion, tag, Rootfs.changed]),
      builder: (context, _) => Consumer(
        builder: (context, ref, _) {
        final scheme = Theme.of(context).colorScheme;
        final needle = search.needle;
        final filtered = _filterServers(
          ref: ref,
          selectedTag: tag.value,
          needle: needle,
        );
        if (filtered.activeTag != tag.value) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted && tag.value != filtered.activeTag) {
              tag.value = filtered.activeTag;
            }
          });
        }

        final showDevice =
            (LocalShellBackend.isSupported || Rootfs.isAvailable) &&
            needle.isEmpty &&
            isAllTagFilter(filtered.activeTag);

        return Scaffold(
          appBar: CustomAppBar(
            title: SearchPill(
              controller: search.text,
              hint: libL10n.search,
              compact: true,
              onChanged: (v) => search.value = v.isEmpty ? null : v,
            ),
            actions: [sortAction.button(), const SizedBox(width: 4)],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(Hairline.thickness),
              child: Divider(
                height: Hairline.thickness,
                thickness: Hairline.thickness,
                color: Hairline.color(context),
              ),
            ),
          ),
          body: sessions.listenSessions(() {
            final tabs = sessions.tabs;
            final liveCounts = sessions.liveCountsByServer();
            final ok = _okColor(scheme);
            return ListView(
              padding: context.padBottom(const EdgeInsets.fromLTRB(8, 8, 8, 16)),
              children: [
                if (tabs.isNotEmpty) ...[
                  GroupTitle(
                    libL10n.running,
                    right: '${tabs.length}',
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                  ),
                  for (var i = 0; i < tabs.length; i++)
                    _listenTab(
                      tabs[i],
                      key: ValueKey('run-${tabs[i].id}'),
                      () => _buildRunningRow(
                        context,
                        tab: tabs[i],
                        index: i + 1,
                        selected: sessions.index == i + 1,
                        ok: ok,
                      ),
                    ),
                ],
                if (showDevice) ...[
                  GroupTitle(
                    libL10n.device,
                    padding: EdgeInsets.fromLTRB(8, tabs.isEmpty ? 2 : 12, 8, 6),
                  ),
                  if (LocalShellBackend.isSupported)
                    Stores.setting.localShell.listenable().listenVal(
                      (_) => _buildRailTile(
                        context,
                        leading: const Icon(Icons.terminal, size: 14),
                        title: libL10n.device,
                        subtitle: _shortShellLabel(LocalShellBackend.shellPath),
                        hoverActionIcon: Icons.add,
                        hoverActionTooltip: libL10n.device,
                        onHoverAction: onLocal,
                        onTap: onLocal,
                      ),
                    ),
                  if (Rootfs.isAvailable) ...[
                    for (final profile in Rootfs.profiles)
                      _buildRailTile(
                        context,
                        key: ValueKey('rf-${profile.id}'),
                        leading:
                            linuxDistIcon(profile.distro, size: 15) ??
                            SideInitialMark(label: profile.label),
                        title: profile.label,
                        subtitle: _describeRootfs(profile),
                        inlineBadge: Rootfs.isOutdated(profile)
                            ? _ProtoPill(
                                label: libL10n.update,
                                color: _warnColor(scheme),
                              )
                            : null,
                        hoverActionIcon: Icons.add,
                        hoverActionTooltip: profile.label,
                        onHoverAction: () => onRootfsOpen(profile.id),
                        onTap: () => onRootfsOpen(profile.id),
                        onLongPress: () => onRootfsRemove(profile),
                      ),
                    _buildRailTile(
                      context,
                      leading: Icon(
                        Rootfs.profiles.isEmpty ? Icons.add : Icons.tune,
                        size: 14,
                      ),
                      title: Rootfs.profiles.isEmpty
                          ? libL10n.install
                          : '${libL10n.manage} Linux',
                      subtitle: Rootfs.profiles.isEmpty ? 'Linux' : null,
                      monoSubtitle: false,
                      hoverActionIcon: Icons.chevron_right,
                      hoverActionTooltip: '${libL10n.manage} Linux',
                      onHoverAction: onRootfsAdd,
                      onTap: onRootfsAdd,
                    ),
                  ],
                ],
                GroupTitle(
                  libL10n.servers,
                  right: '${filtered.servers.length}',
                  padding: EdgeInsets.fromLTRB(
                    8,
                    (tabs.isEmpty && !showDevice) ? 2 : 12,
                    8,
                    6,
                  ),
                ),
                if (filtered.tags.isNotEmpty || filtered.showUngrouped)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: _TagFilterStrip(
                      filtered: filtered,
                      onSelect: (t) => tag.value = t,
                    ),
                  ),
                if (filtered.servers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: EmptyPane(
                      icon: needle.isEmpty ? Icons.dns_outlined : Icons.search_off,
                      label: needle.isEmpty ? null : needle,
                    ),
                  )
                else
                  for (final spi in filtered.servers)
                    () {
                      final liveCount = liveCounts[spi.id] ?? 0;
                      return _buildRailTile(
                        context,
                        key: ValueKey('srv-${spi.id}'),
                        leading:
                            distIcon(spi.id, size: 15) ??
                            SideInitialMark(label: spi.name),
                        title: spi.name,
                        subtitle: _shortServerAddr(spi),
                        revealSubtitleOnHover: !SpiRouteQuery.isLocalServer(spi),
                        badge: liveCount > 0
                            ? _LiveCountPill(
                                count: liveCount,
                                onTap: () {
                                  final idx = sessions.firstIndexForServer(
                                    spi.id,
                                  );
                                  if (idx != null) onSelect(idx);
                                },
                              )
                            : null,
                        // Omit the hover '+' when a live-count pill sits at the
                        // trailing edge so hovering never shifts the pill away from
                        // the pointer.
                        hoverActionIcon: liveCount > 0 ? null : Icons.add,
                        hoverActionTooltip: l10n.termNewShellHere,
                        onHoverAction: liveCount > 0
                            ? null
                            : () => onDuplicate(spi),
                        onTap: () => onOpen(spi),
                        onLongPress: () => onEdit(spi),
                      );
                    }(),
              ],
            );
          }),
        );
        },
      ),
    );
  }

  Widget _buildRunningRow(
    BuildContext context, {
    required SessionTab<_SshSession> tab,
    required int index,
    required bool selected,
    required Color ok,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final sub = tab.data.subtitleOf(scheme, compact: true);
    final headlineColor = tab.data.held?.status.headline?.colorIn(scheme);
    final liveColor = tab.data.isLive ? ok : scheme.error;
    // Show the leading accent bar only for the focused session or an explicit
    // alert/error state; the corner status dot already indicates live state.
    final barColor = headlineColor ??
        (!tab.data.isLive
            ? scheme.error
            : selected
            ? scheme.primary
            : null);
    final mark = switch (tab.data.source) {
      ServerSource(:final spi) =>
        distIcon(spi.id, size: 15) ?? SideInitialMark(label: spi.name),
      LocalSource(rootfs: true) => const Icon(Icons.memory, size: 14),
      _ => const Icon(Icons.terminal, size: 14),
    };

    return _buildRailTile(
      context,
      key: ValueKey('run-${tab.id}'),
      leading: mark,
      statusBadge: TerminalStatusDot(
        tab.data.session,
        ringed: false,
        idle: SideMarkDot(color: liveColor, ringed: false),
      ),
      liveBarColor: barColor,
      selected: selected,
      title: tab.name,
      subtitle: sub?.text,
      subtitleColor: sub?.color,
      monoSubtitle: sub?.mono ?? true,
      revealSubtitleOnHover: sub?.isPrivate ?? false,
      inlineBadge: _ProtoPill(
        label: tab.data.protocolLabel,
        color: tab.data.protocolColor(scheme),
      ),
      hoverActionIcon: Icons.close,
      hoverActionTooltip: libL10n.close,
      hoverActionDestructive: true,
      showActionWhenSelected: true,
      onHoverAction: () => onCloseId(tab.id),
      onTap: () => onSelect(index),
      onMenu: (pos) => showContextMenu(
        context,
        _runningMenu(tab),
        title: pos == null ? tab.name : null,
        at: pos,
      ),
    );
  }

  /// Builds a terminal sidebar row on the shared [StatusSideTile] component.
  Widget _buildRailTile(
    BuildContext context, {
    Key? key,
    required Widget leading,
    required String title,
    String? subtitle,
    Color? subtitleColor,
    bool monoSubtitle = true,
    bool revealSubtitleOnHover = false,
    Widget? inlineBadge,
    Widget? badge,
    Widget? statusBadge,
    Color? liveBarColor,
    bool selected = false,
    IconData? hoverActionIcon,
    String? hoverActionTooltip,
    bool hoverActionDestructive = false,
    bool showActionWhenSelected = false,
    VoidCallback? onHoverAction,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    ContextMenuOpener? onMenu,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final tileTheme = ListTileTheme.of(context);
    final bar = ComponentStyles.of(context).sidebar;
    final bg = selected
        ? bar.selectedColor ??
              tileTheme.selectedTileColor ??
              scheme.surfaceContainerHigh
        : bar.backgroundColor ?? tileTheme.tileColor;

    return StatusSideTile(
      key: key,
      title: title,
      subtitle: subtitle,
      subtitleColor: subtitleColor,
      monoSubtitle: monoSubtitle,
      revealSubtitleOnHover: revealSubtitleOnHover,
      leadingWidth: 24,
      leading: SideRowMark(
        selected: selected,
        ringColor: bg ?? Theme.of(context).scaffoldBackgroundColor,
        badge: statusBadge,
        child: leading,
      ),
      inlineBadge: inlineBadge,
      trailingBadge: badge,
      trailingAction: hoverActionIcon != null && onHoverAction != null
          ? SideHoverButton(
              icon: hoverActionIcon,
              tooltip: hoverActionTooltip ?? title,
              destructive: hoverActionDestructive,
              onTap: onHoverAction,
            )
          : null,
      showTrailingActionOnHover: true,
      showTrailingActionWhenSelected: showActionWhenSelected,
      liveBarColor: liveBarColor,
      outerPadding: const EdgeInsets.only(bottom: 2),
      contentPadding: const EdgeInsets.fromLTRB(9, 7, 6, 7),
      useSidebarTheme: true,
      selected: selected,
      onTap: onTap,
      onLongPress: onLongPress,
      onMenu: onMenu,
    );
  }
}

/// Running session row inside the phone launchpad's Running card.
final class _RunningLaunchTile extends StatelessWidget {
  const _RunningLaunchTile({
    required this.tab,
    required this.onTap,
    required this.onClose,
  });

  final SessionTab<_SshSession> tab;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final liveColor = tab.data.isLive ? _okColor(scheme) : scheme.error;
    final rawSub = tab.data.subtitleOf(scheme, compact: true);
    final sub = (rawSub != null && !rawSub.isPrivate) ? rawSub : null;
    final mark = switch (tab.data.source) {
      ServerSource(:final spi) =>
        distIcon(spi.id, size: 16) ?? SideInitialMark(label: spi.name),
      LocalSource(rootfs: true) => const Icon(Icons.memory, size: 15),
      _ => const Icon(Icons.terminal, size: 15),
    };

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(13, 0, 6, 0),
      leading: SideRowMark(
        size: 26,
        ringColor: CardTheme.of(context).color ?? scheme.surfaceContainerLow,
        badge: TerminalStatusDot(
          tab.data.session,
          ringed: false,
          idle: SideMarkDot(color: liveColor, ringed: false),
        ),
        child: mark,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              tab.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 6),
          _ProtoPill(
            label: tab.data.protocolLabel,
            color: tab.data.protocolColor(scheme),
          ),
        ],
      ),
      subtitle: sub == null
          ? null
          : Text(
              sub.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: UIs.text12Grey.copyWith(
                color: sub.color,
                fontFamily: sub.mono ? 'monospace' : null,
              ),
            ),
      trailing: Btn.icon(
        icon: Icon(Icons.close, size: 16, color: scheme.onSurfaceVariant),
        text: libL10n.close,
        onTap: onClose,
      ),
      onTap: onTap,
    );
  }
}

/// Linux rootfs profile row inside the phone launchpad's Device & Linux card.
final class _LinuxLaunchTile extends StatelessWidget {
  const _LinuxLaunchTile({
    super.key,
    required this.profile,
    required this.onTap,
    required this.onRemove,
  });

  final LinuxProfile profile;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final outdated = Rootfs.isOutdated(profile);
    return ListTile(
      leading: SideRowMark(
        size: 26,
        child:
            linuxDistIcon(profile.distro, size: 16) ??
            SideInitialMark(label: profile.label),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              profile.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          if (outdated) ...[
            const SizedBox(width: 6),
            _ProtoPill(label: libL10n.update, color: _warnColor(scheme)),
          ],
        ],
      ),
      subtitle: Text(
        _describeRootfs(profile),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 18,
        color: scheme.onSurfaceVariant,
      ),
      selected: profile.id == Rootfs.selected?.id,
      onTap: onTap,
      onLongPress: onRemove,
    ).onSecondary(asSecondary(onRemove));
  }
}

final class _ServerTileRevealNotifier extends Notifier<bool> {
  _ServerTileRevealNotifier(this._serverId);

  // ignore: unused_field
  final String _serverId;

  @override
  bool build() => false;

  void toggle() => state = !state;
}

final _serverTileRevealProvider = NotifierProvider.autoDispose
    .family<_ServerTileRevealNotifier, bool, String>(
      _ServerTileRevealNotifier.new,
    );

/// Server row inside the phone launchpad's Servers card.
///
/// Remote server addresses remain hidden at rest for screenshot privacy, and
/// can be revealed on pointer hover or via the row's accessible details menu.
final class _ServerLaunchTile extends ConsumerWidget {
  const _ServerLaunchTile({
    super.key,
    required this.spi,
    required this.liveCount,
    required this.onTap,
    required this.onJumpLive,
    required this.onEdit,
  });

  final Spi spi;
  final int liveCount;
  final VoidCallback onTap;
  final VoidCallback onJumpLive;
  final VoidCallback onEdit;

  List<ContextMenuAction> _menuActions(WidgetRef ref, bool revealAddress) => [
    if (!SpiRouteQuery.isLocalServer(spi))
      ContextMenuAction(
        icon: revealAddress
            ? Icons.visibility_off_outlined
            : Icons.visibility_outlined,
        text: libL10n.host,
        onTap: () =>
            ref.read(_serverTileRevealProvider(spi.id).notifier).toggle(),
      ),
    ContextMenuAction(
      icon: Icons.edit_outlined,
      text: libL10n.edit,
      onTap: onEdit,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;
    final revealAddress = ref.watch(_serverTileRevealProvider(spi.id));
    final proto = _spiProtocol(
      spi,
      effectiveTransport: ref.watchPresentEffectiveTransport(spi.id),
    );
    final addr = _shortServerAddr(spi);

    return Hover(
      builder: (hovered) {
        final showAddr =
            SpiRouteQuery.isLocalServer(spi) || hovered || revealAddress;
        return ListTile(
          contentPadding: const EdgeInsets.fromLTRB(13, 0, 4, 0),
          leading: SideRowMark(
            size: 26,
            child: distIcon(spi.id, size: 16) ?? SideInitialMark(label: spi.name),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  spi.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _ProtoPill(label: proto, color: _protocolColor(proto, scheme)),
            ],
          ),
          subtitle: showAddr
              ? Text(
                  addr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
                )
              : null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (liveCount > 0)
                _LiveCountPill(
                  count: liveCount,
                  onTap: onJumpLive,
                  mobileTarget: true,
                ),
              ContextMenuButton(
                tooltip: libL10n.more,
                actions: () => _menuActions(ref, revealAddress),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(Icons.more_vert, size: 18, color: muted),
                ),
              ),
            ],
          ),
          onTap: onTap,
          onLongPress: () => showContextMenu(
            context,
            _menuActions(ref, revealAddress),
            title: spi.name,
          ),
        ).onSecondary(
          (pos) => showContextMenu(
            context,
            _menuActions(ref, revealAddress),
            at: pos,
          ),
        );
      },
    );
  }
}

/// Wide-screen quick-launch card with hover lift, built on [Hover].
final class _QuickLaunchCard extends StatelessWidget {
  const _QuickLaunchCard({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.monoSubtitle = true,
    this.revealSubtitleOnHover = false,
    this.onLongPress,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? badge;
  final bool monoSubtitle;
  final bool revealSubtitleOnHover;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final hairline = Hairline.color(context);
    final duration = context.motion(Durations.short3);
    final baseBg = dark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final hoverBg = dark
        ? scheme.surfaceContainerHigh
        : scheme.surfaceContainerLow;
    const titleStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.25,
    );
    final subStyle = UIs.text12Grey.copyWith(
      fontFamily: monoSubtitle ? 'monospace' : null,
      height: 1.35,
    );
    final titleStrut = StrutStyle.fromTextStyle(
      titleStyle,
      forceStrutHeight: true,
    );
    final subStrut = StrutStyle.fromTextStyle(
      subStyle,
      forceStrutHeight: true,
    );
    final card = Hover(
      builder: (hovered) {
        final titleRow = Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: titleStyle,
                strutStyle: titleStrut,
              ),
            ),
            if (badge case final b?) ...[
              const SizedBox(width: 6),
              b,
            ],
          ],
        );
        final subWidget = Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: subStyle,
            strutStyle: subStrut,
          ),
        );
        final textBlock = revealSubtitleOnHover
            // Reserve the exact two-line height at every font and text scale so
            // revealing the subtitle on hover never changes the card's height
            // or shifts neighboring rows.
            ? Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  ExcludeSemantics(
                    child: Visibility(
                      visible: false,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '\u200B',
                            maxLines: 1,
                            style: titleStyle,
                            strutStyle: titleStrut,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '\u200B',
                              maxLines: 1,
                              style: subStyle,
                              strutStyle: subStrut,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      titleRow,
                      AnimatedSize(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        alignment: AlignmentDirectional.topStart,
                        child: hovered ? subWidget : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [titleRow, subWidget],
              );

        return Material(
          color: hovered ? hoverBg : baseBg,
          shape: RoundedRectangleBorder(
            borderRadius: CardX.borderRadius,
            side: BorderSide(
              color: hovered
                  ? scheme.outline.withValues(alpha: 0.55)
                  : hairline,
              width: Hairline.thickness,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    SideRowMark(size: 28, selected: hovered, child: leading),
                    const SizedBox(width: 11),
                    Expanded(child: textBlock),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    return onLongPress == null
        ? card
        : card.onSecondary(asSecondary(onLongPress!));
  }
}

/// Responsive 2–3 column card grid for the wide empty-state launchpad.
final class _ResponsiveQuickGrid extends StatelessWidget {
  const _ResponsiveQuickGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, cons) {
        final cols = cons.maxWidth >= 620
            ? 3
            : cons.maxWidth >= 380
            ? 2
            : 1;
        const gap = 10.0;
        final cardWidth = (cons.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: cardWidth, child: child),
          ],
        );
      },
    );
  }
}

/// Grouped `CardX` list matching `SettingsGroupView` row metrics and dividers.
final class _GroupedCardList extends StatelessWidget {
  const _GroupedCardList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final hairline = Hairline.color(context);
    return ListTileTheme.merge(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13),
      horizontalTitleGap: 11,
      minLeadingWidth: 0,
      minVerticalPadding: 7,
      minTileHeight: 44,
      child: CardX(
        margin: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  color: hairline,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Horizontal tag filter strip reusing shared [TagOptionChip] components.
final class _TagFilterStrip extends StatelessWidget {
  const _TagFilterStrip({required this.filtered, required this.onSelect});

  final _ServerFilterResult filtered;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 6,
        children: [
          TagOptionChip(
            label: libL10n.all,
            showHashPrefix: false,
            compact: true,
            selected: isAllTagFilter(filtered.activeTag),
            onTap: () => onSelect(TagSwitcher.kDefaultTag),
          ),
          for (final tag in filtered.tags)
            TagOptionChip(
              label: tag,
              showHashPrefix: false,
              compact: true,
              selected: tag == filtered.activeTag,
              onTap: () => onSelect(tag),
            ),
          if (filtered.showUngrouped)
            TagOptionChip(
              label: l10n.ungrouped,
              leadingIcon: Icons.label_off_outlined,
              showHashPrefix: false,
              compact: true,
              selected: isUngroupedTagFilter(filtered.activeTag),
              onTap: () => onSelect(kUngroupedTag),
            ),
        ],
      ),
    );
  }
}

/// Compact transport/status pill (`SSH`, `Mosh`, `tmux`, `Agent`, `Local`).
final class _ProtoPill extends StatelessWidget {
  const _ProtoPill({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSurfaceVariant;
    final bg = color != null
        ? color!.withValues(alpha: 0.14)
        : scheme.surfaceContainerHighest;
    final style = TextStyle(
      fontSize: 9.5,
      height: 1.15,
      fontWeight: FontWeight.w600,
      color: fg,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: style,
        strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
      ),
    );
  }
}

/// Live-session count pill on a server row; tapping jumps directly to the
/// existing running session instead of spawning a duplicate shell.
final class _LiveCountPill extends StatelessWidget {
  const _LiveCountPill({
    required this.count,
    required this.onTap,
    this.mobileTarget = false,
  });

  final int count;
  final VoidCallback onTap;
  final bool mobileTarget;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = l10n.termLiveSessions(count);
    final style = TextStyle(
      fontSize: 9.5,
      height: 1.15,
      fontWeight: FontWeight.w600,
      color: scheme.onPrimaryContainer,
    );
    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
        child: Text(
          label,
          maxLines: 1,
          style: style,
          strutStyle: StrutStyle.fromTextStyle(style, forceStrutHeight: true),
        ),
      ),
    );

    if (mobileTarget) {
      return Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(widthFactor: 1, child: badge),
              ),
            ),
          ),
        ),
      );
    }

    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(5),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _describeRootfs(LinuxProfile profile) {
  final name = profile.distro.label;
  final version = profile.version;
  return version.isEmpty ? name : '$name · $version';
}
