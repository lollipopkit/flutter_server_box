import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/app/bak/backup_reader.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/store/entity_store.dart'
    show runStoreTransaction;
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/store_reload.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/backup/service.dart';

abstract final class BackupImportActions {
  static Future<void> importSnippet(BuildContext context, WidgetRef ref) async {
    final data = await context.showImportSheet(
      title: libL10n.snippet,
      modelDef: Snippet.example.toJson(),
    );
    if (data == null || !context.mounted) return;
    String str;
    try {
      str = utf8.decode(data);
    } on FormatException catch (e, s) {
      context.showErrSheet(e, s, libL10n.error);
      return;
    }
    final text = str.trim();
    if (!await _routeImport(context, text)) return;
    final (list, _) = await context.showLoadingSheet(
      fn: () => compute((s) => json.decode(s) as List, text),
    );
    if (list == null || list.isEmpty || !context.mounted) return;
    final snippets = <Snippet>[];
    final errs = <String>[];
    for (final item in list) {
      try {
        final snippet = Snippet.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
        snippets.add(snippet);
      } catch (e) {
        errs.add(e.toString());
      }
    }
    if (errs.isNotEmpty) {
      await context.showSheet(
        title: libL10n.error,
        child: SingleChildScrollView(child: Text(errs.join('\n'))),
      );
      return;
    }
    if (snippets.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }
    final snippetNames = snippets.map((e) => e.name).join(', ');
    // The dialog answers; the page acts on the answer, and closes
    // itself. Doing both from the button meant two pops in a row from a
    // callback that can see two navigators.
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: SingleChildScrollView(
        child: Text(libL10n.askContinue('${libL10n.import} [$snippetNames]')),
      ),
      actions: Btn.ok().toList,
    );
    if (confirmed != true || !context.mounted) return;
    final notifier = ref.read(snippetProvider.notifier);
    for (final snippet in snippets) {
      notifier.add(snippet);
    }
    context.pop();
  }

  static Future<void> bulkImportServers(BuildContext context) async {
    final data = await context.showImportSheet(
      title: libL10n.server,
      // `pve` beside the server's own fields: it is a table of its own, not
      // part of `Spi`, and this is the one place the import shape is shown.
      modelDef: {
        ...LegacySpiData.exampleJson,
        'pve': PveConfig.example.toJson(),
      },
    );
    if (data == null || !context.mounted) return;
    String text;
    try {
      text = utf8.decode(data);
    } on FormatException catch (e, s) {
      context.showErrSheet(e, s, libL10n.error);
      return;
    }

    try {
      text = text.trim();
      if (!await _routeImport(context, text)) return;
      final (records, err) = await context.showLoadingSheet(
        fn: () => compute((String val) {
          final list = json.decode(val) as List;
          return [
            for (final e in list)
              (
                data: LegacySpiData.fromJson(Map<String, dynamic>.from(e as Map)),
                pve: PveConfig.fromServerRecord(e),
              ),
          ];
        }, text),
      );
      if (err != null || records == null || !context.mounted) return;
      final sure = await context.showSheet<bool>(
        title: libL10n.import,
        child: Text(libL10n.askContinue('${records.length} ${libL10n.server}')),
        actions: Btnx.oks,
      );
      if (sure == true && context.mounted) {
        final (suc, err) = await context.showLoadingSheet(
          fn: () async {
            persistImportedServers(records);
            return true;
          },
        );
        if (err != null || suc != true) return;
        StoreReload.after(const {
          ReloadedStore.servers,
          ReloadedStore.nodes,
          ReloadedStore.credentials,
        });
        if (context.mounted) {
          final scope = ProviderScope.containerOf(context, listen: false);
          if (StoreReload.reload == null ||
              !identical(scope, AppContainer.maybeContainer)) {
            scope.read(routeCredentialsProvider.notifier).reload();
            scope.read(routeNodesProvider.notifier).reload();
          }
        }
        Toast.success(libL10n.success);
      }
    } catch (e, s) {
      if (context.mounted) context.showErrSheet(e, s, libL10n.import);
      Loggers.app.warning('Import servers failed', e, s);
    }
  }

  /// Persists bulk-imported server records atomically in topological jump
  /// order, lifting legacy records into v53 routes and preserving unresolved
  /// proxy / Tailscale / jump hops as pending references instead of silently
  /// dropping them.
  @visibleForTesting
  static void persistImportedServers(
    List<({LegacySpiData data, PveConfig? pve})> records,
  ) {
    runStoreTransaction(() {
      final db = Stores.server.db;
      bool isHeldServerId(String id) => db
          .select('SELECT 1 FROM server WHERE id = ? AND held = 1 LIMIT 1;', [
            id,
          ])
          .isNotEmpty;
      String freshServerId(Set<String> taken) {
        while (true) {
          final candidate = ShortId.generate();
          if (taken.contains(candidate)) continue;
          final exists = db
              .select('SELECT 1 FROM server WHERE id = ? LIMIT 1;', [candidate])
              .isNotEmpty;
          if (!exists) return candidate;
        }
      }

      final usedIds = <String>{};
      final remappedHeldServerIds = <String, String>{};
      final rawPrepared = <({LegacySpiData data, PveConfig? pve})>[];
      for (final (:data, :pve) in records) {
        final id = data.base.id.trim();
        final hitsHeld =
            id.isNotEmpty && !usedIds.contains(id) && isHeldServerId(id);
        final isIdUsed = id.isEmpty || usedIds.contains(id) || hitsHeld;
        final resolvedId = isIdUsed ? freshServerId(usedIds) : id;
        if (hitsHeld) remappedHeldServerIds[id] = resolvedId;
        final resolved = resolvedId == data.base.id
            ? data
            : data.withId(resolvedId);
        usedIds.add(resolved.base.id);
        rawPrepared.add((data: resolved, pve: pve));
      }
      final prepared = remappedHeldServerIds.isEmpty
          ? rawPrepared
          : [
              for (final (:data, :pve) in rawPrepared)
                (data: _remapJumpIds(data, remappedHeldServerIds), pve: pve),
            ];
      // Topologically order imported servers by `resolvedJumpIds` so multi-hop
      // jump chains (e.g. C -> B -> A) persist upstream jumps before downstream
      // targets resolve `dialableSshNodeIdsOf`.
      final byId = {for (final item in prepared) item.data.base.id: item};
      final ordered = <({LegacySpiData data, PveConfig? pve})>[];
      final visited = <String>{};
      final visiting = <String>{};
      void visit(String id) {
        if (!visited.add(id)) return;
        visiting.add(id);
        final item = byId[id];
        if (item != null) {
          for (final jid in item.data.ssh?.resolvedJumpIds ?? const <String>[]) {
            if (byId.containsKey(jid) && !visiting.contains(jid)) {
              visit(jid);
            }
          }
          ordered.add(item);
        }
        visiting.remove(id);
      }
      for (final item in prepared) {
        visit(item.data.base.id);
      }
      for (final (:data, :pve) in ordered) {
        if (data.hasLegacyConnectionFields && data.base.routes.isEmpty) {
          final lifted = _remapCollidingOwned(
            LegacySpi.liftData(
              data,
              resolveJumpNodes: Stores.server.dialableSshNodeIdsOf,
              proxyExists: (id) => Stores.node.fetchOne(id) is ProxyNode,
              tailscaleAccountName: (id) =>
                  Stores.tailscaleAccount.fetchOne(id)?.name,
            ),
          );
          Stores.server.saveWithOwned(
            lifted.spi,
            credentials: lifted.credentials,
            nodes: lifted.nodes,
            pendingTailscaleNodes: {
              for (final n in lifted.sharedTailscaleNodes) n.id: n,
            },
            deferredPendingNodes: lifted.pendingTailscaleNodes,
            pendingViaRefs: lifted.pendingViaRefs,
            insideTransaction: true,
          );
        } else {
          Stores.server.put(data.base);
        }
        // Only when the record has one: an import adds, and a record without
        // PVE says nothing about a server that already had it.
        if (pve != null) Stores.pve.put(data.base.id, pve, notify: false);
      }
    });
    Stores.credential.invalidate();
    Stores.node.invalidate();
    Stores.server.invalidate();
  }

  static LegacySpiData _remapJumpIds(
    LegacySpiData data,
    Map<String, String> remappedServerIds,
  ) {
    final ssh = data.ssh;
    if (ssh == null) return data;
    final oldJumps = ssh.resolvedJumpIds;
    if (oldJumps.isEmpty) return data;
    final newJumps = [
      for (final jid in oldJumps) remappedServerIds[jid] ?? jid,
    ];
    if (listEquals(oldJumps, newJumps)) return data;
    return LegacySpiData(
      base: data.base,
      ssh: ssh.copyWith(jumpIds: () => newJumps),
      monitorHttp: data.monitorHttp,
      sshEnabled: data.sshEnabled,
      monitorEnabled: data.monitorEnabled,
      local: data.local,
      preferredTransport: data.preferredTransport,
    );
  }

  /// Remaps any owned credential or node ID in [lifted] that collides with a
  /// raw SQLite row not live-owned by `lifted.spi.id` (e.g. a shared row
  /// promoted from an earlier lift, a foreign server's row, a `held = 1` row
  /// or inherited-held row, or a pending sync record in `sync_state`) so bulk
  /// import never overwrites rows it does not own.
  static LiftedServer _remapCollidingOwned(LiftedServer lifted) {
    final serverId = lifted.spi.id;
    final db = Stores.server.db;

    bool hasPendingRecord(String table, String id) {
      final prefix = table == 'credential'
          ? PendingRefs.pendingCredPrefix
          : PendingRefs.pendingNodePrefix;
      return db
          .select('SELECT 1 FROM sync_state WHERE k = ? LIMIT 1;', [
            '$prefix$id',
          ])
          .isNotEmpty;
    }

    bool collides(String table, String id, String expectedKind) {
      if (hasPendingRecord(table, id)) return true;
      final row = db
          .select(
            'SELECT t.kind, t.owner_server_id, t.held, s.held AS server_held '
            'FROM $table t '
            'LEFT JOIN server s ON s.id = t.owner_server_id '
            'WHERE t.id = ? LIMIT 1;',
            [id],
          )
          .firstOrNull;
      if (row == null) return false;
      return row['owner_server_id'] != serverId ||
          (row['held'] as int? ?? 0) == 1 ||
          (row['server_held'] as int? ?? 0) == 1 ||
          row['kind'] != expectedKind;
    }

    String freshId(String table, Set<String> taken) {
      while (true) {
        final candidate = ShortId.generate();
        if (taken.contains(candidate)) continue;
        if (hasPendingRecord(table, candidate)) continue;
        final exists = db
            .select('SELECT 1 FROM $table WHERE id = ? LIMIT 1;', [candidate])
            .isNotEmpty;
        if (!exists) {
          taken.add(candidate);
          return candidate;
        }
      }
    }

    final takenCredIds = {for (final c in lifted.credentials) c.id};
    final credIdMap = <String, String>{};
    for (final c in lifted.credentials) {
      if (collides('credential', c.id, c.kind.name)) {
        credIdMap[c.id] = freshId('credential', takenCredIds);
      }
    }

    final takenNodeIds = {for (final n in lifted.nodes) n.id};
    final nodeIdMap = <String, String>{};
    for (final n in lifted.nodes) {
      if (collides('node', n.id, n.kind.name)) {
        nodeIdMap[n.id] = freshId('node', takenNodeIds);
      }
    }

    if (credIdMap.isEmpty && nodeIdMap.isEmpty) return lifted;

    // Only owned internal hops (`CommandNode` / `TailcatNode` / `CloudflareNode`)
    // can be `via` targets inside `lifted.nodes`; external hop IDs must never
    // be rewritten.
    final internalHopIdMap = <String, String>{
      for (final n in lifted.nodes)
        if ((n is CommandNode || n is TailcatNode || n is CloudflareNode) &&
            nodeIdMap.containsKey(n.id))
          n.id: nodeIdMap[n.id]!,
    };

    final credentials = <route.Credential>[
      for (final c in lifted.credentials)
        if (credIdMap[c.id] case final mapped?) c.withId(mapped) else c,
    ];
    final nodes = <Node>[
      for (final n in lifted.nodes)
        _remapOwnedNode(n, nodeIdMap, internalHopIdMap, credIdMap),
    ];
    final routes = [
      for (final r in lifted.spi.routes)
        if (nodeIdMap[r.nodeId] case final mapped?)
          r.copyWith(nodeId: mapped)
        else
          r,
    ];
    final pendingViaRefs = [
      for (final pvr in lifted.pendingViaRefs)
        PendingViaRef(
          nodeId: nodeIdMap[pvr.nodeId] ?? pvr.nodeId,
          targetNodeId: pvr.targetNodeId,
        ),
    ];
    final ownSshNodeIds = [
      for (final id in lifted.ownSshNodeIds) nodeIdMap[id] ?? id,
    ];

    return LiftedServer(
      spi: lifted.spi.copyWith(routes: routes),
      credentials: credentials,
      nodes: nodes,
      sharedTailscaleNodes: lifted.sharedTailscaleNodes,
      pendingViaRefs: pendingViaRefs,
      pendingTailscaleNodes: lifted.pendingTailscaleNodes,
      ownSshNodeIds: ownSshNodeIds,
      droppedMalformedAlterUrl: lifted.droppedMalformedAlterUrl,
    );
  }

  static Node _remapOwnedNode(
    Node node,
    Map<String, String> nodeIdMap,
    Map<String, String> internalHopIdMap,
    Map<String, String> credIdMap,
  ) {
    final mappedId = nodeIdMap[node.id] ?? node.id;
    final mappedVia = node.via == null
        ? null
        : (internalHopIdMap[node.via!] ?? node.via!);
    final mappedCred = node.credentialId == null
        ? null
        : (credIdMap[node.credentialId!] ?? node.credentialId!);
    if (mappedId == node.id &&
        mappedVia == node.via &&
        mappedCred == node.credentialId) {
      return node;
    }
    return switch (node) {
      SshNode() => node.copyWith(
        id: mappedId,
        credentialId: mappedCred ?? node.credentialId,
        via: () => mappedVia,
      ),
      MonitorNode() => node.copyWith(
        id: mappedId,
        credentialId: mappedCred ?? node.credentialId,
        via: () => mappedVia,
      ),
      ProxyNode() => node.copyWith(
        id: mappedId,
        credentialId: () => mappedCred,
        via: () => mappedVia,
      ),
      TailscaleNode() => node.withId(mappedId),
      TailcatNode() => node.withId(mappedId),
      CommandNode() => node.withId(mappedId),
      CloudflareNode() => node.copyWith(
        id: mappedId,
        credentialId: () => mappedCred,
      ),
      LocalNode() => node.withId(mappedId),
    };
  }

  /// Hands an imported document to whichever reader owns it, and answers
  /// whether that is the calling tile.
  ///
  /// Every import tile here takes the same dialog and the same document, so a
  /// backup can arrive at any of them. Restoring it is what keeps that from
  /// being an error, since the tile's own reader would answer with a cast
  /// failure — which says what went wrong and not what to do instead.
  ///
  /// A document this answers false for is not the caller's to read: it was a
  /// backup and has been restored, it could not be read and the failure is on
  /// screen, or the page was gone before that could be decided. Every caller's
  /// next step opens another dialog, which is why none of the three continues.
  static Future<bool> _routeImport(BuildContext context, String text) async {
    // An encrypted envelope is not JSON, so it is recognised before anything
    // tries to parse it.
    if (AgeCryptor.isEncryptedText(text)) {
      await BackupService.restoreFromText(context, text);
      return false;
    }
    final (isBackup, err) = await context.showLoadingSheet(
      fn: () => compute(BackupReader.isBackup, text),
    );
    // A context that has been deactivated cannot open the dialog every caller
    // leads with, and `showLoadingSheet` closes the one it was reading behind
    // on its own, so this is reachable.
    if (!context.mounted) return false;
    // Reported by `showLoadingSheet` in a dialog of its own already; throwing
    // it raised a second one for the same failure.
    if (err != null) return false;
    if (isBackup != true) return true;
    await BackupService.restoreFromText(context, text);
    return false;
  }
}
