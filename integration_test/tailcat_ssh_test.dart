import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:server_box/core/route/connection.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_graph.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';

const _address = String.fromEnvironment('TAILCAT_TEST_ADDRESS');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'bundled Tailcat authenticates and executes an SSH command',
    (tester) async {
      await tester.runAsync(() async {
        const user = String.fromEnvironment('TAILCAT_TEST_USER');
        const fingerprint = String.fromEnvironment('TAILCAT_TEST_FINGERPRINT');
        const privateKey = String.fromEnvironment(
          'TAILCAT_TEST_PRIVATE_KEY_B64',
        );
        const derpMapUrl = String.fromEnvironment('TAILCAT_TEST_DERP_MAP_URL');
        const port = int.fromEnvironment('TAILCAT_TEST_PORT', defaultValue: 22);
        const timeout = Duration(seconds: 30);
        expect(
          [
            _address,
            user,
            fingerprint,
            privateKey,
          ].every((value) => value.isNotEmpty),
          isTrue,
          reason: 'Supply the Tailcat SSH fixture settings and a temporary SSH key.',
        );
        expect(TailscaleManager.shared.isAvailable, isTrue);
        expect(TailscaleManager.shared.validateTailcatAddress(_address), isTrue);

        const keyId = 'tailcat-test-client';
        const serverId = 'tailcat-e2e';
        const credId = 'tailcat-e2e-cred';
        const tailcatNodeId = 'tailcat-e2e-hop';
        const sshNodeId = 'tailcat-e2e-ssh';
        final credential = SshCredential(
          ip: '',
          user: user,
          port: port,
          keyId: keyId,
          tailcatAddress: _address,
          tailcatDerpMapUrl: derpMapUrl.isEmpty ? null : derpMapUrl,
        );
        final hostKey = await probeHostKey(credential, timeout: timeout);
        expect(hostKey?.fingerprint, fingerprint);

        final pem = utf8.decode(base64Decode(privateKey));
        final graph = RouteGraph(
          serverId: serverId,
          serverName: 'Tailcat E2E',
          routes: const [ServerRoute(nodeId: sshNodeId)],
          nodes: {
            tailcatNodeId: TailcatNode(
              id: tailcatNodeId,
              ownerServerId: serverId,
              address: _address,
              derpMapUrl: derpMapUrl.isEmpty ? null : derpMapUrl,
            ),
            sshNodeId: SshNode(
              id: sshNodeId,
              ownerServerId: serverId,
              host: SshCredential.tailcatDisplayHost,
              port: port,
              credentialId: credId,
              via: tailcatNodeId,
            ),
          },
          credentials: {
            credId: route.SshCredential(
              id: credId,
              ownerServerId: serverId,
              user: user,
              keyIds: const [keyId],
            ),
          },
          tailscaleAccounts: const {},
          privateKeys: {
            keyId: PrivateKeyInfo(id: keyId, name: keyId, key: pem),
          },
          knownHostFingerprints: {
            hostKeyStorageKeyForNode(sshNodeId, hostKey!.type): fingerprint,
          },
          serverNames: const {serverId: 'Tailcat E2E'},
        );
        final result = await RouteDialService.dialGraph(
          graph,
          allowed: const {NodeKind.ssh},
          timeout: timeout,
          hostCertAuthorities: const [],
          onHostKeyPrompt: (_) async => false,
        );
        final conn = result.connection as SshConnection;
        final client = conn.client;
        try {
          await client.authenticated.timeout(timeout);
          final output = await client
              .run('printf tailcat-e2e-ok')
              .timeout(timeout);
          expect(utf8.decode(output), 'tailcat-e2e-ok');
        } finally {
          client.close();
          await client.done.timeout(timeout);
          conn.release();
        }
      });
    },
    skip: _address.isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
