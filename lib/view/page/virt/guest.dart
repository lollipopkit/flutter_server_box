import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_detail.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/reading_fmt.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/chart.dart';
import 'package:server_box/view/page/virt/backup_jobs.dart';
import 'package:server_box/view/page/virt/backups.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/console.dart';
import 'package:server_box/view/page/virt/console_connect.dart';
import 'package:server_box/view/page/virt/hardware.dart';
import 'package:server_box/view/page/virt/settings.dart';
import 'package:server_box/view/page/virt/snapshots.dart';
import 'package:server_box/view/widget/progress_line.dart';

part 'overview.dart';

final class VirtGuestArgs {
  const VirtGuestArgs({required this.serverId, required this.guestId});

  final String serverId;
  final String guestId;
}

/// A guest over the list, for a window with room for one column.
///
/// Pushed once from the list. Moving to another guest from here is the
/// switcher in its bar, which changes the guest in place rather than pushing
/// a page per guest.
class VirtGuestPage extends StatelessWidget {
  const VirtGuestPage({super.key, required this.args});

  final VirtGuestArgs args;

  static const route = AppRouteArg<void, VirtGuestArgs>(
    page: VirtGuestPage.new,
    path: '/virt/guest',
  );

  @override
  Widget build(BuildContext context) {
    return VirtGuestView(
      serverId: args.serverId,
      guestId: args.guestId,
      switcher: true,
      // Popped outright, not asked to: the text console is an `SSHPage`,
      // whose `PopScope` turns a pop request into Esc for the terminal —
      // right for the system back gesture there, but this button would
      // type `^[` and never leave. As `SSHPage`'s own bar does.
      leading: BackButton(onPressed: () => context.pop()),
      onDeleted: () => context.pop(),
    );
  }
}

/// The views a guest has, in the design's order.
enum VirtGuestViewKind {
  overview,
  console,

  /// Where the host has `VirtCapabilities.hardware`, and not for a template.
  hardware,

  /// Where the host has `VirtCapabilities.snapshots`, and not for a template.
  snapshots,

  /// Where the host has `VirtCapabilities.backup` (PVE).
  backup,

  /// What the guest is called, starting with the host, protection, deleting
  /// it. Where the host has `VirtCapabilities.hardware`: it is the same read.
  settings;

  /// Whether the view holds drafts — rows edited and not yet saved — and is
  /// kept, hidden, while another view of the same guest shows
  /// (`_VirtGuestViewState._kept`). The overview holds none; the console
  /// keeps its sessions itself.
  bool get keepsDraft => switch (this) {
    overview || console => false,
    hardware || snapshots || backup || settings => true,
  };

  /// The views [guest] has on a host with [caps].
  ///
  /// A template has no console, no hardware and no snapshots: it never runs
  /// and PVE refuses to change it (`you can't start a vm if it's a
  /// template`; a template's disks are base images, so a snapshot of one has
  /// nothing to record). What is left is its overview — where Clone is the
  /// action — its backups, and its Settings, which is where it can be
  /// renamed and where its Clone group lives.
  static List<VirtGuestViewKind> of(VirtGuest guest, VirtCapabilities? caps) =>
      [
        overview,
        if (!guest.template) console,
        if ((caps?.hardware ?? false) && !guest.template) hardware,
        if ((caps?.snapshots ?? false) && !guest.template) snapshots,
        if (caps?.backup ?? false) backup,
        if (caps?.hardware ?? false) settings,
      ];
}

/// One guest: what it is doing, what it is, and the power actions it offers.
///
/// Its own `ref`, because the tab builds it inside a pane whose builder runs
/// on another element.
class VirtGuestView extends ConsumerStatefulWidget {
  const VirtGuestView({
    super.key,
    required this.serverId,
    required this.guestId,
    this.switcher = false,
    this.leading,
    this.onDeleted,
    this.onOpenGuest,
    this.onOpenBackupJob,
  });

  final String serverId;
  final String guestId;

  /// The guest was deleted from here: whatever shows this closes it.
  final VoidCallback? onDeleted;

  /// Opens another of the host's guests where this one is — what the tab
  /// does with a list beside it. Null: this view switches to it itself.
  final ValueChanged<String>? onOpenGuest;

  /// Opens a backup job in the tab's Backup section, beside the list. Null:
  /// this view pushes the job's page over itself, as the section does with
  /// one column.
  final ValueChanged<String>? onOpenBackupJob;

  /// Whether the name in the bar opens the host's other guests — with one
  /// column, where the list is not beside this.
  final bool switcher;

  final Widget? leading;

  @override
  ConsumerState<VirtGuestView> createState() => _VirtGuestViewState();
}

const _guestUnset = Object();

final class _VirtGuestUiState {
  const _VirtGuestUiState({
    required this.guestId,
    this.view = VirtGuestViewKind.overview,
    this.kept = const {},
    this.console,
    this.metric = _VirtMetric.cpu,
    this.window,
    this.stored,
    this.detailEpoch = 0,
  });

  final String guestId;
  final VirtGuestViewKind view;
  final Set<VirtGuestViewKind> kept;
  final VirtConsoleKind? console;
  final _VirtMetric metric;
  final VirtHistoryWindow? window;
  final Future<List<VirtStats>>? stored;
  final int detailEpoch;

  _VirtGuestUiState copyWith({
    String? guestId,
    VirtGuestViewKind? view,
    Set<VirtGuestViewKind>? kept,
    Object? console = _guestUnset,
    _VirtMetric? metric,
    Object? window = _guestUnset,
    Object? stored = _guestUnset,
    int? detailEpoch,
  }) => _VirtGuestUiState(
    guestId: guestId ?? this.guestId,
    view: view ?? this.view,
    kept: kept ?? this.kept,
    console: identical(console, _guestUnset)
        ? this.console
        : console as VirtConsoleKind?,
    metric: metric ?? this.metric,
    window: identical(window, _guestUnset)
        ? this.window
        : window as VirtHistoryWindow?,
    stored: identical(stored, _guestUnset)
        ? this.stored
        : stored as Future<List<VirtStats>>?,
    detailEpoch: detailEpoch ?? this.detailEpoch,
  );
}

final _virtGuestUiProvider = NotifierProvider.autoDispose
    .family<_VirtGuestUiNotifier, _VirtGuestUiState, (Object, String)>(
      _VirtGuestUiNotifier.new,
    );

final class _VirtGuestUiNotifier extends Notifier<_VirtGuestUiState> {
  _VirtGuestUiNotifier(this._key);

  final (Object, String) _key;

  @override
  _VirtGuestUiState build() => _VirtGuestUiState(guestId: _key.$2);

  void setView(VirtGuestViewKind view) {
    state = state.copyWith(
      view: view,
      kept: view.keepsDraft ? {...state.kept, view} : state.kept,
    );
  }

  void setConsole(VirtConsoleKind kind) {
    state = state.copyWith(console: kind);
  }

  void setMetric(_VirtMetric metric) {
    state = state.copyWith(metric: metric);
  }

  void selectWindow(VirtHistoryWindow? window, Future<List<VirtStats>>? stored) {
    state = state.copyWith(window: window, stored: stored);
  }

  void bumpDetail() {
    state = state.copyWith(detailEpoch: state.detailEpoch + 1);
  }

  void switchTo(String guestId, {VirtGuestViewKind? view}) {
    final nextView = view ?? state.view;
    state = state.copyWith(
      guestId: guestId,
      view: nextView,
      kept: nextView.keepsDraft ? {nextView} : const {},
      console: null,
      window: null,
      stored: null,
      detailEpoch: state.detailEpoch + 1,
    );
  }
}

class _VirtGuestViewState extends ConsumerState<VirtGuestView> {
  final _stateKey = Object();

  late final (Object, String) _uiKey = (_stateKey, widget.guestId);
  _VirtGuestUiNotifier get _uiNotifier =>
      ref.read(_virtGuestUiProvider(_uiKey).notifier);
  _VirtGuestUiState get _uiRead => ref.read(_virtGuestUiProvider(_uiKey));

  /// A primary scroll controller for each view: the kept ones are in the
  /// tree together, and one controller shared by their scroll views is
  /// attached to several at once.
  final _scrolls = <VirtGuestViewKind, ScrollController>{};

  @override
  void dispose() {
    for (final c in _scrolls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<VirtGuestDetail>? _detail;
  String? _detailGuestId;

  /// The state [_detail] was fetched in. A guest that starts gains a display
  /// and interface names, so the detail is fetched again when this changes.
  /// Null where that state said neither (a backup, unknown).
  bool? _detailActive;

  /// The hardware revision [_detail] was fetched after, where this session
  /// has read the hardware: a disk, a NIC or a console added from the
  /// Hardware or Settings view changes it, and the detail is fetched again.
  String? _detailRevision;

  VirtHostNotifier get _notifier =>
      ref.read(virtHostProvider(widget.serverId).notifier);

  /// The revision of [guest]'s hardware as last read, where it has been
  /// read — watched, so a change saved from its views is seen here. Not
  /// read for this: the provider is kept once read, and the guest views
  /// read it themselves.
  String? _hardwareRevision(VirtGuest guest) {
    final provider = virtHardwareProvider(widget.serverId, guest.id);
    if (!ref.read(provider.exists)) return null;
    return ref.watch(provider.select((a) => a.value?.revision));
  }

  @override
  void didUpdateWidget(VirtGuestView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guestId != widget.guestId) {
      final nextGuestId = widget.guestId;
      Future.microtask(() {
        if (!mounted) return;
        _switchTo(nextGuestId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_virtGuestUiProvider(_uiKey));
    final st = ref.watch(virtHostProvider(widget.serverId));
    final guest = st.guest(ui.guestId);
    if (guest == null) {
      return Scaffold(
        appBar: _bar(st, null),
        body: st.data == null && st.error == null
            ? const Center(child: SizedLoading.medium)
            : EmptyPane(icon: Icons.view_in_ar_outlined, label: libL10n.empty),
      );
    }
    final state = st.displayState(guest);
    _syncDetail(guest, state, _hardwareRevision(guest));
    final busy = st.isBusy(guest.id) || state.isTransient;
    final views = VirtGuestViewKind.of(guest, st.data?.capabilities);
    // A view the guest does not have (a host that lost a capability, a guest
    // switched to a template): back to the overview.
    final view = views.contains(ui.view) ? ui.view : VirtGuestViewKind.overview;

    return Scaffold(
      appBar: _bar(st, guest),
      body: Column(
        children: [
          SizedBox(height: 3, child: busy ? const ProgressLine() : null),
          ?_buildTemplateBanner(guest),
          ?_buildPendingBanner(st, guest, state, view),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 3, 13, 7),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              // The detail says which consoles there are; with two, the
              // Console segment offers them as its second level.
              child: FutureBuilder<VirtGuestDetail>(
                future: _detail,
                builder: (_, snap) => SegmentedTabs<VirtGuestViewKind>(
                  selected: view,
                  onSelected: _uiNotifier.setView,
                  segments: [
                    for (final v in views)
                      SegmentedTab(
                        value: v,
                        label: v.labelFor(guest),
                        icon: v.iconFor(guest),
                        sub: v == VirtGuestViewKind.console
                            ? _consoleSub(snap.data?.consoles, state, ui.console)
                            : null,
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final v in views)
                  if (v == view || ui.kept.contains(v))
                    Visibility(
                      key: ValueKey(v),
                      visible: v == view,
                      maintainState: true,
                      child: PrimaryScrollController(
                        controller: _scrolls[v] ??= ScrollController(),
                        child: _buildView(v, st, guest, state, ui),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildView(
    VirtGuestViewKind view,
    VirtHostState st,
    VirtGuest guest,
    VirtGuestState state,
    _VirtGuestUiState ui,
  ) {
    return switch (view) {
      VirtGuestViewKind.overview => _buildOverview(st, guest, state, ui),
      VirtGuestViewKind.hardware => VirtHardwareView(
        key: ValueKey('hardware:${guest.id}'),
        serverId: widget.serverId,
        guest: guest,
        caps: st.data!.capabilities,
      ),
      VirtGuestViewKind.settings => VirtSettingsView(
        key: ValueKey('settings:${guest.id}'),
        serverId: widget.serverId,
        guest: guest,
        caps: st.data!.capabilities,
        onDelete: ({required removeDisks}) =>
            _delete(guest, removeDisks: removeDisks),
        onCloned: _openGuest,
      ),
      VirtGuestViewKind.backup => VirtBackupView(
        key: ValueKey('backup:${guest.id}'),
        serverId: widget.serverId,
        guest: guest,
        caps: st.data!.capabilities,
        onOpenGuest: _openGuest,
        onOpenJob: _openBackupJob,
      ),
      VirtGuestViewKind.snapshots => VirtSnapshotsView(
        key: ValueKey('snapshots:${guest.id}'),
        serverId: widget.serverId,
        guest: guest,
        state: state,
        caps: st.data!.capabilities,
      ),
      VirtGuestViewKind.console => VirtConsoleView(
        serverId: widget.serverId,
        guest: guest,
        state: state,
        detail: _detail,
        kind: ui.console,
        onStart: _startIfOffered(st, guest),
        onRetryDetail: () {
          _detail = _notifier.detail(guest.id);
          _uiNotifier.bumpDetail();
        },
      ),
    };
  }

  /// A template says so above its views, with the one action that is done
  /// with one: a clone. PVE refuses to start one (`you can't start a vm if
  /// it's a template`) and to change it, so the tab offers neither, and
  /// which view is on screen would otherwise look like a guest that is
  /// simply off.
  Widget? _buildTemplateBanner(VirtGuest guest) {
    if (!guest.template) return null;
    return Padding(
      key: const ValueKey('virt:template-banner'),
      padding: const EdgeInsets.fromLTRB(13, 3, 13, 0),
      child: CardX(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 7, 7, 7),
          child: Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 17,
                color: StatePalette.warn,
              ),
              UIs.width7,
              Expanded(child: Text(l10n.virtTemplateTip, style: UIs.text12)),
              if (_canClone(guest))
                Btn.text(
                  key: const ValueKey('virt:template-clone'),
                  text: libL10n.clone,
                  onTap: () => _uiNotifier.setView(VirtGuestViewKind.settings),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Whether this guest can be cloned at all: what the banner's button is
  /// for. Read from the host's capabilities, which this view watches.
  bool _canClone(VirtGuest guest) =>
      ref.read(virtHostProvider(widget.serverId)).data?.capabilities.clone ??
      false;

  /// The design's notice above the views: hardware changes waiting for the
  /// next start, and the restart that applies them. Only from a hardware
  /// read this session already has — the notice is not worth a round trip to
  /// the host for every guest opened.
  ///
  /// Reading `exists` does not subscribe: while the Hardware view is shown, it is
  /// what reads the hardware, and this watches it too, so the notice follows
  /// the first read and every one after it. Any other view is reached by a
  /// rebuild, which sees the read the Hardware view left.
  Widget? _buildPendingBanner(
    VirtHostState st,
    VirtGuest guest,
    VirtGuestState state,
    VirtGuestViewKind view,
  ) {
    if (!(st.data?.capabilities.hardware ?? false) || !state.isActive) {
      return null;
    }
    final provider = virtHardwareProvider(widget.serverId, guest.id);
    if (view != VirtGuestViewKind.hardware && !ref.read(provider.exists)) {
      return null;
    }
    final hw = ref.watch(provider).value;
    final pending = hw?.pending ?? const [];
    if (hw == null || pending.isEmpty) return null;
    final busy = st.isBusy(guest.id);
    final revert = st.data?.capabilities.hardwareRevert ?? false;
    return Padding(
      key: const ValueKey('hw:pending-banner'),
      padding: const EdgeInsets.fromLTRB(13, 3, 13, 0),
      child: CardX(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 3, 5, 3),
          child: Row(
            children: [
              const Icon(Icons.schedule, size: 17, color: StatePalette.warn),
              UIs.width7,
              Expanded(
                child: Text(l10n.virtHwPendingBanner, style: UIs.text12),
              ),
              // PVE keeps a list it can drop; each change can also be
              // dropped where the Hardware or Settings view shows it.
              // An icon beside the design's one button: two labels do not
              // fit a phone's width with the notice.
              if (revert)
                Btn.icon(
                  key: const ValueKey('hw:revert-all'),
                  text: l10n.virtHwRevertAll,
                  icon: const Icon(Icons.undo, size: 17),
                  onTap: busy ? null : () => _revertAll(guest, hw),
                ),
              Btn.text(
                key: const ValueKey('hw:restart-now'),
                text: l10n.virtHwRestartNow,
                onTap: busy ? null : () => _restartToApply(guest),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Drops every pending change, then reads the hardware again.
  ///
  /// PVE drops its list item by item; libvirt has no list, so the
  /// definition is written again from the running XML — which is what a
  /// `virsh` user does, and which the NVRAM file and the firmware survive
  /// ([VirtHwRevertPending]). What is discarded is shown first, the same
  /// rows the Hardware view shows under each field.
  Future<void> _revertAll(VirtGuest guest, VirtHardware hw) async {
    final revertPending = ref.read(
      virtHostProvider(widget.serverId).select(
        (s) => s.data?.capabilities.hardwareRevertPending ?? false,
      ),
    );
    final ok = await context.showSheet<bool>(
      title: revertPending
          ? l10n.virtHwRevertPendingTitle
          : l10n.virtHwRevertAll,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            revertPending
                ? l10n.virtHwRevertPendingBody(guest.name)
                : l10n.virtHwRevertAllAsk(guest.name),
            style: UIs.text13,
          ),
          const SizedBox(height: 7),
          for (final p in hw.pending)
            VirtFact(
              p.key,
              p.delete
                  ? '${p.current ?? ''} → ${libL10n.delete}'
                  : '${p.current ?? '—'} → ${p.pending ?? '—'}',
            ),
        ],
      ),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    try {
      if (revertPending) {
        await _notifier.revertPending(guest.id, hw);
      } else {
        await _notifier.changeHardware(
          guest.id,
          hw,
          VirtHwRevert([for (final p in hw.pending) p.key]),
        );
      }
      Toast.success(libL10n.success);
    } catch (e, s) {
      toastVirtError(e, s, 'Reverting pending changes');
    }
  }

  /// Terminal and Graphical, when the guest has both. Only while it is
  /// running: a stopped guest's console view offers to start it instead.
  SegmentedSub<VirtConsoleKind>? _consoleSub(
    Iterable<VirtConsoleKind>? consoles,
    VirtGuestState state,
    VirtConsoleKind? selected,
  ) {
    if (!state.isActive || consoles == null || consoles.length < 2) {
      return null;
    }
    return SegmentedSub(
      selected: consoles.contains(selected)
          ? selected!
          : VirtConsoleView.defaultKind(consoles),
      onSelected: _uiNotifier.setConsole,
      segments: [
        for (final kind in VirtConsoleKind.values)
          if (consoles.contains(kind))
            SegmentedTab(value: kind, label: kind.label, icon: kind.icon),
      ],
    );
  }

  /// The name, which of the host's guests it is when that is worth saying,
  /// and what can be done to it.
  PreferredSizeWidget _bar(VirtHostState st, VirtGuest? guest) {
    final guests = st.guests;
    final at = guest == null ? -1 : guests.indexOf(guest);
    final actions = guest == null
        ? const <VirtPowerAction>{}
        : st.actionsOf(guest);
    return SwitcherBar(
      leading: widget.leading,
      switcher: SessionSwitcherLabel(
        name: guest?.name ?? '',
        leading: guest == null ? null : VirtStateDot(st.displayState(guest)),
        position: widget.switcher && at >= 0 ? at + 1 : null,
        total: widget.switcher ? guests.length : 0,
        onTap: widget.switcher && guests.length > 1
            ? () => unawaited(_showGuests(st))
            : null,
      ),
      actions: [
        if (guest != null)
          for (final action in VirtPowerActionUi.barOrder)
            if (actions.contains(action))
              BarAction(
                key: ValueKey(action),
                icon: action.icon,
                label: action.label,
                destructive: action.destructive,
                onTap: () => unawaited(_onPower(guest, action)),
              ),
      ],
    );
  }

  VoidCallback? _startIfOffered(VirtHostState st, VirtGuest guest) {
    final actions = st.actionsOf(guest);
    final action = actions.contains(VirtPowerAction.start)
        ? VirtPowerAction.start
        : actions.contains(VirtPowerAction.resume)
        ? VirtPowerAction.resume
        : null;
    if (action == null) return null;
    return () => unawaited(_onPower(guest, action));
  }
}

extension on VirtGuestViewKind {
  String get label => switch (this) {
    VirtGuestViewKind.overview => l10n.virtOverview,
    VirtGuestViewKind.console => l10n.virtConsole,
    VirtGuestViewKind.hardware => l10n.virtHardware,
    VirtGuestViewKind.snapshots => l10n.virtSnapshots,
    VirtGuestViewKind.backup => libL10n.backup,
    VirtGuestViewKind.settings => libL10n.setting,
  };

  /// A container's hardware is its resources: CPU, memory, mount points.
  String labelFor(VirtGuest guest) =>
      this == VirtGuestViewKind.hardware && guest.kind == VirtGuestKind.lxc
      ? l10n.virtHwResources
      : label;

  IconData iconFor(VirtGuest guest) => switch (this) {
    VirtGuestViewKind.overview => Icons.monitor_heart_outlined,
    VirtGuestViewKind.console => guest.kind == VirtGuestKind.lxc
        ? Icons.terminal
        : Icons.desktop_windows_outlined,
    VirtGuestViewKind.hardware => Icons.memory,
    VirtGuestViewKind.snapshots => Icons.history,
    VirtGuestViewKind.backup => Icons.backup_outlined,
    VirtGuestViewKind.settings => Icons.tune,
  };
}

// --- Actions ---

extension _GuestActions on _VirtGuestViewState {
  Future<void> _restartToApply(VirtGuest guest) async {
    try {
      await _notifier.restartToApply(guest.id);
    } catch (e, s) {
      toastVirtError(e, s, 'Restarting to apply hardware changes');
    }
  }

  /// A guest this one made — a clone, a backup restored as new: where the
  /// tab has a list beside, it selects it; here alone, this view shows it,
  /// on its overview as the design does.
  void _openGuest(String guestId) {
    if (widget.onOpenGuest case final open?) {
      open(guestId);
      return;
    }
    _switchTo(guestId, view: VirtGuestViewKind.overview);
  }

  /// A backup job a plan of this guest's belongs to — one that takes other
  /// guests too, which the Backup section edits.
  void _openBackupJob(String jobId) {
    if (widget.onOpenBackupJob case final open?) {
      open(jobId);
      return;
    }
    unawaited(
      VirtBackupJobPage.route.go(
        context,
        VirtBackupJobArgs(serverId: widget.serverId, jobId: jobId),
      ),
    );
  }

  void _switchTo(String guestId, {VirtGuestViewKind? view}) {
    _detail = null;
    _detailGuestId = null;
    _detailActive = null;
    _detailRevision = null;
    _uiNotifier.switchTo(guestId, view: view);
  }

  /// Fetches the detail the first time, and again when the guest has started
  /// or stopped since, or its hardware was changed ([revision]).
  ///
  /// A guest seen to stop takes its consoles with it: what they showed is
  /// gone, and waiting out the idle time would only keep a notice coming for
  /// a screen that no longer exists. Only a stop the host reports: a backup
  /// runs beside a running guest, and an unknown state says nothing either
  /// way, so neither closes a console nor fetches the detail again.
  void _syncDetail(VirtGuest guest, VirtGuestState state, String? revision) {
    final known = state.isActive || state == VirtGuestState.stopped;
    final active = known ? state.isActive : null;
    final hardwareChanged = revision != null && revision != _detailRevision;
    if (_detail != null &&
        _detailGuestId == guest.id &&
        !hardwareChanged &&
        (!known || _detailActive == active)) {
      return;
    }
    if (_detailGuestId == guest.id &&
        _detailActive == true &&
        state == VirtGuestState.stopped) {
      final container = ProviderScope.containerOf(context, listen: false);
      final serverId = widget.serverId;
      final guestId = guest.id;
      // After the frame: this runs while the view is being built.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => VirtConsoleConnect.closeAll(
          container,
          serverId: serverId,
          guestId: guestId,
        ),
      );
    }
    if (known || _detail == null || _detailGuestId != guest.id) {
      _detailActive = active;
    }
    _detailGuestId = guest.id;
    _detailRevision = revision;
    _detail = _notifier.detail(guest.id);
  }

  /// Deletes the stopped [guest], asked twice in its Settings view: the
  /// view keeps it until it is off, and PVE's protection off.
  Future<void> _delete(VirtGuest guest, {required bool removeDisks}) async {
    try {
      await _notifier.delete(guest.id, removeDisks: removeDisks);
      Toast.success(l10n.virtDeleted(guest.name));
      // Only while this still shows it: a view closed since, or moved to
      // another guest, would close what the user went to instead.
      if (mounted && _uiRead.guestId == guest.id) widget.onDeleted?.call();
    } catch (e, s) {
      toastVirtError(e, s, 'Deleting a guest');
    }
  }

  /// Asks, then acts. The action that loses the guest's unsaved state is
  /// asked in red.
  Future<void> _onPower(VirtGuest guest, VirtPowerAction action) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${action.label} ${guest.name}')),
      actions: action.destructive ? Btnx.cancelRedOk : Btnx.cancelOk,
    );
    if (ok != true || !mounted) return;
    try {
      await _notifier.power(guest.id, action);
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization power action');
    }
  }

  /// The host's other guests, for the layout with no list beside this.
  Future<void> _showGuests(VirtHostState st) async {
    final guests = st.guests;
    final currentId = _uiRead.guestId;
    final picked = await showRowsSheet<String>(
      context,
      rows: (ctx) => [
        for (final g in guests)
          ListTile(
            selected: g.id == currentId,
            leading: VirtStateDot(st.displayState(g), size: 9),
            title: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(st.displayState(g).label, style: UIs.textGrey),
            onTap: () => Navigator.of(ctx).pop(g.id),
          ),
      ],
    );
    if (picked == null || !mounted || picked == _uiRead.guestId) return;
    _switchTo(picked);
  }

  void _selectWindow(VirtHistoryWindow? window) {
    final guestId = _uiRead.guestId;
    _uiNotifier.selectWindow(
      window,
      window == null ? null : _notifier.history(guestId, window: window),
    );
  }
}
