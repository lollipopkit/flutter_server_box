// Post-quantum SSH against a real OpenSSH 10.6p2 sshd. Run through
// `scripts/ssh-pqc-e2e.sh`, which builds the image and sets the opt-in flag.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/ssh/native_crypto.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';

import '../helpers/rust_lib_helper.dart';

const _imageName = 'serverbox-openssh-10.6';
const _runFlag = 'SBM_E2E_SSH_PQC';

bool _hasOpenSsh106Image() {
  try {
    final res = Process.runSync('docker', ['image', 'inspect', _imageName]);
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// `uid:gid` of this process, so files the container writes stay readable.
String _hostOwner() {
  String id(String flag) =>
      (Process.runSync('id', [flag]).stdout as String).trim();
  return '${id('-u')}:${id('-g')}';
}

/// Runs [script] in a throwaway container with [workDir] at `/work`, then
/// hands everything it wrote back to this process's user, modes unchanged.
void _runSetup(Directory workDir, String script) {
  final res = Process.runSync('docker', [
    'run',
    '--rm',
    '-v',
    '${workDir.path}:/work',
    _imageName,
    'sh',
    '-c',
    'set -e\n$script\nchown -R ${_hostOwner()} /work\n',
  ]);
  expect(res.exitCode, 0, reason: 'container setup failed: ${res.stderr}');
}

var _containers = 0;

/// Starts sshd running [script] with [workDir] read-only at `/work`, Docker
/// picking the loopback port, and returns that port once sshd identifies.
Future<int> _startSshd(Directory workDir, String script) async {
  final name = 'sb-pqc-e2e-$pid-${_containers++}';
  final start = Process.runSync('docker', [
    'run',
    '-d',
    '--rm',
    '--name',
    name,
    '-p',
    '127.0.0.1::2222',
    '-v',
    '${workDir.path}:/work:ro',
    _imageName,
    'sh',
    '-c',
    script,
  ]);
  expect(start.exitCode, 0, reason: '${start.stderr}');
  addTearDown(() => Process.runSync('docker', ['rm', '-f', name]));

  final mapped = Process.runSync('docker', ['port', name, '2222/tcp']);
  expect(mapped.exitCode, 0, reason: '${mapped.stderr}');
  final port = int.parse(
    (mapped.stdout as String).trim().split('\n').first.split(':').last,
  );
  await _waitForSsh(port);
  return port;
}

/// Waits for the SSH identification line: Docker's proxy accepts a TCP
/// connection before sshd listens behind it.
Future<void> _waitForSsh(int port) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (DateTime.now().isBefore(deadline)) {
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: const Duration(milliseconds: 300),
      );
      final line = await utf8.decoder
          .bind(socket)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 1));
      if (line.startsWith('SSH-')) return;
    } on SocketException catch (_) {
    } on TimeoutException catch (_) {
    } on StateError catch (_) {
      // Closed before a line.
    } finally {
      socket?.destroy();
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('sshd on port $port did not identify in time');
}

String _sshdScript({
  required String setup,
  required String hostKeyAlgorithms,
  String hostKeyFile = 'host_mldsa',
  String kexAlgorithms = 'mlkem768x25519-sha256',
  String pubkeyAlgorithms = 'ssh-mldsa44-ed25519',
  String extraConfig = '',
}) =>
    '''
set -e
mkdir -p /home/testuser/.ssh /tmp/ssh
cp /work/$hostKeyFile /tmp/ssh/$hostKeyFile
chmod 600 /tmp/ssh/$hostKeyFile
$setup
chown -R testuser:testuser /home/testuser/.ssh
chmod 700 /home/testuser/.ssh
chmod 600 /home/testuser/.ssh/authorized_keys
cat > /tmp/ssh/sshd_config <<'EOF'
Port 2222
ListenAddress 0.0.0.0
HostKey /tmp/ssh/$hostKeyFile
$extraConfig
KexAlgorithms $kexAlgorithms
HostKeyAlgorithms $hostKeyAlgorithms
PubkeyAcceptedAlgorithms $pubkeyAlgorithms
PubkeyAuthentication yes
PasswordAuthentication no
AuthorizedKeysFile .ssh/authorized_keys
StrictModes yes
EOF
exec /usr/local/sbin/sshd -D -e -f /tmp/ssh/sshd_config
''';

String _fingerprintIn(File file) =>
    file.readAsStringSync().trim().split(' ')[1];

void main() {
  final optedIn = Platform.environment[_runFlag] == '1';

  group(
    'OpenSSH 10.6p2 PQC interop (mlkem768x25519-sha256 + ssh-mldsa44-ed25519)',
    () {
      setUpAll(() async {
        if (!_hasOpenSsh106Image()) {
          fail(
            '$_runFlag=1 but Docker image $_imageName is not available; '
            'build it with scripts/ssh-pqc-e2e.sh',
          );
        }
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
          File work(String name) => File('${workDir.path}/$name');

          final sbPlain = await generateSshKey(
            algorithm: SshKeyAlgorithm.mldsa44Ed25519,
            comment: 'sb-plain@test',
          );
          final sbEnc = await generateSshKey(
            algorithm: SshKeyAlgorithm.mldsa44Ed25519,
            comment: 'sb-enc@test',
            passphrase: 'sb-secret-passphrase',
          );
          work('sb_plain').writeAsStringSync(sbPlain.privatePem);
          work('sb_enc').writeAsStringSync(sbEnc.privatePem);

          // OpenSSH reads ServerBox's keys back, and makes a host key and
          // plain and encrypted user keys of its own.
          _runSetup(workDir, '''
chmod 600 /work/sb_plain /work/sb_enc
ssh-keygen -y -P "" -f /work/sb_plain > /work/sb_plain.derived.pub
ssh-keygen -l -f /work/sb_plain > /work/sb_plain.fp
ssh-keygen -y -P "sb-secret-passphrase" -f /work/sb_enc > /work/sb_enc.derived.pub
ssh-keygen -l -f /work/sb_enc > /work/sb_enc.fp

ssh-keygen -t mldsa44-ed25519 -N "" -C "host@10.6" -f /work/host_mldsa >/dev/null
ssh-keygen -l -f /work/host_mldsa.pub > /work/host_mldsa.fp
ssh-keygen -t mldsa44-ed25519 -N "" -C "ossh-plain@10.6" -f /work/ossh_plain >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "ossh-pass" -C "ossh-enc@10.6" -f /work/ossh_enc >/dev/null
''');

          expect(
            work('sb_plain.derived.pub').readAsStringSync().trim(),
            sbPlain.publicLine,
          );
          expect(
            work('sb_enc.derived.pub').readAsStringSync().trim(),
            sbEnc.publicLine,
          );
          expect(
            describeSshKey(sbPlain.privatePem).fingerprint,
            _fingerprintIn(work('sb_plain.fp')),
          );
          expect(
            describeSshKey(sbEnc.privatePem).fingerprint,
            _fingerprintIn(work('sb_enc.fp')),
          );

          final authKeys = [
            work('ossh_plain.pub').readAsStringSync().trim(),
            work('ossh_enc.pub').readAsStringSync().trim(),
            sbPlain.publicLine,
            sbEnc.publicLine,
          ].join('\n');
          work('authorized_keys').writeAsStringSync('$authKeys\n');
          final expectedHostFp = _fingerprintIn(work('host_mldsa.fp'));

          final port = await _startSshd(
            workDir,
            _sshdScript(
              setup: 'cp /work/authorized_keys '
                  '/home/testuser/.ssh/authorized_keys',
              hostKeyAlgorithms: 'ssh-mldsa44-ed25519',
            ),
          );

          final keysToTest = <(String, List<SSHKeyPair>)>[
            (
              'openssh-plain',
              SSHKeyPair.fromPem(work('ossh_plain').readAsStringSync()),
            ),
            (
              'openssh-encrypted',
              SSHKeyPair.fromPem(
                work('ossh_enc').readAsStringSync(),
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
            final client = SSHClient(
              await SSHSocket.connect('127.0.0.1', port),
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
          File work(String name) => File('${workDir.path}/$name');

          _runSetup(workDir, '''
ssh-keygen -t mldsa44-ed25519 -N "" -C "host@10.6" -f /work/host_mldsa >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "" -C "user@10.6" -f /work/user_mldsa >/dev/null
ssh-keygen -t ed25519 -N "" -C "ca-ed@10.6" -f /work/ca_ed >/dev/null
ssh-keygen -t mldsa44-ed25519 -N "" -C "ca-pq@10.6" -f /work/ca_pq >/dev/null

ssh-keygen -s /work/ca_ed -I "host-by-ed" -h -n "127.0.0.1" -V -1h:+24h /work/host_mldsa.pub >/dev/null
mv /work/host_mldsa-cert.pub /work/host_mldsa_by_ed-cert.pub

ssh-keygen -s /work/ca_pq -I "host-by-pq" -h -n "127.0.0.1" -V -1h:+24h /work/host_mldsa.pub >/dev/null
mv /work/host_mldsa-cert.pub /work/host_mldsa_by_pq-cert.pub
''');

          final userIdentities = SSHKeyPair.fromPem(
            work('user_mldsa').readAsStringSync(),
          );
          final edCa = work('ca_ed.pub').readAsStringSync().trim();
          final pqCa = work('ca_pq.pub').readAsStringSync().trim();
          // Each certificate, its own authority, and the other one.
          final caCases = [
            ('ed25519-ca', 'host_mldsa_by_ed-cert.pub', edCa, pqCa),
            ('mldsa44-ca', 'host_mldsa_by_pq-cert.pub', pqCa, edCa),
          ];

          for (final (label, certFile, caPubLine, otherCaPubLine) in caCases) {
            final port = await _startSshd(
              workDir,
              _sshdScript(
                setup: 'cp /work/$certFile /tmp/ssh/host_mldsa-cert.pub\n'
                    'cp /work/user_mldsa.pub '
                    '/home/testuser/.ssh/authorized_keys',
                hostKeyAlgorithms: 'ssh-mldsa44-ed25519-cert',
                extraConfig: 'HostCertificate /tmp/ssh/host_mldsa-cert.pub',
              ),
            );

            SSHHostCertificateTrust trustOnly(String caLine) {
              final ca = HostCertAuthority(publicKey: caLine, hosts: '*');
              expect(ca.key, isNotNull, reason: 'CA key should parse');
              final trust = HostCertAuthority.trustFor(
                [ca],
                host: '127.0.0.1',
                port: port,
              );
              expect(trust, isNotNull, reason: 'trust should match');
              return trust!;
            }

            var prompted = false;
            final client = SSHClient(
              await SSHSocket.connect('127.0.0.1', port),
              username: 'testuser',
              identities: userIdentities,
              hostCertificateTrust: trustOnly(caPubLine),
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

            // The other authority does not vouch for this certificate: the
            // host key is asked about, and refusing it ends the connection.
            var otherPrompted = false;
            final otherClient = SSHClient(
              await SSHSocket.connect('127.0.0.1', port),
              username: 'testuser',
              identities: userIdentities,
              hostCertificateTrust: trustOnly(otherCaPubLine),
              onVerifyHostKey: (type, fingerprint) {
                otherPrompted = true;
                return false;
              },
            );
            try {
              await expectLater(
                otherClient.authenticated,
                throwsA(anything),
                reason: '$label cert must not be trusted by the other CA',
              );
              expect(otherPrompted, isTrue, reason: label);
            } finally {
              otherClient.close();
            }
          }
        },
      );

      test(
        'sntrup761x25519-sha512, sntrup761x25519-sha512@openssh.com, and diffie-hellman-group18-sha512 KEX',
        () async {
          final workDir = Directory.systemTemp.createTempSync('sb-kex-e2e-');
          addTearDown(() => workDir.deleteSync(recursive: true));
          File work(String name) => File('${workDir.path}/$name');

          _runSetup(workDir, '''
ssh-keygen -t ed25519 -N "" -C "host@10.6" -f /work/host_ed >/dev/null
ssh-keygen -t ed25519 -N "" -C "user@10.6" -f /work/user_ed >/dev/null
''');
          final userIdentities = SSHKeyPair.fromPem(
            work('user_ed').readAsStringSync(),
          );

          for (final kex in [
            'sntrup761x25519-sha512',
            'sntrup761x25519-sha512@openssh.com',
            'diffie-hellman-group18-sha512',
          ]) {
            final port = await _startSshd(
              workDir,
              _sshdScript(
                setup: 'cp /work/user_ed.pub /home/testuser/.ssh/authorized_keys',
                hostKeyFile: 'host_ed',
                hostKeyAlgorithms: 'ssh-ed25519',
                kexAlgorithms: kex,
                pubkeyAlgorithms: 'ssh-ed25519',
              ),
            );
            final client = SSHClient(
              await SSHSocket.connect('127.0.0.1', port),
              username: 'testuser',
              identities: userIdentities,
              onVerifyHostKey: (_, _) => true,
            );
            try {
              await client.authenticated;
              final output = utf8.decode(
                await client.run('echo ok:$kex'),
              ).trim();
              expect(output, 'ok:$kex', reason: kex);
            } finally {
              client.close();
            }
          }
        },
      );

      test(
        'ECDSA P-384 and P-521 keygen, host keys, and ECDH KEX against OpenSSH 10.6p2',
        () async {
          final workDir = Directory.systemTemp.createTempSync('sb-nist-e2e-');
          addTearDown(() => workDir.deleteSync(recursive: true));
          File work(String name) => File('${workDir.path}/$name');

          for (final (alg, bits, curveName) in [
            (SshKeyAlgorithm.ecdsaP384, '384', 'nistp384'),
            (SshKeyAlgorithm.ecdsaP521, '521', 'nistp521'),
          ]) {
            final plain = await generateSshKey(
              algorithm: alg,
              comment: 'sb-$curveName-plain@test',
            );
            final enc = await generateSshKey(
              algorithm: alg,
              comment: 'sb-$curveName-enc@test',
              passphrase: 'nist-secret-$curveName',
            );
            work('sb_${curveName}_plain').writeAsStringSync(plain.privatePem);
            work('sb_${curveName}_enc').writeAsStringSync(enc.privatePem);

            _runSetup(workDir, '''
chmod 600 /work/sb_${curveName}_plain /work/sb_${curveName}_enc
ssh-keygen -y -P "" -f /work/sb_${curveName}_plain > /work/sb_${curveName}_plain.pub
ssh-keygen -y -P "nist-secret-$curveName" -f /work/sb_${curveName}_enc > /work/sb_${curveName}_enc.pub
ssh-keygen -t ecdsa -b $bits -N "" -C "host-$curveName@10.6" -f /work/host_$curveName >/dev/null
ssh-keygen -l -f /work/host_$curveName.pub > /work/host_$curveName.fp
''');
            expect(
              work('sb_${curveName}_plain.pub').readAsStringSync().trim(),
              plain.publicLine,
            );
            expect(
              work('sb_${curveName}_enc.pub').readAsStringSync().trim(),
              enc.publicLine,
            );

            work('auth_$curveName').writeAsStringSync(
              '${plain.publicLine}\n${enc.publicLine}\n',
            );
            final expectedHostFp = _fingerprintIn(work('host_$curveName.fp'));
            final port = await _startSshd(
              workDir,
              _sshdScript(
                setup: 'cp /work/auth_$curveName /home/testuser/.ssh/authorized_keys',
                hostKeyFile: 'host_$curveName',
                hostKeyAlgorithms: 'ecdsa-sha2-$curveName',
                kexAlgorithms: 'ecdh-sha2-$curveName',
                pubkeyAlgorithms: 'ecdsa-sha2-$curveName',
              ),
            );

            for (final (label, ids) in [
              ('plain-$curveName', SSHKeyPair.fromPem(plain.privatePem)),
              (
                'enc-$curveName',
                SSHKeyPair.fromPem(enc.privatePem, 'nist-secret-$curveName'),
              ),
            ]) {
              String? seenType;
              String? seenFp;
              final client = SSHClient(
                await SSHSocket.connect('127.0.0.1', port),
                username: 'testuser',
                identities: ids,
                onVerifyHostKey: (type, fp) {
                  seenType = type;
                  seenFp = utf8.decode(fp);
                  return true;
                },
              );
              try {
                await client.authenticated;
                expect(seenType, 'ecdsa-sha2-$curveName', reason: label);
                expect(seenFp, expectedHostFp, reason: label);
                final out = utf8.decode(
                  await client.run('echo ok:$label'),
                ).trim();
                expect(out, 'ok:$label', reason: label);
              } finally {
                client.close();
              }
            }
          }
        },
      );
    },
    skip: optedIn
        ? null
        : 'set $_runFlag=1 to run (scripts/ssh-pqc-e2e.sh does)',
  );
}
