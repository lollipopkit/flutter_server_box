import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/bmc_credential.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

/// SHA-256 of a DER certificate, lowercase hex: 64 characters, which is what
/// `certFingerprint` produces and what the column has to hold intact.
const _fingerprint =
    '9c1185a5c5e9fc54612808977ee8f548b2258d31ddadef8e3b1e1b06a1a1e2b7';

/// A [Spi] is six tables now, so the question is whether it survives being
/// taken apart and put back together.
void main() {
  late ServerStore store;

  setUp(() async {
    await openTestDb();
    store = ServerStore();
  });

  tearDown(closeTestDb);

  final richFx = sshServerFixture(
    id: 'srv-1',
    name: 'prod',
    autoConnect: false,
    tags: const ['prod', 'db'],
    envs: const {'TERM': 'xterm', 'LANG': 'C'},
    disabledCmdTypes: const ['sensors'],
    customSystemType: SystemType.linux,
    host: '10.0.0.1',
    port: 2222,
    user: 'admin',
    pwd: 'hunter2',
    alterHost: 'b',
    alterPort: 22,
    alterUser: 'a',
    proxyCommand: 'nc %h %p',
    wolCfg: const WakeOnLanCfg(mac: 'AA:BB:CC:DD:EE:FF', ip: '10.0.0.255'),
    custom: const ServerCustom(
      tempIsCelsius: false,
      netDev: 'eth0',
    ),
  );
  final rich = richFx.spi;

  void saveFixture(RouteServerFixture fx) => store.saveWithOwned(
    fx.spi,
    credentials: fx.credentials,
    nodes: fx.nodes,
  );

  test('a record survives the round trip through six tables', () {
    saveFixture(richFx);
    store.invalidate();
    Stores.node.invalidate();
    Stores.credential.invalidate();

    final got = store.fetchOneRaw('srv-1')!;
    expect(got.name, 'prod');
    expect(got.autoConnect, isFalse);
    expect(got.tags?.toSet(), {
      'prod',
      'db',
    }, reason: 'a tag is membership; the child table keeps no order');
    expect(got.envs, {'TERM': 'xterm', 'LANG': 'C'});
    expect(got.disabledCmdTypes, ['sensors']);
    expect(got.customSystemType, SystemType.linux);
    final sshNode = SpiRouteQuery.primarySshNodeOf(got)!;
    final sshCred = SpiRouteQuery.primarySshCredentialOf(got)!;
    expect(sshNode.host, '10.0.0.1');
    expect(sshNode.port, 2222);
    expect(sshCred.pwd, 'hunter2');
    final viaCmd = Stores.node.fetchOne(sshNode.via!) as CommandNode;
    expect(viaCmd.command, 'nc %h %p');
    expect(got.wolCfg?.mac, 'AA:BB:CC:DD:EE:FF');
    expect(got.custom?.tempIsCelsius, isFalse);

    // Value equality: two reads build two objects from the same rows.
    store.invalidate();
    final again = store.fetchOneRaw('srv-1')!;
    expect(identical(again, got), isFalse);
    expect(again, got);
    expect(again.hashCode, got.hashCode);
  });

  test('a monitor server round trips too', () {
    saveFixture(
      monitorServerFixture(
        id: 'mon',
        name: 'agent',
        url: 'http://h:3770',
        pwd: 'p',
        allowInsecure: true,
      ),
    );
    store.invalidate();
    Stores.node.invalidate();
    Stores.credential.invalidate();

    final got = store.fetchOneRaw('mon')!;
    expect(SpiRouteQuery.primarySshNodeOf(got), isNull);
    final monNode = SpiRouteQuery.enabledMonitorNodesOf(got).single;
    final monCred =
        Stores.credential.fetchOne(monNode.credentialId) as route.MonitorCredential;
    expect(monNode.url.toString(), 'http://h:3770');
    expect(monCred.pwd, 'p');
    expect(monNode.allowInsecure, isTrue);
  });

  test('multiple IdentityFile paths survive the server table', () {
    const paths = ['~/.ssh/work', '~/.ssh/personal'];
    saveFixture(
      sshServerFixture(
        id: 'multi-key',
        name: 'multi-key',
        host: 'host',
        identityFiles: paths,
      ),
    );
    store.invalidate();
    Stores.node.invalidate();
    Stores.credential.invalidate();

    final sshCred = SpiRouteQuery.primarySshCredentialOf(
      store.fetchOneRaw('multi-key')!,
    )!;
    expect(sshCred.identityFiles.firstOrNull, paths.first);
    expect(sshCred.identityFiles, paths);
  });

  group('linked BMC targets', () {
    late BmcCredentialStore creds;
    late BmcTargetStore bmcTargets;

    const cred = BmcCredential(
      id: 'cred-1',
      name: 'rack-a',
      user: 'ADMIN',
      pwd: 'calvin',
    );

    final metalFx = sshServerFixture(
      id: 'metal',
      name: 'r730',
      host: '10.0.0.2',
      port: 22,
      user: 'root',
    );
    final metal = metalFx.spi;

    const target = BmcTarget(
      id: 'bmc-metal',
      name: 'r730',
      addr: 'https://10.0.0.9',
      credId: 'cred-1',
      certSha256: _fingerprint,
      serverId: 'metal',
      tags: ['rack-a'],
    );

    setUp(() {
      creds = BmcCredentialStore();
      bmcTargets = BmcTargetStore();
      creds.put(cred);
      store = ServerStore(bmcTargets: bmcTargets);
    });

    test('round trips linked to a server and resolves via forServer', () {
      saveFixture(metalFx);
      bmcTargets.put(target);
      bmcTargets.invalidate();

      final got = bmcTargets.forServer('metal')!;
      expect(got.addr, 'https://10.0.0.9');
      expect(got.credId, 'cred-1');
      expect(got.certSha256, _fingerprint);
      expect(got.tags, ['rack-a']);
    });

    test('deleting the server unlinks the BMC target instead of deleting it', () {
      saveFixture(metalFx);
      bmcTargets.put(target);

      store.deleteById('metal');
      bmcTargets.invalidate();

      final got = bmcTargets.fetchOneRaw('bmc-metal')!;
      expect(got.serverId, isNull);
      expect(got.addr, 'https://10.0.0.9');
    });

    test('renaming the server id repoints linked BMC targets', () {
      saveFixture(metalFx);
      bmcTargets.put(target);

      store.rename(metal, metal.copyWith(id: 'metal-new'));
      bmcTargets.invalidate();

      expect(bmcTargets.forServer('metal'), isNull);
      expect(bmcTargets.forServer('metal-new')?.id, 'bmc-metal');
    });

    test('deleting the account keeps the BMC target without a credential', () {
      saveFixture(metalFx);
      bmcTargets.put(target);
      creds.deleteById('cred-1');
      bmcTargets.invalidate();

      final got = bmcTargets.fetchOneRaw('bmc-metal')!;
      expect(got.addr, 'https://10.0.0.9');
      expect(got.credId, isNull);
      expect(got.isComplete, isFalse);
    });
  });

  test('what an update drops is really dropped', () {
    saveFixture(richFx);
    final stored = store.fetchOneRaw('srv-1')!;
    store.update(stored, stored.copyWith(tags: ['prod'], envs: null));
    store.invalidate();

    final got = store.fetchOneRaw('srv-1')!;
    expect(got.tags, ['prod'], reason: 'the removed tag is gone');
    expect(got.envs, anyOf(isNull, isEmpty));
  });

  test('deleting takes the child rows with it', () {
    saveFixture(richFx);
    store.deleteById('srv-1');

    for (final t in const [
      'server_tag',
      'server_env',
      'server_route',
      'node',
      'credential',
    ]) {
      expect(
        SqliteDb.instance.select('SELECT count(*) AS n FROM $t;').single['n'],
        0,
        reason: t,
      );
    }
    // And says so, so a peer does not put it back.
    expect(
      SqliteDb.instance
          .select("SELECT count(*) AS n FROM tombstone WHERE row_id='srv-1';")
          .single['n'],
      1,
    );
  });

  test('a write stamps the row for the incremental sync', () {
    saveFixture(richFx);
    final first = SqliteDb.instance
        .select('SELECT updated_at, rev FROM server;')
        .single;
    expect(first['updated_at'], greaterThan(0));

    store.put(rich.copyWith(name: 'renamed'));
    final second = SqliteDb.instance
        .select('SELECT updated_at, rev FROM server;')
        .single;
    expect(
      second['rev'],
      greaterThan(first['rev'] as int),
      reason: 'two edits in one millisecond still differ',
    );
  });

  test('tags are answered by the database', () {
    saveFixture(richFx);
    saveFixture(
      sshServerFixture(
        id: 'srv-2',
        name: 'other',
        tags: const ['prod'],
        host: '10.0.0.2',
        user: 'root',
        port: 22,
      ),
    );

    expect(
      store
          .fetch()
          .where((s) => s.tags?.contains('prod') == true)
          .map((s) => s.id)
          .toList()
        ..sort(),
      ['srv-1', 'srv-2'],
    );
    expect(store.allTags(), ['db', 'prod']);
  });

  test('a jump host that does not exist is not written', () {
    store.saveLegacy(
      const LegacySpiData(
        base: Spi(id: 'srv-1', name: 'prod'),
        ssh: SshCredential(ip: '10.0.0.1', jumpIds: ['nope']),
      ),
      strict: false,
    );
    store.invalidate();
    Stores.node.invalidate();
    expect(SpiRouteQuery.primarySshNodeOf(store.fetchOneRaw('srv-1')!)?.via, isNull);
  });

  group('restoring a backup', () {
    Map<String, dynamic> asStored(LegacySpiData data) => Map<String, dynamic>.from(
      json.decode(json.encode(data.toJson())) as Map,
    );

    const jumper = LegacySpiData(
      base: Spi(id: 'srv-a', name: 'jumper'),
      ssh: SshCredential(
        ip: '10.0.0.10',
        user: 'root',
        port: 22,
        jumpIds: ['srv-b'],
      ),
    );
    const target = LegacySpiData(
      base: Spi(id: 'srv-b', name: 'target'),
      ssh: SshCredential(ip: '10.0.0.11', user: 'root', port: 22),
    );

    test('a jump host named before it arrives is still linked', () {
      // The order a backup lists them in is not the order the rows can be
      // written in: a jump host is a server, so `srv-a` names a row that does
      // not exist yet. Writing the link inline dropped it silently.
      store.replaceAllLegacy([jumper, target]);
      Stores.node.invalidate();

      final targetNodeId =
          SpiRouteQuery.primarySshNodeOf(store.fetchOneRaw('srv-b')!)!.id;
      expect(
        SpiRouteQuery.primarySshNodeOf(store.fetchOneRaw('srv-a')!)?.via,
        targetNodeId,
      );
    });

    test('a backup carrying no timestamps still adds its records', () {
      // Every older envelope is like this. Comparing timestamps first made the
      // absent one a tie against a record this device does not have, and the
      // whole backup restored as nothing.
      final added = store.mergeLegacy({'srv-b': asStored(target)}, force: false);

      expect(added, isTrue);
      expect(store.fetchOneRaw('srv-b')?.name, 'target');
      expect(
        store.timestamps['srv-b'],
        greaterThan(0),
        reason: 'stamped as now, not as older than everything',
      );
    });

    test('a record the backup never knew about is not deleted', () {
      saveFixture(richFx);
      store.mergeLegacy({'srv-b': asStored(target)}, force: false);

      expect(store.fetchOneRaw('srv-1'), isNotNull);
    });

    test('a merged server tombstone stamps cascaded relationship owners', () {
      final snippets = SnippetStore();
      final targetFx = sshServerFixture(
        id: 'srv-b',
        name: 'target',
        host: '10.0.0.11',
      );
      saveFixture(targetFx);
      saveFixture(
        sshServerFixture(
          id: 'srv-a',
          name: 'jumper',
          host: '10.0.0.10',
          via: targetFx.spi.routes.single.nodeId,
        ),
      );
      snippets.put(
        const Snippet(
          id: 'snippet-1',
          name: 'deploy',
          script: 'deploy',
          autoRunOn: ['srv-b'],
        ),
      );
      final oldSnippetRev =
          SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
                'snippet-1',
              ]).single['rev']
              as int;
      final deletedAt =
          store.timestamps.values.reduce((a, b) => a > b ? a : b) + 1;

      store.merge({
        EntityStore.lastModKey: {'srv-b': deletedAt},
      }, force: false);
      store.invalidate();
      Stores.node.invalidate();
      snippets.invalidate();

      // In v53 (#2107), a tombstone for a server whose owned nodes another
      // server still routes through holds the server row locally instead of
      // mutating the dependent server on the receiving side.
      expect(store.fetchOneRaw('srv-b'), isNull);
      expect(
        Stores.node.fetchOne(
          SpiRouteQuery.primarySshNodeOf(store.fetchOneRaw('srv-a')!)!.via!,
        ),
        isNull,
      );
      expect(snippets.fetch().single.autoRunOn, anyOf(isNull, isEmpty));
      expect(
        SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
          'snippet-1',
        ]).single['rev'],
        greaterThan(oldSnippetRev),
      );
      expect(
        SqliteDb.instance
            .select("SELECT held FROM server WHERE id = 'srv-b';")
            .single['held'],
        1,
      );
    });
  });
}
