/// The payload two native implementations decode.
///
/// `AppDelegate.publishWidgetServers` on iOS and `WidgetStore.publish` on
/// Android both parse this, in a process that cannot ask for a correction and
/// ships on its own schedule. So its shape is a contract, and it is the same
/// contract twice — a change asserted here is a change both have to make.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/scoped_token.dart';
import 'package:server_box/core/service/watch_sync.dart';
import 'package:server_box/core/service/widget_sync.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/legacy_spi.dart' show RouteIds;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  const addr = 'https://10.0.0.1:3770';

  ScopedToken tok(String token, {int expiresAt = 1800000000}) =>
      ScopedToken(token: token, endpoint: addr, expiresAt: expiresAt);

  RouteServerFixture monitorBundle({
    required String id,
    required String name,
    String addr = addr,
    String? fallbackAddr,
    String? certSha256,
    bool allowInsecure = false,
    String? via,
    bool enabled = true,
  }) {
    final credId = '$id:mon-cred';
    final nodeId = RouteIds.monitorNode(id);
    final creds = <route.Credential>[
      route.MonitorCredential(id: credId, ownerServerId: id, pwd: 'secret'),
    ];
    final nodes = <Node>[
      MonitorNode(
        id: nodeId,
        ownerServerId: id,
        url: Uri.parse(addr.trim()),
        credentialId: credId,
        certSha256: certSha256,
        allowInsecure: allowInsecure,
        via: via,
      ),
    ];
    final routes = <ServerRoute>[ServerRoute(nodeId: nodeId, enabled: enabled)];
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
          via: via,
        ),
      );
      routes.add(ServerRoute(nodeId: altId, enabled: enabled));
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
    String? certSha256,
    bool allowInsecure = false,
    String? via,
    bool enabled = true,
  }) => monitorBundle(
    id: id,
    name: name,
    addr: addr,
    fallbackAddr: fallbackAddr,
    certSha256: certSha256,
    allowInsecure: allowInsecure,
    via: via,
    enabled: enabled,
  ).save();

  DirectMonitorEndpoint endpointOf(RouteServerFixture bundle) =>
      SpiRouteQuery.directMonitorEndpointsOf(
        bundle.spi,
        nodesById: bundle.nodesById,
        credentialsById: bundle.credentialsById,
      ).single;

  Map<String, dynamic> payload({
    required List<Spi> servers,
    Map<String, ScopedToken> tokens = const {},
  }) {
    return WidgetSync.payloadFrom(servers: servers, tokens: tokens);
  }

  List<Map<String, Object?>> entries(Map<String, dynamic> p) =>
      (p['servers'] as List).cast<Map<String, Object?>>();

  test('deletion blocks stale snapshot mints and revokes an in-flight mint',
      () async {
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    final first = monitorSpi(id: 'a', name: 'A');
    final second = monitorSpi(id: 'b', name: 'B');

    final mintStarted = Completer<void>();
    final mint = Completer<ScopedToken>();
    final issued = <String>[];
    final revoked = <(String, String)>[];
    final published = <Map<String, dynamic>>[];
    final sync = WidgetSync.forTest(
      issueToken: (spi, _) {
        issued.add(spi.id);
        if (spi.id != first.id) return Future.value(tok('unexpected'));
        mintStarted.complete();
        return mint.future;
      },
      revokeToken: (spi, monitor) async => revoked.add((spi.id, monitor.addr)),
      writePayload: (json) async =>
          published.add(jsonDecode(json) as Map<String, dynamic>),
    );
    addTearDown(sync.dispose);

    final push = sync.push();
    await mintStarted.future.timeout(const Duration(seconds: 2));
    final finishFirst = sync.beginServerDeletion(first);
    final finishSecond = sync.beginServerDeletion(second);
    expect(revoked, [('a', addr), ('b', addr)]);
    mint.complete(tok('issued-before-delete'));
    await push.timeout(const Duration(seconds: 2));

    expect(issued, ['a']);
    expect(revoked, [('a', addr), ('b', addr), ('a', addr)]);
    expect(entries(published.single), isEmpty);

    Stores.server.deleteById(first.id);
    Stores.server.deleteById(second.id);
    finishFirst();
    finishSecond();
  });

  test('an edit\'s revoke at the old address lands before the new mint',
      () async {
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    const moved = 'https://mon.example.com:3770';
    final oldBundle = monitorBundle(id: 'a', name: 'A');
    final oldEp = endpointOf(oldBundle);
    monitorSpi(id: 'a', name: 'A', addr: moved);

    final revoke = Completer<void>();
    final issued = Completer<void>();
    final events = <String>[];
    final sync = WidgetSync.forTest(
      issueEndpointToken: (_, ep, _) async {
        events.add('issue ${ep.endpoint}');
        issued.complete();
        return ScopedToken(
          token: 't',
          endpoint: ep.endpoint,
          expiresAt: 1800000000,
        );
      },
      revokeEndpointToken: (_, ep, _) async {
        events.add('revoke ${ep.url}');
        await revoke.future;
        events.add('revoked');
      },
      writePayload: (_) async {},
    );
    addTearDown(sync.dispose);

    sync.revokeEndpoint(oldBundle.spi, oldEp);
    // Another server's publish does not wait on this revoke.
    await sync.push().timeout(const Duration(seconds: 2));
    expect(events, ['revoke $addr']);

    revoke.complete();
    await issued.future.timeout(const Duration(seconds: 2));
    expect(events, ['revoke $addr', 'revoked', 'issue $moved']);
  });

  test('a token minted before an edit to its server is not published',
      () async {
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    final a = monitorSpi(id: 'a', name: 'A');
    monitorSpi(id: 'b', name: 'B', addr: 'https://10.0.0.2:3770');

    final bStarted = Completer<void>();
    final releaseB = Completer<void>();
    final published = <Map<String, dynamic>>[];
    final sync = WidgetSync.forTest(
      issueToken: (spi, endpoint) async {
        if (spi.id == 'b') {
          bStarted.complete();
          await releaseB.future;
        }
        return ScopedToken(
          token: 'tok-${spi.id}',
          endpoint: endpoint,
          expiresAt: 1800000000,
        );
      },
      revokeToken: (_, _) async {},
      writePayload: (json) async =>
          published.add(jsonDecode(json) as Map<String, dynamic>),
    );
    addTearDown(sync.dispose);

    final push = sync.push();
    await bStarted.future.timeout(const Duration(seconds: 2));
    // A's token is minted; the edit and its revoke land before the publish.
    sync.revokeEditedServer(a);
    await Future<void>.delayed(Duration.zero);
    releaseB.complete();
    await push.timeout(const Duration(seconds: 2));

    final first = {for (final e in entries(published.first)) e['id']: e};
    expect(first['a']!.containsKey('token'), isFalse);
    expect(first['b']!['token'], 'tok-b');
  });

  test('a rename hands back the tokens scoped to the old id', () async {
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    final queued = <String>[];
    final old = monitorSpi(id: 's1', name: 'S');
    revokeScopedTokensLeftBehind(
      old,
      monitorSpi(id: 's2', name: 'S'),
      queueWatchRevoke: (spi) => queued.add('watch ${spi.id}'),
      queueWidgetRevoke: (spi) => queued.add('widget ${spi.id}'),
    );
    expect(queued, ['watch s1', 'widget s1']);

    queued.clear();
    revokeScopedTokensLeftBehind(
      old,
      monitorSpi(id: 's1', name: 'Renamed'),
      queueWatchRevoke: (spi) => queued.add('watch ${spi.id}'),
      queueWidgetRevoke: (spi) => queued.add('widget ${spi.id}'),
    );
    expect(queued, isEmpty);

    // Turning off Monitor (while preserving its saved config) revokes tokens
    // and excludes the server from token reuse.
    final oldEndpoints = SpiRouteQuery.directMonitorEndpointsOf(old);
    final disabled = monitorSpi(id: 's1', name: 'S', enabled: false);
    revokeScopedTokensLeftBehind(
      old,
      disabled,
      oldEndpoints: oldEndpoints,
      queueWatchRevoke: (spi) => queued.add('watch ${spi.id}'),
      queueWidgetRevoke: (spi) => queued.add('widget ${spi.id}'),
    );
    expect(queued, ['watch s1', 'widget s1']);

    final reusable = reusableScopedTokens(
      serverIds: const ['s1'],
      lookup: (_) => disabled,
      existing: {'s1': tok('live-token')},
      now: DateTime.utc(2026, 1, 1),
    );
    expect(reusable, isEmpty);
  });

  group('what a widget is told about a server', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    test('is everything it needs and no login', () {
      final result = payload(
        servers: [monitorSpi(id: 'a', name: 'Home', certSha256: 'abababababababababababababababababababababababababababababababab')],
        tokens: {'a': tok('widget-token')},
      );

      expect(result['v'], WidgetSync.payloadVersion);
      expect(entries(result), [
        {
          'id': 'a',
          'name': 'Home',
          'addr': addr,
          'token': 'widget-token',
          'expiresAt': 1800000000,
          'certSha256': 'abababababababababababababababababababababababababababababababab',
          'allowInsecure': false,
          'endpoints': [
            {
              'nodeId': RouteIds.monitorNode('a'),
              'addr': addr,
              'token': 'widget-token',
              'expiresAt': 1800000000,
              'certSha256': 'abababababababababababababababababababababababababababababababab',
              'allowInsecure': false,
            },
          ],
        },
      ]);
      // The agent password never leaves this app. A widget gets the scoped
      // read-only credential or it gets nothing.
      final entry = entries(result).single;
      expect(entry.containsKey('user'), isFalse);
      expect(entry.containsKey('pwd'), isFalse);
    });

    test('carries the plaintext opt-in, which is per server', () {
      // Android's `usesCleartextTraffic` lets the process speak plaintext at
      // all; it is not an answer about any one server. Without this flag the
      // widget would put a bearer token on an unencrypted wire for a server
      // whose owner never agreed to that.
      final result = payload(
        servers: [
          monitorSpi(
            id: 'a',
            name: 'Plain',
            addr: 'http://10.0.0.5:3770',
            allowInsecure: true,
          ),
        ],
        tokens: {'a': tok('t')},
      );

      expect(entries(result).single['allowInsecure'], isTrue);
    });

    test('normalises the address so a path can be appended to it', () {
      final result = payload(
        servers: [monitorSpi(id: 'a', name: 'A', addr: '  $addr/  ')],
        tokens: {'a': tok('t')},
      );

      expect(entries(result).single['addr'], addr);
    });

    test('carries the fallback normalised, and no key without one', () {
      final result = payload(
        servers: [
          monitorSpi(id: 'a', name: 'A', fallbackAddr: ' https://100.64.0.1:3770/ '),
          monitorSpi(id: 'b', name: 'B'),
        ],
        tokens: {'a': tok('t'), 'b': tok('u')},
      );

      expect(entries(result).first['fallbackAddr'], 'https://100.64.0.1:3770');
      expect(entries(result).last.containsKey('fallbackAddr'), isFalse);
    });

    test('is listed by name, which is how a picker is read', () {
      final result = payload(
        servers: [
          monitorSpi(id: 'c', name: 'zulu'),
          monitorSpi(id: 'a', name: 'Alpha'),
          monitorSpi(id: 'b', name: 'mike'),
        ],
        tokens: {'a': tok('a'), 'b': tok('b'), 'c': tok('c')},
      );

      expect(
        entries(result).map((e) => e['name']),
        ['Alpha', 'mike', 'zulu'],
      );
    });
  });

  group('a credential the platform is already holding', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    test('is not published back over itself', () {
      // The renewal decision needs to know a token exists, its endpoint and
      // its deadline — never the bytes, which stay in the platform credential
      // store. So a reused one comes back as a placeholder, and publishing
      // that would write the placeholder *over* the real credential. Every
      // request after it answers 401, and nothing re-issues, because from
      // this side the server still looks like it has a token.
      //
      // Found on a device: the first push worked and the next one wedged it.
      final result = payload(
        servers: [monitorSpi(id: 'a', name: 'A')],
        tokens: {
          'a': const ScopedToken.held(endpoint: addr, expiresAt: 1800000000),
        },
      );

      final entry = entries(result).single;
      expect(entry.containsKey('token'), isFalse);
      // The deadline still travels: the native side keeps the credential it
      // has and needs to agree about when it lapses.
      expect(entry['expiresAt'], 1800000000);
    });

    test('but a freshly issued one is', () {
      final result = payload(
        servers: [monitorSpi(id: 'a', name: 'A')],
        tokens: {'a': tok('brand-new')},
      );

      expect(entries(result).single['token'], 'brand-new');
    });

    test('and it still counts as reusable', () {
      // The other half of the same decision: a held token has to satisfy
      // `servesEndpoint`, or every push would mint a replacement for a
      // credential that was working.
      final held = const ScopedToken.held(
        endpoint: addr,
        expiresAt: 1800000000,
      );

      expect(held.isEmpty, isFalse);
      expect(
        held.servesEndpoint(addr, DateTime.utc(2026, 8, 26)),
        isTrue,
      );
    });
  });

  group('a server the app could not get a token for', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });

    test('is still published, without one', () {
      // Dropping it would empty a configuration screen because an agent was
      // briefly unreachable. The widget can still show a name and say it
      // cannot reach the agent, and the next push repairs it.
      final result = payload(servers: [monitorSpi(id: 'a', name: 'A')]);

      final entry = entries(result).single;
      expect(entry['id'], 'a');
      expect(entry.containsKey('token'), isFalse);
      // Zero is what the native side reads as "there is no credential here",
      // as distinct from one that has not been renewed yet.
      expect(entry['expiresAt'], 0);
    });

    test('and an empty token counts as none', () {
      final result = payload(
        servers: [monitorSpi(id: 'a', name: 'A')],
        tokens: {'a': tok('')},
      );

      expect(entries(result).single.containsKey('token'), isFalse);
    });
  });

  test('a server with no monitor agent is not published at all', () async {
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    // A widget speaks HTTP to an agent and has no SSH client, so an SSH-only
    // server would be an entry it could never load.
    final result = payload(
      servers: [
        seedSshServer(name: 'SSH only', id: 'ssh', host: '10.0.0.9'),
        monitorSpi(id: 'a', name: 'A'),
      ],
      tokens: {'a': tok('t')},
    );

    expect(entries(result).single['id'], 'a');
  });

  test('a monitor behind the app\'s own tailnet is not published', () async {
    // The widget and the watch dial the address themselves, outside the
    // process that runs the userspace tailnet.
    await openTestDb();
    addTearDown(() async {
      await getIt.reset();
      await closeTestDb();
    });
    Stores.tailscaleAccount.put(const TailscaleAccount(id: 'acc', name: 'Tailnet'));
    Stores.node.put(
      const TailscaleNode(id: 'ts-acc', name: 'Tailnet', accountId: 'acc'),
    );
    final direct = monitorSpi(id: 's1', name: 'S');
    final directEndpoints = SpiRouteQuery.directMonitorEndpointsOf(direct);
    final tailnet = monitorSpi(id: 's1', name: 'S', via: 'ts-acc');
    expect(
      entries(payload(servers: [tailnet], tokens: {'s1': tok('t')})),
      isEmpty,
    );
    expect(
      reusableScopedTokens(
        serverIds: const ['s1'],
        lookup: (_) => tailnet,
        existing: {'s1': tok('live-token')},
        now: DateTime.utc(2026, 1, 1),
      ),
      isEmpty,
    );

    final queued = <String>[];
    revokeScopedTokensLeftBehind(
      direct,
      tailnet,
      oldEndpoints: directEndpoints,
      queueWatchEndpointRevoke: (_, ep) => queued.add('watch ${ep.nodeId}'),
      queueWidgetEndpointRevoke: (_, ep) => queued.add('widget ${ep.nodeId}'),
    );
    expect(queued, [
      'watch ${directEndpoints.single.nodeId}',
      'widget ${directEndpoints.single.nodeId}',
    ]);

    expect(WidgetSync.monitorServers(), isEmpty);
    expect(WatchSync.syncedServerIds(), isEmpty);
  });

  group('the client id a widget token is scoped to', () {
    test('names the server', () {
      expect(WidgetSync.widgetClientId('abc'), 'widget:abc');
    });

    test('is not the watch app\'s and stays under the 128-byte cap', () {
      // The agent keys `watch_tokens` by (subject, client_id), so these being
      // different strings is the whole reason unpairing a watch leaves the
      // widgets working, and removing a widget does not log a watch out. One
      // shared id would make either action revoke both.
      expect(
        WidgetSync.widgetClientId('abc'),
        isNot(WatchSync.watchClientId('abc')),
      );
      final widgetScoped = WidgetSync.widgetClientId('abc', 'mn-1');
      final watchScoped = WatchSync.watchClientId('abc', 'mn-1');
      expect(widgetScoped, startsWith('widget2:'));
      expect(watchScoped, startsWith('watch2:'));
      expect(widgetScoped, isNot(watchScoped));
      expect(widgetScoped.length, lessThanOrEqualTo(128));
      expect(watchScoped.length, lessThanOrEqualTo(128));
      final longWidget = WidgetSync.widgetClientId('s' * 80, 'n' * 80);
      final longWatch = WatchSync.watchClientId('s' * 80, 'n' * 80);
      expect(longWidget.length, lessThanOrEqualTo(128));
      expect(longWatch.length, lessThanOrEqualTo(128));
    });

    test('mints only primary direct widget token and excludes secondary & via-hop MonitorNodes (#2107)', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-w', name: 'mc-w', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-w1',
          name: 'mn-w1',
          url: Uri.parse('https://10.0.0.1:3770'),
          credentialId: 'mc-w',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-w2',
          name: 'mn-w2',
          url: Uri.parse('https://wan.example.com:3770'),
          credentialId: 'mc-w',
        ),
      );
      Stores.node.put(
        const ProxyNode(
          id: 'px-w',
          name: 'px-w',
          type: ProxyType.socks5,
          host: '10.0.0.8',
          port: 1080,
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-w-via',
          name: 'mn-w-via',
          url: Uri.parse('https://10.0.0.5:3770'),
          credentialId: 'mc-w',
          via: 'px-w',
        ),
      );
      const spi = Spi(
        id: 'srv-w',
        name: 'WidgetMulti',
        routes: [
          ServerRoute(nodeId: 'mn-w1'),
          ServerRoute(nodeId: 'mn-w2'),
          ServerRoute(nodeId: 'mn-w-via'),
        ],
      );
      Stores.server.put(spi);

      final issuedIds = <String>[];
      Map<String, dynamic>? published;
      final sync = WidgetSync.forTest(
        issueEndpointToken: (s, ep, clientId) async {
          issuedIds.add(clientId);
          return ScopedToken(
            token: 'wtok-${ep.nodeId}',
            endpoint: ep.endpoint,
            expiresAt: 1900000000,
          );
        },
        revokeEndpointToken: (_, _, _) async {},
        writePayload: (json) async =>
            published = jsonDecode(json) as Map<String, dynamic>,
      );
      addTearDown(sync.dispose);

      await sync.push();

      expect(issuedIds, [WidgetSync.widgetClientId('srv-w', 'mn-w1')]);
      final row = entries(published!).single;
      expect(row['addr'], 'https://10.0.0.1:3770');
      // Independent MonitorNodes must not share the primary token via legacy
      // `fallbackAddr`, and secondary unstored endpoints must not be minted.
      expect(row['fallbackAddr'], isNull);
      expect(row['token'], 'wtok-mn-w1');
      final eps = (row['endpoints'] as List).cast<Map<Object?, Object?>>();
      expect(eps.map((e) => (e['nodeId'], e['token'])).toList(), [
        ('mn-w1', 'wtok-mn-w1'),
      ]);
    });

    test('omits token when minted endpoint mismatches resolved address', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      final result = WidgetSync.payloadFrom(
        servers: [monitorSpi(id: 'a', name: 'A', addr: 'https://10.0.0.9:3770')],
        tokens: {
          'a': const ScopedToken(
            token: 'stale-token',
            endpoint: 'https://10.0.0.1:3770',
            expiresAt: 1900000000,
          ),
        },
      );
      final row = entries(result).single;
      expect(row['addr'], 'https://10.0.0.9:3770');
      expect(row.containsKey('token'), isFalse);
      expect(row['expiresAt'], 0);
      final ep = (row['endpoints'] as List).single as Map;
      expect(ep.containsKey('token'), isFalse);
      expect(ep['expiresAt'], 0);
    });

    test('failed native persistence does not revoke legacy widget token', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      monitorSpi(id: 'srv-fail', name: 'Fail');
      final revoked = <String>[];
      final futureExpiry =
          DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
          1000;
      final sync = WidgetSync.forTest(
        readTokenState: () async => jsonEncode([
          {'id': 'srv-fail', 'endpoint': addr, 'expiresAt': futureExpiry},
        ]),
        issueEndpointToken: (_, ep, _) async => ScopedToken(
          token: 'new-tok',
          endpoint: ep.endpoint,
          expiresAt: futureExpiry,
        ),
        revokeEndpointToken: (_, _, clientId) async => revoked.add(clientId),
        writePayloadAck: (_) async => false,
      );
      addTearDown(sync.dispose);

      await sync.push();
      await Future<void>.delayed(Duration.zero);
      expect(revoked, isEmpty);
    });

    test('revokeEndpoint checks live native token state without a prior push', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      final spi = monitorSpi(id: 'srv-live', name: 'Live');
      final revoked = <String>[];
      final legacyRevoked = Completer<void>();
      final sync = WidgetSync.forTest(
        readTokenState: () async => jsonEncode([
          {'id': 'srv-live', 'endpoint': addr, 'expiresAt': 1900000000},
        ]),
        issueEndpointToken: (_, ep, _) async => ScopedToken(
          token: 't',
          endpoint: ep.endpoint,
          expiresAt: 1900000000,
        ),
        revokeEndpointToken: (_, _, clientId) async {
          revoked.add(clientId);
          if (clientId == 'widget:srv-live' && !legacyRevoked.isCompleted) {
            legacyRevoked.complete();
          }
        },
        writePayload: (_) async {},
      );
      addTearDown(sync.dispose);

      sync.revokeEditedServer(spi);
      await legacyRevoked.future.timeout(const Duration(seconds: 2));
      expect(revoked, contains('widget:srv-live'));
    });

    test('primary reorder during push does not revoke legacy token whose replacement was omitted', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-ro', name: 'mc-ro', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-a',
          name: 'mn-a',
          url: Uri.parse('https://10.0.0.40:3770'),
          credentialId: 'mc-ro',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-b',
          name: 'mn-b',
          url: Uri.parse('https://10.0.0.41:3770'),
          credentialId: 'mc-ro',
        ),
      );
      const spiA = Spi(
        id: 'srv-ro-a',
        name: 'A',
        routes: [ServerRoute(nodeId: 'mn-a'), ServerRoute(nodeId: 'mn-b')],
      );
      monitorSpi(
        id: 'srv-ro-b',
        name: 'B',
        addr: 'https://10.0.0.42:3770',
      );
      Stores.server.put(spiA);

      final otherStarted = Completer<void>();
      final releaseOther = Completer<void>();
      final mnBStarted = Completer<void>();
      final releaseMnB = Completer<void>();
      final revoked = <String>[];
      final futureExpiry =
          DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
          1000;

      final sync = WidgetSync.forTest(
        readTokenState: () async => jsonEncode([
          {
            'id': 'srv-ro-a',
            'endpoint': 'https://10.0.0.40:3770',
            'expiresAt': futureExpiry,
          },
        ]),
        issueEndpointToken: (s, ep, _) async {
          if (s.id == 'srv-ro-b') {
            if (!otherStarted.isCompleted) otherStarted.complete();
            await releaseOther.future;
          }
          if (s.id == 'srv-ro-a' && ep.nodeId == 'mn-b') {
            if (!mnBStarted.isCompleted) mnBStarted.complete();
            await releaseMnB.future;
          }
          return ScopedToken(
            token: 'new-${s.id}-${ep.nodeId}',
            endpoint: ep.endpoint,
            expiresAt: futureExpiry,
          );
        },
        revokeEndpointToken: (_, _, clientId) async => revoked.add(clientId),
        writePayloadAck: (_) async => true,
      );
      addTearDown(sync.dispose);

      final firstPush = sync.push();
      await otherStarted.future.timeout(const Duration(seconds: 2));

      // Reorder mn-b ahead of mn-a while the push waits on srv-ro-b's mint.
      Stores.server.put(
        const Spi(
          id: 'srv-ro-a',
          name: 'A',
          routes: [ServerRoute(nodeId: 'mn-b'), ServerRoute(nodeId: 'mn-a')],
        ),
      );
      releaseOther.complete();
      await firstPush.timeout(const Duration(seconds: 2));
      await mnBStarted.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);

      // The acknowledged first payload published mn-b without any confirmed
      // replacement token yet, so mn-a's legacy token must NOT be revoked yet.
      expect(revoked, isNot(contains('widget:srv-ro-a')));

      // Once the follow-up push finishes minting and persisting mn-b's
      // replacement token, mn-a's displaced legacy token IS revoked cleanly.
      releaseMnB.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(revoked, contains('widget:srv-ro-a'));
    });

    test('partial native persistence records saved slot without reissuing and retries failed legacy delete on deletion', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      final spiA = monitorSpi(id: 'srv-pa', name: 'A', addr: 'https://10.0.0.51:3770');
      monitorSpi(id: 'srv-pb', name: 'B', addr: 'https://10.0.0.52:3770');

      final futureExpiry =
          DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
          1000;
      var nativeState = [
        {'id': 'srv-pa', 'endpoint': 'https://10.0.0.51:3770', 'expiresAt': futureExpiry},
        {'id': 'srv-pb', 'endpoint': 'https://10.0.0.52:3770', 'expiresAt': futureExpiry},
      ];
      final issued = <String>[];
      final revoked = <String>[];
      var failLegacyDelete = true;

      final sync = WidgetSync.forTest(
        readTokenState: () async => jsonEncode(nativeState),
        issueEndpointToken: (s, ep, clientId) async {
          issued.add(clientId);
          return ScopedToken(
            token: 'new-${s.id}',
            endpoint: ep.endpoint,
            expiresAt: futureExpiry,
          );
        },
        revokeEndpointToken: (s, ep, clientId) async {
          revoked.add(clientId);
          if (clientId == 'widget:srv-pa' && failLegacyDelete) {
            throw StateError('offline');
          }
        },
        writePayloadAck: (_) async {
          // Simulate native saving A (with nodeId) while B fails.
          nativeState = [
            {
              'id': 'srv-pa',
              'nodeId': RouteIds.monitorNode('srv-pa'),
              'endpoint': 'https://10.0.0.51:3770',
              'expiresAt': futureExpiry,
            },
            {
              'id': 'srv-pb',
              'endpoint': 'https://10.0.0.52:3770',
              'expiresAt': futureExpiry,
            },
          ];
          return false;
        },
      );
      addTearDown(sync.dispose);

      await sync.push().timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);

      // A's replacement persisted -> A's legacy DELETE attempted (failed, kept
      // pending). B failed -> B's legacy DELETE NOT attempted.
      expect(revoked, ['widget:srv-pa']);
      expect(issued, hasLength(2));

      // Second push: A must NOT be reissued (its persisted nodeId is known),
      // while B retries minting.
      await sync.push().timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      expect(
        issued.where((c) => c == WidgetSync.widgetClientId('srv-pa', RouteIds.monitorNode('srv-pa'))),
        hasLength(1),
      );
      expect(
        issued.where((c) => c == WidgetSync.widgetClientId('srv-pb', RouteIds.monitorNode('srv-pb'))),
        hasLength(2),
      );

      // Agent comes back online and user deletes A: persisted pending legacy
      // revoke must still fire `widget:srv-pa` during server deletion.
      failLegacyDelete = false;
      revoked.clear();
      sync.beginServerDeletion(spiA);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(revoked, contains('widget:srv-pa'));
    });

    test('failed token-state read defers publish so removed legacy server is not stranded', () async {
      await openTestDb();
      addTearDown(() async {
        await getIt.reset();
        await closeTestDb();
      });
      // Server's only Monitor node is proxied (`via: 'ssh-jump'`), so it is
      // absent from `published` — yet native still holds a legacy widget token.
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-px', name: 'mc-px', pwd: 'secret'),
      );
      Stores.credential.put(
        const route.SshCredential(id: 'sc-px', name: 'sc-px', user: 'root'),
      );
      Stores.node.put(
        const SshNode(
          id: 'ssh-jump',
          name: 'ssh-jump',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'sc-px',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-px',
          name: 'mn-px',
          url: Uri.parse('https://10.0.0.60:3770'),
          credentialId: 'mc-px',
          via: 'ssh-jump',
        ),
      );
      const spi = Spi(
        id: 'srv-px',
        name: 'Proxied',
        routes: [ServerRoute(nodeId: 'mn-px')],
      );
      Stores.server.put(spi);

      final futureExpiry =
          DateTime.now().add(const Duration(days: 60)).millisecondsSinceEpoch ~/
          1000;
      var failRead = true;
      final written = <String>[];
      final revoked = <String>[];

      final sync = WidgetSync.forTest(
        readTokenState: () async {
          if (failRead) throw Exception('channel temporarily unavailable');
          return jsonEncode([
            {
              'id': 'srv-px',
              'endpoint': 'https://10.0.0.60:3770',
              'expiresAt': futureExpiry,
            },
          ]);
        },
        issueEndpointToken: (_, ep, _) async => ScopedToken(
          token: 'unexpected',
          endpoint: ep.endpoint,
          expiresAt: futureExpiry,
        ),
        revokeEndpointToken: (_, _, clientId) async => revoked.add(clientId),
        writePayloadAck: (raw) async {
          written.add(raw);
          return true;
        },
      );
      addTearDown(sync.dispose);

      // While native token-state read fails, publish must be deferred so
      // `srv-px` is not dropped without journaling and revoking its legacy token.
      await sync.push();
      expect(written, isEmpty);
      expect(revoked, isEmpty);

      // Once native token-state read recovers, push publishes the empty list
      // and revokes the legacy `widget:srv-px` token via the proxied node's
      // matching credentials.
      failRead = false;
      await sync.push();
      await Future<void>.delayed(Duration.zero);
      expect(written, hasLength(1));
      expect(revoked, contains('widget:srv-px'));
    });
  });
}
