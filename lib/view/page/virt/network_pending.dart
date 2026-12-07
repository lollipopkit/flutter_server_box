import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/view/page/virt/common.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

/// A node's network configuration written but not applied (PVE), with the
/// diff, Revert and Apply — PVE's own "Pending changes" and "Apply
/// Configuration". Nothing where nothing waits.
class VirtNetworkPendingCard extends ConsumerWidget {
  const VirtNetworkPendingCard({super.key, required this.serverId, this.node});

  final String serverId;

  /// Only this node's; every node's when null.
  final String? node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = ref.watch(virtNetworkChangesProvider(serverId)).value;
    final ops = ref.watch(
      virtHostProvider(serverId).select((s) => s.resourceOps),
    );
    // Any change to a node's networks holds its Apply and Revert.
    bool busyOn(String node) =>
        ops.contains('nets') ||
        ops.contains(VirtResourceChange.netNodeScope(node));
    final shown = [
      for (final c in changes ?? const <VirtNetworkChanges>[])
        if (node == null || c.node == node) c,
    ];
    if (shown.isEmpty) return UIs.placeholder;
    final warn = StatePalette.warn;
    return Column(
      children: [
        for (final c in shown)
          CardX(
            key: ValueKey('net:pending:${c.node}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 9, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.schedule, size: 18, color: warn),
                      UIs.width7,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.virtNetPendingTitle(c.node),
                              style: UIs.text13Bold.copyWith(color: warn),
                            ),
                            Text(l10n.virtNetPendingTip, style: UIs.text12Grey),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 3,
                    children: [
                      Btn.text(
                        text: l10n.virtNetPendingShow,
                        onTap: () => unawaited(_showDiff(context, c)),
                      ),
                      Btn.text(
                        key: ValueKey('net:pending:${c.node}:revert'),
                        text: l10n.virtHwRevert,
                        textStyle: TextStyle(color: Theme.of(context).colorScheme.error),
                        onTap: busyOn(c.node)
                            ? null
                            : () => unawaited(_revert(context, ref, c)),
                      ),
                      Btn.text(
                        key: ValueKey('net:pending:${c.node}:apply'),
                        text: l10n.virtNetApply,
                        onTap: busyOn(c.node)
                            ? null
                            : () => unawaited(_apply(context, ref, c)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static Future<void> _showDiff(BuildContext context, VirtNetworkChanges c) =>
      context.showSheet<void>(
        title: l10n.virtNetPendingTitle(c.node),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SelectableText(
            c.diff.trimRight(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
          ),
        ),
        actions: [Btn.ok()],
      );

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    VirtNetworkChanges c,
  ) async {
    final ok = await context.showSheet<bool>(
      title: l10n.virtNetApply,
      child: Text(l10n.virtNetApplyAsk(c.node)),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    await virtManage(ref, serverId, VirtNetworkApply(c.node));
  }

  Future<void> _revert(
    BuildContext context,
    WidgetRef ref,
    VirtNetworkChanges c,
  ) async {
    final ok = await context.showSheet<bool>(
      title: l10n.virtHwRevert,
      child: Text(l10n.virtNetRevertAsk(c.node)),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    await virtManage(ref, serverId, VirtNetworkRevert(c.node));
  }
}

/// The configuration file of a network, as the design's "配置文件" group: the
/// definition libvirt would write, or PVE's `/etc/network/interfaces` entry.
String? virtNetworkConfigText(VirtNetwork net) {
  if (net.xml.isNotEmpty) return net.xml;
  if (net.node == null) return null;
  final ipv4 = net.ipv4Cidr;
  final ipv6 = net.cidrs.where((c) => c != ipv4).firstOrNull;
  final lines = [
    'auto ${net.name}',
    'iface ${net.name} inet ${ipv4 == null ? 'manual' : 'static'}',
    if (ipv4 != null) ' address $ipv4',
    if (net.gateway case final g?) ' gateway $g',
    ' bridge-ports ${net.ports.isEmpty ? 'none' : net.ports.join(' ')}',
    ' bridge-stp off',
    ' bridge-fd 0',
    if (net.vlanAware ?? false) ...[' bridge-vlan-aware yes', ' bridge-vids 2-4094'],
    if (ipv6 != null) ...['', 'iface ${net.name} inet6 static', ' address $ipv6'],
  ];
  return lines.join('\n');
}

/// Confirms restarting [net] so its pending definition takes effect.
Future<bool> showVirtNetRestartSheet(
  BuildContext context,
  VirtNetwork net,
) async {
  final ok = await context.showSheet<bool>(
    title: l10n.virtNetRestart,
    child: Text(
      net.users.isEmpty
          ? l10n.virtNetRestartAskNone(net.name)
          : l10n.virtNetRestartAsk(net.name, net.users.length),
    ),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Confirms stopping [net] when guests are attached to it.
Future<bool> showVirtNetStopSheet(
  BuildContext context,
  VirtNetwork net,
) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(l10n.virtNetStopAsk(net.name, net.users.length)),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Confirms deleting [net].
Future<bool> showVirtNetDeleteSheet(
  BuildContext context,
  VirtNetwork net,
  VirtCapabilities caps,
) async {
  final ok = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(
      caps.networkApply
          ? l10n.virtNetDeleteAskPve(net.name, net.node ?? '')
          : l10n.virtNetDeleteAsk(net.name),
    ),
    actions: Btnx.cancelRedOk,
  );
  return ok == true;
}

/// Picks another network to switch to.
Future<String?> showVirtNetPickSheet(
  BuildContext context,
  List<VirtNetwork> all,
  String currentNetId,
) {
  return showRowsSheet<String>(
    context,
    rows: (ctx) => [
      for (final n in all)
        ListTile(
          selected: n.id == currentNetId,
          leading: const Icon(Icons.lan_outlined),
          title: Text(n.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            [n.modeLabel, ?n.node].join(' · '),
            style: UIs.textGrey,
          ),
          onTap: () => Navigator.of(ctx).pop(n.id),
        ),
    ],
  );
}
