import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:server_box/core/monitor/monitor_login_devices.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_worker.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/frb_generated.dart';

import '../test/helpers/route_fixture.dart';
import '../test/helpers/test_db.dart';

const _controlUrl = String.fromEnvironment('SBM_E2E_TAILSCALE_CONTROL_URL');
const _key = String.fromEnvironment('SBM_E2E_TAILSCALE_AUTH_KEY');
const _peer = String.fromEnvironment('SBM_E2E_TAILSCALE_PEER');
const _monitor = String.fromEnvironment('SBM_E2E_TAILSCALE_MONITOR');
const _fingerprint = String.fromEnvironment('SBM_E2E_TAILSCALE_FINGERPRINT');
const _sshPwd = String.fromEnvironment('SBM_E2E_TAILSCALE_SSH_PWD');
const _marker = 'serverbox-tailscale-e2e';
const _timeout = Duration(seconds: 45);

// Run on a device with --dart-define-from-file pointing to a private JSON
// file containing the settings above. Use a disposable tailnet enrollment
// key and two tailnet-only endpoints: SSH with SFTP on port 2222 (user `e2e`,
// accepting no-auth or `SBM_E2E_TAILSCALE_SSH_PWD`) and Monitor HTTP with the
// test marker as its file root on port 3770.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  testWidgets(
    'userspace Tailscale SSH, file transfer worker and Monitor HTTP',
    (tester) async {
      await tester.runAsync(_verifyAppPaths);
    },
    skip: _peer.isEmpty && _key.isEmpty,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

const _accountId = 'tailscale-e2e';

Future<void> _verifyAppPaths() async {
  expect(_key, isNotEmpty);
  expect(_peer, isNotEmpty);
  expect(_monitor, isNotEmpty);
  expect(_fingerprint, startsWith('SHA256:'));

  final temp = await Directory.systemTemp.createTemp('tailscale-app-paths-');
  addTearDown(() => temp.delete(recursive: true));
  final oldManager = TailscaleManager.shared;
  final manager = TailscaleManager(stateRootResolver: () async => temp.path);
  TailscaleManager.shared = manager;
  addTearDown(() async {
    await manager.disconnect(_accountId);
    TailscaleManager.shared = oldManager;
  });

  await openTestDb();
  addTearDown(closeTestDb);
  await RustLib.init();
  final account = TailscaleAccount(
    id: _accountId,
    name: 'Tailnet test account',
    controlUrl: _controlUrl,
    hostname: 'serverbox-paths-${Platform.operatingSystem}',
    authMode: TailscaleAuthMode.authKey,
    authKey: _key,
    ephemeral: true,
  );
  Stores.tailscaleAccount.write(account);
  final vpnInterfaces = await _vpnInterfaces();
  await _expectTailnetUnavailableToSystemSockets();
  await manager.ensureRunning(account, timeout: _timeout);
  expect(manager.stateOf(account.id).isRunning, isTrue);

  Stores.server.saveLegacy(
    LegacySpiData(
      base: const Spi(
        id: 'tailscale-e2e-peer',
        name: 'Tailnet test server',
      ),
      ssh: SshCredential(
        ip: _peer,
        port: 2222,
        user: 'e2e',
        pwd: _sshPwd.isEmpty ? null : _sshPwd,
        tailscaleAccountId: account.id,
      ),
    ),
  );
  final spi = Stores.server.fetchOne('tailscale-e2e-peer')!;
  final keyring = {
    hostKeyStorageKeyForNode(
      SpiRouteQuery.primarySshNodeOf(spi)!.id,
      'ssh-ed25519',
    ): _fingerprint,
  };
  // Read by the transfer below, which snapshots the stored host keys.
  Stores.setting.sshKnownHostFingerprints.putSync(keyring);
  final ssh = (await RouteDialService.dialSsh(
    spi,
    privateKeysByKeyId: const {},
    knownHostFingerprints: keyring,
    hostCertAuthorities: const [],
    timeout: _timeout,
  )).client;
  try {
    final output = await ssh.run('echo $_marker').timeout(_timeout);
    expect(String.fromCharCodes(output).trim(), _marker);
  } finally {
    ssh.close();
  }

  final source = File('${temp.path}/upload.txt');
  final destination = File('${temp.path}/download.txt');
  await source.writeAsString(_marker);
  final creds = SshTransferCreds.forServer(spi);
  await creds.unlockKeys();
  final runId = DateTime.now().microsecondsSinceEpoch;
  final remote = SshFileRef(
    creds: creds,
    path: '/${account.hostname}-$runId-transfer.txt',
  );
  await _transfer(LocalFileRef(source.path), remote);
  await _transfer(remote, LocalFileRef(destination.path));
  expect(await destination.readAsString(), _marker);

  await _expectTailnetUnavailableToSystemSockets();
  expect(await _vpnInterfaces(), unorderedEquals(vpnInterfaces));

  final oldDeviceStore = MonitorLoginDevices.store;
  MonitorLoginDevices.store = MemoryDeviceTokenStore();
  MonitorLoginDevices.resetForTest();
  addTearDown(() {
    MonitorLoginDevices.store = oldDeviceStore;
    MonitorLoginDevices.resetForTest();
  });
  const tailnet = TailscaleNode(id: 'tailscale-e2e-hop', accountId: _accountId);
  Stores.node.write(tailnet);
  final agent = seedMonitorServer(
    id: 'tailscale-e2e-agent',
    name: 'Tailnet test agent',
    url: 'http://$_monitor:3770',
    allowInsecure: true,
    via: tailnet.id,
  );
  addTearDown(RouteDialService.resetPoolsForTesting);
  final lease = await RouteDialService.acquireMonitor(agent, timeout: _timeout);
  try {
    expect(await lease.client.fsRoots().timeout(_timeout), ['/$_marker']);
  } finally {
    lease.release();
  }

  expect(await _vpnInterfaces(), unorderedEquals(vpnInterfaces));
  await manager.disconnect(account.id);
  expect(await _vpnInterfaces(), unorderedEquals(vpnInterfaces));
}

Future<List<String>> _vpnInterfaces() async {
  final vpnName = RegExp(r'^(utun|tun|tap|ipsec|ppp|wg)\d');
  return (await NetworkInterface.list(includeLinkLocal: true))
      .map((interface) => interface.name)
      .where(vpnName.hasMatch)
      .toList();
}

Future<void> _expectTailnetUnavailableToSystemSockets() async {
  for (final (host, port) in [(_peer, 2222), (_monitor, 3770)]) {
    await expectLater(
      Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 2),
      ).then((socket) => socket.destroy()),
      throwsA(isA<SocketException>()),
      reason: 'The tailnet endpoint must require the in-app Tailscale route',
    );
  }
}

Future<void> _transfer(FileRef source, FileRef destination) async {
  final completed = Completer<void>();
  final worker = FileTransferWorker(
    job: FileTransfer(from: source, to: destination),
    onAside: (_) => true,
    onNotify: (event) {
      if (completed.isCompleted) return;
      if (event == FileTransferStage.finished) {
        completed.complete();
      } else if (event is Exception || event is Error) {
        completed.completeError(event);
      }
    },
  );
  try {
    await worker.init();
    await completed.future.timeout(_timeout);
  } finally {
    worker.dispose();
  }
}
