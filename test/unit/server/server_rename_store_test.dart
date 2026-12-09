
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show ChatMeta, LlmStores;
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/server/port_forward.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/port_forward.dart';
import 'package:server_box/data/store/remote_desktop.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

void main() {
  late ServerStore servers;
  late PortForwardStore forwards;
  late RemoteDesktopStore remoteDesktops;
  late SnippetStore snippets;

  const original = Spi(
    id: 'server-old',
    name: 'production',
    ssh: SshCredential(ip: '10.0.0.1'),
  );
  const jumpOwner = Spi(
    id: 'jump-owner',
    name: 'through-production',
    ssh: SshCredential(ip: '10.0.0.2', jumpIds: ['server-old']),
  );
  const forward = PortForwardConfig(
    id: 'forward-1',
    serverId: 'server-old',
    name: 'postgres',
    type: PortForwardType.local,
    localPort: 15432,
  );
  const remoteDesktop = RemoteDesktopProfile(
    id: 'desktop-1',
    serverId: 'server-old',
    name: 'Windows',
    protocol: RemoteDesktopProtocol.rdp,
    port: 3389,
  );
  const snippet = Snippet(
    id: 'snippet-1',
    name: 'deploy',
    script: 'deploy',
    autoRunOn: ['server-old'],
  );

  setUp(() async {
    await openTestDb();
    forwards = PortForwardStore();
    remoteDesktops = RemoteDesktopStore();
    snippets = SnippetStore();
    servers = ServerStore(
      portForwards: forwards,
      remoteDesktops: remoteDesktops,
      snippets: snippets,
    );
    servers.put(original);
    servers.put(jumpOwner);
    forwards.put(forward);
    remoteDesktops.put(remoteDesktop);
    snippets.put(snippet);
    SqliteDb.instance.execute('INSERT INTO container_host VALUES (?, ?, ?);', [
      original.id,
      'docker',
      'tcp://docker:2375',
    ]);
    SqliteDb.instance.execute('INSERT INTO container_runtime VALUES (?, ?);', [
      original.id,
      'podman',
    ]);
    SqliteDb.instance.execute(
      'INSERT INTO server_dist (server_id, dist, updated_at) VALUES (?, ?, ?);',
      [original.id, 'ubuntu', 1],
    );
    SqliteDb.instance.execute(
      'INSERT INTO benchmark_run '
      '(id, server_id, started_at, status, options, run_dir) '
      'VALUES (?, ?, ?, ?, ?, ?);',
      ['bench-1', original.id, 1, 'running', '{}', '/tmp/yabs-1'],
    );
    SqliteDb.instance.execute(
      'INSERT INTO conn_stat '
      '(id, server_id, server_name, timestamp, result, duration_ms) '
      'VALUES (?, ?, ?, ?, ?, ?);',
      ['stat-1', original.id, original.name, 1, 'success', 5],
    );
    // A chat of the server's terminals, which lists it by the server's id.
    LlmStores.chat.put(
      ChatMeta(
        id: 'chat-1',
        updatedAt: DateTime(2026),
        scope: 'terminal:${original.id}',
      ),
    );
  });

  tearDown(closeTestDb);

  test('renaming moves every dependent row in one committed state', () async {
    // Prime the caches that a raw foreign-key update used to leave stale.
    expect(forwards.fetch().single.serverId, original.id);
    expect(remoteDesktops.fetch().single.serverId, original.id);
    expect(snippets.fetch().single.autoRunOn, [original.id]);
    final forwardChanged = forwards.watch().first;
    final remoteDesktopChanged = remoteDesktops.watch().first;
    final snippetChanged = snippets.watch().first;

    final oldForwardRev =
        SqliteDb.instance.select('SELECT rev FROM port_forward WHERE id = ?;', [
              forward.id,
            ]).single['rev']
            as int;
    final oldSnippetRev =
        SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
              snippet.id,
            ]).single['rev']
            as int;
    final oldRemoteDesktopRev =
        SqliteDb.instance.select(
              'SELECT rev FROM remote_desktop_profile WHERE id = ?;',
              [remoteDesktop.id],
            ).single['rev']
            as int;
    final oldNodeRevs = {
      for (final row in SqliteDb.instance.select(
        'SELECT id, rev FROM node WHERE owner_server_id = ?;',
        [original.id],
      ))
        row['id'] as String: row['rev'] as int,
    };
    const hostKeyFp = 'SHA256:cmVuYW1l';
    Stores.setting.sshKnownHostFingerprints.put({
      '${RouteIds.sshNode(original.id)}::ssh-ed25519': hostKeyFp,
    });

    final replacement = original.copyWith(id: 'server-new');
    servers.rename(original, replacement);
    await Future.wait([
      forwardChanged,
      remoteDesktopChanged,
      snippetChanged,
    ]).timeout(const Duration(seconds: 1));

    expect(servers.fetchOneRaw(original.id), isNull);
    expect(
      servers.fetchOneRaw(replacement.id)!.sameConfigAs(replacement),
      isTrue,
    );
    expect(forwards.fetch().single.serverId, replacement.id);
    expect(remoteDesktops.fetch().single.serverId, replacement.id);
    expect(snippets.fetch().single.autoRunOn, [replacement.id]);
    expect(
      SqliteDb.instance
          .select('SELECT server_id FROM container_host;')
          .single['server_id'],
      replacement.id,
    );
    expect(
      SqliteDb.instance
          .select('SELECT server_id FROM container_runtime;')
          .single['server_id'],
      replacement.id,
    );
    expect(
      SqliteDb.instance
          .select('SELECT server_id FROM conn_stat;')
          .single['server_id'],
      replacement.id,
    );
    // Left out of the carried tables, these were cascaded away by the delete
    // that ends a rename: the recorded distribution, and the whole benchmark
    // history including a row naming a directory with a live run in it.
    expect(
      SqliteDb.instance
          .select('SELECT server_id FROM server_dist;')
          .single['server_id'],
      replacement.id,
    );
    expect(
      SqliteDb.instance
          .select('SELECT server_id, run_dir FROM benchmark_run;')
          .single['server_id'],
      replacement.id,
    );
    expect(servers.fetchOneRaw(jumpOwner.id)?.ssh?.jumpIds, [replacement.id]);

    expect(
      LlmStores.chat.fetch('chat-1')?.scope,
      'terminal:${replacement.id}',
    );

    expect(
      SqliteDb.instance.select('SELECT rev FROM port_forward WHERE id = ?;', [
        forward.id,
      ]).single['rev'],
      greaterThan(oldForwardRev),
    );
    expect(
      SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
        snippet.id,
      ]).single['rev'],
      greaterThan(oldSnippetRev),
    );
    expect(
      SqliteDb.instance.select(
        'SELECT rev FROM remote_desktop_profile WHERE id = ?;',
        [remoteDesktop.id],
      ).single['rev'],
      greaterThan(oldRemoteDesktopRev),
    );
    expect(
      servers.fetchOneRaw(jumpOwner.id)?.ssh?.resolvedJumpIds,
      [replacement.id],
    );
    final movedNodes = SqliteDb.instance.select(
      'SELECT id, rev FROM node WHERE owner_server_id = ?;',
      [replacement.id],
    );
    expect(movedNodes, isNotEmpty);
    for (final row in movedNodes) {
      final nid = row['id'] as String;
      if (oldNodeRevs.containsKey(nid)) {
        expect(row['rev'] as int, greaterThan(oldNodeRevs[nid]!));
      }
    }
    final newSshNodeIds = servers.sshNodeIdsOf(replacement.id);
    expect(newSshNodeIds, isNotEmpty);
    final knownAfter = Stores.setting.sshKnownHostFingerprints.get();
    for (final nid in newSshNodeIds) {
      expect(knownAfter['$nid::ssh-ed25519'], hostKeyFp);
    }
    expect(
      SqliteDb.instance.select(
        "SELECT count(*) AS n FROM tombstone WHERE tbl = 'server' AND row_id = ?;",
        [original.id],
      ).single['n'],
      1,
    );
  });

  test('a failed replacement rolls the original graph back', () {
    // A second chat of the server, whose write alone is refused: the failure
    // comes after the rename's other writes and after the first chat's new
    // scope, which has to be undone with them.
    LlmStores.chat.put(
      ChatMeta(
        id: 'chat-2',
        // Older than chat-1, so listed, and moved, after it.
        updatedAt: DateTime(2025),
        scope: 'terminal:${original.id}',
      ),
    );
    for (final op in ['INSERT', 'UPDATE']) {
      SqliteDb.instance.execute('''
        CREATE TRIGGER refuse_chat_$op BEFORE $op ON kv
        WHEN NEW.store = 'chats' AND NEW.key = 'chat-2'
        BEGIN SELECT RAISE(ABORT, 'refused'); END;
      ''');
    }

    expect(
      () => servers.rename(original, original.copyWith(id: 'server-new')),
      throwsA(isA<StateError>()),
    );
    for (final id in ['chat-1', 'chat-2']) {
      expect(LlmStores.chat.fetch(id)?.scope, 'terminal:${original.id}', reason: id);
    }

    servers.dropCache();
    expect(
      servers.fetchOneRaw(original.id)!.sameConfigAs(original),
      isTrue,
    );
    expect(forwards.forServer(original.id), [forward]);
    expect(remoteDesktops.forServer(original.id), [remoteDesktop]);
    expect(snippets.fetch().single.autoRunOn, [original.id]);
    expect(
      SqliteDb.instance.select(
        'SELECT count(*) AS n FROM server WHERE id = ?;',
        ['server-new'],
      ).single['n'],
      0,
    );
  });

  test(
    'direct deletion invalidates child caches and stamps removed links',
    () async {
      expect(forwards.fetch(), [forward]);
      expect(remoteDesktops.fetch(), [remoteDesktop]);
      expect(snippets.fetch().single.autoRunOn, [original.id]);
      final forwardChanged = forwards.watch().first;
      final remoteDesktopChanged = remoteDesktops.watch().first;
      final snippetChanged = snippets.watch().first;
      final oldSnippetRev =
          SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
                snippet.id,
              ]).single['rev']
              as int;

      servers.deleteById(original.id);
      await Future.wait([
        forwardChanged,
        remoteDesktopChanged,
        snippetChanged,
      ]).timeout(const Duration(seconds: 1));

      expect(forwards.fetch(), isEmpty);
      expect(remoteDesktops.fetch(), isEmpty);
      expect(
        SqliteDb.instance.select(
          'SELECT count(*) AS n FROM tombstone '
          "WHERE tbl = 'remote_desktop_profile' AND row_id = ?;",
          [remoteDesktop.id],
        ).single['n'],
        1,
      );
      expect(snippets.fetch().single.autoRunOn, anyOf(isNull, isEmpty));
      expect(
        SqliteDb.instance.select('SELECT rev FROM snippet WHERE id = ?;', [
          snippet.id,
        ]).single['rev'],
        greaterThan(oldSnippetRev),
      );
      expect(
        servers.fetchOneRaw(jumpOwner.id)?.ssh?.jumpIds,
        anyOf(isNull, isEmpty),
      );
    },
  );

  test('a column this build does not know moves with the row', () {
    // As a newer build's step leaves it: `SchemaVersion.readsAhead`.
    final db = SqliteDb.instance;
    db.execute("ALTER TABLE server ADD COLUMN future TEXT NOT NULL DEFAULT '';");
    db.execute("UPDATE server SET future = 'kept' WHERE id = ?;", [original.id]);

    servers.invalidate();
    final stored = servers.fetchOne(original.id)!;
    servers.rename(stored, stored.copyWith(id: 'server-new', name: 'renamed'));

    final rows = db.select('SELECT id, name, future FROM server WHERE id IN (?, ?);', [original.id, 'server-new']);
    expect(rows.map((r) => (r['id'], r['name'], r['future'])), [('server-new', 'renamed', 'kept')]);
  });

  test('a stale edit neither renames nor updates over a newer row', () {
    final newer = original.copyWith(name: 'production-2');
    servers.update(original, newer);

    expect(
      () => servers.rename(original, original.copyWith(id: 'server-new')),
      throwsA(isA<ServerChangedConcurrently>()),
    );
    expect(
      () => servers.update(original, original.copyWith(name: 'stale')),
      throwsA(isA<ServerChangedConcurrently>()),
    );
    expect(servers.keys(), isNot(contains('server-new')));
    expect(servers.fetchOne(original.id)!.sameConfigAs(newer), isTrue);
  });
}
