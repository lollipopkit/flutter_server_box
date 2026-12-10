import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/route/hop_pool.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

import '../../helpers/rust_lib_helper.dart';

final class _FakeHopConn {
  _FakeHopConn(this.id);

  final int id;
  var closed = false;

  void close() => closed = true;
}

void main() {
  setUpAll(() async {
    await initRustLibForTest();
  });

  group('HopPoolKey', () {
    test('digest changes on node, credential, via, or Tailscale edit', () {
      const cred1 = SshCredential(id: 'c1', user: 'root', pwd: 'pw1');
      const cred2 = SshCredential(id: 'c1', user: 'root', pwd: 'pw2');
      const ts1 = TailscaleAccount(id: 'ts1', name: 'home', authKey: 'k1');
      const ts2 = TailscaleAccount(id: 'ts1', name: 'home', authKey: 'k2');
      const tsNode = TailscaleNode(id: 'n-ts', accountId: 'ts1');
      const hop1 = SshNode(
        id: 'n-hop',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c1',
        via: 'n-ts',
      );
      const hop2 = SshNode(
        id: 'n-hop',
        host: '10.0.0.2',
        port: 22,
        credentialId: 'c1',
        via: 'n-ts',
      );

      final kBase = HopPoolKey.forNode(
        hop1,
        nodesById: {'n-hop': hop1, 'n-ts': tsNode},
        credentialsById: {'c1': cred1},
        tailscaleAccountsById: {'ts1': ts1},
      );
      final kSame = HopPoolKey.forNode(
        hop1,
        nodesById: {'n-hop': hop1, 'n-ts': tsNode},
        credentialsById: {'c1': cred1},
        tailscaleAccountsById: {'ts1': ts1},
      );
      final kHostEdit = HopPoolKey.forNode(
        hop2,
        nodesById: {'n-hop': hop2, 'n-ts': tsNode},
        credentialsById: {'c1': cred1},
        tailscaleAccountsById: {'ts1': ts1},
      );
      final kCredEdit = HopPoolKey.forNode(
        hop1,
        nodesById: {'n-hop': hop1, 'n-ts': tsNode},
        credentialsById: {'c1': cred2},
        tailscaleAccountsById: {'ts1': ts1},
      );
      final kTsEdit = HopPoolKey.forNode(
        hop1,
        nodesById: {'n-hop': hop1, 'n-ts': tsNode},
        credentialsById: {'c1': cred1},
        tailscaleAccountsById: {'ts1': ts2},
      );
      final kNoVia = HopPoolKey.forNode(
        const SshNode(id: 'n-hop', host: '10.0.0.1', port: 22, credentialId: 'c1'),
        nodesById: {
          'n-hop': const SshNode(
            id: 'n-hop',
            host: '10.0.0.1',
            port: 22,
            credentialId: 'c1',
          ),
        },
        credentialsById: {'c1': cred1},
        tailscaleAccountsById: const {},
      );

      expect(kBase, equals(kSame));
      expect(kBase.configDigest, hasLength(64));
      expect(kHostEdit, isNot(equals(kBase)));
      expect(kCredEdit, isNot(equals(kBase)));
      expect(kTsEdit, isNot(equals(kBase)));
      expect(kNoVia, isNot(equals(kBase)));
    });
  });

  group('HopPool', () {
    test('deduplicates concurrent dials and shares ref-counted leases', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 5),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'bastion', configDigest: 'd1');
      var dialCount = 0;
      final gate = Completer<_FakeHopConn>();

      final f1 = pool.acquire(
        key,
        dial: (_) {
          dialCount++;
          return gate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final f2 = pool.acquire(
        key,
        dial: (_) {
          dialCount++;
          return gate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      expect(dialCount, 1);
      final conn = _FakeHopConn(1);
      gate.complete(conn);

      final l1 = await f1;
      final l2 = await f2;
      expect(identical(l1.value, conn), isTrue);
      expect(identical(l2.value, conn), isTrue);
      expect(pool.refCountOf(key), 2);

      // Releasing only one lease keeps the shared hop alive for the other.
      l1.release();
      expect(pool.refCountOf(key), 1);
      expect(conn.closed, isFalse);

      // Releasing an already-released lease is idempotent.
      l1.release();
      expect(pool.refCountOf(key), 1);

      l2.release();
      expect(pool.refCountOf(key), 0);
      expect(conn.closed, isFalse, reason: 'retained during idle timeout');
    });

    test('partial waiter cancel keeps dial alive; full cancel aborts and closes late value', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(milliseconds: 50),
      );
      addTearDown(pool.dispose);

      const key1 = HopPoolKey(nodeId: 'b1', configDigest: 'd1');
      final gate1 = Completer<_FakeHopConn>();
      var flight1Cancelled = false;

      final cA = DialCancel();
      final cB = DialCancel();
      final fA = pool.acquire(
        key1,
        dial: (fc) {
          fc.listen(() => flight1Cancelled = true);
          return gate1.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: cA,
      );
      final fB = pool.acquire(
        key1,
        dial: (_) => fail('must join in-flight dial'),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: cB,
      );

      cA.cancel();
      await expectLater(fA, throwsA(isA<DialCancelledException>()));
      expect(flight1Cancelled, isFalse, reason: 'waiter B still needs the dial');

      final conn1 = _FakeHopConn(1);
      gate1.complete(conn1);
      final leaseB = await fB;
      expect(identical(leaseB.value, conn1), isTrue);
      expect(pool.refCountOf(key1), 1);
      leaseB.release();

      // Now cancel ALL waiters and resolve late: connection must close immediately.
      const key2 = HopPoolKey(nodeId: 'b2', configDigest: 'd2');
      final gate2 = Completer<_FakeHopConn>();
      var flight2Cancelled = false;
      final cOnly = DialCancel();
      final fOnly = pool.acquire(
        key2,
        dial: (fc) {
          fc.listen(() => flight2Cancelled = true);
          return gate2.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: cOnly,
      );

      cOnly.cancel();
      await expectLater(fOnly, throwsA(isA<DialCancelledException>()));
      expect(flight2Cancelled, isTrue);

      final lateConn = _FakeHopConn(2);
      gate2.complete(lateConn);
      await Future<void>.delayed(Duration.zero);
      expect(lateConn.closed, isTrue);
      expect(pool.hasLive(key2), isFalse);
    });

    test('superseded digest keeps active lease alive and closes immediately on final release', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const oldKey = HopPoolKey(nodeId: 'bastion', configDigest: 'v1');
      const newKey = HopPoolKey(nodeId: 'bastion', configDigest: 'v2');

      final conn1 = _FakeHopConn(1);
      final conn2 = _FakeHopConn(2);

      final lease1 = await pool.acquire(
        oldKey,
        dial: (_) async => conn1,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final lease2 = await pool.acquire(
        newKey,
        dial: (_) async => conn2,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      expect(conn1.closed, isFalse, reason: 'active session must keep running');
      expect(conn2.closed, isFalse);

      // Releasing the superseded lease closes it immediately (no 30s idle wait).
      lease1.release();
      expect(conn1.closed, isTrue);
      expect(conn2.closed, isFalse);

      lease2.release();
      expect(conn2.closed, isFalse, reason: 'current config stays idle-pooled');
    });

    test('idle timer evicts and closes unreferenced entry after idleTimeout', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(milliseconds: 40),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'idle-hop', configDigest: 'd1');
      final conn = _FakeHopConn(1);
      final lease = await pool.acquire(
        key,
        dial: (_) async => conn,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      lease.release();
      expect(conn.closed, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 90));
      expect(conn.closed, isTrue);
      expect(pool.liveEntryCount, 0);
    });

    test('partial cancel with zero idleTimeout still hands live lease to remaining waiter', () async {
      final pool = HopPool<_FakeHopConn>(idleTimeout: Duration.zero);
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'zero-idle', configDigest: 'd1');
      final gate = Completer<_FakeHopConn>();
      final cancelA = DialCancel();

      final fA = pool.acquire(
        key,
        dial: (_) => gate.future,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: cancelA,
      );
      final fB = pool.acquire(
        key,
        dial: (_) => fail('must reuse flight'),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final aExpect = expectLater(fA, throwsA(isA<DialCancelledException>()));
      cancelA.cancel();
      await aExpect;

      final conn = _FakeHopConn(1);
      gate.complete(conn);

      final leaseB = await fB;
      expect(conn.closed, isFalse);
      expect(identical(leaseB.value, conn), isTrue);
      leaseB.release();
      expect(conn.closed, isTrue);
    });

    test('superseded in-flight dial closes immediately once its active lease releases', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const oldKey = HopPoolKey(nodeId: 'b-edit', configDigest: 'v1');
      const newKey = HopPoolKey(nodeId: 'b-edit', configDigest: 'v2');
      final oldGate = Completer<_FakeHopConn>();
      final oldConn = _FakeHopConn(1);
      final newConn = _FakeHopConn(2);

      final fOld = pool.acquire(
        oldKey,
        dial: (_) => oldGate.future,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final leaseNew = await pool.acquire(
        newKey,
        dial: (_) async => newConn,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      oldGate.complete(oldConn);
      final leaseOld = await fOld;

      expect(oldConn.closed, isFalse);
      leaseOld.release();
      expect(oldConn.closed, isTrue, reason: 'superseded in-flight entry closes immediately on release');
      expect(newConn.closed, isFalse);
      leaseNew.release();
    });

    test('invalidate evicts the lease entry for new callers without closing in-use lease', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'srv-mon', configDigest: 'd1');
      final conn1 = _FakeHopConn(1);
      final conn2 = _FakeHopConn(2);

      final lease1 = await pool.acquire(
        key,
        dial: (_) async => conn1,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      expect(lease1.isSuperseded, isFalse);

      lease1.invalidate();
      expect(lease1.isSuperseded, isTrue);
      expect(conn1.closed, isFalse, reason: 'active lease must finish cleanly');

      final lease2 = await pool.acquire(
        key,
        dial: (_) async => conn2,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      expect(identical(lease2.value, conn2), isTrue);
      expect(lease2.isSuperseded, isFalse);

      lease1.release();
      expect(conn1.closed, isTrue, reason: 'invalidated entry closes immediately on release');
      expect(conn2.closed, isFalse);
      lease2.release();
    });

    test('a late invalidate on an old lease leaves its replacement and an in-flight dial alone', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'srv-mon', configDigest: 'd1');
      final conn1 = _FakeHopConn(1);
      final conn2 = _FakeHopConn(2);
      final conn3 = _FakeHopConn(3);
      var dials = 0;

      Future<HopLease<_FakeHopConn>> acquire(Future<_FakeHopConn> Function() dial) =>
          pool.acquire(
            key,
            dial: (_) {
              dials++;
              return dial();
            },
            isAlive: (c) => !c.closed,
            close: (c) => c.close(),
            cancel: DialCancel(),
          );

      final old = await acquire(() async => conn1);
      old.invalidate();

      // A replacement dial is in flight when the old lease fails again.
      final gate = Completer<void>();
      final pending = acquire(() async {
        await gate.future;
        return conn2;
      });
      await Future<void>.delayed(Duration.zero);
      old.invalidate();
      gate.complete();
      final fresh = await pending;
      expect(fresh.isSuperseded, isFalse);

      // ...and again once the replacement is pooled.
      old.invalidate();
      final shared = await acquire(() async => conn3);
      expect(identical(shared.value, conn2), isTrue);
      expect(dials, 2);
      expect(conn2.closed, isFalse);

      old.release();
      fresh.release();
      shared.release();
    });

    test('invalidateAll marks all entries superseded and closes idle ones immediately', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const kIdle = HopPoolKey(nodeId: 'idle-srv', configDigest: 'd1');
      const kBusy = HopPoolKey(nodeId: 'busy-srv', configDigest: 'd1');
      final cIdle = _FakeHopConn(1);
      final cBusy = _FakeHopConn(2);

      final lIdle = await pool.acquire(
        kIdle,
        dial: (_) async => cIdle,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      lIdle.release();

      final lBusy = await pool.acquire(
        kBusy,
        dial: (_) async => cBusy,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      pool.invalidateAll();
      expect(cIdle.closed, isTrue, reason: 'idle entry closes immediately on invalidateAll');
      expect(cBusy.closed, isFalse, reason: 'busy entry waits for its active lease');
      expect(lBusy.isSuperseded, isTrue);

      lBusy.release();
      expect(cBusy.closed, isTrue);
    });

    test('new caller starts fresh flight instead of joining a cancelled unwinding flight', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'cancel-rejoin', configDigest: 'd1');
      final firstGate = Completer<_FakeHopConn>();
      final c1 = _FakeHopConn(1);
      final c2 = _FakeHopConn(2);
      var dialCalls = 0;

      final cancel1 = DialCancel();
      final f1 = pool.acquire(
        key,
        dial: (_) {
          dialCalls++;
          return firstGate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: cancel1,
      );
      final f1Expect = expectLater(f1, throwsA(isA<DialCancelledException>()));
      cancel1.cancel();
      await f1Expect;

      // First flight is still unwinding; second caller must launch a fresh dial.
      final lease2 = await pool.acquire(
        key,
        dial: (_) async {
          dialCalls++;
          return c2;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      expect(dialCalls, 2);
      expect(identical(lease2.value, c2), isTrue);

      // Late completion of first cancelled flight closes c1 without disturbing c2.
      firstGate.complete(c1);
      await Future<void>.delayed(Duration.zero);
      expect(c1.closed, isTrue);
      expect(c2.closed, isFalse);
      lease2.release();
    });

    test('closeAll cancels invalidated flights and prevents late lease return', () async {
      final pool = HopPool<_FakeHopConn>(
        idleTimeout: const Duration(seconds: 30),
      );
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'inv-shutdown', configDigest: 'd1');
      final gate = Completer<_FakeHopConn>();
      DialCancel? seenFlightCancel;
      final c1 = _FakeHopConn(1);

      final pending = pool.acquire(
        key,
        dial: (fc) {
          seenFlightCancel = fc;
          return gate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final pendingExpect = expectLater(
        pending,
        throwsA(isA<DialCancelledException>()),
      );

      pool.invalidateAll();
      var closed = false;
      final closing = pool.closeAll().then((_) => closed = true);
      expect(seenFlightCancel?.isCancelled, isTrue);
      await pumpEventQueue();
      // The barrier waits for the cancelled dial and the close of its result.
      expect(closed, isFalse);

      gate.complete(c1);
      await closing;
      expect(c1.closed, isTrue);
      await pendingExpect;
    });
  });

  group('HopPool review regressions', () {
    test('digest changes when a key is replaced under the same id', () {
      const cred = SshCredential(id: 'c1', user: 'root', keyIds: ['k1']);
      const hop = SshNode(id: 'n', host: '10.0.0.1', port: 22, credentialId: 'c1');
      HopPoolKey keyWith(String pem) => HopPoolKey.forNode(
        hop,
        nodesById: {'n': hop},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
        privateKeyOf: (_) => pem,
      );
      expect(keyWith('pem-a'), keyWith('pem-a'));
      expect(keyWith('pem-a'), isNot(keyWith('pem-b')));
    });

    test('A -> B -> A dials A again while the first A lease is held', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);
      const a = HopPoolKey(nodeId: 'n', configDigest: 'a');
      const b = HopPoolKey(nodeId: 'n', configDigest: 'b');
      var dials = 0;
      Future<HopLease<_FakeHopConn>> acquire(HopPoolKey k) => pool.acquire(
        k,
        dial: (_) async => _FakeHopConn(++dials),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      final a1 = await acquire(a);
      final b1 = await acquire(b);
      expect(a1.isSuperseded, isTrue);
      final a2 = await acquire(a);
      expect(a2.value.id, isNot(a1.value.id));
      expect(a2.isSuperseded, isFalse);
      // The first A session keeps serving its holder until released.
      expect(a1.value.closed, isFalse);
      a1.release();
      expect(a1.value.closed, isTrue);
      b1.release();
      a2.release();
    });

    test('a dial started before invalidateAll hands its waiters a fresh lease', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);
      const key = HopPoolKey(nodeId: 'n', configDigest: 'd');
      final gate = Completer<_FakeHopConn>();
      final first = _FakeHopConn(1);
      var dials = 0;
      final pending = pool.acquire(
        key,
        dial: (_) {
          dials++;
          return dials == 1 ? gate.future : Future.value(_FakeHopConn(2));
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      pool.invalidateAll();
      gate.complete(first);
      final lease = await pending;
      expect(lease.value.id, 2);
      expect(lease.isSuperseded, isFalse);
      expect(first.closed, isTrue);
      lease.release();
    });

    test('interactive and unattended partitions coexist without superseding each other', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      const cred = SshCredential(id: 'c1', user: 'root', pwd: 'pw');
      const hop = SshNode(id: 'b1', host: '10.0.0.1', port: 22, credentialId: 'c1');
      final interactiveKey = HopPoolKey.forNode(
        hop,
        nodesById: {'b1': hop},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
        unattended: false,
      );
      final unattendedKey = HopPoolKey.forNode(
        hop,
        nodesById: {'b1': hop},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
        unattended: true,
      );
      expect(interactiveKey.configDigest, unattendedKey.configDigest);
      expect(interactiveKey, isNot(unattendedKey));

      final interactiveGate = Completer<_FakeHopConn>();
      final interactiveConn = _FakeHopConn(1);
      final unattendedConn = _FakeHopConn(2);

      final interactivePending = pool.acquire(
        interactiveKey,
        dial: (_) => interactiveGate.future,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      // Background poll acquiring the unattended partition must NOT supersede
      // the in-flight interactive dial.
      final unattendedLease = await pool.acquire(
        unattendedKey,
        dial: (_) async => unattendedConn,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      interactiveGate.complete(interactiveConn);
      final interactiveLease = await interactivePending;

      expect(interactiveLease.isSuperseded, isFalse);
      expect(unattendedLease.isSuperseded, isFalse);
      expect(interactiveConn.closed, isFalse);
      expect(unattendedConn.closed, isFalse);

      // A genuine config edit supersedes BOTH partitions.
      const editedHop = SshNode(id: 'b1', host: '10.0.0.9', port: 22, credentialId: 'c1');
      final editedKey = HopPoolKey.forNode(
        editedHop,
        nodesById: {'b1': editedHop},
        credentialsById: {'c1': cred},
        tailscaleAccountsById: const {},
      );
      final editedLease = await pool.acquire(
        editedKey,
        dial: (_) async => _FakeHopConn(3),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      expect(interactiveLease.isSuperseded, isTrue);
      expect(unattendedLease.isSuperseded, isTrue);

      interactiveLease.release();
      unattendedLease.release();
      editedLease.release();
    });

    test('install refuses stale config digest or superseded replacing lease and supersedes in-flight dial', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      const keyOld = HopPoolKey(nodeId: 'srv-m', configDigest: 'old');
      const keyNew = HopPoolKey(nodeId: 'srv-m', configDigest: 'new');

      // 1. Stale digest rejected when newer digest exists for the same nodeId.
      final newLease = await pool.acquire(
        keyNew,
        dial: (_) async => _FakeHopConn(1),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final staleConn = _FakeHopConn(2);
      final installedStale = pool.install(
        keyOld,
        staleConn,
        dialEpoch: pool.epoch,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
      );
      expect(installedStale, isFalse);
      expect(staleConn.closed, isTrue);

      // 2. Replacing lease already superseded -> refused.
      final fallbackLease = await pool.acquire(
        keyNew,
        dial: (_) async => fail('reuses existing'),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      fallbackLease.invalidate();
      final replacementLease = await pool.acquire(
        keyNew,
        dial: (_) async => _FakeHopConn(3),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final latePromo = _FakeHopConn(4);
      final installedLate = pool.install(
        keyNew,
        latePromo,
        dialEpoch: pool.epoch,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        replacing: fallbackLease,
      );
      expect(installedLate, isFalse);
      expect(latePromo.closed, isTrue);

      // 3. Dead candidate refused without superseding the live entry.
      final deadPromo = _FakeHopConn(5)..close();
      final installedDead = pool.install(
        keyNew,
        deadPromo,
        dialEpoch: pool.epoch,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        replacing: replacementLease,
      );
      expect(installedDead, isFalse);
      expect(replacementLease.isSuperseded, isFalse);

      // 4. Valid promotion supersedes replacing lease AND any in-flight dial
      //    for the same key.
      const keyPromoFlight = HopPoolKey(nodeId: 'srv-mf', configDigest: 'd1');
      final flightGate = Completer<_FakeHopConn>();
      final flightConn = _FakeHopConn(6);
      final pendingFlight = pool.acquire(
        keyPromoFlight,
        dial: (_) => flightGate.future,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      final promoConn = _FakeHopConn(7);
      final installedOk = pool.install(
        keyPromoFlight,
        promoConn,
        dialEpoch: pool.epoch,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
      );
      expect(installedOk, isTrue);

      flightGate.complete(flightConn);
      final supersededFlightLease = await pendingFlight;
      expect(supersededFlightLease.isSuperseded, isTrue);

      final nextLease = await pool.acquire(
        keyPromoFlight,
        dial: (_) async => fail('must return promoted connection'),
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      expect(identical(nextLease.value, promoConn), isTrue);

      supersededFlightLease.release();
      expect(flightConn.closed, isTrue);
      newLease.release();
      fallbackLease.release();
      replacementLease.release();
      nextLease.release();
    });

    test('HopPoolKey.forNode hashes identityFile contents when keyIds is empty', () {
      const hop = SshNode(
        id: 'b-idfile',
        host: '10.0.0.1',
        port: 22,
        credentialId: 'c-idfile',
      );
      const cred = SshCredential(
        id: 'c-idfile',
        user: 'root',
        identityFiles: ['/tmp/id_ed25519'],
      );
      final k1 = HopPoolKey.forNode(
        hop,
        nodesById: {'b-idfile': hop},
        credentialsById: {'c-idfile': cred},
        tailscaleAccountsById: const {},
        identityFileOf: (_, _) => 'PEM-V1',
      );
      final k2 = HopPoolKey.forNode(
        hop,
        nodesById: {'b-idfile': hop},
        credentialsById: {'c-idfile': cred},
        tailscaleAccountsById: const {},
        identityFileOf: (_, _) => 'PEM-V2',
      );
      expect(k1, isNot(equals(k2)));
    });

    test('stale config epoch retry never supersedes a newer config digest', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      const keyOld = HopPoolKey(nodeId: 'n-race', configDigest: 'old');
      const keyNew = HopPoolKey(nodeId: 'n-race', configDigest: 'new');

      final oldGate = Completer<_FakeHopConn>();
      var oldDials = 0;
      final oldPending = pool.acquire(
        keyOld,
        dial: (_) {
          oldDials++;
          return oldGate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      // Network changes, then newer config B is acquired while old A is still dialing.
      pool.invalidateAll();
      final oldFailed = expectLater(oldPending, throwsA(isA<SocketException>()));
      final newConn = _FakeHopConn(2);
      final newLease = await pool.acquire(
        keyNew,
        dial: (_) async => newConn,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      // Now old A resolves; it must NOT retry across the epoch bump or supersede keyNew.
      final oldConn = _FakeHopConn(1);
      oldGate.complete(oldConn);
      await oldFailed;
      expect(oldDials, 1);
      expect(newLease.isSuperseded, isFalse);
      expect(newConn.closed, isFalse);
      expect(oldConn.closed, isTrue);
      newLease.release();
    });

    test('in-flight dial error across onNetworkChanged retries once automatically', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'n-err-retry', configDigest: 'd1');
      final firstGate = Completer<_FakeHopConn>();
      var calls = 0;
      final freshConn = _FakeHopConn(2);

      final pending = pool.acquire(
        key,
        dial: (_) {
          calls++;
          if (calls == 1) return firstGate.future;
          return Future.value(freshConn);
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      pool.invalidateAll();
      firstGate.completeError(const SocketException('stale socket failed'));

      final lease = await pending;
      expect(calls, 2);
      expect(identical(lease.value, freshConn), isTrue);
      lease.release();
    });

    test('in-flight non-network error across onNetworkChanged does not retry and preserves original error', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      const keyCancel = HopPoolKey(nodeId: 'n-err-cancel', configDigest: 'd1');
      final cancelGate = Completer<_FakeHopConn>();
      var cancelCalls = 0;
      final cancelErr = SSHErr(
        type: SSHErrType.noPrivateKey,
        message: 'locked',
        cause: const SshAuthCancelled(),
      );
      final pendingCancel = pool.acquire(
        keyCancel,
        dial: (_) {
          cancelCalls++;
          return cancelGate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      pool.invalidateAll();
      cancelGate.completeError(cancelErr);
      await expectLater(pendingCancel, throwsA(same(cancelErr)));
      expect(cancelCalls, 1);

      const keyAuth = HopPoolKey(nodeId: 'n-err-auth', configDigest: 'd1');
      final authGate = Completer<_FakeHopConn>();
      var authCalls = 0;
      final authErr = SSHAuthFailError('denied');
      final pendingAuth = pool.acquire(
        keyAuth,
        dial: (_) {
          authCalls++;
          return authGate.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );
      pool.invalidateAll();
      authGate.completeError(authErr);
      await expectLater(pendingAuth, throwsA(same(authErr)));
      expect(authCalls, 1);
    });

    test('captureRevision shares flight for same revision and blocks stale revision from overwriting newer lookup', () async {
      final pool = HopPool<_FakeHopConn>();
      addTearDown(pool.dispose);

      final revA1 = pool.captureRevision('n-rev', 'base-A');
      final revA2 = pool.captureRevision('n-rev', 'base-A');
      expect(revA1, revA2);

      // Concurrent calls with the same revision share one flight.
      const keyA = HopPoolKey(nodeId: 'n-rev', configDigest: 'digest-A');
      final gateA = Completer<_FakeHopConn>();
      var dialsA = 0;
      final f1 = pool.acquire(
        keyA,
        dial: (_) {
          dialsA++;
          return gateA.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
        revision: revA1,
      );
      final f2 = pool.acquire(
        keyA,
        dial: (_) {
          dialsA++;
          return gateA.future;
        },
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
        revision: revA2,
      );
      final connA = _FakeHopConn(1);
      gateA.complete(connA);
      final l1 = await f1;
      final l2 = await f2;
      expect(dialsA, 1);
      expect(identical(l1.value, l2.value), isTrue);

      // Config advances to base-B -> revB > revA1.
      final revB = pool.captureRevision('n-rev', 'base-B');
      expect(revB, greaterThan(revA1));
      const keyB = HopPoolKey(nodeId: 'n-rev', configDigest: 'digest-B');
      final connB = _FakeHopConn(2);
      final lB = await pool.acquire(
        keyB,
        dial: (_) async => connB,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
        revision: revB,
      );

      // A lagging pre-pass finishing with revA1 must NOT overwrite lookup for keyB.
      var staleDials = 0;
      await expectLater(
        pool.acquire(
          keyA,
          dial: (_) async {
            staleDials++;
            return _FakeHopConn(3);
          },
          isAlive: (c) => !c.closed,
          close: (c) => c.close(),
          cancel: DialCancel(),
          revision: revA1,
        ),
        throwsA(isA<SocketException>()),
      );
      expect(staleDials, 0);
      expect(lB.isSuperseded, isFalse);
      expect(pool.hasLive(keyB, isAlive: (c) => !c.closed), isTrue);

      l1.release();
      l2.release();
      lB.release();
    });

    test('install rejects non-positive idleTimeout without superseding and closeAll awaits rejected close', () async {
      final pool = HopPool<_FakeHopConn>(idleTimeout: Duration.zero);
      addTearDown(pool.dispose);

      const key = HopPoolKey(nodeId: 'n-zero', configDigest: 'd1');
      final liveConn = _FakeHopConn(1);
      final liveLease = await pool.acquire(
        key,
        dial: (_) async => liveConn,
        isAlive: (c) => !c.closed,
        close: (c) => c.close(),
        cancel: DialCancel(),
      );

      final closeStarted = Completer<void>();
      final closeFinish = Completer<void>();
      final rejectedConn = _FakeHopConn(2);
      final installed = pool.install(
        key,
        rejectedConn,
        dialEpoch: pool.epoch,
        isAlive: (c) => !c.closed,
        close: (c) {
          c.close();
          closeStarted.complete();
          return closeFinish.future;
        },
        replacing: liveLease,
      );
      expect(installed, isFalse);
      expect(liveLease.isSuperseded, isFalse);
      await closeStarted.future;

      var closeAllDone = false;
      final closeAllFuture = pool.closeAll().then((_) => closeAllDone = true);
      await Future<void>.delayed(Duration.zero);
      expect(closeAllDone, isFalse);
      closeFinish.complete();
      await closeAllFuture;
      expect(closeAllDone, isTrue);
      liveLease.release();
    });
  });
}
