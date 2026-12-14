import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:sqlite3/sqlite3.dart';

/// Connection attempts, one row each.
///
/// A table rather than a K-V store because every question asked of it is a
/// range over one server's history, and answering those out of a K-V store took
/// a second store holding per-server lists of keys, plus the code to keep those
/// lists in step: rebuild, update-on-insert, prune-to-100 and expire-after-30-
/// days were four hand-written passes over the records. They are two `DELETE`
/// statements and an index here.
///
/// That second store was also the one thing in the app that was never
/// encrypted, because it was a Hive box opened without a cipher. Being a table
/// in the shared database, this is behind the same key as everything else.
class ConnectionStatsStore {
  ConnectionStatsStore();

  /// Kept per server, oldest dropped first.
  static const _maxRecordsPerServer = 100;

  /// Dropped regardless of the per-server count.
  static const _retention = Duration(days: 30);

  /// How many recent attempts a summary carries. The list card shows three of
  /// them and the detail dialog shows the rest, both off the same object.
  static const _recentPerServer = 20;

  Database get _db => SqliteDb.instance;

  /// Monotonic generation bumped when external deletes (e.g. `ON DELETE CASCADE`
  /// from `ServerStore`) remove `conn_stat` rows outside this store.
  static int _externalGeneration = 0;

  /// Invalidates cached recent attempts across all [ConnectionStatsStore]
  /// instances (for example after `ServerStore` deletes or replaces a server).
  static void invalidateCache() => _externalGeneration++;

  /// Cached newest attempts across all servers, keyed against the open [Database]
  /// instance, [SqliteStore.cacheGeneration] (rollbacks/global invalidation),
  /// and [_externalGeneration] (`ON DELETE CASCADE`).
  Database? _recentCacheDb;
  int _recentCacheSqliteGen = -1;
  int _recentCacheExtGen = -1;
  List<ConnectionStat>? _recentCache;
  Map<String, DateTime?>? _latestSuccessCache;
  static const _recentCacheCap = 20;

  bool _isRecentCacheValid(Database db) =>
      identical(_recentCacheDb, db) &&
      _recentCacheSqliteGen == SqliteStore.cacheGeneration &&
      _recentCacheExtGen == _externalGeneration &&
      _recentCache != null;

  bool _isLatestSuccessCacheValid(Database db) =>
      identical(_recentCacheDb, db) &&
      _recentCacheSqliteGen == SqliteStore.cacheGeneration &&
      _recentCacheExtGen == _externalGeneration &&
      _latestSuccessCache != null;

  void _invalidateRecentCache() {
    _recentCacheDb = null;
    _recentCacheSqliteGen = -1;
    _recentCacheExtGen = -1;
    _recentCache = null;
    _latestSuccessCache = null;
  }

  /// The table is created with the rest of the schema, so this is only the
  /// per-launch age sweep.
  ///
  /// It *writes*, which is why `Stores.init` only calls it once the stored
  /// schema version says this build may.
  void init() {
    _invalidateRecentCache();
    _expire();
  }

  /// Records one attempt, or does nothing if the server is gone.
  ///
  /// `server_id` is a foreign key now: a status refresh that lands after the
  /// user deleted the server has nothing to attach the record to, and the row
  /// would only ever have been orphaned statistics.
  void recordConnection(ConnectionStat stat) {
    final inserted = SqliteStore.transact(() {
      try {
        _insert(ShortId.generate(), stat);
      } on SqliteException catch (e) {
        if (e.extendedResultCode == 787 /* SQLITE_CONSTRAINT_FOREIGNKEY */ ) {
          return false;
        }
        rethrow;
      }
      _prune(stat.serverId);
      return true;
    });
    if (!inserted) return;
    final db = _db;
    if (_isRecentCacheValid(db)) {
      final list = List<ConnectionStat>.of(_recentCache!);
      // Keep newest-first order; usually inserted at index 0.
      var idx = 0;
      final ts = stat.timestamp.millisecondsSinceEpoch;
      while (idx < list.length &&
          list[idx].timestamp.millisecondsSinceEpoch > ts) {
        idx++;
      }
      list.insert(idx, stat);
      if (list.length > _recentCacheCap) {
        list.removeRange(_recentCacheCap, list.length);
      }
      _recentCache = list;
      if (stat.result == ConnectionResult.success &&
          _latestSuccessCache != null) {
        final prev = _latestSuccessCache![stat.serverId];
        if (prev == null || stat.timestamp.isAfter(prev)) {
          _latestSuccessCache![stat.serverId] = stat.timestamp;
        }
      }
    } else {
      _invalidateRecentCache();
    }
  }

  /// Every server's summary, in two queries.
  ///
  /// One `GROUP BY` to enumerate servers and then a full history read per
  /// server meant 21 queries and up to 2000 decoded records to draw 20 summary
  /// cards. The counters are an aggregate, and the only rows that reach the UI
  /// are the newest [_recentPerServer] per server — which a window function
  /// bounds in the database rather than after decoding everything.
  List<ServerConnectionStats> getAllServerStats() {
    const success = 'success';
    assert(ConnectionResult.success.name == success);

    final totals = _db.select(
      'SELECT server_id,'
      '  COUNT(*) AS total,'
      "  SUM(CASE WHEN result = '$success' THEN 1 ELSE 0 END) AS successes,"
      "  MAX(CASE WHEN result = '$success' THEN timestamp END) AS last_ok,"
      "  MAX(CASE WHEN result <> '$success' THEN timestamp END) AS last_bad "
      'FROM conn_stat GROUP BY server_id;',
    );
    if (totals.isEmpty) return const [];

    // Newest first within each server, so the first row of a group is also
    // where the current name comes from — a server can be renamed, and the
    // older rows keep whatever it was called at the time.
    final recentRows = _db.select(
      'SELECT * FROM ('
      '  SELECT *, ROW_NUMBER() OVER ('
      '    PARTITION BY server_id ORDER BY timestamp DESC'
      '  ) AS rn FROM conn_stat'
      ') WHERE rn <= ? ORDER BY server_id, timestamp DESC;',
      [_recentPerServer],
    );

    final recent = <String, List<ConnectionStat>>{};
    for (final row in recentRows) {
      (recent[row['server_id'] as String] ??= []).add(_fromRow(row));
    }

    final result = <ServerConnectionStats>[];
    for (final row in totals) {
      final serverId = row['server_id'] as String;
      final recentConnections = recent[serverId] ?? const <ConnectionStat>[];
      if (recentConnections.isEmpty) continue;

      final total = row['total'] as int;
      final successCount = (row['successes'] as num?)?.toInt() ?? 0;
      result.add(
        ServerConnectionStats(
          serverId: serverId,
          serverName: recentConnections.first.serverName,
          totalAttempts: total,
          successCount: successCount,
          failureCount: total - successCount,
          lastSuccessTime: _timeOf(row['last_ok']),
          lastFailureTime: _timeOf(row['last_bad']),
          recentConnections: recentConnections,
          successRate: total > 0 ? successCount / total : 0.0,
        ),
      );
    }
    return result;
  }

  /// The newest attempts across every server, newest first.
  ///
  /// What the home page's recent strip is made of: this table is the only
  /// thing in the app that records *when* something happened to a machine, so
  /// it is what "what has been going on" can honestly be answered with.
  ///
  /// Bounded by time as well as by count, because three records from a week
  /// ago under a heading saying the last day is worse than an empty strip.
  List<ConnectionStat> recent({
    int limit = 3,
    Duration within = const Duration(hours: 24),
  }) {
    final cutoffMs = DateTime.now().subtract(within).millisecondsSinceEpoch;
    if (limit <= _recentCacheCap) {
      final db = _db;
      var cached = _isRecentCacheValid(db) ? _recentCache : null;
      if (cached == null) {
        final rows = db.select(
          'SELECT * FROM conn_stat ORDER BY timestamp DESC LIMIT ?;',
          [_recentCacheCap],
        );
        cached = [for (final row in rows) _fromRow(row)];
        _recentCacheDb = db;
        _recentCacheSqliteGen = SqliteStore.cacheGeneration;
        _recentCacheExtGen = _externalGeneration;
        _recentCache = cached;
      }
      final out = <ConnectionStat>[];
      for (final stat in cached) {
        if (stat.timestamp.millisecondsSinceEpoch < cutoffMs) break;
        out.add(stat);
        if (out.length >= limit) break;
      }
      return out;
    }
    final rows = _db.select(
      'SELECT * FROM conn_stat WHERE timestamp >= ? '
      'ORDER BY timestamp DESC LIMIT ?;',
      [cutoffMs, limit],
    );
    return [for (final row in rows) _fromRow(row)];
  }

  /// Latest successful connection timestamp per server for [serverIds].
  ///
  /// Backed by the same generation-checked in-memory cache as [recent] so
  /// frequent overview rebuilds avoid synchronous SQLite reads.
  Map<String, DateTime> latestSuccessTimes(Iterable<String> serverIds) {
    final ids = serverIds.toSet();
    if (ids.isEmpty) return const {};
    final db = _db;
    if (!_isLatestSuccessCacheValid(db)) {
      _recentCacheDb = db;
      _recentCacheSqliteGen = SqliteStore.cacheGeneration;
      _recentCacheExtGen = _externalGeneration;
      _latestSuccessCache = <String, DateTime?>{};
    }
    final cache = _latestSuccessCache!;
    final missing = [
      for (final id in ids)
        if (!cache.containsKey(id)) id,
    ];
    if (missing.isNotEmpty) {
      for (final id in missing) {
        cache[id] = null;
      }
      final placeholders = List.filled(missing.length, '?').join(', ');
      final rows = db.select(
        'SELECT server_id, MAX(timestamp) AS last_ok '
        'FROM conn_stat '
        "WHERE result = '${ConnectionResult.success.name}' "
        'AND server_id IN ($placeholders) '
        'GROUP BY server_id;',
        missing,
      );
      for (final row in rows) {
        cache[row['server_id'] as String] = _timeOf(row['last_ok']);
      }
    }
    return {
      for (final id in ids) id: ?cache[id],
    };
  }

  static DateTime? _timeOf(Object? millis) =>
      millis is int ? DateTime.fromMillisecondsSinceEpoch(millis) : null;

  void clearAll() {
    _db.execute('DELETE FROM conn_stat;');
    _invalidateRecentCache();
  }

  void clearServerStats(String serverId) {
    _db.execute('DELETE FROM conn_stat WHERE server_id = ?;', [serverId]);
    _invalidateRecentCache();
  }

  /// Drops everything past the per-server cap.
  ///
  /// Served by `idx_conn_stat_server_ts`, and bounded by one server's rows.
  /// Cheap enough to run on every insert, which is how the cap stays exact.
  void _prune(String serverId) {
    _db.execute(
      'DELETE FROM conn_stat WHERE server_id = ? AND id NOT IN ('
      '  SELECT id FROM conn_stat WHERE server_id = ? '
      '  ORDER BY timestamp DESC LIMIT ?'
      ');',
      [serverId, serverId, _maxRecordsPerServer],
    );
  }

  /// Drops everything past the age bound.
  ///
  /// At [init], not on every insert. Recording a connection happens on every
  /// attempt against every server — the status page refreshes on a timer — and
  /// the common case is that nothing has expired, so paying for it each time
  /// bought nothing. The bound is about not keeping a month-old record for
  /// ever, which a sweep per launch satisfies.
  void _expire() {
    _db.execute('DELETE FROM conn_stat WHERE timestamp < ?;', [
      DateTime.now().subtract(_retention).millisecondsSinceEpoch,
    ]);
  }

  /// The id is generated rather than `<serverId>_<millis>`, which two attempts
  /// in the same millisecond shared — the second overwrote the first, and the
  /// counters are computed from these rows.
  void _insert(String id, ConnectionStat stat) {
    _db.execute(
      'INSERT INTO conn_stat '
      '(id, server_id, server_name, timestamp, result, error_message, duration_ms) '
      'VALUES (?, ?, ?, ?, ?, ?, ?);',
      [
        id,
        stat.serverId,
        stat.serverName,
        stat.timestamp.millisecondsSinceEpoch,
        stat.result.name,
        stat.errorMessage,
        stat.durationMs,
      ],
    );
  }

  static ConnectionStat _fromRow(Row row) => ConnectionStat(
    serverId: row['server_id'] as String,
    serverName: row['server_name'] as String,
    timestamp: DateTime.fromMillisecondsSinceEpoch(row['timestamp'] as int),
    result: ConnectionResult.values.firstWhere(
      (e) => e.name == row['result'],
      orElse: () => ConnectionResult.unknownError,
    ),
    errorMessage: row['error_message'] as String? ?? '',
    durationMs: row['duration_ms'] as int,
  );
}
