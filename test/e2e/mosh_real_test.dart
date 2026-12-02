import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/ssh/direct_socket.dart';
import 'package:server_box/core/ssh/mosh.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/shell_backend.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/src/rust/api/mosh.dart' as mosh_ffi;
import 'package:xterm/ui.dart' show TerminalPredictionOverlay;

import '../helpers/rust_lib_helper.dart';

String? _findExecutable(List<String> candidates) {
  for (final path in candidates) {
    if (File(path).existsSync()) return path;
  }
  return null;
}

Future<int> _pickUnusedPort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

Future<void> _waitForTcpPort(int port, Duration timeout) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    try {
      final sock = await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: const Duration(milliseconds: 200),
      );
      sock.destroy();
      return;
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
  throw TimeoutException('sshd did not start listening on 127.0.0.1:$port');
}

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
  String? reason,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
  fail(reason ?? 'Timed out waiting for condition');
}

/// Real end-to-end tests exercising the complete Mosh pipeline:
/// `genClient` -> `DirectSshSocket` -> `SSHClient` -> `MoshShellBackend` ->
/// real `mosh-server` -> FRB `MoshBridgeSession` (`mosh-rs`) ->
/// `MoshShellSession` -> `TerminalSession` (echo, resize, local prediction
/// overlay, UDP roaming after SSH TCP drop, clean exit, and SSH fallback).
void main() {
  final sshdPath = _findExecutable(['/usr/sbin/sshd', '/usr/bin/sshd']);
  final sshKeygenPath = _findExecutable([
    '/usr/bin/ssh-keygen',
    '/usr/local/bin/ssh-keygen',
  ]);
  final moshServerPath = _findExecutable([
    '/opt/homebrew/bin/mosh-server',
    '/usr/local/bin/mosh-server',
    '/usr/bin/mosh-server',
  ]);
  final user = Platform.environment['USER'] ?? Platform.environment['LOGNAME'];

  final skipReason = (!Platform.isMacOS && !Platform.isLinux)
      ? 'local sshd + mosh-server e2e requires macOS/Linux'
      : sshdPath == null
      ? 'sshd not found'
      : sshKeygenPath == null
      ? 'ssh-keygen not found'
      : moshServerPath == null
      ? 'mosh-server not found'
      : user == null
      ? 'USER not set'
      : null;

  group('Mosh real end-to-end', skip: skipReason, () {
    late Directory tmpDir;
    late Process sshdProc;
    late int sshPort;
    late String clientPrivateKeyPem;

    setUpAll(() async {
      await initRustLibForTest();

      tmpDir = await Directory.systemTemp.createTemp('sbm_mosh_e2e_');
      final hostKey = '${tmpDir.path}/host_ed25519';
      final clientKey = '${tmpDir.path}/client_ed25519';
      final authorizedKeys = '${tmpDir.path}/authorized_keys';
      final pidFile = '${tmpDir.path}/sshd.pid';
      final configFile = '${tmpDir.path}/sshd_config';

      for (final args in [
        ['-q', '-t', 'ed25519', '-N', '', '-f', hostKey],
        ['-q', '-t', 'ed25519', '-N', '', '-f', clientKey],
      ]) {
        final res = await Process.run(sshKeygenPath!, args);
        if (res.exitCode != 0) {
          throw StateError('ssh-keygen failed: ${res.stderr}');
        }
      }

      await File('$clientKey.pub').copy(authorizedKeys);
      clientPrivateKeyPem = await File(clientKey).readAsString();
      sshPort = await _pickUnusedPort();

      await File(configFile).writeAsString('''
Port $sshPort
ListenAddress 127.0.0.1
HostKey $hostKey
AuthorizedKeysFile $authorizedKeys
PidFile $pidFile
StrictModes no
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
UsePAM no
PermitEmptyPasswords no
PrintMotd no
AcceptEnv SBM_MOSH_ENV_TEST
Subsystem sftp internal-sftp
''');

      sshdProc = await Process.start(sshdPath!, ['-D', '-e', '-f', configFile]);
      // Drain stderr so sshd cannot block on pipe buffer.
      sshdProc.stderr.transform(utf8.decoder).listen((_) {});
      await _waitForTcpPort(sshPort, const Duration(seconds: 5));
    });

    tearDownAll(() async {
      sshdProc.kill(ProcessSignal.sigterm);
      await sshdProc.exitCode.timeout(
        const Duration(seconds: 3),
        onTimeout: () {
          sshdProc.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
      if (tmpDir.existsSync()) {
        await tmpDir.delete(recursive: true);
      }
    });

    Future<SSHClient> connectTestSsh(Spi spi) => genClient(
      spi,
      privateKeysByKeyId: {
        SshCredential.keyRefForId('e2e-key'): clientPrivateKeyPem,
      },
      knownHostFingerprints: const {},
      hostCertAuthorities: const [],
      onHostKeyPrompt: (_) async => true,
      onHostKeyAccepted: (_, _) {},
      timeout: const Duration(seconds: 5),
    );

    test(
      'full pipeline: bootstrap, echo, resize, prediction overlay, roaming after TCP drop, clean exit',
      () async {
        final spi = Spi(
          id: 'e2e-mosh',
          name: 'local-mosh',
          envs: const {'SBM_MOSH_ENV_TEST': 'env_pass_ok'},
          ssh: SshCredential(
            ip: '127.0.0.1',
            port: sshPort,
            user: user!,
            keyIds: const ['e2e-key'],
            moshEnabled: true,
            moshServerPath: moshServerPath,
            moshPrediction: MoshPrediction.always,
          ),
        );

        final client = await connectTestSsh(spi);
        expect(client.socket, isA<DirectSshSocket>());
        expect((client.socket as DirectSshSocket).remoteIp, '127.0.0.1');

        final termSession = TerminalSession(source: ServerSource(spi));
        try {
          termSession.adopt(client);
          expect(termSession.backend, isA<MoshShellBackend>());

          final shell = await termSession.openShell();
          expect(shell, isA<MoshShellSession>());
          final mosh = shell! as MoshShellSession;

          final seenNonEmptyOverlays = <TerminalPredictionOverlay>[];
          void overlayListener() {
            final value = termSession.predictionOverlay.value;
            if (!value.isEmpty) {
              seenNonEmptyOverlays.add(value);
            }
          }

          termSession.predictionOverlay.addListener(overlayListener);
          termSession.bindForeground(mosh);

          // 1. Basic command echo and forwarded environment over Mosh UDP.
          termSession.terminal.textInput(
            r'echo MOSH_E2E_ECHO_OK $SBM_MOSH_ENV_TEST'
            '\r',
          );
          await _waitUntil(
            () =>
                termSession.screenText.contains('MOSH_E2E_ECHO_OK env_pass_ok'),
            reason:
                'Expected echoed output and env var in terminal screen; got:\n${termSession.screenText}',
          );

          // 1b. Oversized unacked write (> 1 MiB) propagates sendBufferFull synchronously.
          expect(
            () => mosh.write(List<int>.filled(1024 * 1024 + 1, 0x61)),
            throwsA(
              isA<MoshException>().having(
                (e) => e.type,
                'type',
                MoshErrType.sendBufferFull,
              ),
            ),
          );

          // 2. Local echo prediction overlay fires in `always` mode and settles.
          termSession.terminal.textInput('echo MOSH_PREDICT_TEST');
          await _waitUntil(
            () => seenNonEmptyOverlays.isNotEmpty,
            reason: 'Expected at least one non-empty prediction overlay',
          );
          termSession.terminal.textInput('\r');
          await _waitUntil(
            () => termSession.screenText.contains('MOSH_PREDICT_TEST'),
            reason: 'Expected predicted command output in terminal screen',
          );
          await _waitUntil(
            () => termSession.predictionOverlay.value.isEmpty,
            reason: 'Expected prediction overlay to clear after echo ack',
          );

          // 3. Resize propagation over SSP.
          termSession.terminal.resize(110, 35);
          await Future<void>.delayed(const Duration(milliseconds: 150));
          termSession.terminal.textInput('stty size\r');
          await _waitUntil(
            () => termSession.screenText.contains('35 110'),
            reason:
                'Expected resized dimensions "35 110" in screen; got:\n${termSession.screenText}',
          );

          // 4. UDP roaming survival after bootstrap SSH TCP drops.
          client.close();
          await client.done;
          expect(client.isClosed, isTrue);
          expect(termSession.backend!.isClosed, isFalse);
          await termSession.backend!.ping();

          mosh.rebind();
          termSession.terminal.textInput('echo AFTER_TCP_DROP_AND_REBIND\r');
          await _waitUntil(
            () => termSession.screenText.contains('AFTER_TCP_DROP_AND_REBIND'),
            reason:
                'Mosh session should stay alive after SSH TCP closes and UDP rebinds; got:\n${termSession.screenText}',
          );

          // 5. Clean shell exit must NOT mark Mosh backend as transport-closed
          // (which would otherwise trigger a spurious reconnect dialog).
          termSession.terminal.textInput('exit\r');
          await mosh.done.timeout(const Duration(seconds: 8));
          expect(mosh.closeReason, MoshCloseReason.remoteExit);
          expect(termSession.backend!.isClosed, isFalse);

          termSession.predictionOverlay.removeListener(overlayListener);
        } finally {
          termSession.close();
          client.close();
        }
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );

    test(
      'missing mosh-server reports serverNotFound and bypassMosh falls back to SSH',
      () async {
        final spi = Spi(
          id: 'e2e-mosh-missing',
          name: 'local-mosh-missing',
          ssh: SshCredential(
            ip: '127.0.0.1',
            port: sshPort,
            user: user!,
            keyIds: const ['e2e-key'],
            moshEnabled: true,
            moshServerPath: '/nonexistent/path/mosh-server',
          ),
        );

        final client = await connectTestSsh(spi);
        final termSession = TerminalSession(source: ServerSource(spi));
        try {
          termSession.adopt(client);
          await expectLater(
            termSession.openShell(),
            throwsA(
              isA<MoshException>().having(
                (e) => e.type,
                'type',
                MoshErrType.serverNotFound,
              ),
            ),
          );

          // User clicks "Use SSH": bypass Mosh and reuse the live SSH client.
          termSession.bypassMosh = true;
          termSession.dropBackend(alive: true);
          termSession.adopt(client);
          expect(termSession.backend, isA<SshShellBackend>());

          final sshShell = await termSession.openShell();
          expect(sshShell, isA<SshShellSession>());
          termSession.bindForeground(sshShell!);

          termSession.terminal.textInput('echo SSH_FALLBACK_OK\r');
          await _waitUntil(
            () => termSession.screenText.contains('SSH_FALLBACK_OK'),
            reason: 'Expected plain SSH fallback shell to echo output',
          );
        } finally {
          termSession.close();
          client.close();
        }
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test(
      'UDP handshake timeout fails cleanly within timeout budget',
      () async {
        // Bind a local UDP socket that never replies to simulate a firewalled port.
        final blackhole = await RawDatagramSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        try {
          final sw = Stopwatch()..start();
          await expectLater(
            mosh_ffi.MoshBridgeSession.connect(
              host: '127.0.0.1',
              port: blackhole.port,
              key: '4NeCCgvZFe2RnPgrcU1PQw',
              cols: 80,
              rows: 24,
              predictionMode: mosh_ffi.MoshPredictionMode.adaptive,
              handshakeTimeoutMs: 700,
            ),
            throwsA(
              predicate(
                (e) => e.toString().toLowerCase().contains('timed out'),
                'contains timed out',
              ),
            ),
          );
          sw.stop();
          expect(sw.elapsedMilliseconds, lessThan(4000));
        } finally {
          blackhole.close();
        }
      },
      timeout: const Timeout(Duration(seconds: 15)),
    );

    test(
      'parses buffered MOSH CONNECT even if bootstrap stream stays open past timeout',
      () async {
        // Wrapper that runs the real mosh-server, prints its MOSH CONNECT line,
        // and intentionally holds stdout open past `bootstrapTimeout`.
        final wrapperPath = '${tmpDir.path}/mosh-slow-eof.sh';
        await File(wrapperPath).writeAsString('''#!/bin/sh
"$moshServerPath" "\$@"
sleep 15
''');
        await Process.run('chmod', ['+x', wrapperPath]);

        final spi = Spi(
          id: 'e2e-mosh-slow-eof',
          name: 'local-mosh-slow-eof',
          ssh: SshCredential(
            ip: '127.0.0.1',
            port: sshPort,
            user: user!,
            keyIds: const ['e2e-key'],
            moshEnabled: true,
            moshServerPath: wrapperPath,
          ),
        );

        final client = await connectTestSsh(spi);
        final backend = MoshShellBackend(
          client,
          spi.ssh!,
          bootstrapTimeout: const Duration(milliseconds: 900),
        );
        final termSession = TerminalSession(
          source: ServerSource(spi),
          backend: backend,
        );
        try {
          final shell = await termSession.openShell();
          expect(shell, isA<MoshShellSession>());
          final mosh = shell! as MoshShellSession;
          termSession.bindForeground(mosh);

          termSession.terminal.textInput('echo SLOW_EOF_OK\r');
          await _waitUntil(
            () => termSession.screenText.contains('SLOW_EOF_OK'),
            reason:
                'Expected Mosh session to succeed using buffered MOSH CONNECT despite slow EOF',
          );
          termSession.terminal.textInput('exit\r');
          await mosh.done.timeout(const Duration(seconds: 8));
        } finally {
          termSession.close();
          client.close();
        }
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );
  });
}
