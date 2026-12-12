import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/app/bak/backup_reader.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/snippet.dart';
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
        Toast.success(libL10n.success);
      }
    } catch (e, s) {
      if (context.mounted) context.showErrSheet(e, s, libL10n.import);
      Loggers.app.warning('Import servers failed', e, s);
    }
  }

  /// Persists bulk-imported server records in topological jump order, lifting
  /// legacy records into v53 routes and preserving unresolved proxy / Tailscale
  /// / jump hops as pending references instead of silently dropping them.
  @visibleForTesting
  static void persistImportedServers(
    List<({LegacySpiData data, PveConfig? pve})> records,
  ) {
    final usedIds = <String>{};
    final prepared = <({LegacySpiData data, PveConfig? pve})>[];
    for (final (:data, :pve) in records) {
      final id = data.base.id;
      final isIdUsed = id.isEmpty || usedIds.contains(id);
      final resolved = isIdUsed ? data.withId(ShortId.generate()) : data;
      usedIds.add(resolved.base.id);
      prepared.add((data: resolved, pve: pve));
    }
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
        final lifted = LegacySpi.liftData(
          data,
          resolveJumpNodes: Stores.server.dialableSshNodeIdsOf,
          proxyExists: (id) => Stores.node.fetchOne(id) is ProxyNode,
          tailscaleAccountName: (id) =>
              Stores.tailscaleAccount.fetchOne(id)?.name,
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
        );
      } else {
        Stores.server.put(data.base);
      }
      // Only when the record has one: an import adds, and a record without PVE
      // says nothing about a server that already had it.
      if (pve != null) Stores.pve.put(data.base.id, pve);
    }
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
