import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_backup.dart';
import 'package:server_box/data/model/virt/virt_backup_schedule.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// The datacenter's backup jobs — PVE's `/cluster/backup`, the list the
/// design points at with "数据中心 → 备份" from a guest's Plan group.
///
/// A job is the host's, not a guest's: it names the guests it takes (`all`
/// less `exclude`, a list of VMIDs, or a pool), the node it runs on, when
/// (a systemd calendar event), where its backups go, and what they are
/// (`mode`, `compress`, a notes template, protection, retention). This view
/// lists them, makes one, edits one, runs one now, and deletes one — the
/// five things PVE's own datacenter → Backup panel does.
///
/// **Why a section of its own** rather than a group in a guest's Backup
/// view: a job that takes every guest (or a pool) belongs to no guest, and
/// a guest's Plan group can only say "one of them takes you" — it edits a
/// job only when the job takes that guest alone, and opens any other one
/// here. The list is the same `SegmentedTabs` the Storage and Network
/// sections are, and it is offered where `VirtCapabilities.backupJobs` (PVE).
class VirtBackupJobList extends ConsumerWidget {
  const VirtBackupJobList({
    super.key,
    required this.serverId,
    required this.needle,
    required this.selectedId,
    required this.onOpen,
  });

  final String serverId;
  final String needle;
  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(virtBackupJobsProvider(serverId));
    final list = jobs.value;
    final shown = [
      for (final j in list ?? const <VirtBackupJob>[])
        if (needle.isEmpty ||
            j.id.toLowerCase().contains(needle) ||
            (j.storage ?? '').toLowerCase().contains(needle))
          j,
    ];
    return VirtResourceColumn(
      loading: jobs.isLoading,
      error: jobs.hasError ? jobs.error : null,
      onRefresh: () => ref.refresh(virtBackupJobsProvider(serverId).future),
      children: [
        if (list != null && list.isEmpty) CenterGreyTitle(l10n.virtBackupJobsNone),
        if (list != null && list.isNotEmpty && shown.isEmpty)
          CenterGreyTitle(libL10n.empty),
        for (final j in shown)
          VirtResourceRow(
            key: ValueKey('job:${j.id}'),
            icon: Icons.backup_outlined,
            active: j.enabled,
            name: j.id,
            meta: j.schedule ?? '',
            sub: [
              ?j.storage,
              ?j.mode?.name,
              if (!j.enabled) libL10n.disabled,
            ].join(' · '),
            selected: j.id == selectedId,
            onTap: () => onOpen(j.id),
          ),
      ],
    );
  }
}

/// One backup job: what it takes, when, where its backups go, and what they
/// are — with Save, Run now and Delete.
///
/// The design has no editor for this (its Plan group is read-only); the
/// rows other than the node and the guests are a [VirtBackupJobForm]'s, shared with
/// a guest's Plan group. The fields and their names are PVE's own (`schedule`, `storage`, `mode`,
/// `compress`, `vmid`/`all`, `enabled`, `mailnotification`, `notes-template`,
/// `prune-backups`, `node`), because a job made here is one PVE's own panel
/// then shows and edits.
class VirtBackupJobView extends ConsumerStatefulWidget {
  const VirtBackupJobView({
    super.key,
    required this.serverId,
    required this.jobId,
    this.leading,
    this.onSwitch,
    this.onDeleted,
  });

  final String serverId;

  /// The job's id; null makes a new one.
  final String? jobId;
  final Widget? leading;

  /// Moves to another job in place; null where the list is beside this.
  final ValueChanged<String>? onSwitch;

  /// The job was deleted: whatever showed it closes it.
  final VoidCallback? onDeleted;

  @override
  ConsumerState<VirtBackupJobView> createState() => _VirtBackupJobViewState();
}

const _jobUnset = Object();

final class _VirtBackupJobUiState {
  const _VirtBackupJobUiState({
    this.filled = false,
    this.node,
    this.all = true,
    this.pool,
    this.vmids = const {},
    this.exclude = const {},
    this.saving = false,
    this.confirmDelete = false,
    this.formRevision = 0,
  });

  final bool filled;
  final String? node;
  final bool all;
  final String? pool;
  final Set<int> vmids;
  final Set<int> exclude;
  final bool saving;
  final bool confirmDelete;
  final int formRevision;

  _VirtBackupJobUiState seeded(VirtBackupJob? job) {
    if (filled || job == null) return this;
    return copyWith(
      filled: true,
      node: job.node,
      pool: job.pool,
      all: job.pool == null && job.all,
      vmids: Set<int>.of(job.vmids),
      exclude: Set<int>.of(job.exclude),
    );
  }

  _VirtBackupJobUiState copyWith({
    bool? filled,
    Object? node = _jobUnset,
    bool? all,
    Object? pool = _jobUnset,
    Set<int>? vmids,
    Set<int>? exclude,
    bool? saving,
    bool? confirmDelete,
    int? formRevision,
  }) => _VirtBackupJobUiState(
    filled: filled ?? this.filled,
    node: identical(node, _jobUnset) ? this.node : node as String?,
    all: all ?? this.all,
    pool: identical(pool, _jobUnset) ? this.pool : pool as String?,
    vmids: vmids ?? this.vmids,
    exclude: exclude ?? this.exclude,
    saving: saving ?? this.saving,
    confirmDelete: confirmDelete ?? this.confirmDelete,
    formRevision: formRevision ?? this.formRevision,
  );
}

final _virtBackupJobUiProvider = NotifierProvider.autoDispose
    .family<_VirtBackupJobUiNotifier, _VirtBackupJobUiState, Object>(
      _VirtBackupJobUiNotifier.new,
    );

final class _VirtBackupJobUiNotifier extends Notifier<_VirtBackupJobUiState> {
  _VirtBackupJobUiNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _VirtBackupJobUiState build() => const _VirtBackupJobUiState();

  void bumpForm() =>
      state = state.copyWith(formRevision: state.formRevision + 1);

  void selectNode(VirtBackupJob? job, String? node) {
    state = state.seeded(job).copyWith(filled: true, node: node);
  }

  void selectMode(VirtBackupJob? job, {required String? pool, required bool all}) {
    state = state.seeded(job).copyWith(filled: true, pool: pool, all: all);
  }

  void pickGuest(VirtBackupJob? job, int vmid, bool on) {
    final base = state.seeded(job);
    if (base.all) {
      final next = {...base.exclude};
      on ? next.remove(vmid) : next.add(vmid);
      state = base.copyWith(filled: true, exclude: next);
    } else {
      final next = {...base.vmids};
      on ? next.add(vmid) : next.remove(vmid);
      state = base.copyWith(filled: true, vmids: next);
    }
  }

  void setSaving(bool saving) => state = state.copyWith(saving: saving);
  void setConfirmDelete(bool confirm) =>
      state = state.copyWith(confirmDelete: confirm);
}

class _VirtBackupJobViewState extends ConsumerState<VirtBackupJobView>
    with VirtPaneRows<VirtBackupJobView>, VirtBackupJobFormRows<VirtBackupJobView> {
  final _stateKey = Object();

  _VirtBackupJobUiNotifier get _uiNotifier =>
      ref.read(_virtBackupJobUiProvider(_stateKey).notifier);
  _VirtBackupJobUiState get _uiRead =>
      ref.read(_virtBackupJobUiProvider(_stateKey));

  String get _serverId => widget.serverId;
  bool get _isNew => widget.jobId == null;

  VirtHostNotifier get _notifier =>
      ref.read(virtHostProvider(_serverId).notifier);

  late final _form = VirtBackupJobForm(() => _uiNotifier.bumpForm());

  /// The form controllers were filled from a job (or is new); not filled again.
  var _filledForm = false;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  void _fillForm(VirtBackupJob? job) {
    if (_filledForm) return;
    _filledForm = true;
    if (job == null) return;
    _form.fill(job);
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_virtBackupJobUiProvider(_stateKey));
    final jobs = ref.watch(virtBackupJobsProvider(_serverId));
    final all = jobs.value ?? const <VirtBackupJob>[];
    final job = widget.jobId == null
        ? null
        : all.firstWhereOrNull((j) => j.id == widget.jobId);
    if (!_isNew && job == null) {
      return Scaffold(
        appBar: _bar(all, null),
        body: jobs.isLoading
            ? const Center(child: SizedLoading.medium)
            : jobs.hasError
            ? ListView(
                padding: const EdgeInsets.all(13),
                children: [VirtErrCard(jobs.error!)],
              )
            : EmptyPane(icon: Icons.backup_outlined, label: libL10n.empty),
      );
    }
    _fillForm(job);
    return Scaffold(
      appBar: _bar(all, job),
      body: _buildPane(ui.seeded(job), job),
    );
  }

  PreferredSizeWidget _bar(List<VirtBackupJob> all, VirtBackupJob? job) {
    final at = job == null ? -1 : all.indexOf(job);
    final onSwitch = widget.onSwitch;
    return virtResourceBar(
      name: job?.id ?? l10n.virtBackupJobNew,
      icon: Icons.backup_outlined,
      leading: widget.leading,
      position: onSwitch != null && at >= 0 ? at + 1 : null,
      total: onSwitch != null ? all.length : 0,
      onSwitch: onSwitch != null && all.length > 1
          ? () => unawaited(_pick(all, onSwitch))
          : null,
      onRefresh: () => ref.invalidate(virtBackupJobsProvider(_serverId)),
    );
  }

  Future<void> _pick(List<VirtBackupJob> all, ValueChanged<String> onPick) async {
    final picked = await showRowsSheet<String>(
      context,
      rows: (ctx) => [
        for (final j in all)
          ListTile(
            selected: j.id == widget.jobId,
            leading: const Icon(Icons.backup_outlined),
            title: Text(j.id, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(j.schedule ?? '', style: UIs.textGrey),
            onTap: () => Navigator.of(ctx).pop(j.id),
          ),
      ],
    );
    if (picked != null && picked != widget.jobId) onPick(picked);
  }

  /// Where the job's backups can go: see [virtBackupStoragesFor].
  List<VirtStoragePool> _storagesFor(String? node) => virtBackupStoragesFor(
    ref.watch(virtBackupStoragesProvider(_serverId)).value ??
        const <VirtStoragePool>[],
    node: node,
  );

  Widget _buildPane(_VirtBackupJobUiState ui, VirtBackupJob? job) {
    final guestList = ref.watch(virtHostProvider(_serverId)).data?.guests ??
        const <VirtGuest>[];
    final storages = _storagesFor(ui.node);
    final nodes =
        ref.watch(virtHostProvider(_serverId)).data?.host.nodes ??
        const <VirtNode>[];
    final busy = ui.saving;
    final guests = _selectableGuests(guestList);
    final storage = _form.storageIn(storages);

    return buildPaneGroups(
      [
        VirtPaneGroup(
          key: 'when',
          title: l10n.virtBackupSchedule,
          right: '',
          warn: false,
          indexNote: _form.schedule.text.trim().isEmpty
              ? '-'
              : _form.schedule.text.trim(),
          rows: [
            ...jobWhenRows(
              _form,
              key: 'job',
              busy: busy,
              onValidate: () => checkJobSchedule(_form, _notifier),
            ),
            if (nodes.length > 1)
              paneSeg(
                Icons.dns_outlined,
                l10n.virtBackupJobNode,
                [
                  l10n.virtBackupJobNodeAny,
                  for (final n in nodes) n.name,
                ],
                ui.node ?? l10n.virtBackupJobNodeAny,
                key: 'job:node',
                onSelected: busy
                    ? null
                    : (v) {
                        final nextNode = v == l10n.virtBackupJobNodeAny ? null : v;
                        final offered = virtBackupStoragesFor(
                          ref.read(virtBackupStoragesProvider(_serverId)).value ??
                              const <VirtStoragePool>[],
                          node: nextNode,
                        );
                        // A storage the node picked does not have is not
                        // where its backups can go.
                        if (!offered.any((s) => s.name == _form.storage)) {
                          _form.storage = null;
                        }
                        _uiNotifier.selectNode(job, nextNode);
                      },
              ),
          ],
        ),
        VirtPaneGroup(
          key: 'what',
          title: libL10n.backup,
          right: '',
          warn: false,
          // The storage the row below shows, from the same list: a new job
          // has none picked, and the row shows the first it offers.
          indexNote: storage ?? l10n.virtBackupNoStorage,
          rows: jobWhatRows(_form, storages, key: 'job', busy: busy),
        ),
        VirtPaneGroup(
          key: 'guests',
          title: l10n.virtBackupSelection,
          right: _selectionLabel(ui),
          warn: false,
          indexNote: switch ((ui.pool, ui.all)) {
            (final pool?, _) => 'pool:$pool',
            (null, true) => ui.exclude.isEmpty
                ? l10n.virtBackupSelectionAll
                : '${l10n.virtBackupSelectionAll} − ${ui.exclude.length}',
            (null, false) => '${ui.vmids.length}',
          },
          rows: [
            paneSeg(
              Icons.group_outlined,
              l10n.virtBackupSelection,
              [
                l10n.virtBackupSelectionAll,
                l10n.virtBackupSelectionList,
                if (job?.pool case final pool?) 'pool:$pool',
              ],
              _selectionOption(ui),
              key: 'job:all',
              onSelected: busy
                  ? null
                  : (v) {
                      final nextPool = v == l10n.virtBackupSelectionAll ||
                              v == l10n.virtBackupSelectionList
                          ? null
                          : job?.pool;
                      _uiNotifier.selectMode(
                        job,
                        pool: nextPool,
                        all: nextPool == null && v == l10n.virtBackupSelectionAll,
                      );
                    },
            ),
            // A pool's members are PVE's to say: nothing to pick.
            if (ui.pool == null && ui.all)
              paneText(
                l10n.virtBackupExcludeTip,
              )
            else if (ui.pool == null && ui.vmids.isEmpty)
              paneText(l10n.virtBackupSelectionNone, error: true),
            if (ui.pool == null)
              for (final g in guests)
                paneToggle(
                g.kind == VirtGuestKind.lxc
                    ? Icons.inventory_2_outlined
                    : Icons.memory,
                g.name,
                ui.all ? !ui.exclude.contains(g.vmid) : ui.vmids.contains(g.vmid),
                key: 'job:guest:${g.id}',
                note: '${g.vmid} · ${g.kind.label}',
                onChanged: busy ? null : (on) => _pickGuest(job, g, on),
              ),
          ],
        ),
        VirtPaneGroup(
          key: 'actions',
          title: libL10n.save,
          right: '',
          warn: false,
          dot: Theme.of(context).colorScheme.error,
          indexNote: _isNew ? l10n.virtBackupJobNew : job?.id ?? '',
          rows: [
            if (ui.confirmDelete && !_isNew)
              paneCallout(
                l10n.virtSetDeleteAgain,
                l10n.virtBackupJobDeleteAsk(job!.id),
                key: const ValueKey('job:delete:confirm'),
              ),
            paneActions([
              if (ui.confirmDelete && !_isNew)
                VirtPaneAction(
                  libL10n.cancel,
                  icon: Icons.close,
                  onTap: () => _uiNotifier.setConfirmDelete(false),
                ),
              if (!_isNew)
                VirtPaneAction(
                  ui.confirmDelete
                      ? l10n.virtBackupDeleteConfirm
                      : libL10n.delete,
                  key: 'job:delete',
                  icon: Icons.delete_outline,
                  danger: true,
                  onTap: busy ? null : () => _delete(job!),
                ),
              if (!_isNew)
                VirtPaneAction(
                  l10n.virtBackupJobRun,
                  key: 'job:run',
                  icon: Icons.play_arrow,
                  onTap: busy || ui.confirmDelete ? null : () => _run(job!),
                ),
              VirtPaneAction(
                ui.saving ? libL10n.loadingEllipsis : libL10n.save,
                key: 'job:save',
                primary: true,
                onTap: busy || !_canSave(ui, storage) ? null : () => _save(job),
              ),
            ]),
          ],
        ),
      ],
      onRefresh: () => ref.refresh(virtBackupJobsProvider(_serverId).future),
    );
  }

  String _selectionLabel(_VirtBackupJobUiState ui) => switch ((ui.pool, ui.all)) {
    (final pool?, _) => 'pool:$pool',
    (null, true) => l10n.virtBackupSelectionAll,
    (null, false) => l10n.virtBackupSelected(ui.vmids.length),
  };

  /// Which of the selection segment's options is chosen: the option's own
  /// text, where [_selectionLabel] counts the guests of a list.
  String _selectionOption(_VirtBackupJobUiState ui) => switch ((ui.pool, ui.all)) {
    (final pool?, _) => 'pool:$pool',
    (null, true) => l10n.virtBackupSelectionAll,
    (null, false) => l10n.virtBackupSelectionList,
  };

  bool _canSave(_VirtBackupJobUiState ui, String? storage) =>
      _form.scheduleIssue == null &&
      storage != null &&
      (ui.pool != null || ui.all || ui.vmids.isNotEmpty);

  /// The guests a job can take: the host's, less a template (PVE refuses to
  /// back one up: `you can't backup a template`) and less a guest with no
  /// VMID, which a job names its guests by.
  List<VirtGuest> _selectableGuests(List<VirtGuest> guests) => [
    for (final g in guests)
      if (!g.template && g.vmid != null) g,
  ];

  void _pickGuest(VirtBackupJob? job, VirtGuest g, bool on) {
    final vmid = g.vmid;
    if (vmid == null) return;
    _uiNotifier.pickGuest(job, vmid, on);
  }

  Future<void> _save(VirtBackupJob? job) async {
    final ui = _uiRead.seeded(job);
    final storage = _form.storageIn(
      virtBackupStoragesFor(
        ref.read(virtBackupStoragesProvider(_serverId)).value ??
            const <VirtStoragePool>[],
        node: ui.node,
      ),
    );
    if (storage == null) return;
    _uiNotifier.setSaving(true);
    try {
      await _notifier.editBackupJob(
        _form.edit(
          id: widget.jobId,
          isNew: _isNew,
          node: ui.node,
          storage: storage,
          all: ui.all,
          pool: ui.pool,
          vmids: ui.all || ui.pool != null ? const [] : (ui.vmids.toList()..sort()),
          exclude: ui.all ? (ui.exclude.toList()..sort()) : const [],
        ),
      );
      Toast.success(l10n.virtBackupJobSaved);
      if (_isNew && mounted) widget.onDeleted?.call();
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization backup job');
    } finally {
      if (mounted) _uiNotifier.setSaving(false);
    }
  }

  Future<void> _delete(VirtBackupJob job) async {
    if (!_uiRead.confirmDelete) {
      _uiNotifier.setConfirmDelete(true);
      return;
    }
    _uiNotifier.setSaving(true);
    try {
      await _notifier.deleteBackupJob(job);
      Toast.success(l10n.virtBackupJobDeleted);
      widget.onDeleted?.call();
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization backup job delete');
    } finally {
      if (mounted) _uiNotifier.setSaving(false);
    }
  }

  Future<void> _run(VirtBackupJob job) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.virtBackupJobRunAsk),
      actions: Btnx.cancelOk,
    );
    if (ok != true || !mounted) return;
    _uiNotifier.setSaving(true);
    try {
      await _notifier.runBackupJob(job);
      Toast.success(l10n.virtBackupJobStarted);
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization backup job run');
    } finally {
      if (mounted) _uiNotifier.setSaving(false);
    }
  }
}

/// Where a job's backups can go, one entry per storage name: the host lists
/// a storage once per node that has it. A job pinned to [node] is offered
/// that node's storages only; one that runs on any node, every storage some
/// node has.
List<VirtStoragePool> virtBackupStoragesFor(
  List<VirtStoragePool> all, {
  required String? node,
}) {
  final seen = <String>{};
  return [
    for (final s in all)
      if ((node == null || s.node == null || s.node == node) &&
          seen.add(s.name))
        s,
  ];
}

/// The fields of a backup job that are the job's own rather than whom it
/// takes: when it runs, whether it does, where its backups go and what they
/// are. Two editors fill them in — the datacenter's Backup section and a
/// guest's Plan group — with the same rows ([VirtBackupJobFormRows]), so the same
/// input makes the same job from either.
final class VirtBackupJobForm {
  VirtBackupJobForm(this._onChanged) {
    schedule.addListener(_scheduleChanged);
  }

  /// The form's owner redraws: what the schedule field says about the host's
  /// last answer changed.
  final VoidCallback _onChanged;

  final schedule = TextEditingController();
  final notes = TextEditingController();
  final prune = TextEditingController();
  final comment = TextEditingController();

  /// Picked by the user or the job's own; null: the first storage offered,
  /// which is what the storage row shows ([storageIn]).
  String? storage;
  VirtBackupMode mode = VirtBackupMode.snapshot;
  String compress = 'zstd';
  String mail = 'failure';
  var enabled = true;

  /// What the host made of the schedule last asked about, and which value it
  /// answered for — a check runs when the field settles, not per keystroke.
  String? _checked;
  VirtScheduleCheck? check;

  void _scheduleChanged() {
    final value = schedule.text.trim();
    if (value == _checked) return;
    // What the host last said is about a value that is no longer typed.
    _checked = value;
    check = null;
    _onChanged();
  }

  void fill(VirtBackupJob job) {
    _checked = (job.schedule ?? '').trim();
    check = null;
    schedule.text = job.schedule ?? '';
    notes.text = job.notesTemplate ?? '';
    prune.text = job.prune ?? '';
    comment.text = job.comment ?? '';
    storage = job.storage;
    mode = job.mode ?? VirtBackupMode.snapshot;
    compress = job.compress ?? 'zstd';
    mail = job.mailNotification ?? 'failure';
    enabled = job.enabled;
  }

  void setEnabled(bool v) {
    enabled = v;
    _onChanged();
  }

  void setStorage(String? v) {
    storage = v;
    _onChanged();
  }

  void setMode(VirtBackupMode v) {
    mode = v;
    _onChanged();
  }

  void setCompress(String v) {
    compress = v;
    _onChanged();
  }

  void setMail(String v) {
    mail = v;
    _onChanged();
  }

  void setCheck(VirtScheduleCheck? v) {
    check = v;
    _onChanged();
  }

  void dispose() {
    schedule.removeListener(_scheduleChanged);
    for (final c in [schedule, notes, prune, comment]) {
      c.dispose();
    }
  }

  VirtBackupScheduleIssue? get scheduleIssue => virtScheduleIssue(schedule.text);

  /// The storage the job writes to, of [offered]: the one picked, else the
  /// first — the storage row, the index and Save all read this, so none of
  /// them says something the others do not.
  String? storageIn(List<VirtStoragePool> offered) =>
      storage ?? offered.firstOrNull?.name;

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  /// The job these fields and the selection given make.
  VirtBackupJobEdit edit({
    required String? id,
    required bool isNew,
    required String? node,
    required String storage,
    bool all = false,
    String? pool,
    List<int> vmids = const [],
    List<int> exclude = const [],
  }) => VirtBackupJobEdit(
    id: id,
    isNew: isNew,
    node: node,
    storage: storage,
    schedule: schedule.text.trim(),
    mode: mode,
    compress: compress,
    enabled: enabled,
    all: all,
    pool: pool,
    vmids: vmids,
    exclude: exclude,
    comment: _opt(comment),
    notesTemplate: _opt(notes),
    mailNotification: mail,
    prune: _opt(prune),
  );
}

/// The rows of a [VirtBackupJobForm], keyed under a prefix (`job` in the Backup
/// section, `plan:<id>` in a guest's Plan group), and the schedule check
/// both editors offer.
mixin VirtBackupJobFormRows<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W> {
  /// When: the schedule, what it means, the host's check, and whether the
  /// job runs at all.
  List<Widget> jobWhenRows(
    VirtBackupJobForm f, {
    required String key,
    required bool busy,
    required VoidCallback onValidate,
    bool indent = false,
  }) {
    final issue = f.scheduleIssue;
    final scheduleError = switch (issue) {
      VirtBackupScheduleIssue.empty || null => null,
      VirtBackupScheduleIssue.invalid => l10n.virtBackupScheduleInvalid,
    };
    return [
      paneInputRow([Input(
        key: ValueKey('$key:schedule'),
        controller: f.schedule,
        label: l10n.virtBackupSchedule,
        icon: Icons.schedule,
        noWrap: true,
        suggestion: false,
        enabled: !busy,
        // The host's own answer, once the field has settled: PVE's parser
        // is the authority on what a calendar event is.
        errorText: scheduleError ?? f.check?.error,
      )], indent: indent),
      paneText(l10n.virtBackupScheduleHelp, indent: indent),
      if (f.check?.next case final times? when times.isNotEmpty)
        paneText(
          l10n.virtBackupScheduleNext(
            times.take(3).map(_scheduleTime).join(', '),
          ),
          indent: indent,
        ),
      Padding(
        padding: EdgeInsets.only(left: indent ? virtPaneIndent : 0),
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            Btn.row(
              key: ValueKey('$key:schedule:validate'),
              mainAxisSize: MainAxisSize.min,
              text: l10n.virtBackupScheduleValidate,
              icon: const Icon(Icons.rule, size: 17),
              onTap: busy || issue != null ? null : onValidate,
            ),
          ],
        ),
      ),
      paneToggle(
        Icons.play_circle_outline,
        l10n.virtBackupEnabled,
        f.enabled,
        key: '$key:enabled',
        indent: indent,
        onChanged: busy ? null : f.setEnabled,
      ),
    ];
  }

  /// What: where the backups go (of [storages]) and what they are.
  List<Widget> jobWhatRows(
    VirtBackupJobForm f,
    List<VirtStoragePool> storages, {
    required String key,
    required bool busy,
    bool indent = false,
  }) {
    return [
      if (storages.isEmpty)
        paneText(l10n.virtBackupNoStorage, indent: indent)
      else
        paneSeg(
          Icons.storage_outlined,
          libL10n.storage,
          [for (final s in storages) s.name],
          f.storageIn(storages),
          key: '$key:storage',
          indent: indent,
          onSelected: busy ? null : f.setStorage,
        ),
      paneSeg(
        Icons.restart_alt,
        libL10n.mode,
        [for (final m in VirtBackupMode.values) m.name],
        f.mode.name,
        key: '$key:mode',
        indent: indent,
        onSelected: busy
            ? null
            : (v) => f.setMode(VirtBackupMode.values.byName(v)),
      ),
      paneSeg(
        Icons.compress,
        l10n.virtBackupCompress,
        const ['zstd', 'lzo', 'gzip', '0'],
        f.compress,
        key: '$key:compress',
        indent: indent,
        onSelected: busy ? null : f.setCompress,
      ),
      paneSeg(
        Icons.mail_outline,
        l10n.virtBackupMail,
        const ['failure', 'always'],
        f.mail,
        key: '$key:mail',
        indent: indent,
        onSelected: busy ? null : f.setMail,
      ),
      paneInputRow([Input(
        key: ValueKey('$key:notes'),
        controller: f.notes,
        label: l10n.virtBackupNotesTemplate,
        icon: Icons.notes,
        noWrap: true,
        maxLines: 3,
        minLines: 1,
        enabled: !busy,
      )], indent: indent),
      paneText(l10n.virtBackupNotesTemplateTip(virtBackupNotesVars), indent: indent),
      paneInputRow([Input(
        key: ValueKey('$key:prune'),
        controller: f.prune,
        label: l10n.virtBackupPrune,
        icon: Icons.inventory_2_outlined,
        noWrap: true,
        suggestion: false,
        enabled: !busy,
      )], indent: indent),
      paneText(l10n.virtBackupPruneTip, indent: indent),
      paneInputRow([Input(
        key: ValueKey('$key:comment'),
        controller: f.comment,
        label: libL10n.description,
        hint: libL10n.optional,
        icon: Icons.label_outline,
        noWrap: true,
        enabled: !busy,
      )], indent: indent),
    ];
  }

  /// Asks the host what it makes of [f]'s schedule — PVE's own parser,
  /// through the call its job editor's "Simulate" button makes. Its answer
  /// is shown either way: the runs it would make, or its refusal in its
  /// words.
  Future<void> checkJobSchedule(VirtBackupJobForm f, VirtHostNotifier notifier) async {
    final schedule = f.schedule.text.trim();
    f.setCheck(null);
    try {
      final check = await notifier.checkSchedule(schedule);
      // An answer about a value that has since been typed over is dropped.
      if (mounted && f.schedule.text.trim() == schedule) {
        f.setCheck(check);
      }
    } on VirtErr catch (e) {
      if (mounted) Toast.error(e.title, body: e.detail);
    }
  }
}

/// A run the host computed, as the schedule's "next runs" line lists it.
String _scheduleTime(DateTime t) {
  final l = t.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.month}-${l.day} ${two(l.hour)}:${two(l.minute)}';
}

/// A page of a backup job, for a window with room for one column.
final class VirtBackupJobArgs {
  const VirtBackupJobArgs({required this.serverId, this.jobId});

  final String serverId;

  /// Null makes a new one.
  final String? jobId;
}

final _virtBackupJobPageIdProvider = NotifierProvider.autoDispose
    .family<_VirtBackupJobPageIdNotifier, String?, (String, String?)>(
      _VirtBackupJobPageIdNotifier.new,
    );

final class _VirtBackupJobPageIdNotifier extends Notifier<String?> {
  _VirtBackupJobPageIdNotifier(this._key);

  final (String, String?) _key;

  @override
  String? build() => _key.$2;

  void select(String id) => state = id;
}

class VirtBackupJobPage extends ConsumerWidget {
  const VirtBackupJobPage({super.key, required this.args});

  final VirtBackupJobArgs args;

  static const route = AppRouteArg<void, VirtBackupJobArgs>(
    page: VirtBackupJobPage.new,
    path: '/virt/backup-job',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (args.serverId, args.jobId);
    final jobId = ref.watch(_virtBackupJobPageIdProvider(key));
    return VirtBackupJobView(
      key: ValueKey('job:$jobId'),
      serverId: args.serverId,
      jobId: jobId,
      leading: const BackButton(),
      onSwitch: (id) =>
          ref.read(_virtBackupJobPageIdProvider(key).notifier).select(id),
      onDeleted: () => Navigator.of(context).maybePop(),
    );
  }
}

/// The variables PVE replaces inside a job's notes template
/// (`PVE::Utils::notesTemplateVars`).
const virtBackupNotesVars = '{{guestname}}, {{vmid}}, {{node}}, {{cluster}}';
