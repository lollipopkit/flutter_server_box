import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/ssh/native_crypto.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';

import '../helpers/rust_lib_helper.dart';

const _imageName = 'serverbox-openssh-10.6';

bool _hasOpenSsh106Image() {
  try {
    final res = Process.runSync('docker', ['image', 'inspect', _imageName]);
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

Future<int> _pickFreePort() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = server.port;
  await server.close();
  return port;
}

Future<void> _waitForTcp(int port) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    try {
      final s = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: const Duration(milliseconds: 300),
      );
      s.destroy();
      return;
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
  throw StateError('sshd on port $port did not start in time');
}

void main() {
  final hasDockerImage = _hasOpenSsh106Image();

  group(
    'OpenSSH 10.6p2 PQC interop (mlkem768x25519-sha256 + ssh-mldsa44-ed25519)',
    () {
      setUpAll(() async {
        await initRustLibForTest();
      });

      setUp(() {
        sshCryptoBackend = const NativeSshCrypto();
      });

      tearDown(() {
        sshCryptoBackend = null;
      });

      test(
        'mlkem768x25519-sha256 KEX, ssh-mldsa44-ed25519 hostkey, OpenSSH & ServerBox user keys',
        () async {
          final workDir = Directory.systemTemp.createTempSync('sb-pqc-e2e-');
          addTearDown(() => workDir.deleteSync(recursive: true));

          // Generate ServerBox plain & encrypted ML-DSA-44-Ed25519 user keys.
          final sbPlain = await generateSshKey(
            algorithm: SshKeyAlgorithm.mldsa44Ed25519,
            comment: 'sb-plain@test',
          );
          final sbEnc = await generateSshKey(
            algorithm: SshKeyAlgorithm.mldsa44Ed25519,
            comment: 'sb-enc@test',
            passphrase: 'sb-secret-passphrase',
          );
          File('${workDir.path}/sb_plain').writeAsStringSync(sbPlain.privatePem);
          File('${workDir.path}/sb_enc').writeAsStringSync(sbEnc.privatePem);

          // Inside OpenSSH 10.6p2 container:
          // 1. Validate ServerBox's generated keys with OpenSSH 10.6p2 ssh-keygen.
          // 2. Generate OpenSSH 10.6p2 host key + plain & encrypted user keys.
          final setup = Process.runSync('docker', [
            'run',
            '--rm',
            '-v',
            '${workDir.path}:/work',
            _imageName,
            'sh',
            '-c',
            '''
set -e
chmod 600 /work/sb_plain /work/sb_enc
ssh-keygen -y -P "" -f /work/sb_plain > /work/sb_plain.derived.pub
ssh-keygen -l -f /work/sb_plain > /work/sb_plain.fp
ssh-keygen -y -P "sb-secret-passphrase" -f /work/sb_enc > /work/sb_enc.derived.pub
ssh-keygen -l -f /work/sb_enc > /work/sb_enc.fp

ssh-keygen -t mldsa44-ed25519 -N "" -C "host@10.6" -f /work/host_mldsa >/dev/null
ssh-keygen -l -f /work/host_mldsa.pub > /work/host_mldsa.fp
ssh-keygen -t mldsa44-ed25519 -N "" -C "ossh-plain@10.6" -f /work/ossh_plain >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "ossh-pass" -C "ossh-enc@10.6" -f /work/ossh_enc >/dev/null
''',
          ]);
          expect(
            setup.exitCode,
            0,
            reason: 'OpenSSH 10.6p2 keygen check failed: ${setup.stderr}',
          );

          // Verify OpenSSH 10.6p2 derived the exact same public keys & fingerprints.
          expect(
            File('${workDir.path}/sb_plain.derived.pub').readAsStringSync().trim(),
            sbPlain.publicLine,
          );
          expect(
            File('${workDir.path}/sb_enc.derived.pub').readAsStringSync().trim(),
            sbEnc.publicLine,
          );
          final sbPlainFp = File('${workDir.path}/sb_plain.fp')
              .readAsStringSync()
              .trim()
              .split(' ')[1];
          expect(describeSshKey(sbPlain.privatePem).fingerprint, sbPlainFp);
          final sbEncFp = File('${workDir.path}/sb_enc.fp')
              .readAsStringSync()
              .trim()
              .split(' ')[1];
          expect(describeSshKey(sbEnc.privatePem).fingerprint, sbEncFp);

          // Build authorized_keys with all 4 keys (2 OpenSSH + 2 ServerBox).
          final authKeys = [
            File('${workDir.path}/ossh_plain.pub').readAsStringSync().trim(),
            File('${workDir.path}/ossh_enc.pub').readAsStringSync().trim(),
            sbPlain.publicLine,
            sbEnc.publicLine,
          ].join('\n');
          File('${workDir.path}/authorized_keys').writeAsStringSync('$authKeys\n');

          final expectedHostFp = File('${workDir.path}/host_mldsa.fp')
              .readAsStringSync()
              .trim()
              .split(' ')[1];

          final port = await _pickFreePort();
          final containerName = 'sb-pqc-e2e-$port';
          final start = Process.runSync('docker', [
            'run',
            '-d',
            '--rm',
            '--name',
            containerName,
            '-p',
            '127.0.0.1:$port:2222',
            '-v',
            '${workDir.path}:/work:ro',
            _imageName,
            'sh',
            '-c',
            '''
set -e
mkdir -p /home/testuser/.ssh /tmp/ssh
cp /work/host_mldsa /tmp/ssh/host_mldsa
chmod 600 /tmp/ssh/host_mldsa
cp /work/authorized_keys /home/testuser/.ssh/authorized_keys
chown -R testuser:testuser /home/testuser/.ssh
chmod 700 /home/testuser/.ssh
chmod 600 /home/testuser/.ssh/authorized_keys
cat > /tmp/ssh/sshd_config <<'EOF'
Port 2222
ListenAddress 0.0.0.0
HostKey /tmp/ssh/host_mldsa
KexAlgorithms mlkem768x25519-sha256
HostKeyAlgorithms ssh-mldsa44-ed25519
PubkeyAcceptedAlgorithms ssh-mldsa44-ed25519
PubkeyAuthentication yes
PasswordAuthentication no
AuthorizedKeysFile .ssh/authorized_keys
StrictModes yes
EOF
exec /usr/local/sbin/sshd -D -e -f /tmp/ssh/sshd_config
''',
          ]);
          expect(start.exitCode, 0, reason: '${start.stderr}');
          addTearDown(() {
            Process.runSync('docker', ['rm', '-f', containerName]);
          });

          await _waitForTcp(port);

          final keysToTest = <(String, List<SSHKeyPair>)>[
            (
              'openssh-plain',
              SSHKeyPair.fromPem(
                File('${workDir.path}/ossh_plain').readAsStringSync(),
              ),
            ),
            (
              'openssh-encrypted',
              SSHKeyPair.fromPem(
                File('${workDir.path}/ossh_enc').readAsStringSync(),
                'ossh-pass',
              ),
            ),
            ('serverbox-plain', SSHKeyPair.fromPem(sbPlain.privatePem)),
            (
              'serverbox-encrypted',
              SSHKeyPair.fromPem(sbEnc.privatePem, 'sb-secret-passphrase'),
            ),
          ];

          for (final (label, identities) in keysToTest) {
            String? seenType;
            String? seenFp;
            final socket = await SSHSocket.connect('127.0.0.1', port);
            final client = SSHClient(
              socket,
              username: 'testuser',
              identities: identities,
              onVerifyHostKey: (type, fingerprint) {
                seenType = type;
                seenFp = utf8.decode(fingerprint);
                return true;
              },
            );
            try {
              await client.authenticated;
              expect(seenType, 'ssh-mldsa44-ed25519', reason: label);
              expect(seenFp, expectedHostFp, reason: label);
              final output = utf8.decode(
                await client.run('echo ok:$label'),
              ).trim();
              expect(output, 'ok:$label', reason: label);
            } finally {
              client.close();
            }
          }
        },
      );

      test(
        'ssh-mldsa44-ed25519-cert host certificates signed by Ed25519 CA and ML-DSA-44-Ed25519 CA',
        () async {
          final workDir = Directory.systemTemp.createTempSync('sb-pqc-cert-');
          addTearDown(() => workDir.deleteSync(recursive: true));

          final setup = Process.runSync('docker', [
            'run',
            '--rm',
            '-v',
            '${workDir.path}:/work',
            _imageName,
            'sh',
            '-c',
            '''
set -e
ssh-keygen -t mldsa44-ed25519 -N "" -C "host@10.6" -f /work/host_mldsa >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "" -C "user@10.6" -f /work/user_mldsa >/dev/null
ssh-keygen -t ed25519 -N "" -C "ca-ed@10.6" -f /work/ca_ed >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "" -C "ca-pq@10.6" -f /work/ca_pq >/dev/null

ssh-keygen -s /work/ca_ed -I "host-by-ed" -h -n "127.0.0.1" -V -1h:+24h /work/host_mldsa.pub >/dev/null
mv /work/host_mldsa-cert.pub /work/host_mldsa_by_ed-cert.pub

ssh-keygen -s /work/ca_pq -I "host-by-pq" -h -n "127.0.0.1" -V -1h:+24h /work/host_mldsa.pub >/dev/null
mv /work/host_mldsa-cert.pub /work/host_mldsa_by_pq-cert.pub
''',
          ]);
          expect(setup.exitCode, 0, reason: '${setup.stderr}');

          final userIdentities = SSHKeyPair.fromPem(
            File('${workDir.path}/user_mldsa').readAsStringSync(),
          );
          final caCases = [
            (
              'ed25519-ca',
              'host_mldsa_by_ed-cert.pub',
              File('${workDir.path}/ca_ed.pub').readAsStringSync().trim(),
            ),
            (
              'mldsa44-ca',
              'host_mldsa_by_pq-cert.pub',
              File('${workDir.path}/ca_pq.pub').readAsStringSync().trim(),
            ),
          ];

          for (final (label, certFile, caPubLine) in caCases) {
            final port = await _pickFreePort();
            final containerName = 'sb-pqc-cert-$label-$port';
            final start = Process.runSync('docker', [
              'run',
              '-d',
              '--rm',
              '--name',
              containerName,
              '-p',
              '127.0.0.1:$port:2222',
              '-v',
              '${workDir.path}:/work:ro',
              _imageName,
              'sh',
              '-c',
              '''
set -e
mkdir -p /home/testuser/.ssh /tmp/ssh
cp /work/host_mldsa /tmp/ssh/host_mldsa
cp /work/$certFile /tmp/ssh/host_mldsa-cert.pub
chmod 600 /tmp/ssh/host_mldsa
cp /work/user_mldsa.pub /home/testuser/.ssh/authorized_keys
chown -R testuser:testuser /home/testuser/.ssh
chmod 700 /home/testuser/.ssh
chmod 600 /home/testuser/.ssh/authorized_keys
cat > /tmp/ssh/sshd_config <<'EOF'
Port 2222
ListenAddress 0.0.0.0
HostKey /tmp/ssh/host_mldsa
HostCertificate /tmp/ssh/host_mldsa-cert.pub
KexAlgorithms mlkem768x25519-sha256
HostKeyAlgorithms ssh-mldsa44-ed25519-cert
PubkeyAcceptedAlgorithms ssh-mldsa44-ed25519
PubkeyAuthentication yes
PasswordAuthentication no
AuthorizedKeysFile .ssh/authorized_keys
StrictModes yes
EOF
exec /usr/local/sbin/sshd -D -e -f /tmp/ssh/sshd_config
''',
            ]);
            expect(start.exitCode, 0, reason: '${start.stderr}');
            addTearDown(() {
              Process.runSync('docker', ['rm', '-f', containerName]);
            });

            await _waitForTcp(port);

            final ca = HostCertAuthority(publicKey: caPubLine, hosts: '*');
            expect(ca.key, isNotNull, reason: 'CA key should parse for $label');
            final trust = HostCertAuthority.trustFor(
              [ca],
              host: '127.0.0.1',
              port: port,
            );
            expect(trust, isNotNull, reason: 'trust should match for $label');

            var prompted = false;
            final socket = await SSHSocket.connect('127.0.0.1', port);
            final client = SSHClient(
              socket,
              username: 'testuser',
              identities: userIdentities,
              hostCertificateTrust: trust,
              onVerifyHostKey: (type, fingerprint) {
                prompted = true;
                return false;
              },
            );
            try {
              await client.authenticated;
              expect(
                prompted,
                isFalse,
                reason: '$label cert should be trusted without prompting',
              );
              final output = utf8.decode(
                await client.run('echo cert-ok:$label'),
              ).trim();
              expect(output, 'cert-ok:$label', reason: label);
            } finally {
              client.close();
            }
          }
        },
      );
    },
    skip: hasDockerImage
        ? null
        : 'Docker image $_imageName not available locally (run scripts/ssh-pqc-e2e.sh)',
  );
}
