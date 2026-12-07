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

class _VirtCreateViewState extends ConsumerState<VirtCreateView>
    with VirtPaneRows<VirtCreateView> {
  var _kind = VirtGuestKind.qemu;
  var _source = VirtCreateSource.iso;
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _keys = TextEditingController();
  int? _vmid;
  String? _node;
  var _cores = virtCreateDefaultCores;
  var _memory = virtCreateMemorySteps.indexOf(2048);
  var _disk = virtCreateDiskSteps.indexOf(32);
  VirtStoragePool? _storage;

  /// The install media (or template) and the cloud image chosen, by
  /// [VirtCreatePoolVolume.key].
  String? _media;
  String? _image;
  VirtNetwork? _network;

  /// The user chose no NIC, rather than none being chosen yet.
  var _noNetwork = false;
  var _unprivileged = true;
  var _start = true;
  var _busy = false;

  /// Null until chosen: the host's default then.
  bool? _uefi;
  var _secureBoot = false;
  var _tpm = false;
  String? _bus;
  String? _nicModel;

  // cloud-init
  final _ciUser = TextEditingController();
  final _ciPassword = TextEditingController();
  final _ciKeys = TextEditingController();
  final _ciHostname = TextEditingController();
  final _ciAddress = TextEditingController();
  final _ciGateway = TextEditingController();
  final _ciDns = TextEditingController();
  final _ciSearch = TextEditingController();
  var _ciStatic = false;

  /// The hostname was typed rather than following the name.
  var _hostnameTyped = false;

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
    unawaited(_loadVmid());
  }

  void _load() {
    _content.clear();
    _volumes = null;
    _volumesOf = null;
    _pools = _notifier.storagePools();
    _networks = _notifier.networks();
    _options = _notifier.createOptions();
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
      if (!mounted || id == null || _vmid != null) return;
      setState(() => _vmid = id);
    } on VirtErr catch (e) {
      // Stepped to by hand then, from the first VMID there is.
      Loggers.app.info('PVE nextid: ${e.message}');
      if (mounted && _vmid == null) setState(() => _vmid = virtVmidMin);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(virtHostProvider(widget.serverId));
    final host = st.data?.host.kind ?? st.kind ?? VirtHostKind.libvirt;
    final lxc = _kind == VirtGuestKind.lxc;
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
          SizedBox(height: 3, child: _busy ? const ProgressLine() : null),
          Expanded(
            child: FutureBuilder<List<Object>>(
              future: Future.wait<Object>([?_pools, ?_networks, ?_options]),
              builder: (context, snap) {
                if (snap.error case final e?) {
                  return buildPaneError(e, onRetry: () => setState(_load));
                }
                final loaded = snap.data;
                if (loaded == null) {
                  return const Center(child: SizedLoading.medium);
                }
                return _buildForm(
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
    VirtHostState st,
    VirtHostKind host,
    List<VirtStoragePool> pools,
    List<VirtNetwork> networks,
    VirtCreateOptions options,
  ) {
    final data = st.data;
    final pve = host == VirtHostKind.pve;
    final lxc = _kind == VirtGuestKind.lxc;
    final nodes = [
      for (final n in data?.host.nodes ?? const <VirtNode>[])
        if (n.online) n,
    ];
    final node = pve
        ? (nodes.any((n) => n.name == _node) ? _node : nodes.firstOrNull?.name)
        : null;
    final disks = virtDiskStorages(pools, host: host, kind: _kind, node: node);
    final nets = virtCreateNetworks(networks, host: host, node: node);
    final mediaPools = virtMediaStorages(
      pools,
      host: host,
      kind: _kind,
      node: node,
    );
    final imagePools = !lxc && options.cloudImages
        ? virtImageStorages(pools, host: host, node: node)
        : const <VirtStoragePool>[];
    final fromImage =
        !lxc && options.cloudImages && _source == VirtCreateSource.image;
    // What was chosen, while it is still on offer: another node or kind
    // offers other things.
    final storage =
        disks.firstWhereOrNull((p) => p.id == _storage?.id) ??
        disks.firstOrNull;
    final network = _noNetwork
        ? null
        : nets.firstWhereOrNull((n) => n.id == _network?.id) ??
              nets.firstWhereOrNull((n) => n.name == 'default') ??
              nets.firstOrNull;
    final bus = options.buses.contains(_bus) ? _bus : options.buses.firstOrNull;
    final nicModel = options.nicModels.contains(_nicModel)
        ? _nicModel
        : options.nicModels.firstOrNull;
    final uefi = options.uefi && (_uefi ?? true);
    // Secure Boot is UEFI's, and only where the host's firmware can back it.
    final secureBoot = uefi && options.secureBoot && _secureBoot;
    final tpm = options.tpm && _tpm;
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
          keep: (v) => virtIsMedia(v, _kind),
        );
        final images = filterVirtCreateVolumes(
          byPool,
          imagePools,
          loaded: loaded,
          keep: (v) => virtIsCloudImage(v, host),
        );
        final chosenMedia = media.firstWhereOrNull((v) => v.key == _media);
        final image = images.firstWhereOrNull((v) => v.key == _image);
        final ci = fromImage && options.cloudInit
            ? _cloudInit(pve: pve, withNic: network != null)
            : null;
        final spec = storage == null
            ? null
            : VirtCreateSpec(
                kind: _kind,
                name: _name.text.trim(),
                node: node,
                vmid: pve ? _vmid : null,
                cores: _cores,
                memoryMiB: virtCreateMemorySteps[_memory],
                storage: storage,
                diskGiB: virtCreateDiskSteps[_disk],
                media: virtCreatePicked(
                  lxc
                      ? (chosenMedia ?? media.firstOrNull)
                      : (fromImage ? null : chosenMedia),
                ),
                image: virtCreatePicked(fromImage ? image : null),
                network: network,
                password: lxc ? _password.text : null,
                sshKeys: lxc ? _keys.text : null,
                unprivileged: _unprivileged,
                bus: lxc ? null : bus,
                nicModel: lxc ? null : nicModel,
                uefi: !lxc && uefi,
                secureBoot: !lxc && secureBoot,
                tpm: !lxc && tpm,
                cloudInit: ci,
                start: _start,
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
              kind: _kind,
              lxcCapable: data?.capabilities.lxc ?? false,
              serverName: serverName,
              nameController: _name,
              vmid: _vmid,
              issue: issue,
              node: node,
              nodes: nodes,
              ok: generalOk,
              onSelectKind: (k) => setState(() {
                _kind = k;
                _media = null;
              }),
              onNameChanged: () => setState(() {
                // The hostname follows the name until it is typed.
                if (!_hostnameTyped) _ciHostname.text = _hostname();
              }),
              onVmidChanged: (v) => setState(() => _vmid = v),
              onSelectNode: (n) => setState(() {
                _node = n;
                _media = null;
                _image = null;
              }),
            ),
            buildVirtCreateSystemGroup(
              pane: this,
              host: host,
              kind: _kind,
              options: options,
              snap: snap,
              loaded: loaded,
              media: media,
              images: images,
              chosenMedia: chosenMedia,
              image: image,
              fromImage: fromImage,
              unprivileged: _unprivileged,
              uefi: uefi,
              secureBoot: secureBoot,
              tpm: tpm,
              issue: issue,
              ok: systemOk,
              onSelectMedia: (k) => setState(() => _media = k),
              onUnprivilegedChanged: (v) => setState(() => _unprivileged = v),
              onSelectSource: (s) => setState(() => _source = s),
              onSelectImage: (key, need) => setState(() {
                _image = key;
                _disk = virtCreateDiskIndexForImage(_disk, need);
              }),
              onUefiChanged: (v) => setState(() => _uefi = v),
              onSecureBootChanged: (v) => setState(() => _secureBoot = v),
              onTpmChanged: (v) => setState(() => _tpm = v),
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
                isStatic: _ciStatic,
                effectiveHostname: _hostname(),
                onChanged: () => setState(() {}),
                onHostnameChanged: () => setState(() => _hostnameTyped = true),
                onStaticChanged: (v) => setState(() => _ciStatic = v),
              ),
            if (lxc)
              buildVirtCreateLoginGroup(
                pane: this,
                passwordController: _password,
                keysController: _keys,
                issue: issue,
                onChanged: () => setState(() {}),
              ),
            buildVirtCreateResourcesGroup(
              pane: this,
              kind: _kind,
              cores: _cores,
              memoryIndex: _memory,
              issue: issue,
              onStepCores: (delta) => setState(() {
                final next = _cores + delta;
                if (next >= 1) _cores = next;
              }),
              onStepMemory: (delta) => setState(() {
                final next = _memory + delta;
                if (next >= 0 && next < virtCreateMemorySteps.length) {
                  _memory = next;
                }
              }),
            ),
            buildVirtCreateStorageGroup(
              pane: this,
              kind: _kind,
              isPve: st.kind == VirtHostKind.pve,
              disks: disks,
              storage: storage,
              diskIndex: _disk,
              bus: bus,
              options: options,
              issue: issue,
              minBytes: fromImage ? image?.volume.capacity : null,
              onSelectStorage: (p) => setState(() => _storage = p),
              onStepDisk: (delta) => setState(() {
                final minBytes = fromImage ? image?.volume.capacity : null;
                final next = _disk + delta;
                if (next < 0 || next >= virtCreateDiskSteps.length) return;
                if (delta < 0 &&
                    minBytes != null &&
                    virtCreateDiskSteps[next] * (1 << 30) < minBytes) {
                  return;
                }
                _disk = next;
              }),
              onSelectBus: (b) => setState(() => _bus = b),
            ),
            buildVirtCreateNetworkGroup(
              pane: this,
              kind: _kind,
              nets: nets,
              network: network,
              model: nicModel,
              options: options,
              onSelectNone: () => setState(() => _noNetwork = true),
              onSelectNetwork: (n) => setState(() {
                _noNetwork = false;
                _network = n;
              }),
              onSelectNicModel: (m) => setState(() => _nicModel = m),
            ),
            buildVirtCreateConfirmGroup(
              pane: this,
              host: host,
              kind: _kind,
              serverName: serverName,
              start: _start,
              busy: _busy,
              spec: spec,
              issue: issue,
              onStartChanged: (v) => setState(() => _start = v),
              onCancel: widget.onCancel,
              onSubmit: (s) => unawaited(_create(s)),
            ),
          ],
          onRefresh: () async => setState(_load),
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

  VirtCloudInit _cloudInit({required bool pve, required bool withNic}) =>
      buildVirtCreateCloudInit(
        pve: pve,
        withNic: withNic,
        isStatic: _ciStatic,
        user: _ciUser.text,
        password: _ciPassword.text,
        sshKeys: _ciKeys.text,
        hostname: _hostname(),
        address: _ciAddress.text,
        gateway: _ciGateway.text,
        dns: _ciDns.text,
        searchDomains: _ciSearch.text,
      );

  String _hostname() => virtCreateHostname(
    hostnameTyped: _hostnameTyped,
    typedHostname: _ciHostname.text,
    guestName: _name.text,
  );

  Future<void> _create(VirtCreateSpec spec) async {
    setState(() => _busy = true);
    try {
      final created = await _notifier.create(spec);
      reportVirtGuestCreated(spec, created);
      if (mounted) widget.onCreated(created.id);
    } catch (e, s) {
      toastVirtError(e, s, 'Creating a guest');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
