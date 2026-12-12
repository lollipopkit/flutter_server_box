import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:sqlite3/sqlite3.dart';

/// Shared and server-owned credentials (`credential`, `credential_key`,
/// `credential_identity_file`) (#2107).
class CredentialStore extends EntityStore<Credential> {
  CredentialStore();

  @override
  String get table => 'credential';

  @override
  bool get hasHeldColumn => true;

  @override
  String idOf(Credential item) => item.id;

  @override
  String? nameOf(Credential item) => item.name;

  @override
  List<Credential> readAll() {
    final rows = db.select(
      'SELECT c.id, c.kind, c.name, c.owner_server_id, c.user, c.pwd, '
      'c.identity_agent, c.forward_agent '
      'FROM credential c '
      'LEFT JOIN server s ON s.id = c.owner_server_id '
      'WHERE c.held = 0 AND (s.id IS NULL OR s.held = 0);',
    );
    if (rows.isEmpty) return const [];

    final keys = _group('SELECT credential_id, key_id FROM credential_key ORDER BY ord;', 'key_id');
    final files = _group(
      'SELECT credential_id, path FROM credential_identity_file ORDER BY ord;',
      'path',
    );

    return [
      for (final row in rows)
        _fromRow(
          row,
          keyIds: keys[row['id']] ?? const [],
          identityFiles: files[row['id']] ?? const [],
        ),
    ];
  }

  /// Reads active (non-held) credentials matching [ids] directly from SQLite,
  /// bypassing the store cache so open transactions see uncommitted writes
  /// without scanning unrelated rows.
  Map<String, Credential> readByIds(Iterable<String> ids) {
    final idList = ids.toSet().toList();
    if (idList.isEmpty) return const {};
    final placeholders = List.filled(idList.length, '?').join(', ');
    final rows = db.select(
      'SELECT c.id, c.kind, c.name, c.owner_server_id, c.user, c.pwd, '
      'c.identity_agent, c.forward_agent '
      'FROM credential c '
      'LEFT JOIN server s ON s.id = c.owner_server_id '
      'WHERE c.id IN ($placeholders) AND c.held = 0 '
      '  AND (s.id IS NULL OR s.held = 0);',
      idList,
    );
    if (rows.isEmpty) return const {};
    final keys = _groupWhere(
      'SELECT credential_id, key_id FROM credential_key '
      'WHERE credential_id IN ($placeholders) ORDER BY ord;',
      idList,
      'key_id',
    );
    final files = _groupWhere(
      'SELECT credential_id, path FROM credential_identity_file '
      'WHERE credential_id IN ($placeholders) ORDER BY ord;',
      idList,
      'path',
    );
    return {
      for (final row in rows)
        row['id'] as String: _fromRow(
          row,
          keyIds: keys[row['id']] ?? const [],
          identityFiles: files[row['id']] ?? const [],
        ),
    };
  }

  /// Reads all shared (named, non-owned, non-held) credentials, optionally
  /// filtered by [kind].
  List<Credential> fetchShared({CredentialKind? kind}) => [
    for (final c in fetch())
      if (c.isShared && (kind == null || c.kind == kind)) c,
  ];

  /// Reads all owned credentials belonging to [serverId].
  List<Credential> fetchOwnedBy(String serverId) => [
    for (final c in fetch())
      if (c.ownerServerId == serverId) c,
  ];

  Map<String, List<String>> _group(String sql, String col) =>
      _groupWhere(sql, const [], col);

  Map<String, List<String>> _groupWhere(
    String sql,
    List<Object?> args,
    String col,
  ) {
    final out = <String, List<String>>{};
    for (final row in db.select(sql, args)) {
      (out[row['credential_id'] as String] ??= []).add(row[col] as String);
    }
    return out;
  }

  static Credential _fromRow(
    Row row, {
    required List<String> keyIds,
    required List<String> identityFiles,
  }) {
    final id = row['id'] as String;
    final kind = CredentialKind.tryFromName(row['kind']);
    final name = row['name'] as String?;
    final ownerServerId = row['owner_server_id'] as String?;
    return switch (kind) {
      CredentialKind.ssh => SshCredential(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        user: row['user'] as String? ?? 'root',
        pwd: row['pwd'] as String?,
        keyIds: List.unmodifiable(keyIds),
        identityFiles: List.unmodifiable(identityFiles),
        identityAgent: row['identity_agent'] as String?,
        forwardAgent: (row['forward_agent'] as int? ?? 0) == 1,
      ),
      CredentialKind.monitor => MonitorCredential(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        pwd: row['pwd'] as String?,
      ),
      CredentialKind.proxy => ProxyCredential(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        user: row['user'] as String?,
        pwd: row['pwd'] as String?,
      ),
      null => throw StateError('Unknown credential kind: ${row['kind']}'),
    };
  }

  @override
  void write(Credential item) {
    final String? user;
    final String? pwd;
    final String? identityAgent;
    final bool forwardAgent;
    final List<String> identityFiles;

    switch (item) {
      case SshCredential():
        user = item.user;
        pwd = item.pwd;
        identityAgent = item.identityAgent;
        forwardAgent = item.forwardAgent;
        identityFiles = item.identityFiles;
      case MonitorCredential():
        user = null;
        pwd = item.pwd;
        identityAgent = null;
        forwardAgent = false;
        identityFiles = const [];
      case ProxyCredential():
        user = item.user;
        pwd = item.pwd;
        identityAgent = null;
        forwardAgent = false;
        identityFiles = const [];
    }

    upsert(
      const [
        'id',
        'kind',
        'name',
        'owner_server_id',
        'held',
        'user',
        'pwd',
        'identity_agent',
        'forward_agent',
      ],
      [
        item.id,
        item.kind.name,
        item.name,
        item.ownerServerId,
        0,
        user,
        pwd,
        identityAgent,
        forwardAgent ? 1 : 0,
      ],
    );

    db.execute('DELETE FROM credential_identity_file WHERE credential_id = ?;', [
      item.id,
    ]);
    var ord = 0;
    for (final path in identityFiles) {
      if (path.isEmpty) continue;
      db.execute('INSERT INTO credential_identity_file VALUES (?, ?, ?);', [
        item.id,
        ord++,
        path,
      ]);
    }
  }

  @override
  void writeLinks(Credential item, {bool strict = false}) {
    db.execute('DELETE FROM credential_key WHERE credential_id = ?;', [item.id]);
    if (item is! SshCredential || item.keyIds.isEmpty) return;

    final List<String> keyIds;
    if (strict) {
      keyIds = item.keyIds;
    } else {
      final enforceFk =
          (db.select('PRAGMA foreign_keys;').firstOrNull?['foreign_keys']
                  as int? ??
              0) !=
          0;
      keyIds = [
        for (final keyId in item.keyIds)
          if (!enforceFk ||
              db.select('SELECT 1 FROM private_key WHERE id = ?;', [
                keyId,
              ]).isNotEmpty)
            keyId,
      ];
    }

    var ord = 0;
    for (final keyId in keyIds) {
      db.execute('INSERT INTO credential_key VALUES (?, ?, ?);', [
        item.id,
        ord++,
        keyId,
      ]);
    }
  }

  /// Active (non-held) node IDs directly referencing [credId].
  Set<String> referencingNodeIds(String credId) => {
    for (final row in db.select(
      'SELECT n.id FROM node n '
      'LEFT JOIN server s ON s.id = n.owner_server_id '
      'WHERE n.credential_id = ? AND n.held = 0 '
      '  AND (s.id IS NULL OR s.held = 0);',
      [credId],
    ))
      row['id'] as String,
  };

  /// Server IDs that have at least one route traversing a node backed by [credId].
  Set<String> dependantsOf(String credId) {
    final directNodes = referencingNodeIds(credId);
    if (directNodes.isEmpty) return const {};
    return _serversDependingOnNodes(db, directNodes);
  }

  /// Structured dependency impact for deleting or editing [credId].
  ({Set<String> referencingNodeIds, Set<String> affectedServerIds})
  deleteImpact(String credId) {
    final nodes = referencingNodeIds(credId);
    final servers = nodes.isEmpty
        ? const <String>{}
        : _serversDependingOnNodes(db, nodes);
    return (referencingNodeIds: nodes, affectedServerIds: servers);
  }

  /// How many active (non-held) nodes reference [credId].
  int nodesUsing(String credId) =>
      db.select(
            'SELECT COUNT(*) AS n FROM node n '
            'LEFT JOIN server s ON s.id = n.owner_server_id '
            'WHERE n.credential_id = ? AND n.held = 0 '
            '  AND (s.id IS NULL OR s.held = 0);',
            [credId],
          ).single['n']
          as int;

  @override
  void deleteById(String id, {bool notify = true}) {
    final existing = fetchOneRaw(id);
    if (existing != null && existing.isShared) {
      final impact = deleteImpact(id);
      if (impact.referencingNodeIds.isNotEmpty ||
          impact.affectedServerIds.isNotEmpty) {
        throw SharedObjectInUseException(
          objectId: id,
          affectedServerIds: impact.affectedServerIds,
          referencingNodeIds: impact.referencingNodeIds,
        );
      }
    }
    runStoreTransaction(() {
      final at = SyncClock.now();
      if (HeldRows.isReferenced(db, table, id)) {
        HeldRows.markHeld(db, table, id);
      } else {
        db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      }
      PendingRefs.clearPendingCredential(db, id);
      synced.tombstone(id, at: at);
    });
    if (notify) invalidate();
  }

  /// Promotes an owned credential to a shared one in place, keeping its [id].
  Credential promoteToShared(String credId, {String? name}) {
    late Credential promoted;
    runStoreTransaction(() {
      final cred = fetchOneRaw(credId);
      if (cred == null) {
        throw StateError('Credential not found: $credId');
      }
      if (cred.isShared) {
        promoted = cred;
        return;
      }
      final desired = (name ?? cred.derivedLabel).trim();
      final unique = _uniqueSharedName(
        cred.kind,
        desired.isEmpty ? cred.derivedLabel : desired,
      );
      promoted = cred.withOwnership(name: unique, ownerServerId: null);
      write(promoted);
      writeLinks(promoted, strict: true);
      synced.stamp(credId);
    });
    invalidate();
    return promoted;
  }

  String _uniqueSharedName(CredentialKind kind, String base) {
    bool taken(String candidate) => db.select(
      'SELECT 1 FROM credential WHERE kind = ? AND name = ? AND held = 0;',
      [kind.name, candidate],
    ).isNotEmpty;
    if (!taken(base)) return base;
    for (var n = 2; ; n++) {
      final candidate = '$base ($n)';
      if (!taken(candidate)) return candidate;
    }
  }

  @override
  void onClearedInTransaction() {
    PendingRefs.allPendingCredentials(db).keys.forEach(
      (id) => PendingRefs.clearPendingCredential(db, id),
    );
  }

  @override
  Map<String, dynamic> toJson(Credential item) => item.toJson();

  @override
  Credential decodeJson(Map<String, dynamic> json) => Credential.fromJson(json);
}

Set<String> _serversDependingOnNodes(Database db, Set<String> seedNodeIds) {
  final closure = <String>{...seedNodeIds};
  var frontier = <String>{...seedNodeIds};
  while (frontier.isNotEmpty) {
    final next = <String>{};
    for (final nid in frontier) {
      for (final row in db.select(
        'SELECT n.id FROM node n '
        'LEFT JOIN server s ON s.id = n.owner_server_id '
        'WHERE n.via = ? AND n.held = 0 AND (s.id IS NULL OR s.held = 0);',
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
