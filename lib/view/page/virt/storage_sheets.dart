import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';

/// Confirms deleting [v] from [pool].
Future<bool> showVirtVolumeDeleteSheet(
  BuildContext context,
  VirtStoragePool pool,
  VirtVolume v,
) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(l10n.virtVolDeleteAsk(v.name, pool.name)),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Confirms stopping (libvirt) or disabling (PVE) [pool].
Future<bool> showVirtPoolStopSheet(
  BuildContext context,
  VirtStoragePool pool, {
  required bool pve,
}) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          pve ? l10n.virtStorageDisableAsk(pool.name) : l10n.virtPoolStopAsk(pool.name),
        ),
        // `/storage/<name>` is the cluster's, not this node's.
        if (pve) ...[
          UIs.height7,
          Text(l10n.virtStorageClusterWide, style: UIs.text12Grey),
        ],
      ],
    ),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Confirms deleting [pool] and optionally deleting its backing directory.
Future<({bool confirmed, bool deleteStorage})> showVirtPoolDeleteSheet(
  BuildContext context,
  VirtStoragePool pool,
  List<VirtVolume> vols,
  VirtCapabilities caps, {
  required bool pve,
}) async {
  var deleteStorage = false;
  // `pool-delete` removes an empty directory and nothing else.
  final canDeleteStorage =
      caps.poolDeleteStorage && vols.isEmpty && pool.type != 'logical';
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: StatefulBuilder(
      builder: (context, setDialog) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            pve
                ? l10n.virtStorageRemoveAsk(pool.name)
                : l10n.virtPoolDeleteAsk(pool.name),
          ),
          if (pve) ...[
            UIs.height7,
            Text(l10n.virtStorageClusterWide, style: UIs.text12Grey),
          ],
          if (vols.isNotEmpty) ...[
            UIs.height7,
            Text(l10n.virtPoolDeleteKeepsVolumes(vols.length), style: UIs.text12Grey),
          ],
          if (canDeleteStorage && pool.path != null)
            CheckboxListTile(
              key: const ValueKey('pool:delete:storage'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: deleteStorage,
              title: Text(l10n.virtPoolDeleteStorage),
              subtitle: Text(pool.path!, style: UIs.text12Grey),
              onChanged: (v) => setDialog(() => deleteStorage = v ?? false),
            ),
        ],
      ),
    ),
    actions: Btnx.cancelRedOk,
  );
  return (confirmed: ok == true, deleteStorage: deleteStorage);
}

/// Picks a local file and asks for its target name in [pool].
Future<({File file, int size, String name})?> showVirtPoolUploadSheet(
  BuildContext context,
  VirtStoragePool pool, {
  required List<VirtVolume> Function() readVolumes,
}) async {
  final path = await Pfs.pickFilePath();
  if (path == null || !context.mounted) return null;
  final file = File(path);
  final int size;
  try {
    size = await file.length();
  } catch (e) {
    Toast.error(libL10n.fail, body: '$e');
    return null;
  }
  if (!context.mounted) return null;
  final base = path.split(RegExp(r'[/\\]')).last;
  var vols = readVolumes();
  StateSetter? refreshDialog;
  final ctrl = TextEditingController(
    text: base
        .replaceAll(RegExp(r'[^A-Za-z0-9._+-]'), '-')
        .replaceFirst(RegExp(r'^[.+-]+'), ''),
  );
  final name = await context.showSheet<String>(
    title: l10n.virtUploadTo(pool.name),
    child: StatefulBuilder(
      builder: (context, setDialog) {
        refreshDialog = setDialog;
        final issue = virtResIssueText(
          virtUploadIssue(pool, ctrl.text.trim(), size, volumes: vols),
        );
        return DisposeWith(
          notifiers: [ctrl],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Input(
                key: const ValueKey('pool:upload:name'),
                controller: ctrl,
                label: libL10n.name,
                icon: Icons.label_outline,
                noWrap: true,
                suggestion: false,
                errorText: issue,
                onChanged: (_) => setDialog(() {}),
              ),
              Text('${size.bytes2Str} · $base', style: UIs.text12Grey),
            ],
          ),
        );
      },
    ),
    actions: [
      Btn.cancel(),
      Btn.text(
        text: libL10n.upload,
        onTap: () {
          final n = ctrl.text.trim();
          vols = readVolumes();
          if (virtUploadIssue(pool, n, size, volumes: vols) != null) {
            refreshDialog?.call(() {});
            return;
          }
          context.popSheet(n);
        },
      ),
    ],
  );
  if (name == null) return null;
  return (file: file, size: size, name: name);
}

/// Picks another storage pool to switch to.
Future<String?> showVirtPoolPickSheet(
  BuildContext context,
  List<VirtStoragePool> all,
  String currentPoolId,
) {
  return showRowsSheet<String>(
    context,
    rows: (ctx) => [
      for (final p in all)
        ListTile(
          selected: p.id == currentPoolId,
          leading: const Icon(Icons.storage_outlined),
          title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [p.type, ?p.node].join(' · '),
            style: UIs.textGrey,
          ),
          onTap: () => Navigator.of(ctx).pop(p.id),
        ),
    ],
  );
}
