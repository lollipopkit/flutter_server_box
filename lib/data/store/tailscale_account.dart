import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// Reusable userspace Tailscale / Headscale accounts, as rows in
/// `tailscale_account`.
class TailscaleAccountStore extends EntityStore<TailscaleAccount> {
  TailscaleAccountStore();

  @override
  String get table => 'tailscale_account';

  @override
  bool get hasHeldColumn => true;

  @override
  String idOf(TailscaleAccount item) => item.id;

  @override
  String? nameOf(TailscaleAccount item) => item.name;

  @override
  List<TailscaleAccount> readAll() => db
      .select(
        'SELECT id, name, control_url, hostname, auth_mode, auth_key, ephemeral '
        'FROM tailscale_account WHERE held = 0 ORDER BY name;',
      )
      .map(_fromRow)
      .toList();

  static TailscaleAccount _fromRow(Row row) => TailscaleAccount(
    id: row['id'] as String,
    name: row['name'] as String,
    controlUrl: row['control_url'] as String?,
    hostname: row['hostname'] as String?,
    authMode: TailscaleAuthMode.fromName(row['auth_mode']),
    authKey: row['auth_key'] as String?,
    ephemeral: (row['ephemeral'] as int? ?? 0) == 1,
  );

  @override
  void write(TailscaleAccount item) => upsert(
    const [
      'id',
      'name',
      'control_url',
      'hostname',
      'auth_mode',
      'auth_key',
      'ephemeral',
      'held',
    ],
    [
      item.id,
      item.name,
      item.controlUrl,
      item.hostname,
      item.authMode.name,
      item.authKey,
      item.ephemeral ? 1 : 0,
      0,
    ],
  );

  @override
  Map<String, dynamic> toJson(TailscaleAccount item) => item.toJson();

  @override
  TailscaleAccount decodeJson(Map<String, dynamic> json) =>
      TailscaleAccount.fromJson(json);

  @override
  TailscaleAccount reconcile(TailscaleAccount incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final existing = fetchByName(incoming.name);
    return existing == null ? incoming : incoming.copyWith(id: existing.id);
  }

  @override
  TailscaleAccount? fetchOne(String? id) => id == null ? null : fetchOneRaw(id);

  /// Deletes this Tailscale account and detaches any `TailscaleNode` referencing
  /// it so pre-PR 5 callers match the legacy `ON DELETE SET NULL` behaviour.
  ///
  /// TODO(#2107): once PR 5 adds delete-confirmation UI for shared objects,
  /// replace automatic detachment with explicit dependant confirmation.
  @override
  void deleteById(String id, {bool notify = true}) {
    final tsNodeIds = db
        .select(
          "SELECT id FROM node WHERE kind = 'tailscale' AND account_id = ?;",
          [id],
        )
        .map((r) => r['id'] as String)
        .toList();

    SqliteStore.transact(() {
      final at = SyncClock.now();
      final nodeSync = SyncedTable('node');
      for (final nid in tsNodeIds) {
        final downstream = db
            .select('SELECT id FROM node WHERE via = ?;', [nid])
            .map((r) => r['id'] as String)
            .toList();
        if (downstream.isNotEmpty) {
          db.execute('UPDATE node SET via = NULL WHERE via = ?;', [nid]);
          for (final dep in downstream) {
            nodeSync.stamp(dep, at: at);
          }
        }
        db.execute('DELETE FROM node WHERE id = ?;', [nid]);
        PendingRefs.clearForNode(db, nid);
        nodeSync.tombstone(nid, at: at);
      }
      db.execute('DELETE FROM tailscale_account WHERE id = ?;', [id]);
      synced.tombstone(id, at: at);
    });

    if (getIt.isRegistered<NodeStore>()) {
      getIt<NodeStore>().invalidate();
    }
    if (getIt.isRegistered<ServerStore>()) {
      getIt<ServerStore>().invalidate();
    }
    if (notify) invalidate();
  }

  /// Distinct non-held server ids that reach any route traversing a
  /// `TailscaleNode` referencing [id].
  Set<String> serverIdsUsing(String id) {
    final seedNodes = {
      for (final row in db.select(
        "SELECT id FROM node WHERE kind = 'tailscale' AND account_id = ? AND held = 0;",
        [id],
      ))
        row['id'] as String,
    };
    if (seedNodes.isEmpty) return const {};
    final closure = <String>{...seedNodes};
    var frontier = <String>{...seedNodes};
    while (frontier.isNotEmpty) {
      final next = <String>{};
      for (final nid in frontier) {
        for (final row in db.select(
          'SELECT id FROM node WHERE via = ? AND held = 0;',
          [nid],
        )) {
          final child = row['id'] as String;
          if (closure.add(child)) next.add(child);
        }
      }
      frontier = next;
    }
    final servers = <String>{};
    for (final nid in closure) {
      for (final row in db.select(
        'SELECT sr.server_id FROM server_route sr '
        'JOIN server s ON s.id = sr.server_id '
        'WHERE sr.node_id = ? AND s.held = 0;',
        [nid],
      )) {
        servers.add(row['server_id'] as String);
      }
    }
    return servers;
  }

  /// How many distinct non-held servers reach any route traversing a
  /// `TailscaleNode` referencing [id].
  int serversUsing(String id) => serverIdsUsing(id).length;
}
