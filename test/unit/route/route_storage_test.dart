import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart' as legacy;
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
  });

  tearDown(() async {
    await closeTestDb();
  });

  test('composite foreign key refuses a node pointing at a wrong credential kind', () {
    final db = SqliteDb.instance;
    db.execute("INSERT INTO server (id, name) VALUES ('s1', 'srv');");
    db.execute(
      'INSERT INTO credential (id, kind, owner_server_id, pwd) '
      "VALUES ('c-mon', 'monitor', 's1', 'pw');",
    );

    // Trying to insert an SshNode referencing a Monitor credential must fail
    // the composite FK (credential_id, credential_kind) -> credential(id, kind).
    expect(
      () => db.execute(
        'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
        "VALUES ('n1', 'ssh', 's1', '10.0.0.1', 22, 'c-mon', 'ssh');",
      ),
      throwsA(isA<SqliteException>()),
    );

    // And trying to set credential_kind = 'monitor' on kind = 'ssh' fails CHECK.
    expect(
      () => db.execute(
        'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
        "VALUES ('n1', 'ssh', 's1', '10.0.0.1', 22, 'c-mon', 'monitor');",
      ),
      throwsA(isA<SqliteException>()),
    );
  });

  test('deferred foreign keys allow unordered cleanup inside one transaction and enforce commit integrity', () {
    final db = SqliteDb.instance;
    db.execute("INSERT INTO server (id, name) VALUES ('s1', 'srv');");
    db.execute(
      'INSERT INTO credential (id, kind, owner_server_id, user) '
      "VALUES ('c1', 'ssh', 's1', 'root');",
    );
    db.execute(
      'INSERT INTO node (id, kind, owner_server_id, host, port, credential_id, credential_kind) '
      "VALUES ('n1', 'ssh', 's1', '10.0.0.1', 22, 'c1', 'ssh');",
    );
    db.execute(
      'INSERT INTO server_route (server_id, ord, node_id, enabled) '
      "VALUES ('s1', 0, 'n1', 1);",
    );

    // Deleting credential -> node -> route in reverse dependency order succeeds
    // within a single transaction because the FKs are DEFERRABLE INITIALLY DEFERRED.
    SqliteStore.transact(() {
      db.execute("DELETE FROM credential WHERE id = 'c1';");
      db.execute("DELETE FROM node WHERE id = 'n1';");
      db.execute("DELETE FROM server_route WHERE server_id = 's1';");
    });
    expect(db.select('SELECT * FROM node;'), isEmpty);

    // Deleting a referenced shared node without clearing its references fails at commit.
    db.execute(
      "INSERT INTO credential (id, kind, name, user) VALUES ('c-sh', 'ssh', 'Shared', 'root');",
    );
    db.execute(
      'INSERT INTO node (id, kind, name, host, port, credential_id, credential_kind) '
      "VALUES ('n-sh', 'ssh', 'Bastion', '10.0.0.2', 22, 'c-sh', 'ssh');",
    );
    db.execute(
      'INSERT INTO server_route (server_id, ord, node_id, enabled) '
      "VALUES ('s1', 0, 'n-sh', 1);",
    );
    expect(
      () => SqliteStore.transact(() {
        db.execute("DELETE FROM node WHERE id = 'n-sh';");
      }),
      throwsA(isA<SqliteException>()),
    );
  });

  test('saveWithOwned deletes unreferenced owned nodes/credentials and writes tombstones', () {
    const c1 = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
    const c2 = SshCredential(id: 'c2', ownerServerId: 's1', user: 'ops');
    const n1 = SshNode(
      id: 'n1',
      ownerServerId: 's1',
      host: '10.0.0.1',
      credentialId: 'c1',
    );
    const n2 = SshNode(
      id: 'n2',
      ownerServerId: 's1',
      host: '10.0.0.2',
      credentialId: 'c2',
    );

    Stores.server.saveWithOwned(
      const Spi(
        id: 's1',
        name: 'srv',
        routes: [ServerRoute(nodeId: 'n1'), ServerRoute(nodeId: 'n2')],
      ),
      credentials: const [c1, c2],
      nodes: const [n1, n2],
    );
    expect(Stores.node.fetchOwnedBy('s1'), hasLength(2));
    expect(Stores.credential.fetchOwnedBy('s1'), hasLength(2));

    // Drop n2 from routes -> n2 and c2 are purged with individual tombstones.
    Stores.server.saveWithOwned(
      const Spi(
        id: 's1',
        name: 'srv',
        routes: [ServerRoute(nodeId: 'n1')],
      ),
      credentials: const [c1],
      nodes: const [n1],
    );
    expect(Stores.node.fetchOneRaw('n2'), isNull);
    expect(Stores.credential.fetchOneRaw('c2'), isNull);
    expect(Stores.node.tombstonedIds, contains('n2'));
    expect(Stores.credential.tombstonedIds, contains('c2'));
  });

  test('deleting a server removes the transitive via closure across dependent servers with individual tombstones', () {
    // Chain: C (N_C via N_B) -> B (N_B via N_A, plus a fallback direct N_B2) -> A (N_A)
    Stores.server.saveWithOwned(
      const Spi(id: 'A', name: 'A', routes: [ServerRoute(nodeId: 'N_A')]),
      credentials: const [
        SshCredential(id: 'C_A', ownerServerId: 'A', user: 'root'),
      ],
      nodes: const [
        SshNode(
          id: 'N_A',
          ownerServerId: 'A',
          host: '10.0.0.1',
          credentialId: 'C_A',
        ),
      ],
    );
    Stores.server.saveWithOwned(
      const Spi(
        id: 'B',
        name: 'B',
        routes: [ServerRoute(nodeId: 'N_B'), ServerRoute(nodeId: 'N_B_direct')],
      ),
      credentials: const [
        SshCredential(id: 'C_B', ownerServerId: 'B', user: 'root'),
      ],
      nodes: const [
        SshNode(
          id: 'N_B',
          ownerServerId: 'B',
          host: '10.0.0.2',
          credentialId: 'C_B',
          via: 'N_A',
        ),
        SshNode(
          id: 'N_B_direct',
          ownerServerId: 'B',
          host: '10.0.0.20',
          credentialId: 'C_B',
        ),
      ],
    );
    Stores.server.saveWithOwned(
      const Spi(id: 'C', name: 'C', routes: [ServerRoute(nodeId: 'N_C')]),
      credentials: const [
        SshCredential(id: 'C_C', ownerServerId: 'C', user: 'root'),
      ],
      nodes: const [
        SshNode(
          id: 'N_C',
          ownerServerId: 'C',
          host: '10.0.0.3',
          credentialId: 'C_C',
          via: 'N_B',
        ),
      ],
    );

    final impact = Stores.server.dependantsOf('A');
    expect(impact.affectedServerIds, unorderedEquals(['B', 'C']));
    expect(impact.serversLeftWithoutEnabledRoute, {'C'});

    Stores.server.deleteById('A');

    // A, N_A, C_A, N_B, N_C, C_C are all deleted and individually tombstoned.
    expect(Stores.server.fetchOneRaw('A'), isNull);
    expect(Stores.node.fetchOneRaw('N_A'), isNull);
    expect(Stores.node.fetchOneRaw('N_B'), isNull);
    expect(Stores.node.fetchOneRaw('N_C'), isNull);
    expect(Stores.credential.fetchOneRaw('C_A'), isNull);
    expect(Stores.credential.fetchOneRaw('C_C'), isNull);

    expect(Stores.server.tombstonedIds, contains('A'));
    expect(
      Stores.node.tombstonedIds,
      containsAll(['N_A', 'N_B', 'N_C']),
    );
    expect(Stores.credential.tombstonedIds, containsAll(['C_A', 'C_C']));

    // B retains its direct route and C_B; C remains with no routes.
    final b = Stores.server.fetchOneRaw('B')!;
    expect(b.routes, [const ServerRoute(nodeId: 'N_B_direct')]);
    expect(Stores.credential.fetchOneRaw('C_B'), isNotNull);

    final c = Stores.server.fetchOneRaw('C')!;
    expect(c.routes, isEmpty);
  });

  test('promoteToShared promotes the node, its credential, and its via closure in one transaction', () {
    Stores.tailscaleAccount.put(const TailscaleAccount(id: 't1', name: 'home'));
    Stores.server.saveWithOwned(
      const Spi(id: 's1', name: 'srv', routes: [ServerRoute(nodeId: 'n-ssh')]),
      credentials: const [
        SshCredential(id: 'c-ssh', ownerServerId: 's1', user: 'alice'),
      ],
      nodes: const [
        TailscaleNode(id: 'n-ts', ownerServerId: 's1', accountId: 't1'),
        SshNode(
          id: 'n-ssh',
          ownerServerId: 's1',
          host: '100.64.0.5',
          port: 2222,
          credentialId: 'c-ssh',
          via: 'n-ts',
        ),
      ],
    );

    final promoted = Stores.node.promoteToShared('n-ssh');
    expect(promoted.id, 'n-ssh');
    expect(promoted.isShared, isTrue);
    expect(promoted.name, 'alice@100.64.0.5:2222');

    final promotedTs = Stores.node.fetchOneRaw('n-ts')!;
    expect(promotedTs.isShared, isTrue);
    expect(promotedTs.name, 'home');

    final promotedCred = Stores.credential.fetchOneRaw('c-ssh')!;
    expect(promotedCred.isShared, isTrue);
    expect(promotedCred.name, 'alice');

    // Deleting s1 afterwards must NOT delete the promoted objects.
    Stores.server.deleteById('s1');
    expect(Stores.node.fetchOneRaw('n-ssh'), isNotNull);
    expect(Stores.node.fetchOneRaw('n-ts'), isNotNull);
    expect(Stores.credential.fetchOneRaw('c-ssh'), isNotNull);
  });

  test('partial unique index allows creating a new shared object with the same name as a held row', () {
    final db = SqliteDb.instance;
    const orig = ProxyNode(
      id: 'p-old',
      name: 'Office',
      type: ProxyType.socks5,
      host: '10.0.0.1',
      port: 1080,
    );
    Stores.node.put(orig);

    // Mark p-old as held (simulating a tombstoned-while-referenced row).
    HeldRows.markHeld(db, 'node', 'p-old');
    Stores.node.dropCache();
    expect(Stores.node.fetchOneRaw('p-old'), isNull);

    // Creating a new shared node named "Office" succeeds without UNIQUE violation.
    const replacement = ProxyNode(
      id: 'p-new',
      name: 'Office',
      type: ProxyType.socks5,
      host: '10.0.0.2',
      port: 1080,
    );
    Stores.node.put(replacement);
    expect(Stores.node.fetchByName('Office')?.id, 'p-new');

    // Purging unreferenced held rows cleans up p-old while keeping p-new.
    final purged = HeldRows.purgeUnreferenced(db);
    expect(purged, contains('node'));
    expect(db.select("SELECT id FROM node WHERE id = 'p-old';"), isEmpty);
    expect(Stores.node.fetchOneRaw('p-new')?.name, 'Office');
  });

  test('pure route edits on stored Spi are not overwritten by stale legacy fields, and legacy Mosh disable persists', () {
    Stores.server.put(
      const Spi(
        id: 's-dual',
        name: 'Dual',
        ssh: legacy.SshCredential(
          ip: '10.0.0.1',
          alterUrl: 'root@10.0.0.2:22',
          moshEnabled: true,
        ),
      ),
    );
    final stored = Stores.server.fetchOneRaw('s-dual')!;
    expect(stored.routes, hasLength(2));
    expect(stored.ssh!.moshEnabled, isTrue);

    // Pure route reorder on the fetched Spi (which still carries projected legacy fields).
    final reversed = [stored.routes[1], stored.routes[0]];
    Stores.server.put(stored.copyWith(routes: reversed));
    final afterReorder = Stores.server.fetchOneRaw('s-dual')!;
    expect(afterReorder.routes, reversed);

    // Legacy edit disabling Mosh persists cleanly even when `sshUsage` was populated.
    Stores.server.put(
      afterReorder.copyWith(
        ssh: afterReorder.ssh!.copyWith(moshEnabled: false),
      ),
    );
    final afterDisable = Stores.server.fetchOneRaw('s-dual')!;
    expect(afterDisable.ssh!.moshEnabled, isFalse);
    expect(afterDisable.sshUsage?.moshEnabled ?? false, isFalse);
  });

  group('host keys across a lift (#2107)', () {
    const fp = 'SHA256:ZGlyZWN0';
    Map<String, String> known() => Stores.setting.sshKnownHostFingerprints.get();

    /// Waits for every host key write queued so far.
    Future<void> settled() => forgetHostKey('');

    test('a key accepted for a stored server is filed under each of its SSH nodes', () async {
      Stores.server.put(
        const Spi(
          id: 's',
          name: 's',
          ssh: legacy.SshCredential(ip: '10.0.0.1', alterUrl: 'root@a.example.com:22'),
        ),
      );
      await persistHostKeyFingerprint('s::ssh-ed25519', fp);
      expect(known(), {
        '${RouteIds.sshNode('s')}::ssh-ed25519': fp,
        '${RouteIds.sshNodeAlt('s')}::ssh-ed25519': fp,
      });
    });

    test('a key accepted for an id no server has stays under it', () async {
      await persistHostKeyFingerprint('adhoc::ssh-ed25519', fp);
      expect(known(), {'adhoc::ssh-ed25519': fp});
    });

    test('a legacy save that changes the way in keeps the host keys', () async {
      Stores.server.put(
        const Spi(id: 'j', name: 'j', ssh: legacy.SshCredential(ip: '10.0.0.9')),
      );
      Stores.server.put(
        const Spi(id: 's', name: 's', ssh: legacy.SshCredential(ip: '10.0.0.1')),
      );
      final direct = RouteIds.sshNode('s');
      Stores.setting.sshKnownHostFingerprints.put({'$direct::ssh-ed25519': fp});

      final stored = Stores.server.fetchOneRaw('s')!;
      Stores.server.put(
        stored.copyWith(ssh: stored.ssh!.copyWith(jumpIds: () => ['j'])),
      );
      await settled();

      final viaJump = RouteIds.sshNode('s', via: RouteIds.sshNode('j'));
      expect(Stores.server.sshNodeIdsOf('s'), [viaJump]);
      expect(known(), {'$viaJump::ssh-ed25519': fp});
    });

    test('forgetting a server\'s key takes it from each of its nodes', () async {
      Stores.server.put(
        const Spi(
          id: 's',
          name: 's',
          ssh: legacy.SshCredential(ip: '10.0.0.1', alterUrl: 'root@a.example.com:22'),
        ),
      );
      await persistHostKeyFingerprint('s::ssh-ed25519', fp);
      await forgetHostKeysOf(Stores.server.sshNodeIdsOf('s').toSet(), keyType: 'ssh-ed25519');
      expect(known(), isEmpty);
    });

    test('a key accepted through a shared SSH node is filed under it', () async {
      Stores.server.put(
        const Spi(id: 's', name: 's', ssh: legacy.SshCredential(ip: '10.0.0.1')),
      );
      Stores.node.promoteToShared(RouteIds.sshNode('s'), names: {RouteIds.sshNode('s'): 'Edge'});
      await persistHostKeyFingerprint('s::ssh-ed25519', fp);
      expect(known(), {'${RouteIds.sshNode('s')}::ssh-ed25519': fp});
    });

    test('dropping the alterUrl forgets its keys and pins nothing on the ip', () async {
      Stores.server.put(
        const Spi(
          id: 's',
          name: 's',
          ssh: legacy.SshCredential(ip: '10.0.0.1', alterUrl: 'root@a.example.com:22'),
        ),
      );
      final primary = RouteIds.sshNode('s');
      Stores.setting.sshKnownHostFingerprints.put({
        '$primary::ssh-ed25519': fp,
        '${RouteIds.sshNodeAlt('s')}::ecdsa-sha2-nistp256': 'SHA256:YWx0',
      });
      final stored = Stores.server.fetchOneRaw('s')!;
      Stores.server.put(stored.copyWith(ssh: stored.ssh!.copyWith(alterUrl: () => null)));
      await settled();
      expect(known(), {'$primary::ssh-ed25519': fp});
    });

    test('a save rolled back moves no host key', () async {
      Stores.server.put(
        const Spi(id: 's', name: 's', ssh: legacy.SshCredential(ip: '10.0.0.1')),
      );
      final direct = RouteIds.sshNode('s');
      Stores.setting.sshKnownHostFingerprints.put({'$direct::ssh-ed25519': fp});
      final stored = Stores.server.fetchOneRaw('s')!;
      expect(
        () => Stores.server.put(
          stored.copyWith(ssh: stored.ssh!.copyWith(proxyId: () => 'p-missing')),
        ),
        throwsA(anything),
      );
      await settled();
      expect(known(), {'$direct::ssh-ed25519': fp});
    });

    test('a legacy save that removes SSH forgets its host keys', () async {
      Stores.server.put(
        const Spi(
          id: 's',
          name: 's',
          ssh: legacy.SshCredential(ip: '10.0.0.1'),
          monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.1:3770'),
        ),
      );
      Stores.setting.sshKnownHostFingerprints.put({
        '${RouteIds.sshNode('s')}::ssh-ed25519': fp,
      });
      final stored = Stores.server.fetchOneRaw('s')!;
      Stores.server.put(stored.copyWith(ssh: null));
      await settled();
      expect(known(), isEmpty);
    });

    test('a legacy save never deletes host keys of a surviving shared or hop SSH node', () async {
      Stores.server.put(
        const Spi(id: 's1', name: 's1', ssh: legacy.SshCredential(ip: '10.0.0.1')),
      );
      final sharedNodeId = RouteIds.sshNode('s1');
      Stores.node.promoteToShared(sharedNodeId, names: {sharedNodeId: 'SharedEdge'});
      Stores.setting.sshKnownHostFingerprints.put({
        '$sharedNodeId::ssh-ed25519': fp,
      });

      // s1 switches away from the promoted shared node (to a different IP via jump).
      Stores.server.put(
        const Spi(id: 'j', name: 'j', ssh: legacy.SshCredential(ip: '10.0.0.9')),
      );
      final s1 = Stores.server.fetchOneRaw('s1')!;
      Stores.server.put(
        s1.copyWith(
          ssh: s1.ssh!.copyWith(ip: '10.0.0.2', jumpIds: () => ['j']),
        ),
      );
      await settled();
      // Shared node still exists and must retain its host key.
      expect(known()['$sharedNodeId::ssh-ed25519'], fp);

      // Owned node still referenced by another server's via must also keep its host key.
      Stores.server.put(
        const Spi(id: 'b', name: 'b', ssh: legacy.SshCredential(ip: '10.0.0.50')),
      );
      final bastionNode = RouteIds.sshNode('b');
      Stores.server.put(
        const Spi(
          id: 'target',
          name: 'target',
          ssh: legacy.SshCredential(ip: '10.0.0.60', jumpIds: ['b']),
        ),
      );
      Stores.setting.sshKnownHostFingerprints.put({
        ...known(),
        '$bastionNode::ssh-ed25519': fp,
      });
      final b = Stores.server.fetchOneRaw('b')!;
      Stores.server.put(
        b.copyWith(
          ssh: b.ssh!.copyWith(ip: '10.0.0.51', jumpIds: () => ['j']),
        ),
      );
      await settled();
      expect(Stores.node.fetchOneRaw(bastionNode), isNotNull);
      expect(known()['$bastionNode::ssh-ed25519'], fp);
    });
  });

  test('a legacy save clears stale pending node via even when node fields match', () {
    Stores.server.put(
      const Spi(id: 's', name: 's', ssh: legacy.SshCredential(ip: '10.0.0.1')),
    );
    final nodeId = RouteIds.sshNode('s');
    PendingRefs.setNodeVia(SqliteDb.instance, nodeId, 'missing-proxy');
    expect(PendingRefs.nodeViaOf(SqliteDb.instance, nodeId), 'missing-proxy');

    // Saving the server as direct (same node fields, no proxy) must clear the pending via.
    final stored = Stores.server.fetchOneRaw('s')!;
    Stores.server.put(stored.copyWith(ssh: stored.ssh!.copyWith(proxyId: () => null)));
    expect(PendingRefs.nodeViaOf(SqliteDb.instance, nodeId), isNull);
  });

  test('a re-lift stamps only the rows it changed', () {
    Stores.server.put(
      const Spi(
        id: 's',
        name: 's',
        ssh: legacy.SshCredential(ip: '10.0.0.1'),
        monitorHttp: MonitorHttpCredential(addr: 'https://10.0.0.1:3770', pwd: 'a'),
      ),
    );
    Map<String, int> revs(String table) => {
      for (final r in Stores.server.db.select('SELECT id, rev FROM $table;'))
        r['id'] as String: r['rev'] as int,
    };
    final nodesBefore = revs('node');
    final credsBefore = revs('credential');

    final stored = Stores.server.fetchOneRaw('s')!;
    Stores.server.put(
      stored.copyWith(
        monitorHttp: const MonitorHttpCredential(addr: 'https://10.0.0.1:3770', pwd: 'b'),
      ),
    );

    expect(revs('node'), nodesBefore);
    final credsAfter = revs('credential');
    expect(credsAfter[RouteIds.sshCredential('s')], credsBefore[RouteIds.sshCredential('s')]);
    expect(
      credsAfter[RouteIds.monitorCredential('s')],
      greaterThan(credsBefore[RouteIds.monitorCredential('s')]!),
    );
  });

  test('LegacySpi.project fails closed on Monitor hop, held hop, held Tailscale, and same-server SSH hop', () {
    const sshCred = SshCredential(id: 'c-ssh', ownerServerId: 's1', user: 'root');
    const monCred = MonitorCredential(id: 'c-mon', ownerServerId: 's1');
    final monNode = MonitorNode(
      id: 'n-mon',
      ownerServerId: 's1',
      url: Uri.parse('https://10.0.0.1:3770'),
      credentialId: 'c-mon',
    );
    const sshViaMon = SshNode(
      id: 'n-ssh-mon',
      ownerServerId: 's1',
      host: '10.0.0.2',
      credentialId: 'c-ssh',
      via: 'n-mon',
    );
    final projMonHop = LegacySpi.project(
      base: const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'n-ssh-mon')]),
      nodesById: {'n-mon': monNode, 'n-ssh-mon': sshViaMon},
      credentialsById: {'c-ssh': sshCred, 'c-mon': monCred},
    );
    expect(projMonHop.ssh!.proxyId, 'n-mon');

    // Held/missing hop -> fails closed via non-null unresolvable proxyId.
    const sshViaHeld = SshNode(
      id: 'n-ssh-held',
      ownerServerId: 's1',
      host: '10.0.0.2',
      credentialId: 'c-ssh',
      via: 'n-missing-proxy',
    );
    final projHeldHop = LegacySpi.project(
      base: const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'n-ssh-held')]),
      nodesById: {'n-ssh-held': sshViaHeld},
      credentialsById: {'c-ssh': sshCred},
    );
    expect(projHeldHop.ssh!.proxyId, 'n-missing-proxy');

    // Held Tailscale account -> preserves accountId so client fails closed.
    const tsNode = TailscaleNode(id: 'n-ts', name: 'TS', accountId: 'acc-held');
    const sshViaTs = SshNode(
      id: 'n-ssh-ts',
      ownerServerId: 's1',
      host: '100.64.0.1',
      credentialId: 'c-ssh',
      via: 'n-ts',
    );
    final projHeldTs = LegacySpi.project(
      base: const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'n-ssh-ts')]),
      nodesById: {'n-ts': tsNode, 'n-ssh-ts': sshViaTs},
      credentialsById: {'c-ssh': sshCred},
      heldTailscaleAccountIds: const {'acc-held'},
    );
    expect(projHeldTs.ssh!.tailscaleAccountId, 'acc-held');

    // Same-server SSH hop -> never emits self-jump, fails closed via proxyId.
    const hopSame = SshNode(id: 'n-hop', ownerServerId: 's1', host: '10.0.0.9', credentialId: 'c-ssh');
    const destSame = SshNode(id: 'n-dest', ownerServerId: 's1', host: '10.0.0.2', credentialId: 'c-ssh', via: 'n-hop');
    final projSame = LegacySpi.project(
      base: const Spi(id: 's1', name: 's1', routes: [ServerRoute(nodeId: 'n-dest')]),
      nodesById: {'n-hop': hopSame, 'n-dest': destSame},
      credentialsById: {'c-ssh': sshCred},
    );
    expect(projSame.ssh!.jumpIds, isNull);
    expect(projSame.ssh!.proxyId, 'n-hop');

    // Unbracketed valid IPv6 alterUrl `ops@::1:22` is preserved.
    final parsedV6 = LegacySpi.parseAlterUrlStrict('ops@::1:22');
    expect(parsedV6, (host: '::1', user: 'ops', port: 22));
    expect(LegacySpi.parseAlterUrlStrict('ops@[::1'), isNull);
  });

  test('LegacySpi.lift keeps unresolved Monitor-only jump blocked instead of direct', () {
    final lifted = LegacySpi.lift(
      const Spi(
        id: 's-jump-mon',
        name: 's-jump-mon',
        ssh: legacy.SshCredential(ip: '10.0.0.5', jumpIds: ['mon-only']),
      ),
      resolveJumpNodes: (_) => const [],
    );
    expect(lifted.pendingViaRefs, isNotEmpty);
    expect(lifted.nodes.whereType<SshNode>().single.via, isNull);
  });

  test('owned nodes and credentials of a held server are excluded from timestamps', () {
    Stores.server.put(
      const Spi(id: 's-held', name: 'HeldSrv', ssh: legacy.SshCredential(ip: '10.0.0.7')),
    );
    final nid = RouteIds.sshNode('s-held');
    final cid = RouteIds.sshCredential('s-held');
    expect(Stores.node.timestamps.containsKey(nid), isTrue);
    expect(Stores.credential.timestamps.containsKey(cid), isTrue);

    HeldRows.markHeld(SqliteDb.instance, 'server', 's-held');
    Stores.node.dropCache();
    Stores.credential.dropCache();
    expect(Stores.node.fetchOneRaw(nid), isNull);
    expect(Stores.node.timestamps.containsKey(nid), isFalse);
    expect(Stores.credential.fetchOneRaw(cid), isNull);
    expect(Stores.credential.timestamps.containsKey(cid), isFalse);
  });

  test('SshProxyStore resolves owned share proxies and hides proxies with pending credentials', () {
    Stores.server.saveWithOwned(
      const Spi(id: 's-p', name: 'SP', routes: [ServerRoute(nodeId: 'n-ssh')]),
      credentials: const [SshCredential(id: 'c-ssh', ownerServerId: 's-p', user: 'root')],
      nodes: const [
        ProxyNode(id: 'n-owned-proxy', ownerServerId: 's-p', type: ProxyType.socks5, host: '10.0.0.9', port: 1080),
        SshNode(id: 'n-ssh', ownerServerId: 's-p', host: '10.0.0.1', credentialId: 'c-ssh', via: 'n-owned-proxy'),
      ],
    );
    // Owned proxy is hidden from shared picker `fetch()` but dialable via `fetchOneRaw()`.
    expect(Stores.sshProxy.fetch(), isEmpty);
    expect(Stores.sshProxy.fetchOneRaw('n-owned-proxy')?.host, '10.0.0.9');

    // Pending credential hides the proxy from both `fetch()` and `fetchOneRaw()`.
    Stores.node.put(
      const ProxyNode(id: 'p-auth', name: 'Corp', type: ProxyType.socks5, host: '10.0.0.8', port: 1080),
    );
    PendingRefs.setNodeCred(SqliteDb.instance, 'p-auth', 'missing-cred');
    expect(Stores.sshProxy.fetch().where((p) => p.id == 'p-auth'), isEmpty);
    expect(Stores.sshProxy.fetchOneRaw('p-auth'), isNull);

    // Held credential hides the proxy from both `fetch()` and `fetchOneRaw()`.
    Stores.credential.put(
      const ProxyCredential(id: 'c-held-p', name: 'HeldCred', user: 'u', pwd: 'p'),
    );
    Stores.node.put(
      const ProxyNode(
        id: 'p-held-cred',
        name: 'HeldAuthProxy',
        type: ProxyType.socks5,
        host: '10.0.0.12',
        port: 1080,
        credentialId: 'c-held-p',
      ),
    );
    expect(Stores.sshProxy.fetchOneRaw('p-held-cred')?.user, 'u');
    HeldRows.markHeld(SqliteDb.instance, 'credential', 'c-held-p');
    expect(Stores.sshProxy.fetch().where((p) => p.id == 'p-held-cred'), isEmpty);
    expect(Stores.sshProxy.fetchOneRaw('p-held-cred'), isNull);
  });

  test('NodeStore.promoteToShared promotes shared owned credential once across two nodes', () {
    Stores.server.saveWithOwned(
      const Spi(id: 's-prom', name: 'Prom', routes: [ServerRoute(nodeId: 'n-dest')]),
      credentials: const [SshCredential(id: 'c-shared', ownerServerId: 's-prom', user: 'ops')],
      nodes: const [
        SshNode(id: 'n-hop', ownerServerId: 's-prom', host: '10.0.0.1', credentialId: 'c-shared'),
        SshNode(id: 'n-dest', ownerServerId: 's-prom', host: '10.0.0.2', credentialId: 'c-shared', via: 'n-hop'),
      ],
    );
    Stores.node.promoteToShared(
      'n-dest',
      names: {'n-dest': 'Dest', 'n-hop': 'Hop', 'c-shared': 'OpsCred'},
    );
    expect(Stores.credential.fetchOneRaw('c-shared')?.name, 'OpsCred');
  });

  test('canonical sshUsage edit on fetched Spi is preserved and dialMode change is guarded by sameConfigAs', () {
    Stores.server.put(
      const Spi(id: 's-usage', name: 'Usage', ssh: legacy.SshCredential(ip: '10.0.0.1')),
    );
    final fetched = Stores.server.fetchOneRaw('s-usage')!;
    Stores.server.put(fetched.copyWith(sshUsage: const SshUsage(moshEnabled: true)));
    expect(Stores.server.fetchOneRaw('s-usage')!.sshUsage?.moshEnabled, isTrue);

    final legacyOld = const Spi(
      id: 's-usage',
      name: 'Usage',
      ssh: legacy.SshCredential(ip: '10.0.0.1'),
    );
    final withRace = Stores.server.fetchOneRaw('s-usage')!.copyWith(dialMode: DialMode.race);
    Stores.server.put(withRace);
    expect(Stores.server.fetchOneRaw('s-usage')!.sameConfigAs(legacyOld), isFalse);
  });
}
