import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';
import 'package:server_box/view/page/virt/hardware_boot.dart';
import 'package:server_box/view/page/virt/hardware_cpu_mem.dart';
import 'package:server_box/view/page/virt/hardware_devices.dart';
import 'package:server_box/view/page/virt/hardware_storage_nic.dart';

/// A guest's hardware, and changing it — the design's sectioned edit pane:
/// groups under a title and a rule, each saying on the right what it amounts
/// to, or that a change waits for the next start. Wide, an index of the
/// groups runs down the left.
///
/// Every value shown is what the next start gets. What the running guest has
/// instead is shown by the field or device it changes, with a way to drop it
/// where the host keeps such a list (PVE); the guest view says so above its
/// tabs, with a restart and — on PVE — dropping them all.
///
/// Steppers and the boot order are drafts, saved or dropped with the buttons
/// under them: one click is one step, not one change to the host. A device's
/// own switches — its network, its link, a CD-ROM's media — are one change
/// each, made as they are pressed.
class VirtHardwareView extends ConsumerStatefulWidget {
  const VirtHardwareView({
    super.key,
    required this.serverId,
    required this.guest,
    required this.caps,
  });

  final String serverId;
  final VirtGuest guest;
  final VirtCapabilities caps;

  @override
  ConsumerState<VirtHardwareView> createState() => _VirtHardwareViewState();
}

class _VirtHardwareViewState extends ConsumerState<VirtHardwareView>
    with
        VirtPaneRows<VirtHardwareView>,
        VirtEditPane<VirtHardwareView>,
        VirtHardwareBaseMixin<VirtHardwareView>,
        VirtHardwareCpuMemMixin<VirtHardwareView>,
        VirtHardwareStorageNicMixin<VirtHardwareView>,
        VirtHardwareDevicesMixin<VirtHardwareView>,
        VirtHardwareBootMixin<VirtHardwareView> {
  @override
  String get editServerId => widget.serverId;
  @override
  VirtGuest get editGuest => widget.guest;
  @override
  VirtCapabilities get editCaps => widget.caps;

  @override
  void initState() {
    super.initState();
    initStorageNic();
  }

  @override
  void dispose() {
    disposeStorageNic();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => buildEditPane(_groups);

  /// The design's order. Groups task B adds (devices and passthrough,
  /// display, firmware) go where the design has them: between the CD-ROM
  /// and the boot order.
  List<VirtPaneGroup> _groups(VirtHardware hw, bool busy) => [
    cpuGroup(hw, busy),
    memGroup(hw, busy),
    diskGroup(hw, busy),
    nicGroup(hw, busy),
    if (!editIsLxc) devicesGroup(hw, busy),
    if (hw.display case final d?) _displayGroup(hw, d, busy),
    // A container boots its root; it has no order to set.
    if (hw.boot != null || hw.firmware != null) bootGroup(hw, busy),
    _configGroup(hw, busy),
  ];

  // --- Display ---

  static const _listenLocal = '127.0.0.1';
  static const _listenAll = '0.0.0.0';

  VirtPaneGroup _displayGroup(VirtHardware hw, VirtHwDisplay d, bool busy) {
    final support = hw.support;
    final waits = hwWaits(hw, const ['display', 'vga']);
    final listen = d.listen ?? _listenLocal;
    return VirtPaneGroup(
      key: 'display',
      title: l10n.virtHwDisplay,
      right: waits ? l10n.virtHwLater : '',
      warn: waits,
      indexNote: [?d.protocol?.toUpperCase(), ?d.gpu].join(' · ').ifEmpty('—'),
      rows: [
        if (support.protocols.length > 1)
          paneSeg(
            Icons.cast,
            l10n.virtHwProtocol,
            [for (final p in support.protocols) p.toUpperCase()],
            d.protocol?.toUpperCase(),
            key: 'display:protocol',
            onSelected: busy
                ? null
                : (p) => applyHwChange(hw, VirtHwSetDisplay(protocol: p.toLowerCase())),
          )
        else if (d.protocol case final p?)
          paneField(Icons.cast, l10n.virtHwProtocol, p.toUpperCase()),
        if (support.listen)
          paneSeg(
            Icons.wifi_tethering,
            l10n.virtHwListen,
            [
              _listenLocal,
              _listenAll,
              if (listen != _listenLocal && listen != _listenAll) listen,
            ],
            listen,
            key: 'display:listen',
            onSelected: busy
                ? null
                : (l) => applyHwChange(hw, VirtHwSetDisplay(listen: l)),
          ),
        if (support.gpus.isNotEmpty)
          paneSeg(
            Icons.monitor,
            l10n.virtHwGpu,
            [
              ...support.gpus,
              if (d.gpu case final g? when !support.gpus.contains(g)) g,
            ],
            d.gpu,
            key: 'display:gpu',
            onSelected: busy ? null : (g) => applyHwChange(hw, VirtHwSetDisplay(gpu: g)),
          ),
        if (d.port case final port?)
          paneField(Icons.pin_outlined, libL10n.port, '$port', mono: true),
        if (support.listen && listen == _listenAll)
          paneCallout(
            l10n.virtHwListenAllTitle,
            l10n.virtHwListenAllBody,
            key: const ValueKey('hw:display:exposed'),
          ),
        ...buildPendingRows(hw, busy, (p) => p.key == 'display' || p.key == 'vga'),
      ],
    );
  }

  // --- Configuration file ---

  VirtPaneGroup _configGroup(VirtHardware hw, bool busy) {
    final g = widget.guest;
    final (name, path) = switch ((editIsPve, editIsLxc)) {
      (true, true) => ('pct config ${g.vmid}', '/etc/pve/lxc/${g.vmid}.conf'),
      (true, false) => (
        'qm config ${g.vmid}',
        '/etc/pve/qemu-server/${g.vmid}.conf',
      ),
      _ => ('virsh dumpxml ${g.name}', '/etc/libvirt/qemu/${g.name}.xml'),
    };
    final open = paneOpen.contains('config');
    return VirtPaneGroup(
      key: 'config',
      title: l10n.virtHwConfigFile,
      right: '',
      warn: false,
      indexNote: editIsPve ? (editIsLxc ? 'pct config' : 'qm config') : 'dumpxml',
      rows: [
        // Options this view does not edit, still waiting for the restart
        // the notice offers: listed rather than left unexplained.
        ...buildPendingRows(
          hw,
          busy,
          (p) => placeOfPending(hw, p.key) == VirtPendingPlace.other,
        ),
        paneDisc('config', Icons.code, name, open ? '' : path),
        paneReveal('config', [
          Container(
            key: const ValueKey('hw:config:text'),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(13),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                hw.configText ?? '',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ]),
      ],
    );
  }
}
