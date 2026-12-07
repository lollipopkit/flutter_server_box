import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';

final class _BootDraftState {
  const _BootDraftState({this.order, this.on = const {}});

  final List<String>? order;
  final Set<String> on;
}

final _bootDraftProvider = NotifierProvider.autoDispose
    .family<_BootDraftNotifier, _BootDraftState, Object>(_BootDraftNotifier.new);

final class _BootDraftNotifier extends Notifier<_BootDraftState> {
  _BootDraftNotifier(this.key);

  final Object key;

  @override
  _BootDraftState build() => const _BootDraftState();

  void setDraft(List<String> order, Set<String> on) =>
      state = _BootDraftState(order: order, on: on);

  void clear() => state = const _BootDraftState();
}

/// Boot order and firmware group for [VirtHardwareView].
mixin VirtHardwareBootMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W>, VirtEditPane<W>, VirtHardwareBaseMixin<W> {
  final _bootKey = Object();

  _BootDraftNotifier get _bootNotifier =>
      ref.read(_bootDraftProvider(_bootKey).notifier);

  /// The boot order, arrows and a numbered place as the design draws it.
  /// Starting with the host is the Settings view's.
  VirtPaneGroup bootGroup(VirtHardware hw, bool busy) {
    watchHwBase();
    final saved = hw.boot;
    final waits = hwWaits(hw, const ['boot', 'firmware', 'bios', 'efidisk0']);
    final rows = <Widget>[];
    if (hw.firmware case final fw? when hw.support.uefi || fw.uefi) {
      // Switching the firmware only while nothing runs on it.
      final canSwitch = !busy && !hw.running;
      rows.addAll([
        paneChoice([
          VirtPaneChoice(
            key: 'hw:fw:uefi',
            icon: Icons.shield_outlined,
            label: 'UEFI',
            sub: l10n.virtHwUefiSub,
            selected: fw.uefi,
            onTap: fw.uefi || !canSwitch || !hw.support.uefi
                ? null
                : () => _setFirmware(hw, uefi: true, secureBoot: false),
          ),
          VirtPaneChoice(
            key: 'hw:fw:bios',
            icon: Icons.memory_outlined,
            label: 'BIOS',
            sub: l10n.virtHwBiosSub,
            selected: !fw.uefi,
            onTap: !fw.uefi || !canSwitch
                ? null
                : () => _setFirmware(hw, uefi: false, secureBoot: false),
          ),
        ]),
        if (fw.uefi && hw.support.secureBoot)
          paneToggle(
            Icons.verified_user_outlined,
            'Secure Boot',
            fw.secureBoot,
            key: 'hw:fw:secure',
            // Both backends make the variables again: PVE a new EFI disk,
            // libvirt the file from the Secure Boot template.
            note: '${l10n.virtHwSecureBootNote}\n${l10n.virtHwSecureBootVars}',
            onChanged: canSwitch
                ? (on) => _setFirmware(hw, uefi: true, secureBoot: on)
                : null,
          ),
        if (hw.running) paneText(l10n.virtHwFirmwareStopped),
        ...buildPendingRows(
          hw,
          busy,
          (p) => const {'firmware', 'bios', 'efidisk0'}.contains(p.key),
        ),
      ]);
    }
    if (saved != null) {
      final draft = ref.watch(_bootDraftProvider(_bootKey));
      final order = draft.order ?? _bootDevices(hw);
      final on = draft.order == null ? {...saved} : draft.on;
      final picked = [
        for (final k in order)
          if (on.contains(k)) k,
      ];
      final changed = draft.order != null && picked.join(',') != saved.join(',');
      void move(int i, int dir) {
        final list = [...order];
        final j = i + dir;
        final moved = list[i];
        list[i] = list[j];
        list[j] = moved;
        hwDrafted.putIfAbsent('boot', () => hw);
        _bootNotifier.setDraft(list, on);
      }

      rows.addAll([
        paneText(l10n.virtHwBootOrder),
        for (final (i, k) in order.indexed)
          paneReorder(
            key: 'boot:$k',
            ord: on.contains(k) ? '${picked.indexOf(k) + 1}' : '–',
            first: picked.isNotEmpty && picked.first == k,
            device: _bootDevice(hw, k),
            onToggle: () {
              hwDrafted.putIfAbsent('boot', () => hw);
              _bootNotifier.setDraft(
                order,
                on.contains(k) ? ({...on}..remove(k)) : {...on, k},
              );
            },
            onUp: i == 0 ? null : () => move(i, -1),
            onDown: i == order.length - 1 ? null : () => move(i, 1),
          ),
        paneText(l10n.virtHwBootTip),
        ...buildPendingRows(
          hw,
          busy,
          (p) => placeOfPending(hw, p.key) == VirtPendingPlace.boot,
        ),
        if (changed)
          paneActions([
            VirtPaneAction(
              libL10n.cancel,
              icon: Icons.close,
              onTap: () {
                hwDrafted.remove('boot');
                _bootNotifier.clear();
              },
            ),
            VirtPaneAction(
              libL10n.save,
              key: 'hw:boot:save',
              primary: true,
              onTap: busy || picked.isEmpty
                  ? null
                  : () => hwSaveDraft(
                      'boot',
                      hw,
                      (h) => (h.boot?.join(','), _bootDevices(h).join(',')),
                      VirtHwSetBoot(picked),
                      _bootNotifier.clear,
                    ),
            ),
          ]),
      ]);
    }
    if (hw.firmware != null) {
      rows.add(
        paneCallout(l10n.virtHwFirmwareWarnTitle, l10n.virtHwFirmwareWarnBody),
      );
    }
    return VirtPaneGroup(
      key: 'boot',
      title: l10n.virtHwBoot,
      right: waits ? l10n.virtHwLater : '',
      warn: waits,
      indexNote: [
        if (hw.firmware case final fw?) fw.uefi ? 'UEFI' : 'BIOS',
        if (saved != null && saved.isNotEmpty) saved.first,
      ].join(' · ').ifEmpty('—'),
      rows: rows,
    );
  }

  /// Every device a guest can boot from: the order's own first, the rest
  /// after it, off.
  List<String> _bootDevices(VirtHardware hw) {
    final boot = hw.boot ?? const [];
    return [
      ...boot,
      for (final d in hw.disks)
        if (d.kind == VirtHwDiskKind.disk || d.kind == VirtHwDiskKind.cdrom)
          if (!boot.contains(d.key)) d.key,
      for (final n in hw.nics)
        if (!boot.contains(n.key)) n.key,
    ];
  }

  (IconData, String, String) _bootDevice(VirtHardware hw, String key) {
    if (hw.disk(key) case final d?) {
      return d.kind == VirtHwDiskKind.cdrom
          ? (
              Icons.album_outlined,
              '$key · ${l10n.virtHwCdrom}',
              d.source == null ? l10n.virtHwNoMedia : hwBaseName(d.source!),
            )
          : (Icons.storage, '$key · ${libL10n.disk}', d.size?.bytes2Str ?? '');
    }
    if (hw.nic(key) case final n?) {
      return (
        Icons.lan_outlined,
        '${n.name ?? key} · ${libL10n.network}',
        n.source ?? '',
      );
    }
    return (Icons.help_outline, key, '');
  }

  /// Switches the firmware after saying what it does to an installed
  /// system. On PVE a new EFI variables disk goes where the old one was, or
  /// on a storage picked here.
  Future<void> _setFirmware(
    VirtHardware hw, {
    required bool uefi,
    required bool secureBoot,
  }) async {
    final name = uefi ? (secureBoot ? 'UEFI · Secure Boot' : 'UEFI') : 'BIOS';
    if (!await showVirtSwitchFirmwareSheet(context, editGuest.name, name) ||
        !mounted) {
      return;
    }
    // Null keeps the storage the old EFI disk is on.
    VirtStoragePool? storage;
    if (editIsPve && uefi && hw.firmware?.varsStorage == null) {
      await hwLoadDiskPools();
      if (!mounted) return;
      final pools = hwAddPools ?? const [];
      final picked = await context.showPickSingleSheet<VirtStoragePool>(
        title: l10n.virtHwEfiStorage,
        items: pools,
        display: (p) => '${p.name} · ${p.type}',
      );
      if (picked == null || !mounted) return;
      storage = picked;
    }
    await applyHwChange(
      hw,
      VirtHwSetFirmware(uefi: uefi, secureBoot: secureBoot, storage: storage),
    );
  }
}
