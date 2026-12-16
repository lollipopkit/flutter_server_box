import 'package:server_box/data/store/entity_store.dart';
import 'package:sqlite3/sqlite3.dart';

/// The synced records that name one server, read before it goes.
final class ServerDependents {
  ServerDependents.of(Database db, String serverId)
    : portForwards = _ids(
        db,
        'SELECT id FROM port_forward WHERE server_id = ?;',
        serverId,
      ),
      remoteDesktops = _ids(
        db,
        'SELECT id FROM remote_desktop_profile WHERE server_id = ?;',
        serverId,
      ),
      snippets = _ids(
        db,
        'SELECT snippet_id AS id FROM snippet_auto_run_on WHERE server_id = ?;',
        serverId,
      ),
      bmcTargets = [
        for (final row in db.select(
          'SELECT id, updated_at FROM bmc_target WHERE server_id = ?;',
          [serverId],
        ))
          (id: row['id'] as String, updatedAt: (row['updated_at'] as int?) ?? 0),
      ];

  /// Deleted with the server (`ON DELETE CASCADE`).
  final List<String> portForwards;
  final List<String> remoteDesktops;

  /// Lose the server from their auto-run list.
  final List<String> snippets;

  /// Lose their link to the server.
  final List<({String id, int updatedAt})> bmcTargets;

  /// Records the server's deletion on each, for both syncs: a tombstone for
  /// what goes with it, a stamp for what loses a reference to it. Without
  /// the tombstones a peer still holding a forward or a profile reads its
  /// absence as an addition and puts it back.
  ///
  /// [at]: the deletion's time, the clock's when null. [keepNewerBmc]: a BMC
  /// target edited after [at] keeps its own stamp (a merge, where the
  /// deletion is another device's and may be older than an edit here).
  void recordDeletion({int? at, bool keepNewerBmc = false}) {
    const forwards = SyncedTable('port_forward');
    for (final id in portForwards) {
      forwards.tombstone(id, at: at);
    }
    const profiles = SyncedTable('remote_desktop_profile');
    for (final id in remoteDesktops) {
      profiles.tombstone(id, at: at);
    }
    const snippetSync = SyncedTable('snippet');
    for (final id in snippets) {
      snippetSync.stamp(id, at: at);
    }
    const bmcSync = SyncedTable('bmc_target');
    for (final bmc in bmcTargets) {
      final newer = keepNewerBmc && at != null && bmc.updatedAt > at;
      bmcSync.stamp(bmc.id, at: newer ? bmc.updatedAt : at);
    }
  }

  static List<String> _ids(Database db, String sql, String serverId) => db
      .select(sql, [serverId])
      .map((row) => row['id'] as String)
      .toSet()
      .toList();
}
