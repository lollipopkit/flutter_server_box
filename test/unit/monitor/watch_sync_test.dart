import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/service/watch_sync.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

/// The watch app parses this payload (`PhoneConnMgr.parse`) and has no way to
/// ask for a correction, so its shape is the contract between two processes on
/// two devices that update independently.
void main() {
  const addr = 'https://10.0.0.1:3770';

  /// A fixed point to measure expiry against, so these never depend on when
  /// they run.
  final now = DateTime.utc(2026, 8, 26, 12);

  int inDays(int days) =>
      now.add(Duration(days: days)).millisecondsSinceEpoch ~/ 1000;

  /// A token that is comfortably in date for [endpoint].
  ScopedToken tok(String token, {String endpoint = addr}) => ScopedToken(
    token: token,
    endpoint: endpoint,
    expiresAt: inDays(90),
  );

  RouteServerFixture monitorBundle({
    required String id,
    required String name,
    String addr = addr,
    String? fallbackAddr,
    String? pwd = 'secret',
    String? certSha256,
    bool allowInsecure = false,
  }) {
    final credId = '$id:mon-cred';
    final nodeId = RouteIds.monitorNode(id);
    final creds = <route.Credential>[
      route.MonitorCredential(id: credId, ownerServerId: id, pwd: pwd),
    ];
    final nodes = <Node>[
      MonitorNode(
        id: nodeId,
        ownerServerId: id,
        url: Uri.parse(addr.trim()),
        credentialId: credId,
        certSha256: certSha256,
        allowInsecure: allowInsecure,
      ),
    ];
    final routes = <ServerRoute>[ServerRoute(nodeId: nodeId)];
    if (fallbackAddr != null && fallbackAddr.trim().isNotEmpty) {
      final altId = RouteIds.monitorNodeAlt(id);
      nodes.add(
        MonitorNode(
          id: altId,
          ownerServerId: id,
          url: Uri.parse(fallbackAddr.trim()),
          credentialId: credId,
          certSha256: certSha256,
          allowInsecure: allowInsecure,
        ),
      );
      routes.add(ServerRoute(nodeId: altId));
    }
    return (
      spi: Spi(id: id, name: name, routes: routes),
      nodes: nodes,
      credentials: creds,
    );
  }

  Spi monitorSpi({
    required String id,
    required String name,
    String addr = addr,
    String? fallbackAddr,
    String? pwd = 'secret',
    String? certSha256,
    bool allowInsecure = false,
  }) => monitorBundle(
    id: id,
    name: name,
    addr: addr,
    fallbackAddr: fallbackAddr,
    pwd: pwd,
    certSha256: certSha256,
    allowInsecure: allowInsecure,
  ).save();

  DirectMonitorEndpoint endpointOf(RouteServerFixture bundle) =>
      SpiRouteQuery.directMonitorEndpointsOf(
        bundle.spi,
        nodesById: bundle.nodesById,
        credentialsById: bundle.credentialsById,
      ).single;

  Map<String, dynamic> payload({
    required List<String> selectedIds,
    List<Spi> servers = const [],
    Map<String, ScopedToken> tokens = const {},
    int stamp = 1,
  }) {
    return WatchSync.payloadFrom(
      selectedIds: selectedIds,
      lookup: (id) => servers.where((e) => e.id == id).firstOrNull,
      tokens: tokens,
      stamp: stamp,
    );
  }

  Map<String, ScopedToken> reusable({
    required List<String> serverIds,
    required List<Spi> servers,
    required Map<String, ScopedToken> existing,
  }) {
    return reusableScopedTokens(
      serverIds: serverIds,
      lookup: (id) => servers.where((e) => e.id == id).firstOrNull,
      existing: existing,
      now: now,
    );
  }

  group('the payload the watch is handed', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    test('carries the plaintext opt-in, which the watch checks before sending '
        'the token', () {
      final result = payload(
        selectedIds: ['a', 'b'],
        servers: [
          monitorSpi(id: 'a', name: 'Plain', addr: 'http://10.0.0.9:3770',
              allowInsecure: true),
          monitorSpi(id: 'b', name: 'Default', addr: 'http://10.0.0.8:3770'),
        ],
        tokens: {'a': tok('t-a', endpoint: 'http://10.0.0.9:3770'),
                 'b': tok('t-b', endpoint: 'http://10.0.0.8:3770')},
      );

      final servers = (result['servers'] as List).cast<Map<String, Object?>>();
      expect(servers.map((e) => e['allowInsecure']), [true, false]);
    });

    test('carries what it needs to reach the agent', () {
      final result = payload(
        selectedIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'Home', certSha256: 'abababababababababababababababababababababababababababababababab')],
        tokens: {'a': tok('watch-token')},
      );

      expect(result['v'], 3);
      expect(result['servers'], [
        {
          'id': 'a',
          'name': 'Home',
          'addr': addr,
          'token': 'watch-token',
          'expiresAt': inDays(90),
          'certSha256': 'abababababababababababababababababababababababababababababababab',
          'allowInsecure': false,
          'endpoints': [
            {
              'nodeId': RouteIds.monitorNode('a'),
              'addr': addr,
              'token': 'watch-token',
              'expiresAt': inDays(90),
              'certSha256': 'abababababababababababababababababababababababababababababababab',
              'allowInsecure': false,
            },
          ],
        },
      ]);
      final server = (result['servers'] as List).single as Map;
      expect(server.containsKey('user'), isFalse);
      expect(server.containsKey('pwd'), isFalse);
    });

    test('carries the fallback, and leaves the key out when there is none', () {
      final result = payload(
        selectedIds: ['a', 'b'],
        servers: [
          monitorSpi(id: 'a', name: 'Two', fallbackAddr: ' https://100.64.0.1:3770 '),
          monitorSpi(id: 'b', name: 'One'),
        ],
        tokens: {'a': tok('t-a'), 'b': tok('t-b')},
      );

      final servers = (result['servers'] as List).cast<Map<String, Object?>>();
      expect(servers.first['fallbackAddr'], 'https://100.64.0.1:3770');
      expect(servers.last.containsKey('fallbackAddr'), isFalse);
    });

    test('keeps the selection order, which is the order of the pages', () {
      final result = payload(
        selectedIds: ['c', 'a', 'b'],
        servers: [
          monitorSpi(id: 'a', name: 'A'),
          monitorSpi(id: 'b', name: 'B'),
          monitorSpi(id: 'c', name: 'C'),
        ],
        tokens: {'a': tok('a-token'), 'b': tok('b-token'), 'c': tok('c-token')},
      );

      final names = (result['servers'] as List).map((e) => e['name']).toList();
      expect(names, ['C', 'A', 'B']);
    });

    test('drops a picked server that no longer exists', () {
      final result = payload(
        selectedIds: ['gone', 'a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        tokens: {'a': tok('a-token')},
      );

      expect((result['servers'] as List).single['id'], 'a');
    });

    test('drops a picked server that lost its monitor config', () {
      // The watch has no SSH client, so an SSH-only server is an entry it could
      // never load — worse than not being listed at all.
      final result = payload(
        selectedIds: ['ssh', 'a'],
        servers: [
          seedSshServer(name: 'SSH only', id: 'ssh', host: '10.0.0.9'),
          monitorSpi(id: 'a', name: 'A'),
        ],
        tokens: {'a': tok('a-token'), 'ssh': tok('ssh-token')},
      );

      expect((result['servers'] as List).single['id'], 'a');
    });

    test('drops a server whose monitor address is blank', () {
      final result = payload(
        selectedIds: ['blank'],
        servers: [monitorSpi(id: 'blank', name: 'Blank', addr: '   ')],
        tokens: {'blank': tok('blank-token')},
      );

      expect(result['servers'], isEmpty);
    });

    test('drops a server when no scoped token could be issued', () {
      final result = payload(
        selectedIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A', pwd: '')],
      );

      expect(result['servers'], isEmpty);
    });

    test('trims the address so the watch can append paths to it', () {
      final result = payload(
        selectedIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A', addr: '  $addr ')],
        tokens: {'a': tok('a-token')},
      );

      expect((result['servers'] as List).single['addr'], addr);
    });

    test('no longer carries the pre-v2 url list', () {
      // It named the agent's Go-compat endpoint, which the agent answers 410
      // on. Emitting it would give an un-updated watch something that fails a
      // moment later instead of a list that is honestly empty.
      final result = payload(selectedIds: const []);

      expect(result.containsKey('urls'), isFalse);
      expect(result['servers'], isEmpty);
    });

    test('carries the stamp the watch orders deliveries by', () {
      // WatchConnectivity orders nothing between a queued userInfo, the
      // application context and a reply to `requestData`, so the watch drops a
      // payload older than the one it has already applied. Without this it can
      // only be told what arrived last, which is not the same as current.
      final result = payload(selectedIds: const [], stamp: 1737000000000);

      expect(result['ts'], 1737000000000);
    });
  });

  group('deciding which tokens survive a rebuild', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    test('reuses one only for the endpoint that issued it', () {
      // A token is meaningful against one agent. Point the server somewhere
      // else and the held credential is not stale, it is the wrong agent's.
      final servers = [
        monitorSpi(id: 'same', name: 'Same', addr: 'https://host:3770/'),
        monitorSpi(id: 'changed', name: 'Changed', addr: 'https://new:3770'),
      ];

      final result = reusable(
        serverIds: ['same', 'changed'],
        servers: servers,
        existing: {
          'same': tok('same-token', endpoint: 'https://host:3770'),
          'changed': tok('old-token', endpoint: 'https://old:3770'),
        },
      );

      expect(result.keys, ['same']);
      expect(result['same']!.token, 'same-token');
    });

    test('a trailing slash is the same endpoint', () {
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A', addr: '$addr/')],
        existing: {'a': tok('a-token')},
      );

      expect(result.keys, ['a']);
    });

    test('replaces one close enough to expiry to lapse before the next push', () {
      // The agent issues these for 90 days and this app only rebuilds the set
      // when something asks it to — a launch, a server edit, a watch
      // reconnecting. Holding a token to its last day means the first of those
      // to fall on the wrong side leaves the watch answering 401, on a device
      // with nothing to report it to and no way to renew for itself.
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        existing: {
          'a': ScopedToken(
            token: 'nearly-done',
            endpoint: addr,
            expiresAt: inDays(13),
          ),
        },
      );

      expect(result, isEmpty);
    });

    test('keeps one still comfortably in date', () {
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        existing: {
          'a': ScopedToken(
            token: 'plenty-left',
            endpoint: addr,
            expiresAt: inDays(15),
          ),
        },
      );

      expect(result.keys, ['a']);
    });

    test('replaces one already expired', () {
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        existing: {
          'a': ScopedToken(
            token: 'gone',
            endpoint: addr,
            expiresAt: inDays(-1),
          ),
        },
      );

      expect(result, isEmpty);
    });

    test('replaces one whose expiry was never recorded', () {
      // What every install carries today: the agent has always answered with
      // `expires_at` and this app threw it away, so the held token had no
      // deadline attached and was reused forever. Treating "unknown" as due
      // is what gets such an install onto a known expiry, at the cost of one
      // request per server, once.
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        existing: {
          'a': const ScopedToken(token: 'undated', endpoint: addr),
        },
      );

      expect(result, isEmpty);
    });

    test('has nothing to reuse for a server that lost its monitor', () {
      final result = reusable(
        serverIds: ['ssh'],
        servers: [seedSshServer(name: 'SSH only', id: 'ssh', host: '10.0.0.9')],
        existing: {'ssh': tok('ssh-token')},
      );

      expect(result, isEmpty);
    });

    test('an empty token is never reusable', () {
      final result = reusable(
        serverIds: ['a'],
        servers: [monitorSpi(id: 'a', name: 'A')],
        existing: {'a': tok('')},
      );

      expect(result, isEmpty);
    });
  });

  group('the revision snapshots are stamped with', () {
    test('never repeats, even called faster than the clock moves', () {
      // The watch treats an equal revision as already seen, so two snapshots
      // sharing one would silently drop the second. A thousand in a row take
      // well under a millisecond.
      final seen = [for (var i = 0; i < 1000; i++) WatchSync.nextRevision()];

      expect(seen.toSet().length, seen.length);
    });

    test('increases, so a later snapshot always outranks an earlier one', () {
      // Which is the whole point: the payload built from the newer selection
      // has to win regardless of which one finishes its token requests first.
      final first = WatchSync.nextRevision();
      final second = WatchSync.nextRevision();
      final third = WatchSync.nextRevision();

      expect(second, greaterThan(first));
      expect(third, greaterThan(second));
    });

    test('starts from the clock, so a restart does not look like the past', () {
      // A counter from zero would be older than everything the watch had
      // already applied, and every payload after a relaunch would be dropped.
      final before = DateTime.now().millisecondsSinceEpoch;

      expect(WatchSync.nextRevision(), greaterThanOrEqualTo(before));
    });
  });

  group('the client id a token is scoped to', () {
    test('names the server, so one can be revoked without the others', () {
      expect(WatchSync.watchClientId('abc'), 'watch:abc');
    });
  });

  group('per-server revoke/issue coordination', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    List<Map<String, dynamic>> payloadServers(Map<String, dynamic> p) =>
        ((p['servers'] as List?) ?? const []).cast<Map<String, dynamic>>();

    for (final firstSucceeds in [true, false]) {
      test('a stale DELETE result (success=$firstSucceeds) leaves the new '
          'request its own attempts', () async {
        final server = monitorSpi(id: 'a', name: 'Alpha');
        final first = Completer<void>();
        final lastAttempt = Completer<void>();
        var attempts = 0;
        final sync = WatchSync.forTest(
          readContext: () async => null,
          writeContext: (_) async {},
          issueToken: (_, _) async => tok('unexpected'),
          revokeToken: (_, _) {
            attempts++;
            if (attempts == 1) return first.future;
            if (attempts == 4) lastAttempt.complete();
            return Future.error(StateError('monitor unreachable'));
          },
        );
        addTearDown(sync.dispose);

        sync.updateExclusions(['a']);
        expect(attempts, 1);
        sync.revokeEditedServer(server);
        if (firstSucceeds) {
          first.complete();
        } else {
          first.completeError(StateError('stale failure'));
        }
        await lastAttempt.future.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(Duration.zero);

        expect(attempts, 4);
        expect(sync.hasPendingRevokeFor('a'), isFalse);
      });
    }

    test('an exclusion during a backstop DELETE prevents a replacement mint',
        () async {
      const movedAddr = 'https://10.0.0.2:3770';
      final original = monitorSpi(id: 'a', name: 'Alpha');
      final movedBundle = monitorBundle(
        id: 'a',
        name: 'Alpha',
        addr: movedAddr,
      );
      final releaseBackstop = Completer<void>();
      final attempts = <String>[];
      var issueCalls = 0;
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => payload(
          selectedIds: ['a'],
          servers: [original],
          tokens: {'a': tok('original')},
        ),
        writeContext: (_) async {},
        issueEndpointToken: (_, ep, _) async {
          issueCalls++;
          return tok('unexpected', endpoint: ep.endpoint);
        },
        revokeEndpointToken: (_, ep, _, endpointOverride) async {
          attempts.add(endpointOverride ?? ep.url);
          if (attempts.length == 1) await releaseBackstop.future;
        },
      );
      addTearDown(sync.dispose);

      expect(payloadServers(await sync.buildPayload()).single['token'], 'original');
      movedBundle.save();
      expect(payloadServers(await sync.buildPayload()), isEmpty);
      expect(attempts, [addr]);
      sync.updateExclusions(['a']);
      releaseBackstop.complete();
      await Future<void>.delayed(Duration.zero);

      expect(attempts, [addr, movedAddr]);
      expect(issueCalls, 0);
    });

    test('a discarded mint revokes its endpoint alongside a different edit '
        'revoke after the monitor is removed', () async {
      const movedAddr = 'https://10.0.0.2:3770';
      monitorSpi(id: 'a', name: 'Alpha', pwd: 'first');
      final movedBundle = monitorBundle(
        id: 'a',
        name: 'Alpha',
        addr: movedAddr,
        pwd: 'second',
      );
      final movedEp = endpointOf(movedBundle);
      final mint = Completer<ScopedToken>();
      final revokes = <(String, String?)>[];
      var issueCalls = 0;
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => null,
        writeContext: (_) async {},
        issueEndpointToken: (_, _, _) {
          issueCalls++;
          return mint.future;
        },
        revokeEndpointToken: (_, ep, _, endpointOverride) async {
          revokes.add((endpointOverride ?? ep.url, ep.pwd));
        },
      );
      addTearDown(sync.dispose);

      expect(payloadServers(await sync.buildPayload()), isEmpty);
      expect(issueCalls, 1);
      seedSshServer(id: 'a', name: 'Alpha', host: '10.0.0.2');
      sync.revokeEndpoint(movedBundle.spi, movedEp);
      expect(sync.hasPendingRevokeFor('a'), isTrue);
      expect(payloadServers(await sync.buildPayload()), isEmpty);
      mint.complete(tok('stale'));
      await Future<void>.delayed(Duration.zero);

      expect(revokes, [(movedAddr, 'second'), (addr, 'first')]);
      expect(issueCalls, 1);
      expect(sync.hasPendingRevokeFor('a'), isFalse);
    });

    testWidgets('a retry timer at the credential deadline sends no DELETE',
        (tester) async {
      monitorSpi(id: 'a', name: 'Alpha');
      var currentTime = now;
      var attempts = 0;
      final sync = WatchSync.forTest(
        now: () => currentTime,
        readContext: () async => null,
        writeContext: (_) async {},
        issueToken: (_, _) async => tok('unexpected'),
        revokeToken: (_, _) async {
          attempts++;
          throw StateError('monitor unreachable');
        },
        revokeRetryDelay: const Duration(seconds: 3),
        revokeCredentialTtl: const Duration(seconds: 5),
      );
      addTearDown(sync.dispose);

      sync.updateExclusions(['a']);
      await tester.pump();
      expect(attempts, 1);
      currentTime = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      expect(attempts, 2);
      currentTime = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 2));
      expect(attempts, 2);
      expect(sync.hasPendingRevokeFor('a'), isFalse);
    });

    test('a mint without an expiry does not schedule another mint', () async {
      monitorSpi(id: 'a', name: 'Alpha');
      var issueCalls = 0;
      final writes = <Map<String, dynamic>>[];
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => null,
        writeContext: (payload) async => writes.add(payload),
        issueToken: (_, endpoint) async {
          issueCalls++;
          if (issueCalls > 1) throw StateError('unexpected second mint');
          return ScopedToken(token: 'no-expiry', endpoint: endpoint);
        },
        revokeToken: (_, _) async {},
      );
      addTearDown(sync.dispose);

      await sync.push();
      await Future<void>.delayed(Duration.zero);

      expect(issueCalls, 1);
      expect(payloadServers(writes.single), isEmpty);
    });

    test(
      're-including a server while its revoke is in flight never reuses the '
      'old token, issues only after revoke settles, and does not block others',
      () async {
        monitorSpi(
          id: 'a',
          name: 'Alpha',
          addr: 'https://10.0.0.1:3770',
        );
        monitorSpi(
          id: 'b',
          name: 'Beta',
          addr: 'https://10.0.0.2:3770',
        );

        final futureExpiry =
            DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
            1000;
        Map<String, dynamic>? context = {
          'v': 3,
          'rev': 1,
          'servers': [
            {
              'id': 'a',
              'name': 'Alpha',
              'addr': 'https://10.0.0.1:3770',
              'token': 'tok-a-old',
              'expiresAt': futureExpiry,
              'endpoints': [
                {
                  'nodeId': RouteIds.monitorNode('a'),
                  'addr': 'https://10.0.0.1:3770',
                  'token': 'tok-a-old',
                  'expiresAt': futureExpiry,
                },
              ],
            },
            {
              'id': 'b',
              'name': 'Beta',
              'addr': 'https://10.0.0.2:3770',
              'token': 'tok-b-old',
              'expiresAt': futureExpiry,
              'endpoints': [
                {
                  'nodeId': RouteIds.monitorNode('b'),
                  'addr': 'https://10.0.0.2:3770',
                  'token': 'tok-b-old',
                  'expiresAt': futureExpiry,
                },
              ],
            },
          ],
        };

        final events = <String>[];
        final revokeAStarted = Completer<void>();
        final releaseRevokeA = Completer<void>();
        final deliveredNewA = Completer<Map<String, dynamic>>();
        final deliveredPayloads = <Map<String, dynamic>>[];
        var issuedForA = 0;

        final sync = WatchSync.forTest(
          readContext: () async => context,
          writeContext: (payload) async {
            context = payload;
            deliveredPayloads.add(payload);
            final aRow = payloadServers(payload)
                .where((e) => e['id'] == 'a')
                .firstOrNull;
            if (aRow?['token'] == 'tok-a-new' && !deliveredNewA.isCompleted) {
              deliveredNewA.complete(payload);
            }
          },
          issueToken: (spi, endpoint) async {
            events.add('issue:${spi.id}');
            if (spi.id == 'a') issuedForA++;
            return ScopedToken(
              token: 'tok-${spi.id}-new',
              endpoint: endpoint,
              expiresAt: futureExpiry,
            );
          },
          revokeToken: (spi, endpoint) async {
            events.add('revoke-start:${spi.id}');
            if (spi.id == 'a') {
              if (!revokeAStarted.isCompleted) revokeAStarted.complete();
              await releaseRevokeA.future;
            }
            events.add('revoke-done:${spi.id}');
          },
        );
        addTearDown(sync.dispose);

        // 1. Exclude A: persisted immediately, revoke starts in background.
        sync.updateExclusions(['a']);
        expect(Stores.setting.watchExcludedServerIds.fetch(), ['a']);
        await revokeAStarted.future.timeout(const Duration(seconds: 2));

        // 2. Re-include A while its revoke is still suspended.
        sync.updateExclusions([]);
        expect(Stores.setting.watchExcludedServerIds.fetch(), isEmpty);

        // 3. Trigger both normal push and watch `requestData` while A's revoke
        // is still in flight.
        await sync.push().timeout(const Duration(seconds: 2));
        final onAsk = await sync
            .handleWatchMessage({'action': 'requestData'})
            .timeout(const Duration(seconds: 2));

        // Old token for A must never be republished, A must not be issued yet,
        // and B must continue to be delivered without waiting on A.
        for (final p in [...deliveredPayloads, onAsk]) {
          final rows = payloadServers(p);
          expect(
            rows.where((e) => e['token'] == 'tok-a-old'),
            isEmpty,
            reason: 'revoking/revoked token must not be reused from context',
          );
          expect(
            rows.where((e) => e['id'] == 'b').single['token'],
            'tok-b-old',
          );
        }
        expect(issuedForA, 0);

        // 4. Release A's revoke: follow-up push now mints and delivers tok-a-new.
        releaseRevokeA.complete();
        final finalPayload = await deliveredNewA.future.timeout(
          const Duration(seconds: 2),
        );

        expect(issuedForA, 1);
        expect(
          events.indexOf('revoke-done:a'),
          lessThan(events.indexOf('issue:a')),
        );
        final finalA = payloadServers(finalPayload)
            .where((e) => e['id'] == 'a')
            .single;
        expect(finalA['token'], 'tok-a-new');
        expect(
          finalPayload['ts'] as int,
          greaterThan(onAsk['ts'] as int),
        );
      },
    );

    test(
      'a server that remains excluded is never re-issued after revoke finishes',
      () async {
        monitorSpi(
          id: 'a',
          name: 'Alpha',
          addr: 'https://10.0.0.1:3770',
        );

        final futureExpiry =
            DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
            1000;
        Map<String, dynamic>? context = {
          'v': 3,
          'rev': 1,
          'servers': [
            {
              'id': 'a',
              'name': 'Alpha',
              'addr': 'https://10.0.0.1:3770',
              'token': 'tok-a-old',
              'expiresAt': futureExpiry,
            },
          ],
        };

        final revokeAStarted = Completer<void>();
        final releaseRevokeA = Completer<void>();
        final postRevokeWrite = Completer<Map<String, dynamic>>();
        var revoked = false;
        var issuedForA = 0;

        final sync = WatchSync.forTest(
          readContext: () async => context,
          writeContext: (payload) async {
            context = payload;
            if (revoked && !postRevokeWrite.isCompleted) {
              postRevokeWrite.complete(payload);
            }
          },
          issueToken: (spi, endpoint) async {
            if (spi.id == 'a') issuedForA++;
            return ScopedToken(
              token: 'tok-a-unexpected',
              endpoint: endpoint,
              expiresAt: futureExpiry,
            );
          },
          revokeToken: (spi, endpoint) async {
            if (!revokeAStarted.isCompleted) revokeAStarted.complete();
            await releaseRevokeA.future;
            revoked = true;
          },
        );
        addTearDown(sync.dispose);

        sync.updateExclusions(['a']);
        await revokeAStarted.future.timeout(const Duration(seconds: 2));

        releaseRevokeA.complete();
        final delivered = await postRevokeWrite.future.timeout(
          const Duration(seconds: 2),
        );

        expect(issuedForA, 0);
        expect(payloadServers(delivered), isEmpty);
      },
    );

    test(
      'an offline monitor minting slowly does not block publishing other servers',
      () async {
        monitorSpi(
          id: 'a',
          name: 'Alpha',
          addr: 'https://10.0.0.1:3770',
        );
        monitorSpi(
          id: 'b',
          name: 'Beta',
          addr: 'https://10.0.0.2:3770',
        );

        final futureExpiry =
            DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
            1000;
        Map<String, dynamic>? context;

        final issueAStarted = Completer<void>();
        final releaseIssueA = Completer<void>();
        final deliveredB = Completer<Map<String, dynamic>>();
        final deliveredBoth = Completer<Map<String, dynamic>>();

        final sync = WatchSync.forTest(
          readContext: () async => context,
          writeContext: (payload) async {
            context = payload;
            final ids = payloadServers(payload).map((e) => e['id']).toSet();
            if (ids.contains('b') && !deliveredB.isCompleted) {
              deliveredB.complete(payload);
            }
            if (ids.containsAll({'a', 'b'}) && !deliveredBoth.isCompleted) {
              deliveredBoth.complete(payload);
            }
          },
          issueToken: (spi, endpoint) async {
            if (spi.id == 'a') {
              if (!issueAStarted.isCompleted) issueAStarted.complete();
              await releaseIssueA.future;
            }
            return ScopedToken(
              token: 'tok-${spi.id}-new',
              endpoint: endpoint,
              expiresAt: futureExpiry,
            );
          },
          revokeToken: (_, _) async {},
        );
        addTearDown(sync.dispose);

        await sync.push().timeout(const Duration(seconds: 2));
        await issueAStarted.future.timeout(const Duration(seconds: 2));

        // B is minted and delivered while A is still stuck.
        final payloadWithB = await deliveredB.future.timeout(
          const Duration(seconds: 2),
        );
        expect(payloadServers(payloadWithB).map((e) => e['id']), ['b']);

        // Once A finishes, a follow-up push delivers both.
        releaseIssueA.complete();
        final finalPayload = await deliveredBoth.future.timeout(
          const Duration(seconds: 2),
        );
        expect(payloadServers(finalPayload).map((e) => e['id']), ['a', 'b']);
      },
    );

    test(
      'concurrent push and requestData share one in-flight slot mint per server',
      () async {
        monitorSpi(
          id: 'a',
          name: 'Alpha',
          addr: 'https://10.0.0.1:3770',
        );
        final serverB = monitorSpi(id: 'b', name: 'Beta');

        final futureExpiry =
            DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
            1000;
        Map<String, dynamic>? context = payload(
          selectedIds: ['b'],
          servers: [serverB],
          tokens: {
            'b': ScopedToken(
              token: 'tok-b-reused',
              endpoint: addr,
              expiresAt: futureExpiry,
            ),
          },
        );

        final issueStarted = Completer<String>();
        final releaseIssueA = Completer<void>();
        final deliveredA = Completer<Map<String, dynamic>>();
        var issueCalls = 0;

        final sync = WatchSync.forTest(
          readContext: () async => context,
          writeContext: (payload) async {
            context = payload;
            if (payloadServers(payload).any((e) => e['id'] == 'a') &&
                !deliveredA.isCompleted) {
              deliveredA.complete(payload);
            }
          },
          issueToken: (spi, endpoint) async {
            issueCalls++;
            if (!issueStarted.isCompleted) issueStarted.complete(spi.id);
            await releaseIssueA.future;
            return ScopedToken(
              token: 'tok-a-$issueCalls',
              endpoint: endpoint,
              expiresAt: futureExpiry,
            );
          },
          revokeToken: (_, _) async {},
        );
        addTearDown(sync.dispose);

        await sync.push().timeout(const Duration(seconds: 2));
        expect(
          await issueStarted.future.timeout(const Duration(seconds: 2)),
          'a',
        );
        expect(issueCalls, 1);

        // Watch asks for data while A's slot is mid-mint: the reply waits for
        // that mint and does not start a second one.
        final replying = sync.handleWatchMessage({'action': 'requestData'});
        await Future<void>.delayed(Duration.zero);
        expect(issueCalls, 1);

        releaseIssueA.complete();
        final reply = await replying.timeout(const Duration(seconds: 2));
        expect(
          {for (final e in payloadServers(reply)) e['id']: e['token']},
          {'a': 'tok-a-1', 'b': 'tok-b-reused'},
        );
        final delivered = await deliveredA.future.timeout(
          const Duration(seconds: 2),
        );

        expect(issueCalls, 1);
        expect(payloadServers(delivered).first['token'], 'tok-a-1');
      },
    );

    test(
      'failed revoke retries bounded times then drops the pre-deletion Spi '
      'snapshot so old credentials are not retained indefinitely',
      () async {
        final doomed = monitorSpi(
          id: 'doomed',
          name: 'Doomed',
          addr: 'https://10.0.0.9:3770',
          pwd: 'old-password',
        );

        var attempts = 0;
        var issueCalls = 0;
        final doneRetrying = Completer<void>();
        final seenPwds = <String?>[];

        final sync = WatchSync.forTest(
          readContext: () async => null,
          writeContext: (_) async {},
          issueEndpointToken: (_, _, _) async {
            issueCalls++;
            throw StateError('must not mint');
          },
          revokeEndpointToken: (_, ep, _, _) async {
            attempts++;
            seenPwds.add(ep.pwd);
            if (attempts == 3 && !doneRetrying.isCompleted) {
              doneRetrying.complete();
            }
            throw StateError('monitor unreachable');
          },
          revokeRetryDelay: Duration.zero,
        );
        addTearDown(sync.dispose);

        // Keep the row present through the final attempt, as local cleanup may
        // outlast revocation.
        sync.revokeServer(doomed);

        // Initial attempt + 2 retries = 3 total attempts, all using old Spi.
        await doneRetrying.future.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(Duration.zero);

        expect(attempts, 3);
        expect(issueCalls, 0);
        expect(seenPwds, ['old-password', 'old-password', 'old-password']);
        expect(sync.hasPendingRevokeFor(doomed.id), isFalse);
        Stores.server.deleteById(doomed.id);
        sync.finishServerDeletion(doomed.id);
      },
    );

    test('a reply to the watch stops waiting for a mint that never ends',
        () async {
      monitorSpi(id: 'a', name: 'Alpha');
      monitorSpi(id: 'b', name: 'Beta', addr: 'https://10.0.0.2:3770');
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => null,
        writeContext: (_) async {},
        issueToken: (spi, endpoint) async {
          if (spi.id == 'a') return Completer<ScopedToken>().future;
          return tok('tok-b', endpoint: endpoint);
        },
        revokeToken: (_, _) async {},
        mintWait: const Duration(milliseconds: 50),
      );
      addTearDown(sync.dispose);

      final reply = await sync
          .handleWatchMessage({'action': 'requestData'})
          .timeout(const Duration(seconds: 1));
      expect(payloadServers(reply).map((e) => e['id']), ['b']);
    });

    test('a revoke queued behind slow work past its deadline is still sent',
        () async {
      final atABundle = monitorBundle(id: 'a', name: 'Alpha');
      final atAEp = endpointOf(atABundle);
      const addrB = 'https://10.0.0.2:3770';
      final atBBundle = monitorBundle(
        id: 'a',
        name: 'Alpha',
        addr: addrB,
      );
      final atBEp = endpointOf(atBBundle);
      monitorSpi(id: 'a', name: 'Alpha', addr: 'https://10.0.0.3:3770');
      var currentTime = now;
      final releaseFirst = Completer<void>();
      final revoked = <String>[];
      final secondSent = Completer<void>();
      final sync = WatchSync.forTest(
        now: () => currentTime,
        readContext: () async => null,
        writeContext: (_) async {},
        issueEndpointToken: (_, ep, _) async => tok('new', endpoint: ep.endpoint),
        revokeEndpointToken: (_, ep, _, endpointOverride) async {
          revoked.add(endpointOverride ?? ep.url);
          if (revoked.length == 1) await releaseFirst.future;
          if (revoked.length == 2) secondSent.complete();
        },
        revokeCredentialTtl: const Duration(seconds: 5),
      );
      addTearDown(sync.dispose);

      sync.revokeEndpoint(atABundle.spi, atAEp);
      await Future<void>.delayed(Duration.zero);
      sync.revokeEndpoint(atBBundle.spi, atBEp);
      currentTime = now.add(const Duration(seconds: 10));
      releaseFirst.complete();
      await secondSent.future.timeout(const Duration(seconds: 1));

      expect(revoked, [addr, addrB]);
    });

    test('a deleted server leaves no slot behind once its revoke is done',
        () async {
      final doomed = monitorSpi(id: 'a', name: 'Alpha');
      final revoked = Completer<void>();
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => null,
        writeContext: (_) async {},
        issueToken: (_, endpoint) async => tok('new', endpoint: endpoint),
        revokeToken: (_, _) async => revoked.complete(),
      );
      addTearDown(sync.dispose);

      sync.revokeServer(doomed);
      await revoked.future.timeout(const Duration(seconds: 1));
      Stores.server.deleteById(doomed.id);
      sync.finishServerDeletion(doomed.id);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(sync.hasSlotFor(doomed.id), isFalse);
    });

    test('two direct URLs of one Monitor both get independent tokens and revoking one leaves the other working (#2107)', () async {
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-1', name: 'mc-1', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-lan',
          name: 'mn-lan',
          url: Uri.parse('https://10.0.0.1:3770'),
          credentialId: 'mc-1',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-wan',
          name: 'mn-wan',
          url: Uri.parse('https://mon.example.com:3770'),
          credentialId: 'mc-1',
        ),
      );
      // A via-hop MonitorNode must be excluded from Watch direct endpoints.
      Stores.node.put(
        const ProxyNode(
          id: 'px-1',
          name: 'px-1',
          type: ProxyType.socks5,
          host: '10.0.0.9',
          port: 1080,
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-via',
          name: 'mn-via',
          url: Uri.parse('https://10.0.0.2:3770'),
          credentialId: 'mc-1',
          via: 'px-1',
        ),
      );
      const spi = Spi(
        id: 'srv-multi',
        name: 'MultiUrl',
        routes: [
          ServerRoute(nodeId: 'mn-lan'),
          ServerRoute(nodeId: 'mn-wan'),
          ServerRoute(nodeId: 'mn-via'),
        ],
      );
      Stores.server.put(spi);

      expect(
        SpiRouteQuery.directMonitorEndpointsOf(spi).map((e) => e.nodeId).toList(),
        ['mn-lan', 'mn-wan'],
      );

      final issuedClientIds = <String>[];
      final revokedClientIds = <String>[];
      Map<String, dynamic>? latestPayload;
      final bothReady = Completer<void>();
      final lanRevoked = Completer<void>();

      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => latestPayload,
        writeContext: (p) async {
          latestPayload = p;
          final servers = (p['servers'] as List).cast<Map<Object?, Object?>>();
          if (servers.isNotEmpty) {
            final eps = (servers.first['endpoints'] as List?) ?? const [];
            if (eps.length == 2 && !bothReady.isCompleted) {
              bothReady.complete();
            }
          }
        },
        issueEndpointToken: (s, ep, clientId) async {
          issuedClientIds.add(clientId);
          return tok('tok-${ep.nodeId}', endpoint: ep.endpoint);
        },
        revokeEndpointToken: (s, ep, clientId, _) async {
          revokedClientIds.add(clientId);
          if (clientId == WatchSync.watchClientId('srv-multi', 'mn-lan') &&
              !lanRevoked.isCompleted) {
            lanRevoked.complete();
          }
        },
      );
      addTearDown(sync.dispose);

      await sync.push();
      await bothReady.future.timeout(const Duration(seconds: 2));

      expect(issuedClientIds, [
        WatchSync.watchClientId('srv-multi', 'mn-lan'),
        WatchSync.watchClientId('srv-multi', 'mn-wan'),
      ]);
      for (final id in issuedClientIds) {
        expect(id.length, lessThanOrEqualTo(128));
      }
      final row = (latestPayload!['servers'] as List).single as Map;
      expect(row['addr'], 'https://10.0.0.1:3770');
      // Independent MonitorNodes must not share the primary token via legacy
      // `fallbackAddr`; each receives its own scoped token in `endpoints`.
      expect(row['fallbackAddr'], isNull);
      expect(row['token'], 'tok-mn-lan');
      final eps = (row['endpoints'] as List).cast<Map<Object?, Object?>>();
      expect(eps.map((e) => (e['nodeId'], e['token'])).toList(), [
        ('mn-lan', 'tok-mn-lan'),
        ('mn-wan', 'tok-mn-wan'),
      ]);

      // Remove only `mn-lan` from routes and revoke it: `mn-wan` keeps working.
      final lanEp = SpiRouteQuery.directMonitorEndpointsOf(spi).first;
      const updated = Spi(
        id: 'srv-multi',
        name: 'MultiUrl',
        routes: [
          ServerRoute(nodeId: 'mn-wan'),
          ServerRoute(nodeId: 'mn-via'),
        ],
      );
      Stores.server.put(updated);
      sync.revokeEndpoint(spi, lanEp);
      await lanRevoked.future.timeout(const Duration(seconds: 2));
      await sync.push();

      expect(revokedClientIds, [WatchSync.watchClientId('srv-multi', 'mn-lan')]);
      expect(issuedClientIds, hasLength(2), reason: 'mn-wan must NOT re-mint');
      final afterRow = (latestPayload!['servers'] as List).single as Map;
      expect(afterRow['addr'], 'https://mon.example.com:3770');
      expect(afterRow['token'], 'tok-mn-wan');
      expect((afterRow['endpoints'] as List).single['nodeId'], 'mn-wan');
    });

    test('legacy watch:serverId token is kept for first endpoint until per-node token is durably written, then revoked (#2107)', () async {
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-up', name: 'mc-up', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-up-1',
          name: 'mn-up-1',
          url: Uri.parse('https://10.0.0.10:3770'),
          credentialId: 'mc-up',
        ),
      );
      const spi = Spi(
        id: 'srv-up',
        name: 'Upgrade',
        routes: [ServerRoute(nodeId: 'mn-up-1')],
      );
      Stores.server.put(spi);

      // Legacy pre-#2107 context with no `endpoints` array.
      final legacyContext = <String, dynamic>{
        'v': 3,
        'ts': 1,
        'servers': [
          {
            'id': 'srv-up',
            'name': 'Upgrade',
            'addr': 'https://10.0.0.10:3770',
            'token': 'legacy-tok',
            'expiresAt': inDays(60),
            'allowInsecure': false,
          },
        ],
      };

      final releaseMint = Completer<void>();
      final mintStarted = Completer<void>();
      final replacementWriteStarted = Completer<void>();
      final releaseReplacementWrite = Completer<void>();
      final legacyRevoked = Completer<String>();
      final payloads = <Map<String, dynamic>>[];

      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => legacyContext,
        writeContext: (p) async {
          final servers = (p['servers'] as List).cast<Map<Object?, Object?>>();
          if (servers.isNotEmpty && servers.single['token'] == 'new-per-node-tok') {
            if (!replacementWriteStarted.isCompleted) {
              replacementWriteStarted.complete();
            }
            await releaseReplacementWrite.future;
          }
          payloads.add(p);
        },
        issueEndpointToken: (s, ep, clientId) async {
          expect(clientId, WatchSync.watchClientId('srv-up', 'mn-up-1'));
          if (!mintStarted.isCompleted) mintStarted.complete();
          await releaseMint.future;
          return tok('new-per-node-tok', endpoint: ep.endpoint);
        },
        revokeEndpointToken: (s, ep, clientId, _) async {
          if (!legacyRevoked.isCompleted) legacyRevoked.complete(clientId);
        },
      );
      addTearDown(sync.dispose);

      // While the new per-node mint is still in flight, the first payload keeps
      // serving the legacy token so the watch stays connected.
      await sync.push();
      await mintStarted.future.timeout(const Duration(seconds: 2));
      expect((payloads.first['servers'] as List).single['token'], 'legacy-tok');

      // Once minted, hold the replacement context write open and verify the
      // legacy token has NOT been revoked before delivery succeeds.
      releaseMint.complete();
      await replacementWriteStarted.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      expect(legacyRevoked.isCompleted, isFalse);

      // Completing the phone-side context write must NOT revoke legacy until
      // the watch acknowledges Keychain storage via `ackContext`.
      releaseReplacementWrite.complete();
      await Future<void>.delayed(Duration.zero);
      expect(legacyRevoked.isCompleted, isFalse);

      // An ACK for the same server and revision but a different node ID must
      // NOT trigger legacy revocation.
      sync.handleWatchAck({
        'action': 'ackContext',
        'ts': payloads.last['ts'],
        'storedEndpoints': [
          {'serverId': 'srv-up', 'nodeId': 'mn-other-node'},
        ],
      });
      await Future<void>.delayed(Duration.zero);
      expect(legacyRevoked.isCompleted, isFalse);

      // Watch-side ACK for the exact replacement node triggers legacy revocation.
      sync.handleWatchAck({
        'action': 'ackContext',
        'ts': payloads.last['ts'],
        'storedEndpoints': [
          {'serverId': 'srv-up', 'nodeId': 'mn-up-1'},
        ],
      });
      expect(
        await legacyRevoked.future.timeout(const Duration(seconds: 2)),
        'watch:srv-up',
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        (payloads.last['servers'] as List).single['token'],
        'new-per-node-tok',
      );
    });

    test('due-for-renewal legacy token is not republished yet still revoked after replacement delivery', () async {
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-exp', name: 'mc-exp', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-exp-1',
          name: 'mn-exp-1',
          url: Uri.parse('https://10.0.0.11:3770'),
          credentialId: 'mc-exp',
        ),
      );
      const spi = Spi(
        id: 'srv-exp',
        name: 'Expiring',
        routes: [ServerRoute(nodeId: 'mn-exp-1')],
      );
      Stores.server.put(spi);

      // Inside the 14-day renewal window: must NOT be republished, yet still
      // active on the agent and must be revoked once replacement is delivered.
      final legacyContext = <String, dynamic>{
        'v': 3,
        'ts': 1,
        'servers': [
          {
            'id': 'srv-exp',
            'name': 'Expiring',
            'addr': 'https://10.0.0.11:3770',
            'token': 'expiring-legacy-tok',
            'expiresAt': inDays(5),
            'allowInsecure': false,
          },
        ],
      };

      final releaseMint = Completer<void>();
      final mintStarted = Completer<void>();
      final legacyRevoked = Completer<String>();
      final payloads = <Map<String, dynamic>>[];

      final replacementWritten = Completer<int>();
      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => legacyContext,
        writeContext: (p) async {
          payloads.add(p);
          final servers = (p['servers'] as List).cast<Map<Object?, Object?>>();
          if (servers.isNotEmpty &&
              servers.single['token'] == 'fresh-tok' &&
              !replacementWritten.isCompleted) {
            replacementWritten.complete((p['ts'] as num).toInt());
          }
        },
        issueEndpointToken: (s, ep, clientId) async {
          if (!mintStarted.isCompleted) mintStarted.complete();
          await releaseMint.future;
          return tok('fresh-tok', endpoint: ep.endpoint);
        },
        revokeEndpointToken: (s, ep, clientId, _) async {
          if (clientId == 'watch:srv-exp' && !legacyRevoked.isCompleted) {
            legacyRevoked.complete(clientId);
          }
        },
      );
      addTearDown(sync.dispose);

      await sync.push();
      await mintStarted.future.timeout(const Duration(seconds: 2));
      expect(payloads.first['servers'], isEmpty);
      expect(legacyRevoked.isCompleted, isFalse);

      releaseMint.complete();
      final ts = await replacementWritten.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      expect(legacyRevoked.isCompleted, isFalse);

      sync.handleWatchAck({
        'action': 'ackContext',
        'ts': ts,
        'storedEndpoints': [
          {'serverId': 'srv-exp', 'nodeId': 'mn-exp-1'},
        ],
      });
      expect(
        await legacyRevoked.future.timeout(const Duration(seconds: 2)),
        'watch:srv-exp',
      );
    });

    test('revokeEndpoint before seeding revokes legacy token only when issuing endpoint matches', () async {
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-un', name: 'mc-un', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-a',
          name: 'mn-a',
          url: Uri.parse('https://10.0.0.20:3770'),
          credentialId: 'mc-un',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-b',
          name: 'mn-b',
          url: Uri.parse('https://10.0.0.21:3770'),
          credentialId: 'mc-un',
        ),
      );
      const spi = Spi(
        id: 'srv-un',
        name: 'Unseeded',
        routes: [ServerRoute(nodeId: 'mn-a'), ServerRoute(nodeId: 'mn-b')],
      );
      Stores.server.put(spi);
      final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);

      final legacyContext = <String, dynamic>{
        'v': 3,
        'ts': 1,
        'servers': [
          {
            'id': 'srv-un',
            'name': 'Unseeded',
            'addr': 'https://10.0.0.20:3770',
            'token': 'legacy-unseeded',
            'expiresAt': inDays(60),
            'allowInsecure': false,
          },
        ],
      };

      // 1) Editing unrelated node B (before seeding) must NOT revoke the legacy
      //    token issued by node A. Hold A's upgrade mint open so any legacy
      //    revocation could only come from B's edit path.
      final holdUpgradeMint = Completer<ScopedToken>();
      final revokedB = <(String, String?)>[];
      final syncB = WatchSync.forTest(
        now: () => now,
        readContext: () async => legacyContext,
        writeContext: (_) async {},
        issueEndpointToken: (s, ep, _) => holdUpgradeMint.future,
        revokeEndpointToken: (s, ep, clientId, override) async {
          revokedB.add((clientId, override ?? ep.endpoint));
        },
      );
      addTearDown(syncB.dispose);

      syncB.revokeEndpoint(spi, eps[1]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(revokedB.any((r) => r.$1 == 'watch:srv-un'), isFalse);

      // 2) Editing issuing node A directly before any push/seeding resolves the
      //    legacy issuer from prior context and revokes `watch:srv-un` at A.
      final revokedA = <(String, String?)>[];
      final legacyDone = Completer<void>();
      final syncA = WatchSync.forTest(
        now: () => now,
        readContext: () async => legacyContext,
        writeContext: (_) async {},
        issueEndpointToken: (s, ep, _) => holdUpgradeMint.future,
        revokeEndpointToken: (s, ep, clientId, override) async {
          revokedA.add((clientId, override ?? ep.endpoint));
          if (clientId == 'watch:srv-un' && !legacyDone.isCompleted) {
            legacyDone.complete();
          }
        },
      );
      addTearDown(syncA.dispose);

      syncA.revokeEndpoint(spi, eps[0]);
      await legacyDone.future.timeout(const Duration(seconds: 2));
      expect(
        revokedA,
        contains(('watch:srv-un', 'https://10.0.0.20:3770')),
      );
    });

    test('failed legacy cleanup DELETE retries and stays revocable on later exclusion', () async {
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-rf', name: 'mc-rf', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-rf-1',
          name: 'mn-rf-1',
          url: Uri.parse('https://10.0.0.30:3770'),
          credentialId: 'mc-rf',
        ),
      );
      const spi = Spi(
        id: 'srv-rf',
        name: 'RetryFail',
        routes: [ServerRoute(nodeId: 'mn-rf-1')],
      );
      Stores.server.put(spi);

      final legacyContext = <String, dynamic>{
        'v': 3,
        'ts': 1,
        'servers': [
          {
            'id': 'srv-rf',
            'name': 'RetryFail',
            'addr': 'https://10.0.0.30:3770',
            'token': 'legacy-tok',
            'expiresAt': inDays(60),
            'allowInsecure': false,
          },
        ],
      };

      var failLegacyDelete = true;
      var legacyAttempts = 0;
      final exhaustedInitialAttempts = Completer<void>();
      final excludedLegacyRevoked = Completer<void>();
      final replacementDelivered = Completer<int>();

      final sync = WatchSync.forTest(
        now: () => now,
        readContext: () async => legacyContext,
        writeContext: (p) async {
          final servers = (p['servers'] as List).cast<Map<Object?, Object?>>();
          if (servers.isNotEmpty &&
              servers.single['token'] == 'new-rf-tok' &&
              !replacementDelivered.isCompleted) {
            replacementDelivered.complete((p['ts'] as num).toInt());
          }
        },
        issueEndpointToken: (s, ep, _) async =>
            tok('new-rf-tok', endpoint: ep.endpoint),
        revokeEndpointToken: (s, ep, clientId, _) async {
          if (clientId == 'watch:srv-rf') {
            legacyAttempts++;
            if (failLegacyDelete) {
              if (legacyAttempts >= 3 && !exhaustedInitialAttempts.isCompleted) {
                exhaustedInitialAttempts.complete();
              }
              throw StateError('agent offline');
            }
            if (!excludedLegacyRevoked.isCompleted) {
              excludedLegacyRevoked.complete();
            }
          }
        },
      );
      addTearDown(sync.dispose);

      await sync.push();
      final ts = await replacementDelivered.future.timeout(
        const Duration(seconds: 2),
      );
      sync.handleWatchAck({
        'action': 'ackContext',
        'ts': ts,
        'storedEndpoints': [
          {'serverId': 'srv-rf', 'nodeId': 'mn-rf-1'},
        ],
      });
      // Background cleanup retries bounded times (initial + 2 retries = 3).
      await exhaustedInitialAttempts.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);

      // Agent returns online and user excludes the server: legacy token must
      // still be revoked rather than having been permanently marked handled.
      failLegacyDelete = false;
      sync.updateExclusions(['srv-rf']);
      await excludedLegacyRevoked.future.timeout(const Duration(seconds: 2));
      expect(legacyAttempts, greaterThanOrEqualTo(4));
    });

    test('payloadFrom keeps primary address as fallbackAddr when only legacy fallback mint succeeds', () {
      final spi = monitorSpi(
        id: 'srv-pair',
        name: 'Pair',
        addr: 'https://10.0.0.60:3770',
        fallbackAddr: 'https://wan.example.com:3770',
      );
      final eps = SpiRouteQuery.directMonitorEndpointsOf(spi);
      expect(eps, hasLength(2));

      final payload = WatchSync.payloadFrom(
        selectedIds: ['srv-pair'],
        lookup: Stores.server.fetchOneRaw,
        endpointTokens: {
          ('srv-pair', eps[1].nodeId): tok('tok-wan', endpoint: eps[1].endpoint),
        },
        stamp: 42,
      );
      final row = (payload['servers'] as List).single as Map;
      expect(row['addr'], 'https://wan.example.com:3770');
      expect(row['fallbackAddr'], 'https://10.0.0.60:3770');
      expect(row['token'], 'tok-wan');
    });
  });
}
