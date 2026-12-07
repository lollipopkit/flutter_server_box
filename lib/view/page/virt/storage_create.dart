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

const _unset = Object();

final class _PoolCreateState {
  const _PoolCreateState({
    this.type,
    this.node,
    this.creating = false,
    this.rev = 0,
  });

  final String? type;
  final String? node;
  final bool creating;
  final int rev;

  _PoolCreateState copyWith({
    Object? type = _unset,
    Object? node = _unset,
    bool? creating,
    int? rev,
  }) => _PoolCreateState(
    type: identical(type, _unset) ? this.type : type as String?,
    node: identical(node, _unset) ? this.node : node as String?,
    creating: creating ?? this.creating,
    rev: rev ?? this.rev,
  );
}

final _poolCreateProvider = NotifierProvider.autoDispose
    .family<_PoolCreateNotifier, _PoolCreateState, Object>(
      _PoolCreateNotifier.new,
    );

final class _PoolCreateNotifier extends Notifier<_PoolCreateState> {
  _PoolCreateNotifier(this.key);

  final Object key;

  @override
  _PoolCreateState build() => const _PoolCreateState();

  void setType(String value) => state = state.copyWith(type: value);
  void setNode(String value) => state = state.copyWith(node: value);
  void setCreating(bool value) => state = state.copyWith(creating: value);
  void bump() => state = state.copyWith(rev: state.rev + 1);
}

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
  final _stateKey = Object();
  final _name = TextEditingController();
  final _source = TextEditingController();
  final _mount = TextEditingController();

  _PoolCreateNotifier get _notifier =>
      ref.read(_poolCreateProvider(_stateKey).notifier);

  @override
  void dispose() {
    _name.dispose();
    _source.dispose();
    _mount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(_poolCreateProvider(_stateKey));
    final host = ref.watch(virtHostProvider(widget.serverId));
    final caps = host.data?.capabilities ?? const VirtCapabilities();
    final pve = host.kind == VirtHostKind.pve;
    final types = caps.poolTypes;
    final type = types.contains(form.type) ? form.type! : types.firstOrNull;
    final nodes = [
      for (final n in host.data?.host.nodes ?? const <VirtNode>[])
        if (n.online) n.name,
    ];
    final node = nodes.contains(form.node) ? form.node : nodes.firstOrNull;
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
        !form.creating &&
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
          SizedBox(height: 3, child: form.creating ? const ProgressLine() : null),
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
                      onChanged: (_) => _notifier.bump(),
                    )]),
                    if (pve && nodes.length > 1)
                      paneSeg(
                        Icons.dns_outlined,
                        libL10n.node,
                        nodes,
                        node,
                        key: 'pool:new:node',
                        onSelected: _notifier.setNode,
                      ),
                    paneChoice([
                      for (final t in types)
                        VirtPaneChoice(
                          key: 'pool:new:type:$t',
                          icon: _typeIcon(t),
                          label: _typeLabel(t),
                          sub: t,
                          selected: t == type,
                          onTap: () => _notifier.setType(t),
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
                      onChanged: (_) => _notifier.bump(),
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
                        onChanged: (_) => _notifier.bump(),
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
    _notifier.setCreating(true);
    try {
      await ref.read(virtHostProvider(widget.serverId).notifier).manage(change);
      if (!mounted) return;
      Toast.success(libL10n.success);
      widget.onCreated(pve ? '${change.node}/${change.name}' : change.name);
    } catch (e, s) {
      toastVirtError(e, s, 'Virtualization new pool');
    } finally {
      if (mounted) _notifier.setCreating(false);
    }
  }
}
