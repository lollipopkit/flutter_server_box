import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart' show getIt;
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:sqlite3/sqlite3.dart';

/// Shared and server-owned topology nodes (`node`) (#2107).
class NodeStore extends EntityStore<Node> {
  NodeStore({
    this._credentials,
    this._tailscaleAccounts,
  });

  final CredentialStore? _credentials;
  final TailscaleAccountStore? _tailscaleAccounts;

  /// Carries optional `pendingJumpIds` metadata decoded from backup/sync JSON
  /// into [writeLinks] so unresolved legacy jump server IDs survive round-trips
  /// without turning an unaccepted guessed `via` into a live link.
  final Map<
    String,
    ({List<String> jumpIds, bool viaGuessed, String? hlc, int? updatedAt})
  >
  _pendingJumpsFromJson = {};

  @override
  String get table => 'node';

  @override
  bool get hasHeldColumn => true;

  @override
  Map<String, int> readLiveTimestamps() => {
    for (final row in db.select(
      'SELECT n.id, n.updated_at FROM node n '
      'LEFT JOIN server s ON s.id = n.owner_server_id '
      'WHERE n.held = 0 AND (s.id IS NULL OR s.held = 0);',
    ))
      row['id'] as String: row['updated_at'] as int? ?? 0,
  };

  @override
  String idOf(Node item) => item.id;

  @override
  String? nameOf(Node item) => item.name;

  @override
  List<Node> readAll() => db
      .select(
        'SELECT n.id, n.kind, n.name, n.owner_server_id, n.via, '
        'n.credential_id, n.credential_kind, n.account_id, '
        'n.host, n.port, n.legacy_algorithms, n.control_path, '
        'n.url, n.cert_sha256, n.allow_insecure, '
        'n.proxy_type, n.tailcat_address, n.tailcat_derp_map_url, n.command '
        'FROM node n '
        'LEFT JOIN server s ON s.id = n.owner_server_id '
        'WHERE n.held = 0 '
        '  AND (s.id IS NULL OR s.held = 0);',
      )
      .map(_fromRow)
      .toList();

  /// Fetches live (non-held) nodes matching [ids] via indexed primary-key
  /// lookups without reloading the full node table cache.
  Map<String, Node> fetchByIds(Iterable<String> ids) {
    final list = ids.toSet().toList();
    if (list.isEmpty) return const {};
    final out = <String, Node>{};
    const chunkSize = 500;
    for (var start = 0; start < list.length; start += chunkSize) {
      final end = (start + chunkSize).clamp(0, list.length);
      final chunk = list.sublist(start, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      for (final row in db.select(
        'SELECT n.id, n.kind, n.name, n.owner_server_id, n.via, '
        'n.credential_id, n.credential_kind, n.account_id, '
        'n.host, n.port, n.legacy_algorithms, n.control_path, '
        'n.url, n.cert_sha256, n.allow_insecure, '
        'n.proxy_type, n.tailcat_address, n.tailcat_derp_map_url, n.command '
        'FROM node n '
        'LEFT JOIN server s ON s.id = n.owner_server_id '
        'WHERE n.id IN ($placeholders) '
        '  AND n.held = 0 '
        '  AND (s.id IS NULL OR s.held = 0);',
        chunk,
      )) {
        final node = _fromRow(row);
        out[node.id] = node;
      }
    }
    return out;
  }

  /// All shared (named, non-owned, non-held) nodes, optionally filtered by [kind].
  List<Node> fetchShared({NodeKind? kind}) => [
    for (final n in fetch())
      if (n.isShared && (kind == null || n.kind == kind)) n,
  ];

  /// All owned nodes belonging to [serverId].
  List<Node> fetchOwnedBy(String serverId) => [
    for (final n in fetch())
      if (n.ownerServerId == serverId) n,
  ];

  static Node _fromRow(Row row) {
    final id = row['id'] as String;
    final kind = NodeKind.tryFromName(row['kind']);
    final name = row['name'] as String?;
    final ownerServerId = row['owner_server_id'] as String?;
    return switch (kind) {
      NodeKind.ssh => SshNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        host: row['host'] as String,
        port: row['port'] as int,
        credentialId: row['credential_id'] as String,
        via: row['via'] as String?,
        legacyAlgorithms: (row['legacy_algorithms'] as int? ?? 0) == 1,
        controlPath: row['control_path'] as String?,
      ),
      NodeKind.monitor => MonitorNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        url: Uri.parse(row['url'] as String),
        credentialId: row['credential_id'] as String,
        certSha256: row['cert_sha256'] as String?,
        allowInsecure: (row['allow_insecure'] as int? ?? 0) == 1,
        via: row['via'] as String?,
      ),
      NodeKind.proxy => ProxyNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        type: ProxyType.fromName(row['proxy_type']),
        host: row['host'] as String,
        port: row['port'] as int,
        credentialId: row['credential_id'] as String?,
        via: row['via'] as String?,
      ),
      NodeKind.tailscale => TailscaleNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        accountId: row['account_id'] as String,
      ),
      NodeKind.tailcat => TailcatNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        address: row['tailcat_address'] as String,
        derpMapUrl: row['tailcat_derp_map_url'] as String?,
      ),
      NodeKind.command => CommandNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        command: row['command'] as String,
      ),
      NodeKind.local => LocalNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
      ),
      null => throw StateError('Unknown node kind: ${row['kind']}'),
    };
  }

  @override
  void write(Node item) {
    String? host;
    int? port;
    var legacyAlgorithms = false;
    String? controlPath;
    String? url;
    String? certSha256;
    var allowInsecure = false;
    String? proxyType;
    String? tailcatAddress;
    String? tailcatDerpMapUrl;
    String? command;

    switch (item) {
      case SshNode():
        host = item.host;
        port = item.port;
        legacyAlgorithms = item.legacyAlgorithms;
        controlPath = item.controlPath;
      case MonitorNode():
        url = item.url.toString();
        certSha256 = item.certSha256;
        allowInsecure = item.allowInsecure;
      case ProxyNode():
        proxyType = item.type.name;
        host = item.host;
        port = item.port;
      case TailscaleNode():
        break;
      case TailcatNode():
        tailcatAddress = item.address;
        tailcatDerpMapUrl = item.derpMapUrl;
      case CommandNode():
        command = item.command;
      case LocalNode():
        break;
    }

    // `via` is populated in [writeLinks] (or directly here when already present
    // in strict/single-row puts) so batch sync writes never fail on forward
    // references. `credential_id` and `account_id` are required by SQLite
    // per-kind CHECKs for ssh/monitor/tailscale, so they are written directly;
    // for ProxyNode's optional credential_id, [writeLinks] handles deferred
    // resolution in non-strict mode.
    upsert(
      const [
        'id',
        'kind',
        'name',
        'owner_server_id',
        'held',
        'via',
        'credential_id',
        'credential_kind',
        'account_id',
        'host',
        'port',
        'legacy_algorithms',
        'control_path',
        'url',
        'cert_sha256',
        'allow_insecure',
        'proxy_type',
        'tailcat_address',
        'tailcat_derp_map_url',
        'command',
      ],
      [
        item.id,
        item.kind.name,
        item.name,
        item.ownerServerId,
        0,
        // Defer `via` to [writeLinks] so out-of-order batch writes succeed.
        null,
        item is ProxyNode ? null : item.credentialId,
        item is ProxyNode ? null : item.credentialKind?.name,
        item.accountId,
        host,
        port,
        legacyAlgorithms ? 1 : 0,
        controlPath,
        url,
        certSha256,
        allowInsecure ? 1 : 0,
        proxyType,
        tailcatAddress,
        tailcatDerpMapUrl,
        command,
      ],
    );
  }

  @override
  void writeLinks(Node item, {bool strict = false}) {
    final restoredJumps = _pendingJumpsFromJson.remove(item.id);
    // Clear obsolete legacy jump metadata on every canonical node write; only
    // re-attach explicitly restored jump metadata on non-strict writes (sync /
    // backup restore) even if the guessed `via` already exists, so the resolver
    // still expands any alternate jump servers or bastion endpoints.
    PendingRefs.clearNodeJump(db, item.id);
    final via = item.via;
    if (via != null && via.isNotEmpty) {
      // A guessed jump placeholder exported while `item.via` was still null
      // must stay blocked in `PendingRefs.nodeVia` until the jump resolver
      // confirms the target bastion actually offers a valid SSH route.
      final forcePendingGuess =
          !strict && (restoredJumps?.viaGuessed ?? false);
      final viaExists =
          !forcePendingGuess &&
          db.select(
            'SELECT 1 FROM node n '
            'LEFT JOIN server s ON s.id = n.owner_server_id '
            'WHERE n.id = ? AND n.held = 0 AND (s.id IS NULL OR s.held = 0);',
            [via],
          ).isNotEmpty;
      if (viaExists || strict) {
        db.execute('UPDATE node SET via = ? WHERE id = ?;', [via, item.id]);
        PendingRefs.clearNodeVia(db, item.id);
      } else {
        db.execute('UPDATE node SET via = NULL WHERE id = ?;', [item.id]);
        PendingRefs.setNodeVia(db, item.id, via);
      }
    } else {
      db.execute('UPDATE node SET via = NULL WHERE id = ?;', [item.id]);
      PendingRefs.clearNodeVia(db, item.id);
    }
    if (!strict && restoredJumps != null && restoredJumps.jumpIds.isNotEmpty) {
      PendingRefs.setNodeJump(
        db,
        item.id,
        restoredJumps.jumpIds,
        hlc: restoredJumps.hlc,
        updatedAt: restoredJumps.updatedAt,
      );
    }

    if (item is ProxyNode) {
      final credId = item.credentialId;
      if (credId != null && credId.isNotEmpty) {
        final credExists = db.select(
          'SELECT 1 FROM credential c '
          'LEFT JOIN server s ON s.id = c.owner_server_id '
          'WHERE c.id = ? AND c.kind = ? AND c.held = 0 '
          '  AND (s.id IS NULL OR s.held = 0);',
          [credId, CredentialKind.proxy.name],
        ).isNotEmpty;
        if (credExists || strict) {
          db.execute(
            'UPDATE node SET credential_id = ?, credential_kind = ? WHERE id = ?;',
            [credId, CredentialKind.proxy.name, item.id],
          );
          PendingRefs.clearNodeCred(db, item.id);
        } else {
          db.execute(
            'UPDATE node SET credential_id = NULL, credential_kind = NULL WHERE id = ?;',
            [item.id],
          );
          PendingRefs.setNodeCred(db, item.id, credId);
        }
      } else {
        db.execute(
          'UPDATE node SET credential_id = NULL, credential_kind = NULL WHERE id = ?;',
          [item.id],
        );
        PendingRefs.clearNodeCred(db, item.id);
      }
    }
  }

  /// Transitive closure of nodes depending on [seedNodeIds] via `node.via`
  /// (including [seedNodeIds] themselves).
  ///
  /// Pass [includeHeld] = true when computing the physical FK deletion closure
  /// (e.g. `ServerStore.deleteById`) so held rows referencing [seedNodeIds] are
  /// cleaned up instead of failing deferred FK checks at commit.
  Set<String> transitiveDependantNodes(
    Iterable<String> seedNodeIds, {
    bool includeHeld = false,
  }) {
    final closure = <String>{...seedNodeIds};
    var frontier = <String>{...seedNodeIds};
    final query = includeHeld
        ? 'SELECT id FROM node WHERE via = ?;'
        : 'SELECT id FROM node WHERE via = ? AND held = 0;';
    while (frontier.isNotEmpty) {
      final next = <String>{};
      for (final nid in frontier) {
        for (final row in db.select(query, [nid])) {
          final child = row['id'] as String;
          if (closure.add(child)) next.add(child);
        }
      }
      frontier = next;
    }
    return closure;
  }

  /// Active (non-held) server IDs with at least one route traversing [nodeId].
  Set<String> dependantsOf(String nodeId) {
    final closure = transitiveDependantNodes([nodeId]);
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

  /// Promotes an owned node and its entire transitive `via` + `credential`
  /// closure to shared objects in a single transaction (#2107 Semantics).
  ///
  /// Every promoted object keeps its `id`, receives a unique shared `name`
  /// (from [names] override or its derived label), clears `ownerServerId`,
  /// and is stamped individually for sync.
  Node promoteToShared(
    String nodeId, {
    Map<String, String> names = const {},
  }) {
    late Node promotedRoot;
    var credsChanged = false;
    SqliteStore.transact(() {
      final at = SyncClock.now();
      final credSync = SyncedTable('credential');
      final visited = <String>{};

      void promoteNode(String id) {
        if (!visited.add(id)) return;
        final node = fetchOneRaw(id);
        if (node == null) {
          throw StateError('Node not found: $id');
        }
        // Promote upstream `via` first so the graph never momentarily has a
        // shared node pointing at an owned one.
        if (node.via case final viaId?) {
          promoteNode(viaId);
        }

        String? sshUser;
        if (node.credentialId case final cid?) {
          final cred = _credentials?.fetchOneRaw(cid);
          if (cred != null) {
            if (cred is SshCredential) sshUser = cred.user;
            if (cred.isOwned) {
              final desiredCredName = (names[cid] ?? cred.derivedLabel).trim();
              final uniqueCredName = _uniqueSharedCredName(
                cred.kind,
                desiredCredName.isEmpty ? cred.derivedLabel : desiredCredName,
              );
              final promotedCred = cred.withOwnership(
                name: uniqueCredName,
                ownerServerId: null,
              );
              _credentials!.write(promotedCred);
              _credentials.writeLinks(promotedCred, strict: true);
              _credentials.dropCache();
              credSync.stamp(cid, at: at);
              credsChanged = true;
            }
          }
        }

        if (node.isShared) {
          if (id == nodeId) promotedRoot = node;
          return;
        }

        String? tsName;
        if (node is TailscaleNode) {
          tsName = _tailscaleAccounts?.fetchOneRaw(node.accountId)?.name;
        }
        final derived = node.derivedLabel(
          sshUser: sshUser,
          tailscaleAccountName: tsName,
        );
        final desiredName = (names[id] ?? derived).trim();
        final uniqueName = _uniqueSharedNodeName(
          desiredName.isEmpty ? derived : desiredName,
        );
        final promoted = node.withOwnership(
          name: uniqueName,
          ownerServerId: null,
        );
        write(promoted);
        writeLinks(promoted, strict: true);
        synced.stamp(id, at: at);
        if (id == nodeId) promotedRoot = promoted;
      }

      promoteNode(nodeId);
    });
    invalidate();
    if (credsChanged) _credentials?.invalidate();
    return promotedRoot;
  }

  String _uniqueSharedNodeName(String base) {
    bool taken(String candidate) => db.select(
      'SELECT 1 FROM node WHERE name = ? AND held = 0;',
      [candidate],
    ).isNotEmpty;
    if (!taken(base)) return base;
    for (var n = 2; ; n++) {
      final candidate = '$base ($n)';
      if (!taken(candidate)) return candidate;
    }
  }

  String _uniqueSharedCredName(CredentialKind kind, String base) {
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
  void deleteById(String id, {bool notify = true}) {
    final existing = fetchOneRaw(id);
    SqliteStore.transact(() {
      db.execute('DELETE FROM $table WHERE $idColumn = ?;', [id]);
      PendingRefs.clearForNode(db, id);
      synced.tombstone(id);
    });
    if (existing is SshNode && getIt.isRegistered<SettingStore>()) {
      forgetHostKeyFingerprints(id);
    }
    if (notify) invalidate();
  }

  @override
  void onClearedInTransaction() {
    for (final id in PendingRefs.allPendingNodes(db).keys) {
      PendingRefs.clearPendingNode(db, id);
    }
    for (final id in PendingRefs.allNodeVias(db).keys) {
      PendingRefs.clearNodeVia(db, id);
    }
    for (final id in PendingRefs.allNodeCreds(db).keys) {
      PendingRefs.clearNodeCred(db, id);
    }
    for (final id in PendingRefs.allNodeJumps(db).keys) {
      PendingRefs.clearNodeJump(db, id);
    }
  }

  @override
  Map<String, Object?> getAllMap() {
    final pendingVias = PendingRefs.allNodeVias(db);
    final pendingCreds = PendingRefs.allNodeCreds(db);
    final pendingJumps = PendingRefs.allNodeJumpEntries(db);
    return {
      for (final item in fetch())
        idOf(item): exportJson(
          item,
          pendingVia: pendingVias[item.id],
          pendingCred: pendingCreds[item.id],
          pendingJump: pendingJumps[item.id],
        ),
      EntityStore.lastModKey: timestamps,
    };
  }

  /// Serializes [item] for backup/sync export, preserving any unresolved
  /// pending `via`, `pendingJumpIds` (plus whether `via` is still a guessed
  /// placeholder and its intent version), or `ProxyNode.credentialId`.
  Map<String, dynamic> exportJson(
    Node item, {
    String? pendingVia,
    String? pendingCred,
    PendingNodeJump? pendingJump,
    List<String>? pendingJumpIds,
  }) {
    final json = item.toJson();
    final jumpIds = pendingJump?.jumpServerIds ?? pendingJumpIds;
    if (item.via == null && pendingVia != null && pendingVia.isNotEmpty) {
      json['via'] = pendingVia;
      if (jumpIds != null && jumpIds.isNotEmpty) {
        json['pendingJumpViaGuessed'] = true;
      }
    }
    if (jumpIds != null && jumpIds.isNotEmpty) {
      json['pendingJumpIds'] = jumpIds;
      if (pendingJump?.hlc case final hlc? when hlc.isNotEmpty) {
        json['pendingJumpHlc'] = hlc;
      }
      if (pendingJump?.updatedAt case final at?) {
        json['pendingJumpAt'] = at;
      }
    }
    if (item is ProxyNode &&
        item.credentialId == null &&
        pendingCred != null &&
        pendingCred.isNotEmpty) {
      json['credentialId'] = pendingCred;
    }
    return json;
  }

  @override
  Map<String, dynamic> toJson(Node item) => item.toJson();

  @override
  Node decodeJson(Map<String, dynamic> json) {
    final node = Node.fromJson(json);
    if (json['pendingJumpIds'] case final List<Object?> raw) {
      final jumps = [
        for (final item in raw)
          if (item is String && item.isNotEmpty) item,
      ];
      if (jumps.isNotEmpty) {
        final rawHlc = json['pendingJumpHlc'];
        final rawAt = json['pendingJumpAt'];
        _pendingJumpsFromJson[node.id] = (
          jumpIds: jumps,
          viaGuessed: json['pendingJumpViaGuessed'] == true,
          hlc: rawHlc is String && rawHlc.isNotEmpty ? rawHlc : null,
          updatedAt: rawAt is num ? rawAt.toInt() : null,
        );
      } else {
        _pendingJumpsFromJson.remove(node.id);
      }
    } else {
      _pendingJumpsFromJson.remove(node.id);
    }
    return node;
  }
}
