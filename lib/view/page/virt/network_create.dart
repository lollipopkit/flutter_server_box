import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/network_pending.dart';
import 'package:server_box/view/widget/progress_line.dart';

const _unset = Object();

final class _NetCreateState {
  const _NetCreateState({
    this.mode,
    this.node,
    this.dhcp = true,
    this.vlanAware = false,
    this.creating = false,
    this.rangeTyped = false,
    this.rev = 0,
  });

  final String? mode;
  final String? node;
  final bool dhcp;
  final bool vlanAware;
  final bool creating;
  final bool rangeTyped;
  final int rev;

  _NetCreateState copyWith({
    Object? mode = _unset,
    Object? node = _unset,
    bool? dhcp,
    bool? vlanAware,
    bool? creating,
    bool? rangeTyped,
    int? rev,
  }) => _NetCreateState(
    mode: identical(mode, _unset) ? this.mode : mode as String?,
    node: identical(node, _unset) ? this.node : node as String?,
    dhcp: dhcp ?? this.dhcp,
    vlanAware: vlanAware ?? this.vlanAware,
    creating: creating ?? this.creating,
    rangeTyped: rangeTyped ?? this.rangeTyped,
    rev: rev ?? this.rev,
  );
}

final _netCreateProvider = NotifierProvider.autoDispose
    .family<_NetCreateNotifier, _NetCreateState, Object>(_NetCreateNotifier.new);

final class _NetCreateNotifier extends Notifier<_NetCreateState> {
  _NetCreateNotifier(this.key);

  final Object key;

  @override
  _NetCreateState build() => const _NetCreateState();

  void setMode(String value) => state = state.copyWith(mode: value);
  void setNode(String value) => state = state.copyWith(node: value);
  void setDhcp(bool value) => state = state.copyWith(dhcp: value);
  void setVlanAware(bool value) => state = state.copyWith(vlanAware: value);
  void setCreating(bool value) => state = state.copyWith(creating: value);
  void markRangeTyped() =>
      state = state.copyWith(rangeTyped: true, rev: state.rev + 1);
  void bump() => state = state.copyWith(rev: state.rev + 1);
}

/// A new network — the design's form in the detail pane: libvirt's virtual
/// network (NAT, routed, isolated, or a host bridge's), or a PVE Linux
/// bridge, which waits in the node's pending configuration until applied.
class VirtNetworkCreateView extends ConsumerStatefulWidget {
  const VirtNetworkCreateView({
    super.key,
    required this.serverId,
    required this.onCancel,
    required this.onCreated,
    this.leading,
  });

  final String serverId;
  final VoidCallback onCancel;

  /// The new network's id.
  final ValueChanged<String> onCreated;
  final Widget? leading;

  @override
  ConsumerState<VirtNetworkCreateView> createState() =>
      _VirtNetworkCreateViewState();
}

class _VirtNetworkCreateViewState extends ConsumerState<VirtNetworkCreateView>
    with VirtPaneRows<VirtNetworkCreateView> {
  final _stateKey = Object();
  final _name = TextEditingController();
  final _bridge = TextEditingController();
  final _cidr = TextEditingController();
  final _dhcpStart = TextEditingController();
  final _dhcpEnd = TextEditingController();

  _NetCreateNotifier get _notifier =>
      ref.read(_netCreateProvider(_stateKey).notifier);

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      try {
        final nets = await ref.read(
          virtNetworksProvider(widget.serverId).future,
        );
        _applyPrefill(nets);
      } catch (_) {}
    });
  }

  void _applyPrefill(List<VirtNetwork> nets) {
    if (!mounted) return;
    final host = ref.read(virtHostProvider(widget.serverId));
    final pve = host.data?.capabilities.networkApply ?? false;
    final node =
        ref.read(_netCreateProvider(_stateKey)).node ??
        host.data?.host.nodes.firstWhereOrNull((n) => n.online)?.name;
    _prefill(pve, nets, node);
    _notifier.bump();
  }

  @override
  void dispose() {
    _name.dispose();
    _bridge.dispose();
    _cidr.dispose();
    _dhcpStart.dispose();
    _dhcpEnd.dispose();
    super.dispose();
  }

  /// A name and an address nothing else on the host has, as the design
  /// fills them in: `vmbrN` on PVE, a /24 in 192.168.150+ on libvirt.
  void _prefill(bool pve, List<VirtNetwork> nets, String? node) {
    if (pve) {
      if (_name.text.trim().isNotEmpty) return;
      final taken = {for (final n in nets) if (n.node == node) n.name};
      var i = 1;
      while (taken.contains('vmbr$i')) {
        i++;
      }
      _name.text = 'vmbr$i';
      return;
    }
    if (_cidr.text.trim().isNotEmpty) return;
    for (var third = 150; third < 255; third++) {
      final cidr = '192.168.$third.1/24';
      final issue = virtResourceIssue(
        VirtNetworkCreate(name: 'x', mode: 'nat', cidr: cidr),
        host: VirtHostKind.libvirt,
        networks: nets,
      );
      if (issue == null) {
        _cidr.text = cidr;
        _fillRange();
        return;
      }
    }
  }

  void _fillRange() {
    if (ref.read(_netCreateProvider(_stateKey)).rangeTyped) return;
    final r = virtDefaultDhcpRange(_cidr.text);
    _dhcpStart.text = r?.$1 ?? '';
    _dhcpEnd.text = r?.$2 ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(_netCreateProvider(_stateKey));
    final host = ref.watch(virtHostProvider(widget.serverId));
    final caps = host.data?.capabilities ?? const VirtCapabilities();
    final pve = caps.networkApply;
    final netsAsync = ref.watch(virtNetworksProvider(widget.serverId));
    final nets = netsAsync.value;
    final nodes = [
      for (final n in host.data?.host.nodes ?? const <VirtNode>[])
        if (n.online) n.name,
    ];
    final node = pve
        ? (nodes.contains(form.node) ? form.node : nodes.firstOrNull)
        : null;
    final modes = caps.networkModes;
    final mode = modes.contains(form.mode)
        ? form.mode!
        : modes.firstOrNull ?? 'nat';
    final hostBridge = !pve && mode == 'bridge';
    final dhcp = !pve && !hostBridge && form.dhcp;
    final change = VirtNetworkCreate(
      name: _name.text.trim(),
      mode: mode,
      node: node,
      bridge: pve || hostBridge ? _bridge.text.trim() : null,
      cidr: hostBridge ? null : _cidr.text.trim(),
      dhcpStart: dhcp ? _dhcpStart.text.trim() : null,
      dhcpEnd: dhcp ? _dhcpEnd.text.trim() : null,
      vlanAware: pve && form.vlanAware,
    );
    final issue = virtResourceIssue(
      change,
      host: pve ? VirtHostKind.pve : VirtHostKind.libvirt,
      networks: nets ?? const [],
    );
    String? on(Set<VirtResIssue> which) => which.contains(issue)
        ? virtResIssueText(issue)
        : null;
    final ready = nets != null && issue == null && !form.creating;
    return Scaffold(
      appBar: virtResourceBar(
        name: pve ? l10n.virtNetNewBridge : l10n.virtNetNew,
        icon: Icons.add_circle_outline,
        leading: widget.leading,
        actions: [
          BarAction(
            icon: Icons.close,
            label: libL10n.cancel,
            onTap: widget.onCancel,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: 3, child: form.creating ? const ProgressLine() : null),
          Expanded(
            child: buildPaneGroups(
              [
                VirtPaneGroup(
                  key: 'new',
                  title: pve ? 'Linux bridge' : l10n.virtNetVirtual,
                  right:
                      ref.read(serversProvider).servers[widget.serverId]?.name ?? '',
                  warn: false,
                  indexNote: mode,
                  rows: [
                    paneInputRow([Input(
                      key: const ValueKey('net:new:name'),
                      controller: _name,
                      label: libL10n.name,
                      icon: Icons.label_outline,
                      hint: pve ? 'vmbr2' : 'lab-2',
                      noWrap: true,
                      suggestion: false,
                      errorText: _name.text.isEmpty
                          ? null
                          : on(const {VirtResIssue.nameInvalid, VirtResIssue.nameTaken}),
                      onChanged: (_) => _notifier.bump(),
                    )]),
                    if (pve && nodes.length > 1)
                      paneSeg(
                        Icons.dns_outlined,
                        libL10n.node,
                        nodes,
                        node,
                        key: 'net:new:node',
                        onSelected: _notifier.setNode,
                      ),
                    if (!pve)
                      paneChoice([
                        for (final m in modes)
                          VirtPaneChoice(
                            key: 'net:new:mode:$m',
                            icon: switch (m) {
                              'nat' => Icons.router_outlined,
                              'route' => Icons.alt_route,
                              'isolated' => Icons.link_off,
                              _ => Icons.lan_outlined,
                            },
                            label: switch (m) {
                              'nat' => 'NAT',
                              'route' => l10n.virtNetRouted,
                              'isolated' => l10n.virtNetIsolated,
                              _ => l10n.virtNetBridged,
                            },
                            sub: switch (m) {
                              'nat' => l10n.virtNetNatTip,
                              'route' => l10n.virtNetRoutedTip,
                              'isolated' => l10n.virtNetIsolatedTip,
                              _ => l10n.virtNetBridgedTip,
                            },
                            selected: m == mode,
                            onTap: () => _notifier.setMode(m),
                          ),
                      ]),
                    if (pve || hostBridge)
                      paneInputRow([Input(
                        key: const ValueKey('net:new:bridge'),
                        controller: _bridge,
                        label: pve ? l10n.virtNetBridgePorts : l10n.virtNetHostBridge,
                        icon: Icons.settings_ethernet,
                        hint: pve ? l10n.virtNetPortsHint : 'br1',
                        noWrap: true,
                        suggestion: false,
                        errorText: on(const {VirtResIssue.bridgeInvalid}),
                        onChanged: (_) => _notifier.bump(),
                      )]),
                    if (!hostBridge)
                      paneInputRow([Input(
                        key: const ValueKey('net:new:cidr'),
                        controller: _cidr,
                        label: 'IPv4 / CIDR',
                        icon: Icons.language,
                        hint: pve ? '10.20.0.1/24' : '192.168.150.1/24',
                        noWrap: true,
                        suggestion: false,
                        errorText: on(const {
                          VirtResIssue.cidrInvalid,
                          VirtResIssue.subnetTaken,
                        }),
                        onChanged: (_) {
                          _fillRange();
                          _notifier.bump();
                        },
                      )]),
                    if (!pve && !hostBridge) ...[
                      paneToggle(
                        Icons.dns_outlined,
                        'DHCP',
                        form.dhcp,
                        key: 'net:new:dhcp',
                        note: l10n.virtNetDhcpTip,
                        onChanged: _notifier.setDhcp,
                      ),
                      if (form.dhcp)
                        paneInputRow([
                          Input(
                            key: const ValueKey('net:new:dhcp:start'),
                            controller: _dhcpStart,
                            label: l10n.virtNetDhcpRange,
                            icon: Icons.format_list_numbered,
                            noWrap: true,
                            suggestion: false,
                            errorText: on(const {VirtResIssue.dhcpInvalid}),
                            onChanged: (_) => _notifier.markRangeTyped(),
                          ),
                          Input(
                            key: const ValueKey('net:new:dhcp:end'),
                            controller: _dhcpEnd,
                            label: '–',
                            noWrap: true,
                            suggestion: false,
                            onChanged: (_) => _notifier.markRangeTyped(),
                          ),
                        ]),
                    ],
                    if (pve) ...[
                      paneToggle(
                        Icons.segment,
                        l10n.virtNetVlanAware,
                        form.vlanAware,
                        key: 'net:new:vlan',
                        note: l10n.virtNetVlanTip,
                        onChanged: _notifier.setVlanAware,
                      ),
                      paneText(l10n.virtNetPveApplyNote),
                    ],
                    paneActions([
                      VirtPaneAction(
                        libL10n.cancel,
                        icon: Icons.close,
                        onTap: widget.onCancel,
                      ),
                      VirtPaneAction(
                        libL10n.create,
                        key: 'net:new:create',
                        primary: true,
                        onTap: ready
                            ? () => unawaited(_create(change, pve))
                            : null,
                      ),
                    ]),
                  ],
                ),
              ],
              header: [
                if (netsAsync.hasError)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: VirtErrCard(
                      netsAsync.error!,
                      onRetry: _retryInventory,
                    ),
                  ),
                if (pve)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: VirtNetworkPendingCard(serverId: widget.serverId, node: node),
                  ),
              ],
              onRefresh: _retryInventory,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _retryInventory() async {
    try {
      final nets = await ref.refresh(
        virtNetworksProvider(widget.serverId).future,
      );
      _applyPrefill(nets);
    } catch (_) {
      // The provider error state surfaces through VirtErrCard.
    }
  }

  Future<void> _create(VirtNetworkCreate change, bool pve) async {
    _notifier.setCreating(true);
    final ok = await virtManage(ref, widget.serverId, change);
    if (!mounted) return;
    _notifier.setCreating(false);
    if (ok) widget.onCreated(pve ? '${change.node}/${change.name}' : change.name);
  }
}
