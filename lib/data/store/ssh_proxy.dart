import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// Compatibility façade over shared [ProxyNode]s and [ProxyCredential]s stored
/// in `node` and `credential` (#2107).
///
/// The `ssh_proxy` table was dropped in schema v53; this adapter keeps
/// unmigrated callers and tests working until PR 4/5 replace them with
/// `Stores.node` and `Stores.credential`.
///
/// TODO(#2107): remove in PR 7 once all callers migrate to `NodeStore`.
class SshProxyStore {
  SshProxyStore({
    this._nodes,
    this._credentials,
  });

  final NodeStore? _nodes;
  final CredentialStore? _credentials;

  final _changes = StreamController<void>.broadcast();
  final _edits = StreamController<void>.broadcast();

  Database get db => SqliteDb.instance;

  NodeStore get _nodeStore => _nodes ?? NodeStore();
  CredentialStore get _credStore => _credentials ?? CredentialStore();

  Stream<void> watch() => _changes.stream;
  Stream<void> watchEdits() => _edits.stream;

  List<SshProxy> fetch() {
    final pendingCreds = PendingRefs.allNodeCreds(db);
    final rows = db.select(
      'SELECT n.id, n.name, n.proxy_type, n.host, n.port, '
      '       c.user AS cred_user, c.pwd AS cred_pwd '
      'FROM node n '
      'LEFT JOIN credential c ON c.id = n.credential_id AND c.held = 0 '
      'LEFT JOIN server cs ON cs.id = c.owner_server_id '
      "WHERE n.kind = 'proxy' AND n.name IS NOT NULL AND n.held = 0 "
      '  AND (n.credential_id IS NULL OR (c.id IS NOT NULL AND (cs.id IS NULL OR cs.held = 0))) '
      'ORDER BY n.name;',
    );
    return [
      for (final row in rows)
        if (!pendingCreds.containsKey(row['id'] as String)) _fromRow(row),
    ];
  }

  SshProxy? fetchOne(String? id) => id == null ? null : fetchOneRaw(id);

  /// Resolves a live proxy node by [id] for dialing (both shared named proxies
  /// and server-owned proxies installed by v5 shares), returning `null` if the
  /// proxy is held, its owner server is held, or its credential is pending/held.
  SshProxy? fetchOneRaw(String id) {
    if (PendingRefs.allNodeCreds(db).containsKey(id)) return null;
    final row = db
        .select(
          'SELECT n.id, n.name, n.proxy_type, n.host, n.port, '
          '       c.user AS cred_user, c.pwd AS cred_pwd '
          'FROM node n '
          'LEFT JOIN server s ON s.id = n.owner_server_id '
          'LEFT JOIN credential c ON c.id = n.credential_id AND c.held = 0 '
          'LEFT JOIN server cs ON cs.id = c.owner_server_id '
          "WHERE n.id = ? AND n.kind = 'proxy' AND n.held = 0 "
          '  AND (s.id IS NULL OR s.held = 0) '
          '  AND (n.credential_id IS NULL OR (c.id IS NOT NULL AND (cs.id IS NULL OR cs.held = 0)));',
          [id],
        )
        .firstOrNull;
    return row == null ? null : _fromRow(row);
  }

  SshProxy? fetchByName(String name) {
    for (final item in fetch()) {
      if (item.name == name) return item;
    }
    return null;
  }

  bool have(SshProxy item) => fetchOneRaw(item.id) != null;

  List<String> keys() => [for (final item in fetch()) item.id];

  static SshProxy _fromRow(Row row) => SshProxy(
    id: row['id'] as String,
    name: (row['name'] as String?) ?? (row['id'] as String),
    type: SshProxyType.fromName(row['proxy_type']),
    host: row['host'] as String,
    port: row['port'] as int,
    user: row['cred_user'] as String?,
    pwd: row['cred_pwd'] as String?,
  );

  void put(SshProxy item) {
    final lifted = LegacySpi.liftProxy(item);
    final oldCredId = db
        .select('SELECT credential_id FROM node WHERE id = ?;', [item.id])
        .firstOrNull?['credential_id'] as String?;
    try {
      SqliteStore.transact(() {
        final at = SyncClock.now();
        final credSync = SyncedTable('credential');
        final nodeSync = SyncedTable('node');
        if (lifted.credential case final cred?) {
          _credStore.write(cred);
          _credStore.writeLinks(cred, strict: true);
          credSync.stamp(cred.id, at: at);
        }
        _nodeStore.write(lifted.node);
        _nodeStore.writeLinks(lifted.node, strict: true);
        nodeSync.stamp(lifted.node.id, at: at);

        // Clean up a previously attached derived credential if auth was cleared.
        if (oldCredId != null &&
            oldCredId != lifted.credential?.id &&
            oldCredId == RouteIds.proxyCredential(item.id)) {
          final stillUsed = db.select(
            'SELECT 1 FROM node WHERE credential_id = ? LIMIT 1;',
            [oldCredId],
          ).isNotEmpty;
          if (!stillUsed) {
            db.execute('DELETE FROM credential WHERE id = ?;', [oldCredId]);
            credSync.tombstone(oldCredId, at: at);
          }
        }
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(item.name);
      }
      rethrow;
    }
    _nodes?.invalidate();
    _credentials?.invalidate();
    invalidate();
  }

  void update(SshProxy old, SshProxy neu) {
    if (old.id != neu.id) {
      throw ArgumentError('cannot change the id of a SshProxy');
    }
    put(neu);
  }

  void delete(SshProxy item) => deleteById(item.id);

  /// Deletes the proxy node and unlinks any server route pointing directly to
  /// it (matching legacy `ON DELETE SET NULL` semantics for pre-PR 5 callers
  /// while preserving routes' destinations as direct).
  void deleteById(String id, {bool notify = true}) {
    final credId = db
        .select('SELECT credential_id FROM node WHERE id = ?;', [id])
        .firstOrNull?['credential_id'] as String?;
    SqliteStore.transact(() {
      final at = SyncClock.now();
      final nodeSync = SyncedTable('node');
      final credSync = SyncedTable('credential');

      // Detach nodes that went through this proxy so legacy callers expecting
      // proxy deletion to turn those servers direct still succeed until PR 5
      // introduces explicit delete-confirmation UI.
      final liveDependents = db
          .select('SELECT id FROM node WHERE via = ? AND held = 0;', [id])
          .map((r) => r['id'] as String)
          .toList();
      // Detach all rows (including held rows) to satisfy the FK, but only
      // stamp live rows so held-node tombstones stay intact.
      db.execute('UPDATE node SET via = NULL WHERE via = ?;', [id]);
      for (final nid in liveDependents) {
        nodeSync.stamp(nid, at: at);
      }

      db.execute('DELETE FROM node WHERE id = ?;', [id]);
      nodeSync.tombstone(id, at: at);

      if (credId != null && credId == RouteIds.proxyCredential(id)) {
        final stillUsed = db.select(
          'SELECT 1 FROM node WHERE credential_id = ? LIMIT 1;',
          [credId],
        ).isNotEmpty;
        if (!stillUsed) {
          db.execute('DELETE FROM credential WHERE id = ?;', [credId]);
          credSync.tombstone(credId, at: at);
        }
      }
    });
    _nodes?.invalidate();
    _credentials?.invalidate();
    if (getIt.isRegistered<ServerStore>()) {
      getIt<ServerStore>().invalidate();
    }
    if (notify) invalidate();
  }

  Future<bool> clear() async {
    for (final id in keys()) {
      deleteById(id, notify: false);
    }
    invalidate();
    return true;
  }

  /// Per-id modification/tombstone timestamps from the backing `node` store.
  Map<String, int> get timestamps => _nodeStore.timestamps;

  /// How many distinct active servers have a route traversing proxy [id].
  int serversUsing(String id) => _nodeStore.dependantsOf(id).length;

  void dropCache() {
    _nodes?.dropCache();
    _credentials?.dropCache();
  }

  void invalidate({bool fromSync = false}) {
    if (!_changes.isClosed) _changes.add(null);
    if (!fromSync && !_edits.isClosed) _edits.add(null);
  }
}
