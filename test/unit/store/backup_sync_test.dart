import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show LlmStores;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/sync/backup_restore.dart';
import 'package:server_box/core/sync/category.dart';
import 'package:server_box/core/sync/failure.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/data/model/app/bak/backup.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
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
  Future<String> write(String name) async => BackupArchive.backup(name, null, key: await keyOf(keyFile));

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

  test('secrets go only into an encrypted backup', () async {
    Stores.sudoPassword.set('s1', 'pw');
    Stores.sshProxy.put(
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
    Stores.tailscaleAccount.put(
      const TailscaleAccount(
        id: 'ts-bak-auth',
        name: 'corp-tailnet',
        controlUrl: 'https://headscale.example.com',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-secret-123',
      ),
    );
    Stores.server.put(
      const Spi(
        id: 's-bak-proxy',
        name: 'bak-proxy-srv',
        ssh: SshCredential(ip: '10.0.0.2', proxyId: 'p-bak-auth'),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.9:3770',
          tailscaleAccountId: 'ts-bak-auth',
        ),
      ),
    );
    final plain = await BackupArchive.backup('plain.json', null);
    final unencrypted = BackupV2.fromJsonString(await File(plain).readAsString());
    expect(unencrypted.stores.keys, isNot(contains(Stores.sudoPassword.name)));
    expect(unencrypted.stores.keys, contains('tool'));
    final plainProxy = unencrypted.sshProxies['p-bak-auth'] as Map<String, dynamic>;
    expect(plainProxy['host'], 'proxy.example.com');
    expect(plainProxy['port'], 1080);
    expect(plainProxy['user'], isNull);
    expect(plainProxy['pwd'], isNull);
    final plainTs =
        unencrypted.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(plainTs['name'], 'corp-tailnet');
    expect(plainTs['controlUrl'], 'https://headscale.example.com');
    expect(plainTs['authKey'], isNull);

    // Also verify `withoutSecrets()` strips `authKey` when `tailscaleAccounts`
    // holds typed `TailscaleAccount` instances rather than decoded JSON maps.
    final typedStripped = BackupV2(
      version: BackupV2.formatVer,
      date: 1,
      spis: const {},
      snippets: const {},
      keys: const {},
      container: const {},
      history: const {},
      settings: const {},
      tailscaleAccounts: {
        'ts-obj': const TailscaleAccount(
          id: 'ts-obj',
          name: 'typed-net',
          authMode: TailscaleAuthMode.authKey,
          authKey: 'tskey-auth-typed-secret',
        ),
      },
    ).withoutSecrets();
    expect(
      (typedStripped.tailscaleAccounts['ts-obj'] as TailscaleAccount).authKey,
      isNull,
    );
    expect(
      ((unencrypted.spis['s-bak-proxy'] as Map)['ssh'] as Map)['proxyId'],
      'p-bak-auth',
    );
    expect(
      ((unencrypted.spis['s-bak-proxy'] as Map)['monitorHttp']
          as Map)['tailscaleAccountId'],
      'ts-bak-auth',
    );

    final sealed = await BackupArchive.backup('sealed.age', 'remote-password');
    final opened = await BackupV2.open(await File(sealed).readAsBytes(), 'remote-password');
    final synced = await write('synced.age');
    final key = await keyOf(keyFile);
    final fromSync = BackupV2.fromPlainBytes(await key.open(sealed: await File(synced).readAsBytes()));
    expect((fromSync.stores[Stores.sudoPassword.name] as Map?)?['s1'], 'pw');
    expect((opened.stores[Stores.sudoPassword.name] as Map?)?['s1'], 'pw');
    final sealedProxy = opened.sshProxies['p-bak-auth'] as Map<String, dynamic>;
    expect(sealedProxy['user'], 'alice');
    expect(sealedProxy['pwd'], 'proxy-secret');
    final sealedTs =
        opened.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(sealedTs['authKey'], 'tskey-auth-secret-123');
    final syncedProxy = fromSync.sshProxies['p-bak-auth'] as Map<String, dynamic>;
    expect(syncedProxy['user'], 'alice');
    expect(syncedProxy['pwd'], 'proxy-secret');
    final syncedTs =
        fromSync.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(syncedTs['authKey'], 'tskey-auth-secret-123');

    // Nor carried into one from another device's.
    final carried = await BackupArchive.backup('carried.json', null, only: {SyncCategory.ai}, carry: opened);
    final clear = BackupV2.fromJsonString(await File(carried).readAsString());
    expect(clear.stores.keys, isNot(contains(Stores.sudoPassword.name)));
    final carriedProxy = clear.sshProxies['p-bak-auth'] as Map<String, dynamic>;
    expect(carriedProxy['host'], 'proxy.example.com');
    expect(carriedProxy['user'], isNull);
    expect(carriedProxy['pwd'], isNull);
    final carriedTs =
        clear.tailscaleAccounts['ts-bak-auth'] as Map<String, dynamic>;
    expect(carriedTs['name'], 'corp-tailnet');
    expect(carriedTs['authKey'], isNull);

    // Restoring a plain backup (`withoutSecrets()`) over an existing local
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
    Stores.server.put(
      const Spi(
        id: 'srv-ts-1',
        name: 'work-box',
        ssh: SshCredential(
          ip: '100.64.0.10',
          pwd: 'pw',
          tailscaleAccountId: 'ts-sync-1',
        ),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://100.64.0.10:3770',
          tailscaleAccountId: 'ts-sync-1',
        ),
      ),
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
    expect(restoredServer!.ssh!.tailscaleAccountId, 'ts-sync-1');
    expect(restoredServer.monitorHttp!.tailscaleAccountId, 'ts-sync-1');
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
    const linkedSrv = Spi(
      id: 'srv-bak-ts',
      name: 'bak-ts-box',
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
    expect(server?.ssh?.tailscaleAccountId, 'ts-bak-new');
    expect(server?.monitorHttp?.tailscaleAccountId, 'ts-bak-new');
  });

  test('EntityRecords retains Tailscale links across alias delete and resolves pending/aliased ops', () {
    SqliteDb.instance.execute('PRAGMA foreign_keys = ON;');
    Map<String, Object?> serverDoc(Spi spi) => {
      'spi': jsonDecode(jsonEncode(spi.toJson())),
      'container': const <String, Object?>{},
      'pve': null,
    };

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
    const sKeep = Spi(
      id: 's-ts-keep',
      name: 'ts-keep',
      ssh: SshCredential(ip: '100.64.0.11', tailscaleAccountId: 'ts-canon-keep'),
      monitorHttp: MonitorHttpCredential(
        addr: 'https://100.64.0.11:3770',
        tailscaleAccountId: 'ts-canon-keep',
      ),
    );
    Stores.server.put(sKeep);

    final opBaseMs = SyncClock.now() + 10000;
    String opH(int offset) =>
        syncStampOf(ms: BigInt.from(opBaseMs + offset), device: BigInt.one);

    const sAliasedRef = Spi(
      id: 's-ts-aliased',
      name: 'ts-aliased',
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
      (c: 'server', id: sAliasedRef.id, h: opH(3), d: serverDoc(sAliasedRef)),
    ]);

    expect(touched, contains('server'));
    expect(Stores.server.fetchOneRaw('s-ts-keep')!.ssh!.tailscaleAccountId, 'ts-canon-keep');
    expect(Stores.server.fetchOneRaw('s-ts-keep')!.monitorHttp!.tailscaleAccountId, 'ts-canon-keep');
    expect(Stores.server.fetchOneRaw('s-ts-aliased')!.ssh!.tailscaleAccountId, 'ts-canon-keep');
    expect(
      Stores.server.fetchOneRaw('s-ts-aliased')!.monitorHttp!.tailscaleAccountId,
      'ts-pending-future',
    );
    expect(
      Stores.server.pendingMonitorTailscaleIdOf('s-ts-aliased'),
      'ts-pending-future',
    );

    const futureAcc = TailscaleAccount(id: 'ts-pending-future', name: 'later-ts');
    EntityRecords.instance.write([
      (c: 'tailscale_account', id: futureAcc.id, h: opH(4), d: futureAcc.toJson()),
    ]);
    expect(
      Stores.server.fetchOneRaw('s-ts-aliased')!.monitorHttp!.tailscaleAccountId,
      'ts-pending-future',
    );
    expect(Stores.server.pendingMonitorTailscaleIdOf('s-ts-aliased'), isNull);

    EntityRecords.instance.write([
      (c: 'tailscale_account', id: 'ts-canon-keep', h: opH(5), d: null),
    ]);
    expect(Stores.server.fetchOneRaw('s-ts-keep')!.ssh!.tailscaleAccountId, isNull);
    expect(Stores.server.fetchOneRaw('s-ts-keep')!.monitorHttp!.tailscaleAccountId, isNull);
  });

  test('BackupV2 plain restore disables stripped Tailcat on new device and preserves local address on same device', () async {
    const addr =
        'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';
    const derp = 'https://derp.example.com/map.json';
    const localServer = Spi(
      id: 'srv-tc-plain',
      name: 'tc-box',
      ssh: SshCredential(
        ip: '',
        port: 2222,
        user: 'ops',
        tailcatAddress: addr,
        tailcatDerpMapUrl: derp,
      ),
    );
    Stores.server.put(localServer);

    final plain = (await BackupArchive.loadFromStore()).withoutSecrets();
    final plainJson = plain.toJsonString();
    expect(plainJson, isNot(contains(addr)));

    // 1. Restoring the unencrypted backup onto the same device keeps the local
    // Tailcat capability address and sshEnabled intact.
    final decoded = BackupV2.fromJson(
      jsonDecode(plainJson) as Map<String, dynamic>,
    );
    await decoded.restoreStores(force: true);

    final restoredSame = Stores.server.fetchOneRaw('srv-tc-plain');
    expect(restoredSame?.sshEnabled, isTrue);
    expect(restoredSame?.ssh?.hasTailcat, isTrue);
    expect(restoredSame?.ssh?.ip, '');
    expect(restoredSame?.ssh?.tailcatAddress, addr);
    expect(restoredSame?.ssh?.tailcatDerpMapUrl, derp);

    // 2. Restoring the same unencrypted backup onto a fresh device (no local
    // record) leaves SSH disabled with an empty host so it never dials DNS.
    await Stores.server.clear();
    final decodedFresh = BackupV2.fromJson(
      jsonDecode(plainJson) as Map<String, dynamic>,
    );
    await decodedFresh.restoreStores(force: true);

    final restoredFresh = Stores.server.fetchOneRaw('srv-tc-plain');
    expect(restoredFresh?.sshEnabled, isFalse);
    expect(restoredFresh?.ssh?.hasTailcat, isFalse);
    expect(restoredFresh?.ssh?.ip, '');
    expect(restoredFresh?.ssh?.tailcatAddress, isNull);
    expect(restoredFresh?.ssh?.tailcatDerpMapUrl, derp);
  });

  test('BackupV2 plain export strips all passwords and secrets while encrypted export preserves them', () async {
    const sshPwd = 'ssh-super-secret';
    const monitorPwd = 'monitor-super-secret';
    const wolPwd = 'AA:BB:CC:DD:EE:FF';
    const pvePwd = 'pve-pass-secret';
    const pveTokenSecret = 'pve-token-secret-xyz';
    const bmcPwd = 'bmc-super-secret';
    const rdpPwd = 'rdp-super-secret';

    Stores.server.put(
      const Spi(
        id: 'srv-secrets',
        name: 'secrets-box',
        ssh: SshCredential(ip: '10.0.0.10', user: 'root', pwd: sshPwd),
        monitorHttp: MonitorHttpCredential(
          addr: 'https://10.0.0.10:3770',
          pwd: monitorPwd,
        ),
        wolCfg: WakeOnLanCfg(
          mac: '00:11:22:33:44:55',
          ip: '10.0.0.255',
          pwd: wolPwd,
        ),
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

    final plainPath = await BackupArchive.backup('plain-all-secrets.json', null);
    final plainRaw = await File(plainPath).readAsString();
    for (final secret in [
      sshPwd,
      monitorPwd,
      wolPwd,
      pvePwd,
      pveTokenSecret,
      bmcPwd,
      rdpPwd,
    ]) {
      expect(plainRaw, isNot(contains(secret)));
    }

    // Typed in-memory BackupV2 (including BmcCredential, RemoteDesktopProfile,
    // PveConfig, and legacy nested server['pve']) must serialize cleanly after
    // withoutSecrets() with every secret stripped.
    final typedPlainJson = BackupV2(
      version: BackupV2.formatVer,
      date: 1,
      spis: {
        'srv-legacy-pve': {
          'id': 'srv-legacy-pve',
          'name': 'legacy-pve',
          'ssh': {'ip': '10.0.0.11', 'pwd': sshPwd},
          'pve': {
            'addr': 'https://127.0.0.1:8006',
            'auth': 'token',
            'pwd': pvePwd,
            'tokenId': 'root@pam!sb',
            'tokenSecret': pveTokenSecret,
          },
        },
      },
      snippets: const {},
      keys: const {},
      container: const {},
      history: const {},
      settings: const {},
      bmcCredentials: {
        'bmc-typed': const BmcCredential(
          id: 'bmc-typed',
          name: 'rack',
          user: 'admin',
          pwd: bmcPwd,
        ),
      },
      remoteDesktopProfiles: {
        'rdp-typed': const RemoteDesktopProfile(
          id: 'rdp-typed',
          name: 'win',
          protocol: RemoteDesktopProtocol.rdp,
          host: '10.0.0.21',
          port: 3389,
          username: 'admin',
          password: rdpPwd,
        ),
      },
    ).withoutSecrets().toJsonString();
    for (final secret in [sshPwd, pvePwd, pveTokenSecret, bmcPwd, rdpPwd]) {
      expect(typedPlainJson, isNot(contains(secret)));
    }

    final sealedPath = await BackupArchive.backup('sealed-all-secrets.age', 'export-pass');
    final opened = await BackupV2.open(
      await File(sealedPath).readAsBytes(),
      'export-pass',
    );
    final openedJson = opened.toJsonString();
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

  test('BackupV2 plain restore does not treat a direct server literally named host "tailcat" as Tailcat', () async {
    const addr =
        'tco2FwWCDivNzXCmXJFJTNWGEyzFvTBxEhLpcNwyAppjTOLyI0S2FrWCCBYiRc1wicESP20oKnaespZ2GJ96KMYsycpXMZVEUuRGFpAQ';
    Stores.server.put(
      const Spi(
        id: 'srv-literal-host',
        name: 'literal-host',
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
        'srv-literal-host': const Spi(
          id: 'srv-literal-host',
          name: 'literal-host',
          ssh: SshCredential(ip: 'tailcat', port: 22, user: 'root'),
        ),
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
    expect(restored.ssh?.ip, 'tailcat');
    expect(restored.ssh?.hasTailcat, isFalse);
    expect(restored.ssh?.tailcatAddress, isNull);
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
        Spi(
          id: 'v1-srv',
          name: 'v1-srv',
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
