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

  /// The card a section gets when its command could not be read.
  ///
  /// A card that hides when it is empty answers "this machine has none of
  /// these", which is the wrong answer for a machine whose `smartctl` is not
  /// installed or whose `sensors` is not permitted — and it is the answer this
  /// page gave for as long as the failure was invisible. So the card is drawn,
  /// with what the command said in place of the table.
  ///
  /// Not an alarm. A metric row that failed goes red because a reading
  /// disappeared from where one had been; here nothing disappeared, and what
  /// the card owes the reader is the reason, not a warning. The raw text is
  /// behind the same expander the rows would have been, because it is a shell's
  /// wording rather than this app's and it is what a bug report needs.
  Widget _buildFailedCard({
    required String cardKey,
    required IconData icon,
    required String title,
    required String err,
  }) {
    return _buildReadoutCard(
      cardKey: cardKey,
      icon: icon,
      title: title,
      headline: (value: l10n.unavailable, note: err.split('\n').first),
      extra: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            _layoutStyle == StatusLayoutStyle.crisp ? 4 : 17,
            0,
            _layoutStyle == StatusLayoutStyle.crisp ? 4 : 17,
            7,
          ),
          child: SelectableText(
            err,
            style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
          ),
        ),
      ],
      footer: l10n.metricUnavailableTip,
      initiallyExpanded: false,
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

  /// Unified Storage & S.M.A.R.T. card combining per-mount usage/IO bars with
  /// the 5-column drive health table (mirroring the Bento/Crisp redesign).
  Widget? _buildStorageAndSmart(ServerState srv) {
    final ss = srv.status;
    final flat = ss.disk.isEmpty ? const <({Disk disk, int depth})>[] : _flattenDisks(ss.disk);
    final smartEnabled = !_cardsOff.contains(ServerDetailCards.smart.name);
    final smarts = smartEnabled ? ss.diskSmart : const <DiskSmart>[];
    final smartNoPerm = smartEnabled && smarts.isEmpty && ss.diskSmartNoPerm;
    final smartErr =
        smartEnabled && smarts.isEmpty && !smartNoPerm ? ss.sectionErrs['smart'] : null;
    final blocks = ss.blockDevices;

    if (flat.isEmpty && smarts.isEmpty && blocks.isEmpty) {
      if (smartNoPerm) {
        return _buildSmartNoPermCard(srv);
      }
      if (smartErr != null) {
        return _buildFailedCard(
          cardKey: 'smart',
          icon: ServerDetailCards.smart.icon,
          title: l10n.diskHealth,
          err: smartErr,
        );
      }
      return null;
    }

    // Only SMART present (e.g. hosts without df output or SMART-only fixtures):
    // keep the dedicated Disk Health card with its verdict & sorted rows.
    if (flat.isEmpty && smarts.isNotEmpty && blocks.isEmpty) {
      return _buildDiskSmart(srv);
    }

    final sortedSmarts = smarts.isEmpty
        ? const <DiskSmart>[]
        : ([...smarts]..sort((a, b) => _smartRank(a).compareTo(_smartRank(b))));
    final hasSmart = sortedSmarts.isNotEmpty;
    final title = hasSmart || (smartEnabled && blocks.isNotEmpty)
        ? 'Storage & S.M.A.R.T.'
        : l10n.filesystems;
    final meta = [
      if (flat.isNotEmpty) '${flat.length} mounts',
      if (hasSmart)
        '${sortedSmarts.length} drives'
      else if (blocks.isNotEmpty)
        '${blocks.length} drives',
    ].join(' · ');
    final smartVerdict = hasSmart ? _smartVerdict(sortedSmarts) : null;
    final showSmartVerdict =
        smartVerdict != null && smartVerdict.tone != ReadoutVerdict.ok;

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
      verdict: showSmartVerdict ? smartVerdict : null,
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
        if (hasSmart)
          DetailSmartTable(
            smarts: sortedSmarts,
            style: _layoutStyle,
            onTapSmart: _onTapDiskSmartItem,
          )
        else if (blocks.isNotEmpty)
          DetailBlockDevicesTable(
            devices: blocks,
            style: _layoutStyle,
            onTap: openBlockDevicesSheet,
          ),
        if (smartNoPerm) _buildSmartNoPermNotice(srv),
        if (smartErr != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              _layoutStyle == StatusLayoutStyle.crisp ? 4 : 16,
              4,
              _layoutStyle == StatusLayoutStyle.crisp ? 4 : 16,
              6,
            ),
            child: Text(
              '${l10n.diskHealth}: ${smartErr.split('\n').first}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: UIs.text11Grey,
            ),
          ),
        if (hasSmart && blocks.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              _layoutStyle == StatusLayoutStyle.crisp ? 4 : 16,
              2,
              _layoutStyle == StatusLayoutStyle.crisp ? 4 : 16,
              4,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: openBlockDevicesSheet,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.account_tree_outlined,
                        size: 13.5,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${l10n.blockDevices} (${blocks.length})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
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

  /// Every drive's health in one card, worst first.
  ///
  /// Six drives are not six cards: what is read off this is one conclusion —
  /// whether anything is failing — and the rows are what to look at once the
  /// answer is no longer "all of them passed". The attributes behind a drive
  /// are two dozen numbers and stay one tap away.
  Widget _buildSmartNoPermCard(ServerState srv) {
    return _buildReadoutCard(
      cardKey: 'smart',
      icon: ServerDetailCards.smart.icon,
      title: l10n.diskHealth,
      headline: (value: l10n.smartNoPerm, note: 'smartctl'),
      extra: [_buildSmartNoPermNotice(srv)],
    );
  }

  Widget _buildSmartNoPermNotice(ServerState srv) {
    final scheme = Theme.of(context).colorScheme;
    final padH = _layoutStyle == StatusLayoutStyle.crisp ? 4.0 : 16.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(padH, 4, padH, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: scheme.tertiary,
          ),
          UIs.width7,
          Expanded(
            child: Text(
              '${l10n.diskHealth}: ${l10n.smartNoPerm}',
              style: UIs.text12Grey,
            ),
          ),
          Btn.text(
            text: l10n.smartConfigure,
            onTap: () => _showSmartPermSheet(srv),
          ),
        ],
      ),
    );
  }

  String _smartUserOf(Spi spi) {
    final u = spi.ssh?.user ?? '';
    if (RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(u)) return u;
    return r'$USER';
  }

  Future<void> _showSmartPermSheet(ServerState srv) async {
    final pageContext = context;
    final spi = srv.spi;
    final user = _smartUserOf(spi);
    final diskScript =
        'PATH="\$PATH:/usr/sbin:/sbin"; '
        'if command -v usermod >/dev/null 2>&1; then usermod -aG disk $user; '
        'elif command -v addgroup >/dev/null 2>&1; then addgroup $user disk; '
        'else echo "usermod/addgroup not found" >&2; exit 1; fi';
    final sudoScript =
        'PATH="\$PATH:/usr/sbin:/sbin"; '
        'SMARTCTL=\$(command -v smartctl || echo /usr/sbin/smartctl); '
        'TMP=\$(mktemp); '
        "printf '%s\\n' '$user ALL=(root) NOPASSWD: '\$SMARTCTL > \"\$TMP\" "
        '&& chmod 440 "\$TMP" '
        '&& if command -v visudo >/dev/null 2>&1; then visudo -cf "\$TMP" >/dev/null || { rm -f "\$TMP"; exit 1; }; fi '
        '&& mv "\$TMP" /etc/sudoers.d/zz-serverbox-smartctl';
    final diskDisplayCmd = 'sudo usermod -aG disk $user';
    final sudoDisplayCmd =
        "echo '$user ALL=(root) NOPASSWD: /usr/sbin/smartctl' | sudo tee /etc/sudoers.d/zz-serverbox-smartctl && sudo chmod 440 /etc/sudoers.d/zz-serverbox-smartctl";
    final isSsh = !spi.local && srv.effectiveTransport == ServerTransport.ssh;
    final hasSshTerminal = !spi.local && spi.ssh != null;
    final sudoProp = Stores.setting.smartctlSudoServers;
    var tab = 0;
    var copied = false;
    var running = false;
    String? errMsg;

    await pageContext.showSheet<void>(
      title: l10n.smartPermSheetTitle,
      child: StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final displayCmd = tab == 0 ? diskDisplayCmd : sudoDisplayCmd;
          final script = tab == 0 ? diskScript : sudoScript;
          final note = tab == 0
              ? l10n.smartPermDiskNote
              : (isSsh ? l10n.smartPermSudoNote : l10n.smartPermMonitorSudoNote);
          final sudoEnabled = sudoProp.fetch().contains(spi.id);

          Future<void> applyNow() async {
            if (running) return;
            setSheetState(() {
              running = true;
              errMsg = null;
            });
            try {
              final notifier = ref.read(serverProvider(spi.id).notifier);
              final exec = await notifier.ensureExec();
              if (!sheetCtx.mounted) return;
              final result = await SudoPassword.retry(
                sheetCtx,
                spi.id,
                label: spi.ssh?.user,
                attempt: (password) => PrivilegedExec.run(
                  exec,
                  script,
                  isRoot: password == null && spi.isRoot,
                  password: password,
                ),
                rejected: (r) => r.sudoRejected,
              );
              if (!sheetCtx.mounted) return;
              if (result == null) {
                // User cancelled the sudo password prompt.
                setSheetState(() => running = false);
                return;
              }
              if (!result.succeeded) {
                final detail = result.stderr.trim().isNotEmpty
                    ? result.stderr.trim()
                    : result.stdout.trim();
                setSheetState(() {
                  running = false;
                  errMsg = detail.isNotEmpty ? detail : l10n.smartPermFailed;
                });
                return;
              }
              if (isSsh) {
                _setSmartctlSudo(spi.id, enable: tab == 1);
                if (tab == 0) {
                  // Group membership takes effect on a new SSH login session.
                  notifier.closeConnection();
                }
              }
              pageContext.popSheet();
              Toast.show(l10n.smartPermApplied);
              unawaited(notifier.refresh(interactive: true));
            } catch (e) {
              if (!sheetCtx.mounted) return;
              setSheetState(() {
                running = false;
                errMsg = e.toString();
              });
            }
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.smartPermSheetSub, style: UIs.text13Grey),
              UIs.height13,
              SegmentedTabs<int>(
                expand: true,
                selected: tab,
                onSelected: (v) {
                  if (running) return;
                  setSheetState(() {
                    tab = v;
                    copied = false;
                    errMsg = null;
                  });
                },
                segments: [
                  SegmentedTab(value: 0, label: l10n.smartPermTabDisk),
                  SegmentedTab(value: 1, label: l10n.smartPermTabSudo),
                ],
              ),
              UIs.height13,
              CardX(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SelectableText(
                          displayCmd,
                          style: UIs.text12.copyWith(fontFamily: 'monospace'),
                        ),
                      ),
                      Btn.icon(
                        icon: Icon(
                          copied ? Icons.check : Icons.copy,
                          size: 18,
                        ),
                        text: libL10n.copy,
                        onTap: () {
                          Pfs.copy(displayCmd);
                          setSheetState(() => copied = true);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              UIs.height7,
              Text(note, style: UIs.text12Grey),
              if (errMsg case final err?) ...[
                UIs.height7,
                Text(
                  err,
                  style: UIs.text12.copyWith(
                    color: Theme.of(sheetCtx).colorScheme.error,
                  ),
                ),
              ],
              if (isSsh && sudoEnabled) ...[
                UIs.height7,
                Align(
                  alignment: Alignment.centerLeft,
                  child: Btn.text(
                    text: l10n.smartStopSudo,
                    onTap: running
                        ? null
                        : () {
                            _setSmartctlSudo(spi.id, enable: false);
                            setSheetState(() {});
                          },
                  ),
                ),
              ],
              UIs.height13,
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (hasSshTerminal) ...[
                    Btn.text(
                      text: l10n.smartOpenTerminal,
                      onTap: running
                          ? null
                          : () {
                              pageContext.popSheet();
                              unawaited(
                                SSHPage.route.go(
                                  pageContext,
                                  SshPageArgs(
                                    source: ServerSource(spi),
                                    initCmd: displayCmd,
                                    notFromTab: true,
                                  ),
                                ),
                              );
                            },
                    ),
                    UIs.width7,
                  ],
                  if (isSsh)
                    FilledButton(
                      onPressed: running ? null : applyNow,
                      child: running
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                UIs.width7,
                                Text(l10n.smartPermApplying),
                              ],
                            )
                          : Text(l10n.smartPermApply),
                    )
                  else
                    FilledButton(
                      onPressed: () {
                        pageContext.popSheet();
                        unawaited(
                          ref
                              .read(serverProvider(spi.id).notifier)
                              .refresh(interactive: true),
                        );
                      },
                      child: Text(l10n.smartPermRecheck),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _setSmartctlSudo(String id, {required bool enable}) {
    final prop = Stores.setting.smartctlSudoServers;
    final list = List<String>.from(prop.fetch());
    if (enable) {
      if (!list.contains(id)) list.add(id);
    } else {
      list.remove(id);
    }
    prop.put(list);
  }

  Widget? _buildDiskSmart(ServerState srv) {
    final smarts = srv.status.diskSmart;
    if (smarts.isEmpty) {
      if (srv.status.diskSmartNoPerm) {
        return _buildSmartNoPermCard(srv);
      }
      // `smartctl` is missing, or is there and refused: both are why this card
      // was empty, and neither was ever said. A host with no drives it can read
      // still gets nothing.
      if (srv.status.sectionErrs['smart'] case final err?) {
        return _buildFailedCard(
          cardKey: 'smart',
          icon: ServerDetailCards.smart.icon,
          title: l10n.diskHealth,
          err: err,
        );
      }
      return null;
    }

    // Worst first, which is the order the rows are read in and what the
    // headline is about. A drive smartctl could not read sorts between a
    // failing one and a passing one: it is not a drive that is fine.
    final sorted = [...smarts]
      ..sort((a, b) => _smartRank(a).compareTo(_smartRank(b)));
    final worst = sorted.first;
    final wrong = smarts.where((e) => _smartRank(e) < _smartRank(_smartOk));

    DiskSmart? hottest;
    int? oldest;
    for (final smart in smarts) {
      final t = smart.temperature;
      if (t != null && (hottest == null || t > hottest.temperature!)) {
        hottest = smart;
      }
      final hours = smart.powerOnHours;
      if (hours != null && (oldest == null || hours > oldest)) oldest = hours;
    }

    final truncated =
        smarts.length > kReadoutCardRows && !_cardsFull.contains('smart');
    return _buildReadoutCard(
      cardKey: 'smart',
      icon: ServerDetailCards.smart.icon,
      title: l10n.diskHealth,
      verdict: _smartVerdict(smarts),
      // The worst conclusion, not a count of drives: what this card answers is
      // whether anything needs replacing, and on the machine where something
      // does, which one and what it said.
      headline: wrong.isEmpty
          ? (
              value: l10n.devicesFmt(smarts.length),
              note: [
                if (hottest?.temperature case final t?)
                  '${l10n.hottest} ${ReadingFmt.temp(t)}',
                if (oldest != null) '${l10n.oldest} $oldest ${libL10n.hour}',
              ].join(' · '),
            )
          : (
              // `(total, wrong)`: with no `@` metadata gen-l10n orders the
              // placeholders alphabetically, not as the sentence reads them.
              value: l10n.diskWrongOfFmt(smarts.length, wrong.length),
              note: '${worst.device} · ${_smartSummary(worst)}',
            ),
      rows: sorted.map(_buildDiskSmartItem).toList(),
      footer: readoutFooter([
        truncated
            ? l10n.shownOfFmt(kReadoutCardRows, smarts.length, l10n.unitDevices)
            : l10n.countOfFmt(smarts.length, l10n.unitDevices),
        truncated ? l10n.diskSmartOpenTip : l10n.diskSmartSortedTip,
      ]),
      initiallyExpanded: _getInitExpand(smarts.length),
    );
  }

  /// A passing drive, to rank the others against.
  static const _smartOk = DiskSmart(
    device: '',
    healthy: true,
    smartAttributes: {},
  );

  /// Worst first: failing, then whatever reports a non-zero critical count,
  /// then a drive that answered nothing, then the ones that passed. A device
  /// SMART does not apply to is last — it is not a drive with a problem.
  static int _smartRank(DiskSmart smart) {
    if (smart.notApplicable) return 4;
    if (smart.healthy == false) return 0;
    if (smart.faults.isNotEmpty) return 1;
    if (smart.healthy == null) return 2;
    return 3;
  }

  ({String text, ReadoutVerdict tone})? _smartVerdict(List<DiskSmart> smarts) {
    final failing = smarts.where((e) => e.healthy == false).length;
    if (failing > 0) {
      return (text: l10n.diskFailingFmt(failing), tone: ReadoutVerdict.bad);
    }
    final warning = smarts
        .where((e) => !e.notApplicable && (e.healthy == null || e.faults.isNotEmpty))
        .length;
    if (warning > 0) {
      return (text: l10n.diskWarningFmt(warning), tone: ReadoutVerdict.warn);
    }
    return (text: l10n.diskAllPassed, tone: ReadoutVerdict.ok);
  }

  /// What a drive says about itself in one phrase: the first count that should
  /// have been zero, or SMART's own verdict when they all are.
  String _smartSummary(DiskSmart smart) {
    if (smart.notApplicable) return l10n.notApplicable;
    final fault = smart.faults.entries.firstOrNull;
    if (fault != null) return '${fault.value} ${fault.key}';
    return switch (smart.healthy) {
      null => libL10n.unknown,
      true => 'PASSED',
      false => 'FAILING',
    };
  }

  Widget _buildDiskSmartItem(DiskSmart smart) {
    final applicable = !smart.notApplicable;
    return ServerDetailReadoutRow(
      k: smart.device,
      sub: smart.model,
      v: [
        _smartSummary(smart),
        if (smart.temperature case final t?) ReadingFmt.temp(t),
      ].join(' · '),
      dot: _smartTone(smart).color(Theme.of(context).colorScheme),
      style: _layoutStyle,
      // Nothing to open for a device with no attributes, and a chevron that
      // opens an empty sheet is worse than no chevron.
      onTap: applicable ? () => _onTapDiskSmartItem(smart) : null,
    );
  }

  ReadoutVerdict _smartTone(DiskSmart smart) {
    if (smart.notApplicable) return ReadoutVerdict.idle;
    if (smart.healthy == false) return ReadoutVerdict.bad;
    if (smart.healthy == null || smart.faults.isNotEmpty) {
      return ReadoutVerdict.warn;
    }
    return ReadoutVerdict.ok;
  }

  /// One drive's attributes: the readings the card has no room for.
  ///
  /// Two dozen numbers do not belong on the page — the card carries the
  /// verdict and this carries the evidence, in the order it is read in: the
  /// health line first, then the counts that should be zero, then how much
  /// the drive has been used. Each count that is not zero keeps its dot, so
  /// the row that made the card say "1 warning" is the one that stands out
  /// here too.
  void _onTapDiskSmartItem(DiskSmart smart) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <({String k, String v, ReadoutVerdict? dot})>[
      (
        k: l10n.diskHealth,
        v: switch (smart.healthy) {
          null => libL10n.unknown,
          true => 'PASSED',
          false => 'FAILING',
        },
        dot: _smartTone(smart),
      ),
      for (final entry in DiskSmart.criticalAttributes.entries)
        if (smart.getAttribute(entry.key)?.rawValue case final raw?)
          (
            k: entry.value.label,
            v: '$raw',
            // Read as the count the card read it as, so a row without a dot
            // here is never one the card counted as a fault.
            dot: (DiskSmart.countOf(raw) ?? 0) > 0 ? ReadoutVerdict.warn : null,
          ),
      if (smart.powerOnHours case final hours?)
        (k: l10n.powerOnHours, v: '$hours', dot: null),
      if (smart.powerCycleCount case final cycles?)
        (k: l10n.powerCycles, v: '$cycles', dot: null),
      if (smart.ssdLifeLeft case final left?)
        (k: l10n.lifeLeft, v: '$left%', dot: null),
      if (smart.temperature case final t?)
        (k: libL10n.temperature, v: ReadingFmt.temp(t), dot: null),
      if (smart.lifetimeWritesGiB case final written?)
        (k: l10n.lifetimeWrite, v: '$written GiB', dot: null),
      if (smart.lifetimeReadsGiB case final read?)
        (k: l10n.lifetimeRead, v: '$read GiB', dot: null),
      if (smart.averageEraseCount case final erases?)
        (k: l10n.averageErase, v: '$erases', dot: null),
      if (smart.unsafeShutdownCount case final unsafe?)
        (k: l10n.unsafeShutdowns, v: '$unsafe', dot: null),
      if (smart.model case final model?) (k: 'Model', v: model, dot: null),
      if (smart.serial case final serial?) (k: 'Serial', v: serial, dot: null),
    ];

    showRowsSheet<void>(
      context,
      title: '${smart.device} · ${l10n.attributes}',
      rows: (_) => [
        for (final (i, row) in rows.indexed) ...[
          // A line between the readings, not around them: this is a table of
          // numbers and the rule is what keeps a name with its own value.
          if (i > 0) const Divider(height: 1, indent: 17, endIndent: 17),
          ServerDetailReadoutRow(
            k: row.k,
            v: row.v,
            dot: row.dot?.color(scheme),
          ),
        ],
        // Where the numbers came from and when: SMART is read on the extended
        // cadence, so these are minutes old while everything else on the page
        // is seconds old. The command is the other half of the answer — it is
        // what to run to see the same thing.
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 13, 17, 5),
          child: Text(
            [
              'smartctl -A /dev/${smart.device}',
              if (ref.read(serverProvider(widget.args.spi.id))
                      .status
                      .diskSmartAt
                  case final at?)
                l10n.readAgoFmt(at.toAgoStr()),
            ].join(' · '),
            style: UIs.text11Grey.copyWith(fontFamily: 'monospace'),
          ),
        ),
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

  /// What `sensors` (and thermal probes) report, rendered as a multi-column
  /// thermal & fan grid in both Bento and Crisp styles.
  ///
  /// [withWebApps] puts the detected web apps in this card too; Crisp keeps
  /// them in a card of their own, under its Network filter.
  ({Widget card, bool inlinedWebApps})? _buildSensorsWithServices(
    ServerState srv, {
    required bool withWebApps,
  }) {
    final ss = srv.status;
    final hasSensors = ss.sensors.isNotEmpty;
    final hasTemps = ss.temps.devices.isNotEmpty;
    if (!hasSensors && !hasTemps) {
      if (ss.sectionErrs['sensors'] case final err?) {
        return (
          card: _buildFailedCard(
            cardKey: 'sensor',
            icon: Icons.thermostat,
            title: libL10n.sensors,
            err: err,
          ),
          inlinedWebApps: false,
        );
      }
      return null;
    }

    final temps = {for (final d in ss.temps.devices) d: ?ss.temps.get(d)};
    final count =
        ss.sensors.length +
        DetailSensorsGrid.unmatchedTemps(temps, ss.sensors).length;
    // The thermal zones still report when `sensors` failed; what it said is
    // shown with them rather than lost.
    final sensorsErr = hasSensors ? null : ss.sectionErrs['sensors'];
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
        title: 'Thermal & Fan Sensors',
        meta: '$count probes',
        extra: [
          DetailSensorsGrid(
            temps: temps,
            sensors: ss.sensors,
            style: _layoutStyle,
            onTapSensor: _onTapSensorItem,
          ),
          if (sensorsErr != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                isCrisp ? 4 : 17,
                6,
                isCrisp ? 4 : 17,
                4,
              ),
              child: SelectableText(
                'sensors · ${l10n.unavailable}\n$sensorsErr',
                style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
              ),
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

  void _onTapSensorItem(SensorItem srv) {
    context.showSheet(
      title: srv.device,
      child: SingleChildScrollView(
        child: SimpleMarkdown(
          data: srv.toMarkdown,
          styleSheet: MarkdownStyleSheet(
            tableBorder: TableBorder.all(color: Colors.grey),
            tableHead: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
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
        srv.spi.monitorOn != null ||
        srv.spi.local ||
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
