import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/create_hardware_groups.dart';
import 'package:server_box/view/page/virt/create_system_groups.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/widget/progress_line.dart';

final class VirtCreateArgs {
  const VirtCreateArgs({required this.serverId});

  final String serverId;
}

/// [VirtCreateView] over the list, for a window with room for one column.
/// Pops with the new guest's id.
class VirtCreatePage extends StatelessWidget {
  const VirtCreatePage({super.key, required this.args});

  final VirtCreateArgs args;

  static const route = AppRouteArg<String, VirtCreateArgs>(
    page: VirtCreatePage.new,
    path: '/virt/create',
  );

  @override
  Widget build(BuildContext context) {
    return VirtCreateView(
      serverId: args.serverId,
      leading: const BackButton(),
      onCreated: (id) => context.pop(id),
    );
  }
}

/// A new guest on one host: a VM, or on PVE a container — the design's
/// create form in the sectioned pane: general, system (install media or a
/// cloud image, the firmware) or the template, cloud-init for a cloud image,
/// resources, storage, network, and the confirmation. Each group's dot in
/// the index says whether it is complete.
///
/// Everything offered comes from the host's own lists and what it says a
/// new VM can have ([VirtCreateOptions]), so nothing is typed that the host
/// could have offered. What is wrong is said where it is, and the button
/// waits for it: [virtCreateIssue] checks what the host would refuse before
/// it is asked.
class VirtCreateView extends ConsumerStatefulWidget {
  const VirtCreateView({
    super.key,
    required this.serverId,
    required this.onCreated,
    this.onCancel,
    this.leading,
  });

  final String serverId;

  /// The new guest's id, once it is in the host's list.
  final ValueChanged<String> onCreated;

  /// Beside the title, where closing is not the bar's back button.
  final VoidCallback? onCancel;
  final Widget? leading;

  @override
  ConsumerState<VirtCreateView> createState() => _VirtCreateViewState();
}

const _createUnset = Object();

final class _VirtCreateState {
  _VirtCreateState({
    this.kind = VirtGuestKind.qemu,
    this.source = VirtCreateSource.iso,
    this.vmid,
    this.node,
    this.cores = virtCreateDefaultCores,
    int? memory,
    int? disk,
    this.storage,
    this.media,
    this.image,
    this.network,
    this.noNetwork = false,
    this.unprivileged = true,
    this.start = true,
    this.busy = false,
    this.uefi,
    this.secureBoot = false,
    this.tpm = false,
    this.bus,
    this.nicModel,
    this.ciStatic = false,
    this.hostnameTyped = false,
    this.textRevision = 0,
    this.loadEpoch = 0,
  }) : memory = memory ?? virtCreateMemorySteps.indexOf(2048),
       disk = disk ?? virtCreateDiskSteps.indexOf(32);

  final VirtGuestKind kind;
  final VirtCreateSource source;
  final int? vmid;
  final String? node;
  final int cores;
  final int memory;
  final int disk;
  final VirtStoragePool? storage;
  final String? media;
  final String? image;
  final VirtNetwork? network;
  final bool noNetwork;
  final bool unprivileged;
  final bool start;
  final bool busy;
  final bool? uefi;
  final bool secureBoot;
  final bool tpm;
  final String? bus;
  final String? nicModel;
  final bool ciStatic;
  final bool hostnameTyped;
  final int textRevision;
  final int loadEpoch;

  _VirtCreateState copyWith({
    VirtGuestKind? kind,
    VirtCreateSource? source,
    Object? vmid = _createUnset,
    Object? node = _createUnset,
    int? cores,
    int? memory,
    int? disk,
    Object? storage = _createUnset,
    Object? media = _createUnset,
    Object? image = _createUnset,
    Object? network = _createUnset,
    bool? noNetwork,
    bool? unprivileged,
    bool? start,
    bool? busy,
    Object? uefi = _createUnset,
    bool? secureBoot,
    bool? tpm,
    Object? bus = _createUnset,
    Object? nicModel = _createUnset,
    bool? ciStatic,
    bool? hostnameTyped,
    int? textRevision,
    int? loadEpoch,
  }) => _VirtCreateState(
    kind: kind ?? this.kind,
    source: source ?? this.source,
    vmid: identical(vmid, _createUnset) ? this.vmid : vmid as int?,
    node: identical(node, _createUnset) ? this.node : node as String?,
    cores: cores ?? this.cores,
    memory: memory ?? this.memory,
    disk: disk ?? this.disk,
    storage: identical(storage, _createUnset)
        ? this.storage
        : storage as VirtStoragePool?,
    media: identical(media, _createUnset) ? this.media : media as String?,
    image: identical(image, _createUnset) ? this.image : image as String?,
    network: identical(network, _createUnset)
        ? this.network
        : network as VirtNetwork?,
    noNetwork: noNetwork ?? this.noNetwork,
    unprivileged: unprivileged ?? this.unprivileged,
    start: start ?? this.start,
    busy: busy ?? this.busy,
    uefi: identical(uefi, _createUnset) ? this.uefi : uefi as bool?,
    secureBoot: secureBoot ?? this.secureBoot,
    tpm: tpm ?? this.tpm,
    bus: identical(bus, _createUnset) ? this.bus : bus as String?,
    nicModel: identical(nicModel, _createUnset)
        ? this.nicModel
        : nicModel as String?,
    ciStatic: ciStatic ?? this.ciStatic,
    hostnameTyped: hostnameTyped ?? this.hostnameTyped,
    textRevision: textRevision ?? this.textRevision,
    loadEpoch: loadEpoch ?? this.loadEpoch,
  );
}

final _virtCreateProvider = NotifierProvider.autoDispose
    .family<_VirtCreateNotifier, _VirtCreateState, Object>(
      _VirtCreateNotifier.new,
    );

final class _VirtCreateNotifier extends Notifier<_VirtCreateState> {
  _VirtCreateNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _VirtCreateState build() => _VirtCreateState();

  void setDefaultVmid(int id) {
    if (state.vmid != null) return;
    state = state.copyWith(vmid: id);
  }

  void setKind(VirtGuestKind kind) {
    state = state.copyWith(kind: kind, media: null);
  }

  void setVmid(int? vmid) {
    state = state.copyWith(vmid: vmid);
  }

  void setNode(String? node) {
    state = state.copyWith(node: node, media: null, image: null);
  }

  void setMedia(String? media) {
    state = state.copyWith(media: media);
  }

  void setUnprivileged(bool v) {
    state = state.copyWith(unprivileged: v);
  }

  void setSource(VirtCreateSource source) {
    state = state.copyWith(source: source);
  }

  void setImage(String? key, int? need) {
    state = state.copyWith(
      image: key,
      disk: virtCreateDiskIndexForImage(state.disk, need),
    );
  }

  void setUefi(bool v) => state = state.copyWith(uefi: v);
  void setSecureBoot(bool v) => state = state.copyWith(secureBoot: v);
  void setTpm(bool v) => state = state.copyWith(tpm: v);
  void setCiStatic(bool v) => state = state.copyWith(ciStatic: v);
  void setHostnameTyped() => state = state.copyWith(
    hostnameTyped: true,
    textRevision: state.textRevision + 1,
  );

  void stepCores(int delta) {
    final next = state.cores + delta;
    if (next >= 1) state = state.copyWith(cores: next);
  }

  void stepMemory(int delta) {
    final next = state.memory + delta;
    if (next >= 0 && next < virtCreateMemorySteps.length) {
      state = state.copyWith(memory: next);
    }
  }

  void setStorage(VirtStoragePool? storage) {
    state = state.copyWith(storage: storage);
  }

  void stepDisk(int delta, {int? minBytes}) {
    final next = state.disk + delta;
    if (next < 0 || next >= virtCreateDiskSteps.length) return;
    if (delta < 0 &&
        minBytes != null &&
        virtCreateDiskSteps[next] * (1 << 30) < minBytes) {
      return;
    }
    state = state.copyWith(disk: next);
  }

  void setBus(String? bus) => state = state.copyWith(bus: bus);
  void setNoNetwork() => state = state.copyWith(noNetwork: true);
  void setNetwork(VirtNetwork? network) =>
      state = state.copyWith(noNetwork: false, network: network);
  void setNicModel(String? model) => state = state.copyWith(nicModel: model);
  void setStart(bool start) => state = state.copyWith(start: start);
  void setBusy(bool busy) => state = state.copyWith(busy: busy);
  void bumpText() => state = state.copyWith(textRevision: state.textRevision + 1);
  void bumpLoad() => state = state.copyWith(loadEpoch: state.loadEpoch + 1);
}

class _VirtCreateViewState extends ConsumerState<VirtCreateView>
    with VirtPaneRows<VirtCreateView> {
  final _stateKey = Object();

  _VirtCreateNotifier get _uiNotifier =>
      ref.read(_virtCreateProvider(_stateKey).notifier);
  _VirtCreateState get _uiRead => ref.read(_virtCreateProvider(_stateKey));

  final _name = TextEditingController();
  final _password = TextEditingController();
  final _keys = TextEditingController();

  // cloud-init
  final _ciUser = TextEditingController();
  final _ciPassword = TextEditingController();
  final _ciKeys = TextEditingController();
  final _ciHostname = TextEditingController();
  final _ciAddress = TextEditingController();
  final _ciGateway = TextEditingController();
  final _ciDns = TextEditingController();
  final _ciSearch = TextEditingController();

  Future<List<VirtStoragePool>>? _pools;
  Future<List<VirtNetwork>>? _networks;
  Future<VirtCreateOptions>? _options;

  /// Volumes per storage id, fetched once each.
  final _content = <String, Future<List<VirtVolume>>>{};

  /// The volumes of the storages the form offers now, by storage id, and
  /// which storages that read is of: the same future while they stay the
  /// same, so a rebuild does not start it again.
  Future<Map<String, List<VirtVolume>>>? _volumes;
  String? _volumesOf;

  VirtHostNotifier get _notifier =>
      ref.read(virtHostProvider(widget.serverId).notifier);

  @override
  void initState() {
    super.initState();
    _load();
    Future.microtask(_loadVmid);
  }

  void _load() {
    _content.clear();
    _volumes = null;
    _volumesOf = null;
    _pools = _notifier.storagePools();
    _networks = _notifier.networks();
    _options = _notifier.createOptions();
  }

  void _reload() {
    _load();
    _uiNotifier.bumpLoad();
  }

  @override
  void dispose() {
    for (final c in [
      _name, _password, _keys, _ciUser, _ciPassword, _ciKeys, _ciHostname, //
      _ciAddress, _ciGateway, _ciDns, _ciSearch,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadVmid() async {
    try {
      final id = await _notifier.nextVmid();
      if (!mounted || id == null || _uiRead.vmid != null) return;
      _uiNotifier.setDefaultVmid(id);
    } on VirtErr catch (e) {
      // Stepped to by hand then, from the first VMID there is.
      Loggers.app.info('PVE nextid: ${e.message}');
      if (mounted && _uiRead.vmid == null) {
        _uiNotifier.setDefaultVmid(virtVmidMin);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_virtCreateProvider(_stateKey));
    final st = ref.watch(virtHostProvider(widget.serverId));
    final host = st.data?.host.kind ?? st.kind ?? VirtHostKind.libvirt;
    final lxc = ui.kind == VirtGuestKind.lxc;
    return Scaffold(
      appBar: virtResourceBar(
        name: host == VirtHostKind.pve && lxc
            ? l10n.virtCreateLxc
            : l10n.virtCreateVm,
        icon: Icons.add_circle_outline,
        leading: widget.leading,
        actions: [
          if (widget.onCancel case final cancel?)
            BarAction(
              icon: Icons.close,
              label: libL10n.cancel,
              onTap: cancel,
            ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: 3, child: ui.busy ? const ProgressLine() : null),
          Expanded(
            child: FutureBuilder<List<Object>>(
              future: Future.wait<Object>([?_pools, ?_networks, ?_options]),
              builder: (context, snap) {
                if (snap.error case final e?) {
                  return buildPaneError(e, onRetry: _reload);
                }
                final loaded = snap.data;
                if (loaded == null) {
                  return const Center(child: SizedLoading.medium);
                }
                return _buildForm(
                  ui,
                  st,
                  host,
                  loaded[0] as List<VirtStoragePool>,
                  loaded[1] as List<VirtNetwork>,
                  loaded[2] as VirtCreateOptions,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(
    _VirtCreateState ui,
    VirtHostState st,
    VirtHostKind host,
    List<VirtStoragePool> pools,
    List<VirtNetwork> networks,
    VirtCreateOptions options,
  ) {
    final data = st.data;
    final pve = host == VirtHostKind.pve;
    final lxc = ui.kind == VirtGuestKind.lxc;
    final nodes = [
      for (final n in data?.host.nodes ?? const <VirtNode>[])
        if (n.online) n,
    ];
    final node = pve
        ? (nodes.any((n) => n.name == ui.node) ? ui.node : nodes.firstOrNull?.name)
        : null;
    final disks = virtDiskStorages(pools, host: host, kind: ui.kind, node: node);
    final nets = virtCreateNetworks(networks, host: host, node: node);
    final mediaPools = virtMediaStorages(
      pools,
      host: host,
      kind: ui.kind,
      node: node,
    );
    final imagePools = !lxc && options.cloudImages
        ? virtImageStorages(pools, host: host, node: node)
        : const <VirtStoragePool>[];
    final fromImage =
        !lxc && options.cloudImages && ui.source == VirtCreateSource.image;
    // What was chosen, while it is still on offer: another node or kind
    // offers other things.
    final storage =
        disks.firstWhereOrNull((p) => p.id == ui.storage?.id) ??
        disks.firstOrNull;
    final network = ui.noNetwork
        ? null
        : nets.firstWhereOrNull((n) => n.id == ui.network?.id) ??
              nets.firstWhereOrNull((n) => n.name == 'default') ??
              nets.firstOrNull;
    final bus = options.buses.contains(ui.bus) ? ui.bus : options.buses.firstOrNull;
    final nicModel = options.nicModels.contains(ui.nicModel)
        ? ui.nicModel
        : options.nicModels.firstOrNull;
    final uefi = options.uefi && (ui.uefi ?? true);
    // Secure Boot is UEFI's, and only where the host's firmware can back it.
    final secureBoot = uefi && options.secureBoot && ui.secureBoot;
    final tpm = options.tpm && ui.tpm;
    final serverName = ref.read(serversProvider).servers[widget.serverId]?.name;

    final volumePools = {...mediaPools, ...imagePools}.toList();
    return FutureBuilder<Map<String, List<VirtVolume>>>(
      future: _volumesFor(volumePools),
      builder: (context, snap) {
        final byPool = snap.data;
        // While another node's read is still what the builder holds, nothing
        // of it is on offer: a storage named alike on this node is not it.
        final loaded =
            byPool != null && volumePools.every((p) => byPool.containsKey(p.id));
        final media = filterVirtCreateVolumes(
          byPool,
          mediaPools,
          loaded: loaded,
          keep: (v) => virtIsMedia(v, ui.kind),
        );
        final images = filterVirtCreateVolumes(
          byPool,
          imagePools,
          loaded: loaded,
          keep: (v) => virtIsCloudImage(v, host),
        );
        final chosenMedia = media.firstWhereOrNull((v) => v.key == ui.media);
        final image = images.firstWhereOrNull((v) => v.key == ui.image);
        final ci = fromImage && options.cloudInit
            ? _cloudInit(ui, pve: pve, withNic: network != null)
            : null;
        final spec = storage == null
            ? null
            : VirtCreateSpec(
                kind: ui.kind,
                name: _name.text.trim(),
                node: node,
                vmid: pve ? ui.vmid : null,
                cores: ui.cores,
                memoryMiB: virtCreateMemorySteps[ui.memory],
                storage: storage,
                diskGiB: virtCreateDiskSteps[ui.disk],
                media: virtCreatePicked(
                  lxc
                      ? (chosenMedia ?? media.firstOrNull)
                      : (fromImage ? null : chosenMedia),
                ),
                image: virtCreatePicked(fromImage ? image : null),
                network: network,
                password: lxc ? _password.text : null,
                sshKeys: lxc ? _keys.text : null,
                unprivileged: ui.unprivileged,
                bus: lxc ? null : bus,
                nicModel: lxc ? null : nicModel,
                uefi: !lxc && uefi,
                secureBoot: !lxc && secureBoot,
                tpm: !lxc && tpm,
                cloudInit: ci,
                start: ui.start,
              );
        final issue = resolveVirtCreateIssue(
          spec: spec,
          fromImage: fromImage,
          image: image,
          host: host,
          guests: data?.guests ?? const [],
          nodes: nodes,
          pools: pools,
          networks: networks,
          options: options,
        );
        // Where the pane's index turns a group orange: what is missing
        // there.
        final (:generalOk, :systemOk, :ciOk) = virtCreateGroupOk(issue);
        return buildPaneGroups(
          [
            buildVirtCreateGeneralGroup(
              pane: this,
              host: host,
              kind: ui.kind,
              lxcCapable: data?.capabilities.lxc ?? false,
              serverName: serverName,
              nameController: _name,
              vmid: ui.vmid,
              issue: issue,
              node: node,
              nodes: nodes,
              ok: generalOk,
              onSelectKind: _uiNotifier.setKind,
              onNameChanged: () {
                // The hostname follows the name until it is typed.
                final cur = _uiRead;
                if (!cur.hostnameTyped) _ciHostname.text = _hostname(cur);
                _uiNotifier.bumpText();
              },
              onVmidChanged: _uiNotifier.setVmid,
              onSelectNode: _uiNotifier.setNode,
            ),
            buildVirtCreateSystemGroup(
              pane: this,
              host: host,
              kind: ui.kind,
              options: options,
              snap: snap,
              loaded: loaded,
              media: media,
              images: images,
              chosenMedia: chosenMedia,
              image: image,
              fromImage: fromImage,
              unprivileged: ui.unprivileged,
              uefi: uefi,
              secureBoot: secureBoot,
              tpm: tpm,
              issue: issue,
              ok: systemOk,
              onSelectMedia: _uiNotifier.setMedia,
              onUnprivilegedChanged: _uiNotifier.setUnprivileged,
              onSelectSource: _uiNotifier.setSource,
              onSelectImage: _uiNotifier.setImage,
              onUefiChanged: _uiNotifier.setUefi,
              onSecureBootChanged: _uiNotifier.setSecureBoot,
              onTpmChanged: _uiNotifier.setTpm,
            ),
            if (fromImage)
              buildVirtCreateCloudInitGroup(
                pane: this,
                pve: pve,
                options: options,
                network: network,
                issue: issue,
                ok: ciOk,
                userController: _ciUser,
                passwordController: _ciPassword,
                keysController: _ciKeys,
                hostnameController: _ciHostname,
                addressController: _ciAddress,
                gatewayController: _ciGateway,
                dnsController: _ciDns,
                searchController: _ciSearch,
                isStatic: ui.ciStatic,
                effectiveHostname: _hostname(ui),
                onChanged: _uiNotifier.bumpText,
                onHostnameChanged: _uiNotifier.setHostnameTyped,
                onStaticChanged: _uiNotifier.setCiStatic,
              ),
            if (lxc)
              buildVirtCreateLoginGroup(
                pane: this,
                passwordController: _password,
                keysController: _keys,
                issue: issue,
                onChanged: _uiNotifier.bumpText,
              ),
            buildVirtCreateResourcesGroup(
              pane: this,
              kind: ui.kind,
              cores: ui.cores,
              memoryIndex: ui.memory,
              issue: issue,
              onStepCores: _uiNotifier.stepCores,
              onStepMemory: _uiNotifier.stepMemory,
            ),
            buildVirtCreateStorageGroup(
              pane: this,
              kind: ui.kind,
              isPve: st.kind == VirtHostKind.pve,
              disks: disks,
              storage: storage,
              diskIndex: ui.disk,
              bus: bus,
              options: options,
              issue: issue,
              minBytes: fromImage ? image?.volume.capacity : null,
              onSelectStorage: _uiNotifier.setStorage,
              onStepDisk: (delta) => _uiNotifier.stepDisk(
                delta,
                minBytes: fromImage ? image?.volume.capacity : null,
              ),
              onSelectBus: _uiNotifier.setBus,
            ),
            buildVirtCreateNetworkGroup(
              pane: this,
              kind: ui.kind,
              nets: nets,
              network: network,
              model: nicModel,
              options: options,
              onSelectNone: _uiNotifier.setNoNetwork,
              onSelectNetwork: _uiNotifier.setNetwork,
              onSelectNicModel: _uiNotifier.setNicModel,
            ),
            buildVirtCreateConfirmGroup(
              pane: this,
              host: host,
              kind: ui.kind,
              serverName: serverName,
              start: ui.start,
              busy: ui.busy,
              spec: spec,
              issue: issue,
              onStartChanged: _uiNotifier.setStart,
              onCancel: widget.onCancel,
              onSubmit: (s) => unawaited(_create(s)),
            ),
          ],
          onRefresh: () async => _reload(),
        );
      },
    );
  }

  /// The volumes of [pools] by storage id, each storage fetched once; the
  /// same future for the same storages.
  Future<Map<String, List<VirtVolume>>> _volumesFor(
    List<VirtStoragePool> pools,
  ) {
    final ids = (pools.map((p) => p.id).toList()..sort()).join('\n');
    if (_volumes case final f? when _volumesOf == ids) return f;
    _volumesOf = ids;
    return _volumes = () async {
      final lists = await Future.wait([
        for (final p in pools)
          _content.putIfAbsent(p.id, () => _notifier.volumes(p)),
      ]);
      return {for (final (i, p) in pools.indexed) p.id: lists[i]};
    }();
  }

  VirtCloudInit _cloudInit(
    _VirtCreateState ui, {
    required bool pve,
    required bool withNic,
  }) => buildVirtCreateCloudInit(
    pve: pve,
    withNic: withNic,
    isStatic: ui.ciStatic,
    user: _ciUser.text,
    password: _ciPassword.text,
    sshKeys: _ciKeys.text,
    hostname: _hostname(ui),
    address: _ciAddress.text,
    gateway: _ciGateway.text,
    dns: _ciDns.text,
    searchDomains: _ciSearch.text,
  );

  String _hostname(_VirtCreateState ui) => virtCreateHostname(
    hostnameTyped: ui.hostnameTyped,
    typedHostname: _ciHostname.text,
    guestName: _name.text,
  );

  Future<void> _create(VirtCreateSpec spec) async {
    _uiNotifier.setBusy(true);
    try {
      final created = await _notifier.create(spec);
      reportVirtGuestCreated(spec, created);
      if (mounted) widget.onCreated(created.id);
    } catch (e, s) {
      toastVirtError(e, s, 'Creating a guest');
    } finally {
      if (mounted) _uiNotifier.setBusy(false);
    }
  }
}
