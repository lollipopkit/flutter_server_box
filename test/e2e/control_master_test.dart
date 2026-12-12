import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

import '../helpers/route_fixture.dart';
import '../helpers/rust_lib_helper.dart';
import '../helpers/test_db.dart';

/// A server reached through a jump whose OpenSSH master carries it.
///
/// Opt-in, against real hosts: a jump at `SBM_E2E_MUX_JUMP` (`host:port`)
/// with an OpenSSH master running for `SBM_E2E_MUX_USER` at
/// `SBM_E2E_MUX_CONTROL_PATH` (a `ControlPath`, `%C` included), started with
/// `ssh -o ControlMaster=yes -o ControlPath=… -fN`; a target at
/// `SBM_E2E_MUX_TARGET` that only the jump can reach, whose `hostname` is that
/// name, authorising a key in the agent at `SBM_E2E_MUX_AGENT`.
///
/// The jump is given no credentials: only its master can carry the target.
void main() {
  final env = Platform.environment;
  final jumpAt = env['SBM_E2E_MUX_JUMP'];
  final user = env['SBM_E2E_MUX_USER'];
  final controlPath = env['SBM_E2E_MUX_CONTROL_PATH'];
  final targetHost = env['SBM_E2E_MUX_TARGET'];
  final agent = env['SBM_E2E_MUX_AGENT'];
  final missing = [jumpAt, user, controlPath, targetHost, agent].contains(null);

  group('through an OpenSSH master', skip: missing ? 'no e2e hosts' : null, () {
    setUpAll(initRustLibForTest);
    setUp(openTestDb);
    tearDown(() async {
      await RouteDialService.resetPoolsForTesting();
      await closeTestDb();
    });

    Spi targetVia(String path) {
      final at = Uri.parse('ssh://$jumpAt');
      final jump = seedSshServer(
        name: 'jump',
        id: 'jump',
        host: at.host,
        port: at.port,
        user: user!,
        controlPath: path,
      );
      return seedSshServer(
        name: 'target',
        id: 'target',
        host: targetHost!,
        user: user,
        identityAgent: agent,
        via: jump.routes.first.nodeId,
      );
    }

    Future<String> hostnameOf(Spi target) async {
      final client = await genClient(
        target,
        knownHostFingerprints: const {},
        onHostKeyPrompt: (_) async => true,
        onHostKeyAccepted: (_, _) {},
      );
      try {
        return utf8.decode(await client.run('hostname')).trim();
      } finally {
        client.close();
      }
    }

    test('the master opens the stream; the jump needs no session', () async {
      expect(await hostnameOf(targetVia(controlPath!)), targetHost);
    });

    test('streams side by side', () async {
      final t = targetVia(controlPath!);
      expect(
        await Future.wait([hostnameOf(t), hostnameOf(t)]),
        [targetHost, targetHost],
      );
    });

    test('no master there: the jump is connected to as usual', () async {
      // Which, with no credentials for it, cannot succeed.
      await expectLater(
        hostnameOf(targetVia('$controlPath-none')),
        throwsA(anything),
      );
    });
  });
}
