import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:sqlite3/sqlite3.dart';

/// Private keys, as rows in `private_key`.
///
/// `id` is generated and `name` is what the user typed. They were the same
/// value until the tables landed, which is why renaming a key detached every
/// server pointing at it — `Spi.ssh.keyId` held the name.
class PrivateKeyStore extends EntityStore<PrivateKeyInfo> {
  PrivateKeyStore();

  @override
  String get table => 'private_key';

  @override
  String idOf(PrivateKeyInfo item) => item.id;

  @override
  List<PrivateKeyInfo> readAll() => db
      .select('SELECT id, name, key, comment FROM private_key ORDER BY name;')
      .map(_fromRow)
      .toList();

  static PrivateKeyInfo _fromRow(Row row) => PrivateKeyInfo(
    id: row['id'] as String,
    name: row['name'] as String,
    key: row['key'] as String,
    comment: row['comment'] as String?,
  );

  @override
  void write(PrivateKeyInfo item) => upsert(
    const ['id', 'name', 'key', 'comment'],
    [item.id, item.name, item.key, item.comment],
  );

  @override
  String? nameOf(PrivateKeyInfo item) => item.name;

  @override
  Map<String, dynamic> toJson(PrivateKeyInfo item) => item.toJson();

  @override
  PrivateKeyInfo decodeJson(Map<String, dynamic> json) =>
      PrivateKeyInfo.fromJson(json);

  /// A key from a backup written before ids existed carries its name as its
  /// id; keeping the one already here is what makes restoring twice a no-op.
  @override
  PrivateKeyInfo reconcile(PrivateKeyInfo incoming) {
    if (fetchOneRaw(incoming.id) != null) return incoming;
    final existing = fetchByName(incoming.name);
    return existing == null ? incoming : incoming.copyWith(id: existing.id);
  }

  /// Active (non-held) credentials and servers referencing private key [keyId].
  ({
    Set<String> credentialIds,
    Set<String> sharedCredentialIds,
    Set<String> affectedServerIds,
  })
  dependantsOf(String keyId) {
    final rows = db.select(
      'SELECT c.id, c.name, c.owner_server_id '
      'FROM credential_key ck '
      'JOIN credential c ON c.id = ck.credential_id '
      'LEFT JOIN server s ON s.id = c.owner_server_id '
      'WHERE ck.key_id = ? AND c.held = 0 AND (s.id IS NULL OR s.held = 0);',
      [keyId],
    );
    if (rows.isEmpty) {
      return (
        credentialIds: const {},
        sharedCredentialIds: const {},
        affectedServerIds: const {},
      );
    }
    final credIds = <String>{};
    final sharedCredIds = <String>{};
    final servers = <String>{};
    final credStore = getIt.isRegistered<CredentialStore>()
        ? getIt<CredentialStore>()
        : null;
    for (final row in rows) {
      final cid = row['id'] as String;
      credIds.add(cid);
      if (row['name'] != null) sharedCredIds.add(cid);
      if (credStore != null) {
        servers.addAll(credStore.dependantsOf(cid));
      } else if (row['owner_server_id'] case final sid?) {
        servers.add(sid as String);
      }
    }
    return (
      credentialIds: credIds,
      sharedCredentialIds: sharedCredIds,
      affectedServerIds: servers,
    );
  }

  @override
  void deleteById(String id, {bool notify = true}) {
    final affectedCredIds = db
        .select(
          'SELECT DISTINCT ck.credential_id FROM credential_key ck '
          'JOIN credential c ON c.id = ck.credential_id '
          'LEFT JOIN server s ON s.id = c.owner_server_id '
          'WHERE ck.key_id = ? AND c.held = 0 AND (s.id IS NULL OR s.held = 0);',
          [id],
        )
        .map((r) => r['credential_id'] as String)
        .toList();
    runStoreTransaction(() {
      final at = SyncClock.now();
      final credSync = SyncedTable('credential');
      db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      synced.tombstone(id, at: at);
      // ON DELETE CASCADE removes `credential_key` rows silently; stamp each
      // affected credential so peer devices receive the updated key list.
      for (final cid in affectedCredIds) {
        credSync.stamp(cid, at: at);
      }
    });
    if (getIt.isRegistered<CredentialStore>()) {
      getIt<CredentialStore>().invalidate();
    }
    if (getIt.isRegistered<ServerStore>()) {
      getIt<ServerStore>().invalidate();
    }
    if (notify) invalidate();
  }
}
