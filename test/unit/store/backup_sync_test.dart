import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmStores;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/sync/category.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/data/model/app/bak/backup.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_records.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/sync_key.dart';

/// A full `bakSync.sync` cycle against a remote holding [remote], which is
/// where #1562 lived: `fromFile` used to run inside `compute`, so the
/// "Sync app settings" pref read there answered its default and every synced
/// setting was dropped before the merge, with no error anywhere.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File remote;

  /// The remote's `identity.age`.
  late MemoryKeyFile keyFile;

  /// The backup as the sync writes it, sealed to the remote's key.
  Future<String> write(String name) async => BackupArchive.backup(name, SealToKey(await keyOf(keyFile)));

  /// [remote] opened as a device holding the key does.
  Future<BackupV2> uploaded() async =>
      BackupV2.fromPlainBytes(await (await keyOf(keyFile)).open(sealed: await remote.readAsBytes()));

  setUpAll(() async {
    l10n = AppLocalizationsEn();
    tempDir = await Directory.systemTemp.createTemp('sbm-backup-sync-');
    Paths.doc = tempDir.path;
    Paths.bakName = Miscs.bakFileName;
    Paths.bak = tempDir.path.joinPath(Miscs.bakFileName);
    remote = File(tempDir.path.joinPath('remote.json'));
    SharedPreferences.setMockInitialValues({});
    await PrefStore.shared.init();
  });

  tearDownAll(() async => tempDir.delete(recursive: true));

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({
      SecureStoreProps.bakPwd.key: 'remote-password',
    });
    SecureProp.resetRateLimits();
    // The mock keeps one map whatever the store's options: one store here.
    SecureProp.legacyApart = false;
    keyFile = MemoryKeyFile();
    BakSyncer.keyForTest = (_) => keyOf(keyFile);
    SqliteDb.openInMemory();
    await Stores.init();
    for (final c in SyncCategory.values) {
      await c.pref.set(true);
    }
  });

  tearDown(() async {
    BakSyncer.keyForTest = null;
    SecureProp.legacyApart = null;
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    await PrefProps.syncAppSettings.set(false);
    await getIt.reset();
    await SqliteDb.close();
  });

  /// Replaces this device's data with an empty one, as a second device that
  /// has never been edited.
  Future<void> becomeAnotherDevice() async {
    await getIt.reset();
    await SqliteDb.close();
    SqliteDb.openInMemory();
    await Stores.init();
  }

  test('a synced setting from another device is applied', () async {
    Stores.setting.timeout.put(17);
    final written = await write('remote.json');
    expect(written, remote.path);
    await becomeAnotherDevice();
    expect(Stores.setting.timeout.fetch(), 5);

    final rs = _FileRemote(remote);
    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(Stores.setting.timeout.fetch(), 17);
    expect(rs.uploads, 1);
    expect(
      (await uploaded()).settings['timeOut'],
      17,
      reason: 'the upload must carry the settings it merged',
    );
  });

  test("a password that does not open the remote's key syncs nothing, said in words", () async {
    Stores.setting.timeout.put(17);
    await write('remote.json');
    await becomeAnotherDevice();
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    await SecureStoreProps.bakPwd.write('another-password');
    final rs = _FileRemote(remote);

    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(bakSync.lastFailure.value, isA<SyncPasswordMismatch>());
    expect(syncFailureText(bakSync.lastFailure.value!), AppLocalizationsEn().syncPasswordMismatch);
    expect(rs.downloads, 0);
    expect(rs.uploads, 0);

    await SecureStoreProps.bakPwd.write('remote-password');
    await SyncKeyring.recheck();
    await bakSync.sync(throttleMilli: 0, rs: rs);
    expect(bakSync.lastFailure.value, isNull);
    expect(Stores.setting.timeout.fetch(), 17);
  });

  test('a password changed here seals the key again; the backup stays sealed to it', () async {
    Stores.setting.timeout.put(17);
    await write('remote.json');
    final rs = _FileRemote(remote);
    await bakSync.sync(throttleMilli: 0, rs: rs);

    // As the backup page does.
    await SyncKeyring.passwordChanged('remote-password');
    await SecureStoreProps.bakPwd.write('changed-here');
    await SyncKeyring.recheck();
    Stores.setting.timeout.put(18);

    await bakSync.sync(throttleMilli: 0, rs: rs);
    expect(bakSync.lastFailure.value, isNull);
    expect((await uploaded()).settings['timeOut'], 18);
    expect(SyncKeyring.sealedToKey(await remote.readAsBytes()), isTrue);
    await expectLater(AgeCryptor.decrypt(keyFile.body!, 'remote-password'), throwsA(isA<WrongPasswordException>()));
    expect(await AgeCryptor.decrypt(keyFile.body!, 'changed-here'), isNotEmpty);

    // Another device still on the one before syncs nothing.
    await becomeAnotherDevice();
    SyncKeyring.resetForTest();
    SyncKeyring.init(label: 'ServerBox sync key');
    await SecureStoreProps.bakPwd.write('remote-password');
    await bakSync.sync(throttleMilli: 0, rs: rs);
    expect(bakSync.lastFailure.value, isA<SyncPasswordMismatch>());
  });

  test('a synced setting is not applied with the switch off', () async {
    Stores.setting.timeout.put(17);
    await write('remote.json');
    await becomeAnotherDevice();
    await PrefProps.syncAppSettings.set(false);

    await bakSync.sync(throttleMilli: 0, rs: _FileRemote(remote));

    expect(Stores.setting.timeout.fetch(), 5);
  });

  test('a device that leaves the settings out carries them on', () async {
    Stores.setting.timeout.put(17);
    await write('remote.json');
    await becomeAnotherDevice();
    await PrefProps.syncAppSettings.set(false);
    // Something of its own to send.
    Stores.snippet.put(const Snippet(id: 'sn1', name: 'df', script: 'df -h'));

    final rs = _FileRemote(remote);
    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(rs.uploads, 1);
    final carried = await uploaded();
    expect(carried.settings['timeOut'], 17);
    expect(carried.snippets, contains('sn1'));
    expect(Stores.setting.timeout.fetch(), 5);
  });

  test("the Agent's settings sync, by their own switch", () async {
    LlmStores.tool.enabled.put(false);
    LlmStores.memory.write('MEMORY.md', 'note');
    await write('remote.json');

    await becomeAnotherDevice();
    await SyncCategory.ai.pref.set(false);
    Stores.snippet.put(const Snippet(id: 'sn1', name: 'df', script: 'df -h'));
    await bakSync.sync(throttleMilli: 0, rs: _FileRemote(remote));
    expect(LlmStores.tool.enabled.fetch(), isTrue, reason: 'switched off here');
    expect(((await uploaded()).stores['tool'] as Map?)?['enabled'], isFalse, reason: 'carried on');

    await SyncCategory.ai.pref.set(true);
    await bakSync.sync(throttleMilli: 0, rs: _FileRemote(remote));
    expect(LlmStores.tool.enabled.fetch(), isFalse);
    expect(LlmStores.memory.read('MEMORY.md'), 'note');
  });

  test('every backup is sealed; a legacy plain export keeps the local authKey', () async {
    Stores.sudoPassword.set('s1', 'pw');
    final liftedProxy = LegacySpi.liftProxy(
      const SshProxy(
        id: 'p-bak-auth',
        name: 'bak-auth',
        type: SshProxyType.socks5,
        host: 'proxy.example.com',
        port: 1080,
        user: 'alice',
        pwd: 'proxy-secret',
      ),
    );
    if (liftedProxy.credential case final cred?) Stores.credential.put(cred);
    Stores.node.put(liftedProxy.node);
    Stores.tailscaleAccount.put(
      const TailscaleAccount(
        id: 'ts-bak-auth',
        name: 'corp-tailnet',
        controlUrl: 'https://headscale.example.com',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-secret-123',
      ),
    );
    final tsNode = LegacySpi.liftTailscaleAccount(
      accountId: 'ts-bak-auth',
      name: 'corp-tailnet',
    );
    Stores.node.put(tsNode);
    seedDualServer(
      id: 's-bak-proxy',
      name: 'bak-proxy-srv',
      host: '10.0.0.2',
      sshVia: 'p-bak-auth',
      monitorUrl: 'https://100.64.0.9:3770',
      monitorVia: tsNode.id,
    );
    expect(() => SealWithPassword(''), throwsArgumentError);

    final sealed = await BackupArchive.backup('sealed.age', SealWithPassword('remote-password'));
    expect(await File(sealed).readAsString(), isNot(contains('proxy-secret')));
    final opened = await BackupV2.open(await File(sealed).readAsBytes(), 'remote-password');
    final synced = await write('synced.age');
    final key = await keyOf(keyFile);
    final fromSync = BackupV2.fromPlainBytes(await key.open(sealed: await File(synced).readAsBytes()));
    expect((fromSync.stores[Stores.sudoPassword.name] as Map?)?['s1'], 'pw');
    expect((opened.stores[Stores.sudoPassword.name] as Map?)?['s1'], 'pw');
    final proxyCredId = RouteIds.proxyCredential('p-bak-auth');
    final sealedProxyNode = opened.nodes['p-bak-auth'] as Map<String, dynamic>;
    final sealedProxyCred =
        opened.credentials[proxyCredId] as Map<String, dynamic>;
    expect(sealedProxyNode['host'], 'proxy.example.com');
    expect(sealedProxyCred['user'], 'alice');
    expect(sealedProxyCred['pwd'], 'proxy-secret');
    final sealedTs =
        opened.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(sealedTs['authKey'], 'tskey-auth-secret-123');
    final syncedProxyCred =
        fromSync.credentials[proxyCredId] as Map<String, dynamic>;
    expect(syncedProxyCred['user'], 'alice');
    expect(syncedProxyCred['pwd'], 'proxy-secret');
    final syncedTs =
        fromSync.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(syncedTs['authKey'], 'tskey-auth-secret-123');

    // What builds before this one exported without a password: no secrets.
    // TODO: remove with the legacy plain export restore.
    final unencrypted = opened.copyWith(
      stores: {...opened.stores}..remove(Stores.sudoPassword.name),
      credentials: {
        for (final entry in opened.credentials.entries)
          if (entry.key == proxyCredId)
            entry.key: {...sealedProxyCred}
              ..remove('user')
              ..remove('pwd')
          else
            entry.key: entry.value,
      },
      tailscaleAccounts: {'ts-bak-auth': {...sealedTs}..remove('authKey')},
    );
    final plainTs = unencrypted.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;

    // Restoring a legacy plain backup over an existing local
    // account must preserve the saved local authKey for the same control server
    // even when `force: true` or the backup has a newer timestamp.
    await unencrypted.merge(force: true);
    final afterForcedPlain = Stores.tailscaleAccount.fetchOne('ts-bak-auth')!;
    expect(afterForcedPlain.authKey, 'tskey-auth-secret-123');

    // A non-forced newer plain backup also preserves the saved local authKey.
    final newerPlain = unencrypted.copyWith(
      tailscaleAccounts: {
        ...unencrypted.tailscaleAccounts,
        StoreDefaults.defaultLastUpdateTsKey: {
          'ts-bak-auth': DateTime.now().millisecondsSinceEpoch + 60000,
        },
      },
    );
    await newerPlain.merge(force: false);
    expect(
      Stores.tailscaleAccount.fetchOne('ts-bak-auth')!.authKey,
      'tskey-auth-secret-123',
    );

    // Switching to a different control server in a plain backup does NOT carry
    // over the old control server's authKey.
    final switchedControl = unencrypted.copyWith(
      tailscaleAccounts: {
        ...unencrypted.tailscaleAccounts,
        'ts-bak-auth': {
          ...plainTs,
          'controlUrl': 'https://other.headscale.example',
        },
      },
    );
    await switchedControl.merge(force: true);
    expect(Stores.tailscaleAccount.fetchOne('ts-bak-auth')!.authKey, isNull);
  });

  test('Tailscale accounts and linked server routes sync across devices', () async {
    Stores.tailscaleAccount.put(
      const TailscaleAccount(
        id: 'ts-sync-1',
        name: 'work-tailnet',
        controlUrl: 'https://hs.work.example',
        hostname: 'serverbox-work',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-work',
        ephemeral: true,
      ),
    );
    final tsNode = LegacySpi.liftTailscaleAccount(
      accountId: 'ts-sync-1',
      name: 'work-tailnet',
    );
    Stores.node.put(tsNode);
    seedDualServer(
      id: 'srv-ts-1',
      name: 'work-box',
      host: '100.64.0.10',
      sshPwd: 'pw',
      sshVia: tsNode.id,
      monitorUrl: 'https://100.64.0.10:3770',
      monitorVia: tsNode.id,
    );
    await write('remote.json');
    await becomeAnotherDevice();

    await bakSync.sync(throttleMilli: 0, rs: _FileRemote(remote));

    final restoredAccount = Stores.tailscaleAccount.fetchOne('ts-sync-1');
    expect(restoredAccount, isNotNull);
    expect(restoredAccount!.name, 'work-tailnet');
    expect(restoredAccount.controlUrl, 'https://hs.work.example');
    expect(restoredAccount.hostname, 'serverbox-work');
    expect(restoredAccount.authKey, 'tskey-auth-work');
    expect(restoredAccount.ephemeral, isTrue);

    final restoredServer = Stores.server.fetchOneRaw('srv-ts-1');
    expect(restoredServer, isNotNull);
    final restoredSshNode = SpiRouteQuery.primarySshNodeOf(restoredServer!);
    expect(
      (Stores.node.fetchOne(restoredSshNode!.via!) as TailscaleNode?)?.accountId,
      'ts-sync-1',
    );
    final restoredMonNode =
        SpiRouteQuery.enabledMonitorNodesOf(restoredServer).single;
    expect(
      (Stores.node.fetchOne(restoredMonNode.via!) as TailscaleNode?)?.accountId,
      'ts-sync-1',
    );
  });

  test('BackupV2 restore resolves Tailscale name collisions and unencrypted stripped authKeys', () async {
    Stores.tailscaleAccount.put(
      const TailscaleAccount(id: 'ts-local-1', name: 'shared-net'),
    );
    final futureTs = DateTime.now().millisecondsSinceEpoch + 10000;
    const collidingAuthKeyWithoutSecret = TailscaleAccount(
      id: 'ts-bak-new',
      name: 'shared-net',
      authMode: TailscaleAuthMode.authKey,
    );
    const linkedSrv = LegacySpiData(
      base: Spi(id: 'srv-bak-ts', name: 'bak-ts-box'),
      ssh: SshCredential(ip: '100.64.0.20', tailscaleAccountId: 'ts-bak-new'),
      monitorHttp: MonitorHttpCredential(
        addr: 'https://100.64.0.20:3770',
        tailscaleAccountId: 'ts-bak-new',
      ),
    );

    await BackupV2(
      version: BackupV2.formatVer,
      date: futureTs,
      spis: {
        'srv-bak-ts': jsonDecode(jsonEncode(linkedSrv.toJson())),
        StoreDefaults.defaultLastUpdateTsKey: {'srv-bak-ts': futureTs},
      },
      snippets: const {},
      keys: const {},
      container: const {},
      history: const {},
      settings: const {},
      tailscaleAccounts: {
        'ts-bak-new': jsonDecode(jsonEncode(collidingAuthKeyWithoutSecret.toJson())),
        StoreDefaults.defaultLastUpdateTsKey: {'ts-bak-new': futureTs},
      },
    ).merge(force: false);

    final local = Stores.tailscaleAccount.fetchOne('ts-local-1');
    final restored = Stores.tailscaleAccount.fetchOne('ts-bak-new');
    expect(local?.name, 'shared-net');
    expect(restored, isNotNull);
    expect(restored!.name, isNot(equals('shared-net')));
    expect(restored.authMode, TailscaleAuthMode.authKey);
    expect(restored.authKey, isNull);

    final server = Stores.server.fetchOneRaw('srv-bak-ts');
    expect(server, isNotNull);
    final sshNode = SpiRouteQuery.primarySshNodeOf(server!);
    expect(
      (Stores.node.fetchOne(sshNode!.via!) as TailscaleNode?)?.accountId,
      'ts-bak-new',
    );
    final monNode = SpiRouteQuery.enabledMonitorNodesOf(server).single;
    expect(
      (Stores.node.fetchOne(monNode.via!) as TailscaleNode?)?.accountId,
      'ts-bak-new',
    );
  });

  test('EntityRecords retains Tailscale links across alias delete and resolves pending/aliased ops', () {
    SqliteDb.instance.execute('PRAGMA foreign_keys = ON;');
    Map<String, Object?> legacyServerDoc(LegacySpiData data) => {
      'spi': jsonDecode(jsonEncode(data.toJson())),
      'container': const <String, Object?>{},
      'pve': null,
    };

    String? sshTailscaleAccountOf(String serverId) {
      final spi = Stores.server.fetchOneRaw(serverId);
      final via = spi == null ? null : SpiRouteQuery.primarySshNodeOf(spi)?.via;
      if (via == null) return null;
      final node = Stores.node.fetchOne(via);
      if (node is! TailscaleNode) return null;
      return Stores.tailscaleAccount.fetchOne(node.accountId)?.id;
    }

    String? monitorTailscaleAccountOf(String serverId) {
      final spi = Stores.server.fetchOneRaw(serverId);
      final via = spi == null
          ? null
          : SpiRouteQuery.enabledMonitorNodesOf(spi).firstOrNull?.via;
      if (via == null) return null;
      final node = Stores.node.fetchOne(via);
      if (node is! TailscaleNode) return null;
      return Stores.tailscaleAccount.fetchOne(node.accountId)?.id;
    }

    const canon = TailscaleAccount(
      id: 'ts-canon-keep',
      name: 'canon-ts',
      hostname: 'phone-a',
    );
    Stores.tailscaleAccount.put(canon);
    SqliteDb.instance.execute(
      'INSERT INTO sync_state (k, v) VALUES (?, ?);',
      ['alias:tailscale_account:ts-alias-del', 'ts-canon-keep'],
    );
    Stores.server.saveLegacy(
      const LegacySpiData(
        base: Spi(id: 's-ts-keep', name: 'ts-keep'),
        ssh: SshCredential(ip: '100.64.0.11', tailscaleAccountId: 'ts-canon-keep'),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.11:3770',
          tailscaleAccountId: 'ts-canon-keep',
        ),
      ),
    );

    final opBaseMs = SyncClock.now() + 10000;
    String opH(int offset) =>
        syncStampOf(ms: BigInt.from(opBaseMs + offset), device: BigInt.one);

    const sAliasedRef = LegacySpiData(
      base: Spi(id: 's-ts-aliased', name: 'ts-aliased'),
      ssh: SshCredential(ip: '100.64.0.12', tailscaleAccountId: 'ts-alias-del'),
      monitorHttp: MonitorHttpCredential(
        addr: 'https://100.64.0.12:3770',
        tailscaleAccountId: 'ts-pending-future',
      ),
    );
    final updatedCanon = canon.copyWith(hostname: () => 'phone-b');
    final touched = EntityRecords.instance.write([
      (c: 'tailscale_account', id: 'ts-alias-del', h: opH(1), d: null),
      (c: 'tailscale_account', id: updatedCanon.id, h: opH(2), d: updatedCanon.toJson()),
      (c: 'server', id: sAliasedRef.base.id, h: opH(3), d: legacyServerDoc(sAliasedRef)),
    ]);

    expect(touched, contains('server'));
    expect(sshTailscaleAccountOf('s-ts-keep'), 'ts-canon-keep');
    expect(monitorTailscaleAccountOf('s-ts-keep'), 'ts-canon-keep');
    expect(sshTailscaleAccountOf('s-ts-aliased'), 'ts-canon-keep');
    expect(monitorTailscaleAccountOf('s-ts-aliased'), isNull);
    expect(
      Stores.server.pendingMonitorTailscaleIdOf('s-ts-aliased'),
      'ts-pending-future',
    );

    const futureAcc = TailscaleAccount(id: 'ts-pending-future', name: 'later-ts');
    EntityRecords.instance.write([
      (c: 'tailscale_account', id: futureAcc.id, h: opH(4), d: futureAcc.toJson()),
    ]);
    expect(monitorTailscaleAccountOf('s-ts-aliased'), 'ts-pending-future');
    expect(Stores.server.pendingMonitorTailscaleIdOf('s-ts-aliased'), isNull);

    EntityRecords.instance.write([
      (c: 'tailscale_account', id: 'ts-canon-keep', h: opH(5), d: null),
    ]);
    expect(sshTailscaleAccountOf('s-ts-keep'), isNull);
    expect(monitorTailscaleAccountOf('s-ts-keep'), isNull);
  });

  test('BackupV2 export seals every password and secret', () async {
    const sshPwd = 'ssh-super-secret';
    const monitorPwd = 'monitor-super-secret';
    const wolPwd = 'AA:BB:CC:DD:EE:FF';
    const pvePwd = 'pve-pass-secret';
    const pveTokenSecret = 'pve-token-secret-xyz';
    const bmcPwd = 'bmc-super-secret';
    const rdpPwd = 'rdp-super-secret';

    seedDualServer(
      id: 'srv-secrets',
      name: 'secrets-box',
      host: '10.0.0.10',
      user: 'root',
      sshPwd: sshPwd,
      monitorUrl: 'https://10.0.0.10:3770',
      monitorPwd: monitorPwd,
      wolCfg: const WakeOnLanCfg(
        mac: '00:11:22:33:44:55',
        ip: '10.0.0.255',
        pwd: wolPwd,
      ),
    );
    Stores.pve.put(
      'srv-secrets',
      const PveConfig(
        addr: 'https://127.0.0.1:8006',
        auth: PveAuth.token,
        pwd: pvePwd,
        tokenId: 'root@pam!sb',
        tokenSecret: pveTokenSecret,
      ),
    );
    Stores.bmcCredential.put(
      const BmcCredential(
        id: 'bmc-cred-1',
        name: 'rack-bmc',
        user: 'admin',
        pwd: bmcPwd,
      ),
    );
    Stores.remoteDesktop.put(
      const RemoteDesktopProfile(
        id: 'rdp-1',
        name: 'win-box',
        protocol: RemoteDesktopProtocol.rdp,
        host: '10.0.0.20',
        port: 3389,
        username: 'admin',
        password: rdpPwd,
      ),
    );

    final sealedPath = await BackupArchive.backup('sealed-all-secrets.age', SealWithPassword('export-pass'));
    final sealedRaw = await File(sealedPath).readAsString();
    final opened = await BackupV2.open(
      await File(sealedPath).readAsBytes(),
      'export-pass',
    );
    final openedJson = opened.toJsonString();
    for (final secret in [sshPwd, monitorPwd, wolPwd, pvePwd, pveTokenSecret, bmcPwd, rdpPwd]) {
      expect(sealedRaw, isNot(contains(secret)));
    }
    for (final secret in [
      sshPwd,
      monitorPwd,
      wolPwd,
      pvePwd,
      pveTokenSecret,
      bmcPwd,
      rdpPwd,
    ]) {
      expect(openedJson, contains(secret));
    }
  });

  test('BackupV2 restore does not treat a direct server literally named host "tailcat" as Tailcat', () async {
    const addr =
        'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';
    Stores.server.saveLegacy(
      const LegacySpiData(
        base: Spi(id: 'srv-literal-host', name: 'literal-host'),
        ssh: SshCredential(ip: '', tailcatAddress: addr),
      ),
    );

    // Incoming backup explicitly changes the server to a direct host literally
    // named "tailcat": restore must keep ip="tailcat" and must NOT inject the
    // old local Tailcat address.
    final rawIncoming = BackupV2(
      version: BackupV2.formatVer,
      date: DateTime.now().millisecondsSinceEpoch,
      spis: {
        'srv-literal-host': const LegacySpiData(
          base: Spi(id: 'srv-literal-host', name: 'literal-host'),
          ssh: SshCredential(ip: 'tailcat', port: 22, user: 'root'),
        ).toJson(),
      },
      snippets: const {},
      keys: const {},
      container: const {},
      history: const {},
      settings: const {},
    );
    final incoming = BackupV2.fromJsonString(rawIncoming.toJsonString());
    await incoming.restoreStores(force: true);

    final restored = Stores.server.fetchOneRaw('srv-literal-host')!;
    final sshNode = SpiRouteQuery.primarySshNodeOf(restored)!;
    expect(sshNode.host, 'tailcat');
    expect(sshNode.via, isNull);
    expect(Stores.node.fetch().whereType<TailcatNode>(), isEmpty);
  });

  test('a sync nobody waits for handles its own network failure', () async {
    // What every edit starts. The remote not answering used to reach the
    // zone as an uncaught error (SERVERBOX-8B).
    Stores.setting.timeout.put(17);
    if (remote.existsSync()) remote.deleteSync();
    final uncaught = <Object>[];
    final rs = _FileRemote(
      remote,
      uploadError: const SocketException('Connection refused'),
    );
    // The assertions stay outside: a failure inside the guarded zone goes to
    // its handler, and the zone's future then never completes.
    await runZonedGuarded(() async {
      // No delay or throttle: what is asked is where the failure goes, not
      // when it comes.
      bakSync.syncSoon(rs: rs, milliDelay: 0, throttleMilli: 0);
      // However long a slow runner takes to write the backup — polled rather
      // than one fixed wait, which a CI runner overran.
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      while (rs.uploads == 0 && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      // And a moment for the failure to reach whatever handles it.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }, (e, _) => uncaught.add(e));

    expect(rs.uploads, 1, reason: 'the upload was attempted and failed');
    expect(uncaught, isEmpty);
  });

  test('without a backup password nothing is attempted', () async {
    // Syncs start on every edit and nobody awaits them, so a missing
    // password used to surface as an unhandled error per edit.
    FlutterSecureStorage.setMockInitialValues({});
    Stores.setting.timeout.put(17);
    await remote.writeAsString('not read');
    final rs = _FileRemote(remote);

    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(rs.downloads, 0);
    expect(rs.uploads, 0);
  });

  test('a sync asked for while paused opens no key', () async {
    // A reset wipes the remote's key under `runPaused`; an edit's sync
    // making it again meanwhile raced the wipe.
    var keyAsked = 0;
    BakSyncer.keyForTest = (_) {
      keyAsked++;
      return keyOf(keyFile);
    };
    final rs = _FileRemote(remote);
    await bakSync.runPaused(() => bakSync.sync(throttleMilli: 0, rs: rs));

    expect(keyAsked, 0);
    expect(rs.downloads, 0);
    expect(rs.uploads, 0);
  });

  test("a sync with another remote than the configured one opens that remote's key", () async {
    // Switching destinations syncs with the new one before it is configured.
    Stores.setting.timeout.put(17);
    await write('remote.json');
    await becomeAnotherDevice();
    SyncRemotes.setWebdav(url: 'https://dav.example.com/', user: 'u', pwd: 'p');
    await PrefProps.webdavSync.set(true);
    addTearDown(() => PrefProps.webdavSync.set(false));
    expect(bakSync.remoteStorage, isNotNull);
    final rs = _FileRemote(remote);
    final asked = <RemoteStorage<Object?>>[];
    BakSyncer.keyForTest = (r) {
      asked.add(r);
      return keyOf(keyFile);
    };

    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(Stores.setting.timeout.fetch(), 17);
    expect(asked, isNotEmpty);
    expect(asked, everyElement(same(rs)));
  });

  test('a remote from a newer build is recorded and not uploaded over', () async {
    await remote.writeAsString(
      '{"version": ${BackupV2.formatVer + 1}, "date": 0}',
    );
    final rs = _FileRemote(remote);

    await bakSync.sync(throttleMilli: 0, rs: rs);

    expect(BakSyncer.remoteTooNew.value, isNotNull);
    expect(rs.uploads, 0);
  });

  test('V1 restore suppresses local edit notifications on automatic sync pull', () async {
    var serverChanges = 0;
    var editNotifications = 0;
    final changeSub = Stores.server.watch().listen((_) => serverChanges++);
    final editSubs = BakSyncer.watchEdits(() => editNotifications++);
    addTearDown(() async {
      await changeSub.cancel();
      for (final sub in editSubs) {
        await sub.cancel();
      }
    });

    final backup = BackupV1(
      version: 1,
      date: '2026-12-05',
      spis: const [
        LegacySpiData(
          base: Spi(id: 'v1-srv', name: 'v1-srv'),
          ssh: SshCredential(ip: '10.0.0.9'),
        ),
      ],
      snippets: const [],
      keys: const [],
      container: const {'v1-srv': 'unix:///var/run/docker.sock'},
      history: const {},
      settings: null,
      lastModTime: DateTime.now().millisecondsSinceEpoch + 60000,
    );

    await backup.merge(force: false);
    await Future<void>.delayed(Duration.zero);
    expect(Stores.server.fetch().map((s) => s.id), contains('v1-srv'));
    expect(serverChanges, greaterThan(0));
    expect(editNotifications, 0, reason: 'automatic V1 pull is not a local edit');

    serverChanges = 0;
    await backup.merge(force: true);
    await Future<void>.delayed(Duration.zero);
    expect(serverChanges, greaterThan(0));
    expect(editNotifications, greaterThan(0), reason: 'forced V1 restore emits local edits');
  });
}

/// Serves [file] as the remote backup: a download copies it out, an upload
/// copies over it.
final class _FileRemote extends RemoteStorage<String> {
  _FileRemote(this.file, {this.uploadError});

  final File file;
  final Object? uploadError;
  int downloads = 0;
  int uploads = 0;

  @override
  Future<void> download({
    required String relativePath,
    String? localPath,
  }) async {
    downloads++;
    await file.copy(localPath ?? Paths.bak);
  }

  @override
  Future<void> upload({
    required String relativePath,
    String? localPath,
  }) async {
    uploads++;
    if (uploadError case final e?) throw e;
    await File(localPath ?? Paths.bak).copy(file.path);
  }

  @override
  Future<bool> exists(String relativePath) => file.exists();

  @override
  Future<void> delete(String relativePath) async {}

  @override
  Future<List<String>> list() async => const [];
}
