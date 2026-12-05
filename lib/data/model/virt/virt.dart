import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/virt/ffi_num.dart';
import 'package:server_box/data/model/virt/version.dart';
import 'package:server_box/src/rust/api/virt_view.dart' as vv;

part 'virt.freezed.dart';

/// Which kind of hypervisor manager a virtualization host is reached as.
enum VirtHostKind {
  /// Proxmox VE, through its HTTP API (`/api2/json`).
  pve,

  /// libvirt, through `virsh` run on the server.
  libvirt,
}

enum VirtGuestKind { qemu, lxc }

/// A guest's state as the Virtualization tab shows it.
///
/// Mapped from PVE's `status` + `lock` and from libvirt's state + reason — see
/// `PveResources.stateOf` and `LibvirtBackend`. [rebooting] is never reported
/// by either API: it is what a guest reads as while this app has a reboot in
/// flight (`VirtHostState.displayState`).
enum VirtGuestState {
  running,
  paused,
  stopped,
  starting,
  stopping,
  rebooting,
  migrating,
  backup,
  unknown;

  /// Something is running: the guest holds CPU and memory on the host.
  bool get isActive => switch (this) {
    running || paused || starting || stopping || rebooting || migrating => true,
    stopped || backup || unknown => false,
  };

  /// In the middle of a change; the UI shows progress rather than actions.
  bool get isTransient => switch (this) {
    starting || stopping || rebooting || migrating || backup => true,
    running || paused || stopped || unknown => false,
  };
}

/// Power actions. Which of them a guest offers is [VirtGuest.actions], decided
/// by the backend from its state and the host's [VirtCapabilities].
enum VirtPowerAction {
  start,

  /// ACPI shutdown request; the guest may ignore it.
  shutdown,

  /// ACPI reboot request.
  reboot,

  /// Stops the guest at once, like pulling the plug (PVE `stop`, libvirt
  /// `destroy`).
  forceStop,

  /// Pauses the vCPUs; memory stays allocated.
  suspend,
  resume;

  /// Loses the guest's unsaved state, so the UI asks more insistently.
  bool get destructive => this == forceStop;

  /// What a guest in [state] offers.
  ///
  /// [pause] is whether suspend and resume exist for this guest at all (the
  /// host's `VirtCapabilities.pause`, and not PVE containers). [resumable]
  /// false is a paused guest that `resume` does not wake — libvirt's
  /// `pmsuspended`, which needs `dompmwakeup`. A guest in the middle of a
  /// transition can still be force-stopped, which is the way out of a
  /// shutdown the guest ignores; one held by a backup or a migration offers
  /// nothing.
  static Set<VirtPowerAction> offered(
    VirtGuestState state, {
    required bool pause,
    bool resumable = true,
  }) => switch (state) {
    VirtGuestState.running => {
      shutdown,
      reboot,
      forceStop,
      if (pause) suspend,
    },
    VirtGuestState.paused => {
      if (pause && resumable) resume,
      forceStop,
    },
    VirtGuestState.stopped => {start},
    VirtGuestState.starting ||
    VirtGuestState.stopping ||
    VirtGuestState.rebooting => {forceStop},
    VirtGuestState.migrating ||
    VirtGuestState.backup ||
    VirtGuestState.unknown => {},
  };

  /// The state a guest reads as while this action is in flight.
  VirtGuestState get transientState => switch (this) {
    start || resume => VirtGuestState.starting,
    shutdown || forceStop || suspend => VirtGuestState.stopping,
    reboot => VirtGuestState.rebooting,
  };
}

/// One machine of a host: a PVE cluster node, or the libvirt host itself.
///
/// Every figure is nullable: libvirt's overview does not read the host's own
/// CPU and memory (the server's status page has them), and PVE omits them for
/// an offline node.
@freezed
abstract class VirtNode with _$VirtNode {
  const factory VirtNode({
    required String name,
    @Default(true) bool online,

    /// Fraction of [maxCpu] in use, 0..1.
    double? cpu,
    int? maxCpu,
    int? memUsed,
    int? memTotal,
    Duration? uptime,
  }) = _VirtNode;

}

/// A virtualization host: one server, and what manages its guests.
@freezed
abstract class VirtHost with _$VirtHost {
  const VirtHost._();

  const factory VirtHost({
    required String serverId,
    required VirtHostKind kind,

    /// PVE's release (`8.2`), or libvirt's library version (`10.0.0`).
    String? version,

    /// The hypervisor as the host names it, e.g. `QEMU 8.2.2`. libvirt only.
    String? hypervisor,
    @Default(<VirtNode>[]) List<VirtNode> nodes,
  }) = _VirtHost;


  /// More than one node, so a guest's node is worth naming.
  bool get isCluster => nodes.length > 1;

  /// The oldest PVE release this app was tested against.
  static const pveTested = [8, 0];

  /// A PVE host older than [pveTested]: shown, with a notice that it was not
  /// tested there. Not refused — PVE 7's API is the same for what this app
  /// asks, and a version it cannot read says nothing either way.
  bool get pveUntested =>
      kind == VirtHostKind.pve &&
      version != null &&
      isVersionLessThan(version!, pveTested);
}

/// One VM or container.
@freezed
abstract class VirtGuest with _$VirtGuest {
  const VirtGuest._();

  const factory VirtGuest({
    /// Stable within the host: PVE `qemu/100`, libvirt the domain's UUID.
    required String id,
    required String name,
    required VirtGuestKind kind,
    required VirtGuestState state,

    /// The raw detail behind [state], for display and for decisions the
    /// state alone cannot make: PVE's `lock` (`backup`, `snapshot`, ...) or
    /// QEMU status (`prelaunch`, `io-error`), libvirt's reason (`crashed`,
    /// `pmsuspended`, `user`, ...). Null when there is nothing to add.
    String? stateReason,

    /// PVE's numeric id.
    int? vmid,

    /// The PVE node the guest is on.
    String? node,
    int? vcpu,

    /// Memory assigned to the guest, bytes.
    int? memBytes,
    Duration? uptime,
    @Default(<String>[]) List<String> tags,

    /// A PVE template: not a guest that runs, and offers no actions.
    @Default(false) bool template,

    /// Starts with the host (libvirt autostart, PVE `onboot` is not in the
    /// resource list and is left null).
    bool? autostart,

    /// The power actions this guest offers now.
    @Default(<VirtPowerAction>{}) Set<VirtPowerAction> actions,
  }) = _VirtGuest;

}

/// One reading of a guest's usage. Throughputs are rates, bytes per second.
///
/// Null means "not measured": a stopped guest, a first sample with nothing to
/// diff against, a counter the host does not report. Never read as zero.
@freezed
abstract class VirtStats with _$VirtStats {
  const factory VirtStats({
    required DateTime at,

    /// Percent of the guest's own vCPUs, 0..100.
    double? cpu,
    int? memUsed,
    int? memTotal,
    int? diskUsed,
    int? diskTotal,
    double? diskRead,
    double? diskWrite,
    double? netIn,
    double? netOut,
  }) = _VirtStats;

}

/// What the app can do with a host. The UI shows or hides by these, never by
/// [VirtHostKind].
///
/// They describe this build's support, not the hypervisor's in general:
/// PVE has backups, but until the app manages them [backup] is false.
@freezed
abstract class VirtCapabilities with _$VirtCapabilities {
  const factory VirtCapabilities({
    @Default(false) bool lxc,
    @Default(false) bool pause,

    /// Snapshots can be listed, taken, reverted to and deleted.
    @Default(false) bool snapshots,

    /// A snapshot of an active guest always holds its memory, with no way to
    /// leave it out (libvirt's internal snapshots: QEMU refuses one without).
    /// Otherwise it is the user's choice, where the guest is not a container.
    @Default(false) bool snapshotMemoryRequired,

    /// A disk-only external snapshot can be taken while the guest runs,
    /// leaving it on a qcow2 chain (libvirt). The form offers it beside the
    /// internal one, and the snapshot view shows the chain.
    @Default(false) bool snapshotExternal,

    /// Taking a snapshot can be refused before it is asked for, with the
    /// host's own answer about the guest's storage (PVE `feature`): the form
    /// says so rather than starting a task that fails.
    @Default(false) bool snapshotSupported,

    /// Storage pools and their volumes can be listed.
    @Default(false) bool storage,

    /// Networks and the guests on them can be listed.
    @Default(false) bool network,

    /// Guests can be backed up now, their backups listed, restored and
    /// deleted, and the backup jobs that take them read (PVE `vzdump`).
    @Default(false) bool backup,

    /// Guests can be cloned: libvirt copying each disk or making it empty,
    /// PVE a full clone.
    @Default(false) bool clone,

    /// A template can be cloned as a linked clone, sharing its disks (PVE).
    @Default(false) bool linkedClone,

    /// A stopped guest can be turned into a template, and a template cannot
    /// be turned back (PVE). libvirt has no such thing: a domain is a domain.
    @Default(false) bool template,

    /// A clone's disks can be sent to a storage the source's are not on, and
    /// a clone can be made on another node of the cluster (PVE `storage` and
    /// `target`; libvirt `vol-create-from` into another pool).
    @Default(false) bool cloneTarget,

    /// Backup jobs are the datacenter's and can be listed, made, edited,
    /// deleted and run from the app (PVE `/cluster/backup`).
    @Default(false) bool backupJobs,

    /// More than one node: guests are grouped by node.
    @Default(false) bool cluster,

    /// A serial console in a terminal session (`virsh console`).
    @Default(false) bool serialConsole,

    /// A graphical (VNC) console.
    @Default(false) bool vncConsole,

    /// A text console through PVE's `termproxy`.
    @Default(false) bool termConsole,

    /// The host keeps a usage history, so a chart can show the last hour at
    /// once (PVE `rrddata`). Without it the chart fills from this session's
    /// samples.
    @Default(false) bool storedHistory,

    /// Guests can be created (VMs; containers too where [lxc]) and deleted.
    @Default(false) bool create,

    /// Deleting a guest can keep its disks. PVE's cannot: a guest's own
    /// volumes go with it.
    @Default(false) bool deleteKeepsDisks,

    /// A guest's hardware can be read and changed (the Hardware view).
    @Default(false) bool hardware,

    /// Pending changes can be dropped before they apply (PVE `revert`).
    /// libvirt keeps no such list: what is pending is the difference between
    /// two definitions.
    @Default(false) bool hardwareRevert,

    /// Every pending change can be discarded at once, by writing the
    /// definition again from the running one (libvirt; see
    /// [VirtHwRevertPending]). PVE drops them item by item instead.
    @Default(false) bool hardwareRevertPending,

    /// Pools (PVE: storages) can be added, stopped or disabled, started or
    /// enabled, and removed; volumes created and deleted in them.
    @Default(false) bool storageEdit,

    /// The pool types a new pool can be: libvirt `dir`, `netfs`, `logical`;
    /// PVE `dir`, `lvmthin`, `nfs`, `zfspool`. Empty where none can be made.
    @Default(<String>[]) List<String> poolTypes,

    /// A pool starts with the host or not (libvirt `pool-autostart`).
    @Default(false) bool poolAutostart,

    /// Removing a pool can delete what it is on too (libvirt `pool-delete`:
    /// an empty directory, a mount point).
    @Default(false) bool poolDeleteStorage,

    /// A volume can be grown and copied in its pool (libvirt `vol-resize`,
    /// `vol-clone`). PVE grows a disk only as a guest's.
    @Default(false) bool volumeResize,
    @Default(false) bool volumeClone,

    /// A file from this device can be uploaded into a pool: PVE's upload,
    /// or libvirt's `vol-upload` over a channel that carries bytes (SSH, or
    /// this device), which a monitor agent's `/exec` does not.
    @Default(false) bool upload,

    /// Networks can be created and deleted.
    @Default(false) bool networkEdit,

    /// What a new network can be: libvirt `nat`, `route`, `isolated`,
    /// `bridge`; PVE `bridge` (a Linux bridge).
    @Default(<String>[]) List<String> networkModes,

    /// A network can be started and stopped, and marked to start with the
    /// host (libvirt).
    @Default(false) bool networkStart,

    /// Network changes are written as pending and take effect when applied,
    /// or are dropped (PVE's `/etc/network/interfaces.new`).
    @Default(false) bool networkApply,

    /// An existing network's configuration can be edited (phase 10).
    /// libvirt: the mode, the address, the DHCP range and the static hosts.
    /// PVE: a bridge's ports, address, VLAN awareness and autostart.
    @Default(false) bool networkEditExisting,

    /// Editing a network takes a restart of the running one to apply
    /// (libvirt: `net-define` writes the definition; `net-destroy` and
    /// `net-start` make it what is running, and cut off the guests on it).
    @Default(false) bool networkRestart,
  }) = _VirtCapabilities;

}

/// What one load of a host yields.
@freezed
abstract class VirtSnapshot with _$VirtSnapshot {
  const factory VirtSnapshot({
    required VirtHost host,
    required List<VirtGuest> guests,

    /// By [VirtGuest.id]. A guest missing here has nothing measured yet.
    @Default(<String, VirtStats>{}) Map<String, VirtStats> stats,
    required VirtCapabilities capabilities,
  }) = _VirtSnapshot;
}

/// How far back [VirtStats] history reaches, in PVE `rrddata` terms.
enum VirtHistoryWindow {
  hour,
  day,
  week;

  String get pveTimeframe => name;
}

// --- FFI: `sbm_virt::model` as `virt_view` mirrors it ---

extension GuestKindVirt on vv.GuestKind {
  VirtGuestKind get virt => switch (this) {
    vv.GuestKind.lxc => VirtGuestKind.lxc,
    vv.GuestKind.qemu => VirtGuestKind.qemu,
  };
}

extension VirtGuestKindFfi on VirtGuestKind {
  vv.GuestKind get ffi => vv.GuestKind.values.byName(name);
}

extension VirtHostReportVirt on vv.VirtHostReport {
  /// What [serverId]'s host reported.
  VirtSnapshot snapshotOf(String serverId) => VirtSnapshot(
    host: VirtHost(
      serverId: serverId,
      kind: switch (host.kind) {
        vv.HostKind.pve => VirtHostKind.pve,
        vv.HostKind.libvirt => VirtHostKind.libvirt,
      },
      version: host.version,
      hypervisor: host.hypervisor,
      nodes: [for (final n in host.nodes) n.virt],
    ),
    guests: [for (final g in guests) g.virt],
    stats: {for (final (id, s) in stats) id: s.virt},
    capabilities: capabilities.virt,
  );
}

extension NodeVirt on vv.Node {
  VirtNode get virt => VirtNode(
    name: name,
    online: online,
    cpu: cpu,
    maxCpu: maxCpu,
    memUsed: memUsed?.toInt(),
    memTotal: memTotal?.toInt(),
    uptime: uptime?.toInt().positiveSeconds,
  );
}

extension VirtNodeFfi on VirtNode {
  /// As `sbm_virt::model::Node`.
  vv.Node get ffi => vv.Node(
    name: name,
    online: online,
    cpu: cpu,
    maxCpu: maxCpu,
    memUsed: memUsed?.big,
    memTotal: memTotal?.big,
    uptime: uptime?.inSeconds.big,
  );
}

extension GuestReportVirt on vv.VirtGuestReport {
  VirtGuest get virt => VirtGuest(
    id: id,
    name: name,
    kind: kind.virt,
    state: VirtGuestState.values.byName(state.name),
    stateReason: stateReason,
    vmid: vmid,
    node: node,
    vcpu: vcpu,
    memBytes: memBytes?.toInt(),
    uptime: uptime?.toInt().positiveSeconds,
    tags: tags,
    template: template,
    autostart: autostart,
    actions: {for (final a in actions) VirtPowerAction.values.byName(a.name)},
  );
}

extension VirtGuestFfi on VirtGuest {
  /// As `sbm_virt::model::Guest`.
  vv.VirtGuestReport get ffi => vv.VirtGuestReport(
    id: id,
    name: name,
    kind: kind.ffi,
    state: vv.GuestState.values.byName(state.name),
    stateReason: stateReason,
    vmid: vmid,
    node: node,
    vcpu: vcpu,
    memBytes: memBytes?.big,
    uptime: uptime?.inSeconds.big,
    tags: tags,
    template: template,
    autostart: autostart,
    actions: [for (final a in actions) vv.PowerAction.values.byName(a.name)],
  );
}

extension StatsVirt on vv.Stats {
  VirtStats get virt => VirtStats(
    at: DateTime.fromMillisecondsSinceEpoch(at),
    cpu: cpu,
    memUsed: memUsed?.toInt(),
    memTotal: memTotal?.toInt(),
    diskUsed: diskUsed?.toInt(),
    diskTotal: diskTotal?.toInt(),
    diskRead: diskRead,
    diskWrite: diskWrite,
    netIn: netIn,
    netOut: netOut,
  );
}

extension StatsListVirt on List<vv.Stats> {
  /// Oldest first.
  List<VirtStats> get virt => [for (final s in this) s.virt];
}

extension CapabilitiesVirt on vv.Capabilities {
  VirtCapabilities get virt => VirtCapabilities(
    lxc: lxc,
    pause: pause,
    snapshots: snapshots,
    snapshotMemoryRequired: snapshotMemoryRequired,
    snapshotExternal: snapshotExternal,
    snapshotSupported: snapshotSupported,
    storage: storage,
    network: network,
    backup: backup,
    clone: clone,
    linkedClone: linkedClone,
    template: template,
    cloneTarget: cloneTarget,
    backupJobs: backupJobs,
    cluster: cluster,
    serialConsole: serialConsole,
    vncConsole: vncConsole,
    termConsole: termConsole,
    storedHistory: storedHistory,
    create: create,
    deleteKeepsDisks: deleteKeepsDisks,
    hardware: hardware,
    hardwareRevert: hardwareRevert,
    hardwareRevertPending: hardwareRevertPending,
    storageEdit: storageEdit,
    poolTypes: poolTypes,
    poolAutostart: poolAutostart,
    poolDeleteStorage: poolDeleteStorage,
    volumeResize: volumeResize,
    volumeClone: volumeClone,
    upload: upload,
    networkEdit: networkEdit,
    networkModes: networkModes,
    networkStart: networkStart,
    networkApply: networkApply,
    networkEditExisting: networkEditExisting,
    networkRestart: networkRestart,
  );
}
