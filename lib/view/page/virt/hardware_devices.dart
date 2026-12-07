import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';

/// What the devices group's add block adds: a CD-ROM drive, or a device.
enum _NewDevice {
  cdrom,
  usb,
  pci,
  tpm;

  VirtHwDeviceKind? get hw => switch (this) {
    cdrom => null,
    usb => VirtHwDeviceKind.usb,
    pci => VirtHwDeviceKind.pci,
    tpm => VirtHwDeviceKind.tpm,
  };
}

const _unset = Object();

final class _DevicesState {
  const _DevicesState({
    this.devKind,
    this.devPick,
    this.cdMedia,
    this.usbByAddress = false,
    this.hostDevs,
  });

  final _NewDevice? devKind;
  final VirtHostDevice? devPick;
  final VirtPoolVolume? cdMedia;
  final bool usbByAddress;
  final Future<VirtHostDevices>? hostDevs;

  _DevicesState copyWith({
    Object? devKind = _unset,
    Object? devPick = _unset,
    Object? cdMedia = _unset,
    bool? usbByAddress,
    Object? hostDevs = _unset,
  }) => _DevicesState(
    devKind: identical(devKind, _unset) ? this.devKind : devKind as _NewDevice?,
    devPick: identical(devPick, _unset)
        ? this.devPick
        : devPick as VirtHostDevice?,
    cdMedia: identical(cdMedia, _unset)
        ? this.cdMedia
        : cdMedia as VirtPoolVolume?,
    usbByAddress: usbByAddress ?? this.usbByAddress,
    hostDevs: identical(hostDevs, _unset)
        ? this.hostDevs
        : hostDevs as Future<VirtHostDevices>?,
  );
}

final _devicesProvider = NotifierProvider.autoDispose
    .family<_DevicesNotifier, _DevicesState, Object>(_DevicesNotifier.new);

final class _DevicesNotifier extends Notifier<_DevicesState> {
  _DevicesNotifier(this.key);

  final Object key;

  @override
  _DevicesState build() => const _DevicesState();

  void openAdd(_NewDevice kind) => state = state.copyWith(
    devKind: kind,
    devPick: null,
    cdMedia: null,
  );

  void selectKind(_NewDevice kind) =>
      state = state.copyWith(devKind: kind, devPick: null);

  void setCdMedia(VirtPoolVolume? media) =>
      state = state.copyWith(cdMedia: media);

  void setUsbByAddress(bool byAddress) =>
      state = state.copyWith(usbByAddress: byAddress, devPick: null);

  void setDevPick(VirtHostDevice? pick) => state = state.copyWith(devPick: pick);

  void setHostDevs(Future<VirtHostDevices> future) =>
      state = state.copyWith(hostDevs: future);

  void clearSelection() => state = state.copyWith(devPick: null, cdMedia: null);
}

/// CD-ROMs, cloud-init, USB/PCI passthrough, and TPM group for
/// [VirtHardwareView].
mixin VirtHardwareDevicesMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W>, VirtEditPane<W>, VirtHardwareBaseMixin<W> {
  final _devicesKey = Object();

  _DevicesNotifier get _devicesNotifier =>
      ref.read(_devicesProvider(_devicesKey).notifier);

  /// CD-ROMs, host USB and PCI devices, and the TPM: the design's
  /// "CD-ROM and passthrough".
  VirtPaneGroup devicesGroup(VirtHardware hw, bool busy) {
    watchHwBase();
    ref.watch(_devicesProvider(_devicesKey));
    final drives = [
      for (final d in hw.disks)
        if (d.kind == VirtHwDiskKind.cdrom) d,
    ];
    // A drive for install media is offered where there is none, as the
    // design has it; a cloud-init drive is not one.
    final kinds = [
      if (!drives.any((d) => !d.cloudInit)) _NewDevice.cdrom,
      if (hw.support.usb) _NewDevice.usb,
      if (hw.support.pci) _NewDevice.pci,
      if (hw.support.tpm && !hw.hasTpm) _NewDevice.tpm,
    ];
    return VirtPaneGroup(
      key: 'devices',
      title: l10n.virtHwDevices,
      right: '${drives.length + hw.devices.length}',
      warn: hwWaits(hw, [
        ...drives.map((d) => d.key),
        ...hw.devices.map((d) => d.key),
      ]),
      indexNote: [
        for (final d in drives) d.cloudInit ? 'cloud-init' : l10n.virtHwCdrom,
        for (final d in hw.devices) hwDeviceName(d.kind),
      ].join(', ').ifEmpty('—'),
      rows: [
        for (final d in drives)
          if (d.cloudInit) ..._cloudInitRows(hw, d, busy) else ...[
            paneDisc(
              d.key,
              Icons.album_outlined,
              '${d.key} · ${l10n.virtHwCdrom}',
              d.source == null ? l10n.virtHwNoMedia : hwBaseName(d.source!),
              onTap: () {
                paneOpen.contains(d.key)
                    ? paneOpen.remove(d.key)
                    : paneOpen.add(d.key);
                hwBumpPane();
                hwIsos ??= hwLoadIsos();
              },
            ),
            ...buildPendingRows(hw, busy, (p) => p.key == d.key, indent: true),
            paneReveal(d.key, [
              hwIsoPicker(
                (isos) {
                  bool inDrive(VirtVolume v) =>
                      d.source != null &&
                      (v.id == d.source || v.path == d.source);
                  return paneChoice([
                    VirtPaneChoice(
                      key: 'hw:media:none',
                      icon: Icons.block,
                      label: l10n.virtHwEmpty,
                      selected: d.source == null,
                      onTap: busy || d.source == null
                          ? null
                          : () => applyHwChange(hw, VirtHwSetMedia(key: d.key)),
                    ),
                    for (final m in isos)
                      VirtPaneChoice(
                        key: 'hw:media:${m.volume.id}',
                        icon: Icons.album_outlined,
                        label: m.volume.name,
                        sub: m.volume.capacity?.bytes2Str,
                        selected: inDrive(m.volume),
                        onTap: busy || inDrive(m.volume)
                            ? null
                            : () => applyHwChange(
                                hw,
                                VirtHwSetMedia(key: d.key, media: m),
                              ),
                      ),
                  ], indent: true);
                },
              ),
              paneActions(indent: true, [
                if (d.source != null)
                  VirtPaneAction(
                    l10n.virtHwEject,
                    key: 'hw:media:${d.key}:eject',
                    icon: Icons.eject,
                    onTap: busy
                        ? null
                        : () => applyHwChange(hw, VirtHwSetMedia(key: d.key)),
                  ),
                VirtPaneAction(
                  l10n.virtHwRemoveCdrom,
                  key: 'hw:media:${d.key}:remove',
                  icon: Icons.delete_outline,
                  danger: true,
                  onTap: busy ? null : () => hwRemoveDisk(hw, d),
                ),
              ]),
            ]),
          ],
        for (final d in hw.devices) ..._deviceRows(hw, d, busy),
        if (hwAdding == VirtHwAdd.dev)
          ..._addDeviceRows(hw, kinds, busy)
        else if (kinds.isNotEmpty)
          paneEmpty(
            l10n.virtHwDevicesEmpty,
            l10n.virtHwAddDevice,
            key: 'hw:add:dev',
            onTap: busy ? null : () => _openAddDevice(kinds.first),
          ),
      ],
    );
  }

  /// A cloud-init drive: what it is, and taking it off. Its contents are
  /// not media to swap.
  List<Widget> _cloudInitRows(VirtHardware hw, VirtHwDisk d, bool busy) => [
    paneDisc(
      d.key,
      Icons.cloud_outlined,
      '${d.key} · cloud-init',
      d.source == null ? l10n.virtHwNoMedia : hwBaseName(d.source!),
    ),
    ...buildPendingRows(hw, busy, (p) => p.key == d.key, indent: true),
    paneReveal(d.key, [
      paneText(l10n.virtHwCloudInitNote, indent: true),
      paneActions(indent: true, [
        VirtPaneAction(
          l10n.virtHwRemove,
          key: 'hw:media:${d.key}:remove',
          icon: Icons.delete_outline,
          danger: true,
          onTap: busy ? null : () => hwRemoveDisk(hw, d),
        ),
      ]),
    ]),
  ];

  /// Where a USB device is, as the label of the address form: its bus and
  /// its address on it.
  String _addressLabel(VirtHostDevice d) => editHostKind == VirtHostKind.pve
      ? l10n.virtUsbPortNote(d.usbBus ?? 0, d.usbPort ?? '')
      : l10n.virtUsbAddressNote(d.usbBus ?? 0, d.usbDevice ?? 0);

  /// Which host device [d] is, among its kind: a USB device's id is its
  /// vendor and product, which two devices alike share, so where it sits
  /// tells them apart; a mapping is named apart from a raw device.
  static String _hostDevKey(VirtHostDevice d) => [
    if (d.mapping) 'mapping',
    d.id,
    ?d.usbBus,
    ?d.usbPort,
    ?d.usbDevice,
  ].join(':');

  String _newDeviceName(_NewDevice kind) => switch (kind) {
    _NewDevice.cdrom => l10n.virtHwCdrom,
    _NewDevice.usb => hwDeviceName(VirtHwDeviceKind.usb),
    _NewDevice.pci => hwDeviceName(VirtHwDeviceKind.pci),
    _NewDevice.tpm => hwDeviceName(VirtHwDeviceKind.tpm),
  };

  List<Widget> _deviceRows(VirtHardware hw, VirtHwDevice d, bool busy) => [
    paneDisc(d.key, hwDeviceIcon(d.kind), hwDeviceName(d.kind), d.detail ?? d.key),
    ...buildPendingRows(hw, busy, (p) => p.key == d.key, indent: true),
    paneReveal(d.key, [
      paneField(
        Icons.tag,
        d.kind == VirtHwDeviceKind.pci ? libL10n.addr : libL10n.device,
        [d.detail ?? d.key, if (d.mapping) '(mapping)'].join(' '),
        mono: true,
        indent: true,
      ),
      switch (d.kind) {
        VirtHwDeviceKind.usb => paneText(l10n.virtHwUsbHotplug, indent: true),
        VirtHwDeviceKind.pci => paneCallout(
          l10n.virtHwPciTitle,
          l10n.virtHwPciBody,
          warn: false,
          indent: true,
        ),
        VirtHwDeviceKind.tpm => paneText(l10n.virtHwTpmNote, indent: true),
      },
      paneActions(indent: true, [
        VirtPaneAction(
          l10n.virtHwRemove,
          key: 'hw:dev:${d.key}:remove',
          icon: Icons.delete_outline,
          danger: true,
          onTap: busy ? null : () => _removeDevice(hw, d),
        ),
      ]),
    ]),
  ];

  /// The add block: the kind, then the device (USB, PCI) or the storage for
  /// the TPM's state (PVE).
  List<Widget> _addDeviceRows(
    VirtHardware hw,
    List<_NewDevice> kinds,
    bool busy,
  ) {
    final devState = ref.watch(_devicesProvider(_devicesKey));
    final kind = kinds.contains(devState.devKind)
        ? devState.devKind
        : kinds.firstOrNull;
    // The kind shown may not be the one picked (a TPM added since): what it
    // offers is read as it is shown.
    if (kind != null && _needsLoad(kind, devState)) {
      Future.microtask(() {
        if (!mounted) return;
        _loadFor(kind);
      });
    }
    final pick = devState.devPick;
    final cdMedia = devState.cdMedia;
    final usbByAddress = devState.usbByAddress;
    final VirtHwChange? change = switch (kind) {
      null => null,
      _NewDevice.cdrom => VirtHwAddCdrom(media: cdMedia),
      _NewDevice.usb ||
      _NewDevice.pci ||
      _NewDevice.tpm => VirtHwAddDevice(
        kind: kind.hw!,
        host: pick,
        storage: hwAddPool,
        usbNaming: usbByAddress
            ? VirtUsbNaming.address
            : VirtUsbNaming.vendorProduct,
      ),
    };
    final issue = change == null ? null : virtHwIssue(hw, change, host: editHostKind);
    return [
      paneDisc('__add_dev', Icons.add_circle_outline, l10n.virtHwNewDevice,
          kinds.map(_newDeviceName).join(' · ')),
      if (kinds.length > 1)
        paneSeg(
          Icons.category_outlined,
          libL10n.type,
          [for (final k in kinds) _newDeviceName(k)],
          kind == null ? null : _newDeviceName(kind),
          key: 'dev:add:kind',
          indent: true,
          onSelected: (name) {
            final next = kinds.firstWhere((k) => _newDeviceName(k) == name);
            _devicesNotifier.selectKind(next);
            _loadFor(next);
          },
        ),
      if (kind == _NewDevice.cdrom) ...[
        hwIsoPicker(
          (isos) {
            return paneChoice([
              VirtPaneChoice(
                key: 'hw:cdrom:new:none',
                icon: Icons.block,
                label: l10n.virtHwEmpty,
                selected: cdMedia == null,
                onTap: () => _devicesNotifier.setCdMedia(null),
              ),
              for (final m in isos)
                VirtPaneChoice(
                  key: 'hw:cdrom:new:${m.volume.id}',
                  icon: Icons.album_outlined,
                  label: m.volume.name,
                  sub: m.volume.capacity?.bytes2Str,
                  selected: cdMedia?.volume.id == m.volume.id,
                  onTap: () => _devicesNotifier.setCdMedia(m),
                ),
            ], indent: true);
          },
        ),
        if (hw.running) paneText(l10n.virtHwCdromLater, indent: true),
      ],
      if (kind == _NewDevice.tpm && editIsPve) ...hwStorageChoice(),
      if (kind == _NewDevice.tpm) paneText(l10n.virtHwTpmNote, indent: true),
      if (kind == _NewDevice.usb)
        paneSeg(
          Icons.usb,
          l10n.virtUsbByVendor,
          [l10n.virtUsbByVendor, l10n.virtUsbByAddress],
          usbByAddress ? l10n.virtUsbByAddress : l10n.virtUsbByVendor,
          key: 'dev:add:usb-naming',
          indent: true,
          onSelected: (v) =>
              _devicesNotifier.setUsbByAddress(v == l10n.virtUsbByAddress),
        ),
      if (kind == _NewDevice.usb && usbByAddress)
        paneText(l10n.virtUsbAddressTip, indent: true),
      if (kind == _NewDevice.usb || kind == _NewDevice.pci)
        FutureBuilder<VirtHostDevices>(
          future: devState.hostDevs,
          builder: (_, snap) {
            if (snap.error case final e?) {
              return paneText(e is VirtErr ? e.title : '$e', indent: true, error: true);
            }
            final devs = snap.data;
            if (devs == null) {
              return const Padding(
                padding: EdgeInsets.all(7),
                child: Center(child: SizedLoading.small),
              );
            }
            // The address form needs the bus and the device number, which
            // a host that did not report them cannot give: the two are
            // offered as the backend named them, and the view only filters
            // to the ones that fit the naming chosen.
            final all = kind == _NewDevice.usb ? devs.usb : devs.pci;
            final list = kind != _NewDevice.usb
                ? all
                : [
                    for (final x in all)
                      // The address form needs where the host said the
                      // device sits; a device it did not is offered by
                      // vendor and product only.
                      if (!usbByAddress || virtUsbHasAddress(x)) x,
                  ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (kind == _NewDevice.pci)
                  Padding(
                    padding: const EdgeInsets.only(bottom: virtPaneRowGap),
                    child: devs.iommu
                        ? paneCallout(l10n.virtHwPciTitle, l10n.virtHwPciBody, indent: true)
                        : paneCallout(
                            l10n.virtHwIommuOffTitle,
                            l10n.virtHwIommuOffBody,
                            indent: true,
                            key: const ValueKey('hw:dev:iommu-off'),
                          ),
                  ),
                if (devs.mappingsOnly)
                  Padding(
                    padding: const EdgeInsets.only(bottom: virtPaneRowGap),
                    child: paneText(l10n.virtHwMappingsOnly, indent: true),
                  ),
                if (list.isEmpty)
                  paneText(l10n.virtHwNoHostDevices, indent: true)
                else
                  paneChoice([
                    for (final x in list)
                      VirtPaneChoice(
                        key: 'hw:dev:pick:${_hostDevKey(x)}',
                        icon: x.mapping ? Icons.link : hwDeviceIcon(kind!.hw!),
                        label: x.label,
                        sub: [
                          if (usbByAddress && virtUsbHasAddress(x))
                            _addressLabel(x)
                          else ...[
                            ?x.detail,
                            if (x.usbPort case final p?)
                              l10n.virtUsbPortNote(x.usbBus ?? 0, p),
                          ],
                          if (x.iommuGroup case final g?) l10n.virtHwIommuGroup(g),
                          if (x.groupSize > 1) l10n.virtHwIommuShared(x.groupSize),
                        ].nonNulls.join(' · '),
                        selected: pick != null && _hostDevKey(pick) == _hostDevKey(x),
                        onTap: () => _devicesNotifier.setDevPick(x),
                      ),
                  ], indent: true),
              ],
            );
          },
        ),
      if (hwIssueText(hw, issue) case final t? when pick != null || kind == _NewDevice.tpm)
        paneText(t, indent: true, error: true),
      paneActions(indent: true, [
        VirtPaneAction(
          libL10n.cancel,
          icon: Icons.close,
          onTap: () => hwAdding = null,
        ),
        VirtPaneAction(
          libL10n.add,
          key: 'hw:dev:add',
          primary: true,
          onTap: busy || change == null || issue != null
              ? null
              : () => saveHwChange(hw, change, () {
                  hwAdding = null;
                  _devicesNotifier.clearSelection();
                }),
        ),
      ]),
    ];
  }

  Future<void> _openAddDevice(_NewDevice kind) async {
    hwOpenAddBlock(VirtHwAdd.dev);
    _devicesNotifier.openAdd(kind);
    _loadFor(kind);
    // The TPM's state is a volume on PVE: where it goes is asked.
    if (editIsPve) await hwLoadDiskPools();
  }

  bool _needsLoad(_NewDevice kind, _DevicesState s) => switch (kind) {
    _NewDevice.usb || _NewDevice.pci => s.hostDevs == null,
    _NewDevice.cdrom => hwIsos == null,
    _NewDevice.tpm => false,
  };

  /// Starts reading what the add block offers for [kind]: the host's
  /// devices for USB and PCI only, the kinds that show them.
  ///
  /// Its failure is the picker's to show; marked handled here, since a read
  /// that fails before the picker's next build would otherwise be reported
  /// as an uncaught error.
  void _loadFor(_NewDevice kind) {
    switch (kind) {
      case _NewDevice.usb || _NewDevice.pci:
        if (ref.read(_devicesProvider(_devicesKey)).hostDevs == null) {
          _devicesNotifier.setHostDevs(
            editNotifier.hostDevices(editGuest.id)..ignore(),
          );
        }
      case _NewDevice.cdrom:
        hwIsos ??= hwLoadIsos();
      case _NewDevice.tpm:
        break;
    }
  }

  Future<void> _removeDevice(VirtHardware hw, VirtHwDevice d) async {
    if (!await showVirtRemoveDeviceSheet(context, d, editGuest.name) || !mounted) {
      return;
    }
    await applyHwChange(hw, VirtHwRemoveDevice(key: d.key));
  }
}
