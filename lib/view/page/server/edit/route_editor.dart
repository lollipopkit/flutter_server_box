import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/server.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/agent.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/tailcat_addr.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;

import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/private_key.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/route/credentials_page.dart';
import 'package:server_box/view/page/route/nodes_page.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/server/edit/route_batch_apply.dart';
import 'package:server_box/view/page/server/edit/route_canvas.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';
import 'package:server_box/view/page/tailscale/edit.dart';
import 'package:server_box/view/widget/cert_sheet.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';

/// Advanced route list editor shown inside `ServerEditPage` when in Advanced
/// mode (#2107 Phase 5).
class RouteEditorSection extends ConsumerWidget {
  const RouteEditorSection({
    super.key,
    required this.serverId,
    required this.draft,
    required this.otherIsLocal,
    required this.tailcatAvailable,
    required this.persistedCredIdsWithPwd,
    required this.onChanged,
    required this.onPromoted,
  });

  final String serverId;
  final RouteDraftState draft;
  final bool otherIsLocal;
  final bool tailcatAvailable;
  final Set<String> persistedCredIdsWithPwd;
  final ValueChanged<RouteDraftState> onChanged;
  final void Function(Set<String> promotedNodeIds, Set<String> promotedCredIds)
  onPromoted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeNodes = {
      for (final n in ref.watch(routeNodesProvider)) n.id: n,
    };
    final storeCreds = {
      for (final c in ref.watch(routeCredentialsProvider)) c.id: c,
    };
    final tsAccounts = {
      for (final a in ref.watch(tailscaleAccountProvider).accounts) a.id: a,
    };
    final serversById = ref.watch(serversProvider).servers;
    final merged = draft.mergedMaps(
      serverId: serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RouteTopologyCanvas(
          serverId: serverId,
          draft: draft,
          otherIsLocal: otherIsLocal,
          tailcatAvailable: tailcatAvailable,
          persistedCredIdsWithPwd: persistedCredIdsWithPwd,
          onChanged: onChanged,
          onPromoted: onPromoted,
          onExpand: () => _openFullCanvas(context, ref),
        ),
        UIs.height7,
        if (draft.routes.isEmpty)
          CardX(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 13),
              child: Center(
                child: Text(libL10n.empty, style: UIs.textGrey),
              ),
            ),
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (oldIndex, newIndex) {
              final next = List<ServerRoute>.from(draft.routes);
              final moved = next.removeAt(oldIndex);
              next.insert(newIndex, moved);
              onChanged(draft.copyWith(routes: next));
            },
            children: [
              for (var i = 0; i < draft.routes.length; i++)
                _buildRouteRow(
                  context,
                  ref,
                  index: i,
                  route: draft.routes[i],
                  allNodes: merged.nodesById,
                  allCreds: merged.credsById,
                  tsAccounts: tsAccounts,
                  serversById: serversById,
                  storeNodes: storeNodes,
                  storeCreds: storeCreds,
                ),
            ],
          ),
        UIs.height7,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _openAddRoute(context, ref),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.routeAddRoute),
            ),
            if (draft.routes.isNotEmpty)
              Btn.row(
                icon: const Icon(Icons.playlist_add_check_outlined, size: 18),
                text: l10n.routeBatchApply,
                onTap: () => showRouteBatchApplySheet(
                  context,
                  ref: ref,
                  sourceServerId: serverId,
                  sourceDraft: draft,
                ),
              ),
          ],
        ),
        UIs.height7,
        _buildDialModeRow(context),
      ],
    );
  }

  Widget _buildDialModeRow(BuildContext context) {
    final mode = draft.dialMode;
    final label = switch (mode) {
      null => l10n.routeDialModeGlobal,
      DialMode.sequential => l10n.routeDialModeSequential,
      DialMode.race => l10n.routeDialModeRace,
    };
    return ListTile(
      leading: const Icon(Icons.alt_route),
      title: Text(l10n.routeDialMode),
      trailing: ContextMenuButton(
        actions: () => [
          ContextMenuAction(
            text: l10n.routeDialModeGlobal,
            checked: mode == null,
            onTap: () => onChanged(draft.copyWith(dialMode: () => null)),
          ),
          ContextMenuAction(
            text: l10n.routeDialModeSequential,
            checked: mode == DialMode.sequential,
            onTap: () => onChanged(
              draft.copyWith(dialMode: () => DialMode.sequential),
            ),
          ),
          ContextMenuAction(
            text: l10n.routeDialModeRace,
            checked: mode == DialMode.race,
            onTap: () => onChanged(
              draft.copyWith(dialMode: () => DialMode.race),
            ),
          ),
        ],
        child: ContextMenuButton.value(Text(label)),
      ),
    ).cardx;
  }

  Widget _buildRouteRow(
    BuildContext context,
    WidgetRef ref, {
    required int index,
    required ServerRoute route,
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
  }) {
    final node = allNodes[route.nodeId];
    final title = node == null
        ? route.nodeId
        : RouteDraftState.describeNode(
            node,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final hopChain = node == null
        ? null
        : RouteDraftState.hopChainSummary(
            node,
            allNodes: allNodes,
            allCreds: allCreds,
            tsAccounts: tsAccounts,
            serversById: serversById,
          );
    final isPersistedOwned =
        node != null &&
        node.isOwned &&
        node is! LocalNode &&
        _isOwnedClosureSyncedWithStore(
          node.id,
          allNodes: allNodes,
          allCreds: allCreds,
          storeNodes: storeNodes,
          storeCreds: storeCreds,
        );
    final badge = node == null
        ? null
        : (node.isShared ? l10n.routeSharedBadge : l10n.routePrivateBadge);

    return CardX(
      key: ValueKey('route-$index-${route.nodeId}'),
      child: ListTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.drag_indicator, size: 18),
              ),
            ),
            Icon(node == null ? Icons.help_outline : nodeKindIcon(node.kind)),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: route.enabled ? null : UIs.textGrey,
              ),
            ),
            if (badge != null) ...[
              UIs.width7,
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(badge, style: UIs.text11Grey),
              ),
            ],
          ],
        ),
        subtitle: hopChain == null
            ? null
            : Text(
                '→ $hopChain',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey,
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchX(
              value: route.enabled,
              onChanged: (v) {
                final next = List<ServerRoute>.from(draft.routes);
                next[index] = ServerRoute(nodeId: route.nodeId, enabled: v);
                onChanged(draft.copyWith(routes: next));
              },
            ),
            ContextMenuButton(
              actions: () => [
                ContextMenuAction(
                  icon: Icons.edit_outlined,
                  text: libL10n.edit,
                  onTap: () => _openEditRoute(context, ref, index),
                ),
                if (isPersistedOwned)
                  ContextMenuAction(
                    icon: Icons.ios_share,
                    text: l10n.routePromoteToShared,
                    onTap: () => _promoteNode(context, ref, node.id),
                  ),
                ContextMenuAction(
                  icon: Icons.delete_outline,
                  text: libL10n.delete,
                  destructive: true,
                  onTap: () {
                    final next = List<ServerRoute>.from(draft.routes)
                      ..removeAt(index);
                    onChanged(draft.copyWith(routes: next).pruned(storeNodes));
                  },
                ),
              ],
            ),
          ],
        ),
        onTap: () => _openEditRoute(context, ref, index),
      ),
    );
  }

  bool _isOwnedClosureSyncedWithStore(
    String startNodeId, {
    required Map<String, Node> allNodes,
    required Map<String, rc.Credential> allCreds,
    required Map<String, Node> storeNodes,
    required Map<String, rc.Credential> storeCreds,
  }) {
    final seen = <String>{};
    String? cur = startNodeId;
    while (cur != null && seen.add(cur)) {
      final draftNode = allNodes[cur];
      if (draftNode == null) return false;
      if (draftNode.isOwned) {
        final storedNode = storeNodes[cur];
        if (storedNode == null || storedNode != draftNode) return false;
      }
      if (draftNode.credentialId case final cid?) {
        final draftCred = allCreds[cid];
        if (draftCred == null) return false;
        if (draftCred.isOwned) {
          final storedCred = storeCreds[cid];
          if (storedCred == null || storedCred != draftCred) return false;
        }
      }
      cur = draftNode.via;
    }
    return true;
  }

  Future<void> _promoteNode(
    BuildContext context,
    WidgetRef ref,
    String nodeId,
  ) async {
    final preview = Stores.node.promotePreview(nodeId);
    final names = await showPromoteToSharedSheet(context, nodeId: nodeId);
    if (names == null || !context.mounted) return;
    try {
      ref.read(routeNodesProvider.notifier).promote(nodeId, names: names);
      final promotedNodeIds = {
        for (final item in preview)
          if (!item.isCredential) item.id,
      };
      final promotedCredIds = {
        for (final item in preview)
          if (item.isCredential) item.id,
      };
      onPromoted(promotedNodeIds, promotedCredIds);
      Toast.success(libL10n.success);
    } catch (e, s) {
      if (context.mounted) context.showErrSheet(e, s);
    }
  }

  Future<void> _openFullCanvas(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (_) => RouteCanvasPage(
          serverId: serverId,
          initialDraft: draft,
          otherIsLocal: otherIsLocal,
          tailcatAvailable: tailcatAvailable,
          persistedCredIdsWithPwd: persistedCredIdsWithPwd,
          onPromoted: onPromoted,
          onDraftChanged: onChanged,
        ),
      ),
    );
  }

  Future<void> _openAddRoute(BuildContext context, WidgetRef ref) async {
    final updated = await showRouteItemEditorSheet(
      context,
      ref: ref,
      serverId: serverId,
      draft: draft,
      routeIndex: null,
      allowLocal: LocalServer.isSupported && !otherIsLocal,
      tailcatAvailable: tailcatAvailable,
      persistedCredIdsWithPwd: persistedCredIdsWithPwd,
    );
    if (updated != null) onChanged(updated);
  }

  Future<void> _openEditRoute(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    final updated = await showRouteItemEditorSheet(
      context,
      ref: ref,
      serverId: serverId,
      draft: draft,
      routeIndex: index,
      allowLocal: LocalServer.isSupported && !otherIsLocal,
      tailcatAvailable: tailcatAvailable,
      persistedCredIdsWithPwd: persistedCredIdsWithPwd,
    );
    if (updated != null) onChanged(updated);
  }
}

/// Opens a sheet to pick a server's SSH / Monitor destination node as a hop
/// ("Through a server"), returning the chosen `nodeId` or `null`.
Future<String?> pickThroughServerHopSheet(
  BuildContext context,
  WidgetRef ref, {
  required String excludeServerId,
  String? currentViaId,
}) async {
  final servers = ref.read(serversProvider).servers;
  final allNodes = {for (final n in ref.read(routeNodesProvider)) n.id: n};
  final allCreds = {
    for (final c in ref.read(routeCredentialsProvider)) c.id: c,
  };
  final tsAccounts = {
    for (final a in ref.read(tailscaleAccountProvider).accounts) a.id: a,
  };

  final options = <(String nodeId, String title, String subtitle, IconData icon)>[];
  final seenNodeIds = <String>{};
  final sortedServers = servers.values.where((s) => s.id != excludeServerId).toList()
    ..sort((a, b) => a.name.compareTo(b.name));

  bool wouldCycleWithExcludedServer(String startNodeId) {
    final seen = <String>{};
    String? cur = startNodeId;
    while (cur != null && seen.add(cur)) {
      final node = allNodes[cur];
      if (node == null) break;
      if (node.ownerServerId == excludeServerId) return true;
      cur = node.via;
    }
    return false;
  }

  for (final srv in sortedServers) {
    for (final r in srv.routes) {
      if (!r.enabled) continue;
      final n = allNodes[r.nodeId];
      if (n == null || (n is! SshNode && n is! MonitorNode)) continue;
      if (wouldCycleWithExcludedServer(n.id)) continue;
      if (!seenNodeIds.add(n.id)) continue;
      final desc = RouteDraftState.describeNode(
        n,
        allCreds: allCreds,
        tsAccounts: tsAccounts,
        serversById: servers,
      );
      options.add((
        n.id,
        srv.name,
        desc,
        nodeKindIcon(n.kind),
      ));
    }
  }

  if (options.isEmpty) {
    Toast.show(l10n.noJumpServerAvailable);
    return null;
  }

  return showRowsSheet<String>(
    context,
    title: l10n.routePickServerNode,
    rows: (sheetCtx) => [
      for (final opt in options)
        SheetChoiceTile(
          icon: opt.$4,
          title: opt.$2,
          subtitle: opt.$3,
          selected: opt.$1 == currentViaId,
          onTap: () => sheetCtx.popSheet(opt.$1),
        ),
    ],
  );
}

/// Opens a sheet to add ([routeIndex] == null) or edit one route and its hop
/// chain, returning the updated [RouteDraftState] or `null` if cancelled.
Future<RouteDraftState?> showRouteItemEditorSheet(
  BuildContext context, {
  required WidgetRef ref,
  required String serverId,
  required RouteDraftState draft,
  required int? routeIndex,
  String? initialViaNodeId,
  required bool allowLocal,
  required bool tailcatAvailable,
  Set<String> persistedCredIdsWithPwd = const {},
}) {
  return showResizableSheet<RouteDraftState>(
    context,
    restLimit: 0.85,
    builder: (sheetCtx) => _RouteItemEditorBody(
      serverId: serverId,
      initialDraft: draft,
      routeIndex: routeIndex,
      initialViaNodeId: initialViaNodeId,
      allowLocal: allowLocal,
      tailcatAvailable: tailcatAvailable,
      persistedCredIdsWithPwd: persistedCredIdsWithPwd,
    ),
  );
}

class _RouteItemEditorBody extends ConsumerStatefulWidget {
  const _RouteItemEditorBody({
    required this.serverId,
    required this.initialDraft,
    required this.routeIndex,
    this.initialViaNodeId,
    required this.allowLocal,
    required this.tailcatAvailable,
    required this.persistedCredIdsWithPwd,
  });

  final String serverId;
  final RouteDraftState initialDraft;
  final int? routeIndex;
  final String? initialViaNodeId;
  final bool allowLocal;
  final bool tailcatAvailable;
  final Set<String> persistedCredIdsWithPwd;

  @override
  ConsumerState<_RouteItemEditorBody> createState() =>
      _RouteItemEditorBodyState();
}

class _RouteItemEditorBodyState extends ConsumerState<_RouteItemEditorBody> {
  late RouteDraftState _draft;
  late NodeKind _destKind;
  String? _sharedNodeId;
  String? _ownedNodeId;
  String? _ownedSshAlias;

  // SSH destination fields
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '22');
  final _userCtrl = TextEditingController(text: 'root');
  final _pwdCtrl = TextEditingController();
  final _controlPathCtrl = TextEditingController();
  final _agentCtrl = TextEditingController();
  List<String> _keyIds = [];
  List<String> _identityFiles = [];
  bool _forwardAgent = false;
  bool _legacyAlgorithms = false;

  // Monitor destination fields
  final _urlCtrl = TextEditingController();
  final _certCtrl = TextEditingController();
  String? _certPinnedUrl;
  String? _certPinnedHopSnapshot;
  bool _allowInsecure = false;

  // Credential ownership for private destination node
  String? _sharedCredId;
  String? _ownedCredId;
  bool _hasStoredPwd = false;

  // Hop (via) node id (may live in _draft.ownedNodes or store)
  String? _viaNodeId;
  bool _viaEdited = false;

  String? _currentEffectiveVia({Map<String, String> keyRemap = const {}}) {
    if (_viaNodeId != null) return keyRemap[_viaNodeId] ?? _viaNodeId;
    if (!_viaEdited &&
        _ownedNodeId != null &&
        !_draft.clearedPendingViaNodeIds.contains(_ownedNodeId)) {
      return PendingRefs.nodeViaOf(Stores.node.db, _ownedNodeId!);
    }
    return null;
  }

  ({Map<String, Node> nodesById, Map<String, String> keyRemap})
  _liveMergedState() {
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final rekeyed = _draft.rekeyCollidingPendingTailscale(storeNodes);
    final merged = rekeyed.draft.mergedMaps(
      serverId: widget.serverId,
      storeNodes: storeNodes,
      storeCreds: const {},
    );
    return (nodesById: merged.nodesById, keyRemap: rekeyed.keyRemap);
  }

  String _liveHopSnapshot([
    Map<String, Node>? nodesById,
    Map<String, String> keyRemap = const {},
  ]) {
    if (nodesById != null) {
      return RouteDraftState.hopEndpointSnapshot(
        _currentEffectiveVia(keyRemap: keyRemap),
        nodesById,
      );
    }
    final live = _liveMergedState();
    return RouteDraftState.hopEndpointSnapshot(
      _currentEffectiveVia(keyRemap: live.keyRemap),
      live.nodesById,
    );
  }

  @override
  void initState() {
    super.initState();
    final storeNodes = {for (final n in Stores.node.fetch()) n.id: n};
    final storeCreds = {for (final c in Stores.credential.fetch()) c.id: c};
    final rekeyedInit = widget.initialDraft.rekeyCollidingPendingTailscale(
      storeNodes,
    );
    _draft = rekeyedInit.draft;
    final merged = _draft.mergedMaps(
      serverId: widget.serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    if (widget.routeIndex case final idx?) {
      final route = _draft.routes[idx];
      final node = merged.nodesById[route.nodeId];
      if (node != null) {
        _destKind = node.kind;
        if (node.isShared) {
          _sharedNodeId = node.id;
        } else {
          _ownedNodeId = node.id;
          _viaNodeId = node.via;
          switch (node) {
            case SshNode(
              :final host,
              :final port,
              :final credentialId,
              :final legacyAlgorithms,
              :final controlPath,
              :final alias,
            ):
              _hostCtrl.text = host;
              _portCtrl.text = '$port';
              _legacyAlgorithms = legacyAlgorithms;
              _controlPathCtrl.text = controlPath ?? '';
              _ownedSshAlias = alias;
              _hydrateCred(merged.credsById[credentialId]);
            case MonitorNode(
              :final url,
              :final credentialId,
              :final certSha256,
              :final allowInsecure,
            ):
              _urlCtrl.text = url.toString();
              _certCtrl.text = certSha256 ?? '';
              if (certSha256 != null && certSha256.isNotEmpty) {
                _certPinnedUrl = url.toString();
                _certPinnedHopSnapshot = _liveHopSnapshot(merged.nodesById);
              }
              _allowInsecure = allowInsecure;
              _hydrateCred(merged.credsById[credentialId]);
            case LocalNode():
              break;
            default:
              break;
          }
        }
      } else {
        _destKind = NodeKind.ssh;
      }
    } else {
      _destKind = NodeKind.ssh;
      if (widget.initialViaNodeId case final initVia?) {
        final resolvedVia = rekeyedInit.keyRemap[initVia] ?? initVia;
        _viaNodeId = resolvedVia;
        _viaEdited = true;
        if (merged.nodesById[resolvedVia] is TailcatNode) {
          _hostCtrl.text = TailcatNode.displayHost;
        }
      }
    }
  }

  void _hydrateCred(rc.Credential? cred) {
    if (cred == null) return;
    if (cred.isShared) {
      _sharedCredId = cred.id;
      return;
    }
    _ownedCredId = cred.id;
    switch (cred) {
      case rc.SshCredential(
        :final user,
        :final pwd,
        :final keyIds,
        :final identityFiles,
        :final identityAgent,
        :final forwardAgent,
      ):
        _userCtrl.text = user;
        _pwdCtrl.text = pwd ?? '';
        _hasStoredPwd =
            pwd != null &&
            pwd.isNotEmpty &&
            widget.persistedCredIdsWithPwd.contains(cred.id);
        _keyIds = List<String>.from(keyIds);
        _identityFiles = List<String>.from(identityFiles);
        _agentCtrl.text = identityAgent ?? '';
        _forwardAgent = forwardAgent;
      case rc.MonitorCredential(:final pwd):
        _pwdCtrl.text = pwd ?? '';
        _hasStoredPwd =
            pwd != null &&
            pwd.isNotEmpty &&
            widget.persistedCredIdsWithPwd.contains(cred.id);
      case rc.ProxyCredential():
        break;
    }
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _userCtrl.dispose();
    _pwdCtrl.dispose();
    _controlPathCtrl.dispose();
    _agentCtrl.dispose();
    _urlCtrl.dispose();
    _certCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storeNodes = {
      for (final n in ref.watch(routeNodesProvider)) n.id: n,
    };
    final storeCreds = {
      for (final c in ref.watch(routeCredentialsProvider)) c.id: c,
    };
    final tsAccounts = {
      for (final a in ref.watch(tailscaleAccountProvider).accounts) a.id: a,
    };
    final serversById = ref.watch(serversProvider).servers;
    final pkis = ref.watch(privateKeyProvider).keys;
    final rekeyed = _draft.rekeyCollidingPendingTailscale(storeNodes);
    final merged = rekeyed.draft.mergedMaps(
      serverId: widget.serverId,
      storeNodes: storeNodes,
      storeCreds: storeCreds,
    );

    final activeVia = _currentEffectiveVia(keyRemap: rekeyed.keyRemap);
    final sharedDestNodes = [
      for (final n in storeNodes.values)
        if (n.isShared &&
            n.kind == _destKind &&
            (activeVia == null || n.via == activeVia))
          n,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    final neededCredKind = _destKind.credentialKind;
    final sharedCreds = neededCredKind == null
        ? const <rc.Credential>[]
        : ([
            for (final c in storeCreds.values)
              if (c.isShared && c.kind == neededCredKind) c,
          ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? '')));

    return Padding(
      padding: const EdgeInsets.fromLTRB(17, 4, 17, 17),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.routeIndex == null ? l10n.routeAddRoute : libL10n.edit,
                  style: UIs.text18,
                ),
              ),
              Btn.cancel(),
              UIs.width7,
              FilledButton(
                onPressed: () => _onConfirm(storeNodes),
                child: Text(libL10n.ok),
              ),
            ],
          ),
          UIs.height13,
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.routeIndex == null) ...[
                    Builder(
                      builder: (_) {
                        final activeVia = _currentEffectiveVia(
                          keyRemap: rekeyed.keyRemap,
                        );
                        final viaNode = activeVia == null
                            ? null
                            : merged.nodesById[activeVia];
                        final sshOnlyVia =
                            viaNode is TailcatNode ||
                            viaNode is CommandNode ||
                            viaNode is CloudflareNode;
                        final segments = [
                          const SegmentedTab(
                            value: NodeKind.ssh,
                            label: 'SSH',
                          ),
                          if (!sshOnlyVia)
                            SegmentedTab(
                              value: NodeKind.monitor,
                              label: l10n.monitorAgent,
                            ),
                          if (widget.allowLocal && activeVia == null)
                            SegmentedTab(
                              value: NodeKind.local,
                              label: l10n.thisDevice,
                            ),
                        ];
                        if (segments.length <= 1) return UIs.placeholder;
                        return SegmentedTabs<NodeKind>(
                          expand: true,
                          selected: _destKind,
                          onSelected: (v) => setState(() {
                            _destKind = v;
                            _sharedNodeId = null;
                            _sharedCredId = null;
                            if (v == NodeKind.local) _viaNodeId = null;
                          }),
                          segments: segments,
                        );
                      },
                    ),
                    UIs.height13,
                  ],
                  if (_destKind != NodeKind.local &&
                      (sharedDestNodes.isNotEmpty || _sharedNodeId != null)) ...[
                    _buildSharedNodePicker(sharedDestNodes),
                    UIs.height7,
                  ],
                  if (_sharedNodeId == null && _destKind != NodeKind.local) ...[
                    ..._buildPrivateDestFields(
                      sharedCreds,
                      pkis,
                      merged.nodesById,
                      merged.credsById,
                      rekeyed.keyRemap,
                    ),
                    UIs.height7,
                    _buildHopTile(
                      mergedNodes: merged.nodesById,
                      mergedCreds: merged.credsById,
                      tsAccounts: tsAccounts,
                      serversById: serversById,
                      keyRemap: rekeyed.keyRemap,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSharedNodePicker(List<Node> sharedNodes) {
    final current = _sharedNodeId == null
        ? null
        : sharedNodes.firstWhereOrNull((n) => n.id == _sharedNodeId);
    final staleShared = _sharedNodeId != null && current == null;
    final subtitleText = current != null
        ? (current.name ?? current.derivedLabel())
        : staleShared
        ? '?$_sharedNodeId'
        : l10n.routePrivateBadge;
    return ListTile(
      leading: const Icon(Icons.hub_outlined),
      title: Text(l10n.routeUseSharedNode),
      subtitle: Text(
        subtitleText,
        style: staleShared
            ? UIs.text12.copyWith(color: Theme.of(context).colorScheme.error)
            : current == null
            ? UIs.text12Grey
            : null,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (staleShared)
            IconButton(
              tooltip: libL10n.clear,
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => setState(() => _sharedNodeId = null),
            ),
          if (sharedNodes.isNotEmpty) const Icon(Icons.keyboard_arrow_right),
        ],
      ),
      onTap: sharedNodes.isEmpty
          ? (staleShared ? () => setState(() => _sharedNodeId = null) : null)
          : () async {
              final picked = await context.showPickSheet<Node>(
                title: l10n.sharedNodes,
                items: sharedNodes,
                display: (n) => n.name ?? n.derivedLabel(),
                initial: current == null ? const [] : [current],
                multi: false,
                clearable: true,
              );
              if (picked == null || !mounted) return;
              setState(() => _sharedNodeId = picked.firstOrNull?.id);
            },
    ).cardx;
  }

  List<Widget> _buildPrivateDestFields(
    List<rc.Credential> sharedCreds,
    List<PrivateKeyInfo> pkis,
    Map<String, Node> mergedNodes,
    Map<String, rc.Credential> mergedCreds,
    Map<String, String> keyRemap,
  ) {
    final credPicker = ListTile(
      leading: const Icon(Icons.key_outlined),
      title: Text(l10n.routeUseSharedCredential),
      subtitle: Text(
        sharedCreds.firstWhereOrNull((c) => c.id == _sharedCredId)?.name ??
            l10n.routePrivateBadge,
        style: _sharedCredId == null ? UIs.text12Grey : null,
      ),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () async {
        final expectedKind = _destKind.credentialKind!;
        if (sharedCreds.isEmpty) {
          final created = await SharedCredentialEditPage.route.go(
            context,
            args: SharedCredentialEditArgs(
              initialKind: expectedKind,
              lockKind: true,
            ),
          );
          if (created != null && created.kind == expectedKind && mounted) {
            setState(() => _sharedCredId = created.id);
          }
          return;
        }
        final currentCred = sharedCreds.firstWhereOrNull(
          (c) => c.id == _sharedCredId,
        );
        final picked = await context.showPickSheet<rc.Credential>(
          title: l10n.sharedCredentials,
          items: sharedCreds,
          display: (c) => c.name ?? c.derivedLabel,
          initial: currentCred == null ? const [] : [currentCred],
          multi: false,
          clearable: true,
        );
        if (picked == null || !mounted) return;
        setState(() => _sharedCredId = picked.firstOrNull?.id);
      },
    ).cardx;

    if (_destKind == NodeKind.ssh) {
      final effectiveVia = _currentEffectiveVia(keyRemap: keyRemap);
      final isTailcatVia =
          effectiveVia != null && mergedNodes[effectiveVia] is TailcatNode;
      return [
        if (!isTailcatVia)
          Input(
            controller: _hostCtrl,
            label: libL10n.host,
            icon: Icons.dns_outlined,
          ),
        Input(
          controller: _portCtrl,
          label: libL10n.port,
          icon: Icons.numbers,
          type: TextInputType.number,
        ),
        credPicker,
        if (_sharedCredId == null) ...[
          Input(
            controller: _userCtrl,
            label: libL10n.user,
            icon: Icons.person_outline,
            hint: 'root',
          ),
          Input(
            controller: _pwdCtrl,
            label: libL10n.pwd,
            icon: Icons.lock_outline,
            obscureText: true,
            onReveal: _hasStoredPwd ? AppAuth.confirm : null,
          ),
          ListTile(
            leading: const Icon(Icons.vpn_key_outlined),
            title: Text(l10n.privateKey),
            subtitle: _keyIds.isEmpty
                ? null
                : Text(
                    [
                      for (final id in _keyIds)
                        pkis.firstWhereOrNull((k) => k.id == id)?.name ?? id,
                    ].join(', '),
                  ),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () async {
              if (pkis.isEmpty) {
                Toast.show(l10n.noPrivateKeyTip);
                return;
              }
              final picked = await context.showPickSheet<PrivateKeyInfo>(
                title: l10n.privateKey,
                items: pkis,
                display: (k) => k.name,
                initial: [
                  for (final id in _keyIds)
                    ?pkis.firstWhereOrNull((k) => k.id == id),
                ],
                multi: true,
                clearable: true,
              );
              if (picked != null && mounted) {
                setState(() => _keyIds = [for (final k in picked) k.id]);
              }
            },
          ).cardx,
          if (sshAgentSupported) ...[
            Input(
              controller: _agentCtrl,
              label: 'IdentityAgent',
              icon: Icons.badge_outlined,
              hint: 'SSH_AUTH_SOCK',
            ),
            ListTile(
              leading: const Icon(Icons.forward_outlined),
              title: const Text('ForwardAgent'),
              trailing: SwitchX(
                value: _forwardAgent,
                onChanged: (v) => setState(() => _forwardAgent = v),
              ),
              onTap: () => setState(() => _forwardAgent = !_forwardAgent),
            ).cardx,
          ],
        ],
        ListTile(
          leading: const Icon(Icons.history),
          title: Text(l10n.sshLegacyAlgorithms),
          trailing: SwitchX(
            value: _legacyAlgorithms,
            onChanged: (v) => setState(() => _legacyAlgorithms = v),
          ),
          onTap: () => setState(() => _legacyAlgorithms = !_legacyAlgorithms),
        ).cardx,
        if (controlMasterSupported && _viaNodeId == null)
          Input(
            controller: _controlPathCtrl,
            label: 'ControlPath',
            icon: Icons.cable_outlined,
            hint: '~/.ssh/cm-%r@%h:%p',
          ),
      ];
    }

    // Monitor destination
    final isHttp = _urlCtrl.text.trim().toLowerCase().startsWith('http://');
    return [
      Input(
        controller: _urlCtrl,
        label: 'URL',
        icon: Icons.link,
        hint: 'https://host:3770',
        onChanged: (v) => setState(() {
          if (_certPinnedUrl != null && v.trim() != _certPinnedUrl) {
            _certCtrl.clear();
            _certPinnedUrl = null;
            _certPinnedHopSnapshot = null;
          }
        }),
      ),
      credPicker,
      if (_sharedCredId == null)
        Input(
          controller: _pwdCtrl,
          label: libL10n.pwd,
          icon: Icons.lock_outline,
          obscureText: true,
          onReveal: _hasStoredPwd ? AppAuth.confirm : null,
        ),
      Input(
        controller: _certCtrl,
        label: 'TLS SHA-256',
        icon: Icons.verified_user_outlined,
        onChanged: (v) {
          final url = _urlCtrl.text.trim();
          if (v.trim().isEmpty || url.isEmpty) {
            _certPinnedUrl = null;
            _certPinnedHopSnapshot = null;
          } else {
            _certPinnedUrl = url;
            _certPinnedHopSnapshot = _liveHopSnapshot(mergedNodes, keyRemap);
          }
        },
      ),
      if (!isHttp)
        ListTile(
          leading: const Icon(Icons.security_outlined),
          title: Text(l10n.bmcCert),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: () => _reviewMonitorCert(mergedNodes, mergedCreds, keyRemap),
        ).cardx,
      if (isHttp || _allowInsecure)
        ListTile(
          leading: const Icon(Icons.warning_amber_rounded),
          title: Text(l10n.monitorAllowInsecureHttp),
          trailing: SwitchX(
            value: _allowInsecure,
            onChanged: (v) => setState(() => _allowInsecure = v),
          ),
          onTap: () => setState(() => _allowInsecure = !_allowInsecure),
        ).cardx,
    ];
  }

  Future<void> _reviewMonitorCert(
    Map<String, Node> mergedNodes,
    Map<String, rc.Credential> mergedCreds,
    Map<String, String> keyRemap,
  ) async {
    final raw = _urlCtrl.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty || !uri.isScheme('https')) {
      Toast.error(libL10n.fail, body: l10n.monitorHttpsRequired);
      return;
    }
    final pendingViaId =
        (!_viaEdited &&
            _ownedNodeId != null &&
            _viaNodeId == null &&
            !_draft.clearedPendingViaNodeIds.contains(_ownedNodeId))
        ? PendingRefs.nodeViaOf(Stores.node.db, _ownedNodeId!)
        : null;
    if (pendingViaId != null) {
      Toast.error(l10n.routeErrPendingRef);
      return;
    }
    final capturedViaId = _viaNodeId == null
        ? null
        : (keyRemap[_viaNodeId] ?? _viaNodeId);
    final viaNode = capturedViaId == null ? null : mergedNodes[capturedViaId];
    if (capturedViaId != null && viaNode == null) {
      Toast.error(l10n.routeErrMissingNode);
      return;
    }
    final capturedHopSnapshot = RouteDraftState.hopEndpointSnapshot(
      capturedViaId,
      mergedNodes,
    );
    final tsId = viaNode is TailscaleNode ? viaNode.accountId : null;
    final useViaHop = capturedViaId != null && viaNode is! TailscaleNode;
    bool stale() {
      if (!mounted || _urlCtrl.text.trim() != raw) return true;
      final live = _liveMergedState();
      return _currentEffectiveVia(keyRemap: live.keyRemap) != capturedViaId ||
          _liveHopSnapshot(live.nodesById, live.keyRemap) !=
              capturedHopSnapshot;
    }
    final pinMatchesScope =
        _certPinnedUrl == null ||
        (_certPinnedUrl == raw &&
            _certPinnedHopSnapshot == capturedHopSnapshot);
    final pin = await reviewServerTlsCert(
      context,
      host: uri.host,
      port: uri.port,
      pinned: pinMatchesScope
          ? _certCtrl.text.trim().selfNotEmptyOrNull
          : null,
      tailscaleAccountId: tsId,
      connectSocket: useViaHop
          ? () => RouteDialService.openTcpViaHop(
                host: uri.host,
                port: uri.port,
                viaNodeId: capturedViaId,
                nodesById: mergedNodes,
                credentialsById: mergedCreds,
              )
          : null,
      isStale: stale,
    );
    if (pin == null || stale()) return;
    setState(() {
      _certCtrl.text = pin;
      _certPinnedUrl = raw;
      _certPinnedHopSnapshot = capturedHopSnapshot;
    });
  }

  Widget _buildHopTile({
    required Map<String, Node> mergedNodes,
    required Map<String, rc.Credential> mergedCreds,
    required Map<String, TailscaleAccount> tsAccounts,
    required Map<String, Spi> serversById,
    required Map<String, String> keyRemap,
  }) {
    final effectiveViaId = _currentEffectiveVia(keyRemap: keyRemap);
    final hopNode = effectiveViaId == null ? null : mergedNodes[effectiveViaId];
    final summary = effectiveViaId == null
        ? l10n.sshRouteDirect
        : hopNode == null
        ? '?$effectiveViaId'
        : [
            RouteDraftState.describeNode(
              hopNode,
              allCreds: mergedCreds,
              tsAccounts: tsAccounts,
              serversById: serversById,
            ),
            ?RouteDraftState.hopChainSummary(
              hopNode,
              allNodes: mergedNodes,
              allCreds: mergedCreds,
              tsAccounts: tsAccounts,
              serversById: serversById,
            ),
          ].join(' → ');

    return ListTile(
      leading: const Icon(Icons.alt_route),
      title: Text(l10n.routeHop),
      subtitle: Text(summary),
      trailing: const Icon(Icons.keyboard_arrow_right),
      onTap: () => _chooseHop(mergedNodes, tsAccounts),
    ).cardx;
  }

  Future<void> _chooseHop(
    Map<String, Node> mergedNodes,
    Map<String, TailscaleAccount> tsAccounts,
  ) async {
    final isSsh = _destKind == NodeKind.ssh;
    final category = await showRowsSheet<_HopCategory>(
      context,
      title: l10n.routeHop,
      rows: (sheetCtx) => [
        SheetChoiceTile(
          icon: Icons.near_me_outlined,
          title: l10n.sshRouteDirect,
          selected: _currentEffectiveVia() == null,
          onTap: () => sheetCtx.popSheet(_HopCategory.direct),
        ),
        SheetChoiceTile(
          icon: Icons.dns_outlined,
          title: l10n.routeHopThroughServer,
          selected: false,
          onTap: () => sheetCtx.popSheet(_HopCategory.throughServer),
        ),
        SheetChoiceTile(
          icon: Icons.hub_outlined,
          title: l10n.routeHopThisDeviceTailscale,
          selected: false,
          onTap: () => sheetCtx.popSheet(_HopCategory.tailscale),
        ),
        if (isSsh && widget.tailcatAvailable)
          SheetChoiceTile(
            icon: Icons.qr_code_2,
            title: l10n.sshRouteTailcat,
            selected: false,
            onTap: () => sheetCtx.popSheet(_HopCategory.tailcat),
          ),
        if (isSsh)
          SheetChoiceTile(
            icon: Icons.cloud_outlined,
            title: l10n.sshRouteCloudflare,
            selected: false,
            onTap: () => sheetCtx.popSheet(_HopCategory.cloudflare),
          ),
        SheetChoiceTile(
          icon: Icons.alt_route,
          title: l10n.sshProxy,
          selected: false,
          onTap: () => sheetCtx.popSheet(_HopCategory.proxy),
        ),
        if (isSsh)
          SheetChoiceTile(
            icon: Icons.code,
            title: l10n.sshRouteCommand,
            selected: false,
            onTap: () => sheetCtx.popSheet(_HopCategory.command),
          ),
        SheetChoiceTile(
          icon: Icons.share_outlined,
          title: l10n.sharedNodes,
          selected: false,
          onTap: () => sheetCtx.popSheet(_HopCategory.sharedNode),
        ),
      ],
    );
    if (category == null || !mounted) return;

    switch (category) {
      case _HopCategory.direct:
        setState(() {
          _viaNodeId = null;
          _viaEdited = true;
        });
      case _HopCategory.throughServer:
        final picked = await pickThroughServerHopSheet(
          context,
          ref,
          excludeServerId: widget.serverId,
          currentViaId: _viaNodeId,
        );
        if (picked != null && mounted) {
          setState(() {
            _viaNodeId = picked;
            _viaEdited = true;
          });
        }
      case _HopCategory.tailscale:
        await _pickTailscaleHop(tsAccounts.values.toList(), mergedNodes);
      case _HopCategory.tailcat:
        await _pickTailcatHop(mergedNodes);
      case _HopCategory.cloudflare:
        await _pickCloudflareHop(mergedNodes);
      case _HopCategory.proxy:
        await _pickProxyHop(mergedNodes);
      case _HopCategory.command:
        await _pickCommandHop(mergedNodes);
      case _HopCategory.sharedNode:
        await _pickSharedNodeHop(mergedNodes);
    }
  }

  void _selectTailscaleAccount(
    TailscaleAccount acc,
    Map<String, Node> mergedNodes,
  ) {
    final derivedId = RouteIds.tailscaleNode(acc.id);
    final existingById = Stores.node.fetchOneRaw(derivedId);
    if (existingById is TailscaleNode &&
        existingById.isShared &&
        existingById.accountId == acc.id) {
      setState(() => _viaNodeId = existingById.id);
      return;
    }
    final existingByAccount = Stores.node
        .fetchShared(kind: NodeKind.tailscale)
        .firstWhereOrNull(
          (n) => n is TailscaleNode && n.accountId == acc.id,
        );
    if (existingByAccount != null) {
      setState(() => _viaNodeId = existingByAccount.id);
      return;
    }
    final existingPending = _draft.pendingTailscaleNodes.values
        .firstWhereOrNull((n) => n.accountId == acc.id);
    if (existingPending != null &&
        !mergedNodes.containsKey(existingPending.id) ||
        (existingPending != null &&
            mergedNodes[existingPending.id] == existingPending)) {
      setState(() => _viaNodeId = existingPending.id);
      return;
    }
    final stagedId = RouteDraftState.uniquePendingTailscaleAlias(
      acc.id,
      {...mergedNodes, ..._draft.pendingTailscaleNodes},
    );
    final pending = TailscaleNode(
      id: stagedId,
      name: acc.name,
      accountId: acc.id,
    );
    setState(() {
      _draft = _draft.copyWith(
        pendingTailscaleNodes: {
          ..._draft.pendingTailscaleNodes,
          stagedId: pending,
        },
      );
      _viaNodeId = stagedId;
    });
  }

  Future<void> _pickTailscaleHop(
    List<TailscaleAccount> accounts,
    Map<String, Node> mergedNodes,
  ) async {
    TailscaleAccount? chosen;
    if (accounts.isEmpty) {
      chosen = await TailscaleAccountEditPage.route.go(context);
    } else {
      chosen = await showRowsSheet<TailscaleAccount>(
        context,
        title: l10n.routeHopThisDeviceTailscale,
        rows: (sheetCtx) => [
          for (final acc in accounts)
            SheetChoiceTile(
              icon: Icons.hub_outlined,
              title: acc.name,
              selected: false,
              onTap: () => sheetCtx.popSheet(acc),
            ),
        ],
        actions: (sheetCtx) => [
          Btn.text(
            text: libL10n.add,
            onTap: () async {
              sheetCtx.popSheet();
              final created = await TailscaleAccountEditPage.route.go(context);
              if (created != null && mounted) {
                _selectTailscaleAccount(created, mergedNodes);
              }
            },
          ),
        ],
      );
    }
    if (chosen == null || !mounted) return;
    _selectTailscaleAccount(chosen, mergedNodes);
  }

  Future<void> _pickTailcatHop(Map<String, Node> mergedNodes) async {
    final existing = _viaNodeId == null ? null : mergedNodes[_viaNodeId];
    final addrCtrl = TextEditingController(
      text: existing is TailcatNode ? existing.address : '',
    );
    final derpCtrl = TextEditingController(
      text: existing is TailcatNode ? (existing.derpMapUrl ?? '') : '',
    );
    final canScan = ServerEditPage.canScanTailcatQr;
    final addrInput = Input(
      controller: addrCtrl,
      label: l10n.tailcatAddress,
      icon: Icons.qr_code_2,
      hint: 'tc...',
      noWrap: canScan,
    );
    final result = await context.showSheet<({String address, String? derpMapUrl})>(
      title: l10n.sshRouteTailcat,
      child: DisposeWith(
        notifiers: [addrCtrl, derpCtrl],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (canScan)
              CardX(
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 3,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: addrInput),
                      Builder(
                        builder: (sheetCtx) => Btn.icon(
                          key: const ValueKey('tailcat_scan_qr'),
                          text: l10n.tailcatScanQr,
                          icon: const Icon(Icons.qr_code_scanner),
                          onTap: () async {
                            final parsed = await ServerEditPage.scanTailcatQr(
                              sheetCtx,
                            );
                            if (!sheetCtx.mounted || parsed == null) return;
                            addrCtrl.text = parsed;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              addrInput,
            Input(
              controller: derpCtrl,
              label: l10n.tailcatDerpMapUrl,
              icon: Icons.map_outlined,
              hint: 'https://...',
            ),
          ],
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.ok(
          onTap: () {
            final addr = addrCtrl.text.trim();
            if (!TailscaleManager.shared.verifyTailcatAddressIfAvailable(addr)) {
              Toast.show(l10n.tailcatAddressInvalid);
              return;
            }
            final derp = derpCtrl.text.trim();
            if (derp.isNotEmpty && !TailcatAddress.isValidDerpMapUrl(derp)) {
              Toast.show(l10n.tailcatDerpMapUrlInvalid);
              return;
            }
            context.popSheet((
              address: addr,
              derpMapUrl: derp.isEmpty ? null : derp,
            ));
          },
        ),
      ],
    );
    if (result == null || !mounted) return;
    final nodeId =
        existing is TailcatNode &&
            existing.isOwned &&
            existing.ownerServerId == widget.serverId &&
            !_isHopUsedByOtherRoute(existing.id, mergedNodes)
        ? existing.id
        : RouteDraftState.newId();
    final tcNode = TailcatNode(
      id: nodeId,
      ownerServerId: widget.serverId,
      address: result.address,
      derpMapUrl: result.derpMapUrl,
    );
    setState(() {
      _draft = _draft.copyWith(
        ownedNodes: {..._draft.ownedNodes, nodeId: tcNode},
      );
      _viaNodeId = nodeId;
      if (_hostCtrl.text.trim().isEmpty) {
        _hostCtrl.text = TailcatNode.displayHost;
      }
    });
  }

  Future<void> _pickProxyHop(Map<String, Node> mergedNodes) async {
    final sharedProxies = [
      for (final n in mergedNodes.values)
        if (n.isShared && n is ProxyNode) n,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    if (sharedProxies.isEmpty) {
      final created = await SharedNodeEditPage.route.go(
        context,
        args: const SharedNodeEditArgs(
          initialKind: NodeKind.proxy,
          lockKind: true,
        ),
      );
      if (created is ProxyNode && mounted) {
        setState(() => _viaNodeId = created.id);
      }
      return;
    }
    final picked = await showRowsSheet<Node>(
      context,
      title: l10n.sshProxy,
      rows: (sheetCtx) => [
        for (final p in sharedProxies)
          SheetChoiceTile(
            icon: Icons.alt_route,
            title: p.name ?? p.derivedLabel(),
            subtitle: p.derivedLabel(),
            selected: p.id == _viaNodeId,
            onTap: () => sheetCtx.popSheet(p),
          ),
      ],
      actions: (sheetCtx) => [
        Btn.text(
          text: libL10n.add,
          onTap: () async {
            sheetCtx.popSheet();
            final created = await SharedNodeEditPage.route.go(
              context,
              args: const SharedNodeEditArgs(
                initialKind: NodeKind.proxy,
                lockKind: true,
              ),
            );
            if (created is ProxyNode && mounted) {
              setState(() => _viaNodeId = created.id);
            }
          },
        ),
      ],
    );
    if (picked != null && mounted) {
      setState(() => _viaNodeId = picked.id);
    }
  }

  Future<void> _pickCommandHop(Map<String, Node> mergedNodes) async {
    final existing = _viaNodeId == null ? null : mergedNodes[_viaNodeId];
    final cmdCtrl = TextEditingController(
      text: existing is CommandNode ? existing.command : '',
    );
    final command = await context.showSheet<String>(
      title: l10n.sshRouteCommand,
      child: DisposeWith(
        notifiers: [cmdCtrl],
        child: Input(
          controller: cmdCtrl,
          label: 'ProxyCommand',
          icon: Icons.code,
          hint: 'nc -X connect -x proxy:8080 %h %p',
          maxLines: 3,
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.ok(
          onTap: () {
            final cmd = cmdCtrl.text.trim();
            if (cmd.isEmpty) {
              Toast.show('${libL10n.empty}: ProxyCommand');
              return;
            }
            context.popSheet(cmd);
          },
        ),
      ],
    );
    if (command == null || !mounted) return;
    final nodeId =
        existing is CommandNode &&
            existing.isOwned &&
            existing.ownerServerId == widget.serverId &&
            !_isHopUsedByOtherRoute(existing.id, mergedNodes)
        ? existing.id
        : RouteDraftState.newId();
    final cmdNode = CommandNode(
      id: nodeId,
      ownerServerId: widget.serverId,
      command: command,
    );
    setState(() {
      _draft = _draft.copyWith(
        ownedNodes: {..._draft.ownedNodes, nodeId: cmdNode},
      );
      _viaNodeId = nodeId;
    });
  }

  Future<void> _pickCloudflareHop(Map<String, Node> mergedNodes) async {
    final existing = _viaNodeId == null ? null : mergedNodes[_viaNodeId];
    final hostCtrl = TextEditingController(
      text: existing is CloudflareNode ? (existing.hostname ?? '') : '',
    );
    final tokenIdCtrl = TextEditingController(
      text: existing is CloudflareNode ? (existing.serviceTokenId ?? '') : '',
    );
    final tokenSecretCtrl = TextEditingController(
      text:
          existing is CloudflareNode ? (existing.serviceTokenSecret ?? '') : '',
    );
    var useServiceToken =
        existing is CloudflareNode && existing.hasServiceToken;
    var signingIn = false;
    final signInCancel = DialCancel();

    final ({String? hostname, String? serviceTokenId, String? serviceTokenSecret})?
        result;
    try {
      result =
          await context.showSheet<
            ({String? hostname, String? serviceTokenId, String? serviceTokenSecret})
          >(
            title: l10n.cloudflareSignInTitle,
            childBuilder: (sheetCtx) => DisposeWith(
              notifiers: [hostCtrl, tokenIdCtrl, tokenSecretCtrl],
              child: StatefulBuilder(
                builder: (ctx, setSheetState) {
                  final sessionHost = hostCtrl.text.trim().isNotEmpty
                      ? hostCtrl.text.trim()
                      : _hostCtrl.text.trim();
                  final cached = !useServiceToken && sessionHost.isNotEmpty
                      ? CloudflareAccessManager.shared.tokenForHost(sessionHost)
                      : null;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedTabs<bool>(
                        expand: true,
                        selected: useServiceToken,
                        onSelected: (v) =>
                            setSheetState(() => useServiceToken = v),
                        segments: [
                          SegmentedTab(
                            value: false,
                            label: l10n.cloudflareAuthBrowser,
                          ),
                          SegmentedTab(
                            value: true,
                            label: l10n.cloudflareAuthServiceToken,
                          ),
                        ],
                      ),
                      UIs.height7,
                      Input(
                        controller: hostCtrl,
                        label: l10n.cloudflareHostname,
                        icon: Icons.cloud_outlined,
                        hint: l10n.cloudflareHostnameHint,
                        onChanged: (_) => setSheetState(() {}),
                      ),
                      if (useServiceToken) ...[
                        Input(
                          controller: tokenIdCtrl,
                          label: l10n.cloudflareServiceTokenId,
                          icon: Icons.badge_outlined,
                          hint: 'xxxxxxxx.access',
                        ),
                        Input(
                          controller: tokenSecretCtrl,
                          label: l10n.cloudflareServiceTokenSecret,
                          icon: Icons.password,
                          obscureText: true,
                        ),
                      ] else if (sessionHost.isNotEmpty)
                        ListTile(
                          leading: Icon(
                            cached != null
                                ? Icons.verified_user_outlined
                                : Icons.login,
                          ),
                          title: Text(
                            cached != null
                                ? l10n.cloudflareSignedIn
                                : l10n.cloudflareNotSignedIn,
                          ),
                          subtitle: cached != null
                              ? Text(cached.authDomain, style: UIs.text12Grey)
                              : null,
                          trailing: cached != null
                              ? Btn.text(
                                  text: l10n.cloudflareSignOut,
                                  onTap: () {
                                    CloudflareAccessManager.shared.signOut(
                                      sessionHost,
                                    );
                                    Toast.show(l10n.cloudflareSessionCleared);
                                    setSheetState(() {});
                                  },
                                )
                              : signingIn
                              ? const SizedLoading(
                                  18,
                                  builder: SizedLoading.circularBuilder,
                                )
                              : Btn.text(
                                  text: l10n.tailscaleSignIn,
                                  onTap: () async {
                                    if (signingIn) return;
                                    setSheetState(() => signingIn = true);
                                    try {
                                      await CloudflareAccessManager.shared
                                          .signIn(
                                            host: sessionHost,
                                            cancel: signInCancel,
                                          );
                                      if (ctx.mounted) setSheetState(() {});
                                    } on DialCancelledException {
                                      return;
                                    } on CloudflareAccessErr catch (e) {
                                      if (e.type !=
                                          CloudflareAccessErrType
                                              .loginCancelled) {
                                        Toast.error(e.message);
                                      }
                                    } finally {
                                      if (ctx.mounted) {
                                        setSheetState(() => signingIn = false);
                                      }
                                    }
                                  },
                                ),
                        ).cardx,
                    ],
                  );
                },
              ),
            ),
            actions: [
              Btn.cancel(),
              Btn.ok(
                onTap: () {
                  final cfHost = hostCtrl.text.trim();
                  final id = useServiceToken ? tokenIdCtrl.text.trim() : '';
                  final secret = useServiceToken
                      ? tokenSecretCtrl.text.trim()
                      : '';
                  if (useServiceToken && (id.isEmpty || secret.isEmpty)) {
                    Toast.show(l10n.cloudflareServiceTokenIncomplete);
                    return;
                  }
                  context.popSheet((
                    hostname: cfHost.isEmpty ? null : cfHost,
                    serviceTokenId: id.isEmpty ? null : id,
                    serviceTokenSecret: secret.isEmpty ? null : secret,
                  ));
                },
              ),
            ],
          );
    } finally {
      signInCancel.cancel();
    }
    if (result == null || !mounted) return;
    final nodeId =
        existing is CloudflareNode &&
            existing.isOwned &&
            existing.ownerServerId == widget.serverId &&
            !_isHopUsedByOtherRoute(existing.id, mergedNodes)
        ? existing.id
        : RouteDraftState.newId();
    final cfNode = CloudflareNode(
      id: nodeId,
      ownerServerId: widget.serverId,
      hostname: result.hostname,
      serviceTokenId: result.serviceTokenId,
      serviceTokenSecret: result.serviceTokenSecret,
    );
    setState(() {
      _draft = _draft.copyWith(
        ownedNodes: {..._draft.ownedNodes, nodeId: cfNode},
      );
      _viaNodeId = nodeId;
      _viaEdited = true;
    });
  }

  bool _isHopUsedByOtherRoute(String hopId, Map<String, Node> mergedNodes) {
    for (var i = 0; i < _draft.routes.length; i++) {
      if (i == widget.routeIndex) continue;
      final seen = <String>{};
      String? cur = _draft.routes[i].nodeId;
      while (cur != null && seen.add(cur)) {
        if (cur == hopId) return true;
        cur =
            mergedNodes[cur]?.via ??
            (_draft.clearedPendingViaNodeIds.contains(cur)
                ? null
                : PendingRefs.nodeViaOf(Stores.node.db, cur));
      }
    }
    return false;
  }

  Future<void> _pickSharedNodeHop(Map<String, Node> mergedNodes) async {
    final candidates = [
      for (final n in mergedNodes.values)
        if (n.isShared &&
            n is! LocalNode &&
            n is! TailscaleNode &&
            (_destKind == NodeKind.ssh ||
                (n is! TailcatNode &&
                    n is! CommandNode &&
                    n is! CloudflareNode)))
          n,
    ]..sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    if (candidates.isEmpty) {
      final created = await SharedNodeEditPage.route.go(context);
      final validHop =
          created != null &&
          created.isShared &&
          created is! LocalNode &&
          created is! TailscaleNode &&
          (_destKind == NodeKind.ssh ||
              (created is! TailcatNode &&
                  created is! CommandNode &&
                  created is! CloudflareNode));
      if (validHop && mounted) {
        setState(() => _viaNodeId = created.id);
      }
      return;
    }
    final picked = await context.showPickSingleSheet<Node>(
      title: l10n.sharedNodes,
      items: candidates,
      display: (n) => '${n.name ?? n.derivedLabel()} (${nodeKindLabel(n.kind)})',
      initial: candidates.firstWhereOrNull((n) => n.id == _viaNodeId),
    );
    if (picked != null && mounted) {
      setState(() => _viaNodeId = picked.id);
    }
  }

  void _onConfirm(Map<String, Node> storeNodes) {
    final rekeyed = _draft.rekeyCollidingPendingTailscale(storeNodes);
    final workingDraft = rekeyed.draft;
    final effectiveVia = _viaNodeId == null
        ? null
        : (rekeyed.keyRemap[_viaNodeId] ?? _viaNodeId);
    final ownedNodes = Map<String, Node>.from(workingDraft.ownedNodes);
    final ownedCreds = Map<String, rc.Credential>.from(
      workingDraft.ownedCredentials,
    );

    final activeVia = _currentEffectiveVia(keyRemap: rekeyed.keyRemap);
    final String nodeId;
    if (_sharedNodeId != null) {
      final existingShared = storeNodes[_sharedNodeId];
      if (existingShared == null ||
          !existingShared.isShared ||
          existingShared.kind != _destKind ||
          (activeVia != null && existingShared.via != activeVia)) {
        Toast.error(l10n.routeErrMissingNode);
        return;
      }
      nodeId = _sharedNodeId!;
    } else {
      nodeId = _ownedNodeId ?? RouteDraftState.newId();
      switch (_destKind) {
        case NodeKind.local:
          ownedNodes[nodeId] = LocalNode(
            id: nodeId,
            ownerServerId: widget.serverId,
          );
        case NodeKind.ssh:
          final viaNode = effectiveVia == null
              ? null
              : (ownedNodes[effectiveVia] ??
                    workingDraft.pendingTailscaleNodes[effectiveVia] ??
                    storeNodes[effectiveVia]);
          final isTailcatVia = viaNode is TailcatNode;
          final host = isTailcatVia
              ? TailcatNode.displayHost
              : _hostCtrl.text.trim();
          final port = int.tryParse(_portCtrl.text.trim());
          if (!isTailcatVia &&
              (host.isEmpty || !SshProxy.isValidHost(SshProxy.stripBrackets(host)))) {
            Toast.show(l10n.invalidHostFormat);
            return;
          }
          if (port == null || port < 1 || port > 65535) {
            Toast.show('${libL10n.invalid}: ${libL10n.port}');
            return;
          }
          final String credId;
          if (_sharedCredId != null) {
            credId = _sharedCredId!;
          } else {
            final user = _userCtrl.text.trim();
            if (user.isEmpty) {
              Toast.show('${libL10n.empty}: ${libL10n.user}');
              return;
            }
            credId = _ownedCredId ?? RouteDraftState.newId();
            final agent = _agentCtrl.text.trim();
            ownedCreds[credId] = rc.SshCredential(
              id: credId,
              ownerServerId: widget.serverId,
              user: user,
              pwd: _pwdCtrl.text.isEmpty ? null : _pwdCtrl.text,
              keyIds: _keyIds,
              identityFiles: _identityFiles,
              identityAgent: agent.isEmpty ? null : agent,
              forwardAgent: _forwardAgent,
            );
          }
          final cp = _controlPathCtrl.text.trim();
          ownedNodes[nodeId] = SshNode(
            id: nodeId,
            ownerServerId: widget.serverId,
            host: host,
            port: port,
            credentialId: credId,
            via: effectiveVia,
            legacyAlgorithms: _legacyAlgorithms,
            controlPath: effectiveVia == null && cp.isNotEmpty ? cp : null,
            alias: _ownedSshAlias,
          );
        case NodeKind.monitor:
          final rawUrl = _urlCtrl.text.trim();
          final uri = Uri.tryParse(rawUrl);
          if (uri == null ||
              (uri.scheme != 'http' && uri.scheme != 'https') ||
              uri.host.isEmpty) {
            Toast.show(libL10n.invalidUrl);
            return;
          }
          final String credId;
          if (_sharedCredId != null) {
            credId = _sharedCredId!;
          } else {
            credId = _ownedCredId ?? RouteDraftState.newId();
            ownedCreds[credId] = rc.MonitorCredential(
              id: credId,
              ownerServerId: widget.serverId,
              pwd: _pwdCtrl.text.isEmpty ? null : _pwdCtrl.text,
            );
          }
          final rawCert = _certCtrl.text.trim();
          final currentHopSnapshot = RouteDraftState.hopEndpointSnapshot(
            effectiveVia ?? _currentEffectiveVia(),
            workingDraft
                .mergedMaps(
                  serverId: widget.serverId,
                  storeNodes: storeNodes,
                  storeCreds: const {},
                )
                .nodesById,
          );
          final stalePin =
              _certPinnedUrl != null &&
              (_certPinnedUrl != rawUrl ||
                  _certPinnedHopSnapshot != currentHopSnapshot);
          final cert = (!stalePin && rawCert.isNotEmpty) ? rawCert : null;
          ownedNodes[nodeId] = MonitorNode(
            id: nodeId,
            ownerServerId: widget.serverId,
            url: uri,
            credentialId: credId,
            certSha256: cert,
            allowInsecure: _allowInsecure,
            via: effectiveVia,
          );
        default:
          return;
      }
    }

    final nextRoutes = List<ServerRoute>.from(workingDraft.routes);
    if (widget.routeIndex case final idx?) {
      nextRoutes[idx] = ServerRoute(
        nodeId: nodeId,
        enabled: nextRoutes[idx].enabled,
      );
    } else {
      nextRoutes.add(ServerRoute(nodeId: nodeId, enabled: true));
    }

    final nextClearedPending = Set<String>.from(
      workingDraft.clearedPendingViaNodeIds,
    );
    if (_sharedNodeId == null && (_viaEdited || effectiveVia != null)) {
      nextClearedPending.add(nodeId);
    }

    final result = workingDraft
        .copyWith(
          routes: nextRoutes,
          ownedNodes: ownedNodes,
          ownedCredentials: ownedCreds,
          clearedPendingViaNodeIds: nextClearedPending,
        )
        .pruned(storeNodes);
    context.popSheet(result);
  }
}

enum _HopCategory {
  direct,
  throughServer,
  tailscale,
  tailcat,
  cloudflare,
  proxy,
  command,
  sharedNode,
}
