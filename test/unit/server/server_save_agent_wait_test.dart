import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/widget_sync.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';

/// Saving or deleting a server must not wait on the agent it is leaving.
///
/// Both hand that agent its scoped tokens back — `revokeScopedTokensLeftBehind`
/// on an edit, `WatchSync`/`WidgetSync.revokeServer` on a delete — and each is
/// an authenticated HTTP call to the address being moved away from. The
/// commonest reason to move away from an address is that it stopped answering,
/// so this is a request that routinely runs into `MonitorHttpClient`'s
/// ten-second connect timeout. Awaited, that sat between the Save button and
/// the editor closing; `ServersNotifier` serialises mutations, so tapping Save
/// again only queued behind the first attempt and the page looked frozen.
///
/// The revocation still runs and still carries the old credential — it is
/// handed the `Spi` rather than re-reading one — and these assert both halves:
/// the request goes out, and the mutation does not wait for it.
void main() {
  // `MonitorHttpClient` names its protocol from Rust.
  setUpAll(initRustLibForTest);

  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('sbm-save-agent-wait-');
    Paths.doc = tempDir.path;
  });

  tearDownAll(() async => tempDir.delete(recursive: true));

  setUp(() async {
    SqliteDb.openInMemory();
    await Stores.init();
  });

  tearDown(() async {
    await getIt.reset();
    await SqliteDb.close();
  });

  const agentAddr = 'http://127.0.0.1:3770';
  const movedAddr = 'http://127.0.0.1:3771';

  RouteServerFixture monitorFixture(String id, String addr) =>
      monitorServerFixture(id: id, name: id, url: addr, pwd: 'x');

  /// Runs [body] with every `HttpClient` replaced by one that never answers.
  ///
  /// A real socket would not do it: `TestWidgetsFlutterBinding` installs an
  /// `HttpOverrides` of its own that answers 400 without opening anything, so
  /// a test written against a silent listener measures nothing and passes
  /// whether or not the wait is still there.
  Future<void> withSilentAgent(
    Future<void> Function(_SilentHttpClient client) body,
  ) {
    final client = _SilentHttpClient();
    return HttpOverrides.runZoned(
      () => body(client),
      createHttpClient: (_) => client,
    );
  }

  test('changing a monitor address does not wait for the old agent', () async {
    await withSilentAgent((client) async {
      final beforeFixture = monitorFixture('moved-server', agentAddr);
      beforeFixture.save();
      final afterFixture = monitorFixture('moved-server', movedAddr);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final before = container.read(serversProvider).servers['moved-server']!;

      // Times out rather than hangs the suite if the wait comes back: an
      // unanswered request has no deadline of its own here.
      await container
          .read(serversProvider.notifier)
          .saveRoutes(
            before,
            afterFixture.spi,
            expectedOwnedCredentials: beforeFixture.credentialsById,
            expectedOwnedNodes: beforeFixture.nodesById,
            ownedCredentials: afterFixture.credentials,
            ownedNodes: afterFixture.nodes,
          )
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => fail('the save waited on the old agent'),
          );

      final saved = container.read(serversProvider).servers['moved-server']!;
      expect(
        SpiRouteQuery.directMonitorEndpointsOf(saved).single.url,
        movedAddr,
        reason: 'the save should have gone through',
      );
      // And the revocation is still on its way, at the address being left.
      await client.firstRequest.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => fail('nothing was sent to the old agent'),
      );
      expect(client.requested.first.toString(), startsWith(agentAddr));
    });
  });

  test('deleting a server does not wait for its agent either', () async {
    await withSilentAgent((client) async {
      final doomed = monitorFixture('doomed-server', agentAddr).save();
      Stores.selfAddr.put(doomed.id, InternetAddress('8.8.8.8'));
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(serversProvider);

      await container
          .read(serversProvider.notifier)
          .delServer(doomed.id)
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => fail('the delete waited on the agent'),
          );

      expect(
        container.read(serversProvider).servers,
        isNot(contains(doomed.id)),
      );
      expect(Stores.selfAddr.probedAt(doomed.id), isNull);
      await client.firstRequest.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () => fail('nothing was sent to the agent'),
      );
    });
  });

  test('renaming a server moves its self-reported address record', () async {
    final beforeFixture = monitorFixture('old-id', agentAddr);
    beforeFixture.save();
    final afterFixture = monitorFixture('new-id', agentAddr);
    Stores.selfAddr.put('old-id', InternetAddress('8.8.8.8'));
    final probedAt = Stores.selfAddr.probedAt('old-id');

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final before = container.read(serversProvider).servers['old-id']!;

    await container.read(serversProvider.notifier).saveRoutes(
      before,
      afterFixture.spi,
      expectedOwnedCredentials: beforeFixture.credentialsById,
      expectedOwnedNodes: beforeFixture.nodesById,
      ownedCredentials: afterFixture.credentials,
      ownedNodes: afterFixture.nodes,
    );

    expect(Stores.selfAddr.probedAt('old-id'), isNull);
    expect(Stores.selfAddr.probedAt('new-id'), probedAt);
    expect(Stores.selfAddr.addrOf('new-id')?.address, '8.8.8.8');
    // The old id's widget token is revoked after the save: done before the
    // stores it reads are torn down.
    await WidgetSync.instance.editsSettledForTest;
  });
}

/// An `HttpClient` that accepts a request and never answers it.
///
/// Everything but [openUrl] is left to `noSuchMethod`: the interface is wide,
/// and a client that never gets past opening a request never reaches the rest
/// of it.
class _SilentHttpClient implements HttpClient {
  final requested = <Uri>[];
  final firstRequest = Completer<void>();

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    requested.add(url);
    if (!firstRequest.isCompleted) firstRequest.complete();
    // Never completes, which is the whole point.
    return Completer<HttpClientRequest>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
