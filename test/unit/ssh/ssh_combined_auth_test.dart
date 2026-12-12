import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  group('SSH client authentication configuration', () {
    test('enables public key and password authentication together', () async {
      final client = await _createClient(
        name: 'combined-auth',
        pwd: 'account-password',
        keyId: 'test-key',
        privateKey: _testPrivateKey,
      );

      expect(client.identities, isNotEmpty);
      expect(client.onPasswordRequest, isNotNull);
      expect(await client.onPasswordRequest!(), 'account-password');
    });

    test('keeps key-only authentication password-free', () async {
      final client = await _createClient(
        name: 'key-only',
        pwd: '',
        keyId: 'test-key',
        privateKey: _testPrivateKey,
      );

      expect(client.identities, isNotEmpty);
      expect(client.onPasswordRequest, isNull);
    });

    test('keeps password-only authentication unchanged', () async {
      final client = await _createClient(
        name: 'password-only',
        pwd: 'account-password',
      );

      expect(client.identities, isNull);
      expect(client.onPasswordRequest, isNotNull);
      expect(await client.onPasswordRequest!(), 'account-password');
    });
  });
}

Future<SSHClient> _createClient({
  required String name,
  String? pwd,
  String? keyId,
  String? privateKey,
}) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final peerFuture = server.first;
  if (keyId != null) {
    Stores.key.put(
      PrivateKeyInfo(id: keyId, name: keyId, key: privateKey ?? ''),
    );
  }
  final spi = seedSshServer(
    name: name,
    host: '127.0.0.1',
    port: server.port,
    user: 'tester',
    pwd: pwd,
    keyId: keyId,
  );
  final client = (await RouteDialService.dialSsh(
    spi,
    privateKeysByKeyId: privateKey != null && keyId != null
        ? {route.SshCredential.keyRefForId(keyId): privateKey}
        : null,
    knownHostFingerprints: const {},
  )).client;
  final peer = await peerFuture;

  client.authenticated.ignore();
  client.done.ignore();
  addTearDown(() async {
    client.close();
    peer.destroy();
    await server.close();
  });
  return client;
}

final String _testPrivateKey = File(
  'packages/dartssh2/test/fixtures/ssh-ed25519/id_ed25519',
).readAsStringSync();
