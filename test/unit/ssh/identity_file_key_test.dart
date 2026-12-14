/// `keyId` used to mean two things, and one of them could never work.
///
/// `~/.ssh/config` import wrote an `IdentityFile` path into it while every
/// reader looked it up as a `Stores.key` id, so an imported server with a key
/// could only ever fail to connect — and its edit page showed no key at all,
/// because the picker matches stored ids. The path now has `keyPath`.
///
/// Two halves are worth locking down: records written before the fix have to
/// move, and the move has to be decided against the store rather than by the
/// shape of the string, because a key's id is its user-typed name and one may
/// legitimately look like a path.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/migrations/m004_kv_to_tables.dart';
import 'package:server_box/data/store/migrations/m034_identity_files.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/server.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initRustLibForTest);

  group('SshCredential', () {
    test('legacy and current jump forms share equality and hash code', () {
      final legacy = SshCredential.fromJson({'ip': 'a', 'jumpId': 'jump'});
      const current = SshCredential(ip: 'a', jumpIds: ['jump']);

      expect(legacy, current);
      expect(legacy.hashCode, current.hashCode);
    });

    test('the id-only reference is the one a connection unlocks under', () {
      // The key editor invalidates and warms the unlock cache from an id it
      // holds, with no credential to ask. It spelled that `<id>` while
      // the dial unlocked under the credential's reference, so editing an
      // encrypted key left the decrypted copy a connection was holding in
      // place and the next connection authenticated with the replaced key.
      const stored = route.SshCredential(id: 'c', user: 'u', keyIds: ['work']);

      expect(stored.keyRefsAt('n'), [route.SshCredential.keyRefForId('work')]);
    });

    test('the reference names whichever key is set, and tells them apart', () {
      const stored = route.SshCredential(id: 'c', user: 'u', keyIds: ['work']);
      const onDisk = route.SshCredential(
        id: 'c',
        user: 'u',
        identityFiles: ['~/.ssh/id_ed25519'],
      );
      const neither = route.SshCredential(id: 'c', user: 'u');

      expect(stored.keyRefsAt('n'), ['id:work']);
      expect(onDisk.keyRefsAt('n'), ['path:~/.ssh/id_ed25519']);
      expect(neither.keyRefsAt('n'), isEmpty);
    });

    test('identityFiles survive a round trip and lift legacy keyPath JSON', () {
      final lifted = SshCredential.fromJson({
        'ip': 'a',
        'keyPath': '/home/me/.ssh/k',
      });
      expect(lifted.resolvedIdentityFiles, ['/home/me/.ssh/k']);
      expect(
        SshCredential.fromJson(lifted.toJson()).resolvedIdentityFiles,
        ['/home/me/.ssh/k'],
      );
      expect(lifted.toJson().containsKey('keyPath'), isFalse);

      const withoutPath = SshCredential(ip: 'a', keyId: 'work');
      expect(withoutPath.toJson().containsKey('keyPath'), isFalse);
      expect(withoutPath.toJson().containsKey('identityFiles'), isFalse);
    });

    test('empty-only identityFiles and jumpIds fall back to legacy keys', () {
      final liftedFiles = SshCredential.fromJson({
        'ip': 'a',
        'identityFiles': [''],
        'keyPath': '/home/me/.ssh/legacy',
      });
      expect(liftedFiles.resolvedIdentityFiles, ['/home/me/.ssh/legacy']);

      final usableFiles = SshCredential.fromJson({
        'ip': 'a',
        'identityFiles': ['', '/home/me/.ssh/current'],
        'keyPath': '/home/me/.ssh/legacy',
      });
      expect(usableFiles.resolvedIdentityFiles, ['/home/me/.ssh/current']);

      final liftedJumps = SshCredential.fromJson({
        'ip': 'a',
        'jumpIds': [''],
        'jumpId': 'bastion-old',
      });
      expect(liftedJumps.resolvedJumpIds, ['bastion-old']);

      final usableJumps = SshCredential.fromJson({
        'ip': 'a',
        'jumpIds': ['', 'bastion-new'],
        'jumpId': 'bastion-old',
      });
      expect(usableJumps.resolvedJumpIds, ['bastion-new']);
    });

    test('a key id shaped like a path reference cannot collide with one', () {
      // A key's id is its user-typed name, so somebody can call one exactly
      // what a path reference looks like. Both sides are prefixed for this.
      const named = route.SshCredential(
        id: 'c',
        user: 'u',
        keyIds: ['path:/home/me/id_ed25519'],
      );
      const file = route.SshCredential(
        id: 'c',
        user: 'u',
        identityFiles: ['/home/me/id_ed25519'],
      );
      expect(named.keyRefsAt('n'), isNot(file.keyRefsAt('n')));
    });

    test('a record with another key file is another record', () {
      const a = SshCredential(ip: 'a', identityFiles: ['/k/one']);
      const b = SshCredential(ip: 'a', identityFiles: ['/k/two']);
      expect(a, isNot(b));
    });
  });

  /// The move used to be a scan of every server on every launch. It is part of
  /// `KvToTablesMigration` now, and it had to be: that step remaps the private
  /// key ids, so a `keyId` naming no key becomes a null there — and after that
  /// there is nothing left to recognise as a path.
  group('the key migration', () {
    late ServerStore servers;
    late PrivateKeyStore keys;

    setUp(() async {
      // In memory: this tree writes as it builds, and a test has no
      // business leaving a database behind.
      await openTestDb();
      servers = ServerStore();
      keys = PrivateKeyStore();
    });

    tearDown(closeTestDb);

    /// One row of the shape m004 reads: the key-value layout m003 leaves.
    void seed(String store, String key, Map<String, Object?> value) {
      SqliteDb.instance.execute(
        'INSERT INTO kv (store, key, value, updated_at) VALUES (?, ?, ?, 0);',
        [store, key, json.encode(value)],
      );
    }

    void seedServer(String id, {String? keyId, String? keyPath}) =>
        seed('server', id, {
          'id': id,
          'name': 'srv $id',
          'ssh': {
            'ip': '10.0.0.1',
            'port': 22,
            'user': 'root',
            'keyId': ?keyId,
            'keyPath': ?keyPath,
          },
        });

    /// The old shape: the key's id *was* its name.
    void seedKey(String name) => seed('key', name, {'id': name, 'key': 'PEM'});

    // And the step that moved `ssh_key_path` into its own table, which every
    // install runs after this one.
    Future<void> migrate() async {
      await const KvToTablesMigration().apply();
      await const IdentityFilesMigration().apply();
    }

    Spi reread(String id) => servers.fetchOneRaw(id)!;

    test('a path that names no stored key moves to keyPath', () async {
      seedServer('a', keyId: '~/.ssh/id_ed25519');

      await migrate();

      final ssh = SpiRouteQuery.primarySshCredentialOf(reread('a'))!;
      expect(ssh.identityFiles.firstOrNull, '~/.ssh/id_ed25519');
      expect(ssh.keyIds, isEmpty);
    });

    test('a key id that looks like a path is left alone', () async {
      // A key's id was whatever the user typed for its name, so this is a real
      // key and not the import bug — and moving it would break a working server
      seedKey('keys/prod');
      seedServer('b', keyId: 'keys/prod');

      await migrate();

      final ssh = SpiRouteQuery.primarySshCredentialOf(reread('b'))!;
      expect(ssh.identityFiles, isEmpty);
      // The id it points at is generated now, and it is the one the key got.
      expect(ssh.keyIds, [keys.fetchByName('keys/prod')!.id]);
    });

    test('an ordinary key id follows the key to its new id', () async {
      seedKey('work');
      seedServer('c', keyId: 'work');

      await migrate();

      final key = keys.fetchByName('work')!;
      expect(key.id, isNot('work'), reason: 'an id is not a name');
      final ssh = SpiRouteQuery.primarySshCredentialOf(reread('c'))!;
      expect(ssh.keyIds, [key.id]);
      expect(ssh.identityFiles, isEmpty);
    });

    test('a keyPath already set is not overwritten', () async {
      seedServer('d', keyPath: '/abs/path/key');

      await migrate();

      final ssh = SpiRouteQuery.primarySshCredentialOf(reread('d'))!;
      expect(ssh.identityFiles.firstOrNull, '/abs/path/key');
      expect(ssh.keyIds, isEmpty);
    });

    test('a monitor server has no SSH to look at', () async {
      seed('server', 'e', {
        'id': 'e',
        'name': 'monitor only',
        'monitorHttp': {'addr': 'https://10.0.0.9:3770'},
      });

      await migrate();

      expect(SpiRouteQuery.primarySshNodeOf(reread('e')), isNull);
      expect(SpiRouteQuery.primarySshCredentialOf(reread('e')), isNull);
    });

    test('two keys that shared a name both survive, under one each', () async {
      // Nothing enforced that the name was unique across the two places a key
      // could be created, and it is the primary key of the table now.
      seed('key', 'dup', {'id': 'dup', 'key': 'FIRST'});
      seed('key', 'dup-2', {'id': 'dup', 'key': 'SECOND'});

      await migrate();

      final all = keys.fetch();
      expect(all.length, 2);
      expect(all.map((e) => e.id).toSet().length, 2);
      expect(all.map((e) => e.name).toSet(), {'dup', 'dup (2)'});
    });
  });

  group('resolvePrivateKey', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('resolve-key-');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    ({SshNode node, route.SshCredential cred}) at(
      List<String> files, {
      String host = 'a',
      int port = 22,
    }) => (
      node: SshNode(id: 'n', host: host, port: port, credentialId: 'c'),
      cred: route.SshCredential(id: 'c', user: 'root', identityFiles: files),
    );

    Map<String, String> resolve(List<String> files) {
      final k = at(files);
      return resolvePrivateKeys(k.node, k.cred, via: null);
    }

    test('reads the file an identityFiles entry names', () {
      final file = File('${tempDir.path}/id_ed25519')
        ..writeAsStringSync('-----BEGIN OPENSSH PRIVATE KEY-----\n');

      expect(
        resolve([file.path]).values.single,
        startsWith('-----BEGIN OPENSSH PRIVATE KEY-----'),
      );
    });

    test('reads every configured IdentityFile in order, under its reference', () {
      final first = File('${tempDir.path}/first')..writeAsStringSync('FIRST');
      final second = File('${tempDir.path}/second')
        ..writeAsStringSync('SECOND');
      final k = at([first.path, second.path]);

      final read = resolvePrivateKeys(k.node, k.cred, via: null);
      expect(read.values, ['FIRST', 'SECOND']);
      expect(read.keys, k.cred.keyRefsAt(k.node.id));
    });

    test('an unreadable IdentityFile does not hide a later usable key', () {
      final usable = File('${tempDir.path}/usable')..writeAsStringSync('KEY');
      expect(resolve(['${tempDir.path}/missing', usable.path]).values, ['KEY']);
    });

    test('a missing file fails naming it, not as a missing key id', () {
      // The old failure was `privateKeyNotFoundFmt` with a path in it, which
      // reads as "no such key" and sends the user looking in the wrong place
      expect(
        () => resolve(['${tempDir.path}/absent']),
        throwsA(
          predicate(
            (e) => e.toString().contains('${tempDir.path}/absent'),
            'names the file it could not read',
          ),
        ),
      );
    });

    test('no key configured is not an error', () {
      expect(resolve(const []), isEmpty);
    });

    // The size check threw inside a `catch (_)` meant for a failed stat, so
    // the file it had just rejected was read into memory on the next line
    test('a file past the size cap is refused, not read anyway', () {
      final file = File('${tempDir.path}/huge')
        ..writeAsStringSync('x' * (1024 * 1024 + 1));

      expect(
        () => resolve([file.path]),
        throwsA(
          predicate(
            (e) => e.toString().contains('${tempDir.path}/huge'),
            'names the file it refused',
          ),
        ),
      );
    });

    test('and the async loader refuses it too', () async {
      final file = File('${tempDir.path}/huge')
        ..writeAsStringSync('x' * (1024 * 1024 + 1));

      final k = at([file.path]);
      await expectLater(
        resolvePrivateKeysAsync(k.node, k.cred, via: null),
        throwsA(
          predicate(
            (e) => e.toString().contains('${tempDir.path}/huge'),
            'names the file it refused',
          ),
        ),
      );
    });

    test('behind Tailcat, %h is empty, as it was before routes', () {
      File('${tempDir.path}/k-').writeAsStringSync('KEY');
      File('${tempDir.path}/k-tailcat').writeAsStringSync('DIRECT');
      final k = at(['${tempDir.path}/k-%h'], host: TailcatNode.displayHost);
      const tailcat = TailcatNode(id: 'tc', address: 'tcsecret');
      expect(
        resolvePrivateKeys(k.node, k.cred, via: tailcat).values.single,
        'KEY',
      );
      // A host named so, dialed directly, is that host.
      expect(
        resolvePrivateKeys(k.node, k.cred, via: null).values.single,
        'DIRECT',
      );
    });

    test('the async loader expands the original host and port', () async {
      final file = File('${tempDir.path}/alias-2200')..writeAsStringSync('KEY');
      final k = at(
        ['${tempDir.path}/%n-%p'],
        host: 'resolved.example.com',
        port: 2200,
      );

      final read = await resolvePrivateKeysAsync(
        k.node,
        k.cred,
        via: null,
        originalHost: 'alias',
      );
      expect(read.values.single, 'KEY');
      // A tokenized path is the node's own file.
      expect(read.keys.single, k.cred.keyRefsAt(k.node.id).single);
      expect(file.existsSync(), isTrue);
    });
  });

  group('SSH dial', () {
    setUp(() async {
      await openTestDb();
    });

    tearDown(closeTestDb);

    test('a stalled ProxyCommand handshake is bounded by timeout', () async {
      final command = Platform.isWindows
          ? 'ping -n 6 127.0.0.1 >NUL'
          : 'sleep 5';
      final spi = seedSshServer(
        id: 'stalled-proxy',
        name: 'stalled-proxy',
        host: 'example.com',
        user: 'root',
        proxyCommand: command,
      );

      var watchdogTimedOut = false;
      await expectLater(
        RouteDialService.dialSsh(
          spi,
          timeout: const Duration(milliseconds: 200),
        ).timeout(
          const Duration(seconds: 2),
          onTimeout: () {
            watchdogTimedOut = true;
            throw StateError('test watchdog timed out');
          },
        ),
        throwsA(anything),
      );
      expect(watchdogTimedOut, isFalse);
    });

    test('an unavailable key falls back to the configured password', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final accepted = Completer<Socket>();
      server.listen((socket) {
        if (!accepted.isCompleted) accepted.complete(socket);
      });

      final spi = seedSshServer(
        name: 'password fallback',
        id: 'password-fallback',
        host: server.address.address,
        port: server.port,
        keyPath: '/definitely/not/here/id_ed25519',
        pwd: 'secret',
      );
      final client = await RouteDialService.buildSshClient(spi);
      addTearDown(client.close);
      final socket = await accepted.future;
      addTearDown(socket.destroy);

      expect(client.identities, isNull);
      expect(await client.onPasswordRequest?.call(), 'secret');
    });

    test('a key it cannot read does not leave the socket open', () async {
      // The socket is opened before the key is resolved, and a caller that
      // gets a key error gets no handle to close it with. A status poll
      // retries, so this used to leak one connection per attempt.
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      final closed = Completer<void>();
      server.listen((socket) {
        socket.listen(
          (_) {},
          onDone: () {
            if (!closed.isCompleted) closed.complete();
          },
          onError: (_) {
            if (!closed.isCompleted) closed.complete();
          },
          cancelOnError: true,
        );
      });

      final spi = seedSshServer(
        name: 'unreadable key',
        id: 'leak-test',
        host: server.address.address,
        port: server.port,
        keyPath: '/definitely/not/here/id_ed25519',
      );

      await expectLater(RouteDialService.dialSsh(spi), throwsA(isA<SSHErr>()));

      // Nothing was ever sent, so the far end learns of it by the close alone
      await expectLater(
        closed.future.timeout(const Duration(seconds: 5)),
        completes,
      );
    });

    test(
      'SshTransferCreds.forServer expands %n IdentityFile using SshNode.alias (#2145)',
      () async {
        final dir = await Directory.systemTemp.createTemp('sftp_alias_test_');
        addTearDown(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        });
        await File('${dir.path}/bastion-ops-2200').writeAsString('ALIAS-KEY');

        const cred = route.SshCredential(
          id: 'c-alias',
          ownerServerId: 's-alias',
          user: 'ops',
          identityFiles: [],
        );
        final credWithPath = cred.copyWith(
          identityFiles: ['${dir.path}/%n-%r-%p'],
        );
        const node = SshNode(
          id: 'n-alias',
          ownerServerId: 's-alias',
          host: '10.0.0.9',
          port: 2200,
          credentialId: 'c-alias',
          alias: 'bastion',
        );
        const spi = Spi(
          id: 's-alias',
          name: 'bastion (ops@2200)',
          routes: [ServerRoute(nodeId: 'n-alias')],
        );
        ServerStore().saveWithOwned(
          spi,
          credentials: [credWithPath],
          nodes: const [node],
        );

        final transfer = SshTransferCreds.forServer(spi);
        expect(transfer.privateKeysByKeyId?.values, contains('ALIAS-KEY'));
      },
    );
  });
}
