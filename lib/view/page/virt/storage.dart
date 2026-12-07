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
import 'package:server_box/view/page/virt/storage_sheets.dart';
import 'package:server_box/view/page/virt/storage_volumes.dart';
import 'package:server_box/view/widget/progress_line.dart';

export 'package:server_box/view/page/virt/storage_create.dart';

/// One storage pool — the design's pool view: how full it is, what it is,
/// its volumes with the guests using them, and what can be done to it.
///
/// Managed where the host allows (`VirtCapabilities.storageEdit` and the
/// flags beside it): a new volume, a volume grown, copied, attached to a
/// guest (a disk) or inserted into one (an ISO), deleted; a file uploaded
/// from this device; the pool stopped, started, marked to start with the
/// host, removed. What a guest uses cannot be deleted, and a pool with a
/// volume in use cannot be stopped or removed — refused here before the host
/// is asked.
class VirtPoolView extends ConsumerStatefulWidget {
  const VirtPoolView({
    super.key,
    required this.serverId,
    required this.poolId,
    this.leading,
    this.onSwitch,
    this.onDeleted,
  });

  final String serverId;
  final String poolId;
  final Widget? leading;

  /// Moves to another pool in place; null where the list is beside this.
  final ValueChanged<String>? onSwitch;

  /// The pool was removed: whatever showed it closes it.
  final VoidCallback? onDeleted;

  @override
  ConsumerState<VirtPoolView> createState() => _VirtPoolViewState();
}

class _VirtPoolViewState extends ConsumerState<VirtPoolView>
    with VirtPaneRows<VirtPoolView>, VirtPoolVolumesMixin<VirtPoolView> {
  @override
  String get poolServerId => widget.serverId;

  @override
  VirtHostNotifier get poolNotifier =>
      ref.read(virtHostProvider(poolServerId).notifier);

  @override
  bool get poolIsPve =>
      ref.read(virtHostProvider(poolServerId)).kind == VirtHostKind.pve;

  @override
  void dispose() {
    disposeVolumeDraft();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pools = ref.watch(virtStoragePoolsProvider(poolServerId));
    final all = pools.value ?? const <VirtStoragePool>[];
    final pool = all.firstWhereOrNull((p) => p.id == widget.poolId);
    final host = ref.watch(virtHostProvider(poolServerId));
    final caps = host.data?.capabilities ?? const VirtCapabilities();
    final at = pool == null ? -1 : all.indexOf(pool);
    final onSwitch = widget.onSwitch;
    final changing =
        pool != null && host.resourceOps.contains('pool:${pool.id}');
    final uploading = pool == null ? null : host.uploads[pool.id];
    // A pool is not changed while something is uploaded into it, nor
    // uploaded into while it is changed: the provider refuses both, so
    // neither is offered.
    final busy = changing || uploading != null;
    final bar = virtResourceBar(
      name: pool?.name ?? '',
      icon: Icons.storage_outlined,
      leading: widget.leading,
      position: onSwitch != null && at >= 0 ? at + 1 : null,
      total: onSwitch != null ? all.length : 0,
      onSwitch: onSwitch != null && all.length > 1
          ? () => unawaited(_pick(all, onSwitch))
          : null,
      actions: [
        if (pool != null && pool.active && caps.storageEdit)
          BarAction(
            key: const ValueKey('pool:vol:new'),
            icon: Icons.add,
            label: l10n.virtVolNew,
            onTap: busy ? null : () => openNewVolume(pool),
          ),
        if (pool != null && caps.upload && virtPoolTakesMedia(pool))
          BarAction(
            key: const ValueKey('pool:upload'),
            icon: Icons.upload,
            label: l10n.virtUploadIso,
            onTap: busy ? null : () => unawaited(_upload(pool)),
          ),
      ],
      // libvirt reads the pool again (files put there by other means
      // appear); PVE reads it on every listing anyway.
      onRefresh: () => pool != null && pool.active && caps.storageEdit
          ? unawaited(managePool(VirtPoolRefresh(pool), quiet: true))
          : ref.invalidate(virtStoragePoolsProvider(poolServerId)),
    );
    if (pool == null) {
      return Scaffold(
        appBar: bar,
        body: pools.isLoading
            ? const Center(child: SizedLoading.medium)
            : pools.hasError
            ? ListView(
                padding: const EdgeInsets.all(13),
                children: [VirtErrCard(pools.error!)],
              )
            : EmptyPane(icon: Icons.storage_outlined, label: libL10n.empty),
      );
    }
    final vols = ref.watch(virtVolumesProvider(poolServerId, pool.id));
    final inUse = _poolInUse(pool, pools, host);
    return Scaffold(
      appBar: bar,
      body: Column(
        children: [
          SizedBox(
            height: 3,
            // The upload has its own progress, in the volumes group.
            child: pools.isLoading || vols.isLoading || changing
                ? const ProgressLine()
                : null,
          ),
          Expanded(
            child: buildPaneGroups(
              [
                _usageGroup(pool),
                _infoGroup(pool, caps, busy),
                volumesGroup(pool, vols, host, caps, busy),
                if (caps.storageEdit)
                  _opsGroup(pool, vols.value, inUse, caps, busy),
              ],
              onRefresh: () =>
                  ref.refresh(virtStoragePoolsProvider(poolServerId).future),
            ),
          ),
        ],
      ),
    );
  }

  /// Whether a guest uses a volume of [pool]; null while that is not known —
  /// an inventory still loading, or one that failed, is no proof the pool is
  /// unused, and stopping or removing it is held back until it is.
  ///
  /// PVE's disable and remove act on the cluster's `/storage/<name>`, so
  /// every node's listing of that storage counts, not only this one.
  bool? _poolInUse(
    VirtStoragePool pool,
    AsyncValue<List<VirtStoragePool>> pools,
    VirtHostState host,
  ) {
    if (pools.isLoading || pools.hasError) return null;
    final scope = host.kind == VirtHostKind.pve
        ? pools.requireValue.where((p) => p.name == pool.name)
        : [pool];
    var inUse = false;
    for (final p in scope) {
      final vols = ref.watch(virtVolumesProvider(poolServerId, p.id));
      if (vols.isLoading || vols.hasError || !vols.hasValue) return null;
      // A base image counts: stopping its pool breaks what is made on it.
      if (vols.requireValue.any(
        (v) => poolVolumeUsers(host, v).isNotEmpty || v.backs.isNotEmpty,
      )) {
        inUse = true;
      }
    }
    return inUse;
  }

  /// The guests [v] is really in use by: every libvirt one (a domain by
  /// UUID), and a PVE owner that exists — a volume whose VMID has no guest
  /// is left over, not in use.
  @override
  List<VirtGuestRef> poolVolumeUsers(VirtHostState host, VirtVolume v) => [
    for (final u in v.users)
      if (u.guestId != null || virtGuestOf(host.guests, u) != null) u,
  ];

  // --- Usage ---

  VirtPaneGroup _usageGroup(VirtStoragePool pool) {
    final frac = pool.usedFraction;
    final cap = pool.capacity;
    return VirtPaneGroup(
      key: 'usage',
      title: libL10n.capacity,
      right: pool.active ? libL10n.active : libL10n.inactive,
      warn: !pool.active,
      indexNote: frac == null
          ? '--'
          : l10n.virtPoolUsedPct((frac * 100).toStringAsFixed(1)),
      dot: !pool.active
          ? StatePalette.idle
          : (frac ?? 0) > 0.85
          ? StatePalette.warn
          : StatePalette.running,
      rows: [
        paneMeter(
          Icons.storage_outlined,
          libL10n.used,
          cap == null ? '--' : '${(pool.used ?? 0).bytes2Str} / ${cap.bytes2Str}',
          frac,
          note: switch (pool.available) {
            final a? => l10n.virtHwFree(a.bytes2Str),
            null => null,
          },
        ),
      ],
    );
  }

  // --- What it is ---

  VirtPaneGroup _infoGroup(VirtStoragePool pool, VirtCapabilities caps, bool busy) {
    final where = pool.path ?? pool.source;
    return VirtPaneGroup(
      key: 'info',
      title: poolIsPve ? libL10n.storage : l10n.virtPool,
      right: '',
      warn: false,
      indexNote: [pool.type, ?where].join(' · '),
      rows: [
        paneField(Icons.category_outlined, libL10n.type, pool.type.isEmpty ? '--' : pool.type),
        if (pool.node case final n?) paneField(Icons.dns_outlined, libL10n.node, n),
        if (pool.path case final p?)
          paneField(Icons.folder_outlined, poolIsPve ? libL10n.location : libL10n.path, p, mono: true),
        if (pool.source case final s? when s != pool.path)
          paneField(Icons.lan_outlined, libL10n.source, s, mono: true),
        if (pool.content.isNotEmpty)
          paneField(Icons.inventory_2_outlined, libL10n.content, pool.content.join(', ')),
        if (pool.shared ?? false) paneText(l10n.virtShared),
        if (caps.poolAutostart)
          paneToggle(
            Icons.power_settings_new,
            l10n.virtHwAutostart,
            pool.autostart ?? false,
            key: 'pool:autostart',
            onChanged: busy
                ? null
                : (on) => unawaited(managePool(VirtPoolSetAutostart(pool, on: on))),
          ),
      ],
    );
  }

  // --- Operations ---

  /// [inUse] null: not known yet (see [_poolInUse]), and [vols] may be too.
  VirtPaneGroup _opsGroup(
    VirtStoragePool pool,
    List<VirtVolume>? vols,
    bool? inUse,
    VirtCapabilities caps,
    bool busy,
  ) {
    final error = Theme.of(context).colorScheme.error;
    final locked = busy || inUse != false;
    return VirtPaneGroup(
      key: 'ops',
      title: l10n.virtOps,
      right: '',
      warn: false,
      dot: error,
      indexNote: switch (inUse) {
        true => l10n.virtInUse,
        false => l10n.virtCanDelete,
        null => '--',
      },
      rows: [
        if (inUse == true) paneText(l10n.virtPoolInUse),
        paneActions([
          if (pool.active)
            VirtPaneAction(
              poolIsPve ? l10n.virtStorageDisable : libL10n.stop,
              key: 'pool:stop',
              icon: Icons.stop_circle_outlined,
              danger: true,
              onTap: locked ? null : () => unawaited(_stop(pool)),
            )
          else
            VirtPaneAction(
              poolIsPve ? l10n.virtStorageEnable : libL10n.start,
              key: 'pool:start',
              icon: Icons.play_circle_outline,
              onTap: busy
                  ? null
                  : () => unawaited(managePool(VirtPoolSetActive(pool, active: true))),
            ),
          VirtPaneAction(
            poolIsPve ? l10n.virtStorageRemove : l10n.virtPoolDelete,
            key: 'pool:delete',
            icon: Icons.delete_outline,
            danger: true,
            onTap: locked || vols == null
                ? null
                : () => unawaited(_deletePool(pool, vols, caps)),
          ),
        ]),
      ],
    );
  }

  // --- Actions ---

  @override
  Future<bool> managePool(VirtResourceChange change, {bool quiet = false}) =>
      virtManage(ref, poolServerId, change, quiet: quiet);

  Future<void> _stop(VirtStoragePool pool) async {
    if (!await showVirtPoolStopSheet(context, pool, pve: poolIsPve) || !mounted) {
      return;
    }
    await managePool(VirtPoolSetActive(pool, active: false));
  }

  Future<void> _deletePool(
    VirtStoragePool pool,
    List<VirtVolume> vols,
    VirtCapabilities caps,
  ) async {
    final res = await showVirtPoolDeleteSheet(
      context,
      pool,
      vols,
      caps,
      pve: poolIsPve,
    );
    if (!res.confirmed || !mounted) return;
    if (await managePool(VirtPoolDelete(pool, deleteStorage: res.deleteStorage))) {
      widget.onDeleted?.call();
    }
  }

  /// A file from this device into the pool, under a name asked for first;
  /// the upload runs on in the host's state, shown in the volumes group.
  Future<void> _upload(VirtStoragePool pool) async {
    final picked = await showVirtPoolUploadSheet(
      context,
      pool,
      readVolumes: () =>
          ref.read(virtVolumesProvider(poolServerId, pool.id)).value ??
          const <VirtVolume>[],
    );
    if (picked == null || !mounted) return;
    List<VirtVolume> currentVols;
    try {
      currentVols = await ref.refresh(
        virtVolumesProvider(poolServerId, pool.id).future,
      );
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization upload');
      return;
    }
    if (!mounted) return;
    final uploadIssue = virtUploadIssue(
      pool,
      picked.name,
      picked.size,
      volumes: currentVols,
    );
    if (uploadIssue != null) {
      Toast.warn(virtResIssueText(uploadIssue) ?? libL10n.fail);
      return;
    }
    final lower = picked.name.toLowerCase();
    final template = RegExp(r'\.tar\.(gz|xz|zst)$').hasMatch(lower);
    try {
      final done = await poolNotifier.upload(
        VirtUpload(
          pool: pool,
          name: picked.name,
          size: picked.size,
          open: picked.file.openRead,
          content: template ? 'vztmpl' : 'iso',
        ),
      );
      if (done) {
        Toast.success(l10n.virtUploadDone(picked.name));
      } else {
        Toast.info(libL10n.cancelled);
      }
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization upload');
    }
  }

  Future<void> _pick(
    List<VirtStoragePool> all,
    ValueChanged<String> onSwitch,
  ) async {
    final picked = await showVirtPoolPickSheet(context, all, widget.poolId);
    if (picked == null || picked == widget.poolId || !mounted) return;
    onSwitch(picked);
  }
}
