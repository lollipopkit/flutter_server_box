import 'dart:async';
import 'dart:math' show Random;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// Which inline add block is currently open in [VirtHardwareView].
enum VirtHwAdd { disk, nic, dev }

/// The host's install media, and the storages whose media could not be
/// listed, each with why.
typedef VirtHwIsos = ({List<VirtPoolVolume> isos, List<String> failed});

const _unset = Object();

final class _HwBaseState {
  const _HwBaseState({
    this.adding,
    this.addPools,
    this.addPool,
    this.isos,
    this.paneRev = 0,
  });

  final VirtHwAdd? adding;
  final List<VirtStoragePool>? addPools;
  final VirtStoragePool? addPool;
  final Future<VirtHwIsos>? isos;
  final int paneRev;

  _HwBaseState copyWith({
    Object? adding = _unset,
    Object? addPools = _unset,
    Object? addPool = _unset,
    Object? isos = _unset,
    int? paneRev,
  }) => _HwBaseState(
    adding: identical(adding, _unset) ? this.adding : adding as VirtHwAdd?,
    addPools: identical(addPools, _unset)
        ? this.addPools
        : addPools as List<VirtStoragePool>?,
    addPool: identical(addPool, _unset)
        ? this.addPool
        : addPool as VirtStoragePool?,
    isos: identical(isos, _unset) ? this.isos : isos as Future<VirtHwIsos>?,
    paneRev: paneRev ?? this.paneRev,
  );
}

final _hwBaseProvider = NotifierProvider.autoDispose
    .family<_HwBaseNotifier, _HwBaseState, Object>(_HwBaseNotifier.new);

final class _HwBaseNotifier extends Notifier<_HwBaseState> {
  _HwBaseNotifier(this.key);

  final Object key;

  @override
  _HwBaseState build() => const _HwBaseState();

  void setAdding(VirtHwAdd? value) => state = state.copyWith(adding: value);

  void setAddPools(List<VirtStoragePool>? value) =>
      state = state.copyWith(addPools: value);

  void setAddPool(VirtStoragePool? value) =>
      state = state.copyWith(addPool: value);

  void setPoolsLoaded(
    List<VirtStoragePool> pools, {
    bool keepSelected = true,
  }) => state = state.copyWith(
    addPools: pools,
    addPool: keepSelected
        ? (state.addPool ?? pools.firstOrNull)
        : pools.firstOrNull,
  );

  void openAddBlock(VirtHwAdd kind) => state = state.copyWith(
    adding: kind,
    addPools: null,
    addPool: null,
  );

  void setIsos(Future<VirtHwIsos>? value) =>
      state = state.copyWith(isos: value);

  void bumpPane() => state = state.copyWith(paneRev: state.paneRev + 1);
}

final _removeDiskDeleteProvider = NotifierProvider.autoDispose
    .family<_RemoveDiskDeleteNotifier, bool, Object>(
      _RemoveDiskDeleteNotifier.new,
    );

final class _RemoveDiskDeleteNotifier extends Notifier<bool> {
  _RemoveDiskDeleteNotifier(this.key);

  final Object key;

  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final _macEditTextProvider = NotifierProvider.autoDispose
    .family<_MacEditTextNotifier, String, (Object, String)>(
      _MacEditTextNotifier.new,
    );

final class _MacEditTextNotifier extends Notifier<String> {
  _MacEditTextNotifier(this.arg);

  final (Object, String) arg;

  @override
  String build() => arg.$2;

  void set(String value) => state = value;
}

String hwBaseName(String source) {
  final slash = source.lastIndexOf('/');
  return slash < 0 ? source : source.substring(slash + 1);
}

String hwDeviceName(VirtHwDeviceKind kind) => switch (kind) {
  VirtHwDeviceKind.usb => 'USB',
  VirtHwDeviceKind.pci => l10n.virtHwPci,
  VirtHwDeviceKind.tpm => 'TPM',
};

IconData hwDeviceIcon(VirtHwDeviceKind kind) => switch (kind) {
  VirtHwDeviceKind.usb => Icons.usb,
  VirtHwDeviceKind.pci => Icons.developer_board,
  VirtHwDeviceKind.tpm => Icons.shield_outlined,
};

/// Shared state, draft-saving, ISO/pool loaders, and common actions for the
/// section mixins of [VirtHardwareView].
mixin VirtHardwareBaseMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W>, VirtEditPane<W> {
  final _hwBaseKey = Object();

  _HwBaseNotifier get _hwBaseNotifier =>
      ref.read(_hwBaseProvider(_hwBaseKey).notifier);

  /// Watches shared hardware pane state so changes rebuild the host widget.
  void watchHwBase() => ref.watch(_hwBaseProvider(_hwBaseKey));

  /// The read each open draft (`cpu`, `mem`, `boot`) was started from.
  /// Save sends it back as the revision, so what another client changed in
  /// the draft's fields since is the host's conflict rather than overwritten
  /// ([hwSaveDraft]).
  final hwDrafted = <String, VirtHardware>{};

  /// The add block that is open.
  VirtHwAdd? get hwAdding => ref.read(_hwBaseProvider(_hwBaseKey)).adding;
  set hwAdding(VirtHwAdd? value) => _hwBaseNotifier.setAdding(value);

  List<VirtStoragePool>? get hwAddPools =>
      ref.read(_hwBaseProvider(_hwBaseKey)).addPools;
  set hwAddPools(List<VirtStoragePool>? value) =>
      _hwBaseNotifier.setAddPools(value);

  VirtStoragePool? get hwAddPool =>
      ref.read(_hwBaseProvider(_hwBaseKey)).addPool;
  set hwAddPool(VirtStoragePool? value) => _hwBaseNotifier.setAddPool(value);

  Future<VirtHwIsos>? get hwIsos => ref.read(_hwBaseProvider(_hwBaseKey)).isos;
  set hwIsos(Future<VirtHwIsos>? value) => _hwBaseNotifier.setIsos(value);

  void hwOpenAddBlock(VirtHwAdd kind) => _hwBaseNotifier.openAddBlock(kind);

  void hwSetPoolsLoaded(
    List<VirtStoragePool> pools, {
    bool keepSelected = true,
  }) => _hwBaseNotifier.setPoolsLoaded(pools, keepSelected: keepSelected);

  void hwBumpPane() => _hwBaseNotifier.bumpPane();

  /// Whether a change to [keys] waits for the next start: the running guest
  /// has it pending.
  bool hwWaits(VirtHardware hw, Iterable<String> keys) =>
      hw.running && hw.pendingFor(keys);

  /// Saves the [draft] against the read it was started from.
  ///
  /// A newer read — [hw], after a refresh or a save of another group — is
  /// taken as the base instead where it leaves [fields] as the draft found
  /// them: nothing the draft edits changed under it. Where they did change,
  /// the draft's own read goes back and the host refuses it as a conflict,
  /// which drops the draft: its base is gone. Any other failure — the host
  /// out of reach — keeps it, to be saved again.
  Future<void> hwSaveDraft(
    String draft,
    VirtHardware hw,
    Object? Function(VirtHardware h) fields,
    VirtHwChange change,
    void Function() clear,
  ) async {
    final started = hwDrafted[draft] ?? hw;
    final base = fields(started) == fields(hw) ? hw : started;
    final applied = await applyHwChangeFor(base, change);
    if (!mounted) return;
    if (applied == VirtApplied.done || applied == VirtApplied.conflict) {
      hwDrafted.remove(draft);
      clear();
    }
  }

  /// The sum of [of] over the host's guests: what is already given out.
  int hwAllocated(int? Function(VirtGuest g) of) {
    final guests =
        ref.read(virtHostProvider(editServerId)).data?.guests ??
        const <VirtGuest>[];
    return guests.fold(0, (sum, g) => sum + (of(g) ?? 0));
  }

  Future<void> hwLoadDiskPools() async {
    final host = editHostKind;
    if (host == null) return;
    try {
      final pools = virtDiskStorages(
        await ref.read(virtStoragePoolsProvider(editServerId).future),
        host: host,
        kind: editGuest.kind,
        node: editGuest.node,
      );
      if (!mounted) return;
      _hwBaseNotifier.setPoolsLoaded(pools);
    } on VirtErr catch (e) {
      Toast.error(e.title, body: e.detail);
    }
  }

  /// The storages a disk-like volume (TPM state, EFI variables) can go on.
  List<Widget> hwStorageChoice() {
    final base = ref.watch(_hwBaseProvider(_hwBaseKey));
    final pools = base.addPools;
    if (pools == null) {
      return const [
        Padding(padding: EdgeInsets.all(7), child: Center(child: SizedLoading.small)),
      ];
    }
    if (pools.isEmpty) return [paneText(l10n.virtHwNoStorage, indent: true)];
    return [
      paneChoice([
        for (final p in pools)
          VirtPaneChoice(
            key: 'hw:pool:${p.id}',
            icon: Icons.dns_outlined,
            label: p.name,
            sub: p.type,
            selected: base.addPool?.id == p.id,
            onTap: () => _hwBaseNotifier.setAddPool(p),
          ),
      ], indent: true),
    ];
  }

  /// [_readIsos], its failure left to the picker that shows it rather than
  /// reported as uncaught before the picker's next build.
  Future<VirtHwIsos> hwLoadIsos() => _readIsos()..ignore();

  /// The install media on every storage that holds it. A storage that
  /// cannot be listed leaves the others on offer, and is said.
  Future<VirtHwIsos> _readIsos() async {
    final host = ref.read(virtHostProvider(editServerId)).kind;
    if (host == null) {
      return (isos: const <VirtPoolVolume>[], failed: const <String>[]);
    }
    final pools = virtMediaStorages(
      await ref.read(virtStoragePoolsProvider(editServerId).future),
      host: host,
      kind: VirtGuestKind.qemu,
      node: editGuest.node,
    );
    final failed = <String>[];
    final lists = await Future.wait([
      for (final p in pools)
        editNotifier.volumes(p).catchError((Object e) {
          failed.add('${p.name}: ${e is VirtErr ? e.title : e}');
          return <VirtVolume>[];
        }),
    ]);
    return (
      isos: [
        for (var i = 0; i < pools.length; i++)
          for (final v in lists[i])
            if (virtIsMedia(v, VirtGuestKind.qemu)) (pool: pools[i], volume: v),
      ]..sort((a, b) => a.volume.name.compareTo(b.volume.name)),
      failed: failed,
    );
  }

  /// A picker over [hwIsos]: loading, a read that failed with its retry, or
  /// [choices] of the media with the storages that could not be listed.
  Widget hwIsoPicker(Widget Function(List<VirtPoolVolume> isos) choices) {
    final isos = ref.watch(_hwBaseProvider(_hwBaseKey).select((s) => s.isos));
    return FutureBuilder<VirtHwIsos>(
      future: isos,
      builder: (_, snap) {
        // A retry's read is waited for rather than showing the last error.
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(7),
            child: Center(child: SizedLoading.small),
          );
        }
        if (snap.error case final e?) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: virtPaneRowGap),
                child: paneText(
                  e is VirtErr ? [e.title, ?e.detail].join('\n') : '$e',
                  indent: true,
                  error: true,
                ),
              ),
              paneActions(indent: true, [
                VirtPaneAction(
                  libL10n.retry,
                  key: 'hw:isos:retry',
                  icon: Icons.refresh,
                  onTap: () {
                    // The storages are read again too: their read may be
                    // what failed.
                    ref.invalidate(virtStoragePoolsProvider(editServerId));
                    _hwBaseNotifier.setIsos(hwLoadIsos());
                  },
                ),
              ]),
            ],
          );
        }
        final read = snap.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final f in read.failed)
              Padding(
                padding: const EdgeInsets.only(bottom: virtPaneRowGap),
                child: paneText(f, indent: true, error: true),
              ),
            choices(read.isos),
          ],
        );
      },
    );
  }

  Future<void> hwRemoveDisk(VirtHardware hw, VirtHwDisk d) async {
    final res = await showVirtRemoveDiskSheet(context, d, editGuest.name);
    if (!res.confirmed || !mounted) return;
    await applyHwChange(
      hw,
      VirtHwRemoveDisk(key: d.key, deleteVolume: res.deleteVolume),
    );
  }
}

/// Picks a CPU model for [hw].
Future<String?> showVirtCpuTypeSheet(BuildContext context, VirtHardware hw) {
  return context.showSheet<String>(
    title: l10n.virtHwModel,
    child: SizedBox(
      width: 400,
      height: 420,
      child: ListView(
        children: [
          for (final t in hw.cpuTypes)
            ListTile(
              key: ValueKey('hw:cputype:$t'),
              dense: true,
              title: Text(t, style: UIs.text13),
              selected: t == hw.cpu.type,
              onTap: () => context.popSheet(t),
            ),
        ],
      ),
    ),
    actions: [Btn.cancel()],
  );
}

/// Confirms detaching [d] from [guestName], optionally deleting its volume.
Future<({bool confirmed, bool deleteVolume})> showVirtRemoveDiskSheet(
  BuildContext context,
  VirtHwDisk d,
  String guestName,
) async {
  final cdrom = d.kind == VirtHwDiskKind.cdrom;
  final stateKey = Object();
  var delete = false;
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: ProviderScope(
      child: Consumer(
        builder: (context, ref, _) {
          final checked = ref.watch(_removeDiskDeleteProvider(stateKey));
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.virtHwRemoveDiskAsk(d.key, guestName)),
              if (!cdrom && d.source != null)
                CheckboxListTile(
                  key: const ValueKey('hw:disk:delete-volume'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: checked,
                  title: Text(l10n.virtHwDeleteVolume),
                  subtitle: Text(d.source!, style: UIs.text12Grey),
                  onChanged: (v) {
                    delete = v ?? false;
                    ref
                        .read(_removeDiskDeleteProvider(stateKey).notifier)
                        .set(delete);
                  },
                ),
            ],
          );
        },
      ),
    ),
    actions: Btnx.cancelRedOk,
  );
  return (confirmed: ok == true, deleteVolume: delete);
}

/// Confirms removing a passthrough/TPM device [d] from [guestName].
Future<bool> showVirtRemoveDeviceSheet(
  BuildContext context,
  VirtHwDevice d,
  String guestName,
) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(
      l10n.virtHwRemoveNicAsk(
        '${hwDeviceName(d.kind)} ${d.detail ?? ''}'.trim(),
        guestName,
      ),
    ),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Edits or generates a unicast MAC address for [n].
Future<String?> showVirtEditMacSheet(
  BuildContext context,
  VirtHwNic n, {
  required bool isPve,
}) {
  final ctrl = TextEditingController(text: n.mac);
  final stateKey = (Object(), n.mac ?? '');
  String generate() {
    final r = Random.secure();
    String b() => r.nextInt(256).toRadixString(16).padLeft(2, '0');
    return '${isPve ? 'bc:24:11' : '52:54:00'}:${b()}:${b()}:${b()}';
  }

  return context.showSheet<String>(
    title: l10n.virtHwMac,
    child: DisposeWith(
      notifiers: [ctrl],
      child: ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            final text = ref.watch(_macEditTextProvider(stateKey));
            final ok = virtIsUnicastMac(text.trim());
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Input(
                  controller: ctrl,
                  label: l10n.virtHwMac,
                  icon: Icons.fingerprint,
                  suggestion: false,
                  onChanged: (v) =>
                      ref.read(_macEditTextProvider(stateKey).notifier).set(v),
                ),
                if (!ok) Text(l10n.virtHwIssueMac, style: UIs.text12Grey),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Btn.text(
                    text: l10n.virtHwMacGenerate,
                    onTap: () {
                      final mac = generate();
                      ctrl.text = mac;
                      ref
                          .read(_macEditTextProvider(stateKey).notifier)
                          .set(mac);
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.text(
        text: libL10n.save,
        onTap: () => context.popSheet(ctrl.text.trim()),
      ),
    ],
  );
}

/// Confirms switching firmware to [name] for [guestName].
Future<bool> showVirtSwitchFirmwareSheet(
  BuildContext context,
  String guestName,
  String name,
) async {
  final ok = await context.showSheet<bool>(
    title: l10n.virtHwFirmwareWarnTitle,
    child: Text(
      '${l10n.virtHwSwitchFirmwareAsk(guestName, name)}\n\n'
      '${l10n.virtHwFirmwareWarnBody}',
    ),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Confirms removing NIC [nicName] from [guestName].
Future<bool> showVirtRemoveNicSheet(
  BuildContext context,
  String nicName,
  String guestName,
) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(l10n.virtHwRemoveNicAsk(nicName, guestName)),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}
