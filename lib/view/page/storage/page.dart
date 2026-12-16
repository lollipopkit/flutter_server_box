import 'dart:async';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/admin/storage_manager.dart';
import 'package:server_box/data/admin/user_manager.dart';
import 'package:server_box/data/model/admin/storage.dart';
import 'package:server_box/data/model/admin/sudo_error.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/provider/server/agent_poll.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/storage/helpers.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

const _unset = Object();

enum _StorageTab { disks, raid, zfs }

final class _StoragePageStateData {
  const _StoragePageStateData({
    this.view,
    this.health = const [],
    this.tab = _StorageTab.disks,
    this.busy = false,
    this.isRoot = false,
    this.healthTried = false,
    this.healthLocked = false,
    this.failure,
  });

  final StorageView? view;
  final List<DiskHealth> health;
  final _StorageTab tab;
  final bool busy;
  final bool isRoot;
  final bool healthTried;
  final bool healthLocked;
  final String? failure;

  bool has(String tool) => view?.tools.contains(tool) ?? false;

  _StoragePageStateData copyWith({
    Object? view = _unset,
    List<DiskHealth>? health,
    _StorageTab? tab,
    bool? busy,
    bool? isRoot,
    bool? healthTried,
    bool? healthLocked,
    Object? failure = _unset,
  }) {
    return _StoragePageStateData(
      view: identical(view, _unset) ? this.view : view as StorageView?,
      health: health ?? this.health,
      tab: tab ?? this.tab,
      busy: busy ?? this.busy,
      isRoot: isRoot ?? this.isRoot,
      healthTried: healthTried ?? this.healthTried,
      healthLocked: healthLocked ?? this.healthLocked,
      failure: identical(failure, _unset) ? this.failure : failure as String?,
    );
  }
}

final _storagePageProvider = NotifierProvider.autoDispose
    .family<_StoragePageNotifier, _StoragePageStateData, Object>(
      _StoragePageNotifier.new,
    );

final class _StoragePageNotifier extends Notifier<_StoragePageStateData> {
  _StoragePageNotifier(Object _);

  @override
  _StoragePageStateData build() => const _StoragePageStateData();

  void setTab(_StorageTab tab) => state = state.copyWith(tab: tab);

  void setBusy(bool value) {
    if (!ref.mounted || state.busy == value) return;
    state = state.copyWith(busy: value);
  }

  void beginRefresh() => state = state.copyWith(busy: true, failure: null);

  void setView(StorageView view, {required bool isRoot}) =>
      state = state.copyWith(view: view, isRoot: isRoot);

  void setFailure(String message) => state = state.copyWith(failure: message);

  void setIsRoot(bool value) => state = state.copyWith(isRoot: value);

  void markHealthTried() => state = state.copyWith(healthTried: true);

  void setHealth(List<DiskHealth> health) =>
      state = state.copyWith(health: health, healthLocked: false);

  void setHealthLocked() => state = state.copyWith(healthLocked: true);
}

final class _FormatFormState {
  const _FormatFormState({required this.fs, this.encrypt = false});

  final String fs;
  final bool encrypt;

  _FormatFormState copyWith({String? fs, bool? encrypt}) =>
      _FormatFormState(fs: fs ?? this.fs, encrypt: encrypt ?? this.encrypt);
}

final _formatFormProvider = NotifierProvider.autoDispose
    .family<_FormatFormNotifier, _FormatFormState, (Object, String)>(
      _FormatFormNotifier.new,
    );

final class _FormatFormNotifier extends Notifier<_FormatFormState> {
  _FormatFormNotifier(this._arg);

  final (Object, String) _arg;

  @override
  _FormatFormState build() => _FormatFormState(fs: _arg.$2);

  void setFs(String value) => state = state.copyWith(fs: value);

  void setEncrypt(bool value) => state = state.copyWith(encrypt: value);
}

final class _MountFormState {
  const _MountFormState({this.persist = true, this.own = true});

  final bool persist;
  final bool own;

  _MountFormState copyWith({bool? persist, bool? own}) =>
      _MountFormState(persist: persist ?? this.persist, own: own ?? this.own);
}

final _mountFormProvider = NotifierProvider.autoDispose
    .family<_MountFormNotifier, _MountFormState, Object>(
      _MountFormNotifier.new,
    );

final class _MountFormNotifier extends Notifier<_MountFormState> {
  _MountFormNotifier(Object _);

  @override
  _MountFormState build() => const _MountFormState();

  void setPersist(bool value) => state = state.copyWith(persist: value);

  void setOwn(bool value) => state = state.copyWith(own: value);
}

final class _CreateDraftFormState {
  const _CreateDraftFormState({
    required this.layout,
    this.selected = const <String>{},
  });

  final String layout;
  final Set<String> selected;

  _CreateDraftFormState copyWith({String? layout, Set<String>? selected}) =>
      _CreateDraftFormState(
        layout: layout ?? this.layout,
        selected: selected ?? this.selected,
      );
}

final _createDraftFormProvider = NotifierProvider.autoDispose
    .family<_CreateDraftFormNotifier, _CreateDraftFormState, (Object, String)>(
      _CreateDraftFormNotifier.new,
    );

final class _CreateDraftFormNotifier extends Notifier<_CreateDraftFormState> {
  _CreateDraftFormNotifier(this._arg);

  final (Object, String) _arg;

  @override
  _CreateDraftFormState build() => _CreateDraftFormState(layout: _arg.$2);

  void setLayout(String value) => state = state.copyWith(layout: value);

  void setSelected(String path, bool on) {
    final next = {...state.selected};
    if (on) {
      next.add(path);
    } else {
      next.remove(path);
    }
    state = state.copyWith(selected: Set<String>.unmodifiable(next));
  }
}

final class StoragePage extends ConsumerStatefulWidget {
  const StoragePage({super.key, required this.args});

  final SpiRequiredArgs args;

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: StoragePage.new,
    path: '/storage',
  );

  @override
  ConsumerState<StoragePage> createState() => _StoragePageState();
}

final class _StoragePageState extends ConsumerState<StoragePage> {
  final _stateKey = Object();
  late final _provider = serverProvider(widget.args.spi.id);
  Timer? _poll;
  Timer? _healthPoll;
  Future<void> _rootLookup = Future<void>.value();
  String? _rejectedQuietPassword;

  _StoragePageNotifier get _uiNotifier =>
      ref.read(_storagePageProvider(_stateKey).notifier);

  _StoragePageStateData get _ui => ref.read(_storagePageProvider(_stateKey));

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _healthPoll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_storagePageProvider(_stateKey));
    final linux = ref.watch(
      _provider.select((state) => state.status.system == SystemType.linux),
    );
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: l10n.storageTitle, down: widget.args.spi.name),
        actions: [
          if (isDesktop)
            Btn.icon(
              text: libL10n.refresh,
              icon: Icon(
                Icons.refresh,
                size: 18,
                color: ui.busy ? Theme.of(context).disabledColor : null,
              ),
              onTap: ui.busy ? null : _refresh,
            ),
        ],
      ),
      body: !linux
          ? PageIssueView(
              title: libL10n.unsupported,
              explain: l10n.storageLinuxOnly,
              icon: Icons.not_interested,
              onRetry: _refresh,
            )
          : RefreshIndicator(onRefresh: _refresh, child: _body(ui)),
      floatingActionButton: ui.tab == _StorageTab.raid && ui.has('mdadm')
          ? FloatingActionButton(
              tooltip: l10n.storageCreateRaid,
              onPressed: ui.busy ? null : _createRaid,
              child: const Icon(Icons.add),
            )
          : ui.tab == _StorageTab.zfs && ui.has('zpool')
          ? FloatingActionButton(
              tooltip: l10n.storageCreatePool,
              onPressed: ui.busy ? null : _createPool,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

extension on _StoragePageState {
  Widget _body(_StoragePageStateData ui) {
    if (ui.failure case final failure?) {
      return PullableIssueView(title: libL10n.fail, detail: failure, onRetry: _refresh);
    }
    final view = ui.view;
    if (view == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [SizedBox(height: 280, child: UIs.centerLoading)],
      );
    }
    final disks = storageDisks(view);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 13, 13),
            child: SegmentedTabs<_StorageTab>(
              expand: true,
              segments: [
                SegmentedTab(value: _StorageTab.disks, label: l10n.storageDisks),
                SegmentedTab(value: _StorageTab.raid, label: l10n.storageRaid),
                SegmentedTab(value: _StorageTab.zfs, label: l10n.storagePools),
              ],
              selected: ui.tab,
              onSelected: _uiNotifier.setTab,
            ),
          ),
        ),
        if (ui.busy) const SliverToBoxAdapter(child: LinearProgressIndicator()),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(13, 0, 13, 90),
          sliver: SliverList.list(
            children: switch (ui.tab) {
              _StorageTab.disks => [
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Text(l10n.storageDisks, style: UIs.text11Grey),
                      const Spacer(),
                      Btn.row(
                        mainAxisSize: MainAxisSize.min,
                        onTap: ui.busy ? null : () => _readHealth(),
                        icon: Icon(
                          ui.healthLocked
                              ? Icons.lock_outline
                              : Icons.health_and_safety,
                          size: 17,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        text: l10n.storageHealthRead,
                        textStyle: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (disks.isEmpty)
                  _empty(Icons.storage, l10n.storageNoDisks)
                else
                  for (final disk in disks) _diskCard(ui, view, disk),
              ],
              _StorageTab.raid => [
                if (!ui.has('mdadm')) _notice(l10n.storageNoMdadm),
                if (view.arrays.isEmpty)
                  _empty(Icons.view_in_ar, l10n.storageNoArrays)
                else
                  for (final array in view.arrays) _raidCard(ui, view, array),
              ],
              _StorageTab.zfs => [
                if (!ui.has('zpool')) _notice(l10n.storageNoZfs),
                if (view.pools.isEmpty)
                  _empty(Icons.storage, l10n.storageNoPools)
                else
                  for (final pool in view.pools) _poolCard(ui, view, pool),
              ],
            },
          ),
        ),
      ],
    );
  }

  Widget _diskCard(_StoragePageStateData ui, StorageView view, BlockDevice disk) {
    final health = ui.health.firstWhereOrNull((h) => h.device == disk.path);
    final busy = view.busy[disk.path];
    final volumes = storageVolumes(disk);
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text('${disk.model ?? disk.name} · ${_bytes(disk.size)}'),
            subtitle: Text(
              [
                disk.path,
                disk.transport?.toUpperCase(),
                disk.rotational ? 'HDD' : 'SSD',
                disk.serial,
              ].whereType<String>().join(' · '),
            ),
            trailing: Wrap(
              spacing: 4,
              children: [
                if (busy != null) _badge(_busyText(busy)),
                if (health != null)
                  _badge(_healthText(health), verdict: health.verdict),
              ],
            ),
          ),
          for (final volume in volumes) _volume(ui, view, volume, disk),
          if (health != null && health.supported)
            ListTile(
              dense: true,
              title: Text(_healthFacts(health), style: UIs.text12Grey),
              subtitle: health.lastTest == null
                  ? null
                  : Text(_testText(health.lastTest!), style: UIs.text11Grey),
              trailing: Btn.icon(
                text: l10n.storageDetails,
                icon: const Icon(Icons.monitor_heart_outlined, size: 19),
                onTap: () => _showHealth(health),
              ),
            ),
          if (health?.supported == true || (busy == null && ui.has('sfdisk')))
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 0, 13, 9),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 5,
                children: [
                  if (health?.supported == true)
                    Btn.text(
                      onTap: ui.busy || health!.testing != null
                          ? null
                          : () => _runAction(
                              StorageAction.smartTest(
                                device: disk.path,
                                long: false,
                              ),
                              l10n.storageSmartTest,
                              l10n.storageSmartTestBody(disk.path),
                            ),
                      text: l10n.storageSmartTest,
                    ),
                  if (busy == null && ui.has('sfdisk'))
                    Btn.text(
                      onTap: ui.busy
                          ? null
                          : () => _runAction(
                              StorageAction.partition(device: disk.path),
                              l10n.storageInitialize,
                              l10n.storageInitializeBody(disk.path),
                              confirmWord: disk.path,
                            ),
                      text: l10n.storageInitialize,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _volume(
    _StoragePageStateData ui,
    StorageView view,
    BlockDevice volume,
    BlockDevice disk,
  ) {
    final opened = volume.fstype == 'crypto_LUKS'
        ? volume.children.firstWhereOrNull((d) => d.kind == 'crypt')
        : null;
    final mounted = volume.mounted;
    final busy = view.busy[volume.path];
    final facts = volume.fstype == 'crypto_LUKS'
        ? [l10n.storageEncrypted, if (opened == null) l10n.storageLocked]
        : [
            volume.fstype,
            volume.label,
            if (mounted) volume.mountpoints.join(', '),
          ].whereType<String>().toList();
    final row = ListTile(
      dense: true,
      title: Text(volume.path, style: const TextStyle(fontFamily: 'monospace')),
      subtitle: Text(facts.isEmpty ? l10n.storageNoFilesystem : facts.join(' · ')),
      trailing: Wrap(
        spacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (view.system.contains(volume.path) || busy == 'systemPartition')
            _badge(l10n.storageBusySystem)
          else if (busy != null)
            _badge(_busyText(busy)),
          if (opened != null)
            _iconAction(
              tooltip: l10n.storageLock,
              icon: Icons.lock_outline,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.lock(device: volume.path),
                      l10n.storageLock,
                      l10n.storageLockBody(volume.path),
                    ),
            )
          else if (volume.fstype == 'crypto_LUKS' && ui.has('cryptsetup'))
            _iconAction(
              tooltip: l10n.storageUnlock,
              icon: Icons.lock_open,
              onTap: ui.busy ? null : () => _unlock(volume),
            ),
          if (view.growablePartitions.contains(volume.path) && ui.has('sfdisk'))
            _iconAction(
              tooltip: l10n.storageGrowPartition,
              icon: Icons.open_in_full,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.growPartition(device: volume.path),
                      l10n.storageGrowPartition,
                      l10n.storageGrowPartitionBody(volume.path),
                    ),
            ),
          if (volume.mountpoints.isNotEmpty &&
              mounted &&
              !view.system.contains(volume.path) &&
              busy != 'systemPartition')
            _iconAction(
              tooltip: l10n.storageUnmount,
              icon: Icons.eject,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.unmount(mountpoint: volume.mountpoints.first),
                      l10n.storageUnmount,
                      l10n.storageUnmountBody(volume.mountpoints.first),
                    ),
            )
          else if (busy == null && volume.mountable)
            _iconAction(
              tooltip: l10n.storageMount,
              icon: Icons.folder_open,
              onTap: ui.busy ? null : () => _mount(volume),
            ),
          if (volume.expandable)
            _iconAction(
              tooltip: l10n.storageExpand,
              icon: Icons.expand,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.expandFilesystem(device: volume.path),
                      l10n.storageExpand,
                      l10n.storageExpandBody(volume.path),
                    ),
            ),
          if (busy == null)
            _iconAction(
              tooltip: l10n.storageFormat,
              icon: Icons.delete_sweep_outlined,
              onTap: ui.busy ? null : () => _format(volume),
            ),
        ],
      ),
    );
    return Column(
      children: [
        row,
        if (opened != null) _volume(ui, view, opened, disk),
        Divider(height: 1, color: Hairline.color(context)),
      ],
    );
  }

  Widget _raidCard(_StoragePageStateData ui, StorageView view, MdArray array) {
    final degraded = array.degraded;
    final isActive =
        array.state == 'active' || array.state.startsWith('active ');
    final device = storageArrayDevice(view, array.name);
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text('/dev/${array.name} · ${array.level ?? array.state}'),
            subtitle: Text('${l10n.storageState}: ${array.state}'),
            trailing: _badge(
              !isActive
                  ? array.state
                  : degraded
                  ? l10n.storageDegraded
                  : l10n.storageHealthy,
              verdict: !isActive
                  ? HealthVerdict.failing
                  : degraded
                  ? HealthVerdict.wearing
                  : HealthVerdict.healthy,
            ),
          ),
          if (device != null) _volume(ui, view, device, device),
          if (array.sync_ != null)
            ListTile(
              dense: true,
              title: Text(l10n.storageSync(array.sync_!.action)),
              subtitle: LinearProgressIndicator(
                value: array.sync_!.permille / 1000,
              ),
              trailing: Text('${(array.sync_!.permille / 10).toStringAsFixed(1)}%'),
            ),
          for (final member in array.members)
            ListTile(
              dense: true,
              title: Text('/dev/${member.name}'),
              subtitle: Text(
                member.faulty
                    ? l10n.storageFaulty
                    : member.spare
                    ? l10n.storageSpare
                    : l10n.storageActive,
              ),
              trailing: _iconAction(
                tooltip: l10n.storageRemoveMember,
                icon: Icons.remove_circle_outline,
                onTap: ui.busy
                    ? null
                    : () => _runAction(
                        StorageAction.removeFromRaid(array: array.name, device: '/dev/${member.name}'),
                        l10n.storageRemoveMember,
                        l10n.storageRemoveMemberBody(
                          array.name,
                          '/dev/${member.name}',
                        ),
                        confirmWord: storageShortName('/dev/${member.name}'),
                      ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                Btn.text(
                  onTap: ui.busy
                      ? null
                      : () => _runAction(
                          StorageAction.deleteRaid(array: array.name),
                          l10n.storageDeleteRaid,
                          l10n.storageDeleteRaidBody(array.name),
                          confirmWord: array.name,
                        ),
                  text: l10n.storageDeleteRaid,
                ),
                if (array.growable)
                  Btn.text(
                    onTap: ui.busy ? null : () => _pickDevice(array, grow: true),
                    text: l10n.storageGrowRaid,
                  ),
                Btn.row(
                  mainAxisSize: MainAxisSize.min,
                  onTap: ui.busy ? null : () => _pickDevice(array),
                  icon: Icon(
                    Icons.add,
                    size: 17,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  text: l10n.storageAddMember,
                  textStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _poolCard(_StoragePageStateData ui, StorageView view, Pool pool) {
    return CardX(
      margin: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text('${pool.name} · ${_bytes(pool.size)}'),
            subtitle: Text(
              '${l10n.storageUsage(_bytes(pool.size), _bytes(pool.allocated))} · ${l10n.storageFree(_bytes(pool.free))}',
            ),
            trailing: _badge(
              pool.health,
              verdict: switch (pool.health.toUpperCase()) {
                'ONLINE' => HealthVerdict.healthy,
                'DEGRADED' => HealthVerdict.wearing,
                'FAULTED' || 'UNAVAIL' => HealthVerdict.failing,
                _ => null,
              },
            ),
          ),
          if (pool.scan case final scan?)
            ListTile(dense: true, title: Text(l10n.storageScan), subtitle: Text(scan)),
          for (final (index, vdev) in pool.vdevs.indexed)
            _poolDevice(ui, pool, vdev, index),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                Btn.text(
                  onTap: ui.busy
                      ? null
                      : () => _runAction(
                          StorageAction.destroyPool(name: pool.name),
                          l10n.storageDestroyPool,
                          l10n.storageDestroyPoolBody(pool.name),
                          confirmWord: pool.name,
                        ),
                  text: l10n.storageDestroyPool,
                ),
                Btn.text(
                  onTap: ui.busy ? null : () => _pickPoolDevice(pool),
                  text: l10n.storageAddSpare,
                ),
                Btn.text(
                  onTap: ui.busy ? null : () => _createPoolVdev(pool),
                  text: l10n.storageAddToPool,
                ),
                Btn.row(
                  mainAxisSize: MainAxisSize.min,
                  onTap: ui.busy
                      ? null
                      : () => _runAction(
                          StorageAction.scrubPool(name: pool.name),
                          l10n.storageScrub,
                          l10n.storageScrubBody(pool.name),
                        ),
                  icon: Icon(
                    Icons.cleaning_services,
                    size: 17,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  text: l10n.storageScrub,
                  textStyle: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _poolDevice(
    _StoragePageStateData ui,
    Pool pool,
    Vdev device,
    int index,
  ) {
    final can = pool.vdevs[index].actions;
    final title = '${'  ' * (device.depth + (device.section == null ? 0 : 1))}${device.name}';
    return ListTile(
      dense: true,
      title: Text(title, style: const TextStyle(fontFamily: 'monospace')),
      subtitle: Text(
        [device.section, device.state, if (device.errors > BigInt.zero) l10n.storageErrors(device.errors.toInt())]
            .whereType<String>()
            .join(' · '),
      ),
      trailing: Wrap(
        spacing: 0,
        children: [
          if (can.online)
            _iconAction(
              tooltip: l10n.storageOnline,
              icon: Icons.link,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.onlineInPool(name: pool.name, device: device.name),
                      l10n.storageOnline,
                      l10n.storageOnlineBody(device.name, pool.name),
                    ),
            ),
          if (can.replace)
            _iconAction(
              tooltip: l10n.storageReplace,
              icon: Icons.swap_horiz,
              onTap: ui.busy
                  ? null
                  : () => _pickReplacement(pool, device.name),
            ),
          if (can.attach)
            _iconAction(
              tooltip: l10n.storageAttach,
              icon: Icons.call_merge,
              onTap: ui.busy
                  ? null
                  : () => _pickAttach(pool, device.name),
            ),
          if (can.remove)
            _iconAction(
              tooltip: l10n.storageRemoveDevice,
              icon: Icons.remove_circle_outline,
              onTap: ui.busy
                  ? null
                  : () => _runAction(
                      StorageAction.removeFromPool(name: pool.name, device: device.name),
                      l10n.storageRemoveDevice,
                      l10n.storageRemoveDeviceBody(device.name, pool.name),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _iconAction({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
  }) => Btn.icon(
    text: tooltip,
    icon: Icon(
      icon,
      size: 19,
      color: onTap == null ? Theme.of(context).disabledColor : null,
    ),
    onTap: onTap,
  );

  Widget _badge(String text, {HealthVerdict? verdict}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final (Color bg, Color fg) = switch (verdict) {
      HealthVerdict.healthy => (
        Colors.green.withValues(alpha: isDark ? 0.22 : 0.14),
        isDark ? Colors.green.shade300 : Colors.green.shade800,
      ),
      HealthVerdict.wearing => (
        Colors.orange.withValues(alpha: isDark ? 0.22 : 0.14),
        isDark ? Colors.orange.shade300 : Colors.orange.shade800,
      ),
      HealthVerdict.failing => (
        theme.colorScheme.errorContainer,
        theme.colorScheme.onErrorContainer,
      ),
      _ => (
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.onSurfaceVariant,
      ),
    };
    return TagChip(text: text, color: bg, textColor: fg);
  }

  Widget _notice(String text) => CardX(
    margin: const EdgeInsets.only(bottom: 11),
    child: ListTile(leading: const Icon(Icons.info_outline), title: Text(text)),
  );

  Widget _empty(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 70),
    child: Column(
      children: [Icon(icon, size: 45, color: UIs.textGrey.color), Text(text)],
    ),
  );

  String _bytes(BigInt bytes) => ReadingFmt.size(bytes.toDouble());

  String _busyText(String code) => switch (code) {
    'mounted' => l10n.storageBusyMounted,
    'swap' => l10n.storageBusySwap,
    'raidMember' => l10n.storageBusyRaid,
    'poolMember' => l10n.storageBusyPool,
    'lvmMember' || 'holdsVolume' => l10n.storageBusyVolume,
    'readOnly' => l10n.storageBusyReadOnly,
    'systemPartition' => l10n.storageBusySystem,
    _ => code,
  };

  String _healthText(DiskHealth health) => switch (health.verdict) {
    HealthVerdict.asleep => l10n.storageHealthAsleep,
    HealthVerdict.unsupported => l10n.storageHealthUnsupported,
    HealthVerdict.failing => l10n.storageHealthFailing,
    HealthVerdict.wearing => l10n.storageHealthWearing,
    HealthVerdict.healthy => l10n.storageHealthy,
  };

  String _healthFacts(DiskHealth health) => [
    if (health.testing != null) l10n.storageTesting(health.testing!),
    if (health.temperature != null) l10n.storageTemperature(health.temperature!),
    if (health.powerOnHours != null) l10n.storagePowerOn(health.powerOnHours!),
    if (health.badSectors != null && health.badSectors! > 0)
      l10n.storageBadSectors(health.badSectors!),
  ].join(' · ');

  String _testText(SelfTest test) => [
    test.long ? l10n.storageTestLong : l10n.storageTestShort,
    switch (test.outcome) {
      'passed' => l10n.storageTestPassed,
      'failed' => l10n.storageTestFailed,
      _ => l10n.storageTestAborted,
    },
    if (test.hours != null) l10n.storageAtHours(test.hours!),
  ].join(' · ');

  Future<CommandExec> _exec() => ref.read(_provider.notifier).ensureExec();

  Future<void> _refresh() async {
    if (!mounted || _ui.busy) return;
    _uiNotifier.beginRefresh();
    try {
      final exec = await _exec();
      final next = await StorageManager.view(exec);
      if (!mounted) return;
      _uiNotifier.setView(
        next,
        isRoot: SpiRouteQuery.isRootUserOf(widget.args.spi),
      );
      _rootLookup = _resolveRoot(exec);
      _syncPoll();
      _syncHealthPoll();
      if (!_ui.healthTried && next.tools.contains('smartctl')) {
        _uiNotifier.markHealthTried();
        unawaited(_readHealth(quiet: true));
      }
    } catch (e, s) {
      Loggers.app.warning('Read storage on ${widget.args.spi.id}', e, s);
      if (mounted) _uiNotifier.setFailure('$e');
    } finally {
      if (mounted) _uiNotifier.setBusy(false);
    }
  }

  Future<void> _resolveRoot(CommandExec exec) async {
    try {
      final currentUser = (await UserManager.list(exec)).currentUser;
      if (mounted && currentUser == 'root' && !_ui.isRoot) {
        _uiNotifier.setIsRoot(true);
      }
    } catch (_) {
      // Root status from the configured connection remains the fallback.
    }
  }

  void _syncHealthPoll() {
    _healthPoll?.cancel();
    final ui = _ui;
    if (ui.healthLocked || !ui.health.any((item) => item.testing != null)) {
      _healthPoll = null;
      return;
    }
    _healthPoll = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!isAppForeground()) return;
      unawaited(_readHealth(quiet: true));
    });
  }

  void _syncPoll() {
    final view = _ui.view;
    final active = view != null &&
        (view.arrays.any((array) => array.sync_ != null) ||
            view.pools.any((pool) => pool.scanning));
    _poll?.cancel();
    _poll = active
        ? Timer.periodic(const Duration(seconds: 3), (_) {
            if (!isAppForeground()) return;
            unawaited(_refresh());
          })
        : null;
  }

  Future<void> _readHealth({bool quiet = false}) async {
    if (!mounted || _ui.view == null) return;
    try {
      await _rootLookup;
      if (!mounted) return;
      if (quiet) {
        final isRoot = _ui.isRoot;
        final exec = await _exec();
        List<DiskHealth> result;
        try {
          result = await StorageManager.health(exec, isRoot: isRoot);
        } on SudoRejected {
          final pwd = SudoPassword.known(widget.args.spi.id);
          if (pwd == null || pwd == _rejectedQuietPassword) rethrow;
          try {
            result = await StorageManager.health(
              exec,
              isRoot: isRoot,
              password: pwd,
            );
          } on SudoRejected {
            _rejectedQuietPassword = pwd;
            SudoPassword.forget(widget.args.spi.id, onlyIf: pwd);
            rethrow;
          }
        }
        if (mounted) {
          _rejectedQuietPassword = null;
          _uiNotifier.setHealth(result);
          _syncHealthPoll();
        }
        return;
      }
      final List<DiskHealth>? disks;
      try {
        disks = await SudoPassword.retryOnRejected(
          context,
          widget.args.spi.id,
          label: SpiRouteQuery.primarySshUserOf(widget.args.spi),
          attempt: (password) async {
            final isRoot = mounted
                ? _ui.isRoot
                : SpiRouteQuery.isRootUserOf(widget.args.spi);
            return StorageManager.health(
              await _exec(),
              isRoot: isRoot,
              password: password,
            );
          },
        );
      } on Exception catch (error) {
        if (error is! StorageFailure && error is! SudoRejected) rethrow;
        if (mounted) {
          _uiNotifier.setHealthLocked();
          _healthPoll?.cancel();
          _healthPoll = null;
          _showActionError(error);
        }
        return;
      }
      if (disks case final disks? when mounted) {
        _rejectedQuietPassword = null;
        _uiNotifier.setHealth(disks);
        _syncHealthPoll();
      }
    } catch (e, s) {
      Loggers.app.warning('Read storage health on ${widget.args.spi.id}', e, s);
      if (quiet && e is SudoRejected) {
        if (mounted) {
          _uiNotifier.setHealthLocked();
          _syncHealthPoll();
        }
      } else if (!quiet && mounted) {
        Toast.error('$e');
      }
    }
  }

  Future<void> _runAction(
    StorageAction action,
    String title,
    String body, {
    String? confirmWord,
    String? passphrase,
  }) async {
    if (_ui.busy) return;
    final confirmed = await _confirmAction(title, body, confirmWord);
    if (!confirmed || !mounted) return;
    _uiNotifier.setBusy(true);
    try {
      final bool? done;
      try {
        done = await SudoPassword.retryOnRejected(
          context,
          widget.args.spi.id,
          label: SpiRouteQuery.primarySshUserOf(widget.args.spi),
          attempt: (password) async {
            final isRoot = mounted
                ? _ui.isRoot
                : SpiRouteQuery.isRootUserOf(widget.args.spi);
            await StorageManager.act(
              await _exec(),
              action,
              isRoot: isRoot,
              password: password,
              passphrase: passphrase,
            );
            return true;
          },
        );
      } on Exception catch (error) {
        if (error is! StorageFailure && error is! SudoRejected) rethrow;
        _showActionError(error);
        return;
      }
      if (done == null) return;
      if (mounted) Toast.success(libL10n.success);
      await _refreshAfterAction();
    } catch (e, s) {
      Loggers.app.warning('Storage action on ${widget.args.spi.id}', e, s);
      if (mounted) Toast.error('$e');
    } finally {
      if (mounted) _uiNotifier.setBusy(false);
    }
  }

  void _showActionError(Exception error) {
    final message = switch (error) {
      StorageRefused(:final refusal) => switch (refusal.error) {
        RefusalCode.inUse => l10n.storageInUse(refusal.device ?? ''),
        RefusalCode.systemMount => l10n.storageSystemMount,
        RefusalCode.notMounted => l10n.storageNotMounted,
        RefusalCode.mounted => l10n.storageMountedInside,
        RefusalCode.notFound => l10n.storageInvalidDevice,
        RefusalCode.notRemovable => l10n.storageNotRemovable,
        RefusalCode.notGrowable => l10n.storageNotGrowable,
        RefusalCode.overlapping => l10n.storageOverlapping,
      },
      StorageInvalid(:final error) => switch (error) {
        StorageError.invalidDevice => l10n.storageInvalidDevice,
        StorageError.invalidMountpoint => l10n.storageInvalidMountpoint,
        StorageError.invalidName => l10n.storageInvalidName,
        StorageError.invalidFilesystem => l10n.storageInvalidFilesystem,
        StorageError.invalidLabel => l10n.storageInvalidLabel,
        StorageError.invalidLevel => l10n.storageInvalidLevel,
        StorageError.tooFewDevices => l10n.storageTooFewDevices,
        StorageError.keyRequired => l10n.storageKeyRequired,
        StorageError.invalidPassphrase => l10n.storageInvalidPassphrase,
      },
      _ => '$error',
    };
    Toast.error(message);
  }

  Future<void> _refreshAfterAction() async {
    if (!mounted) return;
    _uiNotifier.setBusy(false);
    await _refresh();
  }

  Future<bool> _confirmAction(
    String title,
    String body,
    String? confirmWord,
  ) async {
    final controller = TextEditingController();
    final ok = await context.showSheet<bool>(
      title: title,
      child: DisposeWith(
        notifiers: [controller],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(body),
            if (confirmWord != null) ...[
              const SizedBox(height: 8),
              Text(l10n.storageTypeToConfirm(confirmWord)),
              Input(controller: controller, autoFocus: true, suggestion: false),
            ],
          ],
        ),
      ),
      actions: confirmWord == null ? Btnx.cancelOk : Btnx.cancelRedOk,
    );
    final typed = confirmWord == null || controller.text.trim() == confirmWord;
    if (ok == true && !typed && mounted) {
      Toast.error(l10n.storageConfirmationMismatch);
    }
    return ok == true && typed;
  }

  Future<void> _format(BlockDevice device) async {
    final hasCryptsetup = _ui.has('cryptsetup');
    final options = ['ext4', 'xfs', 'btrfs']
        .where((fs) => _ui.has('mkfs.$fs'))
        .toList();
    if (options.isEmpty) return;
    final formKey = (Object(), options.first);
    final sub = ref.listenManual(_formatFormProvider(formKey), (_, _) {});
    final controllers = [
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
    ];
    try {
      final form = await context.showSheet<bool>(
        title: l10n.storageFormat,
        child: DisposeWith(
          notifiers: controllers,
          child: Consumer(
            builder: (_, sheetRef, _) {
              final state = sheetRef.watch(_formatFormProvider(formKey));
              final notifier = sheetRef.read(
                _formatFormProvider(formKey).notifier,
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.storageFormatBody(device.path)),
                  InputDropdown<String>(
                    value: state.fs,
                    items: options,
                    itemText: (option) => option,
                    label: l10n.storageFilesystem,
                    onChanged: notifier.setFs,
                  ),
                  Input(controller: controllers[0], label: l10n.storageLabel),
                  if (hasCryptsetup)
                    CheckboxListTile(
                      value: state.encrypt,
                      title: Text(l10n.storageEncrypt),
                      onChanged: (value) => notifier.setEncrypt(value ?? false),
                    ),
                  if (state.encrypt) ...[
                    Input(
                      controller: controllers[1],
                      label: l10n.storagePassphrase,
                      obscureText: true,
                      hint: l10n.storagePassphraseHint,
                    ),
                    Input(
                      controller: controllers[2],
                      label: l10n.storagePassphraseAgain,
                      obscureText: true,
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        actions: Btnx.cancelOk,
      );
      final formState = sub.read();
      final label = controllers[0].text;
      final key = controllers[1].text;
      final repeated = controllers[2].text;
      if (form != true || !mounted) return;
      if (formState.encrypt && key != repeated) {
        Toast.error(l10n.storagePassphrasesDiffer);
        return;
      }
      if (formState.encrypt && key.length < 8) {
        Toast.error(l10n.storageInvalidPassphrase);
        return;
      }
      await _runAction(
        StorageAction.format(
          device: device.path,
          fstype: formState.fs,
          label: label.trim().isEmpty ? null : label.trim(),
          encrypt: formState.encrypt,
        ),
        l10n.storageFormat,
        l10n.storageFormatBody(device.path),
        confirmWord: device.path,
        passphrase: formState.encrypt ? key : null,
      );
    } finally {
      sub.close();
    }
  }

  Future<void> _mount(BlockDevice device) async {
    final controller = TextEditingController(
      text: '/mnt/${(device.label ?? device.name).replaceAll(RegExp('[^A-Za-z0-9_.-]'), '-')}',
    );
    final formKey = Object();
    final sub = ref.listenManual(_mountFormProvider(formKey), (_, _) {});
    try {
      final ok = await context.showSheet<bool>(
        title: l10n.storageMount,
        child: DisposeWith(
          notifiers: [controller],
          child: Consumer(
            builder: (_, sheetRef, _) {
              final state = sheetRef.watch(_mountFormProvider(formKey));
              final notifier = sheetRef.read(_mountFormProvider(formKey).notifier);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(device.path),
                  Input(controller: controller, label: l10n.storageMountpoint),
                  CheckboxListTile(
                    value: state.persist,
                    title: Text(l10n.storageMountPersist),
                    onChanged: (value) => notifier.setPersist(value ?? false),
                  ),
                  CheckboxListTile(
                    value: state.own,
                    title: Text(l10n.storageMountOwn),
                    onChanged: (value) => notifier.setOwn(value ?? false),
                  ),
                ],
              );
            },
          ),
        ),
        actions: Btnx.cancelOk,
      );
      final formState = sub.read();
      final mountpoint = controller.text.trim();
      if (ok != true || !mounted) return;
      await _runAction(
        StorageAction.mount(
          device: device.path,
          mountpoint: mountpoint,
          persist: formState.persist,
          own: formState.own,
        ),
        l10n.storageMount,
        l10n.storageMountBody(device.path, mountpoint),
      );
    } finally {
      sub.close();
    }
  }

  Future<void> _unlock(BlockDevice device) async {
    final controller = TextEditingController();
    final ok = await context.showSheet<bool>(
      title: l10n.storageUnlock,
      child: DisposeWith(
        notifiers: [controller],
        child: Input(
          controller: controller,
          label: l10n.storagePassphrase,
          obscureText: true,
        ),
      ),
      actions: Btnx.cancelOk,
    );
    final passphrase = controller.text;
    if (ok != true || !mounted) return;
    await _runAction(
      StorageAction.unlock(device: device.path),
      l10n.storageUnlock,
      l10n.storageUnlockBody(device.path),
      passphrase: passphrase,
    );
  }

  Future<void> _createRaid() async {
    final view = _ui.view;
    if (view == null) return;
    final draft = await _createDraft(raid: true);
    if (draft == null || !mounted) return;
    await _runAction(
      StorageAction.createRaid(name: draft.name, level: int.parse(draft.layout), devices: draft.devices),
      l10n.storageCreateRaid,
      l10n.storageCreateRaidBody(draft.devices.join(', '), draft.layout, draft.name),
      confirmWord: draft.name,
    );
  }

  Future<void> _createPool() async {
    final draft = await _createDraft(raid: false);
    if (draft == null || !mounted) return;
    await _runAction(
      StorageAction.createPool(name: draft.name, layout: draft.layout, devices: draft.devices),
      l10n.storageCreatePool,
      l10n.storageCreatePoolBody(draft.devices.join(', '), draft.layout, draft.name),
      confirmWord: draft.name,
    );
  }

  Future<_CreateDraft?> _createDraft({
    required bool raid,
    String? poolName,
  }) async {
    final view = _ui.view;
    if (view == null) return null;
    final free = _free(view);
    final name = TextEditingController(text: raid ? view.nextMd : poolName ?? 'tank');
    final choices = raid
        ? [for (final c in view.raidLevels) (value: '${c.value}', minimum: c.minimum)]
        : [for (final c in view.poolLayouts) (value: c.value, minimum: c.minimum)];
    int minimum(String value) =>
        choices.firstWhereOrNull((choice) => choice.value == value)?.minimum ?? 1;
    final formKey = (Object(), raid ? '1' : 'mirror');
    final sub = ref.listenManual(_createDraftFormProvider(formKey), (_, _) {});
    try {
      final result = await context.showSheet<bool>(
        title: raid ? l10n.storageCreateRaid : l10n.storageCreatePool,
        child: DisposeWith(
          notifiers: [name],
          child: Consumer(
            builder: (_, sheetRef, _) {
              final state = sheetRef.watch(_createDraftFormProvider(formKey));
              final notifier = sheetRef.read(
                _createDraftFormProvider(formKey).notifier,
              );
              return SizedBox(
                width: 480,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (poolName == null)
                      Input(controller: name, label: l10n.storageName),
                    InputDropdown<String>(
                      value: state.layout,
                      items: [for (final c in choices) c.value],
                      itemText: (value) => raid ? 'RAID $value' : value,
                      label: raid ? l10n.storageLevel : l10n.storageLayout,
                      onChanged: notifier.setLayout,
                    ),
                    Text(l10n.storagePickDevices(minimum(state.layout))),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final device in free)
                            CheckboxListTile(
                              value: state.selected.contains(device.path),
                              title: Text(
                                '${device.path} · ${_bytes(device.size)}',
                              ),
                              onChanged:
                                  !state.selected.contains(device.path) &&
                                      (view.overlaps[device.path] ?? const [])
                                          .any(state.selected.contains)
                                  ? null
                                  : (value) => notifier.setSelected(
                                      device.path,
                                      value == true,
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: Btnx.cancelOk,
      );
      final formState = sub.read();
      final value = _CreateDraft(
        name.text.trim(),
        formState.layout,
        formState.selected.toList(),
      );
      if (result != true || !mounted) return null;
      if (value.devices.length < minimum(formState.layout) ||
          value.name.isEmpty) {
        Toast.error(l10n.storageTooFewDevices);
        return null;
      }
      return value;
    } finally {
      sub.close();
    }
  }

  List<BlockDevice> _free(StorageView view) => view.free.map(view.find).nonNulls.toList();

  Future<String?> _chooseDevice(String title, String message) async {
    final view = _ui.view;
    final free = view == null ? <BlockDevice>[] : _free(view);
    if (free.isEmpty) return null;
    final selected = free.first.path.vn;
    final labels = {
      for (final device in free)
        device.path: '${device.path} · ${_bytes(device.size)}',
    };
    final ok = await context.showSheet<bool>(
      title: title,
      child: DisposeWith(
        notifiers: [selected],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            selected.listenVal(
              (path) => InputDropdown<String>(
                value: path,
                items: [for (final device in free) device.path],
                itemText: (value) => labels[value] ?? value,
                onChanged: (value) => selected.value = value,
              ),
            ),
          ],
        ),
      ),
      actions: Btnx.cancelOk,
    );
    return ok == true ? selected.value : null;
  }

  Future<void> _pickDevice(MdArray array, {bool grow = false}) async {
    final path = await _chooseDevice(
      grow ? l10n.storageGrowRaid : l10n.storageAddMember,
      '/dev/${array.name}',
    );
    if (path == null || !mounted) return;
    await _runAction(
      grow
          ? StorageAction.growRaid(array: array.name, device: path)
          : StorageAction.addToRaid(array: array.name, device: path),
      grow ? l10n.storageGrowRaid : l10n.storageAddMember,
      grow
          ? l10n.storageGrowRaidBody(array.name, path)
          : l10n.storageAddMemberBody(array.name, path),
      confirmWord: path,
    );
  }

  Future<void> _pickPoolDevice(Pool pool) async {
    final path = await _chooseDevice(l10n.storageAddSpare, pool.name);
    if (path == null || !mounted) return;
    await _runAction(
      StorageAction.addSpare(name: pool.name, devices: [path]),
      l10n.storageAddSpare,
      l10n.storageAddSpareBody(path, pool.name),
      confirmWord: path,
    );
  }

  Future<void> _createPoolVdev(Pool pool) async {
    final draft = await _createDraft(raid: false, poolName: pool.name);
    if (draft == null || !mounted) return;
    await _runAction(
      StorageAction.addToPool(name: pool.name, layout: draft.layout, devices: draft.devices),
      l10n.storageAddToPool,
      l10n.storageAddToPoolBody(draft.devices.join(', '), draft.layout, pool.name),
      confirmWord: pool.name,
    );
  }

  Future<void> _pickReplacement(Pool pool, String old) async {
    final path = await _chooseDevice(l10n.storageReplace, old);
    if (path == null || !mounted) return;
    await _runAction(
      StorageAction.replaceInPool(name: pool.name, old: old, new_: path),
      l10n.storageReplace,
      l10n.storageReplaceBody(pool.name, old, path),
      confirmWord: path,
    );
  }

  Future<void> _pickAttach(Pool pool, String existing) async {
    final path = await _chooseDevice(l10n.storageAttach, existing);
    if (path == null || !mounted) return;
    await _runAction(
      StorageAction.attachToPool(name: pool.name, existing: existing, new_: path),
      l10n.storageAttach,
      l10n.storageAttachBody(existing, path),
      confirmWord: path,
    );
  }

  Future<void> _showHealth(DiskHealth health) async {
    await context.showSheet<void>(
      title: l10n.storageDetails,
      child: SizedBox(
        width: 620,
        height: MediaQuery.sizeOf(context).height * .65,
        child: ListView(
          children: [
            Text(health.device, style: UIs.text12Grey),
            Text(l10n.storageAttributes, style: UIs.text11Grey),
            for (final attribute in health.attributes)
              ListTile(
                dense: true,
                title: Text('${attribute.id ?? ''} ${attribute.name}'),
                subtitle: Text(
                  '${l10n.storageAttrValue}: ${attribute.value ?? '–'} · ${l10n.storageAttrWorst}: ${attribute.worst ?? '–'} · ${l10n.storageAttrThresh}: ${attribute.thresh ?? '–'}',
                ),
                trailing: Text(attribute.raw),
              ),
            if (health.attributes.isEmpty) ListTile(title: Text(l10n.storageNothingToShow)),
            Text(l10n.storageSelfTests, style: UIs.text11Grey),
            for (final test in health.tests) ListTile(dense: true, title: Text(_testText(test))),
            if (health.tests.isEmpty) ListTile(title: Text(l10n.storageNothingToShow)),
          ],
        ),
      ),
      actions: [
        Btn.text(
          text: l10n.storageLongTest,
          onTap: () {
            context.popSheet();
            unawaited(_runAction(
              StorageAction.smartTest(device: health.device, long: true),
              l10n.storageLongTest,
              l10n.storageSmartLongTestBody(health.device),
            ));
          },
        ),
        Btn.text(text: libL10n.ok, onTap: context.popSheet),
      ],
    );
  }
}

final class _CreateDraft {
  const _CreateDraft(this.name, this.layout, this.devices);
  final String name;
  final String layout;
  final List<String> devices;
}
