import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/network_edit.dart';
import 'package:server_box/view/page/virt/network_pending.dart';
import 'package:server_box/view/widget/progress_line.dart';

export 'package:server_box/view/page/virt/network_create.dart';
export 'package:server_box/view/page/virt/network_pending.dart'
    show VirtNetworkPendingCard, virtNetworkConfigText;

/// One network — the design's network view: its configuration, edited in
/// place, the guests on it, its configuration file, and what can be done to
/// it.
///
/// The configuration rows are a draft held here, as Hardware's are: nothing
/// reaches the host until Save, and Revert puts them back to what the
/// network is. What saving costs is said beside Save:
///
/// - libvirt writes the definition (`net-define`); the running network
///   keeps what it has until it is restarted, and restarting it cuts off
///   its guests. Both are stated, and the restart is a switch of its own.
/// - PVE writes the node's pending configuration
///   (`PUT /nodes/{node}/network/{iface}`) and applies it only when told
///   to, as its own web UI does: [VirtNetworkPendingCard] says what waits,
///   with Apply and Revert. A bridge carrying the node's management
///   traffic, and any interface that is not a bridge, is shown read-only.
///
/// A network with guests on it cannot be deleted.
class VirtNetworkView extends ConsumerStatefulWidget {
  const VirtNetworkView({
    super.key,
    required this.serverId,
    required this.netId,
    required this.onOpenGuest,
    this.leading,
    this.onSwitch,
    this.onDeleted,
  });

  final String serverId;
  final String netId;
  final Widget? leading;

  /// Opens a guest on it.
  final ValueChanged<String> onOpenGuest;

  /// Moves to another network in place; null where the list is beside this.
  final ValueChanged<String>? onSwitch;

  /// The network was deleted: whatever showed it closes it.
  final VoidCallback? onDeleted;

  @override
  ConsumerState<VirtNetworkView> createState() => _VirtNetworkViewState();
}

class _VirtNetworkViewState extends ConsumerState<VirtNetworkView>
    with VirtPaneRows<VirtNetworkView>, VirtNetworkEditMixin<VirtNetworkView> {
  @override
  String get netServerId => widget.serverId;

  @override
  void dispose() {
    disposeNetDraft();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nets = ref.watch(virtNetworksProvider(netServerId));
    final all = nets.value ?? const <VirtNetwork>[];
    final net = all.firstWhereOrNull((n) => n.id == widget.netId);
    // Another network, or a new read of this one with no draft on it: the
    // rows follow. A draft stays on the read it was made from.
    syncNetDraft(net);
    final at = net == null ? -1 : all.indexOf(net);
    final host = ref.watch(virtHostProvider(netServerId));
    final caps = host.data?.capabilities ?? const VirtCapabilities();
    final switchTo = widget.onSwitch;
    final busy =
        netSaving ||
        net != null &&
            (host.resourceOps.contains('net:${net.id}') ||
                (net.node != null &&
                    host.resourceOps.contains(
                      VirtResourceChange.netNodeScope(net.node!),
                    )));
    final bar = virtResourceBar(
      name: net?.name ?? '',
      icon: Icons.lan_outlined,
      leading: widget.leading,
      position: switchTo != null && at >= 0 ? at + 1 : null,
      total: switchTo != null ? all.length : 0,
      onSwitch: switchTo != null && all.length > 1
          ? () => unawaited(_pick(all, switchTo))
          : null,
      actions: [
        if (net != null && caps.networkStart)
          BarAction(
            key: const ValueKey('net:toggle'),
            icon: net.active
                ? Icons.stop_circle_outlined
                : Icons.play_circle_outline,
            label: net.active ? libL10n.stop : libL10n.start,
            onTap: busy ? null : () => unawaited(_setActive(net, !net.active)),
          ),
      ],
      onRefresh: () {
        ref.invalidate(virtNetworksProvider(netServerId));
        ref.invalidate(virtNetworkChangesProvider(netServerId));
      },
    );
    if (net == null) {
      return Scaffold(
        appBar: bar,
        body: nets.isLoading
            ? const Center(child: SizedLoading.medium)
            : nets.hasError
            ? ListView(
                padding: const EdgeInsets.all(13),
                children: [VirtErrCard(nets.error!)],
              )
            : EmptyPane(icon: Icons.lan_outlined, label: libL10n.empty),
      );
    }
    return Scaffold(
      appBar: bar,
      body: Column(
        children: [
          SizedBox(
            height: 3,
            child: nets.isLoading || busy ? const ProgressLine() : null,
          ),
          Expanded(
            child: buildPaneGroups(
              [
                _configGroup(net, all, caps, busy),
                if (net.takesGuests) _usersGroup(net, host),
                if (virtNetworkConfigText(net) case final text?)
                  _fileGroup(net, text),
                if (caps.networkEdit && net.takesGuests)
                  _opsGroup(net, caps, busy),
              ],
              header: [
                if (caps.networkApply && net.node != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: VirtNetworkPendingCard(
                      serverId: netServerId,
                      node: net.node,
                    ),
                  ),
              ],
              onRefresh: () {
                ref.invalidate(virtNetworkChangesProvider(netServerId));
                return ref.refresh(virtNetworksProvider(netServerId).future);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The design's `cfg` group: the rows that edit the network where the app
  /// may edit it, what it is otherwise, and the draft's Save and Revert.
  VirtPaneGroup _configGroup(
    VirtNetwork net,
    List<VirtNetwork> all,
    VirtCapabilities caps,
    bool busy,
  ) {
    final pve = net.node != null;
    final pveBridge = pve && net.mode == 'bridge';
    // A PVE interface the app must not touch, or one that is not a bridge,
    // is not offered at all.
    final editable =
        caps.networkEditExisting &&
        net.managementEditable &&
        (!pve || pveBridge);
    return VirtPaneGroup(
      key: 'cfg',
      title: pveBridge ? 'Linux bridge' : l10n.virtNetConfig,
      right: net.active ? libL10n.active : libL10n.inactive,
      warn: !net.active,
      dot: net.active ? StatePalette.running : StatePalette.idle,
      indexNote: [net.modeLabel, net.bridge ?? l10n.virtNetInternal].join(' · '),
      rows: [
        if (!editable)
          ..._facts(net, caps, busy)
        else if (pve)
          ...pveEditRows(net, all, busy)
        else
          ...libvirtEditRows(net, all, caps, busy),
        if (caps.networkApply && !net.active) paneText(l10n.virtNetInactivePve),
        if (caps.networkApply && pve && !net.managementEditable)
          paneText(
            net.mode == 'bridge'
                ? l10n.virtNetManagementTip
                : l10n.virtNetPhysicalTip,
          ),
        if (caps.networkRestart && net.pendingRestart) ...[
          paneText(l10n.virtNetEditPending, error: true),
          paneActions([
            VirtPaneAction(
              l10n.virtNetRestart,
              key: 'net:restart',
              icon: Icons.restart_alt,
              onTap: busy ? null : () => unawaited(_restart(net)),
            ),
          ]),
        ],
      ],
    );
  }

  /// What [net] is, read-only: where the app does not edit it.
  List<Widget> _facts(VirtNetwork net, VirtCapabilities caps, bool busy) {
    final pveBridge = net.node != null && net.mode == 'bridge';
    return [
      paneField(Icons.router_outlined, libL10n.mode, net.modeLabel),
      if (net.node case final n?) paneField(Icons.dns_outlined, libL10n.node, n),
      if (net.bridge case final b?)
        paneField(Icons.settings_ethernet, l10n.virtBridge, b, mono: true),
      if (pveBridge)
        paneField(
          Icons.settings_ethernet,
          l10n.virtNetBridgePorts,
          net.ports.isEmpty ? l10n.virtNetInternal : net.ports.join(' '),
          mono: true,
        )
      else if (net.ports.isNotEmpty)
        paneField(Icons.settings_ethernet, l10n.virtPorts, net.ports.join(', '), mono: true),
      paneField(
        Icons.language,
        'IPv4 / CIDR',
        net.cidrs.isEmpty ? '--' : net.cidrs.join('\n'),
        mono: true,
      ),
      if (net.gateway case final g?)
        paneField(Icons.alt_route, libL10n.gateway, g, mono: true),
      if (net.dhcpRanges.isNotEmpty)
        paneField(
          Icons.format_list_numbered,
          l10n.virtNetDhcpRange,
          net.dhcpRanges.join('\n'),
          mono: true,
        ),
      if (net.vlanAware case final v?)
        paneField(Icons.segment, l10n.virtNetVlanAware, v ? libL10n.enabled : libL10n.disabled),
      if (net.vlanId case final id?)
        paneField(Icons.segment, 'VLAN', [id, ?net.vlanDevice].join(' · ')),
      if (net.bondMode case final m?) paneField(Icons.merge_type, libL10n.mode, m),
      if (net.comment case final c? when c.isNotEmpty)
        paneField(Icons.notes, libL10n.note, c),
      autostartRow(net, caps, busy),
      if (net.hosts.isNotEmpty) ...[
        paneText(l10n.virtNetHosts),
        for (final (i, h) in net.hosts.indexed)
          paneField(
            Icons.link,
            h.name?.isNotEmpty ?? false ? h.name! : h.mac,
            '${h.mac} → ${h.ip}',
            key: ValueKey('net:host:$i'),
            mono: true,
          ),
      ] else if (net.node == null)
        paneText(l10n.virtNetHostEmpty),
    ];
  }

  VirtPaneGroup _usersGroup(VirtNetwork net, VirtHostState host) {
    final scheme = Theme.of(context).colorScheme;
    return VirtPaneGroup(
      key: 'users',
      title: l10n.virtAttachedGuests,
      right: '${net.users.length}',
      warn: false,
      indexNote: '${net.users.length}',
      rows: [
        if (net.users.isEmpty) paneText(l10n.virtNoAttachedGuests),
        for (final (i, u) in net.users.indexed)
          Builder(
            key: ValueKey('netguest:$i'),
            builder: (context) {
              final guest = virtGuestOf(host.guests, u);
              final state = guest == null ? null : host.displayState(guest);
              final sub = [?u.device, ?u.ip, ?u.mac].join(' · ');
              return paneBox(
                onTap: guest == null ? null : () => widget.onOpenGuest(guest.id),
                child: Row(
                  children: [
                    SizedBox(
                      width: 19,
                      child: state == null
                          ? paneIcon(Icons.help_outline)
                          : Center(child: VirtStateDot(state, size: 9)),
                    ),
                    UIs.width13,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            virtGuestLabel(host.guests, u),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: UIs.text13,
                          ),
                          if (sub.isNotEmpty)
                            Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UIs.text11Grey.copyWith(fontFamily: 'monospace'),
                            ),
                        ],
                      ),
                    ),
                    if (guest != null)
                      Icon(Icons.chevron_right, size: 17, color: scheme.outline),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  VirtPaneGroup _opsGroup(VirtNetwork net, VirtCapabilities caps, bool busy) {
    final inUse = net.users.isNotEmpty;
    return VirtPaneGroup(
      key: 'ops',
      title: l10n.virtOps,
      right: '',
      warn: false,
      dot: Theme.of(context).colorScheme.error,
      indexNote: inUse ? l10n.virtInUse : l10n.virtCanDelete,
      rows: [
        if (inUse) paneText(l10n.virtNetInUse(net.users.length)),
        paneActions([
          if (caps.networkStart)
            net.active
                ? VirtPaneAction(
                    libL10n.stop,
                    key: 'net:stop',
                    icon: Icons.stop_circle_outlined,
                    danger: true,
                    onTap: busy ? null : () => unawaited(_setActive(net, false)),
                  )
                : VirtPaneAction(
                    libL10n.start,
                    key: 'net:start',
                    icon: Icons.play_circle_outline,
                    onTap: busy ? null : () => unawaited(_setActive(net, true)),
                  ),
          VirtPaneAction(
            l10n.virtNetDelete,
            key: 'net:delete',
            icon: Icons.delete_outline,
            danger: true,
            onTap: busy || inUse || !net.managementEditable
                ? null
                : () => unawaited(_delete(net, caps)),
          ),
        ]),
      ],
    );
  }

  /// The design's `file` group: the definition as the host keeps it,
  /// folded — what the rows above are read from.
  VirtPaneGroup _fileGroup(VirtNetwork net, String text) {
    final libvirt = net.node == null;
    return VirtPaneGroup(
      key: 'file',
      title: l10n.virtNetConfigFile,
      right: '',
      warn: false,
      indexNote: libvirt ? 'net-dumpxml' : 'interfaces',
      rows: [
        paneDisc(
          'config',
          Icons.code,
          libvirt ? 'virsh net-dumpxml ${net.name}' : '/etc/network/interfaces',
          '',
        ),
        paneReveal('config', [
          paneBox(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                text.trimRight(),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ),
        ]),
      ],
    );
  }

  @override
  Future<bool> manageNet(VirtResourceChange change) =>
      virtManage(ref, netServerId, change);

  /// Stops and starts the network so its definition is what runs — what a
  /// change written without a restart waits for. Asked first, with the
  /// guests on it named: they lose their link meanwhile.
  Future<void> _restart(VirtNetwork net) async {
    if (!await showVirtNetRestartSheet(context, net) || !mounted) return;
    await manageNet(VirtNetworkRestart(net));
  }

  /// Stopping one with guests on it cuts them off: asked first.
  Future<void> _setActive(VirtNetwork net, bool active) async {
    if (!active && net.users.isNotEmpty) {
      if (!await showVirtNetStopSheet(context, net) || !mounted) return;
    }
    await manageNet(VirtNetworkSetActive(net, active: active));
  }

  Future<void> _delete(VirtNetwork net, VirtCapabilities caps) async {
    if (!await showVirtNetDeleteSheet(context, net, caps) || !mounted) return;
    if (await manageNet(VirtNetworkDelete(net))) widget.onDeleted?.call();
  }

  Future<void> _pick(
    List<VirtNetwork> all,
    ValueChanged<String> onSwitch,
  ) async {
    final picked = await showVirtNetPickSheet(context, all, widget.netId);
    if (picked == null || picked == widget.netId || !mounted) return;
    onSwitch(picked);
  }
}
