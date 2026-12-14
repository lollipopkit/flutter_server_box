import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/store/schema.dart';

/// Adds `node.alias` (`SshNode.alias`): null for every existing row, so `%n`
/// continues to fall back to the owning server's name until an SSH config
/// import stores an explicit alias (#2145).
///
/// Written by hand: Drift creates tables only for a new database.
/// `m053_node_alias_test.dart` checks the two agree.
class NodeAliasMigration extends SchemaMigration {
  const NodeAliasMigration();

  @override
  int get from => 53;

  @override
  bool get olderBuildsRead => true;

  @override
  Future<void> apply() async {
    final db = SqliteDb.instance;
    final columns = db
        .select('PRAGMA table_info(node);')
        .map((row) => row['name'] as String)
        .toSet();
    // Guarded: the version is recorded only once every statement has run.
    if (columns.contains('alias')) return;
    db.execute('ALTER TABLE node ADD COLUMN alias TEXT;');
  }
}
