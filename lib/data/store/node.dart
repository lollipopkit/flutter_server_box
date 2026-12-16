import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart';

import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/monitor/agent_endpoint.dart';
import 'package:server_box/data/store/credential.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/server.dart';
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

  @override
  String get table => 'node';

  @override
  bool get hasHeldColumn => true;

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
        'n.proxy_type, n.tailcat_address, n.tailcat_derp_map_url, n.command, '
        'n.alias, n.cf_hostname, n.cf_service_token_id, n.cf_service_token_secret '
        'FROM node n '
        'LEFT JOIN server s ON s.id = n.owner_server_id '
        'WHERE n.held = 0 '
        '  AND (s.id IS NULL OR s.held = 0);',
      )
      .map(_fromRow)
      .toList();

  /// Reads active (non-held) nodes matching [ids] directly from SQLite,
  /// bypassing the store cache so open transactions see uncommitted writes
  /// without scanning unrelated rows.
  Map<String, Node> readByIds(Iterable<String> ids) {
    final idList = ids.toSet().toList();
    if (idList.isEmpty) return const {};
    final placeholders = List.filled(idList.length, '?').join(', ');
    final rows = db.select(
      'SELECT n.id, n.kind, n.name, n.owner_server_id, n.via, n.credential_id, '
      'n.account_id, n.host, n.port, n.legacy_algorithms, n.control_path, '
      'n.url, n.cert_sha256, n.allow_insecure, n.proxy_type, '
      'n.tailcat_address, n.tailcat_derp_map_url, n.command, n.alias, '
      'n.cf_hostname, n.cf_service_token_id, n.cf_service_token_secret '
      'FROM node n '
      'LEFT JOIN server s ON s.id = n.owner_server_id '
      'WHERE n.id IN ($placeholders) AND n.held = 0 '
      '  AND (s.id IS NULL OR s.held = 0);',
      idList,
    );
    return {for (final row in rows) row['id'] as String: _fromRow(row)};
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
        alias: SshNode.normalizeAlias(row['alias'] as String?),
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
      NodeKind.cloudflare => CloudflareNode(
        id: id,
        name: name,
        ownerServerId: ownerServerId,
        hostname: row['cf_hostname'] as String?,
        serviceTokenId: row['cf_service_token_id'] as String?,
        serviceTokenSecret: row['cf_service_token_secret'] as String?,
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
    String? alias;
    String? url;
    String? certSha256;
    var allowInsecure = false;
    String? proxyType;
    String? tailcatAddress;
    String? tailcatDerpMapUrl;
    String? command;
    String? cfHostname;
    String? cfServiceTokenId;
    String? cfServiceTokenSecret;

    switch (item) {
      case SshNode():
        host = item.host;
        port = item.port;
        legacyAlgorithms = item.legacyAlgorithms;
        controlPath = item.controlPath;
        alias = item.normalizedAlias;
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
      case CloudflareNode():
        final trimmedHost = item.hostname?.trim();
        cfHostname = (trimmedHost != null && trimmedHost.isNotEmpty)
            ? trimmedHost
            : null;
        final trimmedId = item.serviceTokenId?.trim();
        final trimmedSecret = item.serviceTokenSecret?.trim();
        if (trimmedId != null &&
            trimmedId.isNotEmpty &&
            trimmedSecret != null &&
            trimmedSecret.isNotEmpty) {
          cfServiceTokenId = trimmedId;
          cfServiceTokenSecret = trimmedSecret;
        }
      case LocalNode():
        break;
    }

    String? prevMonitorUrl;
    if (item is MonitorNode) {
      prevMonitorUrl =
          db
                  .select(
                    "SELECT url FROM $table WHERE $idColumn = ? AND kind = 'monitor' LIMIT 1;",
                    [item.id],
                  )
                  .firstOrNull?['url']
              as String?;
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
        'alias',
        'cf_hostname',
        'cf_service_token_id',
        'cf_service_token_secret',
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
        alias,
        cfHostname,
        cfServiceTokenId,
        cfServiceTokenSecret,
      ],
    );
    if (prevMonitorUrl != null &&
        url != null &&
        normalizeAgentEndpoint(prevMonitorUrl) != normalizeAgentEndpoint(url)) {
      afterStoreCommit(() {
        unawaited(
          MonitorLoginDevices.dropForNode(
            item.id,
            keepEndpoint: url,
            oldEndpoint: prevMonitorUrl,
          ),
        );
      });
    }
  }

  /// Updates [item] in one transaction while preserving any unresolved pending
  /// `via` or optional proxy `credential` reference in `sync_state` when the
  /// corresponding field on [item] is null (#2107).
  ///
  /// Maps unique-name constraint failures to [DuplicateNameException] just like
  /// [EntityStore.put].
  void updatePreservingPendingLinks(
    Node item, {
    bool preservePendingVia = false,
    bool preservePendingCred = false,
  }) {
    try {
      runStoreTransaction(() {
        write(item);
        writeLinks(
          item,
          strict: true,
          preservePendingVia: preservePendingVia,
          preservePendingCred: preservePendingCred,
        );
        synced.stamp(idOf(item));
      });
    } on SqliteException catch (e) {
      if (e.extendedResultCode == 2067) {
        throw DuplicateNameException(nameOf(item) ?? idOf(item));
      }
      rethrow;
    }
    invalidate();
  }

  @override
  void writeLinks(
    Node item, {
    bool strict = false,
    bool preservePendingVia = false,
    bool preservePendingCred = false,
  }) {
    final via = item.via;
    if (via != null && via.isNotEmpty) {
      final viaExists = db.select(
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
      if (!preservePendingVia) {
        PendingRefs.clearNodeVia(db, item.id);
      }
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
        if (!preservePendingCred) {
          PendingRefs.clearNodeCred(db, item.id);
        }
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
  }) => nodeDependants(db, seedNodeIds, includeHeld: includeHeld);

  /// Active (non-held) downstream node IDs depending on [nodeId] via `node.via`
  /// (excluding [nodeId] itself).
  Set<String> referencingNodeIds(String nodeId) =>
      transitiveDependantNodes([nodeId])..remove(nodeId);

  /// Active (non-held) server IDs with at least one route traversing [nodeId].
  Set<String> dependantsOf(String nodeId) {
    final closure = transitiveDependantNodes([nodeId]);
    return _affectedServersForClosure(closure);
  }

  Set<String> _affectedServersForClosure(Set<String> closure) =>
      serversRoutingThrough(db, closure);

  /// Structured dependency impact for deleting or editing [nodeId].
  ({
    Set<String> referencingNodeIds,
    Set<String> affectedServerIds,
    Set<String> serversLeftWithoutEnabledRoute,
  })
  deleteImpact(String nodeId) {
    final closure = transitiveDependantNodes([nodeId]);
    final servers = _affectedServersForClosure(closure);
    final leftEmpty = <String>{};
    for (final sid in servers) {
      final remainingEnabled = db
          .select(
            'SELECT node_id FROM server_route WHERE server_id = ? AND enabled = 1;',
            [sid],
          )
          .map((r) => r['node_id'] as String)
          .where((nid) => !closure.contains(nid));
      if (remainingEnabled.isEmpty) leftEmpty.add(sid);
    }
    return (
      referencingNodeIds: Set<String>.from(closure)..remove(nodeId),
      affectedServerIds: servers,
      serversLeftWithoutEnabledRoute: leftEmpty,
    );
  }

  /// Finds or creates the canonical shared [TailscaleNode] for [accountId]
  /// inside the caller's open transaction (without invalidating caches).
  ///
  /// Only returns a shared node whose `accountId` actually matches [accountId].
  /// If the deterministic derived-ID slot is already occupied by a different
  /// row (for example after sync/restore remapped an account), allocates a new
  /// ID instead of returning or overwriting the foreign row.
  TailscaleNode ensureTailscaleNodeInTx(
    String accountId, {
    String? accountName,
    int? at,
  }) {
    final derivedId = RouteIds.tailscaleNode(accountId);
    final all = readAll();
    for (final node in all) {
      if (node.id == derivedId &&
          node is TailscaleNode &&
          node.isShared &&
          node.accountId == accountId) {
        return node;
      }
    }
    for (final node in all) {
      if (node is TailscaleNode &&
          node.isShared &&
          node.accountId == accountId) {
        return node;
      }
    }
    // Check whether the deterministic slot is already occupied (active or held)
    // by a row belonging to a different account or node kind.
    final slotRow = db
        .select(
          'SELECT kind, owner_server_id, account_id FROM node WHERE id = ? LIMIT 1;',
          [derivedId],
        )
        .firstOrNull;
    final slotReusable =
        slotRow == null ||
        (slotRow['kind'] == NodeKind.tailscale.name &&
            slotRow['owner_server_id'] == null &&
            slotRow['account_id'] == accountId);
    final nodeId = slotReusable ? derivedId : ShortId.generate();

    final base =
        (accountName ??
                _tailscaleAccounts?.fetchOneRaw(accountId)?.name ??
                accountId)
            .trim();
    final uniqueName = _uniqueSharedNodeName(
      base.isEmpty ? accountId : base,
    );
    final created = TailscaleNode(
      id: nodeId,
      name: uniqueName,
      accountId: accountId,
    );
    write(created);
    writeLinks(created, strict: true);
    synced.stamp(created.id, at: at);
    return created;
  }

  /// Finds or atomically creates the canonical shared [TailscaleNode] for
  /// [accountId] so routes referencing a Tailscale account share one hop node.
  TailscaleNode ensureTailscaleNode(String accountId, {String? accountName}) {
    final derivedId = RouteIds.tailscaleNode(accountId);
    final existingById = fetchOneRaw(derivedId);
    if (existingById is TailscaleNode &&
        existingById.isShared &&
        existingById.accountId == accountId) {
      return existingById;
    }
    for (final node in fetchShared(kind: NodeKind.tailscale)) {
      if (node is TailscaleNode && node.accountId == accountId) {
        return node;
      }
    }
    late TailscaleNode created;
    runStoreTransaction(() {
      created = ensureTailscaleNodeInTx(accountId, accountName: accountName);
    });
    invalidate();
    return created;
  }

  /// Dry-run preview of owned credentials and nodes that [promoteToShared]
  /// would promote for [nodeId], in upstream-first order with their default
  /// unique shared names.
  List<NodePromotePreviewItem> promotePreview(String nodeId) {
    final items = <NodePromotePreviewItem>[];
    final visitedNodes = <String>{};
    final visitedCreds = <String>{};
    final reservedNodeNames = <String>{};
    final reservedCredNames = <CredentialKind, Set<String>>{};

    String uniqueNodeName(String base) {
      bool taken(String c) =>
          reservedNodeNames.contains(c) ||
          db.select(
            'SELECT 1 FROM node WHERE name = ? AND held = 0;',
            [c],
          ).isNotEmpty;
      if (!taken(base)) {
        reservedNodeNames.add(base);
        return base;
      }
      for (var n = 2; ; n++) {
        final candidate = '$base ($n)';
        if (!taken(candidate)) {
          reservedNodeNames.add(candidate);
          return candidate;
        }
      }
    }

    String uniqueCredName(CredentialKind kind, String base) {
      final set = reservedCredNames.putIfAbsent(kind, () => <String>{});
      bool taken(String c) =>
          set.contains(c) ||
          db.select(
            'SELECT 1 FROM credential WHERE kind = ? AND name = ? AND held = 0;',
            [kind.name, c],
          ).isNotEmpty;
      if (!taken(base)) {
        set.add(base);
        return base;
      }
      for (var n = 2; ; n++) {
        final candidate = '$base ($n)';
        if (!taken(candidate)) {
          set.add(candidate);
          return candidate;
        }
      }
    }

    void visit(String id, {bool isRoot = false}) {
      if (!visitedNodes.add(id)) return;
      final node = fetchOneRaw(id);
      if (node == null) {
        if (!isRoot) {
          // Active destination's upstream hop is missing or held: surface it
          // so the UI disables promotion instead of crashing in promoteToShared.
          items.add(
            NodePromotePreviewItem(
              id: id,
              isCredential: false,
              defaultName: id,
              isMissingOrHeld: true,
            ),
          );
        }
        return;
      }
      if (node.via case final viaId?) {
        visit(viaId);
      } else if (PendingRefs.nodeViaOf(db, id) case final pendingVia?) {
        items.add(
          NodePromotePreviewItem(
            id: pendingVia,
            isCredential: false,
            defaultName: pendingVia,
            isMissingOrHeld: true,
          ),
        );
      }
      if (node.credentialId == null) {
        if (PendingRefs.allNodeCreds(db)[id] case final pendingCred?) {
          items.add(
            NodePromotePreviewItem(
              id: pendingCred,
              isCredential: true,
              defaultName: pendingCred,
              isMissingOrHeld: true,
            ),
          );
        }
      }

      String? sshUser;
      if (node.credentialId case final cid?) {
        final cred = _credentials?.fetchOneRaw(cid);
        if (cred == null) {
          if (_credentials != null && visitedCreds.add(cid)) {
            items.add(
              NodePromotePreviewItem(
                id: cid,
                isCredential: true,
                defaultName: cid,
                isMissingOrHeld: true,
              ),
            );
          }
        } else {
          if (cred is SshCredential) sshUser = cred.user;
          if (cred.isOwned && visitedCreds.add(cid)) {
            items.add(
              NodePromotePreviewItem(
                id: cid,
                isCredential: true,
                defaultName: uniqueCredName(cred.kind, cred.derivedLabel),
                credentialKind: cred.kind,
              ),
            );
          }
        }
      }

      if (node.isShared) return;
      String? tsName;
      if (node is TailscaleNode) {
        tsName = _tailscaleAccounts?.fetchOneRaw(node.accountId)?.name;
      }
      final derived = node.derivedLabel(
        sshUser: sshUser,
        tailscaleAccountName: tsName,
      );
      items.add(
        NodePromotePreviewItem(
          id: id,
          isCredential: false,
          defaultName: uniqueNodeName(derived),
          nodeKind: node.kind,
        ),
      );
    }

    visit(nodeId, isRoot: true);
    return items;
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
    runStoreTransaction(() {
      final at = SyncClock.now();
      final credSync = SyncedTable('credential');
      final visited = <String>{};
      final promotedCreds = <String, Credential>{};

      void promoteNode(String id) {
        if (!visited.add(id)) return;
        final node = fetchOneRaw(id);
        if (node == null) {
          throw StateError('Node not found: $id');
        }
        // Promote upstream `via` first so the graph never momentarily has a
        // shared node pointing at an owned one. Refuse to promote while any
        // pending `via` or optional proxy `credential` link is unresolved so
        // `writeLinks(strict: true)` cannot silently clear it.
        if (node.via case final viaId?) {
          promoteNode(viaId);
        } else if (PendingRefs.nodeViaOf(db, id) case final pendingVia?) {
          throw StateError('Node $id has unresolved pending via: $pendingVia');
        }
        if (node.credentialId == null &&
            PendingRefs.allNodeCreds(db).containsKey(id)) {
          throw StateError('Node $id has unresolved pending credential');
        }

        String? sshUser;
        if (node.credentialId case final cid?) {
          final cred = promotedCreds[cid] ?? _credentials?.fetchOneRaw(cid);
          if (cred == null) {
            if (_credentials != null) {
              throw StateError('Credential not found or held: $cid');
            }
          } else {
            if (cred is SshCredential) sshUser = cred.user;
            if (cred.isOwned && !promotedCreds.containsKey(cid)) {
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
              credSync.stamp(cid, at: at);
              promotedCreds[cid] = promotedCred;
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
    if (getIt.isRegistered<ServerStore>()) {
      getIt<ServerStore>().invalidate();
    }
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
      PendingRefs.clearForNode(db, id);
      synced.tombstone(id, at: at);
      if (existing is MonitorNode) {
        afterStoreCommit(() {
          unawaited(
            MonitorLoginDevices.dropForNode(
              id,
              oldEndpoint: existing.url.toString(),
            ),
          );
        });
      }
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
  }

  @override
  Map<String, dynamic> toJson(Node item) {
    final json = item.toJson();
    if (json['via'] == null) {
      final pendingVia = PendingRefs.nodeViaOf(db, item.id);
      if (pendingVia != null) json['via'] = pendingVia;
    }
    if (item is ProxyNode && json['credentialId'] == null) {
      final pendingCred = PendingRefs.nodeCredOf(db, item.id);
      if (pendingCred != null) json['credentialId'] = pendingCred;
    }
    return json;
  }

  @override
  Map<String, dynamic> toValueJson(Node item) => item.toJson();

  @override
  Node decodeJson(Map<String, dynamic> json) => Node.fromJson(json);
}

/// One owned object that [NodeStore.promoteToShared] would promote to shared.
final class NodePromotePreviewItem {
  const NodePromotePreviewItem({
    required this.id,
    required this.isCredential,
    required this.defaultName,
    this.nodeKind,
    this.credentialKind,
    this.isMissingOrHeld = false,
  });

  final String id;
  final bool isCredential;
  final String defaultName;
  final NodeKind? nodeKind;
  final CredentialKind? credentialKind;

  /// True when an upstream hop in the promotion closure is missing, held, or
  /// pending sync; callers must disable promotion confirmation.
  final bool isMissingOrHeld;
}

/// [seeds] and every node whose `via` chain reaches one of them: one recursive
/// query rather than one per node and hop. `UNION` keeps a `via` cycle from
/// looping.
///
/// [includeHeld]: held nodes, and nodes of held servers, too (a deletion's
/// physical closure, whose foreign keys must all be cleared).
Set<String> nodeDependants(
  Database db,
  Iterable<String> seeds, {
  bool includeHeld = false,
}) {
  final out = <String>{...seeds};
  final step = includeHeld
      ? 'SELECT n.id FROM node n JOIN closure c ON n.via = c.id'
      : 'SELECT n.id FROM node n JOIN closure c ON n.via = c.id '
            'LEFT JOIN server s ON s.id = n.owner_server_id '
            'WHERE n.held = 0 AND (s.id IS NULL OR s.held = 0)';
  for (final part in _chunks(out.toList())) {
    final values = List.filled(part.length, '(?)').join(', ');
    for (final row in db.select(
      'WITH RECURSIVE seed(id) AS (VALUES $values), '
      'closure(id) AS (SELECT id FROM seed UNION $step) '
      'SELECT id FROM closure;',
      part,
    )) {
      out.add(row['id'] as String);
    }
  }
  return out;
}

/// Servers not held with a route through any of [nodeIds].
Set<String> serversRoutingThrough(Database db, Iterable<String> nodeIds) {
  final out = <String>{};
  for (final part in _chunks(nodeIds.toList())) {
    final marks = List.filled(part.length, '?').join(', ');
    for (final row in db.select(
      'SELECT DISTINCT sr.server_id FROM server_route sr '
      'JOIN server s ON s.id = sr.server_id '
      'WHERE sr.node_id IN ($marks) AND s.held = 0;',
      part,
    )) {
      out.add(row['server_id'] as String);
    }
  }
  return out;
}

/// Under SQLite's 999 bound parameters.
Iterable<List<String>> _chunks(List<String> all) sync* {
  const size = 500;
  for (var i = 0; i < all.length; i += size) {
    yield all.sublist(i, i + size > all.length ? all.length : i + size);
  }
}
