import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/virt/backup_jobs.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/create.dart';
import 'package:server_box/view/page/virt/guest.dart';
import 'package:server_box/view/page/virt/host_error.dart';
import 'package:server_box/view/page/virt/hosts.dart';
import 'package:server_box/view/page/virt/network.dart';
import 'package:server_box/view/page/virt/resources.dart';
import 'package:server_box/view/page/virt/storage.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/progress_line.dart';
import 'package:server_box/view/widget/swap_switcher.dart';

part 'list.dart';

/// What the list column is showing. Storage, network and backup are offered
/// where the host's capabilities say (`VirtCapabilities.storage` /
/// `.network` / `.backupJobs`); a section the host does not have is not
/// drawn at all, so the shape of the tab follows the host.
enum VirtSection { guests, storage, network, backup }

/// The Virtualization tab: libvirt/KVM and Proxmox VE hosts and their guests.
///
/// The subject is a host. Its guests are the list; a guest's overview,
/// console and snapshots are the detail beside it, or a page over it on a
/// narrow window — the host's guest list is what a single column is for, and
/// the other hosts are behind the switcher at its head. The Storage and
/// Network sections swap the list for the host's pools or networks, the same
/// way.
class VirtTabPage extends ConsumerStatefulWidget {
  const VirtTabPage({super.key});

  @override
  ConsumerState<VirtTabPage> createState() => _VirtTabPageState();
}

const _tabUnset = Object();

final class _VirtTabState {
  const _VirtTabState({
    this.hostId,
    this.selectionHostId,
    this.section = VirtSection.guests,
    this.guestId,
    this.poolId,
    this.netId,
    this.jobId,
    this.creating = false,
    this.showHosts = false,
  });

  final String? hostId;
  final String? selectionHostId;
  final VirtSection section;
  final String? guestId;
  final String? poolId;
  final String? netId;
  final String? jobId;
  final bool creating;
  final bool showHosts;

  _VirtTabState copyWith({
    Object? hostId = _tabUnset,
    Object? selectionHostId = _tabUnset,
    VirtSection? section,
    Object? guestId = _tabUnset,
    Object? poolId = _tabUnset,
    Object? netId = _tabUnset,
    Object? jobId = _tabUnset,
    bool? creating,
    bool? showHosts,
  }) => _VirtTabState(
    hostId: identical(hostId, _tabUnset) ? this.hostId : hostId as String?,
    selectionHostId: identical(selectionHostId, _tabUnset)
        ? this.selectionHostId
        : selectionHostId as String?,
    section: section ?? this.section,
    guestId: identical(guestId, _tabUnset) ? this.guestId : guestId as String?,
    poolId: identical(poolId, _tabUnset) ? this.poolId : poolId as String?,
    netId: identical(netId, _tabUnset) ? this.netId : netId as String?,
    jobId: identical(jobId, _tabUnset) ? this.jobId : jobId as String?,
    creating: creating ?? this.creating,
    showHosts: showHosts ?? this.showHosts,
  );
}

final _virtTabProvider = NotifierProvider.autoDispose
    .family<_VirtTabNotifier, _VirtTabState, Object>(_VirtTabNotifier.new);

final class _VirtTabNotifier extends Notifier<_VirtTabState> {
  _VirtTabNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _VirtTabState build() => const _VirtTabState();

  _VirtTabState _baseForHost(String? hostId) {
    if (state.selectionHostId == hostId) return state;
    return state.copyWith(
      selectionHostId: hostId,
      guestId: null,
      poolId: null,
      netId: null,
      jobId: null,
      creating: false,
    );
  }

  void selectHost(String id, {VirtCapabilities? caps}) {
    final section = caps != null && !state.section.availableOn(caps)
        ? VirtSection.guests
        : state.section;
    state = state.copyWith(
      hostId: id,
      selectionHostId: id,
      section: section,
      guestId: null,
      poolId: null,
      netId: null,
      jobId: null,
      creating: false,
      showHosts: false,
    );
  }

  void syncHost(String? hostId, {VirtCapabilities? caps}) {
    if (state.selectionHostId == hostId) return;
    final base = _baseForHost(hostId);
    final section = caps != null && !base.section.availableOn(caps)
        ? VirtSection.guests
        : base.section;
    state = base.copyWith(section: section);
  }

  void toggleShowHosts() {
    state = state.copyWith(showHosts: !state.showHosts);
  }

  void selectSection(String? hostId, VirtSection section) {
    state = _baseForHost(hostId).copyWith(section: section, creating: false);
  }

  void clampSection(VirtCapabilities caps) {
    if (state.section.availableOn(caps)) return;
    state = state.copyWith(section: VirtSection.guests, creating: false);
  }

  void setCreating(String? hostId, VirtSection section, bool creating) {
    state = _baseForHost(hostId).copyWith(section: section, creating: creating);
  }

  void cancelCreating() {
    state = state.copyWith(creating: false);
  }

  void closeDetail(VirtSection section) {
    state = switch (section) {
      VirtSection.guests => state.copyWith(creating: false, guestId: null),
      VirtSection.storage => state.copyWith(creating: false, poolId: null),
      VirtSection.network => state.copyWith(creating: false, netId: null),
      VirtSection.backup => state.copyWith(creating: false, jobId: null),
    };
  }

  void openGuest(String hostId, String guestId) {
    state = _baseForHost(hostId).copyWith(
      section: VirtSection.guests,
      guestId: guestId,
      creating: false,
    );
  }

  void openBackupJob(String hostId, String jobId) {
    state = _baseForHost(hostId).copyWith(
      section: VirtSection.backup,
      jobId: jobId,
      creating: false,
    );
  }

  void openResource(String hostId, VirtSection section, String id) {
    final base = _baseForHost(hostId).copyWith(
      section: section,
      creating: false,
    );
    state = switch (section) {
      VirtSection.guests => base.copyWith(guestId: id),
      VirtSection.storage => base.copyWith(poolId: id),
      VirtSection.network => base.copyWith(netId: id),
      VirtSection.backup => base.copyWith(jobId: id),
    };
  }

  void clearSectionId(VirtSection section) {
    state = switch (section) {
      VirtSection.guests => state.copyWith(guestId: null),
      VirtSection.storage => state.copyWith(poolId: null),
      VirtSection.network => state.copyWith(netId: null),
      VirtSection.backup => state.copyWith(jobId: null),
    };
  }
}

class _VirtTabPageState extends ConsumerState<VirtTabPage>
    with AutomaticKeepAliveClientMixin {
  final _stateKey = Object();
  final _search = InlineSearchController();

  _VirtTabNotifier get _uiNotifier =>
      ref.read(_virtTabProvider(_stateKey).notifier);

  /// Kept alive like the other home tabs: switching away and back keeps the
  /// host and guest chosen, and a graphical console open here stays open —
  /// paused while another tab is on screen (`currentHomeTabProvider`, read by
  /// the console view), rather than closed with the page.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A request made before this tab existed — the PVE card on a server's
      // page, which switches here — is waiting already. After the frame,
      // because clearing it is a provider write, which a build may not make.
      _drainRequest();
      // The first listing asks the servers not asked yet that are connected
      // or connecting anyway — a probe is a connection, and one the user did
      // not ask for must not open a server they keep closed. The rest are
      // behind "Check this server" and "Check all". Cached for the session by
      // the provider, so coming back here asks nobody again.
      unawaited(
        ref.read(virtHostsProvider.notifier).probeAll(onlyConnected: true),
      );
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(virtHostRequestProvider, (_, _) => _drainRequest());
    ref.listen(virtHostsProvider, (_, next) {
      final resolved = _resolveHost(next, ref.read(_virtTabProvider(_stateKey)).hostId);
      final resolvedCaps = resolved == null
          ? null
          : ref.read(virtHostProvider(resolved)).data?.capabilities;
      _uiNotifier.syncHost(resolved, caps: resolvedCaps);
    });
    final ui = ref.watch(_virtTabProvider(_stateKey));
    final hosts = ref.watch(virtHostsProvider);
    // Watched here, on this page's element: the list builder below runs on
    // the pane's, where a watch would subscribe the wrong widget.
    final servers = ref.watch(serversProvider).servers;
    final hostId = _resolveHost(hosts, ui.hostId);
    final caps = hostId == null
        ? null
        : ref.watch(
            virtHostProvider(hostId).select((s) => s.data?.capabilities),
          );
    if (hostId != null) {
      ref.listen(
        virtHostProvider(hostId).select((s) => s.data?.capabilities),
        (_, nextCaps) {
          if (nextCaps != null) _uiNotifier.clampSection(nextCaps);
        },
      );
    }
    // Before anything reads the selection: what was open belongs to the host
    // shown before, whether it was switched away from or went away.
    final sameHost = hostId != null && ui.selectionHostId == hostId;
    final rawSection = sameHost ? ui.section : VirtSection.guests;
    // A section the host does not have (the host changed, or its answer
    // did) is the guests, which every host has — here, where the list, the
    // detail and every action read it, so none of them acts on the other.
    // Kept while the host's answer is not in yet.
    final section = caps != null && !rawSection.availableOn(caps)
        ? VirtSection.guests
        : rawSection;
    final creating = sameHost && ui.creating && section == rawSection;
    final openId = !sameHost
        ? null
        : switch (section) {
            VirtSection.guests => ui.guestId,
            VirtSection.storage => ui.poolId,
            VirtSection.network => ui.netId,
            VirtSection.backup => ui.jobId,
          };
    final guestId = sameHost ? ui.guestId : null;
    final refreshing = hostId != null && _refreshing(hostId, section);

    return PaneSettings.listenAll((paneWidth, paneCollapsed) {
      return AdaptivePanes.detail(
        listWidth: paneWidth,
        onListWidthChanged: PaneSettings.saveWidth,
        collapsed: paneCollapsed,
        onCollapsedChanged: PaneSettings.saveCollapsed,
        collapseTooltip: libL10n.fold,
        expandTooltip: libL10n.open,
        // Null whenever nothing is open, so a return to the host's own
        // column animates as a way back. Keyed on the host and the section
        // as well, because the same id on two hosts is two different guests
        // and a pool may share a network's name.
        detailId: hostId == null
            ? null
            : creating
            ? '$hostId/${section.name}/create'
            : openId == null
            ? null
            : '$hostId/${section.name}/$openId',
        onCloseDetail: () => _uiNotifier.closeDetail(section),
        // A widget with its own `ref`: this builder runs on the pane's
        // element, not this page's.
        detailBuilder: (_) => _buildDetail(hostId, section, creating, openId),
        listBuilder: (_, split) => _buildList(
          hosts,
          servers,
          hostId,
          split,
          caps,
          refreshing,
          section: section,
          openId: openId,
          guestId: guestId,
          showHosts: ui.showHosts,
        ),
      );
    });
  }

  /// The host on screen: the one chosen, while it is still a host, otherwise
  /// the first. A host can stop being one — its PVE row deleted, a re-probe
  /// that no longer finds virsh — and the tab moves on rather than showing a
  /// server that has nothing here.
  String? _resolveHost(VirtHostsState hosts, String? chosen) {
    if (chosen != null && hosts.hosts.containsKey(chosen)) return chosen;
    return hosts.hostIds.firstOrNull;
  }

  Widget _buildDetail(
    String? hostId,
    VirtSection section,
    bool creating,
    String? openId,
  ) {
    if (creating && hostId != null) {
      final key = ValueKey('$hostId/${section.name}/create');
      void cancel() => _uiNotifier.cancelCreating();
      return switch (section) {
        VirtSection.guests => VirtCreateView(
          key: key,
          serverId: hostId,
          onCancel: cancel,
          onCreated: (id) =>
              _uiNotifier.openResource(hostId, VirtSection.guests, id),
        ),
        VirtSection.storage => VirtPoolCreateView(
          key: key,
          serverId: hostId,
          onCancel: cancel,
          onCreated: (id) =>
              _uiNotifier.openResource(hostId, VirtSection.storage, id),
        ),
        VirtSection.network => VirtNetworkCreateView(
          key: key,
          serverId: hostId,
          onCancel: cancel,
          onCreated: (id) =>
              _uiNotifier.openResource(hostId, VirtSection.network, id),
        ),
        // A new backup job is the editor with no id, saved into the list.
        VirtSection.backup => VirtBackupJobView(
          key: key,
          serverId: hostId,
          jobId: null,
          leading: BackButton(onPressed: cancel),
          onDeleted: cancel,
        ),
      };
    }
    final id = openId;
    if (hostId == null || id == null) {
      return EmptyPane(icon: section.icon);
    }
    final key = ValueKey('$hostId/${section.name}/$id');
    return switch (section) {
      VirtSection.guests => VirtGuestView(
        key: key,
        serverId: hostId,
        guestId: id,
        onDeleted: () => _uiNotifier.clearSectionId(VirtSection.guests),
        onOpenGuest: (guestId) => _openGuest(hostId, guestId, true),
        // The job in the Backup section, beside its list; the guest stays
        // open under the guests section for the way back.
        onOpenBackupJob: (jobId) => _uiNotifier.openBackupJob(hostId, jobId),
      ),
      VirtSection.storage => VirtPoolView(
        key: key,
        serverId: hostId,
        poolId: id,
        onDeleted: () => _uiNotifier.clearSectionId(VirtSection.storage),
      ),
      VirtSection.network => VirtNetworkView(
        key: key,
        serverId: hostId,
        netId: id,
        onOpenGuest: (guestId) => _openGuest(hostId, guestId, true),
        onDeleted: () => _uiNotifier.clearSectionId(VirtSection.network),
      ),
      VirtSection.backup => VirtBackupJobView(
        key: key,
        serverId: hostId,
        jobId: id,
        onSwitch: (jobId) =>
            _uiNotifier.openResource(hostId, VirtSection.backup, jobId),
        onDeleted: () => _uiNotifier.clearSectionId(VirtSection.backup),
      ),
    };
  }
}

extension VirtSectionUi on VirtSection {
  IconData get icon => switch (this) {
    VirtSection.guests => Icons.view_in_ar_outlined,
    VirtSection.storage => Icons.storage_outlined,
    VirtSection.network => Icons.lan_outlined,
    VirtSection.backup => Icons.backup_outlined,
  };

  /// Whether a host with [caps] has this section.
  bool availableOn(VirtCapabilities caps) => switch (this) {
    VirtSection.guests => true,
    VirtSection.storage => caps.storage,
    VirtSection.network => caps.network,
    VirtSection.backup => caps.backupJobs,
  };
}

// --- Actions ---

extension _Actions on _VirtTabPageState {
  void _drainRequest() {
    final id = ref.read(virtHostRequestProvider);
    if (id == null) return;
    ref.read(virtHostRequestProvider.notifier).done();
    _selectHost(id);
  }

  void _selectHost(String id) {
    if (!mounted) return;
    final caps = ref.read(virtHostProvider(id)).data?.capabilities;
    _uiNotifier.selectHost(id, caps: caps);
  }

  void _selectSection(String? hostId, VirtSection section) {
    _uiNotifier.selectSection(hostId, section);
  }

  /// The form for a new guest, pool, network or backup job — whichever the
  /// section on screen lists: beside the list with two columns, over it with
  /// one — and then what was made, as it would be opened from the list.
  Future<void> _startCreate(
    String hostId,
    VirtSection section,
    bool split,
  ) async {
    if (split) {
      _uiNotifier.setCreating(hostId, section, true);
      return;
    }
    if (section == VirtSection.backup) {
      await VirtBackupJobPage.route.go(
        context,
        VirtBackupJobArgs(serverId: hostId),
      );
      return;
    }
    final id = switch (section) {
      VirtSection.guests => await VirtCreatePage.route.go(
        context,
        VirtCreateArgs(serverId: hostId),
      ),
      VirtSection.storage || VirtSection.network =>
        await VirtResourceCreatePage.route.go(
          context,
          VirtResourceCreateArgs(
            serverId: hostId,
            network: section == VirtSection.network,
          ),
        ),
      VirtSection.backup => null,
    };
    if (id == null || !mounted) return;
    _openResource(hostId, section, id, false);
  }

  /// Opens [guestId]: beside the list with two columns, over it with one.
  /// From another section (a guest on a network), with the guest list.
  void _openGuest(String hostId, String guestId, bool split) {
    if (split) {
      _uiNotifier.openGuest(hostId, guestId);
      return;
    }
    VirtGuestPage.route.go(
      context,
      VirtGuestArgs(serverId: hostId, guestId: guestId),
    );
  }

  /// Opens the pool or network [id] of the section on screen, as [_openGuest]
  /// opens a guest.
  void _openResource(
    String hostId,
    VirtSection section,
    String id,
    bool split,
  ) {
    if (split) {
      _uiNotifier.openResource(hostId, section, id);
      return;
    }
    switch (section) {
      case VirtSection.guests:
        _openGuest(hostId, id, split);
      case VirtSection.storage:
        VirtPoolPage.route.go(
          context,
          VirtResourceArgs(serverId: hostId, id: id),
        );
      case VirtSection.network:
        VirtNetworkPage.route.go(
          context,
          VirtResourceArgs(serverId: hostId, id: id),
        );
      case VirtSection.backup:
        VirtBackupJobPage.route.go(
          context,
          VirtBackupJobArgs(serverId: hostId, jobId: id),
        );
    }
  }

  /// Whether what the refresh button asks for is being read: the host, and
  /// the section on screen's own list. Watched on this page's element — see
  /// `build`.
  bool _refreshing(String hostId, VirtSection section) {
    if (ref.watch(virtHostProvider(hostId).select((s) => s.loading))) {
      return true;
    }
    return switch (section) {
      VirtSection.guests => false,
      VirtSection.storage => ref.watch(
        virtStoragePoolsProvider(hostId).select((a) => a.isLoading),
      ),
      VirtSection.network => ref.watch(
        virtNetworksProvider(hostId).select((a) => a.isLoading),
      ),
      VirtSection.backup => ref.watch(
        virtBackupJobsProvider(hostId).select((a) => a.isLoading),
      ),
    };
  }

  /// Asks the host again, and what the section on screen lists with it.
  void _refresh(String hostId, VirtSection section, String? guestId) {
    unawaited(ref.read(virtHostProvider(hostId).notifier).refresh());
    switch (section) {
      case VirtSection.guests:
        // The open guest's configuration too: a pull does that on a touch
        // screen, and a pointer has no pull — this button is its refresh.
        if (guestId case final id?) {
          ref.invalidate(virtHardwareProvider(hostId, id));
          // PVE's cloud-init is in the same configuration. A draft stays on
          // the read it was made from.
          ref.invalidate(virtCloudInitProvider(hostId, id));
        }
      case VirtSection.storage:
        ref.invalidate(virtStoragePoolsProvider(hostId));
      case VirtSection.network:
        ref.invalidate(virtNetworksProvider(hostId));
      case VirtSection.backup:
        ref.invalidate(virtBackupJobsProvider(hostId));
    }
  }

  /// Probes [serverId] and, if it turns out to be a host, shows it — asking
  /// is what someone does when they expect it to be one.
  ///
  /// True when it is one.
  Future<bool> _check(String serverId) async {
    final notifier = ref.read(virtHostsProvider.notifier);
    await notifier.probe(serverId, force: true);
    if (!mounted) return false;
    final hosts = ref.read(virtHostsProvider);
    if (hosts.probes[serverId]?.status == VirtProbeStatus.pve) {
      return _setUpPve(serverId);
    }
    if (!hosts.hosts.containsKey(serverId)) return false;
    _selectHost(serverId);
    return true;
  }

  /// Offers the server editor's PVE group for a server found running PVE
  /// with no API access configured, and shows the host once it is.
  ///
  /// True when it became a host.
  Future<bool> _setUpPve(String serverId) async {
    final spi = ref.read(serversProvider).servers[serverId];
    if (spi == null) return false;
    final line = ref.read(virtHostsProvider).probes[serverId]?.pve;
    final version = RegExp(r'pve-manager/([^/\s]+)').firstMatch(line ?? '');
    final go = await context.showSheet<bool>(
      title: 'Proxmox VE',
      child: Text(
        l10n.virtPveSetupTip(
          version == null ? 'Proxmox VE' : 'Proxmox VE ${version[1]}',
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.text(text: libL10n.setting, onTap: () => context.popSheet(true)),
      ],
    );
    if (go != true || !mounted) return false;
    await ServerEditPage.route.go(
      context,
      args: ServerEditArgs(spi, section: ServerEditSection.pve),
    );
    if (!mounted) return false;
    if (!ref.read(virtHostsProvider).hosts.containsKey(serverId)) return false;
    _selectHost(serverId);
    return true;
  }

  /// The host switcher, where there is no column to open it in.
  Future<void> _showHostSheet(String? hostId) async {
    await showResizableSheet<void>(
      context,
      builder: (sheetContext) => VirtHostPicker(
        selectedId: hostId,
        onSelect: (id) {
          Navigator.of(sheetContext).pop();
          _selectHost(id);
        },
        // A server that turns out to be a host is shown at once, so the
        // sheet has done its job.
        onCheck: (id) async {
          final found = await _check(id);
          if (found && sheetContext.mounted) Navigator.of(sheetContext).pop();
          return found;
        },
        onSetUpPve: (id) async {
          final found = await _setUpPve(id);
          if (found && sheetContext.mounted) Navigator.of(sheetContext).pop();
          return found;
        },
      ),
    );
  }
}
