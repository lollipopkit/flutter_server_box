import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';

final _deleteStorageProvider = NotifierProvider.autoDispose
    .family<_DeleteStorageNotifier, bool, Object>(_DeleteStorageNotifier.new);

final class _DeleteStorageNotifier extends Notifier<bool> {
  _DeleteStorageNotifier(this.key);

  final Object key;

  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final class _UploadSheetState {
  const _UploadSheetState({required this.volumes, this.revision = 0});

  final List<VirtVolume> volumes;
  final int revision;
}

final _uploadSheetProvider = NotifierProvider.autoDispose.family<
  _UploadSheetNotifier,
  _UploadSheetState,
  ({Object key, List<VirtVolume> initial})
>(_UploadSheetNotifier.new);

final class _UploadSheetNotifier extends Notifier<_UploadSheetState> {
  _UploadSheetNotifier(this._arg);

  final ({Object key, List<VirtVolume> initial}) _arg;

  @override
  _UploadSheetState build() => _UploadSheetState(volumes: _arg.initial);

  void bump({List<VirtVolume>? volumes}) => state = _UploadSheetState(
    volumes: volumes ?? state.volumes,
    revision: state.revision + 1,
  );
}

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
  final stateKey = Object();
  // `pool-delete` removes an empty directory and nothing else.
  final canDeleteStorage =
      caps.poolDeleteStorage && vols.isEmpty && pool.type != 'logical';
  final res = await context.showSheet<({bool confirmed, bool deleteStorage})>(
    title: libL10n.attention,
    child: Consumer(
      builder: (context, ref, _) {
        final deleteStorage = ref.watch(_deleteStorageProvider(stateKey));
        return Column(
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
              Text(
                l10n.virtPoolDeleteKeepsVolumes(vols.length),
                style: UIs.text12Grey,
              ),
            ],
            if (canDeleteStorage && pool.path != null)
              CheckboxListTile(
                key: const ValueKey('pool:delete:storage'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: deleteStorage,
                title: Text(l10n.virtPoolDeleteStorage),
                subtitle: Text(pool.path!, style: UIs.text12Grey),
                onChanged: (v) => ref
                    .read(_deleteStorageProvider(stateKey).notifier)
                    .set(v ?? false),
              ),
          ],
        );
      },
    ),
    actions: [
      Btn.cancel(),
      Consumer(
        builder: (sheetCtx, ref, _) => Btn.ok(
          red: true,
          onTap: () => sheetCtx.popSheet((
            confirmed: true,
            deleteStorage: ref.read(_deleteStorageProvider(stateKey)),
          )),
        ),
      ),
    ],
  );
  return res ?? (confirmed: false, deleteStorage: false);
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
  final sheetArg = (key: Object(), initial: readVolumes());
  final ctrl = TextEditingController(
    text: base
        .replaceAll(RegExp(r'[^A-Za-z0-9._+-]'), '-')
        .replaceFirst(RegExp(r'^[.+-]+'), ''),
  );
  final name = await context.showSheet<String>(
    title: l10n.virtUploadTo(pool.name),
    child: DisposeWith(
      notifiers: [ctrl],
      child: Consumer(
        builder: (context, ref, _) {
          final sheet = ref.watch(_uploadSheetProvider(sheetArg));
          final issue = virtResIssueText(
            virtUploadIssue(
              pool,
              ctrl.text.trim(),
              size,
              volumes: sheet.volumes,
            ),
          );
          return Column(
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
                onChanged: (_) =>
                    ref.read(_uploadSheetProvider(sheetArg).notifier).bump(),
              ),
              Text('${size.bytes2Str} · $base', style: UIs.text12Grey),
            ],
          );
        },
      ),
    ),
    actions: [
      Btn.cancel(),
      Consumer(
        builder: (sheetCtx, ref, _) => Btn.text(
          text: libL10n.upload,
          onTap: () {
            final n = ctrl.text.trim();
            final vols = readVolumes();
            if (virtUploadIssue(pool, n, size, volumes: vols) != null) {
              ref
                  .read(_uploadSheetProvider(sheetArg).notifier)
                  .bump(volumes: vols);
              return;
            }
            sheetCtx.popSheet(n);
          },
        ),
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
