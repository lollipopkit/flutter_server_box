part of 'view.dart';

// --- The cards under the rows ---

extension on _ServerDetailPageState {
  /// A [ServerDetailReadoutCard] whose being open is the page's to keep —
  /// see [_ServerDetailPageState._cardsOpen]. Opened on first use if
  /// [initiallyExpanded], and as [_getInitExpand] says when that is not given.
  Widget _buildReadoutCard({
    required String cardKey,
    required IconData icon,
    required String title,
    String? meta,
    Widget? mark,
    ({String text, ReadoutVerdict tone})? verdict,
    ({String value, String note})? headline,
    Widget? header,
    List<Widget> rows = const [],
    List<Widget> extra = const [],
    String footer = '',
    VoidCallback? onTap,
    bool? initiallyExpanded,
  }) {
    return ServerDetailReadoutCard(
      icon: icon,
      title: title,
      meta: meta,
      style: _layoutStyle,
      mark: mark,
      verdict: verdict,
      headline: headline,
      header: header,
      rows: rows,
      extra: extra,
      footer: footer,
      onTap: onTap,
      expanded:
          ServerDetailReadoutCard.expandable(
            onTap: onTap,
            header: header,
            rows: rows,
            extra: extra,
          ) &&
          _cardExpanded(
            cardKey,
            initiallyExpanded ?? _getInitExpand(rows.length),
          ),
      onToggle: () => _rebuild(() => _toggleCard(cardKey)),
      full: _cardsFull.contains(cardKey),
      onFull: () => _rebuild(() => _toggleFull(cardKey)),
    );
  }

  bool _getInitExpand(int len, [int? max]) {
    if (!_collapse) return true;
    if (_size.width > UIs.columnWidth) return true;
    return len > 0 && len <= (max ?? 3);
  }

  void _showClosableDetailDialog({
    required String title,
    required Widget child,
  }) {
    context.showSheet(
      title: title,
      child: child,
      actions: [
        TextButton(onPressed: () => context.popSheet(), child: Text(libL10n.close)),
      ],
    );
  }

  static List<({Disk disk, int depth})> _flattenDisks(
    List<Disk> disks, [
    int depth = 0,
  ]) {
    final sorted = [...disks]
      ..sort((a, b) => b.usedPercent.compareTo(a.usedPercent));
    return [
      for (final d in sorted) ...[
        (disk: d, depth: depth),
        if (d.children.isNotEmpty) ..._flattenDisks(d.children, depth + 1),
      ],
    ];
  }

  /// Filesystems and block devices card combining per-mount usage/IO bars with
  /// the block device drawer.
  Widget? _buildStorageCard(ServerState srv) {
    final ss = srv.status;
    final flat = ss.disk.isEmpty ? const <({Disk disk, int depth})>[] : _flattenDisks(ss.disk);
    final blocks = ss.blockDevices;

    if (flat.isEmpty && blocks.isEmpty) {
      return null;
    }

    final title = l10n.filesystems;
    final meta = [
      if (flat.isNotEmpty) '${flat.length} mounts',
      if (blocks.isNotEmpty) '${blocks.length} drives',
    ].join(' · ');

    void openBlockDevicesSheet() => _showClosableDetailDialog(
      title: l10n.blockDevices,
      child: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final device in blocks)
                ServerDetailBlockDeviceItem(device: device),
            ],
          ),
        ),
      ),
    );

    return _buildReadoutCard(
      cardKey: 'storage',
      icon: Icons.storage_outlined,
      title: title,
      meta: meta,
      rows: [
        for (final entry in flat)
          DetailMountRow(
            disk: entry.disk,
            status: ss,
            style: _layoutStyle,
            depth: entry.depth,
          ),
      ],
      extra: [
        if (blocks.isNotEmpty)
          DetailBlockDevicesTable(
            devices: blocks,
            style: _layoutStyle,
            onTap: openBlockDevicesSheet,
          ),
      ],
      initiallyExpanded: _getInitExpand(flat.length, 6),
    );
  }

  static bool _isEphemeralIface(String name) =>
      name.startsWith('tap') ||
      name.startsWith('veth') ||
      name.startsWith('fwbr') ||
      name.startsWith('fwpr') ||
      name.startsWith('fwln');

  static String _fmtLinkSpeed(int mbps) {
    if (mbps >= 1000) {
      final gbps = mbps / 1000;
      return gbps == gbps.roundToDouble()
          ? '${gbps.round()}GbE'
          : '${gbps.toStringAsFixed(1)}GbE';
    }
    return '${mbps}M';
  }

  static final _numberedBridgeRe = RegExp(r'^br\d+$');

  static String _ifaceLinkBadge(String name, bool isReal, int? speedMbps) {
    if (name.startsWith('tailscale') || name.startsWith('wg')) return 'WG';
    if (name.startsWith('tap') ||
        name.startsWith('veth') ||
        name.startsWith('fwpr') ||
        name.startsWith('fwln') ||
        name.startsWith('vnet') ||
        name.startsWith('vif')) {
      return 'VM';
    }
    if (name.startsWith('vmbr') ||
        name.startsWith('docker') ||
        name.startsWith('br-') ||
        _numberedBridgeRe.hasMatch(name) ||
        name.startsWith('virbr') ||
        name.startsWith('fwbr') ||
        name.startsWith('cni') ||
        name.startsWith('podman')) {
      return 'Bridge';
    }
    if (speedMbps != null && speedMbps > 0) return _fmtLinkSpeed(speedMbps);
    if (name.startsWith('bond')) return 'Bond';
    if (name.startsWith('wl')) return 'Wi-Fi';
    if (name.startsWith('nic') || name.startsWith('en') || name.startsWith('eth')) {
      return 'NIC';
    }
    return isReal ? 'NIC' : 'Virt';
  }

  /// Per-interface network rates, cumulative traffic, and TCP status pills.
  Widget? _buildNetInterfaces(ServerState srv) {
    final ss = srv.status;
    final ns = ss.netSpeed;
    if (ns.ifaces.isEmpty) return null;
    final realSet = ns.realIfaces.toSet();
    final ifaces = [...ns.ifaces]
      ..sort((a, b) {
        final sa =
            (ns.speedInBytesOf(device: a) ?? 0) +
            (ns.speedOutBytesOf(device: a) ?? 0);
        final sb =
            (ns.speedInBytesOf(device: b) ?? 0) +
            (ns.speedOutBytesOf(device: b) ?? 0);
        final ta =
            (ns.sizeInBytesOf(device: a) ?? BigInt.zero) +
            (ns.sizeOutBytesOf(device: a) ?? BigInt.zero);
        final tb =
            (ns.sizeInBytesOf(device: b) ?? BigInt.zero) +
            (ns.sizeOutBytesOf(device: b) ?? BigInt.zero);
        // Active interfaces (with traffic or live rate) always rank ahead of
        // unused 0 B interfaces (e.g. disconnected Wi-Fi adapters).
        final activeA = (sa > 0 || ta > BigInt.zero) ? 0 : 1;
        final activeB = (sb > 0 || tb > BigInt.zero) ? 0 : 1;
        if (activeA != activeB) return activeA.compareTo(activeB);
        // Keep physical/primary/bridge/VPN interfaces ahead of ephemeral VM
        // tap/veth/firewall ports so the first rows are always the host NICs.
        final ea = _isEphemeralIface(a) ? 1 : 0;
        final eb = _isEphemeralIface(b) ? 1 : 0;
        if (ea != eb) return ea.compareTo(eb);
        final ra = realSet.contains(a) ? 0 : 1;
        final rb = realSet.contains(b) ? 0 : 1;
        if (ra != rb) return ra.compareTo(rb);
        final bySpeed = sb.compareTo(sa);
        if (bySpeed != 0) return bySpeed;
        return tb.compareTo(ta);
      });

    return _buildReadoutCard(
      cardKey: 'net_ifaces',
      icon: Icons.lan_outlined,
      title: 'Network Interfaces & TCP',
      meta: '${ifaces.length} interfaces',
      header: DetailNetTableHeader(style: _layoutStyle),
      rows: [
        for (final (i, dev) in ifaces.indexed)
          DetailIfaceRow(
            name: dev,
            subtitle: ss.ifaceAddrs[dev],
            linkType: _ifaceLinkBadge(
              dev,
              realSet.contains(dev),
              ss.ifaceSpeeds[dev],
            ),
            speedIn: ns.speedIn(device: dev),
            speedOut: ns.speedOut(device: dev),
            sizeIn: ns.sizeIn(device: dev),
            sizeOut: ns.sizeOut(device: dev),
            showDivider: i > 0,
            style: _layoutStyle,
          ),
      ],
      extra: [
        if (DetailTcpPillBar.hasData(ss.tcp, ss.tcpStates))
          DetailTcpPillBar(
            tcp: ss.tcp,
            tcpStates: ss.tcpStates,
            style: _layoutStyle,
          ),
      ],
      initiallyExpanded: _getInitExpand(ifaces.length, 6),
    );
  }

  /// GPU accelerators card with rich hardware stats, VRAM bars, and inline
  /// process lists.
  Widget? _buildGpuView(ServerState srv) {
    final gpus = srv.status.gpus;
    if (gpus.isEmpty) return null;

    return _buildReadoutCard(
      cardKey: 'gpu',
      icon: ServerDetailCards.gpu.icon,
      title: 'GPU',
      verdict: (text: '${gpus.length} active', tone: ReadoutVerdict.ok),
      rows: gpus.map(_buildGpuItem).toList(),
      initiallyExpanded: _getInitExpand(gpus.length, 4),
    );
  }

  Widget _buildGpuItem(GpuItem item) {
    return DetailGpuRichRow(
      item: item,
      style: _layoutStyle,
      onTap: () => _onTapGpuItem(item),
    );
  }

  /// One card in full: every reading it reports, and what is holding its
  /// memory.
  ///
  /// The row above carries the two figures that fit on a line — load and
  /// temperature — and this is the rest, in the order it is read in: what the
  /// card is, what it is doing, then who is doing it. A process list on its
  /// own was what this used to be, which left a card reporting no processes
  /// with nothing to open at all.
  void _onTapGpuItem(GpuItem item) {
    final mem = item.memory;
    final scheme = Theme.of(context).colorScheme;
    final rows = <({String k, String v})>[
      if (item.utilization case final util?) (k: l10n.used, v: ReadingFmt.pct(util)),
      if (item.temperature case final t?)
        (k: libL10n.temperature, v: ReadingFmt.temp(t.toDouble())),
      if (item.power case final power?) (k: l10n.power, v: power),
      if (item.fanSpeed case final fan?)
        (k: l10n.fan, v: '$fan${item.vendor == 'nvidia' ? '%' : ' RPM'}'),
      if (item.clockSpeed case final clock?)
        (k: l10n.clockSpeed, v: '$clock MHz'),
      if (mem != null)
        (k: libL10n.memory, v: '${mem.used} / ${mem.total} ${mem.unit}'),
      (k: l10n.vendor, v: item.vendor),
    ];
    final processes = mem?.processes ?? const <GpuSmiMemProcess>[];

    showRowsSheet<void>(
      context,
      title: '${item.name} · ${item.id}',
      rows: (_) => [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 17, endIndent: 17),
          ServerDetailReadoutRow(k: row.k, v: row.v),
        ],
        if (processes.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 17, 17, 5),
            child: Text(
              l10n.processesFmt(processes.length),
              style: UIs.text11Grey.copyWith(color: scheme.primary),
            ),
          ),
          // Under WDDM (Windows, WSL) the driver gives no per-process
          // memory, which arrives as 0, and a name only with privilege.
          for (final process in processes)
            ServerDetailReadoutRow(
              k: process.name.isEmpty ? 'PID ${process.pid}' : process.name,
              sub: process.name.isEmpty ? null : 'PID ${process.pid}',
              v: process.memory > 0 ? '${process.memory} MiB' : '--',
            ),
        ],
      ],
    );
  }

  /// Every battery but the first, which is the row's.
  ///
  /// A host reporting several is reporting its peripherals — a mouse, a
  /// keyboard, a headset — and those are a table: a name, a state and a charge
  /// each, with no line worth drawing behind any of them. A machine with one
  /// battery has no card at all, because the row already says everything this
  /// would.
  Widget? _buildBatteries(ServerState srv) {
    final ss = srv.status;
    if (ss.batteries.length < 2) return null;

    return _buildReadoutCard(
      cardKey: 'battery',
      icon: ServerDetailCards.battery.icon,
      title: libL10n.battery,
      rows: ss.batteries.map(_buildBatteryItem).toList(),
      footer: readoutCountNote(
        ss.batteries.length,
        l10n.unitBatteries,
        full: _cardsFull.contains('battery'),
      ),
      initiallyExpanded: _getInitExpand(ss.batteries.length, 2),
    );
  }

  Widget _buildBatteryItem(Battery battery) {
    return ServerDetailReadoutRow(
      k: battery.name ?? libL10n.unknown,
      sub: [
        battery.status.name,
        if (battery.cycle case final cycle?) '${l10n.cycle} $cycle',
      ].join(' · '),
      v: ReadingFmt.pct(battery.percent?.toDouble()),
      style: _layoutStyle,
    );
  }

  /// Core kernel thermal zones (`/sys/class/thermal`, `hwmon`), rendered as a
  /// multi-column grid in both Bento and Crisp styles.
  ///
  /// [withWebApps] puts the detected web apps in this card too; Crisp keeps
  /// them in a card of their own, under its Network filter.
  ({Widget card, bool inlinedWebApps})? _buildSensorsWithServices(
    ServerState srv, {
    required bool withWebApps,
  }) {
    final ss = srv.status;
    final hasTemps = ss.temps.devices.isNotEmpty;
    if (!hasTemps) {
      return null;
    }

    final temps = {for (final d in ss.temps.devices) d: ?ss.temps.get(d)};
    final count = temps.length;
    final webAppState =
        withWebApps && !_cardsOff.contains(ServerDetailCards.webApps.name)
        ? ref.watch(webAppsProvider(srv.spi.id))
        : null;
    final apps = webAppState?.error == null ? webAppState?.apps : null;
    final inlineApps = apps != null && apps.isNotEmpty;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = _layoutStyle == StatusLayoutStyle.crisp;

    return (
      card: _buildReadoutCard(
        cardKey: 'sensor',
        icon: Icons.thermostat,
        title: libL10n.temperature,
        meta: '$count probes',
        extra: [
          DetailSensorsGrid(
            temps: temps,
            style: _layoutStyle,
          ),
          if (inlineApps)
            Padding(
              padding: EdgeInsets.fromLTRB(
                isCrisp ? 4 : 16,
                4,
                isCrisp ? 4 : 16,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.webApps, style: UIs.text11Grey),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final app in apps)
                        () {
                          final status = webAppStatus(app);
                          final dotColor = status.$2.color(scheme);
                          final tip = [
                            status.$1,
                            if (app.failing.isNotEmpty) app.failing.join(', '),
                          ].join(' · ');
                          final chip = InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: app.proxy
                                ? () => openWebApp(ref, srv.spi.id, app.id)
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.onSurface.withValues(
                                  alpha: app.proxy ? 0.05 : 0.025,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: scheme.outlineVariant.withValues(
                                    alpha: 0.3,
                                  ),
                                  width: 0.7,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: dotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    app.titleIn(locale),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: scheme.onSurface.withValues(
                                        alpha: app.proxy ? 0.88 : 0.55,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                          return tip.isEmpty
                              ? chip
                              : Tooltip(message: tip, child: chip);
                        }(),
                    ],
                  ),
                ],
              ),
            ),
        ],
        initiallyExpanded: inlineApps ? true : _getInitExpand(count, 6),
      ),
      inlinedWebApps: inlineApps,
    );
  }

  Widget? _buildPve(ServerState srv) {
    // One primary-key lookup; the row is not part of `Spi`.
    if (Stores.pve.fetch(srv.spi.id) == null) return null;
    void openVirt() {
      ref.read(virtHostRequestProvider.notifier).go(srv.spi.id);
      ref.read(homeTabRequestProvider.notifier).go(AppTab.virt);
    }

    final canQueryVirt =
        srv.client != null ||
        SpiRouteQuery.hasEnabledKind(srv.spi, NodeKind.monitor) ||
        SpiRouteQuery.isLocalServer(srv.spi) ||
        _virtSubscribed.contains(srv.spi.id);
    if (!canQueryVirt) {
      return _buildReadoutCard(
        cardKey: 'pve',
        icon: FontAwesome.server_solid,
        title: 'PVE',
        onTap: openVirt,
      );
    }
    _virtSubscribed.add(srv.spi.id);

    final virt = ref.watch(virtHostProvider(srv.spi.id));
    final guests = [
      for (final g in virt.guests)
        if (!g.template) g,
    ]..sort((a, b) {
        final ra = a.state == VirtGuestState.running ? 0 : 1;
        final rb = b.state == VirtGuestState.running ? 0 : 1;
        if (ra != rb) return ra.compareTo(rb);
        return (a.vmid ?? 0).compareTo(b.vmid ?? 0);
      });

    if (guests.isEmpty) {
      return _buildReadoutCard(
        cardKey: 'pve',
        icon: FontAwesome.server_solid,
        title: 'PVE',
        onTap: openVirt,
      );
    }

    final running = guests
        .where((g) => g.state == VirtGuestState.running)
        .length;
    return _buildReadoutCard(
      cardKey: 'pve',
      icon: FontAwesome.server_solid,
      title: 'PVE',
      meta: '${guests.length} guests',
      verdict: (
        text: '$running running',
        tone: running > 0 ? ReadoutVerdict.ok : ReadoutVerdict.idle,
      ),
      extra: [
        DetailPveGuestsTable(
          guests: guests,
          statsOf: virt.statsOf,
          style: _layoutStyle,
          onTapGuest: (_) => openVirt(),
        ),
      ],
      footer: guests.length > 8
          ? l10n.shownOfFmt(8, guests.length, 'guests')
          : '',
      onTap: openVirt,
      initiallyExpanded: true,
    );
  }

  Widget? _buildCustomCmd(ServerState srv) {
    final ss = srv.status;
    if (ss.customCmds.isEmpty) return null;
    return _buildReadoutCard(
      cardKey: 'custom',
      icon: MingCute.command_line,
      title: l10n.customCmd,
      rows: ss.customCmds.entries.map(_buildCustomCmdItem).toList(),
      footer: readoutCountNote(
        ss.customCmds.length,
        l10n.unitCommands,
        full: _cardsFull.contains('custom'),
      ),
      initiallyExpanded: _getInitExpand(ss.customCmds.length),
    );
  }

  Widget _buildCustomCmdItem(MapEntry<String, String> cmd) {
    // A command that printed several lines has only its first on the row; the
    // rest is what tapping opens, because a row is one line by construction.
    // The output keeps the newline it was printed with, so [readoutCommandLines]
    // drops the one at the very end rather than reading it as a second line.
    final lines = readoutCommandLines(cmd.value);
    return ServerDetailReadoutRow(
      k: cmd.key,
      v: lines.first,
      style: _layoutStyle,
      onTap: lines.length > 1 ? () => _onTapCustomItem(cmd) : null,
    );
  }

  void _onTapCustomItem(MapEntry<String, String> cmd) {
    _showClosableDetailDialog(
      title: cmd.key,
      child: SingleChildScrollView(
        child: Text(cmd.value, style: UIs.text13Grey),
      ),
    );
  }
}
