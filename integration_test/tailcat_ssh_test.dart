import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/host_key_probe.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/tailscale/manager.dart';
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
        final credential = SshCredential(
          ip: SshCredential.tailcatPlaceholderHost,
          user: user,
          port: port,
          keyId: keyId,
          tailcatAddress: _address,
          tailcatDerpMapUrl: derpMapUrl.isEmpty ? null : derpMapUrl,
        );
        final server = Spi(
          id: 'tailcat-e2e',
          name: 'Tailcat E2E',
          ssh: credential,
        );
        final hostKey = await probeHostKey(credential, timeout: timeout);
        expect(hostKey?.fingerprint, fingerprint);

        final client = await genClient(
          server,
          timeout: timeout,
          privateKeysByKeyId: {
            SshCredential.keyRefForId(keyId): utf8.decode(
              base64Decode(privateKey),
            ),
          },
          knownHostFingerprints: {
            hostKeyStorageKey(server, hostKey!.type): fingerprint,
          },
          hostCertAuthorities: const [],
          onHostKeyPrompt: (_) async => false,
        );
        try {
          await client.authenticated.timeout(timeout);
          final output = await client
              .run('printf tailcat-e2e-ok')
              .timeout(timeout);
          expect(utf8.decode(output), 'tailcat-e2e-ok');
        } finally {
          client.close();
          await client.done.timeout(timeout);
        }
      });
    },
    skip: _address.isEmpty,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
