import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/storage_sheets.dart';
import 'package:server_box/view/widget/progress_line.dart';

const _unset = Object();

final class _PoolVolumesState {
  const _PoolVolumesState({
    this.adding = false,
    this.volFormat,
    this.volGib = 20,
    this.grow = const {},
    this.target = const {},
    this.working = const {},
    this.rev = 0,
  });

  final bool adding;
  final String? volFormat;
  final int volGib;
  final Map<String, int> grow;
  final Map<String, String> target;
  final Set<String> working;
  final int rev;

  _PoolVolumesState copyWith({
    bool? adding,
    Object? volFormat = _unset,
    int? volGib,
    Map<String, int>? grow,
    Map<String, String>? target,
    Set<String>? working,
    int? rev,
  }) => _PoolVolumesState(
    adding: adding ?? this.adding,
    volFormat: identical(volFormat, _unset)
        ? this.volFormat
        : volFormat as String?,
    volGib: volGib ?? this.volGib,
    grow: grow ?? this.grow,
    target: target ?? this.target,
    working: working ?? this.working,
    rev: rev ?? this.rev,
  );
}

final _poolVolumesProvider = NotifierProvider.autoDispose
    .family<_PoolVolumesNotifier, _PoolVolumesState, Object>(
      _PoolVolumesNotifier.new,
    );

final class _PoolVolumesNotifier extends Notifier<_PoolVolumesState> {
  _PoolVolumesNotifier(this.key);

  final Object key;

  @override
  _PoolVolumesState build() => const _PoolVolumesState();

  void openNew() => state = state.copyWith(
    adding: true,
    volFormat: null,
    volGib: 20,
    rev: state.rev + 1,
  );

  void setAdding(bool value) => state = state.copyWith(adding: value);

  void setVolFormat(String format) =>
      state = state.copyWith(volFormat: format);

  void setVolGib(int gib) => state = state.copyWith(volGib: gib);

  void setGrow(String id, int bytes) =>
      state = state.copyWith(grow: {...state.grow, id: bytes});

  void clearGrow(String id) {
    if (!state.grow.containsKey(id)) return;
    final next = {...state.grow}..remove(id);
    state = state.copyWith(grow: next);
  }

  void setTarget(String volId, String guestId) =>
      state = state.copyWith(target: {...state.target, volId: guestId});

  void addWorking(String id) =>
      state = state.copyWith(working: {...state.working, id});

  void removeWorking(String id) {
    if (!state.working.contains(id)) return;
    final next = {...state.working}..remove(id);
    state = state.copyWith(working: next);
  }

  void bump() => state = state.copyWith(rev: state.rev + 1);
}

/// Volume list, creation form, resize, attach/insert, clone, and delete for
/// [VirtPoolView].
mixin VirtPoolVolumesMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W> {
  String get poolServerId;
  bool get poolIsPve;
  VirtHostNotifier get poolNotifier;
  List<VirtGuestRef> poolVolumeUsers(VirtHostState host, VirtVolume v);
  Future<bool> managePool(VirtResourceChange change, {bool quiet = false});

  final _volStateKey = Object();
  final _volName = TextEditingController();

  _PoolVolumesNotifier get _volNotifier =>
      ref.read(_poolVolumesProvider(_volStateKey).notifier);

  void disposeVolumeDraft() {
    _volName.dispose();
  }

  void openNewVolume(VirtStoragePool pool) {
    _volName.clear();
    _volNotifier.openNew();
    scrollToPaneGroup('vols');
    if (poolIsPve) {
      // PVE names a volume for its guest: the next free VMID's first disk.
      unawaited(
        poolNotifier.nextVmid().then((id) {
          if (!mounted || id == null || _volName.text.isNotEmpty) return;
          _volName.text = 'vm-$id-disk-0';
          _volNotifier.bump();
        }).catchError((Object _) {}),
      );
    }
  }

  VirtPaneGroup volumesGroup(
    VirtStoragePool pool,
    AsyncValue<List<VirtVolume>> vols,
    VirtHostState host,
    VirtCapabilities caps,
    bool busy,
  ) {
    final vs = ref.watch(_poolVolumesProvider(_volStateKey));
    final list = vols.value;
    final upload = host.uploads[pool.id];
    final media = virtPoolTakesMedia(pool) && caps.upload;
    return VirtPaneGroup(
      key: 'vols',
      title: l10n.virtVolumes,
      right: list == null ? '' : '${list.length}',
      warn: false,
      indexNote: list == null ? '--' : l10n.virtVolCount(list.length),
      rows: [
        if (upload != null) _uploadRow(pool, upload),
        if (vs.adding && caps.storageEdit)
          ..._newVolumeRows(pool, list ?? const [], vs, busy)
        else if (pool.active && caps.storageEdit)
          paneEmpty(
            media ? l10n.virtVolEmptyUpload : l10n.virtVolEmptyAttach,
            l10n.virtVolNew,
            key: 'pool:vol:new:empty',
            onTap: busy ? null : () => openNewVolume(pool),
          ),
        if (!pool.active)
          paneText(l10n.virtPoolInactive)
        else if (vols.hasError)
          VirtErrCard(
            vols.error!,
            onRetry: () =>
                ref.refresh(virtVolumesProvider(poolServerId, pool.id).future),
          )
        else if (list == null)
          const Padding(
            padding: EdgeInsets.all(13),
            child: Center(child: SizedLoading.small),
          )
        else if (list.isEmpty)
          paneText(l10n.virtVolNone)
        else
          for (final v in list) ..._volumeRows(pool, v, host, caps, vs, busy),
      ],
    );
  }

  Widget _uploadRow(VirtStoragePool pool, VirtUploadProgress p) {
    return paneBox(
      key: const ValueKey('pool:upload:progress'),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.fromLTRB(13, 7, 5, 9),
      child: Row(
        children: [
          paneIcon(Icons.upload, color: Theme.of(context).colorScheme.primary),
          UIs.width13,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text13.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 5),
                ProgressLine(value: p.fraction),
                const SizedBox(height: 3),
                Text(
                  '${p.sent.bytes2Str} / ${p.size.bytes2Str} · '
                  '${(p.fraction * 100).toStringAsFixed(0)}%',
                  style: UIs.text11Grey,
                ),
              ],
            ),
          ),
          Btn.icon(
            key: const ValueKey('pool:upload:cancel'),
            text: libL10n.cancel,
            icon: const Icon(Icons.close, size: 18),
            onTap: () => poolNotifier.cancelUpload(pool.id),
          ),
        ],
      ),
    );
  }

  List<Widget> _newVolumeRows(
    VirtStoragePool pool,
    List<VirtVolume> vols,
    _PoolVolumesState vs,
    bool busy,
  ) {
    final formats = virtVolumeFormats(pool);
    final format = formats.contains(vs.volFormat) ? vs.volFormat! : formats.first;
    final change = VirtVolumeCreate(
      pool,
      name: _volName.text.trim(),
      gib: vs.volGib,
      format: format,
    );
    final issue = _volName.text.isEmpty
        ? null
        : virtResIssueText(
            virtResourceIssue(
              change,
              host: poolIsPve ? VirtHostKind.pve : VirtHostKind.libvirt,
              volumes: vols,
            ),
          );
    return [
      paneDisc(
        '__newvol',
        Icons.add_circle_outline,
        l10n.virtVolNew,
        libL10n.cancel,
        onTap: () => _volNotifier.setAdding(false),
      ),
      paneInputRow([Input(
        key: const ValueKey('pool:vol:name'),
        controller: _volName,
        label: libL10n.name,
        icon: Icons.label_outline,
        hint: poolIsPve ? 'vm-100-disk-1' : 'data.qcow2',
        noWrap: true,
        suggestion: false,
        errorText: issue,
        onChanged: (_) => _volNotifier.bump(),
      )], indent: true),
      paneSeg(
        Icons.description_outlined,
        libL10n.format,
        formats,
        format,
        key: 'pool:vol:format',
        indent: true,
        onSelected: _volNotifier.setVolFormat,
      ),
      paneStep(
        Icons.straighten,
        libL10n.capacity,
        '${vs.volGib} GiB',
        key: 'pool:vol:size',
        indent: true,
        onDec: vs.volGib <= 1
            ? null
            : () => _volNotifier.setVolGib(vs.volGib <= 10 ? 1 : vs.volGib - 10),
        onInc: () => _volNotifier.setVolGib(vs.volGib == 1 ? 10 : vs.volGib + 10),
      ),
      if (poolIsPve) paneText(l10n.virtVolPveName, indent: true),
      paneActions(indent: true, [
        VirtPaneAction(
          libL10n.cancel,
          icon: Icons.close,
          onTap: () => _volNotifier.setAdding(false),
        ),
        VirtPaneAction(
          libL10n.create,
          key: 'pool:vol:create',
          primary: true,
          onTap: busy || _volName.text.trim().isEmpty || issue != null
              ? null
              : () => unawaited(_createVolume(change)),
        ),
      ]),
    ];
  }

  static IconData _volumeIcon(VirtVolume v) => switch (v.content) {
    'iso' => Icons.album_outlined,
    'vztmpl' => Icons.inventory_2_outlined,
    'backup' => Icons.backup_outlined,
    'snippets' || 'import' => Icons.description_outlined,
    _ when virtIsMedia(v, VirtGuestKind.qemu) => Icons.album_outlined,
    _ => Icons.save_outlined,
  };

  List<Widget> _volumeRows(
    VirtStoragePool pool,
    VirtVolume v,
    VirtHostState host,
    VirtCapabilities caps,
    _PoolVolumesState vs,
    bool busy,
  ) {
    final key = 'vol:${v.id}';
    final iso = virtIsMedia(v, VirtGuestKind.qemu);
    // A disk image: what a guest takes as a disk. The rest (templates,
    // backups, snippets) is only listed and deleted here.
    final disk = !iso && (v.content == null || v.content == 'images' || v.content == 'rootdir');
    final users = poolVolumeUsers(host, v);
    // The guests that have it, and the volumes made on it: a base image is
    // attached to nothing and is still far from unused.
    final usersText = [
      for (final u in users)
        [virtGuestLabel(host.guests, u), ?u.device].join(' · '),
      if (v.backs.isNotEmpty)
        l10n.virtVolBackingOf(v.backs.map(_basename).join(', ')),
    ].join(', ');
    final used = users.isNotEmpty || v.backs.isNotEmpty;
    final size = switch ((v.allocation, v.capacity)) {
      (final a?, final c?) when a != c => '${a.bytes2Str} / ${c.bytes2Str}',
      (_, final c?) => c.bytes2Str,
      (final a?, null) => a.bytes2Str,
      _ => null,
    };
    final summary = [
      ?size,
      used ? usersText : l10n.unused,
    ].join(' · ');
    final working = vs.working.contains(v.id);
    final locked = busy || working;
    return [
      paneDisc(key, _volumeIcon(v), v.name, summary),
      if (paneOpen.contains(key)) ...[
        if (v.path case final p?)
          paneField(Icons.folder_outlined, libL10n.path, p, mono: true, indent: true),
        if (disk)
          paneField(
            Icons.view_in_ar_outlined,
            l10n.virtVolUsers,
            used ? usersText : l10n.unused,
            indent: true,
          ),
        if (v.backing case final b?)
          paneField(Icons.link, l10n.virtBackingFile, b, mono: true, indent: true),
        if (disk && v.capacity != null)
          paneMeter(
            Icons.pie_chart_outline,
            l10n.virtVolAllocated,
            '${(v.allocation ?? 0).bytes2Str} / ${v.capacity!.bytes2Str}',
            v.allocation == null || v.capacity == 0
                ? null
                : v.allocation! / v.capacity!,
            note: v.format,
            indent: true,
          ),
        if (disk &&
            caps.volumeResize &&
            v.capacity != null &&
            virtVolumeResizable(pool, poolIsPve ? VirtHostKind.pve : VirtHostKind.libvirt))
          ..._resizeRows(pool, v, users, vs, locked),
        if (caps.storageEdit || iso) ..._useRows(pool, v, host, users, vs, iso: iso, disk: disk, locked: locked),
        paneActions(indent: true, [
          if (disk && caps.volumeClone)
            VirtPaneAction(
              libL10n.clone,
              key: 'pool:vol:${v.name}:clone',
              icon: Icons.content_copy,
              onTap: locked || users.any((u) => _running(host, u))
                  ? null
                  : () => unawaited(_clone(pool, v)),
            ),
          if (caps.storageEdit)
            VirtPaneAction(
              libL10n.delete,
              key: 'pool:vol:${v.name}:delete',
              icon: Icons.delete_outline,
              danger: true,
              onTap: locked || used
                  ? null
                  : () => unawaited(_deleteVolume(pool, v)),
            ),
        ]),
        if (users.isNotEmpty && caps.storageEdit)
          paneText(l10n.virtVolInUse, indent: true)
        else if (v.backs.isNotEmpty && caps.storageEdit)
          paneText(l10n.virtVolIsBase, indent: true),
      ],
    ];
  }

  bool _running(VirtHostState host, VirtGuestRef u) =>
      virtGuestOf(host.guests, u)?.state.isActive ?? true;

  List<Widget> _resizeRows(
    VirtStoragePool pool,
    VirtVolume v,
    List<VirtGuestRef> users,
    _PoolVolumesState vs,
    bool locked,
  ) {
    final size = v.capacity!;
    final draft = vs.grow[v.id];
    final grown = draft != null && draft > size ? draft : null;
    const step = 8 << 30;
    if (users.isNotEmpty) return [paneText(l10n.virtVolGrowFromGuest, indent: true)];
    return [
      paneStep(
        Icons.straighten,
        libL10n.capacity,
        (grown ?? size).bytes2Str,
        key: 'vol:${v.name}:size',
        indent: true,
        onDec: grown == null
            ? null
            : () {
                if (grown - step <= size) {
                  _volNotifier.clearGrow(v.id);
                } else {
                  _volNotifier.setGrow(v.id, grown - step);
                }
              },
        onInc: () => _volNotifier.setGrow(v.id, (grown ?? size) + step),
      ),
      if (grown != null)
        paneActions(indent: true, [
          VirtPaneAction(
            libL10n.cancel,
            icon: Icons.close,
            onTap: () => _volNotifier.clearGrow(v.id),
          ),
          VirtPaneAction(
            l10n.virtHwGrow,
            key: 'pool:vol:${v.name}:grow',
            primary: true,
            onTap: locked
                ? null
                : () async {
                    if (await managePool(VirtVolumeResize(pool, v, bytes: grown)) &&
                        mounted &&
                        ref.read(_poolVolumesProvider(_volStateKey)).grow[v.id] ==
                            grown) {
                      _volNotifier.clearGrow(v.id);
                    }
                  },
          ),
        ]),
    ];
  }

  /// A volume given to a guest: a disk attached, an ISO inserted into its
  /// CD-ROM drive — both through the guest's hardware, as its Hardware view
  /// makes them.
  List<Widget> _useRows(
    VirtStoragePool pool,
    VirtVolume v,
    VirtHostState host,
    List<VirtGuestRef> users,
    _PoolVolumesState vs, {
    required bool iso,
    required bool disk,
    required bool locked,
  }) {
    // A disk is attached only where nothing owns it — the same check
    // `virtHwIssue` makes. A PVE volume whose VMID has no guest is left over
    // ([poolVolumeUsers] drops it) but still that VMID's: a guest created with
    // it later would free the volume with itself.
    // A base image is not attached either: a guest writing to it would
    // corrupt every volume made on it.
    if (!iso && !(disk && !v.inUse)) return const [];
    final guests = [
      for (final g in host.guests)
        if (g.kind == VirtGuestKind.qemu &&
            !g.template &&
            (pool.node == null || g.node == pool.node))
          g,
    ];
    if (guests.isEmpty) return const [];
    final owner = poolIsPve ? virtPveVolumeVmid(v.name) : null;
    final picked =
        guests.firstWhereOrNull((g) => g.id == vs.target[v.id]) ??
        guests.firstWhereOrNull((g) => g.vmid != null && g.vmid == owner) ??
        guests.first;
    return [
      paneChoice([
        for (final g in guests)
          VirtPaneChoice(
            key: 'pool:vol:${v.name}:to:${g.id}',
            icon: Icons.view_in_ar_outlined,
            label: [?g.vmid?.toString(), g.name].join(' · '),
            sub: host.displayState(g).label,
            selected: g.id == picked.id,
            onTap: () => _volNotifier.setTarget(v.id, g.id),
          ),
      ], indent: true),
      if (disk) paneText(l10n.virtVolAttachNote, indent: true),
      paneActions(indent: true, [
        VirtPaneAction(
          iso ? l10n.virtVolInsert : l10n.virtVolAttach,
          key: 'pool:vol:${v.name}:${iso ? 'insert' : 'attach'}',
          primary: true,
          onTap: locked ? null : () => unawaited(_use(pool, v, picked, iso: iso)),
        ),
      ]),
    ];
  }

  Future<void> _createVolume(VirtVolumeCreate change) async {
    if (!await managePool(change) || !mounted) return;
    _volNotifier.setAdding(false);
    // The new volume, open, as the design has it.
    final file = poolIsPve
        ? virtVolumeFileName(change.pool, change.name, change.format)
        : change.name;
    try {
      final vols = await ref.read(
        virtVolumesProvider(poolServerId, change.pool.id).future,
      );
      final v = vols.firstWhereOrNull((v) => v.name == file);
      if (v != null && mounted) {
        paneOpen.add('vol:${v.id}');
        _volNotifier.bump();
      }
    } catch (_) {
      // The group shows why it cannot list.
    }
  }

  Future<void> _deleteVolume(VirtStoragePool pool, VirtVolume v) async {
    if (!await showVirtVolumeDeleteSheet(context, pool, v) || !mounted) return;
    await managePool(VirtVolumeDelete(pool, v));
  }

  Future<void> _clone(VirtStoragePool pool, VirtVolume v) async {
    final vols = ref.read(virtVolumesProvider(poolServerId, pool.id)).value ?? const [];
    final dot = v.name.lastIndexOf('.');
    final stem = dot > 0 ? v.name.substring(0, dot) : v.name;
    final ext = dot > 0 ? v.name.substring(dot) : '';
    var name = '$stem-clone$ext';
    for (var i = 2; vols.any((x) => x.name == name); i++) {
      name = '$stem-clone-$i$ext';
    }
    await managePool(VirtVolumeClone(pool, v, name: name));
  }

  /// Through the guest's hardware: read, checked as its Hardware view checks
  /// it, sent with the revision it was read at.
  Future<void> _use(
    VirtStoragePool pool,
    VirtVolume v,
    VirtGuest guest, {
    required bool iso,
  }) async {
    _volNotifier.addWorking(v.id);
    try {
      final hostKind = ref.read(virtHostProvider(poolServerId)).kind;
      final notifier = poolNotifier;
      final hwProvider = virtHardwareProvider(poolServerId, guest.id);
      final hw = await ref.refresh(hwProvider.future);
      if (!mounted) return;
      final VirtHwChange change;
      if (iso) {
        final drive = hw.disks.firstWhereOrNull(
          (d) => d.kind == VirtHwDiskKind.cdrom && !d.cloudInit,
        );
        if (drive == null) {
          Toast.warn(l10n.virtVolNoCdrom(guest.name));
          return;
        }
        change = VirtHwSetMedia(key: drive.key, media: (pool: pool, volume: v));
      } else {
        // PVE names a volume's owner by its VMID: the guest's own detached
        // volume is its to attach, not one in use (`sbm_virt` says the same).
        final own = v.copyWith(users: [for (final u in v.users) if (u.guestId != guest.id) u]);
        change = VirtHwAttachVolume(storage: pool, volume: own);
      }
      final issue = virtHwIssue(hw, change, host: hostKind);
      if (issue == VirtHwIssue.volumeInUse) {
        Toast.warn(l10n.virtVolInUse);
        return;
      }
      final outcome = await notifier.changeHardware(guest.id, hw, change);
      if (!mounted) return;
      if (outcome.liveError case final e?) {
        Toast.info(l10n.virtHwAppliesOnRestart, body: e);
      } else {
        Toast.success(
          iso ? l10n.virtVolInserted(guest.name) : l10n.virtVolAttached(guest.name),
        );
      }
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization attach');
    } finally {
      if (mounted) _volNotifier.removeWorking(v.id);
    }
  }
}

/// The file name of [path], for a list of volumes made on a base image.
String _basename(String path) => path.split('/').last;
