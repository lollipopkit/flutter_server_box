import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/store/migrations/m034_identity_files.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:sqlite3/sqlite3.dart';

/// Moves the entities out of `kv` and into tables with columns.
///
/// Everything below is one transaction. A migration that stops half way is
/// worse than one that has not started: the records exist in two shapes at
/// once and nothing can tell which is authoritative.
///
/// The tables themselves are not created here — the schema is created when the
/// database is opened, so this step only ever reads `kv` and inserts. That is
/// also why it can stay inside one synchronous transaction: creating the schema
/// means opening Drift over the connection, which is asynchronous, and a
/// synchronous transaction block cannot await it.
///
/// Four things it does beyond copying:
///
/// - **Gives snippets and private keys real ids.** Both were keyed by a name
///   the user typed — a private key's `id` *was* its name — so `Spi.ssh.keyId`
///   pointed at a name, and renaming a key silently detached every server
///   using it. New ids are generated here and the references rewritten.
/// - **Gives a server with no id one.** A record from before 1155 was stored
///   under `user@ip:port` with an empty `id` field, which the app fixed up at
///   every launch afterwards. There is nowhere to keep an empty primary key,
///   so it happens here instead, once, with every reference rewritten.
/// - **Recovers an `IdentityFile` path out of `keyId`.** `~/.ssh/config` import
///   used to write a path into the field that names a private key. Mapping the
///   old key ids would turn that into a null and lose it, so a value naming no
///   key that looks like a path lands in `ssh_key_path`, which is what it meant.
/// - **Drops rows that point at nothing.** Every child table has a foreign key
///   now, and the old `delServer` cleaned up by hand and missed cases, so an
///   upgrading install has statistics and container hosts for servers deleted
///   long ago. They cannot be inserted and are not worth keeping.
class KvToTablesMigration extends SchemaMigration {
  const KvToTablesMigration();

  static const _serverAliasStore = 'm004_server_alias';

  @override
  int get from => 4;

  Database get _db => SqliteDb.instance;

  /// The `kv` stores this consumes. Left behind they would be a second copy
  /// that nothing reads and a backup would still carry.
  static const _consumed = [
    'server',
    'key',
    'snippet',
    'port_forward',
    'docker',
    'conn_stat',
    'agent_conversation',
  ];

  @override
  Future<void> apply() async {
    SqliteStore.transact(() {
      final keyIds = _migratePrivateKeys();
      final serverIds = _migrateServers(keyIds);
      _migrateKnownHosts(serverIds);
      final snippetNames = _migrateSnippets(serverIds);
      _migratePortForwards(serverIds);
      _migrateContainer(serverIds);
      _migrateConnStats(serverIds);
      // `agent_conversation` is not carried over: the Agent's chats moved to
      // fl_pi_llm, whose sessions are another shape, and the old ones are
      // dropped with the rest of this store's rows below — see m031.
      _rewriteOrder('serverOrder', (entry) => serverIds[entry]);
      // Occurrence by occurrence: two snippets could share a stored name, and
      // only one of them keeps it. A plain map would send both order entries
      // to whichever was de-duplicated last.
      _rewriteOrder('snippetOrder', (entry) {
        final queue = snippetNames[entry];
        return queue == null || queue.isEmpty ? null : queue.removeAt(0);
      });

      for (final store in _consumed) {
        _db.execute('DELETE FROM kv WHERE store = ?;', [store]);
      }
    });
  }

  /// Every row of one `kv` store, decoded, with the timestamp it was written.
  ///
  /// `updated_at` is carried across rather than stamped as now: an incremental
  /// sync reads it, and calling every record "changed today" would make the
  /// first sync after upgrading upload everything.
  List<({String key, Map<String, dynamic> value, int updatedAt})> _rows(
    String store,
  ) {
    final out = <({String key, Map<String, dynamic> value, int updatedAt})>[];
    for (final row in _raw(store)) {
      if (row.value is! Map) continue;
      out.add((
        key: row.key,
        value: Map<String, dynamic>.from(row.value as Map),
        updatedAt: row.updatedAt,
      ));
    }
    return out;
  }

  /// The same, without requiring the value to be an object: the agent box held
  /// a bare string under half of its keys.
  List<({String key, Object? value, int updatedAt})> _raw(String store) {
    final out = <({String key, Object? value, int updatedAt})>[];
    for (final row in _db.select(
      'SELECT key, value, updated_at FROM kv WHERE store = ?;',
      [store],
    )) {
      final key = row['key'] as String;
      if (key.startsWith(StoreDefaults.prefixKey)) continue;
      try {
        out.add((
          key: key,
          value: json.decode(row['value'] as String),
          updatedAt: row['updated_at'] as int? ?? 0,
        ));
      } catch (e) {
        Loggers.app.warning('m004: skipping unreadable $store/$key', e);
      }
    }
    return out;
  }

  static int _bool(Object? v, {bool fallback = false}) =>
      (v is bool ? v : fallback) ? 1 : 0;

  /// The migrated key that an old name-as-id refers to.
  ///
  /// [keyIds] only covers the keys *this* pass migrated, and a pass that
  /// migrates none is normal rather than exceptional: `HiveImport` can land
  /// the `key` box on one launch and the `server` box on the next — a box
  /// fails to open while the device is still locked — and the first pass
  /// consumed and deleted the `key` rows it converted. Servers therefore
  /// arrive at a pass whose map is empty, and resolving through that map alone
  /// wrote every key-authenticated server's reference away as null, with a
  /// debug log as the only sign and no second chance at it.
  ///
  /// The row is still here, under the name it had — which is what the old id
  /// was, and which `_migratePrivateKeys` keeps unrenamed for exactly the
  /// first key under it, the one it hands out the reference for.
  String? _resolveKeyId(Map<String, String> keyIds, String? oldKeyId) {
    if (oldKeyId == null) return null;
    final migrated = keyIds[oldKeyId];
    if (migrated != null) return migrated;
    final rows = _db.select('SELECT id FROM private_key WHERE name = ?;', [
      oldKeyId,
    ]);
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  /// Old name-as-id -> new generated id.
  Map<String, String> _migratePrivateKeys() {
    final ids = <String, String>{};
    final names = <String>{};
    for (final row in _rows('key')) {
      try {
        final storedId = row.value['id'];
        if (storedId != null && storedId is! String) {
          throw const FormatException('private-key id is not a string');
        }
        final oldId = (storedId as String?) ?? row.key;
        // `private_key` is what the released model's `toJson` called it.
        final rawKey = row.value['private_key'] ?? row.value['key'];
        if (rawKey == null) continue;
        if (rawKey is! String) {
          throw const FormatException('private-key payload is not a string');
        }

        // The old key was the name, and nothing enforced that it was unique
        // across the two places one could be created.
        var name = oldId;
        for (var n = 2; !names.add(name); n++) {
          name = '$oldId ($n)';
        }

        final id = ShortId.generate();
        // The first row under a name wins the reference, and it is also the one
        // that keeps the name unrenamed above — so a server that pointed at `X`
        // ends up on the key still called `X`.
        ids.putIfAbsent(oldId, () => id);
        _db.execute(
          'INSERT INTO private_key (id, name, key, updated_at) '
          'VALUES (?, ?, ?, ?);',
          [id, name, rawKey, row.updatedAt],
        );
      } catch (e, s) {
        Loggers.app.warning(
          'm004: malformed private key "${row.key}" was skipped',
          e,
          s,
        );
      }
    }
    return ids;
  }

  /// Every way a server could be referred to before -> the id it has now.
  ///
  /// Two entries per server where the two differ: the `kv` key it was stored
  /// under, and the `id` field inside the record. They are the same for
  /// everything written since 1155, and for anything older the field is empty
  /// and the key is `user@ip:port` — which other records point at.
  Map<String, String> _migrateServers(Map<String, String> keyIds) {
    // A later retry may contain only a child box: earlier boxes have already
    // been consumed into tables. Keep those server ids resolvable so retried
    // children are not dropped as references to missing servers.
    final existingIds = {
      for (final row in _db.select('SELECT id FROM server;'))
        row['id'] as String,
    };
    final ids = <String, String>{for (final id in existingIds) id: id};
    for (final row in _db.select('SELECT key, value FROM kv WHERE store = ?;', [
      _serverAliasStore,
    ])) {
      try {
        final id = json.decode(row['value'] as String);
        if (id is String && existingIds.contains(id)) {
          ids[row['key'] as String] = id;
        }
      } catch (e) {
        Loggers.app.warning('m004: unreadable server id alias was skipped', e);
      }
    }
    final usedIds = ids.values.toSet();
    final jumps = <String, List<String>>{};
    final v53Pending = <String, _V53HiveServer>{};

    for (final row in _rows('server')) {
      try {
        final migrated = SqliteStore.transact(
          () => _migrateServerRow(row, keyIds, usedIds),
        );
        if (migrated == null) continue;

        usedIds.add(migrated.id);
        ids[row.key] = migrated.id;
        _db.execute(
          'INSERT OR REPLACE INTO kv (store, key, value, updated_at) '
          'VALUES (?, ?, ?, ?);',
          [_serverAliasStore, row.key, json.encode(migrated.id), row.updatedAt],
        );
        final stored = migrated.storedId;
        if (stored != null && stored.isNotEmpty) {
          // An embedded id is ambiguous when legacy data duplicated it. Keep
          // references stable on the first row, while the row's kv key still
          // resolves to the distinct id assigned to that exact record.
          ids.putIfAbsent(stored, () => migrated.id);
          _db.execute(
            'INSERT OR IGNORE INTO kv (store, key, value, updated_at) '
            'VALUES (?, ?, ?, ?);',
            [
              _serverAliasStore,
              stored,
              json.encode(migrated.id),
              row.updatedAt,
            ],
          );
        }
        if (migrated.jumps.isNotEmpty) {
          jumps[migrated.id] = migrated.jumps;
        }
        if (migrated.v53 case final pending?) {
          v53Pending[migrated.id] = pending;
        }
      } catch (e, s) {
        Loggers.app.warning(
          'm004: malformed server "${row.key}" was skipped',
          e,
          s,
        );
      }
    }

    if (v53Pending.isNotEmpty) {
      _writeV53Routes(v53Pending, jumps, ids);
    } else {
      jumps.forEach((serverId, targets) {
        var ord = 0;
        for (final target in targets) {
          // A jump host that no longer exists is a dead reference the old shape
          // could hold and this one cannot.
          final resolved = ids[target];
          if (resolved == null) {
            Loggers.app.warning(
              'm004: server "$serverId" jumps via "$target", which does not '
              'exist; dropped',
            );
            continue;
          }
          _db.execute('INSERT INTO server_jump VALUES (?, ?, ?);', [
            serverId,
            ord++,
            resolved,
          ]);
        }
      });
    }

    return ids;
  }

  void _writeV53Routes(
    Map<String, _V53HiveServer> pending,
    Map<String, List<String>> rawJumps,
    Map<String, String> ids,
  ) {
    final resolvedJumps = <String, List<String>>{};
    rawJumps.forEach((serverId, targets) {
      final list = <String>[];
      for (final target in targets) {
        final resolved = ids[target];
        if (resolved == null) {
          Loggers.app.warning(
            'm004: server "$serverId" jumps via "$target", which does not '
            'exist; dropped',
          );
          continue;
        }
        if (!list.contains(resolved)) list.add(resolved);
      }
      if (list.isNotEmpty) resolvedJumps[serverId] = list;
    });

    // Topological order so jump hosts have their SSH nodes written first.
    final ordered = <String>[];
    final state = <String, int>{};
    void visit(String id) {
      final st = state[id];
      if (st == 1 || st == 2) return;
      state[id] = 1;
      for (final dep in resolvedJumps[id] ?? const <String>[]) {
        if (pending.containsKey(dep)) visit(dep);
      }
      state[id] = 2;
      ordered.add(id);
    }

    for (final id in pending.keys) {
      visit(id);
    }

    List<String> resolveJumpNodes(String jumpServerId) {
      final rows = _db.select(
        'SELECT sr.node_id, sr.enabled FROM server_route sr '
        'JOIN node n ON n.id = sr.node_id '
        "WHERE sr.server_id = ? AND n.kind = 'ssh' "
        'ORDER BY sr.ord;',
        [jumpServerId],
      );
      final enabled = [
        for (final row in rows)
          if ((row['enabled'] as int? ?? 1) == 1) row['node_id'] as String,
      ];
      if (enabled.isNotEmpty) return enabled;
      return rows.isEmpty ? const [] : [rows.first['node_id'] as String];
    }

    for (final serverId in ordered) {
      final entry = pending[serverId]!;
      final jIds = resolvedJumps[serverId];
      final spi = entry.spi.copyWith(
        ssh: entry.spi.ssh == null || jIds == null
            ? entry.spi.ssh
            : entry.spi.ssh!.copyWith(jumpIds: () => jIds),
      );
      final lifted = LegacySpi.lift(
        spi,
        resolveJumpNodes: resolveJumpNodes,
        proxyExists: (_) => false,
        tailscaleAccountName: (_) => null,
      );

      for (final cred in lifted.credentials) {
        final String? user;
        final String? pwd;
        final String? identityAgent;
        final bool forwardAgent;
        final List<String> keyIds;
        final List<String> identityFiles;
        switch (cred) {
          case route.SshCredential():
            user = cred.user;
            pwd = cred.pwd;
            identityAgent = cred.identityAgent;
            forwardAgent = cred.forwardAgent;
            keyIds = cred.keyIds;
            identityFiles = cred.identityFiles;
          case route.MonitorCredential():
            user = null;
            pwd = cred.pwd;
            identityAgent = null;
            forwardAgent = false;
            keyIds = const [];
            identityFiles = const [];
          case route.ProxyCredential():
            user = cred.user;
            pwd = cred.pwd;
            identityAgent = null;
            forwardAgent = false;
            keyIds = const [];
            identityFiles = const [];
        }
        _db.execute(
          'INSERT OR REPLACE INTO credential '
          '(id, kind, name, owner_server_id, held, user, pwd, '
          'identity_agent, forward_agent, updated_at) '
          'VALUES (?, ?, ?, ?, 0, ?, ?, ?, ?, ?);',
          [
            cred.id,
            cred.kind.name,
            cred.name,
            cred.ownerServerId,
            user,
            pwd,
            identityAgent,
            forwardAgent ? 1 : 0,
            entry.updatedAt,
          ],
        );
        for (var i = 0; i < keyIds.length; i++) {
          _db.execute(
            'INSERT OR IGNORE INTO credential_key (credential_id, ord, key_id) '
            'VALUES (?, ?, ?);',
            [cred.id, i, keyIds[i]],
          );
        }
        for (var i = 0; i < identityFiles.length; i++) {
          _db.execute(
            'INSERT OR IGNORE INTO credential_identity_file '
            '(credential_id, ord, path) VALUES (?, ?, ?);',
            [cred.id, i, identityFiles[i]],
          );
        }
      }

      for (final node in lifted.nodes) {
        String? credId;
        String? credKind;
        String? accountId;
        String? host;
        int? port;
        var legacyAlg = 0;
        String? controlPath;
        String? url;
        String? certSha256;
        var allowInsecure = 0;
        String? proxyType;
        String? tcAddr;
        String? tcDerp;
        String? command;
        switch (node) {
          case SshNode():
            credId = node.credentialId;
            credKind = route.CredentialKind.ssh.name;
            host = node.host;
            port = node.port;
            legacyAlg = node.legacyAlgorithms ? 1 : 0;
            controlPath = node.controlPath;
          case MonitorNode():
            credId = node.credentialId;
            credKind = route.CredentialKind.monitor.name;
            url = node.url.toString();
            certSha256 = node.certSha256;
            allowInsecure = node.allowInsecure ? 1 : 0;
          case ProxyNode():
            credId = node.credentialId;
            credKind = credId == null ? null : route.CredentialKind.proxy.name;
            proxyType = node.type.name;
            host = node.host;
            port = node.port;
          case TailscaleNode():
            accountId = node.accountId;
          case TailcatNode():
            tcAddr = node.address;
            tcDerp = node.derpMapUrl;
          case CommandNode():
            command = node.command;
          case LocalNode():
            break;
        }
        _db.execute(
          'INSERT OR REPLACE INTO node ('
          'id, kind, name, owner_server_id, held, via, '
          'credential_id, credential_kind, account_id, '
          'host, port, legacy_algorithms, control_path, '
          'url, cert_sha256, allow_insecure, '
          'proxy_type, tailcat_address, tailcat_derp_map_url, command, '
          'updated_at'
          ') VALUES (?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);',
          [
            node.id,
            node.kind.name,
            node.name,
            node.ownerServerId,
            node.via,
            credId,
            credKind,
            accountId,
            host,
            port,
            legacyAlg,
            controlPath,
            url,
            certSha256,
            allowInsecure,
            proxyType,
            tcAddr,
            tcDerp,
            command,
            entry.updatedAt,
          ],
        );
      }

      for (var i = 0; i < lifted.spi.routes.length; i++) {
        final r = lifted.spi.routes[i];
        _db.execute(
          'INSERT OR REPLACE INTO server_route (server_id, ord, node_id, enabled) '
          'VALUES (?, ?, ?, ?);',
          [serverId, i, r.nodeId, r.enabled ? 1 : 0],
        );
      }
    }
  }

  /// Whether `server` still has the PVE columns m030 moves out — see the
  /// insert in [_migrateServerRow].
  bool get _serverHasPveColumns => _db
      .select('PRAGMA table_info(server);')
      .any((row) => row['name'] == 'pve_addr');

  /// Whether `server` still has `monitor_ignore_cert`, which m035 drops: for
  /// the same reason as [_serverHasPveColumns]. Nothing replaces it here — a
  /// switch that accepted any certificate unseen pins none.
  bool get _serverHasMonitorIgnoreCert => _db
      .select('PRAGMA table_info(server);')
      .any((row) => row['name'] == 'monitor_ignore_cert');

  /// Whether `server` still has `ssh_key_path`, which m047 drops after m034
  /// moved its values into `server_identity_file`.
  bool get _serverHasSshKeyPath => _db
      .select('PRAGMA table_info(server);')
      .any((row) => row['name'] == 'ssh_key_path');

  bool get _hasServerIdentityFileTable => _db
      .select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'server_identity_file';",
      )
      .isNotEmpty;

  ({
    String id,
    String? storedId,
    List<String> jumps,
    _V53HiveServer? v53,
  })?
  _migrateServerRow(
    ({String key, Map<String, dynamic> value, int updatedAt}) row,
    Map<String, String> keyIds,
    Set<String> usedIds,
  ) {
    final v = row.value;
    final stored = v['id'] as String?;
    var id = stored != null && stored.isNotEmpty ? stored : ShortId.generate();
    if (usedIds.contains(id)) {
      Loggers.app.warning(
        'm004: duplicate server id "$id" on "${row.key}"; assigning a new id',
      );
      do {
        id = ShortId.generate();
      } while (usedIds.contains(id));
    }

    final ssh = v['ssh'] as Map?;
    final monitor = v['monitorHttp'] as Map?;
    final sshIp = ssh?['ip'] as String?;
    final monitorAddr = monitor?['addr'] as String?;

    // The schema now says a server is reached one way or the other. A record
    // with neither was already unusable — `genClient` had nothing to dial —
    // and one with both was ambiguous. Neither can be represented, so say so
    // rather than failing the whole migration.
    final hasSsh = sshIp != null && sshIp.isNotEmpty;
    final hasMonitor = monitorAddr != null && monitorAddr.isNotEmpty;
    if (hasSsh == hasMonitor) {
      Loggers.app.warning(
        'm004: server "$id" has ${hasSsh ? 'both' : 'neither'} SSH and '
        'monitor; it could not be connected to and is dropped',
      );
      return null;
    }

    final custom = v['custom'] as Map? ?? const {};
    final wol = v['wolCfg'] as Map?;

    // A key id that names no key. If it looks like a path it is one: the
    // `~/.ssh/config` import wrote `IdentityFile` into this field. Mapping it
    // to null would be the only record that it ever existed.
    final oldKeyId = (ssh?['pubKeyId'] ?? ssh?['keyId']) as String?;
    final newKeyId = _resolveKeyId(keyIds, oldKeyId);
    final keyPath = newKeyId == null && oldKeyId != null && _isPath(oldKeyId)
        ? oldKeyId
        : ssh?['keyPath'] as String?;

    final isV53 = ServerRoutesMigration.hasMigratedSchema(_db);
    final pveInServer = !isV53 && _serverHasPveColumns;
    final pveAddr = custom['pveAddr'] as String?;
    final pvePwd = custom['pvePwd'] as String?;

    _V53HiveServer? v53Pending;
    if (isV53) {
      _db.execute(
        'INSERT INTO server ('
        'id, name, auto_connect, system_type, held, '
        'wol_mac, wol_ip, wol_pwd, '
        'prefer_temp_dev, temp_is_celsius, logo_url, net_dev, script_dir, '
        'updated_at'
        ') VALUES (?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?, ?, ?, ?);',
        [
          id,
          v['name'] as String? ?? id,
          _bool(v['autoConnect'], fallback: true),
          v['customSystemType'] as String?,
          wol?['mac'] as String?,
          wol?['ip'] as String?,
          wol?['pwd'] as String?,
          custom['preferTempDev'] as String?,
          _bool(custom['tempIsCelsius'], fallback: true),
          custom['logoUrl'] as String?,
          custom['netDev'] as String?,
          custom['scriptDir'] as String?,
          row.updatedAt,
        ],
      );
      final idFiles = keyPath != null && keyPath.isNotEmpty
          ? IdentityFilesMigration.decode(keyPath)
          : const <String>[];
      v53Pending = _V53HiveServer(
        updatedAt: row.updatedAt,
        spi: Spi(
          id: id,
          name: v['name'] as String? ?? id,
          ssh: hasSsh
              ? legacy.SshCredential(
                  ip: sshIp,
                  port: (ssh?['port'] as num?)?.toInt() ?? 22,
                  user: (ssh?['user'] as String?) ?? 'root',
                  pwd: ssh?['pwd'] as String?,
                  keyId: newKeyId,
                  keyIds: newKeyId == null ? null : [newKeyId],
                  identityFiles: idFiles.isEmpty ? null : idFiles,
                  alterUrl: ssh?['alterUrl'] as String?,
                  proxyCommand: ssh?['proxyCommand'] as String?,
                )
              : null,
          monitorHttp: hasMonitor
              ? MonitorHttpCredential(
                  addr: monitorAddr,
                  pwd: monitor?['pwd'] as String?,
                  allowInsecure: _bool(monitor?['allowInsecure']) == 1,
                )
              : null,
        ),
      );
    } else {
      // Which table PVE goes into depends on the shape this runs against. The
      // tables are created at today's shape before any step runs, so a Hive
      // import meets `server_pve` and a `server` without PVE columns; a
      // database an older build created and left before this step finished
      // still has the columns, and m030 moves them out afterwards.
      final ignoreCertInServer = _serverHasMonitorIgnoreCert;
      final keyPathInServer = _serverHasSshKeyPath;
      final identityTableReady = _hasServerIdentityFileTable;
      _db.execute(
        'INSERT INTO server ('
        'id, name, auto_connect, system_type, '
        'ssh_ip, ssh_port, ssh_user, ssh_pwd, ssh_key_id, '
        '${keyPathInServer ? 'ssh_key_path, ' : ''}'
        'ssh_alter_url, ssh_proxy_command, '
        'monitor_addr, monitor_user, monitor_pwd, '
        '${ignoreCertInServer ? 'monitor_ignore_cert, ' : ''}'
        'monitor_allow_insecure, '
        'wol_mac, wol_ip, wol_pwd, '
        '${pveInServer ? 'pve_addr, pve_ignore_cert, pve_pwd, ' : ''}'
        'prefer_temp_dev, '
        'temp_is_celsius, logo_url, net_dev, script_dir, updated_at'
        ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, '
        '${keyPathInServer ? '?, ' : ''}?, ?, ?, ?, ?, '
        '${ignoreCertInServer ? '?, ' : ''}?, ?, ?, '
        '?, ${pveInServer ? '?, ?, ?, ' : ''}?, ?, ?, ?, ?, ?);',
        [
          id,
          v['name'] as String? ?? id,
          _bool(v['autoConnect'], fallback: true),
          v['customSystemType'] as String?,
          hasSsh ? sshIp : null,
          hasSsh ? ((ssh?['port'] as num?)?.toInt() ?? 22) : null,
          hasSsh ? ((ssh?['user'] as String?) ?? 'root') : null,
          ssh?['pwd'] as String?,
          newKeyId,
          if (keyPathInServer) identityTableReady ? null : keyPath,
          ssh?['alterUrl'] as String?,
          ssh?['proxyCommand'] as String?,
          hasMonitor ? monitorAddr : null,
          monitor?['user'] as String?,
          monitor?['pwd'] as String?,
          if (ignoreCertInServer)
            hasMonitor ? _bool(monitor?['ignoreCert']) : null,
          hasMonitor ? _bool(monitor?['allowInsecure']) : null,
          wol?['mac'] as String?,
          wol?['ip'] as String?,
          wol?['pwd'] as String?,
          if (pveInServer) ...[
            pveAddr,
            _bool(custom['pveIgnoreCert']),
            pvePwd,
          ],
          custom['preferTempDev'] as String?,
          _bool(custom['tempIsCelsius'], fallback: true),
          custom['logoUrl'] as String?,
          custom['netDev'] as String?,
          custom['scriptDir'] as String?,
          row.updatedAt,
        ],
      );
      if (identityTableReady && keyPath != null && keyPath.isNotEmpty) {
        for (final (ord, path)
            in IdentityFilesMigration.decode(keyPath).indexed) {
          _db.execute(
            'INSERT OR IGNORE INTO server_identity_file VALUES (?, ?, ?);',
            [id, ord, path],
          );
        }
      }
    }
    // m030's copy, for the shape that has no columns to copy from: a password
    // login, no pin whatever `pveIgnoreCert` said, and the PVE password only
    // where the SSH login uses a stored key — m030's rule, for its reason.
    if (!pveInServer && pveAddr != null && pveAddr.trim().isNotEmpty) {
      final keepPwd = newKeyId != null && pvePwd != null && pvePwd.isNotEmpty;
      _db.execute(
        'INSERT OR IGNORE INTO server_pve (server_id, addr, auth, pwd) '
        "VALUES (?, ?, 'password', ?);",
        [id, pveAddr, keepPwd ? pvePwd : null],
      );
    }

    for (final tag in (v['tags'] as List? ?? const []).whereType<String>()) {
      _db.execute('INSERT OR IGNORE INTO server_tag VALUES (?, ?);', [id, tag]);
    }
    (v['envs'] as Map? ?? const {}).forEach((k, val) {
      _db.execute('INSERT OR IGNORE INTO server_env VALUES (?, ?, ?);', [
        id,
        '$k',
        '$val',
      ]);
    });
    for (final cmd
        in (v['disabledCmdTypes'] as List? ?? const []).whereType<String>()) {
      _db.execute('INSERT OR IGNORE INTO server_disabled_cmd VALUES (?, ?);', [
        id,
        cmd,
      ]);
    }
    // `custom.cmds` is not carried: custom commands live on the server.

    // Held back: a jump host is a server, so the row it points at may not have
    // been inserted yet — and its id may not be known yet either.
    final ordered = <String>[
      for (final j in [ssh?['jumpId'], ...?(ssh?['jumpIds'] as List?)])
        if (j is String && j.isNotEmpty) j,
    ];
    final seen = <String>{};
    return (
      id: id,
      storedId: stored,
      jumps: [
        for (final jump in ordered)
          if (seen.add(jump)) jump,
      ],
      v53: v53Pending,
    );
  }

  /// Whether [value] is a filesystem path rather than a key id.
  ///
  /// `ShortId`'s alphabet is `0-9a-zA-Z-+`, so a generated id can match none of
  /// these; a user-typed key name can, which is why the caller checks that it
  /// names no key first.
  ///
  /// Known gap: `IdentityFile id_ed25519` with no separator at all is legal in
  /// an ssh config, and such a value is indistinguishable from a key the user
  /// has since deleted. It stays a dangling reference, which the edit page
  /// shows as "no key" — the same as before.
  static bool _isPath(String value) =>
      value.startsWith('~') || value.contains('/') || value.contains(r'\');

  /// `sshKnownHostFingerprints`, a JSON map in `setting` keyed
  /// `<serverId>::<keyType>`, re-keyed onto the ids this step hands out.
  ///
  /// It stays a setting. It was moved into the `known_host` table here once,
  /// and the setting deleted — but nothing outside this migration ever read
  /// that table: `persistHostKeyFingerprint` and the known-hosts page both go
  /// through the setting to this day. So the move silently took away every
  /// host key an upgrading install had accepted, and every one of those
  /// servers asked to be verified again. [KnownHostsToSettingsMigration] puts
  /// back what the installs that already ran that version lost.
  ///
  /// The table cannot be the home while it is a child of `server`: an ad-hoc
  /// connection files a fingerprint under an id with no server row, and the
  /// foreign key would refuse it.
  ///
  /// TODO: drop the `known_host` table once no install can still be carrying
  /// rows in it — it has no writer left, and only that migration reads it.
  void _migrateKnownHosts(Map<String, String> serverIds) {
    final raw = _db.select(
      "SELECT value FROM kv WHERE store = 'setting' AND key = ?;",
      ['sshKnownHostFingerprints'],
    );
    if (raw.isEmpty) return;
    Object? decoded;
    try {
      decoded = json.decode(raw.single['value'] as String);
    } catch (e) {
      Loggers.app.warning('m004: known hosts unreadable', e);
      return;
    }
    if (decoded is! Map) return;

    final remapped = <String, String>{};
    decoded.forEach((k, v) {
      // Split once from the left: a key type never contains `::`, and an old
      // `user@ip:port` server id does contain colons.
      final at = '$k'.indexOf('::');
      if (at <= 0) return;
      final oldId = '$k'.substring(0, at);
      // A key without a server mapping belongs to an ad-hoc connection. It
      // has no server row by design, and the session id is already its final
      // identifier; only aliases of migrated server rows are rewritten.
      final serverId = serverIds[oldId] ?? oldId;
      remapped['$serverId::${'$k'.substring(at + 2)}'] = '$v';
    });

    _db.execute(
      "UPDATE kv SET value = ? WHERE store = 'setting' AND key = ?;",
      [json.encode(remapped), 'sshKnownHostFingerprints'],
    );
  }

  /// Old name -> the names its records ended up with, in the order they were
  /// migrated. `snippetOrder` is a list of names, and a name that was not
  /// unique produced more than one.
  Map<String, List<String>> _migrateSnippets(Map<String, String> serverIds) {
    final renamed = <String, List<String>>{};
    final names = <String>{};
    for (final row in _rows('snippet')) {
      try {
        final v = row.value;
        final script = v['script'] as String?;
        if (script == null) continue;

        final oldName = v['name'] as String? ?? row.key;
        var name = oldName;
        for (var n = 2; !names.add(name); n++) {
          name = '$oldName ($n)';
        }
        (renamed[oldName] ??= []).add(name);

        final id = ShortId.generate();
        _db.execute(
          'INSERT INTO snippet (id, name, script, note, updated_at) '
          'VALUES (?, ?, ?, ?, ?);',
          [id, name, script, v['note'] as String?, row.updatedAt],
        );
        for (final tag
            in (v['tags'] as List? ?? const []).whereType<String>()) {
          _db.execute('INSERT OR IGNORE INTO snippet_tag VALUES (?, ?);', [
            id,
            tag,
          ]);
        }
        for (final target
            in (v['autoRunOn'] as List? ?? const []).whereType<String>()) {
          final serverId = serverIds[target];
          if (serverId == null) continue;
          _db.execute(
            'INSERT OR IGNORE INTO snippet_auto_run_on VALUES (?, ?);',
            [id, serverId],
          );
        }
      } catch (e, s) {
        Loggers.app.warning(
          'm004: malformed snippet "${row.key}" was skipped',
          e,
          s,
        );
      }
    }
    return renamed;
  }

  void _migratePortForwards(Map<String, String> serverIds) {
    for (final row in _rows('port_forward')) {
      try {
        final v = row.value;
        final id = v['id'] as String? ?? row.key;
        final serverId = serverIds[v['serverId'] as String?];
        if (serverId == null) {
          Loggers.app.warning(
            'm004: port forward "$id" names server "${v['serverId']}", '
            'which does not exist; dropped',
          );
          continue;
        }
        const types = {'local', 'remote', 'dynamic'};
        final type = v['type'] as String?;
        _db.execute(
          'INSERT INTO port_forward (id, server_id, name, type, local_host, '
          'local_port, remote_host, remote_port, updated_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);',
          [
            id,
            serverId,
            v['name'] as String? ?? id,
            types.contains(type) ? type : 'local',
            v['localHost'] as String?,
            (v['localPort'] as num?)?.toInt() ?? 0,
            v['remoteHost'] as String?,
            (v['remotePort'] as num?)?.toInt(),
            row.updatedAt,
          ],
        );
      } on SqliteException catch (e) {
        // Duplicate logical ids (e.g. two Hive keys `pf-a`/`pf-b` both with
        // `id: 'pf-1'`) would otherwise abort the whole m004 transaction and
        // strand every store. Keep the first occurrence and drop the duplicate.
        if (e.extendedResultCode == 1555 || e.message.contains('UNIQUE')) {
          Loggers.app.warning(
            'm004: duplicate port_forward row "${row.key}" dropped',
            e,
          );
          continue;
        }
        rethrow;
      } catch (e, s) {
        Loggers.app.warning(
          'm004: malformed port forward "${row.key}" was skipped',
          e,
          s,
        );
      }
    }
  }

  /// The `docker` store held three kinds of key under one namespace:
  ///
  /// - `containerHost<type><serverId>` -> the host for that runtime
  /// - `providerConfig<serverId>`      -> `ContainerType.podman`, from
  ///   `toString()` on the enum
  /// - `<serverId>`                    -> the Docker host, from before there
  ///   was a runtime to name
  void _migrateContainer(Map<String, String> serverIds) {
    const hostPrefix = 'containerHost';
    const typePrefix = 'providerConfig';
    const runtimes = ['docker', 'podman'];

    for (final row in _raw('docker')) {
      final value = row.value;
      if (value is! String || value.isEmpty) continue;

      if (row.key.startsWith(hostPrefix)) {
        final rest = row.key.substring(hostPrefix.length);
        final type = runtimes.firstWhereOrNull(rest.startsWith);
        if (type == null) continue;
        final serverId = serverIds[rest.substring(type.length)];
        if (serverId == null) continue;
        _db.execute(
          'INSERT OR REPLACE INTO container_host (server_id, type, host) '
          'VALUES (?, ?, ?);',
          [serverId, type, value],
        );
        continue;
      }

      if (row.key.startsWith(typePrefix)) {
        final serverId = serverIds[row.key.substring(typePrefix.length)];
        // `providerConfig` with no id was a global override on top of
        // `usePodman`, which says the same thing; it belongs to no server and
        // there is nowhere to put it.
        if (serverId == null) continue;
        final type = runtimes.firstWhereOrNull(value.endsWith);
        if (type == null) continue;
        _db.execute(
          'INSERT OR REPLACE INTO container_runtime (server_id, type) '
          'VALUES (?, ?);',
          [serverId, type],
        );
        continue;
      }

      // Bare server id: the Docker host as it was stored before per-runtime
      // hosts existed. `fetch` still fell back to it, so dropping it would
      // silently move those servers back to the local socket.
      final serverId = serverIds[row.key];
      if (serverId == null) continue;
      _db.execute(
        'INSERT OR IGNORE INTO container_host (server_id, type, host) '
        'VALUES (?, ?, ?);',
        [serverId, 'docker', value],
      );
    }
  }

  /// `ConnectionResult` as JSON -> as stored.
  ///
  /// The model's `@JsonValue`s are snake_case and the column holds the enum's
  /// `name`, which is not the same string for three of the five. Written out
  /// rather than read off the enum: this has to keep meaning what it meant when
  /// the data was written, whatever the model does later.
  static const _results = {
    'success': 'success',
    'timeout': 'timeout',
    'auth_failed': 'authFailed',
    'network_error': 'networkError',
    'unknown_error': 'unknownError',
  };

  void _migrateConnStats(Map<String, String> serverIds) {
    var dropped = 0;
    for (final row in _rows('conn_stat')) {
      try {
        final v = row.value;
        final serverId = serverIds[v['serverId'] as String?];
        if (serverId == null) {
          dropped++;
          continue;
        }
        final timestamp = DateTime.tryParse('${v['timestamp']}');
        if (timestamp == null) continue;
        // A fresh id: the old one was `<serverId>_<millis>`, so two attempts in
        // the same millisecond shared a key and the second overwrote the first.
        _db.execute(
          'INSERT INTO conn_stat (id, server_id, server_name, timestamp, '
          'result, error_message, duration_ms) VALUES (?, ?, ?, ?, ?, ?, ?);',
          [
            ShortId.generate(),
            serverId,
            v['serverName'] as String? ?? '',
            timestamp.millisecondsSinceEpoch,
            _results['${v['result']}'] ?? 'unknownError',
            v['errorMessage'] as String? ?? '',
            (v['durationMs'] as num?)?.toInt() ?? 0,
          ],
        );
      } catch (e, s) {
        Loggers.app.warning(
          'm004: malformed connection stat "${row.key}" was skipped',
          e,
          s,
        );
      }
    }
    if (dropped > 0) {
      Loggers.app.info('m004: dropped $dropped stats for deleted servers');
    }
  }

  /// Rewrites one `setting` list whose entries this migration renamed.
  ///
  /// `serverOrder` holds ids and `snippetOrder` holds names, and both could
  /// change above. [resolve] answers what an entry became, or null if it named
  /// a record that is not here — those are dropped.
  void _rewriteOrder(String key, String? Function(String) resolve) {
    final rows = _db.select(
      "SELECT value FROM kv WHERE store = 'setting' AND key = ?;",
      [key],
    );
    if (rows.isEmpty) return;
    final List<String> entries;
    try {
      final decoded = json.decode(rows.single['value'] as String);
      if (decoded is! List) return;
      entries = decoded.whereType<String>().toList();
    } catch (e) {
      Loggers.app.warning('m004: $key unreadable', e);
      return;
    }

    final rewritten = [for (final entry in entries) ?resolve(entry)];
    if (rewritten.length == entries.length &&
        rewritten.indexed.every((e) => e.$2 == entries[e.$1])) {
      return;
    }
    // Not an edit by the user, so the timestamp stays where it was: stamping
    // it would tell the next sync this device holds the newer copy.
    _db.execute(
      "UPDATE kv SET value = ? WHERE store = 'setting' AND key = ?;",
      [json.encode(rewritten), key],
    );
  }
}

final class _V53HiveServer {
  const _V53HiveServer({required this.spi, required this.updatedAt});

  final Spi spi;
  final int updatedAt;
}
