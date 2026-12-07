import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';

/// Disk and Network Interface groups for [VirtHardwareView].
mixin VirtHardwareStorageNicMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W>, VirtEditPane<W>, VirtHardwareBaseMixin<W> {
  /// Grown sizes not saved yet, by disk.
  final _grow = <String, int>{};
  int _addGib = 32;
  final _mount = TextEditingController(text: '/mnt/data');
  List<VirtNetwork>? _nets;
  VirtNetwork? _addNet;

  void initStorageNic() {
    // Where a NIC can go: read once, for the NIC rows' network choice.
    final host = ref.read(virtHostProvider(editServerId)).kind;
    if (host != null) unawaited(_loadNets(host).catchError((Object _) {}));
  }

  void disposeStorageNic() {
    _mount.dispose();
  }

  // --- Disks ---

  VirtPaneGroup diskGroup(VirtHardware hw, bool busy) {
    final disks = [
      for (final d in hw.disks)
        if (d.kind != VirtHwDiskKind.cdrom) d,
    ];
    final total = disks.fold(0, (s, d) => s + (d.size ?? 0));
    return VirtPaneGroup(
      key: 'disks',
      title: editIsLxc ? l10n.virtHwDisksLxc : libL10n.disk,
      right: l10n.virtHwTotal(total.bytes2Str),
      warn: hwWaits(hw, disks.map((d) => d.key)),
      indexNote: disks.isEmpty ? '—' : disks.map((d) => d.key).join(', '),
      rows: [
        for (final d in disks) ..._diskRows(hw, d, busy),
        // Pending for a disk the next start no longer has: removed.
        ...buildPendingRows(
          hw,
          busy,
          (p) =>
              placeOfPending(hw, p.key) == VirtPendingPlace.disk && hw.disk(p.key) == null,
        ),
        if (hwAdding == VirtHwAdd.disk)
          ..._addDiskRows(hw, busy)
        else
          paneEmpty(
            editIsLxc ? l10n.virtHwMountFromPool : l10n.virtHwDiskHotplug,
            editIsLxc ? l10n.virtHwAddMount : l10n.virtHwAddDisk,
            key: 'hw:disk:add',
            onTap: busy ? null : () => _openAdd(VirtHwAdd.disk),
          ),
      ],
    );
  }

  List<Widget> _diskRows(VirtHardware hw, VirtHwDisk d, bool busy) {
    final size = d.size;
    final grown = _grow[d.key];
    final summary = [
      ?size?.bytes2Str,
      if (editIsLxc) ?d.mountPoint else ...[?d.format, ?d.bus],
    ].join(' · ');
    return [
      paneDisc(d.key, Icons.storage, d.key, summary),
      ...buildPendingRows(hw, busy, (p) => p.key == d.key, indent: true),
      paneReveal(d.key, [
        paneField(
          Icons.folder_outlined,
          l10n.virtHwSource,
          d.source ?? '—',
          mono: true,
          indent: true,
        ),
        if (size != null && !virtHwDiskGrowable(d))
          paneField(Icons.straighten, libL10n.capacity, size.bytes2Str, indent: true)
        else if (size != null)
          paneStep(
            Icons.straighten,
            libL10n.capacity,
            (grown ?? size).bytes2Str,
            key: 'grow:${d.key}',
            indent: true,
            onDec: grown == null || grown - (8 << 30) <= size
                ? (grown == null
                      ? null
                      : () => setState(() => _grow.remove(d.key)))
                : () => setState(() => _grow[d.key] = grown - (8 << 30)),
            onInc: () =>
                setState(() => _grow[d.key] = (grown ?? size) + (8 << 30)),
          ),
        if (!editIsLxc && d.kind == VirtHwDiskKind.disk) ...[
          if (hw.support.buses.isNotEmpty)
            paneSeg(
              Icons.cable,
              l10n.virtHwBus,
              hw.support.buses,
              d.bus,
              key: 'disk:${d.key}:bus',
              indent: true,
              // A disk moves to another bus only while nothing has it open.
              onSelected: busy || hw.running
                  ? null
                  : (bus) => applyHwChange(hw, VirtHwUpdateDisk(key: d.key, bus: bus)),
            ),
          if (hw.running && hw.support.buses.isNotEmpty)
            paneText(l10n.virtHwBusStopped, indent: true),
          if (hw.support.caches.isNotEmpty)
            paneSeg(
              Icons.cached,
              l10n.virtHwCache,
              [
                for (final c in hw.support.caches)
                  c == 'default' ? l10n.virtHwCpuTypeDefault : c,
              ],
              d.cache ?? l10n.virtHwCpuTypeDefault,
              key: 'disk:${d.key}:cache',
              indent: true,
              onSelected: busy
                  ? null
                  : (c) => applyHwChange(
                      hw,
                      VirtHwUpdateDisk(
                        key: d.key,
                        cache: c == l10n.virtHwCpuTypeDefault ? 'default' : c,
                      ),
                    ),
            ),
        ],
        if (virtHwDiskGrowable(d))
          paneText(
            hw.running ? l10n.virtHwGrowNoteRunning : l10n.virtHwGrowNote,
            indent: true,
          ),
        paneActions(indent: true, [
          if (grown != null) ...[
            VirtPaneAction(
              libL10n.cancel,
              icon: Icons.close,
              onTap: () => setState(() => _grow.remove(d.key)),
            ),
            VirtPaneAction(
              l10n.virtHwGrow,
              key: 'hw:disk:${d.key}:grow',
              primary: true,
              onTap: busy
                  ? null
                  : () => saveHwChange(
                      hw,
                      VirtHwGrowDisk(key: d.key, bytes: grown),
                      () => _grow.remove(d.key),
                    ),
            ),
          ],
          // A container's root is its own.
          if (d.kind != VirtHwDiskKind.rootfs)
            VirtPaneAction(
              l10n.virtHwDetach,
              key: 'hw:disk:${d.key}:detach',
              icon: Icons.link_off,
              danger: true,
              onTap: busy ? null : () => hwRemoveDisk(hw, d),
            ),
        ]),
      ]),
    ];
  }

  List<Widget> _addDiskRows(VirtHardware hw, bool busy) {
    final pools = hwAddPools;
    final pool = hwAddPool;
    final add = pool == null
        ? null
        : VirtHwAddDisk(
            storage: pool,
            gib: _addGib,
            mountPoint: editIsLxc ? _mount.text.trim() : null,
          );
    final issue = add == null ? null : hwIssueText(hw, virtHwIssue(hw, add));
    return [
      paneDisc(
        '__add',
        Icons.add_circle_outline,
        editIsLxc ? l10n.virtHwNewMount : l10n.virtHwNewDisk,
        l10n.virtHwPickPool,
        onTap: () => setState(() => hwAdding = null),
      ),
      if (pools == null)
        const Padding(
          padding: EdgeInsets.all(7),
          child: Center(child: SizedLoading.small),
        )
      else if (pools.isEmpty)
        paneText(l10n.virtHwNoStorage, indent: true)
      else ...[
        paneChoice([
          for (final p in pools)
            VirtPaneChoice(
              key: 'hw:disk:pool:${p.id}',
              icon: Icons.dns_outlined,
              label: p.name,
              sub: [
                p.type,
                if (p.available case final a?) l10n.virtHwFree(a.bytes2Str),
              ].join(' · '),
              selected: p.id == pool?.id,
              onTap: () => setState(() => hwAddPool = p),
            ),
        ], indent: true),
        paneStep(
          Icons.straighten,
          libL10n.capacity,
          '$_addGib GiB',
          key: 'add:size',
          indent: true,
          onDec: _addGib <= 8 ? null : () => setState(() => _addGib -= 8),
          onInc: () => setState(() => _addGib += 8),
        ),
        if (editIsLxc)
          paneInputRow([Input(
            key: const ValueKey('hw:disk:mount'),
            controller: _mount,
            label: l10n.virtHwMountPoint,
            icon: Icons.folder_open,
            noWrap: true,
            suggestion: false,
            onChanged: (_) => setState(() {}),
          )], indent: true),
        if (hw.running) paneText(l10n.virtHwHotplugNow, indent: true),
        if (issue != null) paneText(issue, indent: true, error: true),
      ],
      paneActions(indent: true, [
        VirtPaneAction(
          libL10n.cancel,
          icon: Icons.close,
          onTap: () => setState(() => hwAdding = null),
        ),
        VirtPaneAction(
          libL10n.add,
          key: 'hw:disk:add:ok',
          primary: true,
          onTap: busy || add == null || issue != null
              ? null
              : () => saveHwChange(hw, add, () => hwAdding = null),
        ),
      ]),
    ];
  }

  // --- Network ---

  VirtPaneGroup nicGroup(VirtHardware hw, bool busy) {
    return VirtPaneGroup(
      key: 'nics',
      title: l10n.virtHwNics,
      right: '${hw.nics.length}',
      warn: hwWaits(hw, hw.nics.map((n) => n.key)),
      indexNote: hw.nics.isEmpty
          ? '—'
          : hw.nics.map((n) => n.source ?? n.key).join(', '),
      rows: [
        for (final (i, n) in hw.nics.indexed) ..._nicRows(hw, n, i, busy),
        ...buildPendingRows(
          hw,
          busy,
          (p) =>
              placeOfPending(hw, p.key) == VirtPendingPlace.nic && hw.nic(p.key) == null,
        ),
        if (hwAdding == VirtHwAdd.nic)
          ..._addNicRows(hw, busy)
        else
          paneEmpty(
            l10n.virtHwNicHotplug,
            l10n.virtHwAddNic,
            key: 'hw:nic:add',
            onTap: busy ? null : () => _openAdd(VirtHwAdd.nic),
          ),
      ],
    );
  }

  /// What a NIC is called: PVE's option, a container's interface, or
  /// libvirt's order among them.
  String _nicName(VirtHwNic n, int i) =>
      n.name ?? (n.key.startsWith('net') ? n.key : 'nic$i');

  List<Widget> _nicRows(VirtHardware hw, VirtHwNic n, int i, bool busy) {
    final editable =
        n.type == null || n.type == 'network' || n.type == 'bridge';
    final nets = _nets;
    return [
      paneDisc(
        n.key,
        Icons.lan_outlined,
        _nicName(n, i),
        [?n.model, ?n.source, if (!n.linkUp) l10n.virtHwLinkDown].join(' · '),
      ),
      ...buildPendingRows(hw, busy, (p) => p.key == n.key, indent: true),
      paneReveal(n.key, [
        if (editable && nets != null && nets.isNotEmpty)
          paneSeg(
            Icons.hub_outlined,
            libL10n.network,
            [for (final x in nets) x.name],
            n.source,
            key: 'nic:${n.key}:net',
            indent: true,
            onSelected: busy
                ? null
                : (name) => applyHwChange(
                    hw,
                    VirtHwUpdateNic(
                      key: n.key,
                      network: nets.firstWhere((x) => x.name == name),
                      linkUp: n.linkUp,
                    ),
                  ),
          )
        else
          paneField(
            Icons.hub_outlined,
            libL10n.network,
            n.source ?? '—',
            indent: true,
          ),
        if (!editIsLxc && hw.support.nicModels.isNotEmpty && editable)
          paneSeg(
            Icons.memory_outlined,
            l10n.virtHwModel,
            [
              ...hw.support.nicModels,
              // One this app does not offer stays shown as what it is.
              if (n.model case final m? when !hw.support.nicModels.contains(m)) m,
            ],
            n.model,
            key: 'nic:${n.key}:model',
            indent: true,
            onSelected: busy
                ? null
                : (m) => applyHwChange(hw, VirtHwSetNicHardware(key: n.key, model: m)),
          ),
        if (n.mac case final mac?)
          paneField(
            Icons.fingerprint,
            l10n.virtHwMac,
            mac,
            key: ValueKey('nic:${n.key}:mac'),
            mono: true,
            indent: true,
            onTap: busy || !hw.support.mac || !editable
                ? null
                : () => _editMac(hw, n),
          ),
        if (editable)
          paneToggle(
            Icons.link,
            l10n.virtHwLinkUp,
            n.linkUp,
            key: 'nic:${n.key}:link',
            note: l10n.virtHwLinkNote,
            indent: true,
            onChanged: busy
                ? null
                : (up) => applyHwChange(hw, VirtHwUpdateNic(key: n.key, linkUp: up)),
          ),
        if (n.firewall case final fw?)
          paneToggle(
            Icons.local_fire_department_outlined,
            l10n.virtHwFirewall,
            fw,
            key: 'nic:${n.key}:firewall',
            indent: true,
            onChanged: busy
                ? null
                : (on) => applyHwChange(
                    hw,
                    VirtHwUpdateNic(key: n.key, linkUp: n.linkUp, firewall: on),
                  ),
          ),
        paneActions(indent: true, [
          VirtPaneAction(
            l10n.virtHwRemove,
            key: 'hw:nic:${n.key}:remove',
            icon: Icons.delete_outline,
            danger: true,
            onTap: busy ? null : () => _removeNic(hw, n, _nicName(n, i)),
          ),
        ]),
      ]),
    ];
  }

  List<Widget> _addNicRows(VirtHardware hw, bool busy) {
    final nets = _nets;
    final net = _addNet;
    return [
      paneDisc(
        '__add',
        Icons.add_circle_outline,
        l10n.virtHwNewNic,
        l10n.virtHwPickNet,
        onTap: () => setState(() => hwAdding = null),
      ),
      if (nets == null)
        const Padding(
          padding: EdgeInsets.all(7),
          child: Center(child: SizedLoading.small),
        )
      else if (nets.isEmpty)
        paneText(l10n.virtHwNoNetworks, indent: true)
      else
        paneSeg(
          Icons.lan_outlined,
          libL10n.network,
          [for (final x in nets) x.name],
          net?.name,
          key: 'add:net',
          indent: true,
          onSelected: (name) =>
              setState(() => _addNet = nets.firstWhere((x) => x.name == name)),
        ),
      if (hw.running) paneText(l10n.virtHwHotplugNow, indent: true),
      paneActions(indent: true, [
        VirtPaneAction(
          libL10n.cancel,
          icon: Icons.close,
          onTap: () => setState(() => hwAdding = null),
        ),
        VirtPaneAction(
          libL10n.add,
          key: 'hw:nic:add:ok',
          primary: true,
          onTap: busy || net == null
              ? null
              : () =>
                    saveHwChange(hw, VirtHwAddNic(network: net), () => hwAdding = null),
        ),
      ]),
    ];
  }

  /// Opens the add block for a disk or a NIC, with what it offers read now.
  Future<void> _openAdd(VirtHwAdd kind) async {
    setState(() {
      hwAdding = kind;
      hwAddPools = null;
      hwAddPool = null;
      _addGib = 32;
      _addNet = _nets?.firstOrNull;
    });
    final host = ref.read(virtHostProvider(editServerId)).kind;
    if (host == null) return;
    try {
      if (kind == VirtHwAdd.disk) {
        final pools = virtDiskStorages(
          await ref.read(virtStoragePoolsProvider(editServerId).future),
          host: host,
          kind: editGuest.kind,
          node: editGuest.node,
        );
        if (!mounted) return;
        setState(() {
          hwAddPools = pools;
          hwAddPool = pools.firstOrNull;
        });
      } else if (_nets == null) {
        await _loadNets(host);
        if (!mounted) return;
        setState(() => _addNet = _nets?.firstOrNull);
      }
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization hardware');
    }
  }

  Future<void> _loadNets(VirtHostKind host) async {
    final nets = virtCreateNetworks(
      await ref.read(virtNetworksProvider(editServerId).future),
      host: host,
      node: editGuest.node,
    );
    if (!mounted) return;
    setState(() => _nets = nets);
  }

  Future<void> _editMac(VirtHardware hw, VirtHwNic n) async {
    final mac = await showVirtEditMacSheet(context, n, isPve: editIsPve);
    if (mac == null || !mounted) return;
    if (mac.toLowerCase() == n.mac?.toLowerCase()) return;
    final change = VirtHwSetNicHardware(key: n.key, mac: mac);
    if (hwIssueText(hw, virtHwIssue(hw, change, host: editHostKind)) case final t?) {
      Toast.error(t);
      return;
    }
    await applyHwChange(hw, change);
  }

  Future<void> _removeNic(VirtHardware hw, VirtHwNic n, String name) async {
    if (!await showVirtRemoveNicSheet(context, name, editGuest.name) || !mounted) {
      return;
    }
    await applyHwChange(hw, VirtHwRemoveNic(key: n.key));
  }
}
