import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/create_system_groups.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// The hostname: as typed, or the name as a DNS label would have it.
String virtCreateHostname({
  required bool hostnameTyped,
  required String typedHostname,
  required String guestName,
}) => hostnameTyped
    ? typedHostname.trim()
    : guestName.trim().replaceAll(RegExp('[_.]'), '-');

VirtCloudInit buildVirtCreateCloudInit({
  required bool pve,
  required bool withNic,
  required bool isStatic,
  required String user,
  required String password,
  required String sshKeys,
  required String hostname,
  required String address,
  required String gateway,
  required String dns,
  required String searchDomains,
}) {
  List<String> words(String s) => [
    for (final w in s.split(RegExp(r'[\s,]+')))
      if (w.isNotEmpty) w,
  ];
  final useStatic = withNic && isStatic;
  final gw = gateway.trim();
  return VirtCloudInit(
    user: user.trim(),
    password: password.isEmpty ? null : password,
    sshKeys: sshKeys,
    hostname: pve ? null : hostname,
    address: useStatic ? address.trim() : null,
    gateway: useStatic && gw.isNotEmpty ? gw : null,
    dns: withNic ? words(dns) : const [],
    searchDomains: withNic ? words(searchDomains) : const [],
  );
}

void reportVirtGuestCreated(VirtCreateSpec spec, VirtCreated created) {
  final kept = switch (created.diskKeptBytes) {
    final b? => l10n.virtCreateDiskKept(b.bytes2Str),
    null => null,
  };
  if (created.startError case final err?) {
    Toast.warn(
      l10n.virtCreatedNotStarted(spec.name),
      body: [err, ?kept].join('\n'),
    );
  } else if (kept != null) {
    Toast.info(l10n.virtCreated(spec.name), body: kept);
  } else {
    Toast.success(l10n.virtCreated(spec.name));
  }
}

VirtCreateIssue? resolveVirtCreateIssue({
  required VirtCreateSpec? spec,
  required bool fromImage,
  required VirtCreatePoolVolume? image,
  required VirtHostKind host,
  required List<VirtGuest> guests,
  required List<VirtNode> nodes,
  required List<VirtStoragePool> pools,
  required List<VirtNetwork> networks,
  required VirtCreateOptions options,
}) => spec == null
    ? VirtCreateIssue.storage
    // Without cloud-init (a host with no ISO tool) nothing else says
    // the image is missing: the host would make an empty disk.
    : fromImage && image == null
    ? VirtCreateIssue.image
    : virtCreateIssue(
        spec,
        host: host,
        guests: guests,
        nodes: nodes,
        pools: pools,
        networks: networks,
        options: options,
      );

/// Which section index dots are green for [issue].
({bool generalOk, bool systemOk, bool ciOk}) virtCreateGroupOk(
  VirtCreateIssue? issue,
) => (
  generalOk: !const {
    VirtCreateIssue.nameEmpty,
    VirtCreateIssue.nameInvalid,
    VirtCreateIssue.nameTaken,
    VirtCreateIssue.vmidInvalid,
    VirtCreateIssue.vmidTaken,
  }.contains(issue),
  systemOk: !const {
    VirtCreateIssue.template,
    VirtCreateIssue.image,
    VirtCreateIssue.imageSize,
  }.contains(issue),
  ciOk: !virtCreateCiIssues.contains(issue) && issue != VirtCreateIssue.sshKeys,
);

// --- General ---

VirtPaneGroup buildVirtCreateGeneralGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtHostKind host,
  required VirtGuestKind kind,
  required bool lxcCapable,
  required String? serverName,
  required TextEditingController nameController,
  required int? vmid,
  required VirtCreateIssue? issue,
  required String? node,
  required List<VirtNode> nodes,
  required bool ok,
  required ValueChanged<VirtGuestKind> onSelectKind,
  required VoidCallback onNameChanged,
  required ValueChanged<int> onVmidChanged,
  required ValueChanged<String> onSelectNode,
}) {
  final pve = host == VirtHostKind.pve;
  final lxc = kind == VirtGuestKind.lxc;
  final nameError = nameController.text.isEmpty
      ? null
      : switch (issue) {
          VirtCreateIssue.nameInvalid =>
            pve
                ? l10n.virtCreateNameInvalidPve
                : l10n.virtCreateNameInvalidLibvirt,
          VirtCreateIssue.nameTaken => l10n.virtCreateNameTaken,
          _ => null,
        };
  return VirtPaneGroup(
    key: 'general',
    title: libL10n.general,
    right: node ?? serverName ?? '',
    warn: false,
    indexNote: nameController.text.trim().ifEmpty(l10n.virtCreateUnnamed),
    dot: virtCreateDot(ok),
    rows: [
      if (pve && lxcCapable)
        pane.paneChoice([
          for (final k in VirtGuestKind.values)
            VirtPaneChoice(
              key: 'create:kind:${k.name}',
              icon: k.icon,
              label: k == VirtGuestKind.qemu
                  ? l10n.virtKindVm
                  : l10n.virtKindLxc,
              sub: k == VirtGuestKind.qemu
                  ? l10n.virtCreateKindVmSub
                  : l10n.virtCreateKindLxcSub,
              selected: kind == k,
              onTap: () => onSelectKind(k),
            ),
        ]),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:name'),
          controller: nameController,
          label: lxc ? l10n.virtHostname : libL10n.name,
          icon: Icons.label_outline,
          noWrap: true,
          suggestion: false,
          errorText: nameError,
          onChanged: (_) => onNameChanged(),
        ),
      ]),
      if (pve)
        pane.paneStep(
          Icons.tag,
          'VMID',
          vmid == null ? '…' : '$vmid',
          key: 'create-vmid',
          onDec: vmid == null || vmid <= virtVmidMin
              ? null
              : () => onVmidChanged(vmid - 1),
          onInc: vmid == null || vmid >= virtVmidMax
              ? null
              : () => onVmidChanged(vmid + 1),
        ),
      if (issue == VirtCreateIssue.vmidTaken)
        pane.paneText(l10n.virtCreateVmidTaken, error: true),
      if (pve && nodes.length > 1)
        pane.paneSeg(
          Icons.dns_outlined,
          libL10n.node,
          [for (final n in nodes) n.name],
          node,
          key: 'create:node',
          onSelected: onSelectNode,
        ),
    ],
  );
}

/// A container's root login: a password, keys, or both.
VirtPaneGroup buildVirtCreateLoginGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required TextEditingController passwordController,
  required TextEditingController keysController,
  required VirtCreateIssue? issue,
  required VoidCallback onChanged,
}) {
  final ok = !const {
    VirtCreateIssue.credentials,
    VirtCreateIssue.password,
    VirtCreateIssue.sshKeys,
  }.contains(issue);
  return VirtPaneGroup(
    key: 'login',
    title: 'root',
    right: '',
    warn: false,
    indexNote: l10n.virtCredentialsTip,
    dot: virtCreateDot(ok),
    rows: [
      pane.paneText(l10n.virtCredentialsTip),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:password'),
          controller: passwordController,
          label: libL10n.pwd,
          icon: Icons.password,
          obscureText: true,
          noWrap: true,
          suggestion: false,
          errorText: issue == VirtCreateIssue.password
              ? l10n.virtCreatePasswordShort(virtLxcPasswordMin)
              : null,
          onChanged: (_) => onChanged(),
        ),
      ]),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:keys'),
          controller: keysController,
          label: l10n.virtSshKeys,
          icon: Icons.vpn_key_outlined,
          hint: 'ssh-ed25519 AAAA…',
          minLines: 1,
          maxLines: 4,
          noWrap: true,
          suggestion: false,
          errorText: issue == VirtCreateIssue.sshKeys
              ? l10n.virtCreateSshKeysInvalid
              : null,
          onChanged: (_) => onChanged(),
        ),
      ]),
    ],
  );
}

// --- Resources ---

VirtPaneGroup buildVirtCreateResourcesGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtGuestKind kind,
  required int cores,
  required int memoryIndex,
  required VirtCreateIssue? issue,
  required ValueChanged<int> onStepCores,
  required ValueChanged<int> onStepMemory,
}) {
  final lxc = kind == VirtGuestKind.lxc;
  final mem = (virtCreateMemorySteps[memoryIndex] << 20).bytes2Str;
  return VirtPaneGroup(
    key: 'resources',
    title: l10n.virtHwResources,
    right: '',
    warn: false,
    indexNote: '$cores ${lxc ? l10n.cores : 'vCPU'} · $mem',
    dot: virtCreateDot(
      issue != VirtCreateIssue.cores && issue != VirtCreateIssue.memory,
    ),
    rows: [
      pane.paneStep(
        Icons.developer_board,
        lxc ? l10n.cores : 'vCPU',
        '$cores',
        key: 'create-cores',
        onDec: cores > 1 ? () => onStepCores(-1) : null,
        onInc: () => onStepCores(1),
      ),
      pane.paneStep(
        Icons.memory,
        libL10n.memory,
        mem,
        key: 'create-memory',
        onDec: memoryIndex > 0 ? () => onStepMemory(-1) : null,
        onInc: memoryIndex < virtCreateMemorySteps.length - 1
            ? () => onStepMemory(1)
            : null,
      ),
      if (issue == VirtCreateIssue.cores)
        pane.paneText(l10n.virtCreateCoresInvalid, error: true)
      else if (issue == VirtCreateIssue.memory)
        pane.paneText(l10n.virtCreateMemoryInvalid, error: true),
    ],
  );
}

// --- Storage ---

VirtPaneGroup buildVirtCreateStorageGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtGuestKind kind,
  required bool isPve,
  required List<VirtStoragePool> disks,
  required VirtStoragePool? storage,
  required int diskIndex,
  required String? bus,
  required VirtCreateOptions options,
  required VirtCreateIssue? issue,
  required int? minBytes,
  required ValueChanged<VirtStoragePool> onSelectStorage,
  required ValueChanged<int> onStepDisk,
  required ValueChanged<String> onSelectBus,
}) {
  final lxc = kind == VirtGuestKind.lxc;
  // A cloud image's copy holds at least the image: no step below it.
  final canDec =
      diskIndex > 0 &&
      (minBytes == null ||
          virtCreateDiskSteps[diskIndex - 1] * (1 << 30) >= minBytes);
  return VirtPaneGroup(
    key: 'storage',
    title: libL10n.storage,
    right: storage == null || isPve ? '' : virtLibvirtDiskFormat(storage.type),
    warn: false,
    indexNote:
        '${storage?.name ?? l10n.virtCreateNotChosen} · ${virtCreateDiskSteps[diskIndex]} GiB',
    dot: virtCreateDot(storage != null && issue != VirtCreateIssue.diskSize),
    rows: [
      if (disks.isEmpty)
        pane.paneText(l10n.virtNoDiskStorage)
      else
        pane.paneChoice([
          for (final p in disks)
            VirtPaneChoice(
              key: 'create:storage:${p.id}',
              icon: Icons.storage_outlined,
              label: p.name,
              sub: [
                p.type,
                if (p.available case final free?)
                  l10n.virtHwFree(free.bytes2Str),
              ].join(' · '),
              selected: p.id == storage?.id,
              onTap: () => onSelectStorage(p),
            ),
        ]),
      pane.paneStep(
        Icons.straighten,
        libL10n.size,
        '${virtCreateDiskSteps[diskIndex]} GiB',
        key: 'create-disk',
        onDec: canDec ? () => onStepDisk(-1) : null,
        onInc: diskIndex < virtCreateDiskSteps.length - 1
            ? () => onStepDisk(1)
            : null,
      ),
      if (!lxc && options.buses.length > 1)
        pane.paneSeg(
          Icons.cable,
          l10n.virtHwBus,
          options.buses,
          bus,
          key: 'create:bus',
          onSelected: onSelectBus,
        ),
      if (issue == VirtCreateIssue.diskSize)
        pane.paneText(l10n.virtCreateDiskInvalid, error: true),
    ],
  );
}

// --- Network ---

VirtPaneGroup buildVirtCreateNetworkGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtGuestKind kind,
  required List<VirtNetwork> nets,
  required VirtNetwork? network,
  required String? model,
  required VirtCreateOptions options,
  required VoidCallback onSelectNone,
  required ValueChanged<VirtNetwork> onSelectNetwork,
  required ValueChanged<String> onSelectNicModel,
}) {
  final lxc = kind == VirtGuestKind.lxc;
  return VirtPaneGroup(
    key: 'network',
    title: libL10n.network,
    right: '',
    warn: false,
    indexNote: network?.name ?? libL10n.none,
    dot: virtCreateDot(true),
    rows: [
      pane.paneChoice([
        VirtPaneChoice(
          key: 'create:network:none',
          icon: Icons.block,
          label: libL10n.none,
          selected: network == null,
          onTap: onSelectNone,
        ),
        for (final n in nets)
          VirtPaneChoice(
            key: 'create:network:${n.id}',
            icon: Icons.lan_outlined,
            label: n.name,
            sub: [
              n.mode,
              ?n.bridge,
              ...n.cidrs,
            ].where((s) => s.isNotEmpty && s != n.name).join(' · '),
            selected: n.id == network?.id,
            onTap: () => onSelectNetwork(n),
          ),
      ]),
      if (network != null && !lxc && options.nicModels.length > 1)
        pane.paneSeg(
          Icons.settings_ethernet,
          l10n.virtHwModel,
          options.nicModels,
          model,
          key: 'create:model',
          onSelected: onSelectNicModel,
        ),
      if (network?.mode == 'isolated') pane.paneText(l10n.virtNetIsolatedTip),
    ],
  );
}

// --- Confirm ---

VirtPaneGroup buildVirtCreateConfirmGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtHostKind host,
  required VirtGuestKind kind,
  required String? serverName,
  required bool start,
  required bool busy,
  required VirtCreateSpec? spec,
  required VirtCreateIssue? issue,
  required ValueChanged<bool> onStartChanged,
  required VoidCallback? onCancel,
  required ValueChanged<VirtCreateSpec> onSubmit,
}) {
  final lxc = kind == VirtGuestKind.lxc;
  final ready = spec != null && issue == null;
  // Said here; the ones a field shows are said there.
  final note = switch (issue) {
    null => null,
    VirtCreateIssue.storage => l10n.virtCreateStorageMissing,
    VirtCreateIssue.template => l10n.virtCreateTemplateMissing,
    VirtCreateIssue.credentials => l10n.virtCreateCredentialsMissing,
    VirtCreateIssue.image => l10n.virtCreateImageMissing,
    _ => l10n.virtCreateIncomplete,
  };
  return VirtPaneGroup(
    key: 'confirm',
    title: libL10n.confirm,
    right: serverName == null ? '' : l10n.virtCreateOn(serverName),
    warn: false,
    indexNote: ready ? libL10n.ready : l10n.virtCreateIncomplete,
    dot: virtCreateDot(ready),
    rows: [
      pane.paneToggle(
        Icons.play_arrow_outlined,
        l10n.virtStartAfterCreate,
        start,
        key: 'create:start',
        onChanged: onStartChanged,
      ),
      ?note == null ? null : pane.paneText(note, error: true),
      pane.paneActions([
        if (onCancel case final cancel?)
          VirtPaneAction(libL10n.cancel, icon: Icons.close, onTap: cancel),
        VirtPaneAction(
          host == VirtHostKind.pve && lxc
              ? l10n.virtCreateLxc
              : l10n.virtCreateVm,
          key: 'create:submit',
          primary: true,
          onTap: !ready || busy ? null : () => onSubmit(spec),
        ),
      ]),
    ],
  );
}
