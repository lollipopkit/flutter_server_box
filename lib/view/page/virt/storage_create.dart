import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/widget/progress_line.dart';

/// A new pool (libvirt) or storage (PVE) — the design's form in the detail
/// pane: a name, what it is, where it comes from.
class VirtPoolCreateView extends ConsumerStatefulWidget {
  const VirtPoolCreateView({
    super.key,
    required this.serverId,
    required this.onCancel,
    required this.onCreated,
    this.leading,
  });

  final String serverId;
  final VoidCallback onCancel;

  /// The new pool's id.
  final ValueChanged<String> onCreated;
  final Widget? leading;

  @override
  ConsumerState<VirtPoolCreateView> createState() => _VirtPoolCreateViewState();
}

class _VirtPoolCreateViewState extends ConsumerState<VirtPoolCreateView>
    with VirtPaneRows<VirtPoolCreateView> {
  final _name = TextEditingController();
  final _source = TextEditingController();
  final _mount = TextEditingController();
  String? _type;
  String? _node;
  var _creating = false;

  @override
  void dispose() {
    _name.dispose();
    _source.dispose();
    _mount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final host = ref.watch(virtHostProvider(widget.serverId));
    final caps = host.data?.capabilities ?? const VirtCapabilities();
    final pve = host.kind == VirtHostKind.pve;
    final types = caps.poolTypes;
    final type = types.contains(_type) ? _type! : types.firstOrNull;
    final nodes = [
      for (final n in host.data?.host.nodes ?? const <VirtNode>[])
        if (n.online) n.name,
    ];
    final node = nodes.contains(_node) ? _node : nodes.firstOrNull;
    final pools = ref.watch(virtStoragePoolsProvider(widget.serverId)).value ?? const [];
    final name = _name.text.trim();
    // A netfs pool is mounted somewhere of its own; the form offers one.
    final mount = _mount.text.trim().isEmpty && name.isNotEmpty
        ? '/mnt/$name'
        : _mount.text.trim();
    final change = type == null
        ? null
        : VirtPoolCreate(
            name: name,
            type: type,
            source: _source.text.trim(),
            target: type == 'netfs' ? mount : null,
            node: pve ? node : null,
          );
    final issue = change == null
        ? null
        : virtResourceIssue(
            change,
            host: pve ? VirtHostKind.pve : VirtHostKind.libvirt,
            pools: pools,
          );
    final nameIssue = switch (issue) {
      VirtResIssue.nameEmpty || VirtResIssue.nameInvalid || VirtResIssue.nameTaken =>
        virtResIssueText(issue),
      _ => null,
    };
    final sourceIssue = _source.text.isEmpty ? null : switch (issue) {
      VirtResIssue.sourceInvalid => virtResIssueText(issue),
      _ => null,
    };
    final (sourceLabel, sourceHint) = switch (type) {
      'netfs' || 'nfs' => (l10n.virtPoolSourceNfs, '10.0.0.5:/export/data'),
      'logical' => (l10n.virtPoolSourceVg, 'vg_data'),
      'lvmthin' => (l10n.virtPoolSourceThin, 'pve/data'),
      'zfspool' => (l10n.virtPoolSourceZfs, 'rpool/data'),
      _ => (libL10n.path, pve ? '/mnt/data' : '/var/lib/libvirt/$name'),
    };
    final ready =
        change != null &&
        issue == null &&
        !_creating &&
        (!pve || (node != null && node.isNotEmpty));
    return Scaffold(
      appBar: virtResourceBar(
        name: pve ? l10n.virtStorageAdd : l10n.virtPoolNew,
        icon: Icons.add_circle_outline,
        leading: widget.leading,
        actions: [
          BarAction(
            icon: Icons.close,
            label: libL10n.cancel,
            onTap: widget.onCancel,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(height: 3, child: _creating ? const ProgressLine() : null),
          Expanded(
            child: buildPaneGroups(
              [
                VirtPaneGroup(
                  key: 'new',
                  title: pve ? libL10n.storage : l10n.virtPool,
                  right: ref.read(serversProvider).servers[widget.serverId]?.name ?? '',
                  warn: false,
                  indexNote: type ?? '',
                  rows: [
                    paneInputRow([Input(
                      key: const ValueKey('pool:new:name'),
                      controller: _name,
                      label: libL10n.name,
                      icon: Icons.label_outline,
                      hint: 'backup-2',
                      noWrap: true,
                      suggestion: false,
                      errorText: name.isEmpty ? null : nameIssue,
                      onChanged: (_) => setState(() {}),
                    )]),
                    if (pve && nodes.length > 1)
                      paneSeg(
                        Icons.dns_outlined,
                        libL10n.node,
                        nodes,
                        node,
                        key: 'pool:new:node',
                        onSelected: (n) => setState(() => _node = n),
                      ),
                    paneChoice([
                      for (final t in types)
                        VirtPaneChoice(
                          key: 'pool:new:type:$t',
                          icon: _typeIcon(t),
                          label: _typeLabel(t),
                          sub: t,
                          selected: t == type,
                          onTap: () => setState(() => _type = t),
                        ),
                    ]),
                    paneInputRow([Input(
                      key: const ValueKey('pool:new:source'),
                      controller: _source,
                      label: sourceLabel,
                      icon: Icons.folder_outlined,
                      hint: sourceHint,
                      noWrap: true,
                      suggestion: false,
                      errorText: sourceIssue,
                      onChanged: (_) => setState(() {}),
                    )]),
                    if (type == 'netfs')
                      paneInputRow([Input(
                        key: const ValueKey('pool:new:mount'),
                        controller: _mount,
                        label: l10n.virtPoolMountPoint,
                        icon: Icons.folder_open,
                        hint: mount.isEmpty ? '/mnt/data' : mount,
                        noWrap: true,
                        suggestion: false,
                        errorText: issue == VirtResIssue.targetInvalid
                            ? virtResIssueText(issue)
                            : null,
                        onChanged: (_) => setState(() {}),
                      )]),
                    if (type == 'logical') paneText(l10n.virtPoolLogicalNote),
                    paneActions([
                      VirtPaneAction(
                        libL10n.cancel,
                        icon: Icons.close,
                        onTap: widget.onCancel,
                      ),
                      VirtPaneAction(
                        libL10n.create,
                        key: 'pool:new:create',
                        primary: true,
                        onTap: ready ? () => unawaited(_create(change, pve)) : null,
                      ),
                    ]),
                  ],
                ),
              ],
              onRefresh: () async {},
            ),
          ),
        ],
      ),
    );
  }

  static IconData _typeIcon(String t) => switch (t) {
    'dir' => Icons.folder_outlined,
    'logical' || 'lvmthin' => Icons.layers_outlined,
    'netfs' || 'nfs' => Icons.lan_outlined,
    'zfspool' => Icons.storage_outlined,
    _ => Icons.storage_outlined,
  };

  static String _typeLabel(String t) => switch (t) {
    'dir' => libL10n.folder,
    'logical' => l10n.virtPoolTypeVg,
    'lvmthin' => 'LVM-thin',
    'netfs' || 'nfs' => 'NFS',
    'zfspool' => 'ZFS',
    _ => t,
  };

  Future<void> _create(VirtPoolCreate change, bool pve) async {
    setState(() => _creating = true);
    try {
      await ref.read(virtHostProvider(widget.serverId).notifier).manage(change);
      if (!mounted) return;
      Toast.success(libL10n.success);
      widget.onCreated(pve ? '${change.node}/${change.name}' : change.name);
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization new pool');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }
}
