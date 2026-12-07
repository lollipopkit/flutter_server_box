import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_create.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// What a new guest is given until the user says otherwise.
const virtCreateDefaultCores = 2;

/// Memory choices, MiB: fine steps where they matter, doubling above.
const virtCreateMemorySteps = [
  128, 256, 512, 1024, 2048, 3072, 4096, 6144, 8192, 12288, 16384, 24576, //
  32768, 49152, 65536, 98304, 131072, 262144,
];

/// Disk choices, GiB.
const virtCreateDiskSteps = [
  1, 2, 3, 4, 8, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024, //
  2048, 4096,
];

const virtCreateCiIssues = {
  VirtCreateIssue.ciUser,
  VirtCreateIssue.ciCredentials,
  VirtCreateIssue.ciHostname,
  VirtCreateIssue.ciAddress,
  VirtCreateIssue.ciGateway,
  VirtCreateIssue.ciDns,
  VirtCreateIssue.ciSearch,
};

/// Where a VM's system comes from.
enum VirtCreateSource { iso, image }

/// A volume as the form offers it: with the storage it was listed in, which
/// is what tells it apart. libvirt names a volume by itself in its pool, so
/// two pools can each hold a `debian.iso`; PVE's storages are per node.
typedef VirtCreatePoolVolume = ({
  String key,
  VirtVolume volume,
  VirtStoragePool pool,
});

VirtPoolVolume? virtCreatePicked(VirtCreatePoolVolume? v) => switch (v) {
  final v? => (pool: v.pool, volume: v.volume),
  null => null,
};

Color virtCreateDot(bool ok) => ok ? StatePalette.running : StatePalette.warn;

/// Disk step index large enough to hold a cloud image of [needBytes].
int virtCreateDiskIndexForImage(int current, int? needBytes) {
  if (needBytes == null || virtCreateDiskSteps[current] * (1 << 30) >= needBytes) {
    return current;
  }
  final i = virtCreateDiskSteps.indexWhere((g) => g * (1 << 30) >= needBytes);
  return i >= 0 ? i : current;
}

/// Filters loaded pool volumes matching [keep], sorted by volume name.
List<VirtCreatePoolVolume> filterVirtCreateVolumes(
  Map<String, List<VirtVolume>>? byPool,
  List<VirtStoragePool> pools, {
  required bool loaded,
  required bool Function(VirtVolume v) keep,
}) => [
  if (loaded && byPool != null)
    for (final p in pools)
      for (final v in byPool[p.id]!)
        if (keep(v)) (key: '${p.id}/${v.id}', volume: v, pool: p),
]..sort((a, b) => a.volume.name.compareTo(b.volume.name));

// --- System (VM) or template (container) ---

VirtPaneGroup buildVirtCreateSystemGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required VirtHostKind host,
  required VirtGuestKind kind,
  required VirtCreateOptions options,
  required AsyncSnapshot<Object> snap,
  required bool loaded,
  required List<VirtCreatePoolVolume> media,
  required List<VirtCreatePoolVolume> images,
  required VirtCreatePoolVolume? chosenMedia,
  required VirtCreatePoolVolume? image,
  required bool fromImage,
  required bool unprivileged,
  required bool uefi,
  required bool secureBoot,
  required bool tpm,
  required VirtCreateIssue? issue,
  required bool ok,
  required ValueChanged<String?> onSelectMedia,
  required ValueChanged<bool> onUnprivilegedChanged,
  required ValueChanged<VirtCreateSource> onSelectSource,
  required void Function(String key, int? capacity) onSelectImage,
  required ValueChanged<bool> onUefiChanged,
  required ValueChanged<bool> onSecureBootChanged,
  required ValueChanged<bool> onTpmChanged,
}) {
  final lxc = kind == VirtGuestKind.lxc;
  final pve = host == VirtHostKind.pve;
  Widget? waiting() {
    if (snap.error case final e?) {
      return pane.paneText(
        e is VirtErr ? [e.title, ?e.detail].join('\n') : '$e',
        error: true,
      );
    }
    if (!loaded) {
      return const Padding(
        padding: EdgeInsets.all(7),
        child: Center(child: SizedLoading.small),
      );
    }
    return null;
  }

  // Where it is, on either host: two pools can hold files of one name, and
  // the rows would otherwise read the same.
  String sub(VirtVolume v, String pool) => [
    if (v.capacity case final size?) size.bytes2Str,
    pool,
  ].join(' · ');

  final List<Widget> rows;
  if (lxc) {
    final template = chosenMedia ?? media.firstOrNull;
    rows = [
      ?waiting(),
      if (loaded)
        media.isEmpty
            ? pane.paneText(l10n.virtNoTemplates)
            : pane.paneChoice([
                for (final (:key, volume: v, pool: _) in media)
                  VirtPaneChoice(
                    key: 'create:media:$key',
                    icon: Icons.inventory_2_outlined,
                    label: v.name.split('_').first,
                    sub: v.name.contains('_') ? v.name : null,
                    selected: template?.key == key,
                    onTap: () => onSelectMedia(key),
                  ),
              ]),
      pane.paneToggle(
        Icons.shield_outlined,
        l10n.virtUnprivileged,
        unprivileged,
        key: 'create:unprivileged',
        note: l10n.virtUnprivilegedTip,
        onChanged: onUnprivilegedChanged,
      ),
    ];
  } else {
    final windows =
        !fromImage &&
        (chosenMedia?.volume.name.toLowerCase().contains('win') ?? false);
    rows = [
      if (options.cloudImages)
        pane.paneSeg(
          Icons.install_desktop_outlined,
          libL10n.source,
          [l10n.virtInstallMedia, l10n.virtCloudImage],
          fromImage ? l10n.virtCloudImage : l10n.virtInstallMedia,
          key: 'create:source',
          onSelected: (s) => onSelectSource(
            s == l10n.virtCloudImage
                ? VirtCreateSource.image
                : VirtCreateSource.iso,
          ),
        ),
      ?waiting(),
      if (loaded && !fromImage) ...[
        pane.paneChoice([
          // Nothing to install from: a network boot, or a disk that
          // gets its system later.
          VirtPaneChoice(
            key: 'create:media:none',
            icon: Icons.block,
            label: libL10n.none,
            selected: chosenMedia == null,
            onTap: () => onSelectMedia(null),
          ),
          for (final (:key, volume: v, :pool) in media)
            VirtPaneChoice(
              key: 'create:media:$key',
              icon: Icons.album_outlined,
              label: v.name,
              sub: sub(v, pool.name),
              selected: chosenMedia?.key == key,
              onTap: () => onSelectMedia(key),
            ),
        ]),
        if (media.isEmpty) pane.paneText(l10n.virtNoIsos),
      ],
      if (loaded && fromImage) ...[
        pane.paneText(l10n.virtCloudImageTip),
        if (images.isEmpty)
          pane.paneText(
            pve ? l10n.virtNoCloudImagesPve : l10n.virtNoCloudImagesLibvirt,
          )
        else
          pane.paneChoice([
            for (final (:key, volume: v, :pool) in images)
              VirtPaneChoice(
                key: 'create:image:$key',
                icon: Icons.cloud_outlined,
                label: v.name,
                sub: [
                  sub(v, pool.name),
                  ?v.format,
                ].where((s) => s.isNotEmpty).join(' · '),
                selected: image?.key == key,
                onTap: () => onSelectImage(key, v.capacity),
              ),
          ]),
      ],
      if (options.uefi)
        pane.paneSeg(
          Icons.memory_outlined,
          l10n.virtHwFirmware,
          const ['UEFI', 'BIOS'],
          uefi ? 'UEFI' : 'BIOS',
          key: 'create:firmware',
          onSelected: (f) => onUefiChanged(f == 'UEFI'),
        ),
      if (options.uefi && options.secureBoot)
        pane.paneToggle(
          Icons.verified_user_outlined,
          l10n.virtCreateSecureBoot,
          secureBoot,
          key: 'create:secure-boot',
          note: l10n.virtCreateSecureBootNote,
          onChanged: onSecureBootChanged,
        ),
      if (options.uefi && !options.secureBoot)
        pane.paneText(l10n.virtSbUnsupported),
      if (options.tpm)
        pane.paneToggle(
          Icons.shield_outlined,
          'TPM 2.0',
          tpm,
          key: 'create:tpm',
          note: l10n.virtHwTpmNote,
          onChanged: onTpmChanged,
        ),
      if (windows && !(uefi && tpm))
        pane.paneCallout(
          l10n.virtCreateWindowsTitle,
          options.tpm
              ? l10n.virtCreateWindowsBody
              : l10n.virtCreateWindowsNoTpm,
          warn: false,
        ),
    ];
  }
  final chosen = lxc
      ? (chosenMedia ?? media.firstOrNull)?.volume.name
      : fromImage
      ? image?.volume.name
      : chosenMedia?.volume.name;
  return VirtPaneGroup(
    key: 'system',
    title: lxc ? l10n.virtTemplate : libL10n.system,
    right: lxc
        ? 'vztmpl'
        : fromImage
        ? l10n.virtCloudImage
        : l10n.virtInstallMedia,
    warn: false,
    indexNote: chosen ?? l10n.virtCreateNotChosen,
    dot: virtCreateDot(ok),
    rows: [
      ...rows,
      if (issue == VirtCreateIssue.imageSize && image?.volume.capacity != null)
        pane.paneText(
          l10n.virtCreateImageSize(image!.volume.capacity!.bytes2Str),
          error: true,
        ),
    ],
  );
}

// --- cloud-init (a cloud image) ---

VirtPaneGroup buildVirtCreateCloudInitGroup({
  required VirtPaneRows<StatefulWidget> pane,
  required bool pve,
  required VirtCreateOptions options,
  required VirtNetwork? network,
  required VirtCreateIssue? issue,
  required bool ok,
  required TextEditingController userController,
  required TextEditingController passwordController,
  required TextEditingController keysController,
  required TextEditingController hostnameController,
  required TextEditingController addressController,
  required TextEditingController gatewayController,
  required TextEditingController dnsController,
  required TextEditingController searchController,
  required bool isStatic,
  required String effectiveHostname,
  required VoidCallback onChanged,
  required VoidCallback onHostnameChanged,
  required ValueChanged<bool> onStaticChanged,
}) {
  String? on(VirtCreateIssue which, String text, TextEditingController c) =>
      issue == which && c.text.isNotEmpty ? text : null;
  final rows = <Widget>[];
  if (!options.cloudInit) {
    rows.add(
      pane.paneCallout(
        l10n.virtCiNoToolTitle,
        l10n.virtCiNoToolBody(options.cloudInitMissing ?? ''),
        key: const ValueKey('create:ci:no-tool'),
      ),
    );
  } else {
    rows.addAll([
      pane.paneText(l10n.virtCiTip),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:ci:user'),
          controller: userController,
          label: libL10n.user,
          icon: Icons.person_outline,
          hint: 'debian',
          noWrap: true,
          suggestion: false,
          errorText: on(
            VirtCreateIssue.ciUser,
            l10n.virtCiUserInvalid,
            userController,
          ),
          onChanged: (_) => onChanged(),
        ),
      ]),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:ci:password'),
          controller: passwordController,
          label: libL10n.pwd,
          icon: Icons.password,
          obscureText: true,
          noWrap: true,
          suggestion: false,
          onChanged: (_) => onChanged(),
        ),
      ]),
      pane.paneInputRow([
        Input(
          key: const ValueKey('create:ci:keys'),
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
      if (issue == VirtCreateIssue.ciCredentials &&
          userController.text.trim().isNotEmpty)
        pane.paneText(l10n.virtCiCredentialsMissing, error: true),
      if (!pve)
        pane.paneInputRow([
          Input(
            key: const ValueKey('create:ci:hostname'),
            controller: hostnameController,
            label: l10n.virtHostname,
            icon: Icons.dns_outlined,
            noWrap: true,
            suggestion: false,
            errorText:
                issue == VirtCreateIssue.ciHostname &&
                    effectiveHostname.isNotEmpty
                ? l10n.virtCreateNameInvalidPve
                : null,
            onChanged: (_) => onHostnameChanged(),
          ),
        ])
      else
        pane.paneText(l10n.virtCiHostnamePve),
      if (network != null) ...[
        pane.paneSeg(
          Icons.lan_outlined,
          libL10n.addr,
          ['DHCP', l10n.virtCiStatic],
          isStatic ? l10n.virtCiStatic : 'DHCP',
          key: 'create:ci:ip',
          onSelected: (v) => onStaticChanged(v != 'DHCP'),
        ),
        if (isStatic) ...[
          pane.paneInputRow([
            Input(
              key: const ValueKey('create:ci:address'),
              controller: addressController,
              label: 'IPv4 / CIDR',
              icon: Icons.language,
              hint: '10.0.0.5/24',
              noWrap: true,
              suggestion: false,
              errorText: on(
                VirtCreateIssue.ciAddress,
                l10n.virtCiAddressInvalid,
                addressController,
              ),
              onChanged: (_) => onChanged(),
            ),
          ]),
          pane.paneInputRow([
            Input(
              key: const ValueKey('create:ci:gateway'),
              controller: gatewayController,
              label: libL10n.gateway,
              icon: Icons.router_outlined,
              hint: '10.0.0.1',
              noWrap: true,
              suggestion: false,
              errorText: on(
                VirtCreateIssue.ciGateway,
                l10n.virtCiGatewayInvalid,
                gatewayController,
              ),
              onChanged: (_) => onChanged(),
            ),
          ]),
        ],
        pane.paneInputRow([
          Input(
            key: const ValueKey('create:ci:dns'),
            controller: dnsController,
            label: 'DNS',
            icon: Icons.dns_outlined,
            hint: isStatic ? '1.1.1.1 9.9.9.9' : l10n.virtCiDnsFromDhcp,
            noWrap: true,
            suggestion: false,
            errorText: on(
              VirtCreateIssue.ciDns,
              l10n.virtCiDnsInvalid,
              dnsController,
            ),
            onChanged: (_) => onChanged(),
          ),
        ]),
        pane.paneInputRow([
          Input(
            key: const ValueKey('create:ci:search'),
            controller: searchController,
            label: l10n.virtCiSearch,
            icon: Icons.travel_explore,
            hint: 'lab.example',
            noWrap: true,
            suggestion: false,
            errorText: on(
              VirtCreateIssue.ciSearch,
              l10n.virtCreateNameInvalidPve,
              searchController,
            ),
            onChanged: (_) => onChanged(),
          ),
        ]),
      ],
      if (!pve) pane.paneText(l10n.virtCiSeedNote),
    ]);
  }
  return VirtPaneGroup(
    key: 'cloud-init',
    title: 'cloud-init',
    right: pve ? 'cloudinit' : 'NoCloud',
    warn: false,
    indexNote: options.cloudInit
        ? userController.text.trim().ifEmpty(l10n.virtCreateNotChosen)
        : l10n.virtCiNoToolTitle,
    dot: virtCreateDot(ok && options.cloudInit),
    rows: rows,
  );
}
