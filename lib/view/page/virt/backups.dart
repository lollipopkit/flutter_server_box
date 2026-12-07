import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_backup.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/backup_jobs.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// A guest's backups — the design's Backup view (PVE): the scheduled jobs
/// that take it (the Plan group, "Datacenter → Backup"), and its backups,
/// with backing up now, restoring (over it, or as a new guest, onto a
/// storage of its own), editing a backup's notes and protection, and
/// deleting.
///
/// The same pane as the Hardware view, so the groups and their index read
/// alike; what it lists is its own read, again after every operation.
///
/// **What the design has and the phase-5 view did not**: the options a run
/// takes (storage, mode, compression, notes, protection, retention), the
/// notes and the protection of a backup already made, and where a restore
/// puts the disks. The Plan group also gained what a job *is* — its guests,
/// its node, its notification — and the two ways out of it into the
/// datacenter's own list.
///
/// **A plan of the guest's own is edited here**: a job that takes this guest
/// and no other ([VirtBackupJob.takesOnly]) is made, edited and deleted in
/// the Plan group with the Backup section's own rows ([VirtBackupJobFormRows]), where
/// the design only lists it. A job that takes other guests too stays read
/// only here and opens in that section ([onOpenJob]): a change to it is a
/// change to their backups as well.
class VirtBackupView extends ConsumerStatefulWidget {
  const VirtBackupView({
    super.key,
    required this.serverId,
    required this.guest,
    required this.caps,
    required this.onOpenGuest,
    required this.onOpenJob,
  });

  final String serverId;
  final VirtGuest guest;
  final VirtCapabilities caps;

  /// A backup was restored as the new guest with this id: open it.
  final ValueChanged<String> onOpenGuest;

  /// Opens the backup job with this id in the tab's Backup section.
  final ValueChanged<String> onOpenJob;

  @override
  ConsumerState<VirtBackupView> createState() => _VirtBackupViewState();
}

const _backupUnset = Object();

final class _VirtBackupUiState {
  const _VirtBackupUiState({
    this.backups,
    this.jobs = const [],
    this.storages = const [],
    this.diskPools = const [],
    this.error,
    this.confirm,
    this.storage,
    this.mode = VirtBackupMode.snapshot,
    this.compress = 'zstd',
    this.protect = false,
    this.working = false,
    this.restoreStorage = const {},
    this.planOpen = false,
    this.planId,
    this.revision = 0,
  });

  final List<VirtBackup>? backups;
  final List<VirtBackupJob> jobs;
  final List<VirtStoragePool> storages;
  final List<VirtStoragePool> diskPools;
  final Object? error;
  final String? confirm;
  final String? storage;
  final VirtBackupMode mode;
  final String compress;
  final bool protect;
  final bool working;
  final Map<String, String?> restoreStorage;
  final bool planOpen;
  final String? planId;
  final int revision;

  /// Where "Back up now" writes: the storage the guest's job uses, else the
  /// first that holds backups.
  VirtStoragePool? get defaultTarget {
    final wanted = jobs.map((j) => j.storage).nonNulls.toSet();
    return storages.firstWhereOrNull((s) => wanted.contains(s.name)) ??
        storages.firstOrNull;
  }

  _VirtBackupUiState copyWith({
    Object? backups = _backupUnset,
    List<VirtBackupJob>? jobs,
    List<VirtStoragePool>? storages,
    List<VirtStoragePool>? diskPools,
    Object? error = _backupUnset,
    Object? confirm = _backupUnset,
    Object? storage = _backupUnset,
    VirtBackupMode? mode,
    String? compress,
    bool? protect,
    bool? working,
    Map<String, String?>? restoreStorage,
    bool? planOpen,
    Object? planId = _backupUnset,
    int? revision,
  }) => _VirtBackupUiState(
    backups: identical(backups, _backupUnset)
        ? this.backups
        : backups as List<VirtBackup>?,
    jobs: jobs ?? this.jobs,
    storages: storages ?? this.storages,
    diskPools: diskPools ?? this.diskPools,
    error: identical(error, _backupUnset) ? this.error : error,
    confirm: identical(confirm, _backupUnset)
        ? this.confirm
        : confirm as String?,
    storage: identical(storage, _backupUnset)
        ? this.storage
        : storage as String?,
    mode: mode ?? this.mode,
    compress: compress ?? this.compress,
    protect: protect ?? this.protect,
    working: working ?? this.working,
    restoreStorage: restoreStorage ?? this.restoreStorage,
    planOpen: planOpen ?? this.planOpen,
    planId: identical(planId, _backupUnset) ? this.planId : planId as String?,
    revision: revision ?? this.revision,
  );
}

final _virtBackupUiProvider = NotifierProvider.autoDispose
    .family<_VirtBackupUiNotifier, _VirtBackupUiState, Object>(
      _VirtBackupUiNotifier.new,
    );

final class _VirtBackupUiNotifier extends Notifier<_VirtBackupUiState> {
  _VirtBackupUiNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _VirtBackupUiState build() => const _VirtBackupUiState();

  void setLoaded({
    required List<VirtBackup> backups,
    required List<VirtBackupJob> jobs,
    required List<VirtStoragePool> storages,
  }) {
    final next = state.copyWith(
      backups: backups,
      jobs: jobs,
      storages: storages,
      error: null,
    );
    state = next.storage == null
        ? next.copyWith(storage: next.defaultTarget?.name)
        : next;
  }

  void setDiskPools(List<VirtStoragePool> pools) =>
      state = state.copyWith(diskPools: pools);

  void setError(Object? error) => state = state.copyWith(error: error);
  void setConfirm(String? confirm) => state = state.copyWith(confirm: confirm);
  void setStorage(String? storage) => state = state.copyWith(storage: storage);
  void setMode(VirtBackupMode mode) => state = state.copyWith(mode: mode);
  void setCompress(String compress) => state = state.copyWith(compress: compress);
  void setProtect(bool protect) => state = state.copyWith(protect: protect);

  void startWork() => state = state.copyWith(working: true, confirm: null);
  void endWork() => state = state.copyWith(working: false);

  void setRestoreStorage(String backupId, String? storage) {
    state = state.copyWith(
      restoreStorage: {...state.restoreStorage, backupId: storage},
    );
  }

  void openPlan(String? planId) {
    state = state.copyWith(
      planOpen: true,
      planId: planId,
      confirm: null,
      revision: state.revision + 1,
    );
  }

  void closePlan() {
    state = state.copyWith(
      planOpen: false,
      planId: null,
      revision: state.revision + 1,
    );
  }

  void bump() => state = state.copyWith(revision: state.revision + 1);
}

class _VirtBackupViewState extends ConsumerState<VirtBackupView>
    with
        VirtPaneRows<VirtBackupView>,
        VirtBackupJobFormRows<VirtBackupView> {
  final _stateKey = Object();

  _VirtBackupUiNotifier get _uiNotifier =>
      ref.read(_virtBackupUiProvider(_stateKey).notifier);
  _VirtBackupUiState get _uiRead => ref.read(_virtBackupUiProvider(_stateKey));

  String get _serverId => widget.serverId;
  VirtGuest get _guest => widget.guest;
  VirtCapabilities get _caps => widget.caps;
  VirtHostNotifier get _notifier =>
      ref.read(virtHostProvider(widget.serverId).notifier);

  final _notes = TextEditingController();

  /// A backup's notes as they are being edited, by backup id.
  final _notesDraft = <String, TextEditingController>{};

  /// A plan of this guest's own being edited in place. One at a time, as a
  /// backup's notes are.
  VirtBackupJobForm? _plan;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _notes.dispose();
    _plan?.dispose();
    for (final c in _notesDraft.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final id = _guest.id;
    try {
      final (backups, jobs, storages) = await (
        _notifier.backups(id),
        _notifier.backupJobs(id),
        _notifier.backupStorages(id),
      ).wait;
      if (!mounted) return;
      _uiNotifier.setLoaded(backups: backups, jobs: jobs, storages: storages);
      // Only the restore's storage picker needs them, so a refusal (an
      // account without `Datastore.Audit` on some storage) leaves it out
      // rather than taking the view with it.
      try {
        final pools = await _notifier.storagePools();
        if (mounted) _uiNotifier.setDiskPools(pools);
      } on VirtErr catch (e) {
        Loggers.app.info('PVE storages for a restore: ${e.message}');
      }
    } on ParallelWaitError<
      (List<VirtBackup>?, List<VirtBackupJob>?, List<VirtStoragePool>?),
      dynamic
    > catch (e) {
      if (mounted) {
        _uiNotifier.setError(e.errors.$1 ?? e.errors.$2 ?? e.errors.$3);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_virtBackupUiProvider(_stateKey));
    if (ui.error case final e?) {
      return buildPaneError(e, onRetry: () => unawaited(_load()));
    }
    if (ui.backups == null) return const Center(child: SizedLoading.medium);
    final busy = ref.watch(
      virtHostProvider(_serverId).select((s) => s.isBusy(_guest.id)),
    );
    // Not the hardware pane's own build: nothing here is read from the
    // hardware, and a pull reads again what these groups show — the
    // backups, the jobs and the storages.
    return buildPaneGroups(
      [
        _planGroup(ui, busy),
        _listGroup(ui, busy),
        // The first backup takes these options as much as any later one.
        _runGroup(ui, busy),
      ],
      onRefresh: _load,
    );
  }

  bool get _live => _guest.state != VirtGuestState.stopped;

  // --- Plan ---

  VirtPaneGroup _planGroup(_VirtBackupUiState ui, bool busy) {
    final job = ui.jobs.firstOrNull;
    final blocked = busy || ui.working;
    // Made and changed here only where the host has the datacenter's jobs
    // to make: elsewhere the group reads them, as the design has it.
    final editable = _caps.backupJobs && _guest.vmid != null;
    final creating = ui.planOpen && _plan != null && ui.planId == null;
    return VirtPaneGroup(
      key: 'plan',
      title: l10n.virtBackupPlan,
      right: l10n.virtBackupPlanWhere,
      warn: false,
      indexNote: job?.schedule ?? l10n.virtBackupNoPlanShort,
      rows: [
        if (creating)
          ..._planEditor(ui, null, blocked)
        else if (editable)
          paneEmpty(
            ui.jobs.isEmpty ? l10n.virtBackupNoPlan : l10n.virtBackupPlanNewTip,
            l10n.virtBackupPlanNew,
            key: 'plan:new',
            icon: Icons.add,
            onTap: blocked || _plan != null ? null : () => _editPlan(null),
          )
        else if (job == null)
          paneText(l10n.virtBackupNoPlan),
        for (final j in ui.jobs)
          if (ui.planOpen && _plan != null && ui.planId == j.id)
            ..._planEditor(ui, j, blocked)
          else
            ..._planRows(ui, j, blocked, editable: editable),
      ],
    );
  }

  /// A job that takes this guest, read: when, where, how — and, for one
  /// that takes other guests too, the line into the datacenter's list.
  List<Widget> _planRows(
    _VirtBackupUiState ui,
    VirtBackupJob j,
    bool blocked, {
    required bool editable,
  }) {
    final own = editable && j.takesOnly(_guest.vmid);
    final key = 'plan:${j.id}';
    final deleting = ui.confirm == 'job:${j.id}';
    // One line until opened: when, where, and whether it runs at all. A
    // guest can be in several jobs, and each in full was a screen of rows.
    final row = paneDisc(
      key,
      Icons.schedule,
      j.schedule ?? '-',
      [
        ?j.storage,
        ?j.mode?.name,
        if (!j.enabled) libL10n.disabled,
      ].join(' · '),
      marked: j.enabled,
    );
    if (!paneOpen.contains(key)) return [row];
    return [
      row,
      paneField(Icons.storage_outlined, libL10n.storage, j.storage ?? '-', indent: true),
      if (j.keep case final keep?)
        paneField(Icons.inventory_2_outlined, l10n.virtBackupKeep, keep, indent: true),
      paneField(
        Icons.compress,
        libL10n.mode,
        [?j.mode?.name, ?j.compress].join(' · '),
        indent: true,
      ),
      if (!j.takesOnly(_guest.vmid))
        paneField(
          Icons.group_outlined,
          l10n.virtBackupSelection,
          _othersLabel(j),
          key: ValueKey('$key:open'),
          indent: true,
          onTap: editable ? () => widget.onOpenJob(j.id) : null,
          trailing: editable
              ? Icon(
                  Icons.chevron_right,
                  size: 19,
                  color: Theme.of(context).colorScheme.outline,
                )
              : null,
        ),
      if (j.node case final node?)
        paneField(Icons.dns_outlined, l10n.virtBackupJobNode, node, indent: true),
      if (!j.enabled) paneText(l10n.virtBackupJobDisabled, indent: true),
      if (deleting)
        paneCallout(
          l10n.virtSetDeleteAgain,
          l10n.virtBackupJobDeleteAsk(j.id),
          key: ValueKey('$key:confirm'),
          indent: true,
        ),
      paneActions(indent: true, [
        if (deleting)
          VirtPaneAction(
            libL10n.cancel,
            icon: Icons.close,
            onTap: () => _uiNotifier.setConfirm(null),
          ),
        if (own) ...[
          VirtPaneAction(
            deleting ? l10n.virtBackupDeleteConfirm : libL10n.delete,
            key: '$key:delete',
            icon: Icons.delete_outline,
            danger: true,
            onTap: blocked || _plan != null ? null : () => _deletePlan(j),
          ),
          VirtPaneAction(
            libL10n.edit,
            key: '$key:edit',
            icon: Icons.edit_outlined,
            onTap: blocked || deleting || _plan != null
                ? null
                : () => _editPlan(j),
          ),
        ],
        VirtPaneAction(
          l10n.virtBackupJobRun,
          key: '$key:run',
          icon: Icons.play_arrow,
          onTap: blocked || deleting ? null : () => _runNow(j),
        ),
      ]),
    ];
  }

  /// Whom else [j] takes, as the Plan group says it of a job that is not the
  /// guest's alone.
  String _othersLabel(VirtBackupJob j) {
    if (j.pool case final pool?) return 'pool:$pool';
    if (j.all) {
      return j.exclude.isEmpty
          ? l10n.virtBackupSelectionAll
          : '${l10n.virtBackupSelectionAll} − ${j.exclude.length}';
    }
    final others = j.vmids.where((v) => v != _guest.vmid).length;
    return l10n.virtBackupPlanOthers(others);
  }

  /// The rows of the plan being edited — the Backup section's own, less the
  /// guests (this one) and the node (the job's as it was, or none: a new
  /// plan runs wherever the guest is).
  List<Widget> _planEditor(
    _VirtBackupUiState ui,
    VirtBackupJob? j,
    bool blocked,
  ) {
    final f = _plan!;
    final key = 'plan:${j?.id ?? 'new'}';
    final storages = _planStorages(ui);
    final storage = f.storageIn(storages);
    return [
      if (j == null) paneText(l10n.virtBackupPlanNewTip),
      ...jobWhenRows(
        f,
        key: key,
        busy: blocked,
        onValidate: () => checkJobSchedule(f, _notifier),
      ),
      ...jobWhatRows(f, storages, key: key, busy: blocked),
      paneActions([
        VirtPaneAction(
          libL10n.cancel,
          key: '$key:cancel',
          icon: Icons.close,
          onTap: blocked ? null : _closePlan,
        ),
        VirtPaneAction(
          libL10n.save,
          key: '$key:save',
          primary: true,
          onTap: blocked || f.scheduleIssue != null || storage == null
              ? null
              : () => _savePlan(j, storage),
        ),
      ]),
    ];
  }

  /// Where a plan's backups can go: the storages of the guest's node that
  /// hold backups, each once (see [virtBackupStoragesFor]).
  List<VirtStoragePool> _planStorages(_VirtBackupUiState ui) =>
      virtBackupStoragesFor(ui.storages, node: _guest.node);

  // --- Backups ---

  VirtPaneGroup _listGroup(_VirtBackupUiState ui, bool busy) {
    final backups = ui.backups ?? const <VirtBackup>[];
    final target = ui.storage ?? ui.defaultTarget?.name;
    final blocked = busy || ui.working;
    return VirtPaneGroup(
      key: 'list',
      title: libL10n.backup,
      right: l10n.virtBackupCount(backups.length),
      warn: false,
      indexNote: backups.firstOrNull?.createdAt == null
          ? l10n.virtBackupCount(backups.length)
          : _when(backups.first),
      rows: [
        paneEmpty(
          target == null
              ? l10n.virtBackupNoStorage
              : _live
              ? l10n.virtBackupLiveTip
              : l10n.virtBackupStoppedTip,
          l10n.virtBackupNow,
          key: 'backup:now',
          icon: Icons.backup_outlined,
          onTap: target == null || blocked ? null : () => _backupNow(target),
        ),
        for (final b in backups) ..._backupRows(ui, b, blocked),
      ],
    );
  }

  /// The options a run now takes — the design's mode and compression, plus
  /// the storage, the notes and the protection PVE's own dialog asks for.
  VirtPaneGroup _runGroup(_VirtBackupUiState ui, bool busy) {
    final blocked = busy || ui.working;
    final storages = ui.storages;
    return VirtPaneGroup(
      key: 'options',
      title: l10n.virtBackupOptions,
      right: '',
      warn: false,
      indexNote: '${ui.mode}${ui.compress == '0' ? '' : ' · ${ui.compress}'}',
      rows: [
        if (storages.isEmpty)
          paneText(l10n.virtBackupNoStorage)
        else
          paneSeg(
            Icons.storage_outlined,
            libL10n.storage,
            [for (final s in storages) s.name],
            ui.storage ?? storages.first.name,
            key: 'opt:storage',
            onSelected: blocked ? null : _uiNotifier.setStorage,
          ),
        paneSeg(
          Icons.restart_alt,
          libL10n.mode,
          [for (final m in VirtBackupMode.values) m.name],
          ui.mode.name,
          key: 'opt:mode',
          onSelected: blocked
              ? null
              : (v) => _uiNotifier.setMode(VirtBackupMode.values.byName(v)),
        ),
        paneSeg(
          Icons.compress,
          l10n.virtBackupCompress,
          const ['zstd', 'lzo', 'gzip', '0'],
          ui.compress,
          key: 'opt:compress',
          onSelected: blocked ? null : _uiNotifier.setCompress,
        ),
        paneInputRow([Input(
          key: const ValueKey('opt:notes'),
          controller: _notes,
          label: l10n.virtBackupNotes,
          icon: Icons.notes,
          enabled: !blocked,
          noWrap: true,
          maxLines: 3,
          minLines: 1,
        )]),
        paneToggle(
          Icons.lock_outline,
          l10n.virtBackupProtect,
          ui.protect,
          key: 'opt:protect',
          note: l10n.virtBackupProtectTip,
          onChanged: blocked ? null : _uiNotifier.setProtect,
        ),
        if (_live && ui.mode != VirtBackupMode.snapshot)
          paneText(l10n.virtBackupModeStops),
        paneActions([
          VirtPaneAction(
            l10n.virtBackupNow,
            key: 'opt:go',
            primary: true,
            icon: Icons.backup_outlined,
            onTap: blocked || ui.storage == null
                ? null
                : () => _backupNow(ui.storage!),
          ),
        ]),
      ],
    );
  }

  String _when(VirtBackup b) {
    final t = b.createdAtTime;
    if (t == null) return b.fileName;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  List<Widget> _backupRows(
    _VirtBackupUiState ui,
    VirtBackup b,
    bool blocked,
  ) {
    final key = 'backup:${b.id}';
    final summary = [
      if (b.sizeBytes case final size?) size.bytes2Str,
      ?b.format,
    ].join(' · ');
    final deleting = ui.confirm == 'delete:${b.id}';
    final restoring = ui.confirm == 'restore:${b.id}';
    final notes = _notesDraft[b.id];
    final notesOpen = notes != null;
    final restoreTo = ui.restoreStorage[b.id];
    final diskStorages = virtDiskStorages(
      ui.diskPools,
      host: VirtHostKind.pve,
      kind: b.guestKind ?? _guest.kind,
      node: _guest.node,
    );
    return [
      paneDisc(key, Icons.backup_outlined, _when(b), summary),
      paneReveal(key, [
        paneField(
          Icons.description_outlined,
          libL10n.file,
          b.fileName,
          mono: true,
          indent: true,
        ),
        if (notesOpen)
          ...[
            paneInputRow([Input(
              key: ValueKey('$key:notes:field'),
              controller: notes,
              label: l10n.virtBackupEditNotes,
              icon: Icons.notes,
              noWrap: true,
              maxLines: 3,
              minLines: 1,
              enabled: !blocked,
            )], indent: true),
            paneActions(
              [
                VirtPaneAction(
                  libL10n.cancel,
                  icon: Icons.close,
                  onTap: () {
                    _notesDraft.remove(b.id)?.dispose();
                    _uiNotifier.bump();
                  },
                ),
                VirtPaneAction(
                  l10n.virtBackupSaveNotes,
                  key: '$key:notes:save',
                  primary: true,
                  onTap: blocked ? null : () => _saveNotes(b, notes.text),
                ),
              ],
              indent: true,
            ),
          ]
        else if (b.notes case final n? when n.isNotEmpty)
          paneField(Icons.notes, l10n.virtBackupNotes, n, indent: true),
        if (b.protected) paneText(l10n.virtBackupProtected, indent: true),
        if (b.verification case final v?)
          paneText(l10n.virtBackupVerified(v), indent: true, error: v != 'ok'),
        if (_live)
          paneCallout(
            l10n.virtBackupRestoreOverwrites,
            l10n.virtBackupStopFirst,
            indent: true,
          ),
        // Where a restore as a new guest puts the disks. Over the guest
        // itself PVE has no storage to give (`force=1` restores in place),
        // so the row is only under the "as a new guest" action.
        if (restoreTo != null || diskStorages.isNotEmpty)
          paneSeg(
            Icons.storage_outlined,
            l10n.virtBackupRestoreStorage,
            [
              l10n.virtBackupRestoreStorageSame,
              for (final s in diskStorages) s.name,
            ],
            restoreTo ?? l10n.virtBackupRestoreStorageSame,
            key: '$key:restore-storage',
            indent: true,
            onSelected: blocked
                ? null
                : (v) => _uiNotifier.setRestoreStorage(
                    b.id,
                    v == l10n.virtBackupRestoreStorageSame ? null : v,
                  ),
          ),
        if (deleting || restoring)
          paneCallout(
            l10n.virtSetDeleteAgain,
            restoring ? l10n.virtBackupRestoreAgain : l10n.virtSetIrreversible,
            indent: true,
            key: ValueKey('$key:confirm'),
          ),
        paneActions(
          [
            if (deleting || restoring)
              VirtPaneAction(
                libL10n.cancel,
                icon: Icons.close,
                onTap: () => _uiNotifier.setConfirm(null),
              ),
            VirtPaneAction(
              notesOpen ? l10n.virtBackupEditNotes : libL10n.edit,
              key: '$key:notes',
              icon: Icons.notes,
              onTap: blocked || deleting || restoring
                  ? null
                  : () {
                      notesOpen
                          ? _notesDraft.remove(b.id)?.dispose()
                          : _notesDraft[b.id] = TextEditingController(
                              text: b.notes ?? '',
                            );
                      _uiNotifier.bump();
                    },
            ),
            VirtPaneAction(
              b.protected ? l10n.virtBackupUnprotect : l10n.virtBackupProtect,
              key: '$key:protect',
              icon: b.protected ? Icons.lock_open : Icons.lock_outline,
              onTap: blocked || deleting || restoring
                  ? null
                  : () => _setProtected(b, !b.protected),
            ),
            VirtPaneAction(
              deleting ? l10n.virtBackupDeleteConfirm : libL10n.delete,
              key: '$key:delete',
              icon: Icons.delete_outline,
              danger: true,
              onTap: blocked || b.protected || restoring
                  ? null
                  : () => _delete(b),
            ),
            VirtPaneAction(
              l10n.virtBackupRestoreNew,
              key: '$key:restore-new',
              icon: Icons.add_to_photos_outlined,
              onTap: blocked || deleting ? null : () => _restoreNew(b),
            ),
            VirtPaneAction(
              restoring ? l10n.virtBackupRestoreConfirm : libL10n.restore,
              key: '$key:restore',
              primary: true,
              onTap: blocked || _live || deleting ? null : () => _restore(b),
            ),
          ],
          indent: true,
        ),
      ]),
    ];
  }

  // --- Actions ---

  /// Runs [op], says [done] or why not, and reads the view again. True when
  /// [op] went through.
  Future<bool> _run(Future<void> Function() op, String done) async {
    _uiNotifier.startWork();
    try {
      await op();
      Toast.success(done);
      return true;
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization backup');
      return false;
    } finally {
      // A view closed while this ran has nothing to show it in, and no
      // `ref` to read the list through.
      if (mounted) {
        _uiNotifier.endWork();
        await _load();
      }
    }
  }

  Future<void> _backupNow(String target) {
    final ui = _uiRead;
    return _run(
      () => _notifier.backup(
        _guest.id,
        VirtBackupRequest(
          storage: target,
          // The mode picked: for a guest that is off, vzdump copies it as it
          // is whichever mode is sent.
          mode: ui.mode,
          compress: ui.compress,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          protected: ui.protect,
        ),
      ),
      l10n.virtBackupDone,
    );
  }

  /// Runs the scheduled [job] now, as PVE's own "Run now" does: the job's
  /// fields, without its schedule.
  Future<void> _runNow(VirtBackupJob job) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.virtBackupJobRunAsk),
      actions: Btnx.cancelOk,
    );
    if (ok != true || !mounted) return;
    await _run(
      () => _notifier.runBackupJob(job),
      l10n.virtBackupJobStarted,
    );
  }

  void _editPlan(VirtBackupJob? j) {
    final f = VirtBackupJobForm(() => _uiNotifier.bump());
    if (j != null) f.fill(j);
    _plan?.dispose();
    _plan = f;
    _uiNotifier.openPlan(j?.id);
  }

  void _closePlan() {
    _plan?.dispose();
    _plan = null;
    _uiNotifier.closePlan();
  }

  /// Saves the plan being edited: [j] with the form's fields, or a new job
  /// that takes this guest alone. Closed once the host has it; kept open,
  /// as typed, when it refused.
  Future<void> _savePlan(VirtBackupJob? j, String storage) async {
    final f = _plan;
    final vmid = _guest.vmid;
    if (f == null || vmid == null) return;
    final saved = await _run(
      () => _notifier.editBackupJob(
        f.edit(
          id: j?.id,
          isNew: j == null,
          node: j?.node,
          storage: storage,
          vmids: [vmid],
        ),
      ),
      l10n.virtBackupJobSaved,
    );
    if (saved && mounted && identical(_plan, f)) _closePlan();
  }

  Future<void> _deletePlan(VirtBackupJob j) async {
    if (_uiRead.confirm != 'job:${j.id}') {
      _uiNotifier.setConfirm('job:${j.id}');
      return;
    }
    await _run(
      () => _notifier.deleteBackupJob(j),
      l10n.virtBackupJobDeleted,
    );
  }

  Future<void> _saveNotes(VirtBackup b, String notes) => _run(
    () => _notifier.editBackup(
      b,
      VirtBackupEdit(notes: notes.trim(), protected: b.protected),
    ),
    l10n.virtBackupEdited,
  );

  Future<void> _setProtected(VirtBackup b, bool on) => _run(
    () => _notifier.editBackup(
      b,
      VirtBackupEdit(notes: b.notes ?? '', protected: on),
    ),
    l10n.virtBackupEdited,
  );

  Future<void> _delete(VirtBackup b) async {
    if (_uiRead.confirm != 'delete:${b.id}') {
      _uiNotifier.setConfirm('delete:${b.id}');
      return;
    }
    await _run(() => _notifier.deleteBackup(_guest.id, b), l10n.virtBackupDeleted);
  }

  Future<void> _restore(VirtBackup b) async {
    if (_uiRead.confirm != 'restore:${b.id}') {
      _uiNotifier.setConfirm('restore:${b.id}');
      return;
    }
    await _run(
      () => _notifier.restoreBackup(_guest.id, b),
      l10n.virtBackupRestored(_when(b)),
    );
  }

  /// As the next free VMID, onto the storage the row picked; the new guest is
  /// opened once it is there.
  Future<void> _restoreNew(VirtBackup b) async {
    final kind = b.guestKind ?? _guest.kind;
    final storage = _uiRead.restoreStorage[b.id];
    String? id;
    await _run(() async {
      final vmid = await _notifier.nextVmid();
      if (vmid == null) {
        throw const VirtErr(type: VirtErrType.invalidResponse);
      }
      await _notifier.restoreBackup(
        _guest.id,
        b,
        vmid: vmid,
        storage: storage,
      );
      id = '${kind == VirtGuestKind.lxc ? 'lxc' : 'qemu'}/$vmid';
    }, l10n.virtBackupRestored(_when(b)));
    if (id case final id? when mounted) {
      await _notifier.refresh();
      if (mounted) widget.onOpenGuest(id);
    }
  }
}
