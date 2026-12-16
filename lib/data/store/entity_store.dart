import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server_dependents.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// Stack of deferred commit/rollback callbacks for nested savepoints started via
/// [runStoreTransaction]. Each nested frame merges into its parent on commit;
/// rollback runs the frame's rollback hooks and discards its commit hooks.
final _afterCommitStack = <List<void Function()>>[];
final _onRollbackStack = <List<void Function()>>[];
int _outerCommitNonceSeq = 0;

void _runPostCommitCallbacks(List<void Function()> callbacks) {
  for (final cb in callbacks) {
    try {
      cb();
    } catch (e, s) {
      Loggers.app.warning('Store post-commit callback failed', e, s);
    }
  }
}

void _flushOrDeferOuterCommit(
  List<void Function()> commitCallbacks, [
  List<void Function()> rollbackCallbacks = const [],
]) {
  if (commitCallbacks.isEmpty && rollbackCallbacks.isEmpty) return;
  Database? db;
  try {
    db = SqliteDb.instance;
  } catch (_) {
    _runPostCommitCallbacks(commitCallbacks);
    return;
  }
  if (db.autocommit) {
    _runPostCommitCallbacks(commitCallbacks);
    return;
  }
  // An outer `SqliteStore.transact` (e.g. from `fl_lib`'s `SyncRecords.write`)
  // is still open. Write a commit sentinel inside that open transaction so the
  // microtask running after the synchronous transaction exits can tell whether
  // SQLite committed or rolled back the outer transaction.
  final sentinelKey = 'local:tx_commit_${++_outerCommitNonceSeq}';
  var sentinelWritten = false;
  try {
    db.execute(
      'INSERT OR REPLACE INTO sync_state (k, v) VALUES (?, ?);',
      [sentinelKey, '1'],
    );
    sentinelWritten = true;
  } on SqliteException {
    // Historical test fixtures may not have `sync_state`.
  }
  final pendingCommit = List<void Function()>.of(commitCallbacks);
  final pendingRollback = List<void Function()>.of(rollbackCallbacks);
  final capturedDb = db;
  scheduleMicrotask(() {
    if (sentinelWritten) {
      try {
        final rows = capturedDb.select(
          'SELECT 1 FROM sync_state WHERE k = ? LIMIT 1;',
          [sentinelKey],
        );
        if (rows.isEmpty) {
          _runPostCommitCallbacks(pendingRollback);
          return;
        }
        capturedDb.execute(
          'DELETE FROM sync_state WHERE k = ?;',
          [sentinelKey],
        );
      } catch (_) {
        _runPostCommitCallbacks(pendingRollback);
        return;
      }
    }
    _runPostCommitCallbacks(pendingCommit);
  });
}

/// Runs [body] inside `SqliteStore.transact`, deferring callbacks registered
/// via [afterStoreCommit] until the outermost transaction commits and running
/// [onStoreRollback] callbacks if the transaction rolls back.
T runStoreTransaction<T>(T Function() body) {
  final commitFrame = <void Function()>[];
  final rollbackFrame = <void Function()>[];
  _afterCommitStack.add(commitFrame);
  _onRollbackStack.add(rollbackFrame);
  final T result;
  try {
    result = SqliteStore.transact(body);
  } catch (_) {
    _afterCommitStack.removeLast();
    _onRollbackStack.removeLast();
    _runPostCommitCallbacks(rollbackFrame);
    rethrow;
  }
  _afterCommitStack.removeLast();
  _onRollbackStack.removeLast();
  if (_afterCommitStack.isNotEmpty) {
    _afterCommitStack.last.addAll(commitFrame);
    _onRollbackStack.last.addAll(rollbackFrame);
  } else {
    _flushOrDeferOuterCommit(commitFrame, rollbackFrame);
  }
  return result;
}

/// Schedules [callback] to run once the outermost transaction commits, or
/// immediately if no transaction is active.
void afterStoreCommit(void Function() callback) {
  if (_afterCommitStack.isNotEmpty) {
    _afterCommitStack.last.add(callback);
  } else {
    _flushOrDeferOuterCommit([callback]);
  }
}

/// Schedules [callback] to run if the enclosing transaction rolls back.
/// No-op when no transaction is active.
void onStoreRollback(void Function() callback) {
  if (_onRollbackStack.isNotEmpty) {
    _onRollbackStack.last.add(callback);
  } else {
    _flushOrDeferOuterCommit(const [], [callback]);
  }
}

/// Raised when a write would collide with a `UNIQUE` column.
///
/// Names are unique in the schema rather than in the two pages that can create
/// a record, so this is where a duplicate is found. The pages turn it into a
/// message; without it the failure is a raw `SqliteException` on the way out of
/// a button handler.
class DuplicateNameException implements Exception {
  const DuplicateNameException(this.name);

  final String name;

  @override
  String toString() => 'DuplicateNameException: $name';
}

/// Raised when deleting a shared object (credential, node, or Tailscale
/// account) that is still referenced by active servers or nodes (#2107).
class SharedObjectInUseException implements Exception {
  const SharedObjectInUseException({
    required this.objectId,
    this.affectedServerIds = const {},
    this.referencingNodeIds = const {},
  });

  final String objectId;
  final Set<String> affectedServerIds;
  final Set<String> referencingNodeIds;

  @override
  String toString() =>
      'SharedObjectInUseException($objectId, '
      'servers: ${affectedServerIds.length}, '
      'nodes: ${referencingNodeIds.length})';
}

/// Raised when deleting a server discovers surviving servers whose routes
/// would be removed beyond the set the user confirmed (#2107).
class DeleteImpactChangedException implements Exception {
  const DeleteImpactChangedException(
    this.affectedServerIds, {
    this.serversLeftWithoutEnabledRoute = const {},
  });

  final Set<String> affectedServerIds;
  final Set<String> serversLeftWithoutEnabledRoute;

  @override
  String toString() =>
      'DeleteImpactChangedException(affected: ${affectedServerIds.length}, '
      'leftEmpty: ${serversLeftWithoutEnabledRoute.length})';
}

/// One table that carries `updated_at` and `rev`, and the writes that keep
/// them true.
///
/// Separate from [EntityStore] because a store is not always one table: the
/// container settings are two, keyed differently, and both have to be stamped
/// and tombstoned the same way.
class SyncedTable {
  const SyncedTable(this.table, {this.idColumn = 'id'});

  /// One of `the synchronized root tables`.
  final String table;

  /// The column a row is addressed by, and what a tombstone records.
  final String idColumn;

  Database get db => SqliteDb.instance;

  /// Writes one row, leaving columns it does not name alone.
  ///
  /// Not `INSERT OR REPLACE`: that deletes the row and inserts a new one, so
  /// every column absent from the statement goes back to its default. Here
  /// that silently reset `rev` to 0 on every write, which is the one thing
  /// `rev` exists to prevent — two edits in the same millisecond became
  /// indistinguishable again. It would also fire every `ON DELETE CASCADE`
  /// pointing at the row, taking the children with it.
  void upsert(
    List<String> columns,
    List<Object?> values, {
    List<String>? keyColumns,
    String? into,
  }) {
    final keys = keyColumns ?? [idColumn];
    final placeholders = List.filled(columns.length, '?').join(', ');
    final assignments = [
      for (final c in columns)
        if (!keys.contains(c)) '$c = excluded.$c',
    ].join(', ');
    db.execute(
      'INSERT INTO ${into ?? table} (${columns.join(', ')}) '
      'VALUES ($placeholders) '
      'ON CONFLICT (${keys.join(', ')}) DO UPDATE SET $assignments;',
      values,
    );
  }

  /// Marks the record changed, for the incremental sync to select on.
  ///
  /// `rev` moves too: two edits inside one millisecond are indistinguishable
  /// by the clock alone.
  void stamp(String id, {int? at}) {
    final h = SyncRecorder.record(table, id, at: at);
    // The stamp's own time: the snapshot sync compares `updated_at`, and a
    // device given this record by the log stores the stamp's, so both agree
    // and neither takes the other's copy back as newer.
    db.execute(
      'UPDATE $table SET updated_at = ?, rev = rev + 1 WHERE $idColumn = ?;',
      [at ?? (h == null ? SyncClock.now() : SyncRecorder.msOf(h)), id],
    );
    db.execute('DELETE FROM tombstone WHERE tbl = ? AND row_id = ?;', [
      table,
      id,
    ]);
  }

  /// Records that this record existed and no longer does.
  ///
  /// A peer that still holds the row would otherwise read its absence as an
  /// addition and put it back on the next sync.
  void tombstone(String id, {int? at}) {
    final h = SyncRecorder.record(table, id, at: at);
    db.execute(
      'INSERT OR REPLACE INTO tombstone (tbl, row_id, deleted_at) '
      'VALUES (?, ?, ?);',
      [table, id, at ?? (h == null ? SyncClock.now() : SyncRecorder.msOf(h))],
    );
  }

  /// The newest change this table holds, including deletions.
  ///
  /// What `SqliteStore.lastUpdateTs` was for a K-V store, and read for the same
  /// reason: sync compares it against the backup's to decide which side wins. A
  /// delete counts — otherwise a device whose only change was removing a server
  /// looks unchanged and gets the server pushed back to it.
  int get lastModTime {
    final rows = db.select(
      'SELECT MAX(t) AS t FROM ('
      '  SELECT MAX(updated_at) AS t FROM $table'
      '  UNION ALL'
      '  SELECT MAX(deleted_at) FROM tombstone WHERE tbl = ?'
      ');',
      [table],
    );
    return (rows.singleOrNull?['t'] as int?) ?? 0;
  }
}

/// A store whose records are rows in a table of their own.
///
/// Not a [KvStore]: there is no key-addressed `get`/`set` here, because the
/// point of the move was that these records have columns, relations and
/// constraints. What it keeps is the shape the app already talks to —
/// [fetch], [fetchOneRaw], [put], [delete] — so a caller passing a model
/// around never learns which of the two backs it.
///
/// Change notification replaces what `box.watch()` and `SqliteStore.watch()`
/// gave: SQLite has no change feed, so writes announce themselves.
abstract class EntityStore<T extends Object> {
  /// The table this store owns, one of `the synchronized root tables`.
  ///
  /// A getter rather than a constructor argument: the name is fixed by the
  /// schema Drift owns, so there is nothing for a caller to choose.
  String get table;

  /// The column a row is addressed by.
  String get idColumn => 'id';

  /// Whether [table] carries a local `held` column for tombstoned rows kept
  /// around while still referenced by another record (#2107).
  bool get hasHeldColumn => false;

  late final SyncedTable synced = SyncedTable(table, idColumn: idColumn);

  Database get db => SqliteDb.instance;

  final _changes = StreamController<void>.broadcast();
  final _edits = StreamController<void>.broadcast();
  List<T>? _cache;

  /// Fires after any write through this store.
  Stream<void> watch() => _changes.stream;

  /// Fires after a local edit through this store (not an incoming sync).
  Stream<void> watchEdits() => _edits.stream;

  /// The id of [item], which is never something the user typed.
  String idOf(T item);

  /// The user-typed name of [item], used only to describe a collision.
  String? nameOf(T item) => null;

  /// [item] as a backup carries it.
  Map<String, dynamic> toJson(T item);

  /// Serializes an unpersisted candidate value without overlaying DB side-state
  /// keyed by [idOf] (such as pending reference links). Defaults to [toJson].
  Map<String, dynamic> toValueJson(T item) => toJson(item);

  /// Decodes one record from backup/sync JSON. May throw on malformed input;
  /// callers go through [fromJson] so failures are logged and skipped cleanly.
  T decodeJson(Map<String, dynamic> json);

  /// Rebuilds one record from what a backup carried.
  ///
  /// Returns null for anything unreadable — a restore skips that record rather
  /// than failing over it, and logs a warning in both debug and release builds.
  T? fromJson(Map<String, dynamic> json) {
    try {
      return decodeJson(json);
    } catch (e, s) {
      Loggers.app.warning('Failed to parse $table record from JSON', e, s);
      return null;
    }
  }

  /// The incoming record, given the id it should be written under.
  ///
  /// The default is the id it arrived with. A store whose records were keyed by
  /// name before ids existed overrides this: a backup from then carries no id,
  /// `fromJson` generates a fresh one on every decode, and without matching the
  /// name to what is already here, restoring the same file twice would try to
  /// insert the record again — which the unique name refuses.
  T reconcile(T incoming) => incoming;

  /// Reads every record. Implementations do this in as few statements as they
  /// can: a query per row is what the key-value layout forced and this exists
  /// to stop.
  List<T> readAll();

  /// Every record, cached until the next write.
  ///
  /// A copy, so a caller sorting or filtering the result cannot reorder the
  /// cache everyone else reads. The cache is dropped by the write methods
  /// rather than by watching the database, because nothing can reach these
  /// tables except through here.
  List<T> fetch() => List<T>.from(_cache ??= readAll());

  T? fetchOne(String? id) => id == null ? null : fetchOneRaw(id);

  T? fetchOneRaw(String id) {
    final all = _cache ??= readAll();
    // By id, built once per cached list: a restore looks up each record it
    // writes, which scanning made quadratic.
    if (!identical(_indexed, all)) {
      _byId = {for (final item in all) idOf(item): item};
      _indexed = all;
    }
    return _byId[id];
  }

  List<T>? _indexed;
  Map<String, T> _byId = const {};

  /// The record called [name], for stores where names are unique.
  ///
  /// Used by `reconcile` and by imports keyed by name. Linear scan over the
  /// cached list, which is also what every previous per-store `fetchByName`
  /// did — the tables are at most a few hundred rows.
  T? fetchByName(String name) {
    for (final item in _cache ??= readAll()) {
      if (nameOf(item) == name) return item;
    }
    return null;
  }

  bool have(T item) => fetchOneRaw(idOf(item)) != null;

  List<String> keys() => (_cache ??= readAll()).map(idOf).toList();

  /// Writes [item], as one transaction with its child rows.
  void put(T item) {
    try {
      runStoreTransaction(() {
        write(item);
        writeLinks(item, strict: true);
        synced.stamp(idOf(item));
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == _uniqueViolation) {
        throw DuplicateNameException(nameOf(item) ?? idOf(item));
      }
      rethrow;
    }
    _clearCache();
    onStoreRollback(_clearCache);
    afterStoreCommit(invalidate);
  }

  static const _uniqueViolation = 2067; // SQLITE_CONSTRAINT_UNIQUE

  /// Inserts or replaces the row and its children. Called inside a
  /// transaction, with the timestamp applied afterwards.
  void write(T item);

  /// Links [item] to other records (same table or sibling entity tables).
  ///
  /// A second pass, because a foreign key pointing into this table or another
  /// synced entity table cannot be satisfied while a batch is still being
  /// written: a jump host is a server and a private key may arrive later in
  /// the same sync batch. Writing links inline dropped forward references.
  ///
  /// When [strict] is true (interactive [put] / rename), missing targets are
  /// not filtered out so foreign keys reject stale references instead of
  /// silently dropping them.
  /// Batch entry point for [writeLinks], called once all rows of [merge] or
  /// [replaceAll] have been written. Subclasses with inter-record dependencies
  /// (such as [ServerStore] lifting legacy jump chains) may override this to
  /// order [items] topologically before writing links.
  void writeLinksBatch(List<T> items, {bool strict = false}) {
    for (final item in items) {
      writeLinks(item, strict: strict);
    }
  }

  void writeLinks(T item, {bool strict = false}) {}

  void upsert(
    List<String> columns,
    List<Object?> values, {
    List<String>? keyColumns,
    String? into,
  }) => synced.upsert(columns, values, keyColumns: keyColumns, into: into);

  void update(T old, T neu) {
    if (idOf(old) != idOf(neu)) {
      // An id is not something the user edits, so this is a bug rather than a
      // rename. Renaming what the user *did* type is an ordinary column write.
      throw ArgumentError('cannot change the id of a $T');
    }
    put(neu);
  }

  void delete(T item) => deleteById(idOf(item));

  void deleteById(String id, {bool notify = true}) {
    runStoreTransaction(() {
      // Children go with it: every child table declares ON DELETE CASCADE, so
      // this is one statement rather than the six the old code hand-wrote —
      // and the four it forgot.
      db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      synced.tombstone(id);
    });
    if (notify) invalidate();
  }

  /// Hook run synchronously inside [clear]'s transaction right after rows are
  /// deleted, so subclasses can clean up auxiliary state atomically.
  void onClearedInTransaction() {}

  /// `Future<bool>` to match `SqliteStore.clear`, which callers guard on: a
  /// store is a store at the call site, whichever shape backs it. Failure is a
  /// throw, so this only ever answers true.
  Future<bool> clear() async {
    runStoreTransaction(() {
      for (final id in keys()) {
        synced.tombstone(id);
      }
      db.execute('DELETE FROM $table;');
      onClearedInTransaction();
    });
    invalidate();
    return true;
  }

  /// Bumps the parent after a child row changed, so an edit to a tag or an env
  /// is a change to the server that owns it.
  void touch(String id) {
    runStoreTransaction(() => synced.stamp(id));
    invalidate();
  }

  int get lastModTime => synced.lastModTime;

  /// SQL returning active live `(id, updated_at)` rows for snapshot exports and
  /// LWW merges. Subclasses whose rows inherit held state from an owning server
  /// (`NodeStore`, `CredentialStore`) override this to exclude rows owned by
  /// held servers so snapshot timestamps stay consistent with [readAll].
  String get liveTimestampsSql =>
      'SELECT $idColumn AS id, updated_at FROM $table'
      '${hasHeldColumn ? ' WHERE held = 0' : ''};';

  /// When each record last changed, deletions included.
  ///
  /// A tombstone's id is in here with the time it was deleted and *not* in
  /// [getAllMap], which is what tells a merging peer the record was removed
  /// rather than never seen.
  Map<String, int> get timestamps => {
    for (final row in db.select(liveTimestampsSql))
      row['id'] as String: row['updated_at'] as int? ?? 0,
    for (final row in db.select(
      'SELECT row_id, deleted_at FROM tombstone WHERE tbl = ?;',
      [table],
    ))
      row['row_id'] as String: row['deleted_at'] as int? ?? 0,
  };

  /// IDs currently recorded in `tombstone` for this table.
  Set<String> get tombstonedIds {
    try {
      return {
        for (final row in db.select(
          'SELECT row_id FROM tombstone WHERE tbl = ?;',
          [table],
        ))
          if (row['row_id'] case final String id when id.isNotEmpty) id,
      };
    } on SqliteException {
      return const {};
    }
  }

  /// Everything this store holds, in the shape a backup carries.
  ///
  /// The timestamps ride along under the same key a K-V store uses, so one
  /// envelope describes both kinds of store and [merge] can be the same
  /// last-write-wins rule on either side.
  Map<String, Object?> getAllMap() => {
    for (final item in fetch()) idOf(item): toJson(item),
    lastModKey: timestamps,
  };

  /// [getAllMap]'s ids and timestamps, without encoding a record: all a
  /// comparison of the two sides reads.
  Map<String, Object?> get stampsOnly => {
    for (final item in _cache ??= readAll()) idOf(item): null,
    lastModKey: timestamps,
  };

  /// Matches `KvStore.lastUpdateTsKey`, and starts with the internal prefix so
  /// nothing mistakes it for a record.
  static const lastModKey = StoreDefaults.defaultLastUpdateTsKey;

  /// Folds a backup's records into this store, newest write winning per record.
  ///
  /// [force] takes the backup's version of every record regardless of when
  /// either side changed. Otherwise a record moves only if the backup's
  /// timestamp is the later one — which is also how a delete travels: the id is
  /// in the backup's timestamps and not among its records.
  ///
  /// Returns whether anything changed, which is what tells a provider to
  /// reload. [appliedIds] collects the ids the backup won — the ones written or
  /// deleted here — for a caller that has to apply something of its own to the
  /// same records and must not apply it to the ones this device kept.
  ///
  /// Without [byName], no record is matched to this device's by name
  /// ([reconcile]): the caller decided each one's id already.
  bool merge(
    Map<String, Object?> backupData, {
    required bool force,
    bool notify = true,
    Set<String>? appliedIds,
    bool byName = true,
  }) {
    final incoming = parseTimestamps(backupData[lastModKey]);
    final current = timestamps;
    final records = backupData.keys
        .where((k) => !k.startsWith(StoreDefaults.prefixKey))
        .toSet();

    var changed = false;
    runStoreTransaction(() {
      final written = <T>[];
      for (final id in {...records, ...current.keys}) {
        final bakTs = incoming[id];
        final known = current.containsKey(id);
        // A record this device has never seen is an addition. Comparing
        // timestamps first made `0 <= 0` a tie and dropped every record from a
        // backup that carries none — which is every older envelope.
        if (!force && known && (bakTs ?? 0) <= (current[id] ?? 0)) continue;
        // And a record with no timestamp is stamped as now. Stamping 0 would
        // leave it looking older than anything, and the next sync would take
        // it straight back out.
        // A restore the user started is their edit now: stamped by the
        // clock, as its log op is, or the snapshot sync reads the backup's
        // older time and puts back what it replaced.
        final at = force ? null : bakTs ?? SyncClock.now();

        if (!records.contains(id)) {
          // Only a record the backup knew about and no longer holds is a
          // delete; one it never had a timestamp for says nothing.
          if (!known || bakTs == null) continue;
          final willBeHeld =
              hasHeldColumn && HeldRows.isReferenced(db, table, id);
          if (table == 'server') {
            ServerDependents.of(db, id).recordDeletion(
              at: at,
              keepNewerBmc: !force,
              recordOwned: !willBeHeld,
              scheduleNodeCleanup: !willBeHeld,
              stampHostKeys: force,
            );
          }
          if (willBeHeld) {
            HeldRows.markHeld(db, table, id);
          } else {
            String? deletedNodeKind;
            String? deletedNodeUrl;
            if (table == 'node') {
              final row = db
                  .select(
                    'SELECT kind, url FROM node WHERE id = ? LIMIT 1;',
                    [id],
                  )
                  .firstOrNull;
              deletedNodeKind = row?['kind'] as String?;
              deletedNodeUrl = row?['url'] as String?;
            }
            db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
            if (table == 'server') {
              PendingRefs.clearForServer(db, id);
            } else if (table == 'node') {
              PendingRefs.clearForNode(db, id);
              if (deletedNodeKind == 'ssh') {
                afterStoreCommit(() {
                  if (ServerDependents.isNodeLive(id)) return;
                  if (getIt.isRegistered<SettingStore>()) {
                    unawaited(
                      forgetHostKeyFingerprints(
                        id,
                        stamp: force,
                        onlyIf: () => !ServerDependents.isNodeLive(id),
                      ),
                    );
                  }
                });
              } else if (deletedNodeKind == 'monitor') {
                final url = deletedNodeUrl;
                afterStoreCommit(() {
                  if (ServerDependents.isNodeLive(id)) return;
                  unawaited(
                    MonitorLoginDevices.dropForNode(id, oldEndpoint: url),
                  );
                });
              }
            }
          }
          synced.tombstone(id, at: at);
          appliedIds?.add(id);
          changed = true;
          continue;
        }

        final raw = backupData[id];
        if (raw is! Map) continue;
        final json = Map<String, dynamic>.from(raw);
        // A record written before ids existed carries none — the map key was
        // its name and that was the whole of its identity. Every `fromJson`
        // here requires an id, so such a record decoded to null and was
        // skipped, which took the entire store with it: the pass that re-points
        // a server at its key or its BMC account by name then had nothing to
        // point at, and the server lost the reference or was skipped outright.
        // `reconcile` is what turns the name back into this device's id.
        final idLess = json['id'] == null;
        if (idLess) json['id'] = id;
        final item = fromJson(json);
        if (item == null) continue;
        try {
          // By name only for a restore, or a record without an id: in a sync
          // another device's record of the same name is another record, as
          // the operation log has it (`SyncRecords`); taking it for this
          // one's overwrote it.
          final resolved = byName && (force || idLess) ? reconcile(item) : item;
          // Savepoint per record so a failure in a child-table write rolls
          // back the parent upsert and child DELETEs instead of leaving a
          // half-written row committed.
          runStoreTransaction(() {
            write(resolved);
            synced.stamp(idOf(resolved), at: at);
          });
          written.add(resolved);
          appliedIds?.add(idOf(resolved));
          changed = true;
        } on SqliteException catch (e) {
          // One record that cannot be written must not fail the restore: a
          // backup can name a server this device deleted, and refusing the
          // whole file over it would leave the user with neither copy.
          Loggers.app.warning('Restore skipped $table/$id', e);
        }
      }
      // Once every row exists, so a reference to one written later still lands.
      writeLinksBatch(written);
    });
    if (changed) {
      _clearCache();
      if (notify) {
        if (!_changes.isClosed) _changes.add(null);
        if (force && !_edits.isClosed) _edits.add(null);
      }
    }
    return changed;
  }

  /// Replaces everything with [items], for the v1 backup format, which carries
  /// no per-record timestamps and so can only be taken or left whole.
  ///
  /// Whole means whole: a write that fails takes the transaction with it. This
  /// used to log the record and carry on, but it had already deleted
  /// everything — so a backup whose records this schema cannot accept left the
  /// user with the rows gone and only some of the replacements written, and a
  /// warning in a log as the only sign. [merge] can afford to skip a record
  /// because it never removes what it is not replacing; this cannot.
  bool replaceAll(
    Iterable<T> items, {
    bool notify = true,
    bool fromSync = false,
  }) {
    runStoreTransaction(() {
      for (final id in keys()) {
        synced.tombstone(id);
      }
      db.execute('DELETE FROM $table;');
      onClearedInTransaction();
      final written = <T>[];
      for (final item in items) {
        final resolved = reconcile(item);
        write(resolved);
        written.add(resolved);
        synced.stamp(idOf(resolved));
      }
      // Once every row exists — see [writeLinks].
      writeLinksBatch(written);
    });
    if (notify) invalidate(fromSync: fromSync);
    return true;
  }

  /// Parses a store's `lastModKey` map using the exact integer-only rule
  /// applied by [merge], so backup planners and merges always agree on winners.
  static Map<String, int> parseTimestamps(Object? raw) {
    final decoded = raw is String ? _tryDecode(raw) : raw;
    if (decoded is! Map) return const {};
    return {
      for (final entry in decoded.entries)
        if (entry.value is int) '${entry.key}': entry.value as int,
    };
  }

  static Object? _tryDecode(String raw) {
    try {
      return json.decode(raw);
    } catch (_) {
      return null;
    }
  }

  /// The currently cached items, or `null` if the store has not been fetched
  /// since the last invalidation/drop.
  List<T>? get cached => _cache;

  void _clearCache() {
    _cache = null;
    _indexed = null;
    _byId = const {};
  }

  /// Drops the cache without announcing anything.
  ///
  /// For a reader that wants to re-read — a provider reloading after a
  /// restore. [invalidate] is for a writer, and telling every listener to
  /// re-read because one of them chose to would be a loop.
  void dropCache() => _clearCache();

  void invalidate({bool fromSync = false}) {
    _clearCache();
    if (!_changes.isClosed) _changes.add(null);
    if (!fromSync && !_edits.isClosed) _edits.add(null);
  }
}
