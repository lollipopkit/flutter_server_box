import 'dart:async';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/cloudflare/errors.dart';
import 'package:server_box/core/cloudflare/manager.dart';
import 'package:server_box/core/cloudflare/socket.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/sync/category.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/src/rust/api/cloudflare.dart';

import '../../helpers/test_db.dart';

final class _FakeStreamBackend implements CloudflareStreamBackend {
  final List<Uint8List?> _reads = [];
  final List<List<int>> writes = [];
  Completer<Uint8List?>? _pendingRead;
  var closed = false;
  var flushed = 0;

  /// Thrown by the next write instead of writing.
  Object? failWrite;

  /// Holds every write until completed (a peer that stopped reading).
  Completer<void>? blockWrites;

  /// Completed as soon as [write] reaches [blockWrites].
  Completer<void>? writeEntered;

  void enqueueRead(Uint8List? chunk) {
    if (_pendingRead != null && !_pendingRead!.isCompleted) {
      final c = _pendingRead!;
      _pendingRead = null;
      c.complete(chunk);
    } else {
      _reads.add(chunk);
    }
  }

  @override
  Future<Uint8List?> readChunk() {
    if (closed) return Future.value(null);
    if (_reads.isNotEmpty) return Future.value(_reads.removeAt(0));
    return (_pendingRead ??= Completer<Uint8List?>()).future;
  }

  @override
  Future<void> write(List<int> data) async {
    if (closed) throw const CloudflareBridgeError.closed();
    if (failWrite case final err?) throw err;
    if (blockWrites case final gate?) {
      if (writeEntered != null && !writeEntered!.isCompleted) {
        writeEntered!.complete();
      }
      await Future.any([gate.future, _closedSignal.future]);
      if (closed) throw const CloudflareBridgeError.closed();
    }
    writes.add(List<int>.of(data));
  }

  final _closedSignal = Completer<void>();

  @override
  Future<void> flush() async {
    flushed++;
  }

  @override
  void close() {
    closed = true;
    if (!_closedSignal.isCompleted) _closedSignal.complete();
    if (_pendingRead != null && !_pendingRead!.isCompleted) {
      _pendingRead!.complete(null);
      _pendingRead = null;
    }
  }
}

final class _FakeLoginHandle implements CloudflareLoginHandle {
  _FakeLoginHandle({
    required this.loginUrl,
    required this.app,
    Completer<CloudflareTokens>? completer,
  }) : completer = completer ?? Completer<CloudflareTokens>() {
    this.completer.future.ignore();
  }

  @override
  final String loginUrl;
  @override
  final CloudflareAccessApp app;
  final Completer<CloudflareTokens> completer;
  var cancelled = false;

  @override
  void cancel() {
    cancelled = true;
    if (!completer.isCompleted) {
      completer.completeError(const CloudflareBridgeError.cancelled());
    }
  }

  @override
  Future<CloudflareTokens> wait() => completer.future;
}

final class _FakeAccessBackend implements CloudflareAccessBackend {
  final List<({String host, CloudflareAuth auth})> connectCalls = [];
  final List<String> startLoginCalls = [];

  Future<CloudflareStreamBackend> Function(
    String host,
    CloudflareAuth auth,
  )?
  onConnect;
  Future<CloudflareLoginHandle?> Function(String host)? onStartLogin;

  @override
  Future<CloudflareStreamBackend> connect({
    required String host,
    required CloudflareAuth auth,
    required Duration timeout,
  }) async {
    connectCalls.add((host: host, auth: auth));
    if (onConnect != null) return onConnect!(host, auth);
    return _FakeStreamBackend();
  }

  @override
  Future<CloudflareLoginHandle?> startLogin({
    required String host,
    required Duration timeout,
  }) async {
    startLoginCalls.add(host);
    if (onStartLogin != null) return onStartLogin!(host);
    return null;
  }

  @override
  Future<CloudflareAccessApp?> discover({required String host}) async => null;
}

void main() {
  group('CloudflareNode model & validation', () {
    test('JSON roundtrip, effectiveHostname, and secret redaction', () {
      const node = CloudflareNode(
        id: 'cf1',
        name: 'Work CF',
        hostname: 'ssh.work.example.com',
        credentialId: 'tok1',
      );
      final decoded = Node.fromJson(node.toJson());
      expect(decoded, node);
      expect(node.credentialKind, CredentialKind.cloudflare);
      expect(node.effectiveHostname('fallback.example.com'), 'ssh.work.example.com');
      expect(node.derivedLabel(), 'ssh.work.example.com');

      const token = CloudflareCredential(
        id: 'tok1',
        name: 'Work token',
        clientId: 'id-abc.access',
        clientSecret: 'top-secret-value',
      );
      expect(Credential.fromJson(token.toJson()), token);
      expect(token.toString(), isNot(contains('top-secret-value')));

      const minimal = CloudflareNode(id: 'cf2', ownerServerId: 's1');
      expect(minimal.credentialKind, isNull);
      expect(minimal.effectiveHostname('ssh.example.com'), 'ssh.example.com');
      expect(minimal.derivedLabel(), CloudflareNode.displayHost);
    });

    test('RoutePlanner allows SshNode via CloudflareNode and rejects MonitorNode', () {
      const cf = CloudflareNode(id: 'cf1', ownerServerId: 's1');
      const sshCred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const monCred = MonitorCredential(id: 'c2', ownerServerId: 's1');
      const ssh = SshNode(
        id: 'ssh1',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf1',
      );
      final mon = MonitorNode(
        id: 'mon1',
        ownerServerId: 's1',
        url: Uri.parse('https://mon.example.com:3770'),
        credentialId: 'c2',
        via: 'cf1',
      );

      final validPlanner = RoutePlanner(
        nodesById: {'cf1': cf, 'ssh1': ssh},
        credentialsById: {'c1': sshCred},
        tailscaleAccountsById: const {},
      );
      expect(
        validPlanner
            .validate(
              const Spi(
                id: 's1',
                name: 'S1',
                routes: [ServerRoute(nodeId: 'ssh1')],
              ),
            )
            .isValid,
        isTrue,
      );

      final invalidPlanner = RoutePlanner(
        nodesById: {'cf1': cf, 'mon1': mon},
        credentialsById: {'c2': monCred},
        tailscaleAccountsById: const {},
      );
      final res = invalidPlanner.validate(
        const Spi(
          id: 's1',
          name: 'S1',
          routes: [ServerRoute(nodeId: 'mon1')],
        ),
      );
      expect(
        res.errors.map((e) => e.kind),
        contains(RouteValidationErrorKind.cloudflareOnlyForSsh),
      );
    });

    test('SshHostDraft(cloudflare: true) produces owned CloudflareNode', () {
      final draft = SshHostDraft(
        name: 'ssh.example.com',
        host: 'ssh.example.com',
        cloudflare: true,
      );
      expect(draft.isCloudflare, isTrue);
      expect(draft.indirect, isTrue);
      final built = draft.toServer(
        jumpNodeIds: (_) => const [],
        tailscaleAccountName: (_) => null,
      );
      final cfNode = built.nodes.whereType<CloudflareNode>().single;
      final sshNode = built.nodes.whereType<SshNode>().single;
      expect(sshNode.via, cfNode.id);
      expect(cfNode.ownerServerId, built.spi.id);
    });
  });

  group('CloudflareAccessErr classification', () {
    test('maps bridge errors to typed DialFailureClass without string matching', () {
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.invalidUrl(message: 'bad'),
          ),
        ),
        DialFailureClass.configuration,
      );
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.metadata(message: 'bad sig'),
          ),
        ),
        DialFailureClass.configuration,
      );
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.cancelled(),
          ),
        ),
        DialFailureClass.userDecision,
      );
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.denied(message: '403'),
          ),
        ),
        DialFailureClass.proxyDenial,
      );
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.loginRequired(),
          ),
        ),
        DialFailureClass.unreachable,
      );
      expect(
        classifyDialFailure(
          CloudflareAccessErr.fromBridge(
            const CloudflareBridgeError.transport(message: 'reset'),
          ),
        ),
        DialFailureClass.unreachable,
      );
    });
  });

  group('CloudflareTunnelTransport', () {
    test('carries ordered writes and inbound chunks until EOF', () async {
      final backend = _FakeStreamBackend();
      final transport = CloudflareTunnelTransport(backend, host: 'ssh.example.com');
      expect(transport.halfClose, isFalse);

      final received = <List<int>>[];
      final sub = transport.stream.listen(received.add);

      transport.sink.add(Uint8List.fromList([1, 2, 3]));
      transport.sink.add(Uint8List.fromList([4, 5]));
      await transport.flush();
      expect(backend.writes, [
        [1, 2, 3],
        [4, 5],
      ]);
      expect(backend.flushed, 1);

      backend.enqueueRead(Uint8List.fromList([9, 8]));
      backend.enqueueRead(null);
      await transport.done;
      await sub.cancel();

      expect(received, [
        [9, 8],
      ]);
      expect(backend.closed, isTrue);
    });

    test('a failed write is reported on the stream, by flush and by later writes', () async {
      final backend = _FakeStreamBackend()
        ..failWrite = const CloudflareBridgeError.transport(message: 'reset');
      final transport = CloudflareTunnelTransport(backend, host: 'ssh.example.com');
      final errors = <Object>[];
      final done = Completer<void>();
      transport.stream.listen((_) {}, onError: errors.add, onDone: done.complete);

      transport.sink.add([1]);
      await expectLater(transport.flush(), throwsA(isA<CloudflareAccessErr>()));
      await done.future;
      expect(errors.single, isA<CloudflareAccessErr>());
      await expectLater(
        transport.sink.addStream(Stream.value([2])),
        throwsA(isA<CloudflareAccessErr>()),
      );
    });

    test('closeWrite closes a tunnel whose write never drains', () async {
      final backend = _FakeStreamBackend()
        ..blockWrites = Completer<void>()
        ..writeEntered = Completer<void>();
      final transport = CloudflareTunnelTransport(backend, host: 'ssh.example.com');
      transport.stream.listen((_) {}, onError: (_) {});
      final write = transport.sink.addStream(Stream.value([1]));
      await backend.writeEntered!.future.timeout(const Duration(seconds: 2));
      final writeFailed = expectLater(write, throwsA(isA<CloudflareAccessErr>()));

      final closing = transport.closeWrite();
      // Backend stays open while draining before closeWriteDrain expires.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(backend.closed, isFalse);

      await closing.timeout(
        CloudflareTunnelTransport.closeWriteDrain + const Duration(seconds: 3),
      );
      expect(backend.closed, isTrue);
      await writeFailed;
    });
  });

  group('CloudflareTokenStore & CloudflareAccessManager', () {
    setUp(() async {
      await openTestDb();
      await Stores.cloudflareToken.init();
    });
    tearDown(() async => closeTestDb());

    test('device-local token cache matches exact and wildcard hosts, respects expiry, and is excluded from sync/backup', () async {
      final store = Stores.cloudflareToken;
      final beforeMod = Stores.lastModTime;
      final now = DateTime.utc(2026, 12, 14, 12, 0);
      final validExp = now.add(const Duration(hours: 2)).millisecondsSinceEpoch ~/ 1000;
      final expiredExp = now.subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/ 1000;

      expect(
        store.saveToken(
          appHostname: '*.example.com',
          authDomain: 'team.cloudflareaccess.com',
          aud: 'aud-wildcard',
          appToken: 'tok-wildcard',
          expiresAtSec: validExp,
          forHost: 'ssh1.example.com',
        ),
        isTrue,
      );

      // Exact mapped host and sibling subdomain both resolve the wildcard token.
      expect(store.tokenForHost('ssh1.example.com', now: now)?.appToken, 'tok-wildcard');
      expect(store.tokenForHost('ssh2.example.com', now: now)?.appToken, 'tok-wildcard');
      expect(store.tokenForHost('other.org', now: now), isNull);

      // Expired token is ignored.
      store.saveToken(
        appHostname: 'expired.example.org',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-exp',
        appToken: 'tok-expired',
        expiresAtSec: expiredExp,
      );
      expect(store.tokenForHost('expired.example.org', now: now), isNull);

      // Never moves Stores.lastModTime and never appears in BackupArchive.
      expect(Stores.lastModTime, beforeMod);
      final backup = await BackupArchive.loadFromStore(
        only: const {SyncCategory.secrets, SyncCategory.passphrases},
      );
      expect(backup.stores.containsKey(store.name), isFalse);

      // Forget clears both the app token and host mapping.
      store.forgetForHost('ssh1.example.com');
      expect(store.tokenForHost('ssh1.example.com', now: now), isNull);
      expect(store.tokenForHost('ssh2.example.com', now: now), isNull);
    });

    test('background dial never opens browser and evicts revoked token', () async {
      final store = Stores.cloudflareToken;
      final futureExp = DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      store.saveToken(
        appHostname: 'ssh.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud1',
        appToken: 'revoked-token',
        expiresAtSec: futureExp,
      );

      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          throw const CloudflareBridgeError.loginRequired();
        };
      var promptCount = 0;
      final mgr = CloudflareAccessManager(
        backend: backend,
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) async {
          promptCount++;
          throw StateError('must not prompt in background');
        },
      );

      final revision = store.revision;
      await expectLater(
        mgr.connect(
          host: 'ssh.example.com',
          cancel: DialCancel(),
          interactive: false,
          tokenStore: store,
        ),
        throwsA(
          isA<CloudflareAccessErr>()
              .having((e) => e.type, 'type', CloudflareAccessErrType.loginRequired)
              // What lets a poll try again once a token is saved.
              .having((e) => e.tokenRevision, 'tokenRevision', revision),
        ),
      );
      store.saveToken(
        appHostname: 'other.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud2',
        appToken: 't',
        expiresAtSec: futureExp,
      );
      expect(store.revision, isNot(revision));
      expect(promptCount, 0);
      expect(backend.startLoginCalls, isEmpty);
      expect(store.tokenForHost('ssh.example.com'), isNull);
    });

    test('interactive dial runs browser login once, caches token, and reuses it', () async {
      final store = Stores.cloudflareToken;
      final futureExp = BigInt.from(
        DateTime.now().toUtc().add(const Duration(hours: 2)).millisecondsSinceEpoch ~/ 1000,
      );
      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          if (auth case CloudflareAuth_Token(:final token) when token == 'fresh-jwt') {
            return _FakeStreamBackend();
          }
          throw const CloudflareBridgeError.loginRequired();
        }
        ..onStartLogin = (host) async {
          final handle = _FakeLoginHandle(
            loginUrl: 'https://$host/cdn-cgi/access/cli?token=pub',
            app: const CloudflareAccessApp(
              authDomain: 'team.cloudflareaccess.com',
              aud: 'aud-1',
              hostname: '*.example.com',
            ),
          );
          handle.completer.complete(
            CloudflareTokens(
              appToken: 'fresh-jwt',
              expiresAt: futureExp,
            ),
          );
          return handle;
        };

      var promptCount = 0;
      final mgr = CloudflareAccessManager(
        backend: backend,
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) async {
          promptCount++;
          return waitForTokens();
        },
      );

      // First interactive dial triggers login and reconnects with the new token.
      final t1 = await mgr.connect(
        host: 'a.example.com',
        cancel: DialCancel(),
        interactive: true,
        tokenStore: store,
      );
      t1.destroy();
      expect(promptCount, 1);
      expect(backend.connectCalls.length, 2);
      expect(backend.connectCalls.first.auth, const CloudflareAuth.none());
      expect(
        backend.connectCalls.last.auth,
        const CloudflareAuth.token(token: 'fresh-jwt'),
      );

      // Second dial to a sibling host under the same wildcard reuses cached token
      // even in background (interactive: false) without prompting.
      final t2 = await mgr.connect(
        host: 'b.example.com',
        cancel: DialCancel(),
        interactive: false,
        tokenStore: store,
      );
      t2.destroy();
      expect(promptCount, 1);
      expect(backend.connectCalls.length, 3);
      expect(
        backend.connectCalls.last.auth,
        const CloudflareAuth.token(token: 'fresh-jwt'),
      );
    });

    test('service token authenticates directly and never prompts on denial', () async {
      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          expect(
            auth,
            const CloudflareAuth.service(id: 'id.access', secret: 'sec'),
          );
          throw const CloudflareBridgeError.denied(message: '403');
        };
      var prompted = false;
      final mgr = CloudflareAccessManager(
        backend: backend,
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) async {
          prompted = true;
          throw StateError('must not prompt');
        },
      );

      await expectLater(
        mgr.connect(
          host: 'ssh.example.com',
          serviceTokenId: 'id.access',
          serviceTokenSecret: 'sec',
          cancel: DialCancel(),
          interactive: true,
        ),
        throwsA(
          isA<CloudflareAccessErr>().having(
            (e) => e.type,
            'type',
            CloudflareAccessErrType.denied,
          ),
        ),
      );
      expect(prompted, isFalse);
    });

    for (final directUp in [false, true]) {
      test('a raced cached Cloudflare token signs in only once no route won (direct ${directUp ? 'up' : 'down'})', () async {
        const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
        const directSsh = SshNode(
          id: 'ssh_direct',
          ownerServerId: 's1',
          host: '192.168.1.10',
          credentialId: 'c1',
        );
        const cfHop = CloudflareNode(id: 'cf_hop', ownerServerId: 's1');
        const cfSsh = SshNode(
          id: 'ssh_cf',
          ownerServerId: 's1',
          host: 'ssh.example.com',
          credentialId: 'c1',
          via: 'cf_hop',
        );
        const spi = Spi(
          id: 's1',
          name: 'S1',
          routes: [
            ServerRoute(nodeId: 'ssh_cf'),
            ServerRoute(nodeId: 'ssh_direct'),
          ],
        );
        final planner = RoutePlanner(
          nodesById: {'ssh_direct': directSsh, 'cf_hop': cfHop, 'ssh_cf': cfSsh},
          credentialsById: {'c1': cred},
          tailscaleAccountsById: const {},
        );
        final cfBrowserAllowed = <bool>[];
        // A direct route that is up still answers only once Cloudflare has
        // been tried, so the race is real either way.
        final cfEntered = Completer<void>();
        final dialer = RouteDialer(
          raceStagger: const Duration(milliseconds: 5),
          verifySsh: (candidate, {
            required context,
            required siblingNodeIds,
            required cancel,
            beforeFirstContactPrompt,
          }) async {
            if (candidate.destination.id == 'ssh_direct') {
              await cfEntered.future.timeout(const Duration(seconds: 5));
              if (!directUp) {
                throw const CloudflareAccessErr(
                  type: CloudflareAccessErrType.transport,
                  detail: 'direct down',
                );
              }
            } else {
              cfBrowserAllowed.add(context.allowsInteractiveBrowserAuth);
              if (!cfEntered.isCompleted) cfEntered.complete();
              // The cached token is revoked: only a sign-in gets through.
              if (!context.allowsInteractiveBrowserAuth) {
                throw NodeDialFailure(
                  nodeId: 'cf_hop',
                  failureClass: DialFailureClass.unreachable,
                  error: SSHErr(
                    type: SSHErrType.connect,
                    message: 'login',
                    cause: const CloudflareAccessErr(
                      type: CloudflareAccessErrType.loginRequired,
                    ),
                  ),
                  stackTrace: StackTrace.current,
                );
              }
            }
            return VerifiedSshHandle(
              client: _FakeSshClient(),
              transport: _NoopTransport(),
              deferredIdentity: false,
            );
          },
          authenticateSsh: (candidate, verified, {required cancel}) async =>
              SshConnection(
                route: candidate.route,
                destination: candidate.destination as SshNode,
                client: verified.client,
              ),
        );
        final res = await dialer.dial(
          planner.candidates(spi),
          context: RouteDialContext(
            spi: spi,
            nodesById: planner.nodesById,
            credentialsById: planner.credentialsById,
            dialers: NodeDialerRegistry(hasCloudflareToken: (_) => true),
          ),
          mode: DialMode.race,
        );
        if (directUp) {
          expect(res.connection.route.nodeId, 'ssh_direct');
          expect(cfBrowserAllowed, [false]);
        } else {
          expect(res.connection.route.nodeId, 'ssh_cf');
          expect(cfBrowserAllowed, [false, true]);
        }
      });
    }

    test('RouteDialer defers interactive unauthenticated CloudflareNode out of parallel race', () async {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const directSsh = SshNode(
        id: 'ssh_direct',
        ownerServerId: 's1',
        host: '192.168.1.10',
        credentialId: 'c1',
      );
      const cfHop = CloudflareNode(id: 'cf_hop', ownerServerId: 's1');
      const cfSsh = SshNode(
        id: 'ssh_cf',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf_hop',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [
          ServerRoute(nodeId: 'ssh_cf'),
          ServerRoute(nodeId: 'ssh_direct'),
        ],
      );
      final planner = RoutePlanner(
        nodesById: {'ssh_direct': directSsh, 'cf_hop': cfHop, 'ssh_cf': cfSsh},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final candidates = planner.candidates(spi);

      final verifiedOrder = <String>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          verifiedOrder.add(candidate.destination.id);
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final context = RouteDialContext(
        spi: spi,
        nodesById: planner.nodesById,
        credentialsById: planner.credentialsById,
        dialers: NodeDialerRegistry(hasCloudflareToken: (_) => false),
      );
      final res = await dialer.dial(
        candidates,
        context: context,
        mode: DialMode.race,
      );
      // Even though `ssh_cf` is listed first, it has no cached token, so
      // `ssh_direct` runs in the race wave and wins without ever launching `ssh_cf`.
      expect(res.connection.route.nodeId, 'ssh_direct');
      expect(verifiedOrder, ['ssh_direct']);
    });

    test('RouteDialer allows unattended CloudflareNode in race (no browser popup)', () async {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfHop = CloudflareNode(id: 'cf_hop', ownerServerId: 's1');
      const cfSsh = SshNode(
        id: 'ssh_cf',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf_hop',
      );
      const directSsh = SshNode(
        id: 'ssh_direct',
        ownerServerId: 's1',
        host: '192.168.1.10',
        credentialId: 'c1',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [
          ServerRoute(nodeId: 'ssh_cf'),
          ServerRoute(nodeId: 'ssh_direct'),
        ],
      );
      final planner = RoutePlanner(
        nodesById: {'ssh_direct': directSsh, 'cf_hop': cfHop, 'ssh_cf': cfSsh},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final candidates = planner.candidates(spi);

      final verifiedOrder = <String>[];
      // Direct stays unsettled until Cloudflare starts: a Cloudflare route
      // deferred past the race would never release it.
      final cfStarted = Completer<void>();
      var directGaveUpWaiting = false;
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          verifiedOrder.add(candidate.destination.id);
          if (candidate.destination.id == 'ssh_direct') {
            await cfStarted.future.timeout(
              const Duration(seconds: 5),
              onTimeout: () => directGaveUpWaiting = true,
            );
            throw const CloudflareAccessErr(
              type: CloudflareAccessErrType.transport,
              detail: 'direct down',
            );
          }
          cfStarted.complete();
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final context = RouteDialContext(
        spi: spi,
        nodesById: planner.nodesById,
        credentialsById: planner.credentialsById,
        unattended: NonInteractiveSsh(),
        dialers: NodeDialerRegistry(hasCloudflareToken: (_) => false),
      );
      final res = await dialer.dial(
        candidates,
        context: context,
        mode: DialMode.race,
      );
      expect(res.connection.route.nodeId, 'ssh_cf');
      // Fast direct route starts first; slow-start Cloudflare route launches
      // second, while direct is still out.
      expect(verifiedOrder, ['ssh_direct', 'ssh_cf']);
      expect(directGaveUpWaiting, isFalse);
    });

    test('signIn ref-counts waiters so cancelling one caller does not abort another', () async {
      final backend = _FakeAccessBackend();
      final handle = _FakeLoginHandle(
        loginUrl: 'https://ssh.example.com/cdn-cgi/access/cli',
        app: const CloudflareAccessApp(
          authDomain: 'team.cloudflareaccess.com',
          aud: 'aud-1',
          hostname: 'ssh.example.com',
        ),
      );
      backend.onStartLogin = (_) async => handle;

      final promptEntered = Completer<void>();
      final manager = CloudflareAccessManager(
        backend: backend,
        promptQueue: PromptQueue(),
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) {
          if (!promptEntered.isCompleted) promptEntered.complete();
          return waitForTokens();
        },
      );

      final cancelA = DialCancel();
      final cancelB = DialCancel();
      final futA = manager.signIn(host: 'ssh.example.com', cancel: cancelA);
      final futB = manager.signIn(host: 'ssh.example.com', cancel: cancelB);
      await promptEntered.future;

      cancelA.cancel();
      await expectLater(futA, throwsA(isA<DialCancelledException>()));
      expect(handle.cancelled, isFalse);

      handle.completer.complete(
        const CloudflareTokens(
          appToken: 'shared-token',
          expiresAt: null,
        ),
      );
      final recB = await futB;
      expect(recB.appToken, 'shared-token');
      expect(backend.startLoginCalls, hasLength(1));
    });

    test('signIn cancels Rust login handle when prompt throws unexpectedly', () async {
      final backend = _FakeAccessBackend();
      final handle = _FakeLoginHandle(
        loginUrl: 'https://ssh.example.com/cdn-cgi/access/cli',
        app: const CloudflareAccessApp(
          authDomain: 'team.cloudflareaccess.com',
          aud: 'aud-1',
          hostname: 'ssh.example.com',
        ),
      );
      backend.onStartLogin = (_) async => handle;

      final manager = CloudflareAccessManager(
        backend: backend,
        promptQueue: PromptQueue(),
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) async {
          throw StateError('sheet crashed');
        },
      );

      await expectLater(
        manager.signIn(host: 'ssh.example.com'),
        throwsA(isA<StateError>()),
      );
      expect(handle.cancelled, isTrue);
    });

    test('signIn immediately starts a fresh flight after sole waiter cancels', () async {
      final backend = _FakeAccessBackend();
      var startCount = 0;
      final handles = <_FakeLoginHandle>[];
      backend.onStartLogin = (_) async {
        startCount++;
        final h = _FakeLoginHandle(
          loginUrl: 'https://ssh.example.com/cdn-cgi/access/cli?n=$startCount',
          app: const CloudflareAccessApp(
            authDomain: 'team.cloudflareaccess.com',
            aud: 'aud-1',
            hostname: 'ssh.example.com',
          ),
        );
        handles.add(h);
        return h;
      };

      final firstPromptEntered = Completer<void>();
      final manager = CloudflareAccessManager(
        backend: backend,
        promptQueue: PromptQueue(),
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) {
          if (!firstPromptEntered.isCompleted) firstPromptEntered.complete();
          return waitForTokens();
        },
      );

      final cancel1 = DialCancel();
      final fut1 = manager.signIn(host: 'ssh.example.com', cancel: cancel1);
      await firstPromptEntered.future;

      // Cancel sole waiter and immediately start a second sign-in before the
      // first flight's async cleanup runs.
      cancel1.cancel();
      final fut2 = manager.signIn(host: 'ssh.example.com');

      await expectLater(fut1, throwsA(isA<DialCancelledException>()));
      expect(handles.first.cancelled, isTrue);
      // Wait for the second flight's startLogin to register.
      while (handles.length < 2) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      handles[1].completer.complete(
        const CloudflareTokens(
          appToken: 'second-token',
          expiresAt: null,
        ),
      );
      final rec2 = await fut2;
      expect(rec2.appToken, 'second-token');
      expect(startCount, 2);
    });

    test('connect falls back to snapshotTokens only when no live token store exists', () async {
      final backend = _FakeAccessBackend();
      final manager = CloudflareAccessManager(backend: backend);

      // With live store registered and empty (e.g. after sign-out), snapshot
      // tokens must NOT be reused.
      final inProcess = await manager.connect(
        host: 'ssh.example.com',
        cancel: DialCancel(),
        interactive: false,
        snapshotTokens: const {'*.example.com': 'snap-jwt'},
      );
      expect(backend.connectCalls, hasLength(1));
      expect(backend.connectCalls.single.auth, const CloudflareAuth.none());
      inProcess.destroy();

      // Without a live token store (worker isolate), snapshot tokens are used.
      await closeTestDb();
      final worker = await manager.connect(
        host: 'ssh.example.com',
        cancel: DialCancel(),
        interactive: false,
        snapshotTokens: const {'*.example.com': 'snap-jwt'},
      );
      expect(backend.connectCalls, hasLength(2));
      expect(
        backend.connectCalls.last.auth,
        const CloudflareAuth.token(token: 'snap-jwt'),
      );
      worker.destroy();
    });

    test('service-token login redirect is classified as denied, not loginRequired', () async {
      final backend = _FakeAccessBackend()
        ..onConnect = (_, _) => throw const CloudflareBridgeError.loginRequired();
      final manager = CloudflareAccessManager(backend: backend);

      await expectLater(
        manager.connect(
          host: 'ssh.example.com',
          serviceTokenId: 'id.access',
          serviceTokenSecret: 'secret',
          cancel: DialCancel(),
          interactive: false,
        ),
        throwsA(
          isA<CloudflareAccessErr>().having(
            (e) => e.type,
            'type',
            CloudflareAccessErrType.denied,
          ),
        ),
      );
    });

    test('RouteDialException preserves Cloudflare loginRequired over ordinary unreachable fallback', () {
      const cfRoute = ServerRoute(nodeId: 'ssh_cf');
      const directRoute = ServerRoute(nodeId: 'ssh_direct');
      final cfErr = SSHErr(
        type: SSHErrType.connect,
        message: 'sign in',
        cause: const CloudflareAccessErr(
          type: CloudflareAccessErrType.loginRequired,
          host: 'ssh.example.com',
          tokenRevision: 3,
        ),
      );
      final ex = RouteDialException([
        RouteAttemptFailure(
          route: cfRoute,
          failureClass: DialFailureClass.unreachable,
          error: cfErr,
          stackTrace: StackTrace.empty,
        ),
        RouteAttemptFailure(
          route: directRoute,
          failureClass: DialFailureClass.unreachable,
          error: Exception('connection refused'),
          stackTrace: StackTrace.empty,
        ),
      ]);
      expect(CloudflareAccessErr.loginRequiredIn(ex.primaryError)?.tokenRevision, 3);

      // When the same Cloudflare route is retried in Pass 2 and fails with a
      // newer error (e.g. loginTimeout), the superseded Pass 1 loginRequired
      // must not mask Pass 2's error.
      const timeoutErr = CloudflareAccessErr(
        type: CloudflareAccessErrType.loginTimeout,
        host: 'ssh.example.com',
      );
      final retried = RouteDialException([
        RouteAttemptFailure(
          route: cfRoute,
          failureClass: DialFailureClass.unreachable,
          error: cfErr,
          stackTrace: StackTrace.empty,
        ),
        RouteAttemptFailure(
          route: directRoute,
          failureClass: DialFailureClass.unreachable,
          error: Exception('connection refused'),
          stackTrace: StackTrace.empty,
        ),
        RouteAttemptFailure(
          route: cfRoute,
          failureClass: DialFailureClass.unreachable,
          error: timeoutErr,
          stackTrace: StackTrace.empty,
        ),
      ]);
      expect(retried.primaryError, same(timeoutErr));
    });

    test('normalizeHopFailure clears inherited exclusion for deferred sign-in and attributes hostless Cloudflare failures to the bastion hop', () {
      const cfFixed = CloudflareNode(
        id: 'cf_fixed',
        name: 'CF Fixed',
        hostname: 'fixed.example.com',
      );
      const cfShared = CloudflareNode(id: 'cf_shared', name: 'CF Shared');
      final loginErr = SSHErr(
        type: SSHErrType.connect,
        message: 'sign in',
        cause: const CloudflareAccessErr(
          type: CloudflareAccessErrType.loginRequired,
          host: 'fixed.example.com',
        ),
      );
      final inherited = NodeDialFailure(
        nodeId: 'cf_fixed',
        failureClass: DialFailureClass.unreachable,
        error: loginErr,
        stackTrace: StackTrace.empty,
        excludeNode: true,
      );
      final raceCtx = RouteDialContext(
        spi: const Spi(id: 's1', name: 'S1'),
        nodesById: const {'cf_fixed': cfFixed, 'cf_shared': cfShared},
        credentialsById: const {},
        browserSignInDeferred: true,
      );
      final normalizedRace = raceCtx.normalizeHopFailure(
        inherited,
        hopId: 'bastion1',
      );
      expect(normalizedRace.nodeId, 'cf_fixed');
      expect(normalizedRace.excludeNode, isFalse);

      final bgCtx = RouteDialContext(
        spi: const Spi(id: 's1', name: 'S1'),
        nodesById: const {'cf_fixed': cfFixed, 'cf_shared': cfShared},
        credentialsById: const {},
      );
      final hostlessFail = NodeDialFailure(
        nodeId: 'cf_shared',
        failureClass: DialFailureClass.unreachable,
        error: loginErr,
        stackTrace: StackTrace.empty,
      );
      final normalizedHostless = bgCtx.normalizeHopFailure(
        hostlessFail,
        hopId: 'bastion1',
      );
      // Bastion hop is excluded (its J.host is fixed), not the shared hostless CloudflareNode.
      expect(normalizedHostless.nodeId, 'bastion1');
      expect(normalizedHostless.excludeNode, isTrue);

      final normalizedFixed = bgCtx.normalizeHopFailure(
        inherited,
        hopId: 'bastion1',
      );
      expect(normalizedFixed.nodeId, 'cf_fixed');
      expect(normalizedFixed.excludeNode, isTrue);
    });

    test('hostless service-token denial via SshDialHooks does not exclude another hostname on the same CloudflareNode', () async {
      const cfCred = CloudflareCredential(
        id: 'cf_cred',
        name: 'Svc',
        clientId: 'id.access',
        clientSecret: 'secret',
      );
      const cfShared = CloudflareNode(
        id: 'cf_shared',
        name: 'CF Shared',
        credentialId: 'cf_cred',
      );
      const cfFixed = CloudflareNode(
        id: 'cf_fixed',
        name: 'CF Fixed',
        hostname: 'fixed.example.com',
        credentialId: 'cf_cred',
      );
      final ctx = RouteDialContext(
        spi: const Spi(id: 's1', name: 'S1'),
        nodesById: const {'cf_shared': cfShared, 'cf_fixed': cfFixed},
        credentialsById: const {'cf_cred': cfCred},
      );
      final prevHooks = SshDialHooks.current;
      SshDialHooks.current = _ThrowingDialHooks(
        const CloudflareAccessErr(
          type: CloudflareAccessErrType.loginRequired,
          host: 'a.example.com',
        ),
      );
      try {
        const dialer = CloudflareNodeDialer();
        // Hostless shared CloudflareNode: loginRequired converts to denied
        // with excludeNode == false so sibling hostnames can still be tried.
        await expectLater(
          dialer.open(
            cfShared,
            next: const DialTarget(host: 'a.example.com', port: 22),
            context: ctx,
            cancel: DialCancel(),
          ),
          throwsA(
            isA<NodeDialFailure>()
                .having((f) => f.failureClass, 'class', DialFailureClass.proxyDenial)
                .having((f) => f.excludeNode, 'excludeNode', isFalse),
          ),
        );
        // Fixed-hostname CloudflareNode: denied excludes the node itself.
        await expectLater(
          dialer.open(
            cfFixed,
            next: const DialTarget(host: 'a.example.com', port: 22),
            context: ctx,
            cancel: DialCancel(),
          ),
          throwsA(
            isA<NodeDialFailure>()
                .having((f) => f.failureClass, 'class', DialFailureClass.proxyDenial)
                .having((f) => f.excludeNode, 'excludeNode', isTrue),
          ),
        );
      } finally {
        SshDialHooks.current = prevHooks;
      }

      // End-to-end RouteDialer check: proxyDenial with excludeNode == false
      // on a hostless shared CloudflareNode still tries ssh_b; with
      // excludeNode == true on a fixed-hostname CloudflareNode skips ssh_b.
      const sshCred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const sshA = SshNode(
        id: 'ssh_a',
        ownerServerId: 's1',
        host: 'a.example.com',
        credentialId: 'c1',
        via: 'cf_shared',
      );
      const sshB = SshNode(
        id: 'ssh_b',
        ownerServerId: 's1',
        host: 'b.example.com',
        credentialId: 'c1',
        via: 'cf_shared',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [ServerRoute(nodeId: 'ssh_a'), ServerRoute(nodeId: 'ssh_b')],
      );
      final planner = RoutePlanner(
        nodesById: const {'cf_shared': cfShared, 'ssh_a': sshA, 'ssh_b': sshB},
        credentialsById: const {'c1': sshCred, 'cf_cred': cfCred},
        tailscaleAccountsById: const {},
      );
      final attempted = <String>[];
      final routeDialer = RouteDialer(
        verifySsh: (candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          attempted.add(candidate.route.nodeId);
          if (candidate.route.nodeId == 'ssh_a') {
            throw NodeDialFailure(
              nodeId: 'cf_shared',
              failureClass: DialFailureClass.proxyDenial,
              error: const CloudflareAccessErr(
                type: CloudflareAccessErrType.denied,
                host: 'a.example.com',
              ),
              stackTrace: StackTrace.current,
              excludeNode: false,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );
      final res = await routeDialer.dial(
        planner.candidates(spi),
        context: RouteDialContext(
          spi: spi,
          nodesById: planner.nodesById,
          credentialsById: planner.credentialsById,
        ),
        mode: DialMode.sequential,
      );
      expect(res.connection.route.nodeId, 'ssh_b');
      expect(attempted, ['ssh_a', 'ssh_b']);
    });

    test('RouteDialer requeues sibling routes for a fixed-hostname CloudflareNode after sign-in', () async {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfFixed = CloudflareNode(
        id: 'cf_fixed',
        name: 'CF Fixed',
        hostname: 'fixed.example.com',
      );
      const ssh1 = SshNode(
        id: 'ssh_1',
        ownerServerId: 's1',
        host: '10.0.0.1',
        credentialId: 'c1',
        via: 'cf_fixed',
      );
      const ssh2 = SshNode(
        id: 'ssh_2',
        ownerServerId: 's1',
        host: '10.0.0.2',
        credentialId: 'c1',
        via: 'cf_fixed',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [
          ServerRoute(nodeId: 'ssh_1'),
          ServerRoute(nodeId: 'ssh_2'),
        ],
      );
      final planner = RoutePlanner(
        nodesById: {'cf_fixed': cfFixed, 'ssh_1': ssh1, 'ssh_2': ssh2},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final candidates = planner.candidates(spi);

      final interactiveAttempts = <String>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          final id = candidate.route.nodeId;
          if (!context.allowsInteractiveBrowserAuth) {
            if (id == 'ssh_1') {
              throw NodeDialFailure(
                nodeId: 'cf_fixed',
                failureClass: DialFailureClass.unreachable,
                error: SSHErr(
                  type: SSHErrType.connect,
                  message: 'sign in',
                  cause: const CloudflareAccessErr(
                    type: CloudflareAccessErrType.loginRequired,
                    host: 'fixed.example.com',
                  ),
                ),
                stackTrace: StackTrace.current,
              );
            }
            throw NodeDialFailure(
              nodeId: 'ssh_2',
              failureClass: DialFailureClass.unreachable,
              error: Exception('timeout'),
              stackTrace: StackTrace.current,
            );
          }
          interactiveAttempts.add(id);
          if (id == 'ssh_1') {
            throw NodeDialFailure(
              nodeId: 'ssh_1',
              failureClass: DialFailureClass.unreachable,
              error: Exception('ssh_1 down after login'),
              stackTrace: StackTrace.current,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final context = RouteDialContext(
        spi: spi,
        nodesById: planner.nodesById,
        credentialsById: planner.credentialsById,
        dialers: NodeDialerRegistry(hasCloudflareToken: (_) => true),
      );
      final res = await dialer.dial(candidates, context: context, mode: DialMode.race);
      expect(res.connection.route.nodeId, 'ssh_2');
      expect(interactiveAttempts, ['ssh_1', 'ssh_2']);
    });

    test('RouteDialer requeues only the route that received loginRequired on a shared hostless CloudflareNode', () async {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfShared = CloudflareNode(id: 'cf_shared', name: 'CF');
      const sshB = SshNode(
        id: 'ssh_b',
        ownerServerId: 's1',
        host: 'b.example.com',
        credentialId: 'c1',
        via: 'cf_shared',
      );
      const sshA = SshNode(
        id: 'ssh_a',
        ownerServerId: 's1',
        host: 'a.example.com',
        credentialId: 'c1',
        via: 'cf_shared',
      );
      const spi = Spi(
        id: 's1',
        name: 'S1',
        routes: [
          ServerRoute(nodeId: 'ssh_b'),
          ServerRoute(nodeId: 'ssh_a'),
        ],
      );
      final planner = RoutePlanner(
        nodesById: {'cf_shared': cfShared, 'ssh_b': sshB, 'ssh_a': sshA},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final candidates = planner.candidates(spi);

      final attempts = <({String routeId, bool interactive})>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {
          required context,
          required siblingNodeIds,
          required cancel,
          beforeFirstContactPrompt,
        }) async {
          final id = candidate.route.nodeId;
          attempts.add((routeId: id, interactive: context.allowsInteractiveBrowserAuth));
          if (id == 'ssh_b') {
            throw NodeDialFailure(
              nodeId: 'ssh_b',
              failureClass: DialFailureClass.unreachable,
              error: Exception('timeout'),
              stackTrace: StackTrace.current,
            );
          }
          if (!context.allowsInteractiveBrowserAuth) {
            throw NodeDialFailure(
              nodeId: 'cf_shared',
              failureClass: DialFailureClass.unreachable,
              error: SSHErr(
                type: SSHErrType.connect,
                message: 'sign in',
                cause: const CloudflareAccessErr(
                  type: CloudflareAccessErrType.loginRequired,
                  host: 'a.example.com',
                ),
              ),
              stackTrace: StackTrace.current,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(),
            transport: _NoopTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, verified, {required cancel}) async =>
            SshConnection(
              route: candidate.route,
              destination: candidate.destination as SshNode,
              client: verified.client,
            ),
      );

      final context = RouteDialContext(
        spi: spi,
        nodesById: planner.nodesById,
        credentialsById: planner.credentialsById,
        dialers: NodeDialerRegistry(hasCloudflareToken: (_) => true),
      );
      final res = await dialer.dial(candidates, context: context, mode: DialMode.race);
      expect(res.connection.route.nodeId, 'ssh_a');
      // Only ssh_a (not ssh_b) is retried in the interactive sign-in pass.
      expect(
        attempts.where((a) => a.interactive).map((a) => a.routeId).toList(),
        ['ssh_a'],
      );
    });

    test('CloudflareTunnelTransport copies caller buffer before queued write', () async {
      final backend = _FakeStreamBackend();
      final transport = CloudflareTunnelTransport(backend, host: 'ssh.example.com');
      final buf = Uint8List.fromList([1, 2, 3, 4]);
      transport.sink.add(buf);
      buf[0] = 99;
      await transport.flush();
      expect(backend.writes, [
        [1, 2, 3, 4],
      ]);
      transport.destroy();
    });

    test('RoutePlanner checks the service token credential and snapshots Cloudflare tokens in memory only', () {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const badCf = CloudflareNode(
        id: 'cf_bad',
        ownerServerId: 's1',
        credentialId: 'c1',
      );
      const badSsh = SshNode(
        id: 'ssh_bad',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf_bad',
      );
      const badSpi = Spi(
        id: 's1',
        name: 'S1',
        routes: [ServerRoute(nodeId: 'ssh_bad')],
      );
      final badPlanner = RoutePlanner(
        nodesById: {'cf_bad': badCf, 'ssh_bad': badSsh},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final validation = badPlanner.validate(badSpi);
      expect(
        validation.errors.any(
          (e) => e.kind == RouteValidationErrorKind.credentialKindMismatch,
        ),
        isTrue,
      );

      const goodCf = CloudflareNode(id: 'cf_ok', ownerServerId: 's1');
      const goodSsh = SshNode(
        id: 'ssh_ok',
        ownerServerId: 's1',
        host: 'SSH.Example.COM.',
        credentialId: 'c1',
        via: 'cf_ok',
      );
      const goodSpi = Spi(
        id: 's1',
        name: 'S1',
        routes: [ServerRoute(nodeId: 'ssh_ok')],
      );
      final goodPlanner = RoutePlanner(
        nodesById: {'cf_ok': goodCf, 'ssh_ok': goodSsh},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final graph = goodPlanner.snapshot(
        goodSpi,
        cloudflareTokenOf: (host) => 'live-cf-jwt',
      );
      expect(graph.cloudflareTokens, {'ssh.example.com': 'live-cf-jwt'});
      expect(graph.toJson().containsKey('cloudflareTokens'), isFalse);
      expect(graph.endpointKey.contains('live-cf-jwt'), isFalse);
    });

    test('isTransportFailoverBlocked blocks Cloudflare loginCancelled', () {
      expect(
        isTransportFailoverBlocked(
          const CloudflareAccessErr(
            type: CloudflareAccessErrType.loginCancelled,
            detail: 'cancelled',
          ),
        ),
        isTrue,
      );
    });

    test('SshDiscovery distinguishes Cloudflare drafts and matches saved Cloudflare hops', () {
      final cfDraft = SshHostDraft(
        name: 'box',
        host: 'ssh.example.com',
        cloudflare: true,
      );
      final directDraft = SshHostDraft(name: 'box', host: 'ssh.example.com');
      expect(DiscoveredSshHost.sameDraftWay(cfDraft, directDraft), isFalse);
      expect(DiscoveredSshHost.sameDraftWay(cfDraft, cfDraft), isTrue);

      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfHop = CloudflareNode(id: 'cf1', ownerServerId: 's1');
      const sshNode = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf1',
      );
      const spi = Spi(
        id: 's1',
        name: 'box',
        routes: [ServerRoute(nodeId: 'n1')],
      );
      final nodes = {'cf1': cfHop, 'n1': sshNode};
      final creds = {'c1': cred};
      expect(
        DiscoveredSshHost.matchingRouteNodeId(
          cfDraft,
          spi,
          user: false,
          nodesById: nodes,
          credentialsById: creds,
        ),
        'n1',
      );
      expect(
        DiscoveredSshHost.matchingRouteNodeId(
          directDraft,
          spi,
          user: false,
          nodesById: nodes,
          credentialsById: creds,
        ),
        isNull,
      );
    });

    test('SshDiscovery treats a legacy cloudflared ProxyCommand hop as added', () {
      final cfDraft = SshHostDraft(
        name: 'box',
        host: 'ssh.example.com',
        cloudflare: true,
      );
      final legacyDraft = SshHostDraft(
        name: 'box',
        host: 'ssh.example.com',
        proxyCommand: CloudflareNode.legacyProxyCommand,
      );
      expect(DiscoveredSshHost.sameDraftWay(cfDraft, legacyDraft), isTrue);

      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cmdHop = CommandNode(
        id: 'cmd1',
        ownerServerId: 's1',
        command: CloudflareNode.legacyProxyCommand,
      );
      const sshNode = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cmd1',
      );
      const spi = Spi(
        id: 's1',
        name: 'box',
        routes: [ServerRoute(nodeId: 'n1')],
      );
      expect(
        DiscoveredSshHost.matchingRouteNodeId(
          cfDraft,
          spi,
          user: false,
          nodesById: const {'cmd1': cmdHop, 'n1': sshNode},
          credentialsById: const {'c1': cred},
        ),
        'n1',
      );
    });

    test('a waiter joining a flight already settled on its refused token signs in again', () async {
      final store = Stores.cloudflareToken;
      final exp = BigInt.from(
        DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      );
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'T1',
        expiresAtSec: exp.toInt(),
      );
      final backend = _FakeAccessBackend()
        ..onStartLogin = (host) async {
          final handle = _FakeLoginHandle(
            loginUrl: 'https://$host/cdn-cgi/access/cli',
            app: const CloudflareAccessApp(
              authDomain: 'team.cloudflareaccess.com',
              aud: 'aud-wild',
              hostname: '*.example.com',
            ),
          );
          handle.completer.complete(
            CloudflareTokens(appToken: 'T2', expiresAt: exp),
          );
          return handle;
        };
      final queue = _GatedPromptQueue();
      final mgr = CloudflareAccessManager(
        backend: backend,
        promptQueue: queue,
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) => waitForTokens(),
      );

      final first = mgr.signIn(host: 'b.example.com', tokenStore: store);
      await queue.firstAnswered.future;
      final second = mgr.signIn(
        host: 'b.example.com',
        tokenStore: store,
        refusedToken: 'T1',
      );
      queue.gate.complete();
      expect((await first).appToken, 'T1');
      expect((await second).appToken, 'T2');
      expect(store.tokenForHost('b.example.com')?.appToken, 'T2');
    });

    test('an expired token for the host\'s own app is not replaced by a wildcard', () {
      final store = Stores.cloudflareToken;
      final now = DateTime.utc(2026, 12, 14, 12);
      final valid = now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      final expired = now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'wild',
        expiresAtSec: valid,
      );
      store.saveToken(
        appHostname: 'ssh.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-ssh',
        appToken: 'own',
        expiresAtSec: expired,
      );
      expect(store.tokenForHost('ssh.example.com', now: now), isNull);
      expect(store.tokenForHost('a.example.com', now: now)?.appToken, 'wild');
    });

    test('a token saved while a dial is out still reads as new to it', () async {
      final store = Stores.cloudflareToken;
      final exp = DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      final before = store.revision;
      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          // Another server signs in meanwhile.
          store.saveToken(
            appHostname: '*.example.com',
            authDomain: 'team.cloudflareaccess.com',
            aud: 'aud',
            appToken: 'other',
            expiresAtSec: exp,
          );
          throw const CloudflareBridgeError.loginRequired();
        };
      final mgr = CloudflareAccessManager(backend: backend);
      await expectLater(
        mgr.connect(
          host: 'b.example.com',
          cancel: DialCancel(),
          interactive: false,
          tokenStore: store,
        ),
        throwsA(
          isA<CloudflareAccessErr>().having((e) => e.tokenRevision, 'tokenRevision', before),
        ),
      );
      expect(store.revision, isNot(before));
    });

    test('waiters that joined a settled flight share one new sign-in', () async {
      final store = Stores.cloudflareToken;
      final exp = BigInt.from(
        DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      );
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'T1',
        expiresAtSec: exp.toInt(),
      );
      final backend = _FakeAccessBackend()
        ..onStartLogin = (host) async {
          final handle = _FakeLoginHandle(
            loginUrl: 'https://$host/cdn-cgi/access/cli',
            app: const CloudflareAccessApp(
              authDomain: 'team.cloudflareaccess.com',
              aud: 'aud-wild',
              hostname: '*.example.com',
            ),
          );
          handle.completer.complete(
            CloudflareTokens(appToken: 'T2', expiresAt: exp),
          );
          return handle;
        };
      final queue = _GatedPromptQueue();
      final mgr = CloudflareAccessManager(
        backend: backend,
        promptQueue: queue,
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) => waitForTokens(),
      );
      final first = mgr.signIn(host: 'b.example.com', tokenStore: store);
      await queue.firstAnswered.future;
      final second = mgr.signIn(host: 'b.example.com', tokenStore: store, refusedToken: 'T1');
      final third = mgr.signIn(host: 'b.example.com', tokenStore: store, refusedToken: 'T1');
      queue.gate.complete();
      expect((await first).appToken, 'T1');
      expect((await second).appToken, 'T2');
      expect((await third).appToken, 'T2');
      expect(backend.startLoginCalls, hasLength(2));
    });

    test('a failure a raced dial left for its sign-in passes through the hops above', () {
      RouteDialContext ctx({required bool deferred}) {
        final c = RouteDialContext(
          spi: const Spi(id: 's1', name: 'box'),
          nodesById: const {},
          credentialsById: const {},
        );
        return deferred ? c.deferringBrowserSignIn() : c;
      }

      final signIn = NodeDialFailure(
        nodeId: 'cf',
        failureClass: DialFailureClass.unreachable,
        error: SSHErr(
          type: SSHErrType.connect,
          message: 'login',
          cause: const CloudflareAccessErr(type: CloudflareAccessErrType.loginRequired),
        ),
        stackTrace: StackTrace.current,
      );
      expect(ctx(deferred: true).awaitsSignIn(signIn), isTrue);
      expect(ctx(deferred: false).awaitsSignIn(signIn), isFalse);
    });

    test('a legacy cloudflared draft matches a saved Cloudflare hop', () {
      final legacyDraft = SshHostDraft(
        name: 'box',
        host: 'ssh.example.com',
        proxyCommand: CloudflareNode.legacyProxyCommand,
      );
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfHop = CloudflareNode(id: 'cf1', ownerServerId: 's1');
      const sshNode = SshNode(
        id: 'n1',
        ownerServerId: 's1',
        host: 'ssh.example.com',
        credentialId: 'c1',
        via: 'cf1',
      );
      expect(
        DiscoveredSshHost.matchingRouteNodeId(
          legacyDraft,
          const Spi(id: 's1', name: 'box', routes: [ServerRoute(nodeId: 'n1')]),
          user: false,
          nodesById: const {'cf1': cfHop, 'n1': sshNode},
          credentialsById: const {'c1': cred},
        ),
        'n1',
      );
    });

    test('a token for the host\'s own app replaces an older binding', () {
      final store = Stores.cloudflareToken;
      final exp = DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'old',
        expiresAtSec: exp,
        forHost: 'ssh.example.com',
      );
      store.saveToken(
        appHostname: 'ssh.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-ssh',
        appToken: 'new',
        expiresAtSec: exp,
        forHost: 'ssh.example.com',
      );
      expect(store.tokenForHost('ssh.example.com')?.appToken, 'new');
      expect(store.tokenForHost('a.example.com')?.appToken, 'old');
    });

    test('hop pool splits dials that may prompt but not open a browser only behind Cloudflare', () {
      const cred = SshCredential(id: 'c1', ownerServerId: 's1', user: 'root');
      const cfHop = CloudflareNode(id: 'cf1', ownerServerId: 's1');
      const jumpBehindCf = SshNode(
        id: 'j1',
        ownerServerId: 's1',
        host: 'jump.example.com',
        credentialId: 'c1',
        via: 'cf1',
      );
      const plainJump = SshNode(
        id: 'j2',
        ownerServerId: 's1',
        host: 'jump2.example.com',
        credentialId: 'c1',
      );
      final nodes = <String, Node>{
        'cf1': cfHop,
        'j1': jumpBehindCf,
        'j2': plainJump,
      };
      RouteDialContext ctx({bool? allowBrowserAuth, bool unattended = false}) =>
          RouteDialContext(
            spi: const Spi(id: 's1', name: 'box'),
            nodesById: nodes,
            credentialsById: const {'c1': cred},
            allowBrowserAuth: allowBrowserAuth,
            unattended: unattended ? NonInteractiveSsh() : null,
          );

      expect(ctx().declinesBrowserSignInFor(jumpBehindCf), isFalse);
      expect(
        ctx(allowBrowserAuth: false).declinesBrowserSignInFor(jumpBehindCf),
        isTrue,
      );
      expect(
        ctx(allowBrowserAuth: false).declinesBrowserSignInFor(plainJump),
        isFalse,
      );
      expect(
        ctx(unattended: true).declinesBrowserSignInFor(jumpBehindCf),
        isFalse,
      );

      HopPoolKey key(Node hop, RouteDialContext c) => HopPoolKey.forNode(
        hop,
        nodesById: nodes,
        credentialsById: const {'c1': cred},
        tailscaleAccountsById: const {},
        unattended: c.unattended != null,
        noBrowser: c.declinesBrowserSignInFor(hop),
      );
      // A prompting dial without a browser still joins an interactive one
      // when no Cloudflare hop is on the chain.
      expect(
        key(plainJump, ctx(allowBrowserAuth: false)),
        key(plainJump, ctx()),
      );
      expect(
        key(plainJump, ctx(unattended: true)),
        isNot(key(plainJump, ctx(allowBrowserAuth: false))),
      );
      expect(
        key(jumpBehindCf, ctx(allowBrowserAuth: false)),
        isNot(key(jumpBehindCf, ctx())),
      );
    });

    test('incomplete service token is a credential error, not a host error', () async {
      final mgr = CloudflareAccessManager(backend: _FakeAccessBackend());
      await expectLater(
        mgr.connect(
          host: 'ssh.example.com',
          serviceTokenId: 'id.access',
          cancel: DialCancel(),
          interactive: false,
        ),
        throwsA(
          isA<CloudflareAccessErr>()
              .having((e) => e.type, 'type', CloudflareAccessErrType.invalidCredential)
              .having((e) => e.message, 'message', AppLocalizationsEn().cloudflareInvalidCredential),
        ),
      );
    });

    test('a wildcard token refused for another app is kept for its siblings', () async {
      final store = Stores.cloudflareToken;
      final exp = BigInt.from(
        DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      );
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'wild-token',
        expiresAtSec: exp.toInt(),
        forHost: 'a.example.com',
      );
      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          final token = switch (auth) {
            CloudflareAuth_Token(:final token) => token,
            _ => null,
          };
          if (host == 'ssh2.example.com' && token == 'ssh2-token') {
            return _FakeStreamBackend();
          }
          if (host != 'ssh2.example.com' && token == 'wild-token') {
            return _FakeStreamBackend();
          }
          throw const CloudflareBridgeError.loginRequired();
        }
        ..onStartLogin = (host) async {
          final handle = _FakeLoginHandle(
            loginUrl: 'https://$host/cdn-cgi/access/cli',
            app: const CloudflareAccessApp(
              authDomain: 'team.cloudflareaccess.com',
              aud: 'aud-ssh2',
              hostname: 'ssh2.example.com',
            ),
          );
          handle.completer.complete(
            CloudflareTokens(appToken: 'ssh2-token', expiresAt: exp),
          );
          return handle;
        };
      final mgr = CloudflareAccessManager(
        backend: backend,
        promptQueue: PromptQueue(),
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) => waitForTokens(),
      );

      await expectLater(
        mgr.connect(
          host: 'ssh2.example.com',
          cancel: DialCancel(),
          interactive: false,
          tokenStore: store,
        ),
        throwsA(isA<CloudflareAccessErr>()),
      );
      expect(store.tokenForHost('b.example.com')?.appToken, 'wild-token');

      final t = await mgr.connect(
        host: 'ssh2.example.com',
        cancel: DialCancel(),
        interactive: true,
        tokenStore: store,
      );
      t.destroy();
      expect(backend.startLoginCalls, ['ssh2.example.com']);
      expect(store.tokenForHost('ssh2.example.com')?.appToken, 'ssh2-token');
      expect(store.tokenForHost('b.example.com')?.appToken, 'wild-token');
    });

    test('sign-in never hands back the token Access just refused for the same app', () async {
      final store = Stores.cloudflareToken;
      final exp = BigInt.from(
        DateTime.now().toUtc().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      );
      // Cached for a sibling only, so the host's dial reuses it as a guess.
      store.saveToken(
        appHostname: '*.example.com',
        authDomain: 'team.cloudflareaccess.com',
        aud: 'aud-wild',
        appToken: 'revoked',
        expiresAtSec: exp.toInt(),
        forHost: 'a.example.com',
      );
      final backend = _FakeAccessBackend()
        ..onConnect = (host, auth) async {
          if (auth case CloudflareAuth_Token(:final token) when token == 'fresh') {
            return _FakeStreamBackend();
          }
          throw const CloudflareBridgeError.loginRequired();
        }
        ..onStartLogin = (host) async {
          final handle = _FakeLoginHandle(
            loginUrl: 'https://$host/cdn-cgi/access/cli',
            app: const CloudflareAccessApp(
              authDomain: 'team.cloudflareaccess.com',
              aud: 'aud-wild',
              hostname: '*.example.com',
            ),
          );
          handle.completer.complete(
            CloudflareTokens(appToken: 'fresh', expiresAt: exp),
          );
          return handle;
        };
      var prompts = 0;
      final mgr = CloudflareAccessManager(
        backend: backend,
        promptQueue: PromptQueue(),
        loginPrompt: ({
          required host,
          required loginUrl,
          required app,
          required waitForTokens,
          required cancelLogin,
          required cancel,
        }) {
          prompts++;
          return waitForTokens();
        },
      );

      final t = await mgr.connect(
        host: 'b.example.com',
        cancel: DialCancel(),
        interactive: true,
        tokenStore: store,
      );
      t.destroy();
      expect(prompts, 1);
      expect(store.tokenForHost('a.example.com')?.appToken, 'fresh');
    });
  });
}

/// Holds its first answer back until [gate] completes.
final class _GatedPromptQueue extends PromptQueue {
  final gate = Completer<void>();
  final firstAnswered = Completer<void>();

  @override
  Future<T> add<T>(Future<T> Function() ask, {DialCancel? cancel}) async {
    final value = await super.add(ask, cancel: cancel);
    if (!firstAnswered.isCompleted) {
      firstAnswered.complete();
      await gate.future;
    }
    return value;
  }
}

final class _ThrowingDialHooks implements SshDialHooks {
  const _ThrowingDialHooks(this.error);

  final Object error;

  @override
  Future<SSHSocket> open(SshDialAttempt attempt) => Future<SSHSocket>.error(error);

  @override
  Future<SSHSocket?> master(SshDialAttempt attempt) async => null;

  @override
  Future<SSHClient> client(SshClientAttempt attempt) => throw UnimplementedError();
}

final class _FakeSshClient implements SSHClient {
  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoopTransport implements RouteTransport {
  @override
  Future<void> closeWrite() async {}

  @override
  void destroy() {}

  @override
  Future<void> get done => Future.value();

  @override
  Future<void> flush() async {}

  @override
  bool get halfClose => false;

  @override
  String? get remoteIp => null;

  @override
  StreamSink<List<int>> get sink => StreamController<List<int>>().sink;

  @override
  Stream<Uint8List> get stream => const Stream.empty();
}
