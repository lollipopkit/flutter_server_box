import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/route/node_dialers.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/route_dialer.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/route/route_transport.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/core/ssh/dial_hooks.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart' show RouteCandidate;
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/monitor_http_source.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/fake_agent_health.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

final class _DummyTransport implements RouteTransport {
  _DummyTransport({this.remoteIp});

  var destroyed = false;

  @override
  final String? remoteIp;

  @override
  bool get halfClose => true;

  @override
  Stream<Uint8List> get stream => const Stream.empty();

  @override
  StreamSink<List<int>> get sink => StreamController<List<int>>().sink;

  @override
  Future<void> get done => Future.value();

  @override
  Future<void> closeWrite() async {}

  @override
  Future<void> flush() async {}

  @override
  void destroy() {
    destroyed = true;
  }
}

final class _FakeSshClient implements SSHClient {
  _FakeSshClient(this.label, {this.socketOverride});

  final String label;
  final SSHSocket? socketOverride;
  var closed = false;

  /// `host:port` of every [forwardLocal], which answers [_ForwardRefused].
  final forwarded = <String>[];

  @override
  SSHSocket get socket => socketOverride ?? _FakeSocket();

  @override
  Future<void> get authenticated => Future.value();

  @override
  Future<SSHForwardChannel> forwardLocal(
    String remoteHost,
    int remotePort, {
    String localHost = 'localhost',
    int localPort = 0,
  }) {
    forwarded.add('$remoteHost:$remotePort');
    return Future.error(const _ForwardRefused());
  }

  @override
  bool get isClosed => closed;

  @override
  void close() => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _ForwardRefused implements Exception {
  const _ForwardRefused();
}

final class _FakeSocket implements SSHSocket {
  @override
  Future<void> get done => Future.value();

  @override
  void destroy() {}

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _RecordingDialHooks implements SshDialHooks {
  final List<String> events = [];
  final List<_FakeSshClient> clients = [];

  @override
  Future<SSHSocket> open(SshDialAttempt a) async {
    events.add('open:${a.via.name}:${a.host}:${a.port}');
    return _FakeSocket();
  }

  @override
  Future<SSHSocket?> master(SshDialAttempt a) async {
    events.add('master:${a.host}:${a.port}@${a.through}');
    return _FakeSocket();
  }

  @override
  Future<SSHClient> client(SshClientAttempt a) async {
    events.add('client:${a.user}');
    final client = _FakeSshClient(a.user);
    clients.add(client);
    return client;
  }
}

void main() {
  setUpAll(() async {
    await initRustLibForTest();
  });

  group('RouteDialer race, ordering, and cancellation', () {
    test('race winner cancels losers, destroys loser transports, and runs auth once on winner', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const n1 = SshNode(id: 'ssh-slow', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const n2 = SshNode(id: 'ssh-fast', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv1',
        name: 'srv1',
        routes: [ServerRoute(nodeId: 'ssh-slow'), ServerRoute(nodeId: 'ssh-fast')],
        dialMode: DialMode.race,
      );

      final nodes = {'ssh-slow': n1, 'ssh-fast': n2};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      var slowCancelled = false;
      final slowTransport = _DummyTransport();
      final fastTransport = _DummyTransport();
      final authCalls = <String>[];

      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 20),
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          if (candidate.route.nodeId == 'ssh-slow') {
            cancel.listen(() => slowCancelled = true);
            await Future<void>.delayed(const Duration(milliseconds: 200));
            if (cancel.isCancelled) {
              slowTransport.destroy();
              throw const DialCancelledException();
            }
            return VerifiedSshHandle(
              client: _FakeSshClient('slow'),
              transport: slowTransport,
              deferredIdentity: false,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient('fast'),
            transport: fastTransport,
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async {
          authCalls.add(candidate.route.nodeId);
          return SshConnection(
            route: candidate.route,
            destination: candidate.destination as SshNode,
            client: handle.client,
            onRelease: handle.transport.destroy,
          );
        },
      );

      final result = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {
            'ssh-slow::ssh-ed25519': 'SHA256:k1',
            'ssh-fast::ssh-ed25519': 'SHA256:k2',
          },
        ),
        mode: DialMode.race,
      );

      expect(result.connection.route.nodeId, 'ssh-fast');
      expect(authCalls, ['ssh-fast'], reason: 'auth runs once, on the winner only');
      expect(slowCancelled, isTrue);
      expect(fastTransport.destroyed, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(slowTransport.destroyed, isTrue);
    });

    test('races only consecutive same-protocol runs and tries next protocol only after run fails', () async {
      const mCred = route.MonitorCredential(id: 'mc1', pwd: 'mpw');
      const sCred = route.SshCredential(id: 'sc1', user: 'root', pwd: 'spw');
      final m1 = MonitorNode(id: 'm1', url: Uri.parse('http://10.0.0.1:3770'), credentialId: 'mc1');
      final m2 = MonitorNode(id: 'm2', url: Uri.parse('http://10.0.0.2:3770'), credentialId: 'mc1');
      const s1 = SshNode(id: 's1', host: '10.0.0.1', port: 22, credentialId: 'sc1');
      const spi = Spi(
        id: 'srv-proto',
        name: 'srv-proto',
        routes: [
          ServerRoute(nodeId: 'm1'),
          ServerRoute(nodeId: 'm2'),
          ServerRoute(nodeId: 's1'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = <String, Node>{'m1': m1, 'm2': m2, 's1': s1};
      final creds = <String, route.Credential>{'mc1': mCred, 'sc1': sCred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final started = <String>[];
      var sshStartedWhileMonitorPending = false;
      var m1Done = false;
      var m2Done = false;

      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 15),
        verifyMonitor: (candidate, {required cancel}) async {
          started.add(candidate.route.nodeId);
          await Future<void>.delayed(const Duration(milliseconds: 40));
          if (candidate.route.nodeId == 'm1') m1Done = true;
          if (candidate.route.nodeId == 'm2') m2Done = true;
          throw const SocketException('monitor unreachable');
        },
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          started.add(candidate.route.nodeId);
          if (!m1Done || !m2Done) sshStartedWhileMonitorPending = true;
          return VerifiedSshHandle(
            client: _FakeSshClient('s1'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );

      final result = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {'s1::ssh-ed25519': 'SHA256:k'},
        ),
        mode: DialMode.race,
      );

      expect(result.connection.route.nodeId, 's1');
      expect(sshStartedWhileMonitorPending, isFalse);
      expect(started, ['m1', 'm2', 's1']);
    });

    test('CommandNode and interactive SSH hop never race; they run only after earlier candidates fail', () async {
      const credDirect = route.SshCredential(id: 'c-direct', user: 'root', pwd: 'pw');
      const credInteractive = route.SshCredential(id: 'c-ki', user: 'jump'); // no pwd, no key, no agent
      const cmdNode = CommandNode(id: 'cmd1', command: 'nc %h %p');
      const jumpKi = SshNode(id: 'jump-ki', host: '10.1.0.1', port: 22, credentialId: 'c-ki');
      const nDirect = SshNode(id: 'n-direct', host: '10.0.0.1', port: 22, credentialId: 'c-direct');
      const nViaCmd = SshNode(id: 'n-cmd', host: '10.0.0.2', port: 22, credentialId: 'c-direct', via: 'cmd1');
      const nViaKi = SshNode(id: 'n-ki', host: '10.0.0.3', port: 22, credentialId: 'c-direct', via: 'jump-ki');
      const spi = Spi(
        id: 'srv-defer',
        name: 'srv-defer',
        routes: [
          ServerRoute(nodeId: 'n-cmd'),
          ServerRoute(nodeId: 'n-ki'),
          ServerRoute(nodeId: 'n-direct'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = <String, Node>{
        'cmd1': cmdNode,
        'jump-ki': jumpKi,
        'n-direct': nDirect,
        'n-cmd': nViaCmd,
        'n-ki': nViaKi,
      };
      final creds = <String, route.Credential>{
        'c-direct': credDirect,
        'c-ki': credInteractive,
      };
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final order = <String>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 10),
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          order.add(candidate.route.nodeId);
          if (candidate.route.nodeId == 'n-direct') {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            throw const SocketException('direct down');
          }
          if (candidate.route.nodeId == 'n-cmd') {
            throw const SocketException('cmd failed');
          }
          return VerifiedSshHandle(
            client: _FakeSshClient('ki'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {
            'n-direct::ssh-ed25519': 'SHA256:k1',
            'n-cmd::ssh-ed25519': 'SHA256:k2',
            'n-ki::ssh-ed25519': 'SHA256:k3',
          },
        ),
        mode: DialMode.race,
      );

      expect(res.connection.route.nodeId, 'n-ki');
      expect(
        order,
        ['n-direct', 'n-cmd', 'n-ki'],
        reason: 'direct runs first; deferred CommandNode and interactive hop run sequentially after',
      );
    });

    test('TailcatNode and cold TailscaleNode yield first race slot to direct route', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const tsAcc = TailscaleAccount(id: 'ts-acc', name: 'home');
      const tsNode = TailscaleNode(id: 'ts1', accountId: 'ts-acc');
      const tcNode = TailcatNode(id: 'tc1', address: 'tc-addr');
      const nTs = SshNode(id: 'n-ts', host: '100.64.0.1', port: 22, credentialId: 'c1', via: 'ts1');
      const nTc = SshNode(id: 'n-tc', host: '', port: 22, credentialId: 'c1', via: 'tc1');
      const nDirect = SshNode(id: 'n-direct', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-slowstart',
        name: 'srv-slowstart',
        routes: [
          ServerRoute(nodeId: 'n-ts'),
          ServerRoute(nodeId: 'n-tc'),
          ServerRoute(nodeId: 'n-direct'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = <String, Node>{
        'ts1': tsNode,
        'tc1': tcNode,
        'n-ts': nTs,
        'n-tc': nTc,
        'n-direct': nDirect,
      };
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: {'ts-acc': tsAcc},
      ).candidates(spi);

      final launchOrder = <String>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 40),
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          launchOrder.add(candidate.route.nodeId);
          return VerifiedSshHandle(
            client: _FakeSshClient(candidate.route.nodeId),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          tailscaleAccountsById: {'ts-acc': tsAcc},
          knownHostFingerprints: {
            'n-ts::ssh-ed25519': 'SHA256:k1',
            'n-tc::ssh-ed25519': 'SHA256:k2',
            'n-direct::ssh-ed25519': 'SHA256:k3',
          },
          dialers: NodeDialerRegistry(isTailscaleRunning: (_) => false),
        ),
        mode: DialMode.race,
      );

      expect(res.connection.route.nodeId, 'n-direct');
      expect(launchOrder.first, 'n-direct', reason: 'direct swaps ahead of cold Tailscale/Tailcat');
    });

    test('first-contact waits for recorded-key candidates, then confirms in route order', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const nRecorded = SshNode(id: 'n-rec', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const nUnknown1 = SshNode(id: 'n-u1', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const nUnknown2 = SshNode(id: 'n-u2', host: '10.0.0.3', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-fc',
        name: 'srv-fc',
        routes: [
          ServerRoute(nodeId: 'n-u1'),
          ServerRoute(nodeId: 'n-rec'),
          ServerRoute(nodeId: 'n-u2'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = {'n-rec': nRecorded, 'n-u1': nUnknown1, 'n-u2': nUnknown2};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      var recordedFinished = false;
      final promptOrder = <String>[];

      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          final id = candidate.route.nodeId;
          if (id == 'n-rec') {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            recordedFinished = true;
            throw const SocketException('recorded down');
          }
          // Unrecorded candidates call beforeFirstContactPrompt before prompting.
          if (beforeFirstContactPrompt != null) {
            await beforeFirstContactPrompt();
          }
          expect(recordedFinished, isTrue, reason: 'must not prompt while recorded candidate is in flight');
          promptOrder.add(id);
          if (id == 'n-u1') {
            throw const SocketException('u1 closed');
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(id),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {'n-rec::ssh-ed25519': 'SHA256:known'},
        ),
        mode: DialMode.race,
      );

      expect(res.connection.route.nodeId, 'n-u2');
      expect(promptOrder, ['n-u1', 'n-u2']);
    });

    test('race first-contact gate treats CA-trusted candidates as recorded', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root');
      const nCa = SshNode(
        id: 'n-ca',
        host: 'ca.example.com',
        port: 22,
        credentialId: 'c1',
      );
      const nUnknown = SshNode(
        id: 'n-u1',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
      );
      const spi = Spi(
        id: 'srv-ca-fc',
        name: 'srv-ca-fc',
        routes: [
          ServerRoute(nodeId: 'n-u1'),
          ServerRoute(nodeId: 'n-ca'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = {'n-ca': nCa, 'n-u1': nUnknown};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      var caFinished = false;
      var promptedAfterCa = false;
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          final id = candidate.route.nodeId;
          if (id == 'n-ca') {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            caFinished = true;
            throw const SocketException('ca route down');
          }
          if (beforeFirstContactPrompt != null) {
            await beforeFirstContactPrompt();
          }
          promptedAfterCa = caFinished;
          return VerifiedSshHandle(
            client: _FakeSshClient(id),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );

      final caKeyBlob = BytesBuilder()
        ..add(const [0, 0, 0, 11])
        ..add(utf8.encode('ssh-ed25519'))
        ..add(const [0, 0, 0, 32])
        ..add(List<int>.filled(32, 7));
      final caPublicKey = 'ssh-ed25519 ${base64.encode(caKeyBlob.toBytes())}';

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          hostCertAuthorities: [
            HostCertAuthority(
              publicKey: caPublicKey,
              hosts: '*.example.com',
            ),
          ],
        ),
        mode: DialMode.race,
      );

      expect(res.connection.route.nodeId, 'n-u1');
      expect(
        promptedAfterCa,
        isTrue,
        reason: 'unrecorded candidate must wait for CA-trusted sibling before prompting',
      );
    });

    test('external cancel during race throws DialCancelledException rather than empty RouteDialException', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const n1 = SshNode(id: 'n1', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const n2 = SshNode(id: 'n2', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-cancel',
        name: 'srv-cancel',
        routes: [ServerRoute(nodeId: 'n1'), ServerRoute(nodeId: 'n2')],
        dialMode: DialMode.race,
      );
      final nodes = {'n1': n1, 'n2': n2};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final cancel = DialCancel();
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 50),
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          await cancel.onCancel;
          throw const DialCancelledException();
        },
      );

      final future = dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {
            'n1::ssh-ed25519': 'SHA256:k1',
            'n2::ssh-ed25519': 'SHA256:k2',
          },
        ),
        mode: DialMode.race,
        cancel: cancel,
      );
      final expected = expectLater(future, throwsA(isA<DialCancelledException>()));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      cancel.cancel();
      await expected;
    });

    test('out-of-order failure of u2 never lets u3 prompt before u1', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const u1 = SshNode(id: 'u1', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const u2 = SshNode(id: 'u2', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const u3 = SshNode(id: 'u3', host: '10.0.0.3', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-ooo',
        name: 'srv-ooo',
        routes: [
          ServerRoute(nodeId: 'u1'),
          ServerRoute(nodeId: 'u2'),
          ServerRoute(nodeId: 'u3'),
        ],
        dialMode: DialMode.race,
      );
      final nodes = {'u1': u1, 'u2': u2, 'u3': u3};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final promptOrder = <String>[];
      final dialer = RouteDialer(
        raceStagger: const Duration(milliseconds: 5),
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          final id = c.route.nodeId;
          if (id == 'u2') {
            // Fails immediately BEFORE u1 finishes connecting.
            throw const SocketException('u2 fast fail');
          }
          if (id == 'u1') {
            await Future<void>.delayed(const Duration(milliseconds: 40));
          }
          if (beforeFirstContactPrompt != null) {
            await beforeFirstContactPrompt();
          }
          promptOrder.add(id);
          if (id == 'u1') {
            throw const SocketException('u1 closed');
          }
          return VerifiedSshHandle(
            client: _FakeSshClient(id),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
        ),
        mode: DialMode.race,
      );
      expect(res.connection.route.nodeId, 'u3');
      expect(promptOrder, ['u1', 'u3'], reason: 'u3 must never overtake u1 when u2 fails early');
    });

    test('hop auth failure prunes other bastions sharing the same credentialId', () async {
      const sharedBastionCred = route.SshCredential(id: 'c-bastion', user: 'jump', pwd: 'bad');
      const targetCred = route.SshCredential(id: 'c-target', user: 'root', pwd: 'pw');
      const bastionA = SshNode(id: 'b-a', host: '10.1.0.1', port: 22, credentialId: 'c-bastion');
      const bastionB = SshNode(id: 'b-b', host: '10.1.0.2', port: 22, credentialId: 'c-bastion');
      const viaA = SshNode(id: 't-a', host: '10.0.0.1', port: 22, credentialId: 'c-target', via: 'b-a');
      const viaB = SshNode(id: 't-b', host: '10.0.0.1', port: 22, credentialId: 'c-target', via: 'b-b');
      const direct = SshNode(id: 't-direct', host: '10.0.0.1', port: 22, credentialId: 'c-target');
      const spi = Spi(
        id: 'srv-hop-cred',
        name: 'srv-hop-cred',
        routes: [
          ServerRoute(nodeId: 't-a'),
          ServerRoute(nodeId: 't-b'),
          ServerRoute(nodeId: 't-direct'),
        ],
      );
      final nodes = <String, Node>{
        'b-a': bastionA,
        'b-b': bastionB,
        't-a': viaA,
        't-b': viaB,
        't-direct': direct,
      };
      final creds = <String, route.Credential>{
        'c-bastion': sharedBastionCred,
        'c-target': targetCred,
      };
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final visited = <String>[];
      final dialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          visited.add(c.route.nodeId);
          if (c.route.nodeId == 't-a') {
            throw NodeDialFailure(
              nodeId: 'b-a',
              credentialId: 'c-bastion',
              failureClass: DialFailureClass.authentication,
              error: SSHAuthFailError('bastion auth failed'),
              stackTrace: StackTrace.current,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient('direct'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
        mode: DialMode.sequential,
      );
      expect(res.connection.route.nodeId, 't-direct');
      expect(visited, ['t-a', 't-direct'], reason: 't-b skipped because bastion b-b shares c-bastion');
    });
  });

  group('Failure classification & pruning', () {
    test('host key mismatch excludes only mismatched node; user reject stops immediately', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const n1 = SshNode(id: 'n1', host: '192.168.1.5', port: 22, credentialId: 'c1');
      const n2 = SshNode(id: 'n2', host: 'pub.example.com', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-hk',
        name: 'srv-hk',
        routes: [ServerRoute(nodeId: 'n1'), ServerRoute(nodeId: 'n2')],
      );
      final nodes = {'n1': n1, 'n2': n2};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      // 1. Mismatch on n1 moves on to n2.
      final visitedMismatch = <String>[];
      final mismatchDialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          visitedMismatch.add(c.route.nodeId);
          if (c.route.nodeId == 'n1') {
            throw SSHHostkeyMismatch(SSHHostkeyType.ed25519, Uint8List.fromList([1, 2, 3]));
          }
          return VerifiedSshHandle(
            client: _FakeSshClient('n2'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );
      final res = await mismatchDialer.dial(
        candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
        mode: DialMode.sequential,
      );
      expect(res.connection.route.nodeId, 'n2');
      expect(visitedMismatch, ['n1', 'n2']);

      // 2. User reject on n1 stops immediately (never dials n2).
      final visitedReject = <String>[];
      final rejectDialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          visitedReject.add(c.route.nodeId);
          throw SSHHostkeyRejected('user declined');
        },
      );
      await expectLater(
        rejectDialer.dial(
          candidates,
          context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
          mode: DialMode.sequential,
        ),
        throwsA(
          isA<RouteDialException>().having(
            (e) => e.failures.single.failureClass,
            'class',
            DialFailureClass.userDecision,
          ),
        ),
      );
      expect(visitedReject, ['n1']);
    });

    test('auth failure prunes remaining routes with same credential but allows different credential', () async {
      const c1 = route.SshCredential(id: 'c1', user: 'root', pwd: 'bad');
      const c2 = route.SshCredential(id: 'c2', user: 'ops', pwd: 'good');
      const n1 = SshNode(id: 'n1', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const n2 = SshNode(id: 'n2', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const n3 = SshNode(id: 'n3', host: '10.0.0.3', port: 22, credentialId: 'c2');
      const spi = Spi(
        id: 'srv-auth',
        name: 'srv-auth',
        routes: [
          ServerRoute(nodeId: 'n1'),
          ServerRoute(nodeId: 'n2'),
          ServerRoute(nodeId: 'n3'),
        ],
      );
      final nodes = {'n1': n1, 'n2': n2, 'n3': n3};
      final creds = {'c1': c1, 'c2': c2};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final visited = <String>[];
      final dialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          visited.add(c.route.nodeId);
          return VerifiedSshHandle(
            client: _FakeSshClient(c.route.nodeId),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async {
          if (c.route.nodeId == 'n1') {
            throw NodeDialFailure(
              nodeId: 'n1',
              credentialId: 'c1',
              failureClass: DialFailureClass.authentication,
              error: SSHAuthFailError('Permission denied'),
              stackTrace: StackTrace.current,
            );
          }
          return SshConnection(
            route: c.route,
            destination: c.destination as SshNode,
            client: h.client,
          );
        },
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
        mode: DialMode.sequential,
      );
      expect(res.connection.route.nodeId, 'n3');
      expect(visited, ['n1', 'n3'], reason: 'n2 skipped because it shares c1');
    });

    test('proxy denial prunes routes through that proxy but allows direct route', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const proxy = ProxyNode(id: 'p1', type: ProxyType.socks5, host: '10.0.0.50', port: 1080);
      const n1 = SshNode(id: 'n1', host: '10.0.0.1', port: 22, credentialId: 'c1', via: 'p1');
      const n2 = SshNode(id: 'n2', host: '10.0.0.2', port: 22, credentialId: 'c1', via: 'p1');
      const n3 = SshNode(id: 'n3', host: '10.0.0.3', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-px',
        name: 'srv-px',
        routes: [ServerRoute(nodeId: 'n1'), ServerRoute(nodeId: 'n2'), ServerRoute(nodeId: 'n3')],
      );
      final nodes = <String, Node>{'p1': proxy, 'n1': n1, 'n2': n2, 'n3': n3};
      final creds = {'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final visited = <String>[];
      final dialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          visited.add(c.route.nodeId);
          if (c.route.nodeId == 'n1') {
            throw NodeDialFailure(
              nodeId: 'p1',
              failureClass: DialFailureClass.proxyDenial,
              error: const ProxyDenialException('HTTP 407'),
              stackTrace: StackTrace.current,
            );
          }
          return VerifiedSshHandle(
            client: _FakeSshClient('n3'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
        mode: DialMode.sequential,
      );
      expect(res.connection.route.nodeId, 'n3');
      expect(visited, ['n1', 'n3'], reason: 'n2 skipped because proxy p1 denied');
    });

    test('classifyDialFailure maps typed errors without string matching', () {
      expect(classifyDialFailure(const SocketException('refused')), DialFailureClass.unreachable);
      expect(classifyDialFailure(TimeoutException('timed out')), DialFailureClass.unreachable);
      expect(
        classifyDialFailure(SSHHostkeyMismatch(SSHHostkeyType.ed25519, Uint8List(0))),
        DialFailureClass.verificationMismatch,
      );
      expect(
        classifyDialFailure(SSHHostkeyRejected('declined')),
        DialFailureClass.userDecision,
      );
      expect(
        classifyDialFailure(const MonitorHttpErr(type: MonitorHttpErrType.certChanged)),
        DialFailureClass.verificationMismatch,
      );
      expect(
        classifyDialFailure(const MonitorHttpErr(type: MonitorHttpErrType.certUnconfirmed)),
        DialFailureClass.firstContact,
      );
      expect(
        classifyDialFailure(const ProxyDenialException('407')),
        DialFailureClass.proxyDenial,
      );
      expect(
        classifyDialFailure(const TailscaleErr(type: TailscaleErrType.invalidArg, message: 'bad')),
        DialFailureClass.configuration,
      );
      expect(
        classifyDialFailure(const TailscaleErr(type: TailscaleErrType.authRequired, message: 'signed out')),
        DialFailureClass.unreachable,
      );
    });
  });

  group('Host keys, PromptQueue, ProxyCommand, ControlMaster, Mosh, and Capabilities', () {
    test('NodeHostKeyVerifier accepts sibling destination node key without prompting', () async {
      const spi = Spi(id: 'srv-sib', name: 'srv-sib');
      const n1 = SshNode(id: 'n1', host: '10.0.0.1', port: 22, credentialId: 'c1', ownerServerId: 'srv-sib');
      const n2 = SshNode(id: 'n2', host: 'pub.example.com', port: 22, credentialId: 'c1', ownerServerId: 'srv-sib');

      final rawFp = Uint8List.fromList(List.generate(32, (i) => i + 1));
      final formatted = fingerprintToOpenSsh(rawFp);
      final cache = <String, String>{'${n1.id}::ssh-ed25519': formatted};
      var promptCalls = 0;

      final verifier = NodeHostKeyVerifier(
        node: n2,
        spi: spi,
        cache: cache,
        siblingNodeIds: {n1.id, n2.id},
        persistCallback: (_, _) async {},
        prompt: (_) async {
          promptCalls++;
          return false;
        },
      );

      final verdict = await verifier.check(SSHHostkeyType.ed25519, rawFp);
      expect(verdict, SSHHostkeyVerdict.accept);
      expect(promptCalls, 0);
      expect(cache['${n2.id}::ssh-ed25519'], formatted);
    });

    test('PromptQueue skips cancelled queued prompts without ever invoking them', () async {
      final queue = PromptQueue();
      final firstGate = Completer<void>();
      var secondRan = false;

      final f1 = queue.add(() async {
        await firstGate.future;
        return 'first';
      });
      final cancel2 = DialCancel();
      final f2 = queue.add(() async {
        secondRan = true;
        return 'second';
      }, cancel: cancel2);
      final f2Expect = expectLater(f2, throwsA(isA<DialCancelledException>()));

      cancel2.cancel();
      firstGate.complete();

      expect(await f1, 'first');
      await f2Expect;
      expect(secondRan, isFalse);
    });

    test('CommandNodeDialer expands %h %p %r %n %% and keeps %j empty', () {
      const cmd = CommandNode(
        id: 'cmd',
        command: 'proxy --host %h --port %p --user %r --name %n --jump "%j" --pct %%',
      );
      final expanded = CommandNodeDialer.expandCommand(
        cmd,
        next: const DialTarget(
          host: '10.0.0.9',
          port: 2222,
          user: 'ops',
          originalHost: 'prod-box',
        ),
        context: RouteDialContext(
          spi: const Spi(id: 's', name: 'prod-box'),
          nodesById: const {},
          credentialsById: const {},
        ),
      );
      expect(
        expanded,
        'proxy --host 10.0.0.9 --port 2222 --user ops --name prod-box --jump "" --pct %',
      );
    });

    test('ControlMaster runs only on SshNode without via', () async {
      final hooks = _RecordingDialHooks();
      SshDialHooks.current = hooks;
      addTearDown(() => SshDialHooks.current = null);

      const cred = route.SshCredential(id: 'c1', user: 'jump', pwd: 'pw');
      const proxy = ProxyNode(id: 'p1', type: ProxyType.socks5, host: '10.0.0.50', port: 1080);
      const jumpDirect = SshNode(
        id: 'j-direct',
        host: '10.0.0.10',
        port: 22,
        credentialId: 'c1',
        controlPath: '~/.ssh/cm-%r@%h:%p',
      );
      const jumpViaProxy = SshNode(
        id: 'j-proxy',
        host: '10.0.0.11',
        port: 22,
        credentialId: 'c1',
        via: 'p1',
        controlPath: '~/.ssh/cm-%r@%h:%p',
      );

      final ctx = RouteDialContext(
        spi: const Spi(id: 'srv', name: 'srv'),
        nodesById: {'p1': proxy, 'j-direct': jumpDirect, 'j-proxy': jumpViaProxy},
        credentialsById: {'c1': cred},
        sshHopPool: HopPool<SSHClient>(idleTimeout: Duration.zero),
      );

      if (controlMasterSupported) {
        await const SshHopDialer().open(
          jumpDirect,
          next: const DialTarget(host: '10.0.0.99', port: 22, nodeId: 'dest'),
          context: ctx,
          cancel: DialCancel(),
        );
        expect(hooks.events.any((e) => e.startsWith('master:')), isTrue);
      }

      hooks.events.clear();
      // With `via: 'p1'`, ControlMaster must NOT be used; it must open through p1.
      final proxyViaErr = await const SshHopDialer()
          .open(
            jumpViaProxy,
            next: const DialTarget(host: '10.0.0.99', port: 22, nodeId: 'dest'),
            context: ctx,
            cancel: DialCancel(),
          )
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect(hooks.events.any((e) => e.startsWith('master:')), isFalse);
      expect(hooks.events.any((e) => e.startsWith('open:proxy:')), isTrue);
      // The pooled hop authenticated and forwarded to the target: the path
      // through p1, not ControlMaster.
      expect(proxyViaErr, isA<NodeDialFailure>());
      final failure = proxyViaErr! as NodeDialFailure;
      expect(failure.error, isA<_ForwardRefused>());
      expect(failure.nodeId, 'dest');
      expect(
        hooks.clients.expand((c) => c.forwarded),
        ['10.0.0.99:22'],
      );
    });

    test('SshConnection.canUseMosh and extractMoshRemoteHost enforce direct-only Mosh rule', () {
      const directNode = SshNode(id: 'n-direct', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const viaNode = SshNode(id: 'n-via', host: '10.0.0.1', port: 22, credentialId: 'c1', via: 'tc1');
      final transport = _DummyTransport(remoteIp: '198.51.100.7');
      final client = _FakeSshClient(
        'direct',
        socketOverride: RouteTransportSshSocket(transport),
      );

      final directConn = SshConnection(
        route: const ServerRoute(nodeId: 'n-direct'),
        destination: directNode,
        client: client,
        remoteIp: transport.remoteIp,
      );
      final viaConn = SshConnection(
        route: const ServerRoute(nodeId: 'n-via'),
        destination: viaNode,
        client: client,
      );

      expect(directConn.canUseMosh, isTrue);
      expect(viaConn.canUseMosh, isFalse);
      expect(extractMoshRemoteHost(client, 'fallback.example.com'), '198.51.100.7');
    });

    test('ServerCapabilities.ofSpi computes union over enabled routes only', () {
      final monNode = MonitorNode(
        id: 'm1',
        url: Uri.parse('https://10.0.0.1:3770'),
        credentialId: 'mc1',
      );
      const sshNode = SshNode(
        id: 's1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'sc1',
      );
      final nodes = <String, Node>{'m1': monNode, 's1': sshNode};

      // Both enabled -> union has storedHistory (Monitor) + files/terminal (SSH).
      const both = Spi(
        id: 'srv-cap',
        name: 'srv-cap',
        routes: [
          ServerRoute(nodeId: 'm1', enabled: true),
          ServerRoute(nodeId: 's1', enabled: true),
        ],
      );
      final bothCaps = ServerCapabilities.ofSpi(
        both,
        granted: MonitorAccess.none,
        nodesById: nodes,
      );
      expect(bothCaps.storedHistory, isTrue);
      expect(bothCaps.files, isTrue);
      expect(bothCaps.terminal, isTrue);

      // SSH route disabled -> only Monitor capabilities remain.
      const monOnly = Spi(
        id: 'srv-cap',
        name: 'srv-cap',
        routes: [
          ServerRoute(nodeId: 'm1', enabled: true),
          ServerRoute(nodeId: 's1', enabled: false),
        ],
      );
      final monOnlyCaps = ServerCapabilities.ofSpi(
        monOnly,
        granted: MonitorAccess.none,
        nodesById: nodes,
      );
      expect(monOnlyCaps.storedHistory, isTrue);
      expect(monOnlyCaps.files, isFalse);
      expect(monOnlyCaps.terminal, isFalse);
    });

    test('NodeHostKeyVerifier prompts with isMismatch=true when returnMismatchDirectly is false', () async {
      const spi = Spi(id: 'srv-reinstall', name: 'srv-reinstall');
      const node = SshNode(
        id: 'n1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        ownerServerId: 'srv-reinstall',
      );
      final oldFp = fingerprintToOpenSsh(Uint8List.fromList(List.filled(32, 1)));
      final newBytes = Uint8List.fromList(List.filled(32, 2));
      final newFp = fingerprintToOpenSsh(newBytes);
      final cache = <String, String>{'${node.id}::ssh-ed25519': oldFp};
      final persisted = <String, String>{};
      HostKeyPromptInfo? seenPrompt;

      final verifier = NodeHostKeyVerifier(
        node: node,
        spi: spi,
        cache: cache,
        siblingNodeIds: {node.id},
        returnMismatchDirectly: false,
        persistCallback: (k, v) async => persisted[k] = v,
        prompt: (info) async {
          seenPrompt = info;
          return true;
        },
      );

      final verdict = await verifier.check(SSHHostkeyType.ed25519, newBytes);
      expect(verdict, SSHHostkeyVerdict.accept);
      expect(seenPrompt, isNotNull);
      expect(seenPrompt!.isMismatch, isTrue);
      expect(seenPrompt!.previousFingerprint, oldFp);
      expect(seenPrompt!.fingerprint, newFp);
      expect(persisted['${node.id}::ssh-ed25519'], newFp);
    });

    test('mismatch recovery prompts on bastion hop, prioritizes SSHHostkeyRejected, and respects excludedCredentials', () async {
      // 1. Mismatch on upstream SSH bastion hop retries with
      //    context.returnHostKeyMismatchDirectly == false, and if user rejects
      //    replacement, primaryError surfaces SSHHostkeyRejected (not mismatch).
      const hop = SshNode(
        id: 'hop-1',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-hop',
      );
      const dest1 = SshNode(
        id: 'dest-1',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c-dest',
        via: 'hop-1',
      );
      const dest2 = SshNode(
        id: 'dest-2',
        host: '10.0.0.3',
        port: 22,
        credentialId: 'c-dest',
      );
      final creds = <String, route.Credential>{
        'c-hop': const route.SshCredential(id: 'c-hop', user: 'jump'),
        'c-dest': const route.SshCredential(id: 'c-dest', user: 'root'),
      };
      final nodes = <String, Node>{'hop-1': hop, 'dest-1': dest1, 'dest-2': dest2};
      const spi = Spi(
        id: 'srv-hop-mismatch',
        name: 'srv-hop-mismatch',
        routes: [ServerRoute(nodeId: 'dest-1'), ServerRoute(nodeId: 'dest-2')],
      );
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final seenDirectFlags = <bool>[];
      final rejectDialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          if (c.route.nodeId == 'dest-1') {
            seenDirectFlags.add(context.returnHostKeyMismatchDirectly);
            if (context.returnHostKeyMismatchDirectly) {
              throw NodeDialFailure(
                nodeId: 'hop-1',
                failureClass: DialFailureClass.verificationMismatch,
                error: SSHHostkeyMismatch(
                  SSHHostkeyType.ed25519,
                  Uint8List.fromList([1, 2, 3]),
                ),
                stackTrace: StackTrace.current,
                credentialId: 'c-hop',
              );
            }
            throw NodeDialFailure(
              nodeId: 'hop-1',
              failureClass: DialFailureClass.userDecision,
              error: SSHHostkeyRejected('user declined new bastion key'),
              stackTrace: StackTrace.current,
              credentialId: 'c-hop',
            );
          }
          throw const SocketException('dest-2 unreachable');
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      try {
        await rejectDialer.dial(
          candidates,
          context: RouteDialContext(
            spi: spi,
            nodesById: nodes,
            credentialsById: creds,
            returnHostKeyMismatchDirectly: true,
          ),
          mode: DialMode.sequential,
        );
        fail('expected RouteDialException');
      } on RouteDialException catch (e) {
        expect(seenDirectFlags, [true, false]);
        expect(e.primaryError, isA<SSHHostkeyRejected>());
      }

      // 2. Mismatch recovery skips retrying a candidate whose credential was
      //    already excluded after an authentication failure on another route.
      var dest1Calls = 0;
      final excludedCredDialer = RouteDialer(
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          if (c.route.nodeId == 'dest-1') {
            dest1Calls++;
            throw NodeDialFailure(
              nodeId: 'dest-1',
              failureClass: DialFailureClass.verificationMismatch,
              error: SSHHostkeyMismatch(
                SSHHostkeyType.ed25519,
                Uint8List.fromList([4, 5, 6]),
              ),
              stackTrace: StackTrace.current,
              credentialId: 'c-dest',
            );
          }
          throw NodeDialFailure(
            nodeId: 'dest-2',
            failureClass: DialFailureClass.authentication,
            error: SSHAuthFailError('bad password'),
            stackTrace: StackTrace.current,
            credentialId: 'c-dest',
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      try {
        await excludedCredDialer.dial(
          candidates,
          context: RouteDialContext(
            spi: spi,
            nodesById: nodes,
            credentialsById: creds,
            returnHostKeyMismatchDirectly: true,
          ),
          mode: DialMode.sequential,
        );
        fail('expected RouteDialException');
      } on RouteDialException catch (e) {
        expect(
          dest1Calls,
          1,
          reason: 'must not retry dest-1 when shared credential c-dest already failed auth',
        );
        expect(e.primaryError, isA<SSHAuthFailError>());
      }
    });

    test('RouteDialService.acquireMonitor deduplicates logins, reads capabilities, and evicts on invalidate/network change', () async {
      addTearDown(RouteDialService.resetPoolsForTesting);

      var loginCount = 0;
      var capsCount = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((req) async {
        if (await answerAgentHealth(req)) return;
        final path = req.uri.path;
        if (path == '/api/v1/login') {
          await req.drain<void>();
          loginCount++;
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'token': 'tok-$loginCount'}));
        } else if (path == '/api/v1/capabilities') {
          await req.drain<void>();
          capsCount++;
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'version': '1.2.0',
                'features': ['stream_half_close'],
              }),
            );
        } else {
          await req.drain<void>();
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      await openTestDb();
      addTearDown(closeTestDb);
      final spi = seedMonitorServer(
        id: 'srv-mon-pool',
        name: 'srv-mon-pool',
        url: 'http://127.0.0.1:${server.port}',
        pwd: 'secret',
      );

      // Concurrent acquisitions share one single-flight dial and one login.
      final leases = await Future.wait([
        RouteDialService.acquireMonitor(spi, timeout: const Duration(seconds: 5)),
        RouteDialService.acquireMonitor(spi, timeout: const Duration(seconds: 5)),
        RouteDialService.acquireMonitor(spi, timeout: const Duration(seconds: 5)),
      ]);
      expect(loginCount, 1);
      expect(capsCount, 1);
      expect(identical(leases[0].client, leases[1].client), isTrue);
      expect(identical(leases[0].client, leases[2].client), isTrue);
      expect(
        leases[0].client.supportsStreamHalfClose,
        isTrue,
        reason: 'capabilities() must populate supportsStreamHalfClose on dial',
      );

      // Routed MonitorHttpDataSource.matches returns true for distinct Spi
      // instances with equal routes and matching config digest, and false once
      // the underlying lease is invalidated.
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-pool', name: 'mc-pool', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'm1',
          name: 'm1',
          url: Uri.parse('http://127.0.0.1:${server.port}'),
          credentialId: 'mc-pool',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'm2',
          name: 'm2',
          url: Uri.parse('http://127.0.0.1:${server.port}'),
          credentialId: 'mc-pool',
        ),
      );
      const spiCopyA = Spi(
        id: 'srv-mon-pool-routed',
        name: 'srv-mon-pool-routed',
        routes: [ServerRoute(nodeId: 'm1'), ServerRoute(nodeId: 'm2')],
      );
      final spiCopyB = Spi(
        id: 'srv-mon-pool-routed',
        name: 'srv-mon-pool-routed',
        routes: List<ServerRoute>.of(const [
          ServerRoute(nodeId: 'm1'),
          ServerRoute(nodeId: 'm2'),
        ]),
      );
      final routedLease = await RouteDialService.acquireMonitor(
        spiCopyA,
        timeout: const Duration(seconds: 5),
      );
      final src = MonitorHttpDataSource.fromRouteLease(
        routedLease,
        spi: spiCopyA,
      );
      expect(src.matches(spiCopyB), isTrue);
      routedLease.invalidate();
      expect(routedLease.isAlive, isFalse);
      expect(src.matches(spiCopyB), isFalse);

      // Invalidation marks existing leases stale and the next acquireMonitor
      // dials fresh.
      leases[0].invalidate();
      expect(leases[0].isAlive, isFalse);

      final freshLease = await RouteDialService.acquireMonitor(
        spi,
        timeout: const Duration(seconds: 5),
      );
      expect(loginCount, 3);
      expect(identical(freshLease.client, leases[0].client), isFalse);
      expect(freshLease.isAlive, isTrue);

      // Network change invalidates the fresh lease as well.
      RouteDialService.onNetworkChanged();
      expect(freshLease.isAlive, isFalse);

      src.close();
      leases[0].release();
      leases[1].release();
      leases[2].release();
      freshLease.release();
    });

    test('SshTransferCreds.unlockKeys skips locked fallback keys when primary route uses password only', () async {
      await openTestDb();
      final prevEnabled = KeyPassphrases.enabled;
      KeyPassphrases.enabled = () => false;
      PrivateKeyUnlock.forgetAll();
      addTearDown(() async {
        KeyPassphrases.enabled = prevEnabled;
        PrivateKeyUnlock.forgetAll();
        await closeTestDb();
      });

      final lockedPem = generateSshKeyPair([
        SshKeyAlgorithm.ed25519.name,
        'fallback-key',
        'secret-passphrase',
      ])[0];
      expect(PrivateKeyUnlock.isLocked(lockedPem), isTrue);

      Stores.key.put(
        PrivateKeyInfo(id: 'k-fallback', name: 'k-fallback', key: lockedPem),
      );
      Stores.credential.put(
        const route.SshCredential(
          id: 'c-primary',
          name: 'primary-cred',
          user: 'root',
          pwd: 'pw',
        ),
      );
      Stores.credential.put(
        const route.SshCredential(
          id: 'c-fallback',
          name: 'fallback-cred',
          user: 'root',
          keyIds: ['k-fallback'],
        ),
      );
      Stores.node.put(
        const SshNode(
          id: 'n-primary',
          name: 'primary-node',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c-primary',
        ),
      );
      Stores.node.put(
        const SshNode(
          id: 'n-fallback',
          name: 'fallback-node',
          host: '10.0.0.2',
          port: 22,
          credentialId: 'c-fallback',
        ),
      );
      const spi = Spi(
        id: 'srv-xfer-pwd-primary',
        name: 'srv-xfer-pwd-primary',
        routes: [
          ServerRoute(nodeId: 'n-primary'),
          ServerRoute(nodeId: 'n-fallback'),
        ],
      );
      Stores.server.put(spi);
      final stored = Stores.server.fetchOne('srv-xfer-pwd-primary')!;

      final creds = SshTransferCreds.forServer(stored);
      final fallbackRef = route.SshCredential.keyRefForId('k-fallback');
      expect(creds.privateKeysByKeyId?.containsKey(fallbackRef), isTrue);

      // Must NOT prompt interactively (no Navigator in unit test, so an
      // interactive prompt attempt would throw): the locked fallback key is
      // tried unattended and stripped from both privateKeysByKeyId and
      // routeGraph.privateKeys so dialGraph cannot re-inject it.
      await creds.unlockKeys();
      expect(creds.privateKeysByKeyId?.containsKey(fallbackRef), isFalse);
      expect(creds.routeGraph.privateKeys.containsKey('k-fallback'), isFalse);
    });

    test('unpinned password bastion stays out of parallel races while pinned bastion races', () {
      const cred = route.SshCredential(id: 'c1', user: 'jump', pwd: 'pw');
      const bastion = SshNode(
        id: 'b-pin',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
      );
      const spi = Spi(id: 'srv-b', name: 'srv-b');
      final unpinnedCtx = RouteDialContext(
        spi: spi,
        nodesById: {'b-pin': bastion},
        credentialsById: {'c1': cred},
      );
      expect(unpinnedCtx.sshHopRequiresInteraction(bastion), isTrue);

      final pinnedCtx = RouteDialContext(
        spi: spi,
        nodesById: {'b-pin': bastion},
        credentialsById: {'c1': cred},
        knownHostFingerprints: {'b-pin::ssh-ed25519': 'SHA256:abc'},
      );
      expect(pinnedCtx.sshHopRequiresInteraction(bastion), isFalse);
    });

    test('race rechecks proxy exclusion before accepting a concurrent winner', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const p1 = ProxyNode(id: 'p1', type: ProxyType.socks5, host: '10.0.0.1', port: 1080);
      const p2 = ProxyNode(id: 'p2', type: ProxyType.socks5, host: '10.0.0.2', port: 1080);
      const n1 = SshNode(id: 'n1', host: '10.1.0.1', port: 22, credentialId: 'c1', via: 'p1');
      const n2 = SshNode(id: 'n2', host: '10.1.0.2', port: 22, credentialId: 'c1', via: 'p1');
      const n3 = SshNode(id: 'n3', host: '10.1.0.3', port: 22, credentialId: 'c1', via: 'p2');
      const spi = Spi(
        id: 'srv-proxy-race',
        name: 'srv-proxy-race',
        routes: [ServerRoute(nodeId: 'n1'), ServerRoute(nodeId: 'n2'), ServerRoute(nodeId: 'n3')],
      );
      final nodes = <String, Node>{'p1': p1, 'p2': p2, 'n1': n1, 'n2': n2, 'n3': n3};
      final creds = <String, route.Credential>{'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final n2Gate = Completer<void>();
      final n3Gate = Completer<void>();
      final n2Transport = _DummyTransport();
      final dialer = RouteDialer(
        raceStagger: Duration.zero,
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          if (c.route.nodeId == 'n1') {
            // Wait a tick so n2 is already in flight through p1, then fail with proxyDenial.
            await Future<void>.delayed(const Duration(milliseconds: 5));
            throw NodeDialFailure(
              nodeId: 'p1',
              failureClass: DialFailureClass.proxyDenial,
              error: const ProxyDenialException('407 proxy auth required'),
              stackTrace: StackTrace.current,
            );
          }
          if (c.route.nodeId == 'n2') {
            await n2Gate.future;
            return VerifiedSshHandle(
              client: _FakeSshClient('n2'),
              transport: n2Transport,
              deferredIdentity: false,
            );
          }
          await n3Gate.future;
          return VerifiedSshHandle(
            client: _FakeSshClient('n3'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      final dialFuture = dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {
            'n1::ssh-ed25519': 'SHA256:a',
            'n2::ssh-ed25519': 'SHA256:b',
            'n3::ssh-ed25519': 'SHA256:c',
          },
        ),
        mode: DialMode.race,
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));
      n2Gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      n3Gate.complete();

      final res = await dialFuture;
      expect(res.connection.route.nodeId, 'n3');
      expect(n2Transport.destroyed, isTrue);
    });
  });

  group('Review regressions', () {
    RouteDialer okDialer(List<String> started) => RouteDialer(
      verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
        started.add(candidate.route.nodeId);
        return VerifiedSshHandle(
          client: _FakeSshClient(candidate.route.nodeId),
          transport: _DummyTransport(),
          deferredIdentity: false,
        );
      },
      authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
        route: candidate.route,
        destination: candidate.destination as SshNode,
        client: handle.client,
      ),
    );

    ({List<RouteCandidate> candidates, RouteDialContext context}) pendingSetup(
      List<String> order,
    ) {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const ok = SshNode(id: 'ok', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const pending = SshNode(id: 'pend', host: '10.0.0.2', port: 22, credentialId: 'c1');
      final spi = Spi(
        id: 'srv-pend',
        name: 'srv-pend',
        routes: [for (final id in order) ServerRoute(nodeId: id)],
      );
      final nodes = <String, Node>{'ok': ok, 'pend': pending};
      final creds = <String, route.Credential>{'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
        pendingNodeVias: const {'pend': 'bastion-not-synced'},
      ).candidates(spi);
      return (
        candidates: candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
      );
    }

    test('a pending backup route does not block a healthy primary', () async {
      final setup = pendingSetup(['ok', 'pend']);
      final started = <String>[];
      final result = await okDialer(started).dial(
        setup.candidates,
        context: setup.context,
      );
      expect(result.connection.route.nodeId, 'ok');
      expect(started, ['ok']);
    });

    test('a pending route ahead fails closed before any later route', () async {
      final setup = pendingSetup(['pend', 'ok']);
      final started = <String>[];
      await expectLater(
        okDialer(started).dial(setup.candidates, context: setup.context),
        throwsA(
          isA<RouteDialException>().having(
            (e) => e.failures.single.failureClass,
            'class',
            DialFailureClass.configuration,
          ),
        ),
      );
      expect(started, isEmpty);
    });

    test('a host key mismatch before a pending route still offers replacement', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const a = SshNode(id: 'a', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const b = SshNode(id: 'b', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const c = SshNode(id: 'c', host: '10.0.0.3', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-mm',
        name: 'srv-mm',
        routes: [ServerRoute(nodeId: 'a'), ServerRoute(nodeId: 'b'), ServerRoute(nodeId: 'c')],
      );
      final nodes = <String, Node>{'a': a, 'b': b, 'c': c};
      final creds = <String, route.Credential>{'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
        pendingNodeVias: const {'c': 'bastion-not-synced'},
      ).candidates(spi);
      var promptedReplacement = false;
      final dialer = RouteDialer(
        verifySsh: (candidate, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          final id = candidate.route.nodeId;
          if (id == 'a' && context.returnHostKeyMismatchDirectly) {
            throw NodeDialFailure(
              nodeId: 'a',
              failureClass: DialFailureClass.verificationMismatch,
              error: StateError('mismatch'),
              stackTrace: StackTrace.current,
            );
          }
          if (id == 'a') promptedReplacement = true;
          if (id == 'b') throw const SocketException('unreachable');
          return VerifiedSshHandle(
            client: _FakeSshClient(id),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (candidate, handle, {required cancel}) async => SshConnection(
          route: candidate.route,
          destination: candidate.destination as SshNode,
          client: handle.client,
        ),
      );
      final result = await dialer.dial(
        candidates,
        context: RouteDialContext(spi: spi, nodesById: nodes, credentialsById: creds),
      );
      expect(promptedReplacement, isTrue);
      expect(result.connection.route.nodeId, 'a');
    });

    test('a pinned bastion with a password and a locked key stays out of races', () {
      final lockedPem = generateSshKeyPair([
        SshKeyAlgorithm.ed25519.name,
        'bastion-key',
        'secret',
      ])[0];
      const bastion = SshNode(id: 'b', host: '10.0.0.1', port: 22, credentialId: 'c1');
      final ctx = RouteDialContext(
        spi: const Spi(id: 'srv-b', name: 'srv-b'),
        nodesById: {'b': bastion},
        credentialsById: {
          'c1': const route.SshCredential(
            id: 'c1',
            user: 'jump',
            pwd: 'pw',
            keyIds: ['k'],
          ),
        },
        privateKeysByKeyId: {route.SshCredential.keyRefForId('k'): lockedPem},
        knownHostFingerprints: {'b::ssh-ed25519': 'SHA256:abc'},
      );
      expect(ctx.sshHopRequiresInteraction(bastion), isTrue);
    });

    test('closeWrite half-closes only sockets that can', () {
      expect(SshSocketRouteTransport(_FakeSocket()).halfClose, isFalse);
    });

    test('recorded candidate demoted to first contact prompts ahead of lower-priority unrecorded candidate', () async {
      const cred = route.SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const n0 = SshNode(id: 'n0', host: '10.0.0.1', port: 22, credentialId: 'c1');
      const n1 = SshNode(id: 'n1', host: '10.0.0.2', port: 22, credentialId: 'c1');
      const spi = Spi(
        id: 'srv-demote-order',
        name: 'srv-demote-order',
        routes: [ServerRoute(nodeId: 'n0'), ServerRoute(nodeId: 'n1')],
      );
      final nodes = <String, Node>{'n0': n0, 'n1': n1};
      final creds = <String, route.Credential>{'c1': cred};
      final candidates = RoutePlanner(
        nodesById: nodes,
        credentialsById: creds,
        tailscaleAccountsById: const {},
      ).candidates(spi);

      final n1Waiting = Completer<void>();
      final promptOrder = <String>[];
      final dialer = RouteDialer(
        raceStagger: Duration.zero,
        verifySsh: (c, {required context, required siblingNodeIds, required cancel, beforeFirstContactPrompt}) async {
          if (c.route.nodeId == 'n1') {
            // n1 (unrecorded, lower priority) reaches first-contact gate first.
            n1Waiting.complete();
            await beforeFirstContactPrompt!.call();
            promptOrder.add('n1');
            return VerifiedSshHandle(
              client: _FakeSshClient('n1'),
              transport: _DummyTransport(),
              deferredIdentity: false,
            );
          }
          // n0 (recorded for ssh-rsa, higher priority) waits until n1 is parked
          // at the gate, then unexpectedly hits first contact (e.g. ssh-ed25519).
          await n1Waiting.future;
          await beforeFirstContactPrompt!.call();
          promptOrder.add('n0');
          return VerifiedSshHandle(
            client: _FakeSshClient('n0'),
            transport: _DummyTransport(),
            deferredIdentity: false,
          );
        },
        authenticateSsh: (c, h, {required cancel}) async => SshConnection(
          route: c.route,
          destination: c.destination as SshNode,
          client: h.client,
        ),
      );

      final res = await dialer.dial(
        candidates,
        context: RouteDialContext(
          spi: spi,
          nodesById: nodes,
          credentialsById: creds,
          knownHostFingerprints: {'n0::ssh-rsa': 'SHA256:old-rsa'},
        ),
        mode: DialMode.race,
      );
      expect(promptOrder, ['n0']);
      expect(res.connection.route.nodeId, 'n0');
    });

    test('promoteMonitorAhead backs off credential refusal and retries primary after backoff expires without local edit', () async {
      await openTestDb();
      addTearDown(closeTestDb);
      addTearDown(RouteDialService.resetPoolsForTesting);

      var primaryAccepts = false;
      var primaryLoginCalls = 0;
      final primaryServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => primaryServer.close(force: true));
      primaryServer.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        if (req.uri.path == '/api/v1/login') {
          primaryLoginCalls++;
          if (!primaryAccepts) {
            req.response
              ..statusCode = HttpStatus.unauthorized
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'error': 'invalid credentials'}));
          } else {
            req.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.json
              ..write(jsonEncode({'token': 'primary-tok'}));
          }
        } else if (req.uri.path == '/api/v1/capabilities') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'version': '2.0.0', 'features': const <String>[]}));
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      final fallbackServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => fallbackServer.close(force: true));
      fallbackServer.listen((req) async {
        if (await answerAgentHealth(req)) return;
        await req.drain<void>();
        if (req.uri.path == '/api/v1/login') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'token': 'fallback-tok'}));
        } else if (req.uri.path == '/api/v1/capabilities') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({'version': '2.0.0', 'features': const <String>[]}));
        } else {
          req.response.statusCode = HttpStatus.notFound;
        }
        await req.response.close();
      });

      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-p', name: 'mc-p', pwd: 'secret'),
      );
      Stores.credential.put(
        const route.MonitorCredential(id: 'mc-f', name: 'mc-f', pwd: 'secret'),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-p',
          name: 'mn-p',
          url: Uri.parse('http://127.0.0.1:${primaryServer.port}'),
          credentialId: 'mc-p',
        ),
      );
      Stores.node.put(
        MonitorNode(
          id: 'mn-f',
          name: 'mn-f',
          url: Uri.parse('http://127.0.0.1:${fallbackServer.port}'),
          credentialId: 'mc-f',
        ),
      );
      const spi = Spi(
        id: 'srv-mon-backoff',
        name: 'srv-mon-backoff',
        routes: [ServerRoute(nodeId: 'mn-p'), ServerRoute(nodeId: 'mn-f')],
      );
      Stores.server.put(spi);

      // Initial dial lands on fallback because primary refuses auth.
      final fallbackLease = await RouteDialService.acquireMonitor(
        spi,
        timeout: const Duration(seconds: 5),
      );
      expect(fallbackLease.route.nodeId, 'mn-f');
      expect(primaryLoginCalls, 1);

      final t0 = DateTime.utc(2026, 12, 10, 12, 0);
      // First promotion attempt gets refused and records backoff.
      expect(
        await RouteDialService.promoteMonitorAhead(spi, fallbackLease, now: t0),
        isFalse,
      );
      expect(primaryLoginCalls, 2);

      // Within backoff window, repeated promotions are suppressed (no login sent).
      expect(
        await RouteDialService.promoteMonitorAhead(
          spi,
          fallbackLease,
          now: t0.add(const Duration(minutes: 2)),
        ),
        isFalse,
      );
      expect(primaryLoginCalls, 2);

      // Remote agent recovers without any local config edit; once backoff expires,
      // promoteMonitorAhead retries primary and promotes it.
      primaryAccepts = true;
      expect(
        await RouteDialService.promoteMonitorAhead(
          spi,
          fallbackLease,
          now: t0.add(RouteDialService.monitorRefusalInitialBackoff),
        ),
        isTrue,
      );
      expect(primaryLoginCalls, 3);
      expect(fallbackLease.isAlive, isFalse);

      final promotedLease = await RouteDialService.acquireMonitor(
        spi,
        timeout: const Duration(seconds: 5),
      );
      expect(promotedLease.route.nodeId, 'mn-p');
      fallbackLease.release();
      promotedLease.release();
    });
  });

  group('a via cycle', () {
    // SSH and Monitor hops open their upstream through a pool; a cycle there
    // waited on its own in-flight entry for good (a draft's certificate probe).
    for (final (name, nodes) in [
      (
        'between SSH hops',
        const <Node>[
          SshNode(id: 'a', host: '10.0.0.1', port: 22, credentialId: 'c', via: 'b'),
          SshNode(id: 'b', host: '10.0.0.2', port: 22, credentialId: 'c', via: 'a'),
        ],
      ),
      (
        'on one Monitor hop',
        <Node>[MonitorNode(id: 'm', url: Uri.parse('https://10.0.0.3:3770'), credentialId: 'c', via: 'm')],
      ),
    ]) {
      test('$name is refused before anything is dialed', () async {
        final byId = {for (final n in nodes) n.id: n};
        final target = SshNode(id: 'dest', host: '10.0.0.9', port: 22, credentialId: 'c', via: nodes.first.id);
        await expectLater(
          openTransportChainForNode(
            target,
            context: RouteDialContext(
              spi: const Spi(id: 's', name: 's'),
              nodesById: {...byId, target.id: target},
              credentialsById: const {},
            ),
            cancel: DialCancel(),
          ).timeout(const Duration(seconds: 2)),
          throwsA(isA<RouteConfigurationException>()),
        );
      });
    }
  });

  group('TailscaleNodeDialer', () {
    test('strips surrounding brackets from IPv6 targets before dialing', () async {
      final hooks = _RecordingDialHooks();
      SshDialHooks.current = hooks;
      addTearDown(() => SshDialHooks.current = null);

      const tsAcc = TailscaleAccount(id: 'ts-acc', name: 'home');
      const tsNode = TailscaleNode(id: 'ts1', accountId: 'ts-acc');
      final transport = await const TailscaleNodeDialer().open(
        tsNode,
        next: const DialTarget(host: '[fd7a:115c:a1e0::1]', port: 22),
        context: RouteDialContext(
          spi: const Spi(id: 's', name: 's'),
          nodesById: const {'ts1': tsNode},
          credentialsById: const {},
          tailscaleAccountsById: const {'ts-acc': tsAcc},
        ),
        cancel: DialCancel(),
      );
      transport.destroy();
      expect(hooks.events, ['open:tailscale:fd7a:115c:a1e0::1:22']);
    });
  });
}
