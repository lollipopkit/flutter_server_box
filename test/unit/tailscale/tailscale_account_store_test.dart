import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_planner.dart';
import 'package:server_box/core/ssh_discovery/ssh_discovery.dart';
import 'package:server_box/core/ssh_discovery/tailscale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/socket.dart';
import 'package:server_box/data/model/route/legacy_spi.dart' show PendingViaRef;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../helpers/idle_ssh_socket.dart';
import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

final class _FakeConn implements TailscaleConn {
  final _in = StreamController<Uint8List>();
  final _done = Completer<void>();
  final written = <Uint8List>[];
  bool writeClosed = false;
  bool closed = false;

  void pushFromRemote(List<int> data) {
    if (!_in.isClosed) _in.add(Uint8List.fromList(data));
  }

  void completeRemote() {
    if (!_in.isClosed) unawaited(_in.close());
  }

  @override
  Stream<Uint8List> get stream => _in.stream;

  @override
  Future<void> write(Uint8List data) async {
    written.add(Uint8List.fromList(data));
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> closeWrite() async {
    writeClosed = true;
  }

  @override
  Future<void> close() async {
    destroy();
  }

  @override
  void destroy() {
    if (closed) return;
    closed = true;
    if (!_in.isClosed) unawaited(_in.close());
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> get done => _done.future;
}

final class _FakeTailscaleEngine implements TailscaleEngine {
  var _nextHandle = 1;
  final openedByAccount = <String, int>{};
  final openedAccounts = <TailscaleAccount>[];
  final stateDirsByHandle = <int, String>{};
  final controlByHandle = <int, String>{};
  /// Held open by a test to stretch a start.
  Completer<void>? startGate;
  final startStarted = Completer<void>();
  /// Held open by a test to stretch a closeNode call.
  Completer<void>? closeGate;
  final closedStarted = Completer<void>();
  final stateByHandle = <int, TailscaleNodeState>{};
  final dialedTargets = <(int handle, String host, int port)>[];
  final closedHandles = <int>[];
  final loggedOutHandles = <int>[];
  bool failLogout = false;
  _FakeConn Function(int handle, String host, int port)? onDial;

  @override
  bool get isAvailable => true;

  @override
  Future<int> openNode({
    required TailscaleAccount account,
    required String stateDir,
    required String defaultHostname,
  }) async {
    final existing = openedByAccount[account.id];
    if (existing != null) return existing;
    openedAccounts.add(account);
    final h = _nextHandle++;
    openedByAccount[account.id] = h;
    stateDirsByHandle[h] = stateDir;
    controlByHandle[h] = account.controlUrl?.trim() ?? '';
    stateByHandle[h] = TailscaleNodeState(
      state: account.authMode == TailscaleAuthMode.authKey
          ? TailscaleBackendState.running
          : TailscaleBackendState.needsLogin,
      ips: account.authMode == TailscaleAuthMode.authKey
          ? const ['100.64.0.2']
          : const [],
    );
    return h;
  }

  @override
  int lookupNode(String accountId) => openedByAccount[accountId] ?? 0;

  /// Creates the state directory and its control marker, as the native node
  /// does.
  @override
  Future<void> startNode(int handle) async {
    final dir = Directory(stateDirsByHandle[handle]!)..createSync(recursive: true);
    File('${dir.path}/serverbox-control').writeAsStringSync(controlByHandle[handle]!);
    if (startGate != null && !startStarted.isCompleted) {
      startStarted.complete();
    }
    await startGate?.future;
  }

  @override
  Future<void> startLoginInteractive(int handle) async {
    stateByHandle[handle] = const TailscaleNodeState(
      state: TailscaleBackendState.needsLogin,
      authUrl: 'https://login.tailscale.com/a/fake-token',
    );
  }

  @override
  Future<void> waitUp(int handle, Duration timeout) async {
    final st = stateByHandle[handle];
    if (st?.state == TailscaleBackendState.needsLogin) {
      throw TailscaleErr(
        type: TailscaleErrType.authRequired,
        message: 'Sign in required',
        authUrl: st?.authUrl,
      );
    }
  }

  /// Optional override to control getState timing/results per call.
  Future<TailscaleNodeState> Function(int handle)? onGetState;
  @override
  Future<TailscaleNodeState> getState(int handle) async =>
      onGetState != null
          ? onGetState!(handle)
          : (stateByHandle[handle] ?? const TailscaleNodeState());

  @override
  Future<String> statusJson(int handle, Duration timeout) async =>
      jsonEncode({
        'BackendState': 'Running',
        'Peer': {},
      });

  @override
  Future<TailscaleConn> dialTcp(
    int handle,
    String host,
    int port,
    Duration timeout,
  ) async {
    dialedTargets.add((handle, host, port));
    return onDial?.call(handle, host, port) ?? _FakeConn();
  }

  @override
  Future<void> logoutNode(int handle, Duration timeout) async {
    loggedOutHandles.add(handle);
    await closeNode(handle);
    if (failLogout) {
      throw const TailscaleErr(
        type: TailscaleErrType.timeout,
        message: 'Logout timed out',
      );
    }
  }

  @override
  Future<void> closeNode(int handle) async {
    if (closeGate != null) {
      if (!closedStarted.isCompleted) closedStarted.complete();
      await closeGate!.future;
    }
    closedHandles.add(handle);
    openedByAccount.removeWhere((_, v) => v == handle);
    stateByHandle.remove(handle);
  }

  final deletedAccountIds = <String>{};

  @override
  void setAccountDeleted(String accountId, {required bool deleted}) {
    if (deleted) {
      deletedAccountIds.add(accountId);
    } else {
      deletedAccountIds.remove(accountId);
    }
  }

  final validatedTailcatAddrs = <String>[];
  final dialedTailcatTargets = <(String addr, int port, String? derpMapUrl)>[];
  bool Function(String addr)? onValidateTailcat;
  _FakeConn Function(String addr, int port, String? derpMapUrl)? onDialTailcat;

  @override
  bool validateTailcatAddr(String address) {
    validatedTailcatAddrs.add(address);
    return onValidateTailcat?.call(address) ?? true;
  }

  @override
  Future<TailscaleConn> dialTailcatTcp(
    String address,
    int port, {
    String? derpMapUrl,
    required Duration timeout,
  }) async {
    dialedTailcatTargets.add((address, port, derpMapUrl));
    return onDialTailcat?.call(address, port, derpMapUrl) ?? _FakeConn();
  }
}

void main() {
  setUpAll(initRustLibForTest);

  setUp(() async {
    await openTestDb();
    if (!getIt.isRegistered<ServerStore>()) {
      getIt.registerSingleton<ServerStore>(ServerStore());
    }
    if (!getIt.isRegistered<TailscaleAccountStore>()) {
      getIt.registerSingleton<TailscaleAccountStore>(TailscaleAccountStore());
    }
  });

  tearDown(closeTestDb);

  test('TailscaleAccount model validates control URL, hostname, and auth key', () {
    const validInteractive = TailscaleAccount(
      id: 'a1',
      name: 'Personal',
      hostname: 'my-mac',
    );
    expect(validInteractive.isComplete, isTrue);
    expect(validInteractive.controlHostLabel, 'tailscale.com');
    expect(validInteractive.label, 'tailscale.com · my-mac');

    const headscaleAuthKey = TailscaleAccount(
      id: 'a2',
      name: 'Homelab',
      controlUrl: 'https://hs.example.com:8443',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-123',
      ephemeral: true,
    );
    expect(headscaleAuthKey.isComplete, isTrue);
    expect(headscaleAuthKey.controlHostLabel, 'hs.example.com:8443');
    expect(headscaleAuthKey.toString(), isNot(contains('tskey-auth-123')));

    const missingKey = TailscaleAccount(
      id: 'a3',
      name: 'Missing Key',
      authMode: TailscaleAuthMode.authKey,
    );
    expect(missingKey.isComplete, isFalse);

    expect(TailscaleAccount.isValidControlUrl('ftp://invalid'), isFalse);
    expect(TailscaleAccount.isValidControlUrl('https://hs.example.com'), isTrue);
    expect(TailscaleAccount.isValidHostname('bad host!'), isFalse);
    expect(TailscaleAccount.isValidHostname('serverbox-phone'), isTrue);
  });

  test('RoutePlanner validates TailscaleNode hop constraints and disables Mosh on hopped routes', () {
    const account = TailscaleAccount(id: 'a1', name: 'Work');
    const tsNode = TailscaleNode(id: 'ts-a1', name: 'Work', accountId: 'a1');
    final sshViaTs = sshServerFixture(
      id: 's1',
      name: 'ts',
      host: '100.64.0.1',
      via: tsNode.id,
    );
    final planner = RoutePlanner(
      nodesById: {...sshViaTs.nodesById, tsNode.id: tsNode},
      credentialsById: sshViaTs.credentialsById,
      tailscaleAccountsById: const {'a1': account},
    );
    expect(planner.validate(sshViaTs.spi).isValid, isTrue);
    expect(tsNode.kind.isDeviceLocalHop, isTrue);
    expect(tsNode.via, isNull);

    final dummyClient = SSHClient(IdleSshSocket(), username: 'root');
    addTearDown(dummyClient.close);
    final sshDest = sshViaTs.nodes.whereType<SshNode>().single;
    expect(
      SshConnection(
        route: sshViaTs.spi.routes.single,
        destination: sshDest,
        client: dummyClient,
      ).canUseMosh,
      isFalse,
    );

    // Missing TailscaleAccount fails validation.
    final missingAccPlanner = RoutePlanner(
      nodesById: {...sshViaTs.nodesById, tsNode.id: tsNode},
      credentialsById: sshViaTs.credentialsById,
      tailscaleAccountsById: const {},
    );
    expect(
      missingAccPlanner.validate(sshViaTs.spi).errors.map((e) => e.kind),
      contains(RouteValidationErrorKind.missingTailscaleAccount),
    );

    // TailscaleNode cannot be placed directly in Spi.routes as a destination.
    expect(
      planner
          .validate(
            const Spi(
              id: 's2',
              name: 'ts-dest',
              routes: [ServerRoute(nodeId: 'ts-a1')],
            ),
          )
          .errors
          .map((e) => e.kind),
      contains(RouteValidationErrorKind.nonDestinationRoute),
    );
  });

  test('TailscaleAccountStore enforces unique names and tracks SSH + Monitor usage', () {
    const a1 = TailscaleAccount(id: 'a1', name: 'Work');
    const dup = TailscaleAccount(id: 'a2', name: 'Work');
    Stores.tailscaleAccount.put(a1);
    expect(() => Stores.tailscaleAccount.put(dup), throwsA(isA<DuplicateNameException>()));

    final tsNode = Stores.node.ensureTailscaleNode('a1', accountName: 'Work');
    seedDualServer(
      id: 's1',
      name: 'App',
      host: '100.64.0.1',
      sshVia: tsNode.id,
      monitorUrl: 'https://100.64.0.1:3770',
      monitorVia: tsNode.id,
    );
    expect(Stores.tailscaleAccount.serversUsing('a1'), 1);

    // Deleting a referenced Tailscale account is refused until detached (#2107).
    expect(
      () => Stores.tailscaleAccount.deleteById('a1'),
      throwsA(
        isA<SharedObjectInUseException>().having(
          (e) => e.affectedServerIds,
          'affectedServerIds',
          contains('s1'),
        ),
      ),
    );
    expect(Stores.tailscaleAccount.fetchOneRaw('a1'), isNotNull);

    // Once no server references it, deleting removes both the account and its
    // unreferenced shared TailscaleNode.
    Stores.server.deleteById('s1');
    Stores.tailscaleAccount.deleteById('a1');
    expect(Stores.tailscaleAccount.fetchOneRaw('a1'), isNull);
    expect(
      Stores.node.db.select('SELECT 1 FROM node WHERE id = ?;', [tsNode.id]),
      isEmpty,
    );
  });

  test('TailscaleManager runs multiple accounts side by side with isolated state dirs', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-mgr-test-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine();
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );

    const accA = TailscaleAccount(
      id: 'acc-a',
      name: 'Work',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-a',
    );
    const accB = TailscaleAccount(
      id: 'acc-b',
      name: 'Personal',
      authMode: TailscaleAuthMode.interactive,
    );

    final sockA = await mgr.connectSsh(accA, '100.64.0.10', 22);
    expect(sockA.accountLabel, 'Work');
    expect(engine.dialedTargets, hasLength(1));

    final loginState = await mgr.startInteractiveLogin(accB);
    expect(loginState.needsLogin, isTrue);
    expect(loginState.authUrl, 'https://login.tailscale.com/a/fake-token');

    final hA = engine.lookupNode('acc-a');
    final hB = engine.lookupNode('acc-b');
    expect(hA, isNot(equals(hB)));
    expect(engine.stateDirsByHandle[hA], isNot(equals(engine.stateDirsByHandle[hB])));

    final connected = mgr.stateChanges.firstWhere(
      (event) => event.$1 == accB.id && event.$2.isRunning,
    );
    engine.stateByHandle[hB] = const TailscaleNodeState(
      state: TailscaleBackendState.running,
    );
    await connected.timeout(const Duration(seconds: 5));
    expect(mgr.stateOf(accB.id).isRunning, isTrue);

    await sockA.close();
    await mgr.onAccountDeleted(accA);
    expect(engine.closedHandles, contains(hA));
    expect(engine.lookupNode('acc-a'), 0);
    expect(engine.lookupNode('acc-b'), hB);
  });

  test('TailscaleManager.hasLocalState detects state dir contents and clears on logout', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-local-state-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine();
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );
    const acc = TailscaleAccount(id: 'acc-state', name: 'StateCheck');
    expect(await mgr.hasLocalState(acc), isFalse);

    final stateDir = Directory(await mgr.stateDirFor(acc.id))
      ..createSync(recursive: true);
    expect(await mgr.hasLocalState(acc), isFalse);

    File('${stateDir.path}${Platform.pathSeparator}tailscaled.state')
        .writeAsStringSync('{}');
    expect(await mgr.hasLocalState(acc), isTrue);

    await mgr.logout(acc.id);
    expect(await mgr.hasLocalState(acc), isFalse);
  });

  test('bridgeTailscaleConnToSocket half-closes outbound write on socket close while reading', () async {
    final fakeConn = _FakeConn();
    final socket = await bridgeTailscaleConnToSocket(fakeConn);
    addTearDown(socket.destroy);

    final chunks = <String>[];
    final sockDone = Completer<void>();
    socket.listen(
      (chunk) => chunks.add(utf8.decode(chunk)),
      onDone: () {
        if (!sockDone.isCompleted) sockDone.complete();
      },
    );

    socket.add(utf8.encode('REQ'));
    await socket.flush();
    await socket.close();

    // Poll briefly until loopback read onDone invokes conn.closeWrite().
    for (var i = 0; i < 40 && !fakeConn.writeClosed; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(fakeConn.writeClosed, isTrue);
    expect(fakeConn.closed, isFalse);

    fakeConn.pushFromRemote(utf8.encode('RESP'));
    fakeConn.completeRemote();
    await sockDone.future.timeout(const Duration(seconds: 2));
    expect(chunks.join(), 'RESP');
    expect(fakeConn.written.map(utf8.decode).join(), 'REQ');
  });

  test('ServerStore retains matching pending Tailscale links across rename and clears on deleteById', () {
    final oldFixture = dualServerFixture(
      id: 'srv-ts-old',
      name: 'old-host',
      host: '100.64.0.10',
      monitorUrl: 'https://100.64.0.10:3770',
    );
    final sshNodeId = oldFixture.nodes.whereType<SshNode>().single.id;
    final monNodeId = oldFixture.nodes.whereType<MonitorNode>().single.id;
    Stores.server.saveWithOwned(
      oldFixture.spi,
      credentials: oldFixture.credentials,
      nodes: oldFixture.nodes,
      deferredPendingNodes: const [
        TailscaleNode(id: 'ts-node-ssh', name: 'ts-pending', accountId: 'ts-pending'),
        TailscaleNode(id: 'ts-node-mon', name: 'ts-pending-mon', accountId: 'ts-pending-mon'),
      ],
      pendingViaRefs: [
        PendingViaRef(nodeId: sshNodeId, targetNodeId: 'ts-node-ssh'),
        PendingViaRef(nodeId: monNodeId, targetNodeId: 'ts-node-mon'),
      ],
      strict: false,
    );
    Stores.server.dropCache();
    expect(Stores.server.pendingSshTailscaleIdOf('srv-ts-old'), 'ts-pending');
    expect(
      Stores.server.pendingMonitorTailscaleIdOf('srv-ts-old'),
      'ts-pending-mon',
    );

    final storedOld = Stores.server.fetchOneRaw('srv-ts-old')!;
    final newSpi = storedOld.copyWith(id: 'srv-ts-new', name: 'new-host');
    Stores.server.rename(storedOld, newSpi);
    expect(Stores.server.pendingSshTailscaleIdOf('srv-ts-old'), isNull);
    expect(Stores.server.pendingMonitorTailscaleIdOf('srv-ts-old'), isNull);
    expect(Stores.server.pendingSshTailscaleIdOf('srv-ts-new'), 'ts-pending');
    expect(
      Stores.server.pendingMonitorTailscaleIdOf('srv-ts-new'),
      'ts-pending-mon',
    );

    Stores.server.deleteById('srv-ts-new');
    expect(Stores.server.pendingSshTailscaleIdOf('srv-ts-new'), isNull);
    expect(Stores.server.pendingMonitorTailscaleIdOf('srv-ts-new'), isNull);
  });

  test('bridgeTailscaleConnToSocket relays bytes bidirectionally over loopback', () async {
    final fakeConn = _FakeConn();
    final socket = await bridgeTailscaleConnToSocket(fakeConn);
    addTearDown(socket.destroy);

    final received = Completer<String>();
    final buffer = StringBuffer();
    socket.listen((chunk) {
      buffer.write(utf8.decode(chunk));
      if (!received.isCompleted && buffer.length >= 'pong'.length) {
        received.complete(buffer.toString());
      }
    });

    socket.add(utf8.encode('ping'));
    await socket.flush();
    fakeConn.pushFromRemote(utf8.encode('pong'));

    expect(await received.future.timeout(const Duration(seconds: 2)), 'pong');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      fakeConn.written.map(utf8.decode).join(),
      contains('ping'),
    );
  });

  test('NativeTailscaleEngine loads bundled C ABI and opens/closes a node cleanly', () async {
    final engine = NativeTailscaleEngine();
    if (!engine.isAvailable) {
      markTestSkipped('serverbox_tsnet native asset not bundled in this build');
      return;
    }
    final tmp = await Directory.systemTemp.createTemp('ts-ffi-smoke-');
    addTearDown(() => tmp.delete(recursive: true));

    expect(engine.lookupNode('nonexistent-account'), 0);
    const acc = TailscaleAccount(
      id: 'ffi-smoke-acc',
      name: 'FFI Smoke',
      hostname: 'serverbox-test',
    );
    final handle = await engine.openNode(
      account: acc,
      stateDir: tmp.path,
      defaultHostname: 'serverbox-test',
    );
    expect(handle, greaterThan(0));
    expect(engine.lookupNode(acc.id), handle);
    final state = await engine.getState(handle);
    expect(state.state, TailscaleBackendState.noState);
    await engine.closeNode(handle);
    expect(engine.lookupNode(acc.id), 0);
  });

  test('TailscaleAccount URL validators reject userInfo and unsafe auth schemes', () {
    expect(TailscaleAccount.isValidControlUrl('https://headscale.example.com'), isTrue);
    expect(TailscaleAccount.isValidControlUrl('https://user:pass@headscale.example.com'), isFalse);
    expect(TailscaleAccount.isSafeAuthUrl('https://login.tailscale.com/a/123'), isTrue);
    expect(TailscaleAccount.isSafeAuthUrl('http://login.tailscale.com/a/123'), isFalse);
    expect(
      TailscaleAccount.isSafeAuthUrl(
        'http://headscale.local:8080/register',
        controlUrl: 'http://headscale.local:8080',
      ),
      isTrue,
    );
    expect(TailscaleAccount.isSafeAuthUrl('file:///etc/passwd'), isFalse);
    expect(TailscaleAccount.isSafeAuthUrl('smb://evil.local/share'), isFalse);
    expect(TailscaleAccount.isSafeAuthUrl('https://u:p@login.tailscale.com/a/1'), isFalse);
  });

  test('TailscaleManager rejects path traversal account IDs and cleans orphaned dirs', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-security-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine();
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );

    for (final bad in ['', '   ', '.', '..']) {
      await expectLater(
        () => mgr.stateDirFor(bad),
        throwsA(
          isA<TailscaleErr>().having(
            (e) => e.type,
            'type',
            TailscaleErrType.invalidArg,
          ),
        ),
      );
    }

    // Create an orphaned state dir and a valid account dir.
    final keepDir = Directory(await mgr.stateDirFor('acc-keep'))
      ..createSync(recursive: true);
    final orphanDir = Directory('${tmp.path}${Platform.pathSeparator}acc-orphan')
      ..createSync(recursive: true);
    await mgr.reconcileAccounts(const [
      TailscaleAccount(id: 'acc-keep', name: 'Keep'),
    ]);
    await mgr.settled();
    expect(keepDir.existsSync(), isTrue);
    expect(orphanDir.existsSync(), isFalse);
  });

  test('TailscaleManager.logout revokes stopped account with persisted state', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-offline-logout-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine();
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );
    const acc = TailscaleAccount(id: 'acc-offline', name: 'OfflineLogout');
    final dir = Directory(await mgr.stateDirFor(acc.id))
      ..createSync(recursive: true);
    File('${dir.path}${Platform.pathSeparator}tailscaled.state')
        .writeAsStringSync('{}');

    await mgr.logout(acc.id, account: acc);
    expect(engine.stateDirsByHandle, isNotEmpty);
    expect(engine.loggedOutHandles, isNotEmpty);
    expect(dir.existsSync(), isFalse);
  });

  test('TailscaleManager.logout surfaces revocation error and keeps local state for retry', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-failed-logout-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine()..failLogout = true;
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );
    const acc = TailscaleAccount(
      id: 'acc-fail-logout',
      name: 'FailLogout',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-1',
    );
    await mgr.ensureStarted(acc);
    final dir = Directory(await mgr.stateDirFor(acc.id))
      ..createSync(recursive: true);
    File('${dir.path}${Platform.pathSeparator}tailscaled.state')
        .writeAsStringSync('{}');

    await expectLater(
      () => mgr.logout(acc.id, account: acc),
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.timeout,
        ),
      ),
    );
    // Local state stays on disk so the user can retry sign-out.
    expect(await mgr.hasLocalState(acc), isTrue);

    // Retry once revocation succeeds: local state is now wiped.
    engine.failLogout = false;
    await mgr.logout(acc.id, account: acc);
    expect(await mgr.hasLocalState(acc), isFalse);
  });

  Future<(TailscaleManager, _FakeTailscaleEngine, Directory)> tempManager(
    String prefix,
  ) async {
    final tmp = await Directory.systemTemp.createTemp(prefix);
    addTearDown(() => tmp.delete(recursive: true));
    final engine = _FakeTailscaleEngine();
    final mgr = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );
    return (mgr, engine, tmp);
  }

  const keyed = TailscaleAccount(
    id: 'acc-keyed',
    name: 'Keyed',
    authMode: TailscaleAuthMode.authKey,
    authKey: 'tskey-auth-1',
  );
  final headscale = keyed.copyWith(controlUrl: () => 'https://hs.example.com');

  Future<void> seedState(TailscaleManager mgr, String id, {String? control}) async {
    final dir = Directory(await mgr.stateDirFor(id))..createSync(recursive: true);
    File('${dir.path}/tailscaled.state').writeAsStringSync('{}');
    if (control != null) File('${dir.path}/serverbox-control').writeAsStringSync(control);
  }

  test('TailscaleManager.reconcileAccounts restarts a node whose settings changed over sync', () async {
    final (mgr, engine, _) = await tempManager('ts-reconcile-');
    final handle = await mgr.ensureStarted(keyed);

    // No provider involved: the manager alone knows the running settings.
    await mgr.reconcileAccounts([headscale]);
    expect(engine.closedHandles, contains(handle));
    expect(engine.lookupNode(keyed.id), 0);
  });

  test('TailscaleManager.ensureStarted restarts a node started with other settings', () async {
    final (mgr, engine, _) = await tempManager('ts-restart-');
    final first = await mgr.ensureStarted(keyed);
    final second = await mgr.ensureStarted(keyed.copyWith(hostname: () => 'renamed'));
    expect(second, isNot(first));
    expect(engine.closedHandles, contains(first));
    expect(engine.openedAccounts.last.hostname, 'renamed');

    // A name-only edit keeps the running node.
    expect(await mgr.ensureStarted(keyed.copyWith(hostname: () => 'renamed', name: 'X')), second);
  });

  test('TailscaleManager revokes and wipes state issued by a previous control server', () async {
    final (mgr, engine, _) = await tempManager('ts-control-switch-');
    await mgr.ensureStarted(keyed);
    final dir = await mgr.stateDirFor(keyed.id);
    expect(File('$dir/serverbox-control').readAsStringSync(), '');
    await mgr.disconnect(keyed.id);
    File('$dir/tailscaled.state').writeAsStringSync('{}');

    await mgr.ensureStarted(headscale);
    // The old node key was logged out of tailscale.com, not of Headscale.
    expect(engine.loggedOutHandles, hasLength(1));
    expect(engine.openedAccounts[engine.openedAccounts.length - 2].controlUrl, isNull);
    expect(File('$dir/tailscaled.state').existsSync(), isFalse);
    expect(File('$dir/serverbox-control').readAsStringSync(), 'https://hs.example.com');
  });

  test('TailscaleManager: a caller joining a start never gets the node opened to revoke the old key', () async {
    final (mgr, engine, _) = await tempManager('ts-revoke-race-');
    await seedState(mgr, keyed.id, control: '');
    final gate = engine.startGate = Completer<void>();

    final first = mgr.ensureStarted(headscale);
    // Let the first caller reach the revocation node's start.
    await Future<void>.delayed(Duration.zero);
    expect(engine.openedAccounts.single.controlUrl, isNull);
    final second = mgr.ensureStarted(headscale);
    gate.complete();
    engine.startGate = null;

    final handle = await first;
    expect(await second, handle);
    expect(engine.loggedOutHandles, isNot(contains(handle)));
    expect(engine.openedAccounts.last.controlUrl, 'https://hs.example.com');
  });

  test('TailscaleManager: a start with the new settings is joined, not restarted', () async {
    final (mgr, engine, _) = await tempManager('ts-join-new-');
    await mgr.ensureStarted(keyed);
    final renamed = keyed.copyWith(hostname: () => 'renamed');
    final gate = engine.startGate = Completer<void>();
    final first = mgr.ensureStarted(renamed);
    await Future<void>.delayed(Duration.zero);
    final second = mgr.ensureStarted(renamed);
    final reconcile = mgr.reconcileAccounts([renamed]);
    gate.complete();
    engine.startGate = null;
    final handle = await first;
    expect(await second, handle);
    await reconcile;
    expect(engine.lookupNode(keyed.id), handle);
  });

  test('TailscaleManager.onAccountDeleted revokes a stopped node, and deletes when revocation fails', () async {
    final (mgr, engine, _) = await tempManager('ts-delete-revoke-');
    await seedState(mgr, keyed.id, control: '');
    await mgr.onAccountDeleted(keyed);
    expect(engine.loggedOutHandles, hasLength(1));
    expect(await mgr.hasLocalState(keyed), isFalse);

    engine.failLogout = true;
    await seedState(mgr, keyed.id, control: '');
    await mgr.onAccountDeleted(keyed);
    expect(engine.loggedOutHandles, hasLength(2));
    expect(Directory(await mgr.stateDirFor(keyed.id)).existsSync(), isFalse);
  });

  test('TailscaleManager: a start waiting on a failed deletion opens only after the state is gone', () async {
    final (mgr, engine, _) = await tempManager('ts-delete-barrier-');
    engine.failLogout = true;
    await seedState(mgr, keyed.id, control: '');
    final deleted = mgr.onAccountDeleted(keyed);
    // While deleted, a stale caller cannot reopen the deleted account.
    await expectLater(
      () => mgr.ensureStarted(keyed),
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.accountNotFound,
        ),
      ),
    );
    await deleted;
    // Once re-added (clearing the deletion mark), starting sees clean state.
    mgr.clearAccountDeleted(keyed.id);
    await mgr.ensureStarted(keyed);
    final dir = await mgr.stateDirFor(keyed.id);
    expect(File('$dir/tailscaled.state').existsSync(), isFalse);
  });

  test('TailscaleManager gives distinct collision-resistant state dirs for similar IDs', () async {
    final (mgr, _, _) = await tempManager('ts-dir-distinct-');
    final d1 = await mgr.stateDirFor('work.lab');
    final d2 = await mgr.stateDirFor('work_lab');
    final d3 = await mgr.stateDirFor('Work');
    final d4 = await mgr.stateDirFor('work');
    expect({d1, d2, d3, d4}, hasLength(4));
    expect(d3.toLowerCase(), isNot(equals(d4.toLowerCase())));
  });

  test('TailscaleManager.reconcileAccounts rejects stale snapshot after deletion', () async {
    final (mgr, engine, _) = await tempManager('ts-reconcile-stale-');
    const other = TailscaleAccount(
      id: 'acc-other',
      name: 'Other',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-2',
    );
    await mgr.ensureStarted(keyed);
    await mgr.ensureStarted(other);
    final renamed = keyed.copyWith(hostname: () => 'renamed');
    final otherRenamed = other.copyWith(hostname: () => 'other-renamed');
    // Start a reconcile that updates both, then immediately delete keyed before
    // the reconcile runs: keyed stays deleted while unrelated other still gets
    // reconciled.
    final stale = mgr.reconcileAccounts([renamed, otherRenamed]);
    final del = mgr.onAccountDeleted(keyed);
    await Future.wait([stale, del]);
    await mgr.settled();
    expect(engine.deletedAccountIds, contains(keyed.id));
    expect(engine.deletedAccountIds, isNot(contains(other.id)));
    expect(mgr.stateOf(other.id).state, TailscaleBackendState.stopped);
    await expectLater(
      () => mgr.ensureStarted(renamed),
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.accountNotFound,
        ),
      ),
    );
    // Explicit re-addition clears the deletion mark.
    mgr.clearAccountDeleted(keyed.id);
    expect(engine.deletedAccountIds, isNot(contains(keyed.id)));
  });

  test('TailscaleManager.reconcileAccounts serializes snapshots and drops superseded pass', () async {
    final (mgr, engine, _) = await tempManager('ts-reconcile-order-');
    const other = TailscaleAccount(
      id: 'acc-other',
      name: 'Other',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-2',
    );
    await mgr.ensureStarted(keyed);
    final otherHandle = await mgr.ensureStarted(other);
    // Queue an older snapshot that omits `other`, immediately superseded by a
    // newer snapshot that keeps `other` and removes `keyed`.
    final older = mgr.reconcileAccounts([keyed]);
    final newer = mgr.reconcileAccounts([other]);
    await Future.wait([older, newer]);
    await mgr.settled();
    expect(engine.deletedAccountIds, contains(keyed.id));
    expect(engine.deletedAccountIds, isNot(contains(other.id)));
    expect(engine.lookupNode(other.id), otherHandle);
    expect(engine.loggedOutHandles, isNot(contains(otherHandle)));
  });

  test('TailscaleManager.reconcileAccounts mid-await deletion is not restored', () async {
    final (mgr, engine, _) = await tempManager('ts-reconcile-mid-await-');
    const other = TailscaleAccount(
      id: 'acc-other',
      name: 'Other',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-auth-2',
    );
    await mgr.ensureStarted(other);
    await mgr.ensureStarted(keyed);
    engine.closeGate = Completer<void>();

    // Start reconciling an update to `other` (which suspends inside closeNode)
    // while keeping `keyed` in the snapshot.
    final reconcile = mgr.reconcileAccounts([
      other.copyWith(hostname: () => 'other-v2'),
      keyed,
    ]);
    await engine.closedStarted.future;

    // Delete `keyed` while the reconcile pass is suspended mid-loop.
    final del = mgr.onAccountDeleted(keyed);
    engine.closeGate!.complete();
    engine.closeGate = null;

    await Future.wait([reconcile, del]);
    await mgr.settled();
    expect(engine.deletedAccountIds, contains(keyed.id));
    expect(engine.deletedAccountIds, isNot(contains(other.id)));
    await expectLater(
      () => mgr.ensureStarted(keyed),
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.accountNotFound,
        ),
      ),
    );
  });

  test('TailscaleAccountNotifier.delete reverses deletion mark when transaction fails', () async {
    final (mgr, engine, _) = await tempManager('ts-delete-rollback-');
    final prevShared = TailscaleManager.shared;
    TailscaleManager.shared = mgr;
    addTearDown(() => TailscaleManager.shared = prevShared);

    Stores.tailscaleAccount.put(keyed);
    // Put a TailscaleNode for the account so the delete transaction deletes
    // both `node` and `tailscale_account`; the trigger rolls back both.
    final tsNode = Stores.node.ensureTailscaleNode(
      keyed.id,
      accountName: keyed.name,
    );
    Stores.tailscaleAccount.db.execute('''
      CREATE TRIGGER fail_tailscale_delete
      BEFORE DELETE ON tailscale_account
      BEGIN
        SELECT RAISE(ABORT, 'simulated delete failure');
      END;
    ''');

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      () => container.read(tailscaleAccountProvider.notifier).delete(keyed),
      throwsA(
        isA<SqliteException>().having(
          (e) => e.message,
          'message',
          contains('simulated delete failure'),
        ),
      ),
    );
    expect(engine.deletedAccountIds, isNot(contains(keyed.id)));
    Stores.tailscaleAccount.dropCache();
    Stores.node.dropCache();
    expect(
      Stores.tailscaleAccount.fetch().any((a) => a.id == keyed.id),
      isTrue,
    );
    expect(Stores.node.fetchOneRaw(tsNode.id), isNotNull);
    // Account remains usable after rollback.
    expect(await mgr.ensureStarted(keyed), greaterThan(0));
  });

  test('TailscaleManager.refreshState serializes observations so older state never replaces newer', () async {
    final (mgr, engine, _) = await tempManager('ts-refresh-order-');
    final handle = await mgr.ensureStarted(keyed);
    final firstGate = Completer<void>();
    var calls = 0;
    engine.onGetState = (h) async {
      calls++;
      if (calls == 1) {
        await firstGate.future;
        return const TailscaleNodeState(state: TailscaleBackendState.starting);
      }
      return const TailscaleNodeState(
        state: TailscaleBackendState.running,
        ips: ['100.64.0.2'],
      );
    };

    final emitted = <TailscaleBackendState>[];
    final sub = mgr.stateChanges.listen((e) => emitted.add(e.$2.state));
    addTearDown(sub.cancel);

    final first = mgr.refreshState(keyed.id, handle: handle);
    final second = mgr.refreshState(keyed.id, handle: handle);
    firstGate.complete();
    await Future.wait([first, second]);

    expect(mgr.stateOf(keyed.id).state, TailscaleBackendState.running);
    expect(emitted.last, TailscaleBackendState.running);
  });

  test('TailscaleManager.ensureStarted rejects stale account config after close barrier', () async {
    final (mgr, engine, _) = await tempManager('ts-stale-barrier-');
    await mgr.ensureStarted(keyed);
    engine.closeGate = Completer<void>();

    // Edit moves keyed -> headscale; disconnect enters the close barrier.
    final update = mgr.onAccountUpdated(keyed, headscale);
    await engine.closedStarted.future;

    // A stale request holding the old config and a fresh request holding the
    // new config both queue behind the close barrier. Attach the rejection
    // expectation before opening the gate so no unhandled async error occurs.
    final staleReq = mgr.ensureStarted(keyed);
    final staleExpectation = expectLater(
      staleReq,
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.invalidArg,
        ),
      ),
    );
    final freshReq = mgr.ensureStarted(headscale);
    engine.closeGate!.complete();
    engine.closeGate = null;

    await update;
    await staleExpectation;
    final newHandle = await freshReq;
    expect(newHandle, greaterThan(0));
    expect(engine.openedAccounts.last.controlUrl, 'https://hs.example.com');
  });

  test('TailscaleManager.ensureStarted aborts foreign-state cleanup when superseded mid-start', () async {
    final (mgr, engine, _) = await tempManager('ts-foreign-abort-');
    // Seed state issued by Headscale.
    await seedState(mgr, keyed.id, control: 'https://hs.example.com');
    final dir = await mgr.stateDirFor(keyed.id);
    // Stretch startNode on the revocation node opened by `_releaseForeignState`.
    engine.startGate = Completer<void>();

    // Start with `keyed` (tailscale.com), which sees Headscale foreign state
    // and begins revoking it.
    final superseded = mgr.ensureStarted(keyed);
    final supersededExpectation = expectLater(
      superseded,
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.invalidHandle,
        ),
      ),
    );
    // Wait until `_releaseForeignState` enters `_revokeStoredNode`'s `startNode`.
    await engine.startStarted.future;
    expect(
      engine.openedAccounts.any((a) => a.id.startsWith('__revoke__:')),
      isTrue,
    );

    // Concurrently update the authoritative config back to Headscale.
    final update = mgr.onAccountUpdated(keyed, headscale);
    engine.startGate!.complete();
    engine.startGate = null;

    await supersededExpectation;
    await update;
    // The Headscale state must NOT have been logged out or deleted.
    expect(engine.loggedOutHandles, isEmpty);
    expect(File('$dir/tailscaled.state').existsSync(), isTrue);
    expect(File('$dir/serverbox-control').readAsStringSync(), 'https://hs.example.com');
  });

  test('TailscaleManager scoped committing route allows only the committing transfer after delete', () async {
    final (mgr, engine, _) = await tempManager('ts-scoped-route-');
    final handle = await mgr.ensureStarted(keyed);
    final committing = Completer<void>();
    final routeRef = TailscaleScopedRouteRef();
    routeRef.tokens[keyed.id] = mgr.grantScopedRoute(keyed);

    final deleteFuture = mgr.onAccountDeleted(
      keyed,
      waitFor: committing.future,
    );

    // Unrelated caller is rejected immediately.
    await expectLater(
      () => mgr.ensureStarted(keyed),
      throwsA(
        isA<TailscaleErr>().having(
          (e) => e.type,
          'type',
          TailscaleErrType.accountNotFound,
        ),
      ),
    );
    expect(mgr.scopedRouteAccount(keyed.id, null), isNull);

    // Committing transfer running inside its scoped Zone retains the live route.
    final scopedHandle = await runZoned(
      () async {
        expect(
          mgr.scopedRouteAccount(
            keyed.id,
            currentTailscaleScopedRouteToken(keyed.id),
          ),
          keyed,
        );
        return mgr.ensureStarted(keyed);
      },
      zoneValues: {tailscaleScopedRouteZoneKey: routeRef},
    );
    expect(scopedHandle, handle);

    // Releasing the token revokes access immediately.
    mgr.releaseScopedRoute(routeRef.tokens.remove(keyed.id)!);
    expect(mgr.scopedRouteAccount(keyed.id, routeRef.tokenFor(keyed.id)), isNull);

    committing.complete();
    await deleteFuture;
    expect(engine.loggedOutHandles, contains(handle));
  });

  test('TailscaleManager.reconcileAccounts marks untracked removed accounts via knownAccountIds', () async {
    final (mgr, engine, _) = await tempManager('ts-reconcile-untracked-');
    final removedIds = <String>[];
    final gate = Completer<void>();

    // Account `acc-worker-only` has no handle or `_knownAccounts` entry on the
    // main isolate, yet is active on a background transfer.
    await mgr.reconcileAccounts(
      const [],
      knownAccountIds: const ['acc-worker-only'],
      onAccountRemoved: (id, _) {
        removedIds.add(id);
        return gate.future;
      },
    );
    expect(removedIds, ['acc-worker-only']);
    expect(engine.deletedAccountIds, contains('acc-worker-only'));
    gate.complete();
    await mgr.settled();
  });

  test('TailscaleManager.onAccountDeleted waits for committing transfers before logout', () async {
    final (mgr, engine, _) = await tempManager('ts-delete-wait-');
    final handle = await mgr.ensureStarted(keyed);
    final committing = Completer<void>();

    final deleteFuture = mgr.onAccountDeleted(
      keyed,
      waitFor: committing.future,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // Live node must remain open while the committing transfer finishes.
    expect(engine.loggedOutHandles, isEmpty);
    expect(engine.closedHandles, isEmpty);
    expect(engine.lookupNode(keyed.id), handle);

    committing.complete();
    await deleteFuture;
    expect(engine.loggedOutHandles, contains(handle));
    expect(engine.lookupNode(keyed.id), 0);
  });

  test('TailscaleManager.hasLocalState ignores a key issued by another control server', () async {
    final (mgr, _, _) = await tempManager('ts-local-state-control-');
    await seedState(mgr, keyed.id, control: '');
    expect(await mgr.hasLocalState(keyed), isTrue);
    expect(await mgr.hasLocalState(headscale), isFalse);
  });

  test('TailscaleManager.reconcileAccounts revokes an account deleted elsewhere with its recorded control server', () async {
    final (mgr, engine, _) = await tempManager('ts-orphan-revoke-');
    await seedState(mgr, 'acc-gone', control: 'https://hs.example.com');
    final gate = engine.startGate = Completer<void>();
    // Returns without waiting on the revocation.
    await mgr.reconcileAccounts(const []).timeout(const Duration(seconds: 2));
    expect(engine.loggedOutHandles, isEmpty);
    gate.complete();
    await mgr.settled();
    expect(engine.loggedOutHandles, hasLength(1));
    expect(engine.openedAccounts.single.controlUrl, 'https://hs.example.com');
    expect(Directory(await mgr.stateDirFor('acc-gone')).existsSync(), isFalse);
  });

  test('TailscaleManager.dialTcp brings the node up before dialing', () async {
    final (mgr, engine, _) = await tempManager('ts-dial-up-');
    const interactive = TailscaleAccount(id: 'acc-login', name: 'Login');
    await expectLater(
      () => mgr.dialTcp(interactive, '100.64.0.10', 22),
      throwsA(isA<TailscaleErr>().having((e) => e.type, 'type', TailscaleErrType.authRequired)),
    );
    expect(engine.dialedTargets, isEmpty);
  });

  test('UserspaceTailscaleDiscovery resolves current TailscaleAccount by ID from store', () async {
    final tmp = await Directory.systemTemp.createTemp('ts-disc-live-');
    addTearDown(() => tmp.delete(recursive: true));

    final engine = _FakeTailscaleEngine();
    final previousManager = TailscaleManager.shared;
    TailscaleManager.shared = TailscaleManager(
      engine: engine,
      stateRootResolver: () async => tmp.path,
      defaultHostnameResolver: () => 'test-device',
    );
    addTearDown(() => TailscaleManager.shared = previousManager);

    const oldAccount = TailscaleAccount(
      id: 'ts-disc-1',
      name: 'Corp',
      controlUrl: 'https://old.headscale.example',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-old',
    );
    const updatedAccount = TailscaleAccount(
      id: 'ts-disc-1',
      name: 'Corp',
      controlUrl: 'https://new.headscale.example',
      authMode: TailscaleAuthMode.authKey,
      authKey: 'tskey-new',
    );
    Stores.tailscaleAccount.put(oldAccount);
    final discovery = UserspaceTailscaleDiscovery(oldAccount);

    // Simulate a sync/edit updating controlUrl after discovery was constructed.
    Stores.tailscaleAccount.put(updatedAccount);
    expect(await discovery.scope(), 'new.headscale.example');
    await discovery.discover();
    expect(engine.openedAccounts, hasLength(1));
    expect(
      engine.openedAccounts.single.controlUrl,
      'https://new.headscale.example',
    );

    // Deleting the account prevents discovery from reopening it.
    Stores.tailscaleAccount.deleteById('ts-disc-1');
    await expectLater(
      discovery.discover,
      throwsA(isA<SshDiscoveryException>()),
    );
  });
}
