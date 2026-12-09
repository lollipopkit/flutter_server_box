import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/store/migrations/all.dart';
import 'package:server_box/data/store/migrations/m052_server_routes.dart';
import 'package:server_box/data/store/pending_ref.dart';
import 'package:server_box/data/store/schema.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/table_names.dart';

Map<String, List<Object?>> _schemaColumns(String table) => {
  for (final row in SqliteDb.instance.select('PRAGMA table_info($table);'))
    row['name'] as String: [
      row['type'],
      row['notnull'],
      row['dflt_value'],
      row['pk'],
    ],
};

RoutePlanner _livePlanner() {
  final db = SqliteDb.instance;
  return RoutePlanner(
    nodesById: {for (final n in Stores.node.fetch()) n.id: n},
    credentialsById: {for (final c in Stores.credential.fetch()) c.id: c},
    tailscaleAccountsById: {
      for (final a in Stores.tailscaleAccount.fetch()) a.id: a,
    },
    heldNodeIds: HeldRows.heldIds(db, 'node'),
    heldCredentialIds: HeldRows.heldIds(db, 'credential'),
    heldTailscaleAccountIds: HeldRows.heldIds(db, 'tailscale_account'),
    pendingNodeVias: PendingRefs.allNodeVias(db),
  );
}

void main() {
  test('is registered once, from 52, and olderBuildsRead is false', () {
    expect(const ServerRoutesMigration().from, 52);
    expect(const ServerRoutesMigration().olderBuildsRead, isFalse);
    expect(kSchemaMigrations.whereType<ServerRoutesMigration>(), hasLength(1));
    expect(kSchemaMigrations.last.from, SchemaVersion.current - 1);
  });

  test(
    'upgrades frozen v52_store.db cleanly, matches fresh schema, preserves every case and dial order against v52_dial_attempts.json',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // Snapshot fresh v53 table structure for comparison.
      SqliteDb.openInMemory();
      await createTables(SqliteDb.instance);
      final freshTables = SqliteDb.instance
          .select("SELECT name FROM sqlite_master WHERE type = 'table';")
          .map((r) => r['name'] as String)
          .where((n) => !n.startsWith('sqlite_') && n != 'kv')
          .toSet();
      final freshServerCols = _schemaColumns('server');
      final freshNodeCols = _schemaColumns('node');
      final freshCredCols = _schemaColumns('credential');
      final freshRouteCols = _schemaColumns('server_route');
      final freshTsCols = _schemaColumns('tailscale_account');
      await closeTables();
      await SqliteDb.close();

      // Open a copy of the frozen v52 database.
      final rng = Random(52);
      FlutterSecureStorage.setMockInitialValues({
        'hivePwd': base64UrlEncode(
          Uint8List.fromList(List<int>.generate(32, (_) => rng.nextInt(256))),
        ),
      });
      SharedPreferences.setMockInitialValues({});
      await PrefStore.shared.init();

      final tmp = await Directory.systemTemp.createTemp('sb-m052-real-');
      addTearDown(() async {
        await getIt.reset();
        await closeTables();
        await SqliteDb.close();
        if (tmp.existsSync()) await tmp.delete(recursive: true);
      });
      Paths.doc = tmp.path;
      final dbDir = Directory('${tmp.path}/store')..createSync();
      await File(
        'test/fixtures/schema/v52_store.db',
      ).copy('${dbDir.path}/${SqliteDb.fileName}');

      await SqliteDb.open(dbDir.path);
      expect(SchemaVersion.stored, 52);

      // Record pre-migration server timestamps to assert unstamped migration.
      final preTimestamps = {
        for (final row
            in SqliteDb.instance.select('SELECT id, updated_at, rev FROM server;'))
          row['id'] as String: (row['updated_at'] as int, row['rev'] as int),
      };

      await Stores.init();
      await SchemaVersion.migrate(kSchemaMigrations);
      expect(SchemaVersion.stored, SchemaVersion.current);

      // Idempotent re-run leaves everything intact.
      await const ServerRoutesMigration().apply();

      final db = SqliteDb.instance;
      expect(db.select('PRAGMA foreign_key_check;'), isEmpty);

      // Exact table set and column shapes match fresh v53 schema.
      final migratedTables = db
          .select("SELECT name FROM sqlite_master WHERE type = 'table';")
          .map((r) => r['name'] as String)
          .where((n) => !n.startsWith('sqlite_') && n != 'kv')
          .toSet();
      expect(migratedTables, freshTables);
      expect(migratedTables, Tables.names.toSet());
      expect(_schemaColumns('server'), freshServerCols);
      expect(_schemaColumns('node'), freshNodeCols);
      expect(_schemaColumns('credential'), freshCredCols);
      expect(_schemaColumns('server_route'), freshRouteCols);
      expect(_schemaColumns('tailscale_account'), freshTsCols);

      // Unstamped: server timestamps & rev unchanged by migration.
      for (final row in db.select('SELECT id, updated_at, rev FROM server;')) {
        final id = row['id'] as String;
        expect((row['updated_at'], row['rev']), preTimestamps[id]);
      }

      final planner = _livePlanner();
      final baseline =
          jsonDecode(
                await File('test/fixtures/route/v52_dial_attempts.json').readAsString(),
              )
              as Map<String, dynamic>;

      // 1. Direct + host key remapped from setting (ignoring conflicting known_host table).
      final direct = Stores.server.fetchOneRaw('direct')!;
      final directCands = planner.candidates(direct);
      expect(directCands, hasLength(1));
      expect((directCands.single.destination as SshNode).host, '10.0.0.1');
      final knownHosts = Stores.setting.sshKnownHostFingerprints.get();
      final directNodeId = directCands.single.destination.id;
      expect(directNodeId, RouteIds.sshNode('direct'));
      expect(knownHosts['$directNodeId::ssh-ed25519'], 'SHA256:ZGlyZWN0');
      expect(knownHosts.containsKey('direct::ssh-ed25519'), isFalse);
      expect(knownHosts.values, isNot(contains('SHA256:table-disagrees')));

      // 2. alter-same-user shares one credential across both SshNodes.
      final alterSame = Stores.server.fetchOneRaw('alter-same-user')!;
      final alterSameCands = planner.candidates(alterSame);
      expect(alterSameCands, hasLength(2));
      expect(
        alterSameCands.map((c) => (c.destination as SshNode).host),
        ['10.0.0.2', 'alt2.example.com'],
      );
      expect(
        (alterSameCands[0].destination as SshNode).credentialId,
        (alterSameCands[1].destination as SshNode).credentialId,
      );

      // 3. alter-other-user creates a second credential with user 'ops'.
      final alterOther = Stores.server.fetchOneRaw('alter-other-user')!;
      final alterOtherCands = planner.candidates(alterOther);
      expect(alterOtherCands, hasLength(2));
      expect(
        alterOtherCands
            .map((c) => (c.credentialOf(c.destination) as route.SshCredential).user),
        ['root', 'ops'],
      );
      expect(
        alterOtherCands.map((c) => (c.destination as SshNode).port),
        [22, 2222],
      );

      // 4. jump-alter-both-ends: jump-a (2 routes: 10.8.0.1 via jump-p, a.example.com via jump-p)
      //    x target (2 routes: 10.0.0.4, t4.example.com) + jump-b (1 route: 10.7.0.1) x target (2)
      //    = 6 routes in exact #2106 relative order.
      final jumpBoth = Stores.server.fetchOneRaw('jump-alter-both-ends')!;
      final jumpBothCands = planner.candidates(jumpBoth);
      expect(jumpBothCands, hasLength(6));
      expect(
        [
          for (final c in jumpBothCands)
            (
              (c.destination as SshNode).host,
              (c.credentialOf(c.destination) as route.SshCredential).user,
              (c.chain[1] as SshNode).host,
            ),
        ],
        [
          ('10.0.0.4', 'root', '10.8.0.1'),
          ('t4.example.com', 'ops', '10.8.0.1'),
          ('10.0.0.4', 'root', 'a.example.com'),
          ('t4.example.com', 'ops', 'a.example.com'),
          ('10.0.0.4', 'root', '10.7.0.1'),
          ('t4.example.com', 'ops', '10.7.0.1'),
        ],
      );
      // jump-a's nodes chain through jump-p.
      expect((jumpBothCands[0].chain[2] as SshNode).host, '10.9.0.1');

      // 5. chain-b and chain-c share jump-a's nodes; chain-b host keys copied to every own SshNode.
      final chainB = Stores.server.fetchOneRaw('chain-b')!;
      final chainC = Stores.server.fetchOneRaw('chain-c')!;
      final chainBCands = planner.candidates(chainB);
      final chainCCands = planner.candidates(chainC);
      expect(chainBCands, hasLength(2));
      expect(chainCCands, hasLength(2));
      expect(chainBCands[0].chain[1].id, chainCCands[0].chain[1].id);
      for (final c in chainBCands) {
        expect(knownHosts['${c.destination.id}::ssh-ed25519'], 'SHA256:Y2hhaW4tYg');
      }

      // 6. proxy-alter: both SSH nodes go via shared ProxyNode p1 with ProxyCredential.
      final proxyAlter = Stores.server.fetchOneRaw('proxy-alter')!;
      final proxyCands = planner.candidates(proxyAlter);
      expect(proxyCands, hasLength(2));
      expect(proxyCands[0].chain[1], isA<ProxyNode>());
      expect(proxyCands[0].chain[1].id, 'p1');
      expect(proxyCands[1].chain[1].id, 'p1');
      final proxyCred =
          proxyCands[0].credentialOf(proxyCands[0].chain[1]) as route.ProxyCredential;
      expect(proxyCred.user, 'proxyuser');
      expect(proxyCred.pwd, 'proxypass');

      // 7. tailscale-alter: SSH (2) + Monitor (2) all via deterministic shared TailscaleNode(t1).
      final tsAlter = Stores.server.fetchOneRaw('tailscale-alter')!;
      final tsCands = planner.candidates(tsAlter);
      expect(tsCands, hasLength(4));
      final tsNodeId = RouteIds.tailscaleNode('t1');
      expect(tsCands.map((c) => c.destination.kind), [
        NodeKind.ssh,
        NodeKind.ssh,
        NodeKind.monitor,
        NodeKind.monitor,
      ]);
      for (final c in tsCands) {
        expect(c.chain[1].id, tsNodeId);
        expect((c.chain[1] as TailscaleNode).accountId, 't1');
      }

      // 8. command-alter: primary via CommandNode enabled; alterUrl disabled direct route.
      final cmdAlter = Stores.server.fetchOneRaw('command-alter')!;
      expect(cmdAlter.routes, hasLength(2));
      expect(cmdAlter.routes[0].enabled, isTrue);
      expect(cmdAlter.routes[1].enabled, isFalse);
      final cmdCands = planner.candidates(cmdAlter);
      expect(cmdCands, hasLength(1));
      expect(cmdCands.single.chain[1], isA<CommandNode>());
      expect(
        (cmdCands.single.chain[1] as CommandNode).command,
        'cloudflared access ssh --hostname %h',
      );

      // 9. through-command-jump: B -> Q where Q has ProxyCommand + alterUrl.
      //    Q's alternate address (q.example.com) is NEVER used as a hop.
      final throughCmdJump = Stores.server.fetchOneRaw('through-command-jump')!;
      final throughCmdCands = planner.candidates(throughCmdJump);
      expect(throughCmdCands, hasLength(1));
      expect((throughCmdCands.single.chain[1] as SshNode).host, '10.5.0.1');
      expect(throughCmdCands.single.chain[2], isA<CommandNode>());

      // 10. tailcat and tailcat-alter.
      final tc = Stores.server.fetchOneRaw('tailcat')!;
      final tcCands = planner.candidates(tc);
      expect(tcCands, hasLength(1));
      expect((tcCands.single.destination as SshNode).host, 'tailcat');
      expect(
        (tcCands.single.chain[1] as TailcatNode).derpMapUrl,
        'https://derp.example.com/derpmap.json',
      );

      final tcAlter = Stores.server.fetchOneRaw('tailcat-alter')!;
      final tcAlterCands = planner.candidates(tcAlter);
      expect(tcAlterCands, hasLength(2));
      expect(tcAlterCands[0].chain[1], isA<TailcatNode>());
      expect(tcAlterCands[1].chain, hasLength(1));
      expect((tcAlterCands[1].destination as SshNode).host, 't11.example.com');

      // 11. master-jump preserves controlPath on jump-m's SshNode.
      final masterJump = Stores.server.fetchOneRaw('master-jump')!;
      final masterCands = planner.candidates(masterJump);
      expect(masterCands, hasLength(2));
      expect(
        (masterCands[0].chain[1] as SshNode).controlPath,
        '~/.ssh/cm-%r@%h:%p',
      );

      // 12. ssh-off (disabled SSH + 2 Monitor URLs), monitor-off, monitor-first (1 Monitor + 2 SSH), local.
      final sshOff = Stores.server.fetchOneRaw('ssh-off')!;
      expect(
        planner.candidates(sshOff).map((c) => c.destination.kind),
        [NodeKind.monitor, NodeKind.monitor],
      );
      expect(sshOff.routes, hasLength(3));

      final monOff = Stores.server.fetchOneRaw('monitor-off')!;
      expect(
        planner.candidates(monOff).map((c) => c.destination.kind),
        [NodeKind.ssh],
      );
      expect(monOff.routes, hasLength(2));

      final monFirst = Stores.server.fetchOneRaw('monitor-first')!;
      expect(
        planner.candidates(monFirst).map((c) => c.destination.kind),
        [NodeKind.monitor, NodeKind.monitor, NodeKind.ssh, NodeKind.ssh],
      );

      final local = Stores.server.fetchOneRaw('local')!;
      final localCands = planner.candidates(local);
      expect(localCands, hasLength(1));
      expect(localCands.single.destination, isA<LocalNode>());

      // 13. pending-proxy and pending-tailscale stay fail-closed via PendingRefs.
      final pendingProxy = Stores.server.fetchOneRaw('pending-proxy')!;
      expect(planner.validate(pendingProxy).hasPendingReference, isTrue);
      final pendingProxyCands = planner.candidates(pendingProxy);
      expect(pendingProxyCands, isNotEmpty);
      expect(pendingProxyCands.every((c) => c.isPending), isTrue);
      expect(Stores.server.pendingProxyIdOf('pending-proxy'), 'p-missing');

      final pendingTs = Stores.server.fetchOneRaw('pending-tailscale')!;
      expect(planner.validate(pendingTs).hasPendingReference, isTrue);
      expect(Stores.server.pendingSshTailscaleIdOf('pending-tailscale'), 't-missing');
      expect(
        Stores.server.pendingMonitorTailscaleIdOf('pending-tailscale'),
        't-missing',
      );

      // 14. bad-alter: malformed `ops@[::1` is discarded on migration (per decision).
      final badAlter = Stores.server.fetchOneRaw('bad-alter')!;
      final badAlterCands = planner.candidates(badAlter);
      expect(badAlterCands, hasLength(1));
      expect((badAlterCands.single.destination as SshNode).host, '10.0.0.20');

      // 15. Cross-check every baseline case's transport order matches the migrated
      //     enabled route destination kinds.
      for (final entry in baseline.entries) {
        final caseId = entry.key;
        final expectedTransports = List<String>.from(
          (entry.value as Map)['transports'] as List,
        );
        final spi = Stores.server.fetchOneRaw(caseId)!;
        final actualKinds = <String>[];
        for (final c in planner.candidates(spi)) {
          final t = switch (c.destination.kind) {
            NodeKind.ssh => 'ssh',
            NodeKind.monitor => 'monitorHttp',
            NodeKind.local => 'local',
            _ => throw StateError('unexpected destination ${c.destination.kind}'),
          };
          if (actualKinds.isEmpty || actualKinds.last != t) {
            actualKinds.add(t);
          }
        }
        expect(
          actualKinds,
          expectedTransports,
          reason: 'transport order mismatch for fixture case $caseId',
        );
      }
    },
  );
}
