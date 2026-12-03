import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/client.dart';
import 'package:server_box/core/utils/server_share.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/app/share/server_share.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/store/bmc_credential.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/container.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/history.dart';
import 'package:server_box/data/store/port_forward.dart';
import 'package:server_box/data/store/private_key.dart';
import 'package:server_box/data/store/pve.dart';
import 'package:server_box/data/store/remote_desktop.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/ssh_proxy.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/sync_records.dart';
import 'package:server_box/data/store/tailscale_account.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initRustLibForTest();
  });

  setUp(() async {
    await openTestDb();
    if (!getIt.isRegistered<SettingStore>()) {
      getIt.registerSingleton<SettingStore>(SettingStore());
    }
    if (!getIt.isRegistered<HistoryStore>()) {
      getIt.registerSingleton<HistoryStore>(HistoryStore());
    }
    if (!getIt.isRegistered<ServerStore>()) {
      getIt.registerSingleton<ServerStore>(ServerStore());
    }
    if (!getIt.isRegistered<PrivateKeyStore>()) {
      getIt.registerSingleton<PrivateKeyStore>(PrivateKeyStore());
    }
    if (!getIt.isRegistered<SshProxyStore>()) {
      getIt.registerSingleton<SshProxyStore>(SshProxyStore());
    }
    if (!getIt.isRegistered<TailscaleAccountStore>()) {
      getIt.registerSingleton<TailscaleAccountStore>(TailscaleAccountStore());
    }
    if (!getIt.isRegistered<BmcCredentialStore>()) {
      getIt.registerSingleton<BmcCredentialStore>(BmcCredentialStore());
    }
    if (!getIt.isRegistered<BmcTargetStore>()) {
      getIt.registerSingleton<BmcTargetStore>(BmcTargetStore());
    }
    if (!getIt.isRegistered<SnippetStore>()) {
      getIt.registerSingleton<SnippetStore>(SnippetStore());
    }
    if (!getIt.isRegistered<PortForwardStore>()) {
      getIt.registerSingleton<PortForwardStore>(PortForwardStore());
    }
    if (!getIt.isRegistered<RemoteDesktopStore>()) {
      getIt.registerSingleton<RemoteDesktopStore>(RemoteDesktopStore());
    }
    if (!getIt.isRegistered<ContainerStore>()) {
      getIt.registerSingleton<ContainerStore>(ContainerStore());
    }
    if (!getIt.isRegistered<PveStore>()) {
      getIt.registerSingleton<PveStore>(PveStore());
    }
    await Stores.setting.init();
    await Stores.history.init();
    Stores.server.dropCache();
    Stores.key.dropCache();
    Stores.sshProxy.dropCache();
    Stores.bmcCredential.dropCache();
    Stores.bmcTarget.dropCache();
  });

  tearDown(closeTestDb);

  test('SshProxyStore enforces unique names, counts usage, and unlinks on delete', () {
    const p1 = SshProxy(
      id: 'p1',
      name: 'office',
      type: SshProxyType.socks5,
      host: '127.0.0.1',
      port: 1080,
      user: 'u1',
      pwd: 'pw1',
    );
    Stores.sshProxy.put(p1);
    expect(Stores.sshProxy.fetchOne('p1'), p1);

    expect(
      () => Stores.sshProxy.put(
        const SshProxy(
          id: 'p2',
          name: 'office',
          host: '127.0.0.2',
          port: 1081,
        ),
      ),
      throwsA(isA<DuplicateNameException>()),
    );

    const server = Spi(
      id: 's1',
      name: 'app',
      ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p1'),
    );
    Stores.server.put(server);
    expect(Stores.sshProxy.serversUsing('p1'), 1);
    expect(Stores.server.fetchOneRaw('s1')!.ssh!.proxyId, 'p1');

    Stores.sshProxy.deleteById('p1');
    Stores.server.dropCache();
    expect(Stores.server.fetchOneRaw('s1')!.ssh!.proxyId, isNull);
  });

  test('Spi.validate rejects combining proxyId with jumpIds or proxyCommand', () {
    const withJump = Spi(
      id: 's1',
      name: 'app',
      ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p1', jumpIds: ['j1']),
    );
    expect(withJump.validate(), SpiValidationError.sshProxyConflict);

    const withCmd = Spi(
      id: 's2',
      name: 'app2',
      ssh: SshCredential(
        ip: '10.0.0.1',
        proxyId: 'p1',
        proxyCommand: 'nc %h %p',
      ),
    );
    expect(withCmd.validate(), SpiValidationError.sshProxyConflict);

    const proxyOnly = Spi(
      id: 's3',
      name: 'app3',
      ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p1'),
    );
    expect(proxyOnly.validate(), isNull);
  });

  test('BackupV2 restores proxies and remaps server ssh.proxyId on name reconcile', () async {
    const localProxy = SshProxy(
      id: 'local-p',
      name: 'shared-gw',
      type: SshProxyType.http,
      host: 'proxy.local',
      port: 8080,
    );
    Stores.sshProxy.put(localProxy);

    const backupProxy = SshProxy(
      id: 'remote-p',
      name: 'shared-gw',
      type: SshProxyType.http,
      host: 'proxy.local',
      port: 8080,
      user: 'ops',
      pwd: 'pw',
    );
    const backupServer = Spi(
      id: 'srv-1',
      name: 'db',
      ssh: SshCredential(ip: '10.0.0.9', proxyId: 'remote-p'),
    );

    final encoded = BackupV2(
      version: BackupV2.formatVer,
      date: DateTime.now().millisecondsSinceEpoch,
      spis: {backupServer.id: backupServer.toJson()},
      snippets: const {},
      keys: const {},
      sshProxies: {backupProxy.id: backupProxy.toJson()},
      container: const {},
      history: const {},
      settings: const {},
    );
    final backup = BackupV2.fromJson(
      jsonDecode(jsonEncode(encoded.toJson())) as Map<String, dynamic>,
    );

    await backup.restoreStores(force: true);

    final restoredProxy = Stores.sshProxy.fetchOne('local-p');
    expect(restoredProxy, isNotNull);
    expect(restoredProxy!.user, 'ops');
    expect(Stores.sshProxy.fetch(), hasLength(1));

    final restoredServer = Stores.server.fetchOneRaw('srv-1');
    expect(restoredServer, isNotNull);
    expect(restoredServer!.ssh!.proxyId, 'local-p');
  });

  test('ServerShare bundles proxy without stripping and deduplicates/renames on install', () {
    const proxy = SshProxy(
      id: 'p-share',
      name: 'corp-s5',
      type: SshProxyType.socks5,
      host: '10.10.0.1',
      port: 1080,
      user: 'alice',
      pwd: 'secret',
    );
    Stores.sshProxy.put(proxy);
    const server = Spi(
      id: 's-share',
      name: 'prod',
      ssh: SshCredential(ip: '192.168.1.5', proxyId: 'p-share'),
    );

    final share = ServerShare.of(server);
    expect(share.version, ServerShare.formatVer);
    expect(share.proxy, proxy);
    expect(share.spi.ssh!.proxyId, 'p-share');
    expect(share.carriesSecret, isTrue);
    expect(ServerShare.omissionsOf(server), isEmpty);

    // Re-importing on a device that already has the identical proxy reuses it.
    final sameResult = ServerShareInstaller.install(share);
    expect(sameResult.addedProxy, isNull);
    expect(sameResult.spi.ssh!.proxyId, 'p-share');
    expect(Stores.sshProxy.fetch(), hasLength(1));

    // Importing a share whose proxy has a colliding name but different target
    // creates a renamed copy rather than overwriting the local proxy.
    final otherShare = share.copyWith(
      proxy: proxy.copyWith(id: 'p-other', host: '10.10.0.2'),
      spi: share.spi.copyWith(
        id: 's-other',
        ssh: share.spi.ssh!.copyWith(proxyId: () => 'p-other'),
      ),
    );
    final renamedResult = ServerShareInstaller.install(otherShare);
    expect(renamedResult.addedProxy, isNotNull);
    expect(renamedResult.addedProxy!.name, isNot('corp-s5'));
    expect(renamedResult.spi.ssh!.proxyId, renamedResult.addedProxy!.id);
    expect(Stores.sshProxy.fetch(), hasLength(2));
    expect(Stores.sshProxy.fetchOne('p-share')!.host, '10.10.0.1');
  });

  test('ServerShare reports missingProxy omission and rolls back cache on install failure', () {
    const dangling = Spi(
      id: 's-dangling',
      name: 'broken',
      ssh: SshCredential(ip: '10.0.0.1', proxyId: 'nonexistent'),
    );
    expect(
      ServerShare.omissionsOf(dangling),
      contains(ServerShareOmission.missingProxy),
    );
    final packed = ServerShare.of(dangling);
    expect(packed.proxy, isNull);
    expect(packed.spi.ssh!.proxyId, isNull);

    // Invalid share (proxy + proxyCommand conflict) must roll back DB and cache.
    const invalidShare = ServerShare(
      version: ServerShare.formatVer,
      proxy: SshProxy(
        id: 'p-rollback',
        name: 'rollback-proxy',
        host: '127.0.0.1',
        port: 1080,
      ),
      spi: Spi(
        id: 's-invalid',
        name: 'conflict',
        ssh: SshCredential(
          ip: '10.0.0.5',
          proxyId: 'p-rollback',
          proxyCommand: 'nc %h %p',
        ),
      ),
    );
    expect(
      () => ServerShareInstaller.install(invalidShare),
      throwsA(isA<SpiValidationException>()),
    );
    expect(Stores.sshProxy.fetch(), isEmpty);
    expect(Stores.sshProxy.fetchOne('p-rollback'), isNull);
  });

  test('EntityRecords syncs out-of-order server + ssh_proxy batch and tombstones cleanly', () {
    const proxy = SshProxy(
      id: 'p-sync',
      name: 'sync-s5',
      type: SshProxyType.socks5,
      host: '10.0.0.2',
      port: 1080,
    );
    const server = Spi(
      id: 's-sync',
      name: 'web',
      ssh: SshCredential(ip: '10.0.0.8', proxyId: 'p-sync'),
    );
    final srvJson = jsonDecode(jsonEncode(server.toJson()));

    final baseMs = SyncClock.now();
    String h(int offset) =>
        syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

    // Server arrives before its referenced proxy in the same op batch.
    final written = EntityRecords.instance.write([
      (
        c: 'server',
        id: server.id,
        h: h(1),
        d: {'spi': srvJson, 'container': const <String, Object?>{}, 'pve': null},
      ),
      (
        c: 'ssh_proxy',
        id: proxy.id,
        h: h(2),
        d: proxy.toJson(),
      ),
    ]);
    expect(written, containsAll(['server', 'ssh_proxy']));
    Stores.server.dropCache();
    Stores.sshProxy.dropCache();
    expect(Stores.sshProxy.fetchOne('p-sync'), proxy);
    expect(Stores.server.fetchOneRaw('s-sync')!.ssh!.proxyId, 'p-sync');

    // Tombstone deletes proxy and unlinks server.
    EntityRecords.instance.write([
      (
        c: 'ssh_proxy',
        id: 'p-sync',
        h: h(10),
        d: null,
      ),
    ]);
    Stores.server.dropCache();
    Stores.sshProxy.dropCache();
    expect(Stores.sshProxy.fetchOne('p-sync'), isNull);
    expect(Stores.server.fetchOneRaw('s-sync')!.ssh!.proxyId, isNull);
  });

  test('SshTransferCreds collects proxies for target and jump chain, and genClient refuses missing proxy', () async {
    const jumpProxy = SshProxy(
      id: 'p-jump',
      name: 'jump-gw',
      host: '127.0.0.1',
      port: 1080,
    );
    Stores.sshProxy.put(jumpProxy);

    const jump = Spi(
      id: 'srv-jump',
      name: 'bastion',
      ssh: SshCredential(ip: '10.0.0.1', proxyId: 'p-jump'),
    );
    const target = Spi(
      id: 'srv-target',
      name: 'app',
      ssh: SshCredential(ip: '10.0.0.2', jumpIds: ['srv-jump']),
    );
    Stores.server.put(jump);
    Stores.server.put(target);

    final creds = SshTransferCreds.forServer(target);
    expect(creds.proxiesById, isNotNull);
    expect(creds.proxiesById!['p-jump'], jumpProxy);

    // Missing proxy fails fast with SSHErr rather than dialing directly.
    const broken = Spi(
      id: 'srv-missing',
      name: 'missing-proxy',
      ssh: SshCredential(ip: '127.0.0.1', port: 1, proxyId: 'gone'),
    );
    await expectLater(
      genClient(broken, proxiesById: const {}),
      throwsA(
        isA<SSHErr>().having((e) => e.message, 'message', contains('not found')),
      ),
    );
  });

  test(
    'BackupV2 rejects ambiguous proxy mappings before transaction and keeps rename/insert consistent',
    () async {
      const localProxy = SshProxy(
        id: 'local-p',
        name: 'office',
        type: SshProxyType.socks5,
        host: '127.0.0.1',
        port: 1080,
      );
      Stores.sshProxy.put(localProxy);

      // Two distinct backup proxies both matching local 'office' by name on force restore.
      final ambiguous = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'bak-1': const SshProxy(
            id: 'bak-1',
            name: 'office',
            host: '10.0.0.1',
            port: 1080,
          ).toJson(),
          'bak-2': const SshProxy(
            id: 'bak-2',
            name: 'office',
            host: '10.0.0.2',
            port: 1080,
          ).toJson(),
        },
      );
      await expectLater(
        ambiguous.restoreStores(force: true),
        throwsA(isA<FormatException>()),
      );
      // Local store untouched because rejection happened before transaction.
      expect(Stores.sshProxy.fetch(), [localProxy]);

      // One backup proxy renames 'local-p' to 'office-old' while a second proxy
      // takes the freed name 'office' under its own id 'bak-new' (even if listed first).
      final swap = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-swap': jsonDecode(
            jsonEncode(
              const Spi(
                id: 's-swap',
                name: 'app',
                ssh: SshCredential(ip: '10.0.0.9', proxyId: 'bak-new'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'bak-new': const SshProxy(
            id: 'bak-new',
            name: 'office',
            host: '10.0.0.20',
            port: 1080,
          ).toJson(),
          'local-p': const SshProxy(
            id: 'local-p',
            name: 'office-old',
            host: '127.0.0.1',
            port: 1080,
          ).toJson(),
        },
      );
      await swap.restoreStores(force: true);
      expect(Stores.sshProxy.fetchOne('local-p')?.name, 'office-old');
      expect(Stores.sshProxy.fetchOne('bak-new')?.name, 'office');
      expect(Stores.server.fetchOneRaw('s-swap')?.ssh?.proxyId, 'bak-new');

      // Interdependent forced renames (A: alpha->beta, B: beta->gamma) must
      // succeed in BOTH backup iteration orders without skipping either row.
      for (final aFirst in [true, false]) {
        await Stores.sshProxy.clear();
        Stores.sshProxy.put(
          const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
        );
        Stores.sshProxy.put(
          const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
        );
        final aUpdated = const SshProxy(
          id: 'pA',
          name: 'beta',
          host: '10.0.0.11',
          port: 1080,
        ).toJson();
        final bUpdated = const SshProxy(
          id: 'pB',
          name: 'gamma',
          host: '10.0.0.22',
          port: 1080,
        ).toJson();
        final depBackup = BackupV2(
          version: BackupV2.formatVer,
          date: DateTime.now().millisecondsSinceEpoch,
          spis: const {},
          snippets: const {},
          keys: const {},
          container: const {},
          history: const {},
          settings: const {},
          sshProxies: aFirst
              ? {'pA': aUpdated, 'pB': bUpdated}
              : {'pB': bUpdated, 'pA': aUpdated},
        );
        await depBackup.restoreStores(force: true);
        expect(Stores.sshProxy.fetchOne('pA')?.name, 'beta');
        expect(Stores.sshProxy.fetchOne('pA')?.host, '10.0.0.11');
        expect(Stores.sshProxy.fetchOne('pB')?.name, 'gamma');
        expect(Stores.sshProxy.fetchOne('pB')?.host, '10.0.0.22');
      }

      // Non-forced same-name proxy collision resolves the incoming name
      // explicitly so dependent servers keep their proxy reference intact.
      await Stores.sshProxy.clear();
      await Stores.server.clear();
      Stores.sshProxy.put(
        const SshProxy(
          id: 'local-office',
          name: 'office',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      final nonForcedCollision = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-dep': jsonDecode(
            jsonEncode(
              const Spi(
                id: 's-dep',
                name: 'dep-srv',
                ssh: SshCredential(ip: '10.0.1.9', proxyId: 'remote-office'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'remote-office': const SshProxy(
            id: 'remote-office',
            name: 'office',
            host: '10.0.0.99',
            port: 1080,
          ).toJson(),
        },
      );
      await nonForcedCollision.restoreStores(force: false);
      expect(Stores.sshProxy.fetchOne('local-office')?.name, 'office');
      expect(Stores.sshProxy.fetchOne('local-office')?.host, '10.0.0.1');
      final remoteRestored = Stores.sshProxy.fetchOne('remote-office');
      expect(remoteRestored, isNotNull);
      expect(remoteRestored!.name, 'office (remote)');
      expect(remoteRestored.host, '10.0.0.99');
      expect(
        Stores.server.fetchOneRaw('s-dep')?.ssh?.proxyId,
        'remote-office',
      );

      // Tombstone deleting a local proxy whose name is reused by a new proxy
      // succeeds without UNIQUE(name) conflict.
      await Stores.sshProxy.clear();
      Stores.sshProxy.put(
        const SshProxy(
          id: 'old-del',
          name: 'reused-name',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      final tsFuture = SyncClock.now() + 5000;
      final tombstoneReuse = BackupV2(
        version: BackupV2.formatVer,
        date: tsFuture,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'new-reuser': const SshProxy(
            id: 'new-reuser',
            name: 'reused-name',
            host: '10.0.0.55',
            port: 1080,
          ).toJson(),
          EntityStore.lastModKey: {
            'old-del': tsFuture,
            'new-reuser': tsFuture,
          },
        },
      );
      await tombstoneReuse.restoreStores(force: true);
      expect(Stores.sshProxy.fetchOne('old-del'), isNull);
      expect(Stores.sshProxy.fetchOne('new-reuser')?.name, 'reused-name');

      // 3-hop chain blocked by an untouched local proxy never leaves a temp name.
      await Stores.sshProxy.clear();
      Stores.sshProxy.put(
        const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pC', name: 'gamma', host: '10.0.0.3', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pD', name: 'delta', host: '10.0.0.4', port: 1080),
      );
      final blockedChain = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'pA': const SshProxy(id: 'pA', name: 'beta', host: '10.0.0.1', port: 1080).toJson(),
          'pB': const SshProxy(id: 'pB', name: 'gamma', host: '10.0.0.2', port: 1080).toJson(),
          'pC': const SshProxy(id: 'pC', name: 'delta', host: '10.0.0.3', port: 1080).toJson(),
        },
      );
      await blockedChain.restoreStores(force: true);
      for (final p in Stores.sshProxy.fetch()) {
        expect(p.name, isNot(startsWith('__sb_restore_tmp_')));
      }
    },
  );

  test(
    'SyncRecords resolves aliased ssh_proxy references in both arrival orders and avoids occupied conflict names',
    () async {
      const localProxy = SshProxy(
        id: 'local-p',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      Stores.sshProxy.put(localProxy);

      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      // Order 1: Proxy arrives first (aliases remote-p1 -> local-p), then server arrives.
      const remoteProxy1 = SshProxy(
        id: 'remote-p1',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server1 = Spi(
        id: 's-order-1',
        name: 'web-1',
        ssh: SshCredential(ip: '10.0.1.1', proxyId: 'remote-p1'),
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy1.id, h: h(1), d: remoteProxy1.toJson()),
      ]);
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server1.id,
          h: h(2),
          d: {
            'spi': jsonDecode(jsonEncode(server1.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-order-1')!.ssh!.proxyId, 'local-p');

      // Order 2: Server arrives first in an earlier batch, then aliased proxy arrives later.
      const remoteProxy2 = SshProxy(
        id: 'remote-p2',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server2 = Spi(
        id: 's-order-2',
        name: 'web-2',
        ssh: SshCredential(ip: '10.0.1.2', proxyId: 'remote-p2'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server2.id,
          h: h(3),
          d: {
            'spi': jsonDecode(jsonEncode(server2.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      // Pending proxy remains visible on Spi and fails closed instead of dialing direct.
      final pendingServer2 = Stores.server.fetchOneRaw('s-order-2')!;
      expect(pendingServer2.ssh!.proxyId, 'remote-p2');
      await expectLater(
        genClient(pendingServer2),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message,
            'message',
            contains('SSH proxy not found'),
          ),
        ),
      );

      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy2.id, h: h(4), d: remoteProxy2.toJson()),
      ]);
      expect(touched, contains('server'));
      expect(Stores.server.fetchOneRaw('s-order-2')!.ssh!.proxyId, 'local-p');

      // A server explicitly configured without a proxy keeps direct SSH behavior.
      const directServer = Spi(
        id: 's-direct-sync',
        name: 'direct-web',
        ssh: SshCredential(ip: '10.0.1.99'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: directServer.id,
          h: h(4),
          d: {
            'spi': jsonDecode(jsonEncode(directServer.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-direct-sync')!.ssh!.proxyId, isNull);

      // Order 3: Same batch with server arriving BEFORE its aliased proxy.
      const remoteProxy3 = SshProxy(
        id: 'remote-p3',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server3 = Spi(
        id: 's-order-3',
        name: 'web-3',
        ssh: SshCredential(ip: '10.0.1.3', proxyId: 'remote-p3'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server3.id,
          h: h(5),
          d: {
            'spi': jsonDecode(jsonEncode(server3.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
        (c: 'ssh_proxy', id: remoteProxy3.id, h: h(6), d: remoteProxy3.toJson()),
      ]);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-order-3')!.ssh!.proxyId, 'local-p');

      // Local edit while pending prevents a stale proxy arrival from clobbering it.
      const remoteProxy4 = SshProxy(
        id: 'remote-p4',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server4 = Spi(
        id: 's-order-4',
        name: 'web-4',
        ssh: SshCredential(ip: '10.0.1.4', proxyId: 'remote-p4'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server4.id,
          h: h(7),
          d: {
            'spi': jsonDecode(jsonEncode(server4.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      // User switches pending server4 to direct locally (clearing proxyId).
      final fetched4 = Stores.server.fetchOneRaw('s-order-4')!;
      final localEdited = fetched4.copyWith(
        name: 'web-4-direct',
        ssh: fetched4.ssh!.copyWith(proxyId: () => null),
      );
      Stores.server.put(localEdited);
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy4.id, h: h(8), d: remoteProxy4.toJson()),
      ]);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-order-4')!.name, 'web-4-direct');
      expect(Stores.server.fetchOneRaw('s-order-4')!.ssh!.proxyId, isNull);

      // Unrelated local edit (e.g. adding a tag) on a pending-proxy server
      // succeeds without FK failure and still relinks once its proxy arrives.
      const remoteProxy5 = SshProxy(
        id: 'remote-p5',
        name: 'corp',
        type: SshProxyType.socks5,
        host: '10.0.0.2',
        port: 1080,
      );
      const server5 = Spi(
        id: 's-order-5',
        name: 'web-5',
        ssh: SshCredential(ip: '10.0.1.5', proxyId: 'remote-p5'),
      );
      EntityRecords.instance.write([
        (
          c: 'server',
          id: server5.id,
          h: h(9),
          d: {
            'spi': jsonDecode(jsonEncode(server5.toJson())),
            'container': const <String, Object?>{},
            'pve': null,
          },
        ),
      ]);
      Stores.server.dropCache();
      final fetched5 = Stores.server.fetchOneRaw('s-order-5')!;
      expect(fetched5.ssh!.proxyId, 'remote-p5');
      // Preserves pending proxyId while editing tags locally.
      Stores.server.put(fetched5.copyWith(tags: const ['prod']));
      expect(Stores.server.fetchOneRaw('s-order-5')!.tags, ['prod']);
      expect(Stores.server.fetchOneRaw('s-order-5')!.ssh!.proxyId, 'remote-p5');
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: remoteProxy5.id, h: h(10), d: remoteProxy5.toJson()),
      ]);
      expect(Stores.server.fetchOneRaw('s-order-5')!.ssh!.proxyId, 'local-p');

      // Conflict-name generation skips occupied short and full-ID candidates.
      Stores.sshProxy.put(
        const SshProxy(
          id: 'occ-short',
          name: 'corp (remcon)',
          host: '10.0.0.3',
          port: 1080,
        ),
      );
      Stores.sshProxy.put(
        const SshProxy(
          id: 'occ-full',
          name: 'corp (remconflict1)',
          host: '10.0.0.4',
          port: 1080,
        ),
      );
      const conflicting = SshProxy(
        id: 'remconflict1',
        name: 'corp',
        host: '10.0.0.99',
        port: 1080,
      );
      // Stamp localProxy newer than conflicting so incoming yields its name.
      SyncRecorder.receiving(
        h(20),
        () => SyncRecorder.record('ssh_proxy', localProxy.id),
      );
      EntityRecords.instance.write([
        (
          c: 'ssh_proxy',
          id: conflicting.id,
          h: h(0),
          d: conflicting.toJson(),
        ),
      ]);
      Stores.sshProxy.dropCache();
      expect(
        Stores.sshProxy.fetchOne('remconflict1')?.name,
        'corp (remconflict1) 2',
      );
    },
  );

  test(
    'SyncRecords clears pending server proxy links on winning proxy tombstone (direct and aliased) while keeping merely absent proxies pending',
    () {
      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      Map<String, Object?> serverDoc(Spi spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      // Server referencing a proxy that does not exist locally yet.
      const sDirect = Spi(
        id: 's-tomb-direct',
        name: 'tomb-direct',
        ssh: SshCredential(ip: '10.0.2.1', proxyId: 'p-missing-tomb'),
      );
      // Server referencing an aliased proxy ID whose alias target has no row.
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-alias-remote', 'p-alias-local'],
      );
      const sAliased = Spi(
        id: 's-tomb-alias',
        name: 'tomb-alias',
        ssh: SshCredential(ip: '10.0.2.2', proxyId: 'p-alias-remote'),
      );
      // Server referencing a merely absent proxy with no tombstone.
      const sAbsent = Spi(
        id: 's-absent-only',
        name: 'absent-only',
        ssh: SshCredential(ip: '10.0.2.3', proxyId: 'p-still-absent'),
      );

      EntityRecords.instance.write([
        (c: 'server', id: sDirect.id, h: h(1), d: serverDoc(sDirect)),
        (c: 'server', id: sAliased.id, h: h(2), d: serverDoc(sAliased)),
        (c: 'server', id: sAbsent.id, h: h(3), d: serverDoc(sAbsent)),
      ]);
      expect(Stores.server.fetchOneRaw(sDirect.id)!.ssh!.proxyId, 'p-missing-tomb');
      expect(Stores.server.fetchOneRaw(sAliased.id)!.ssh!.proxyId, 'p-alias-remote');
      expect(Stores.server.fetchOneRaw(sAbsent.id)!.ssh!.proxyId, 'p-still-absent');

      // Winning tombstones arrive for p-missing-tomb and p-alias-remote even
      // though neither has a local ssh_proxy row.
      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-missing-tomb', h: h(4), d: null),
        (c: 'ssh_proxy', id: 'p-alias-remote', h: h(5), d: null),
      ]);
      expect(touched, contains('server'));
      // Cache was invalidated by EntityRecords.write without manual dropCache.
      expect(Stores.server.fetchOneRaw(sDirect.id)!.ssh!.proxyId, isNull);
      expect(Stores.server.fetchOneRaw(sAliased.id)!.ssh!.proxyId, isNull);
      // Merely absent proxy (no tombstone) keeps its pending link intact.
      expect(Stores.server.fetchOneRaw(sAbsent.id)!.ssh!.proxyId, 'p-still-absent');

      // Tombstone arriving BEFORE a server referencing the deleted proxy clears
      // the route instead of creating a dead pending link.
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-pre-deleted', h: h(6), d: null),
      ]);
      const sAfterTomb = Spi(
        id: 's-after-tomb',
        name: 'after-tomb',
        ssh: SshCredential(ip: '10.0.2.4', proxyId: 'p-pre-deleted'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: sAfterTomb.id, h: h(7), d: serverDoc(sAfterTomb)),
      ]);
      expect(Stores.server.fetchOneRaw(sAfterTomb.id)!.ssh!.proxyId, isNull);

      // Same-batch alias tombstone + live canonical proxy update keeps the
      // pending server relinked to the live canonical proxy instead of direct.
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-live-alias', 'p-live-canon'],
      );
      const sLiveAlias = Spi(
        id: 's-live-alias',
        name: 'live-alias',
        ssh: SshCredential(ip: '10.0.2.5', proxyId: 'p-live-alias'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: sLiveAlias.id, h: h(8), d: serverDoc(sLiveAlias)),
      ]);
      expect(Stores.server.fetchOneRaw(sLiveAlias.id)!.ssh!.proxyId, 'p-live-alias');
      const liveCanon = SshProxy(
        id: 'p-live-canon',
        name: 'live-canon',
        host: '10.0.0.88',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-live-alias', h: h(9), d: null),
        (c: 'ssh_proxy', id: liveCanon.id, h: h(10), d: liveCanon.toJson()),
      ]);
      expect(Stores.server.fetchOneRaw(sLiveAlias.id)!.ssh!.proxyId, 'p-live-canon');
    },
  );

  test(
    'ServerStore.rename transfers pending proxy on ID change only when SSH route is unchanged',
    () {
      final baseMs = SyncClock.now();
      String h(int offset) =>
          syncStampOf(ms: BigInt.from(baseMs + offset), device: BigInt.one);

      Map<String, Object?> serverDoc(Spi spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      // Case 1: ID change keeping the same pending proxy route transfers pending link.
      const s1 = Spi(
        id: 'srv-old-1',
        name: 'old-1',
        ssh: SshCredential(ip: '10.0.3.1', proxyId: 'p-pending-1'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s1.id, h: h(1), d: serverDoc(s1)),
      ]);
      final loaded1 = Stores.server.fetchOneRaw('srv-old-1')!;
      expect(loaded1.ssh!.proxyId, 'p-pending-1');

      final renamed1 = loaded1.copyWith(id: 'srv-new-1', name: 'new-1');
      Stores.server.rename(loaded1, renamed1);
      expect(Stores.server.fetchOneRaw('srv-old-1'), isNull);
      expect(Stores.server.fetchOneRaw('srv-new-1')!.ssh!.proxyId, 'p-pending-1');

      // When p-pending-1 later arrives, srv-new-1 relinks automatically.
      const p1 = SshProxy(
        id: 'p-pending-1',
        name: 'arrived-1',
        host: '10.0.0.10',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: p1.id, h: h(2), d: p1.toJson()),
      ]);
      expect(Stores.server.fetchOneRaw('srv-new-1')!.ssh!.proxyId, 'p-pending-1');
      // Pending entry in sync_state is now cleared (FK column holds the link).
      final left1 = SqliteDb.instance.select(
        'SELECT v FROM sync_state WHERE k = ?;',
        ['${ServerStore.pendingProxySyncPrefix}srv-new-1'],
      );
      expect(left1, isEmpty);

      // Case 2: ID change that explicitly clears proxyId to direct does NOT transfer pending.
      const s2 = Spi(
        id: 'srv-old-2',
        name: 'old-2',
        ssh: SshCredential(ip: '10.0.3.2', proxyId: 'p-pending-2'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s2.id, h: h(3), d: serverDoc(s2)),
      ]);
      final loaded2 = Stores.server.fetchOneRaw('srv-old-2')!;
      final renamedDirect = loaded2.copyWith(
        id: 'srv-new-2',
        ssh: loaded2.ssh!.copyWith(proxyId: () => null),
      );
      Stores.server.rename(loaded2, renamedDirect);
      expect(Stores.server.fetchOneRaw('srv-new-2')!.ssh!.proxyId, isNull);

      const p2 = SshProxy(
        id: 'p-pending-2',
        name: 'arrived-2',
        host: '10.0.0.11',
        port: 1080,
      );
      EntityRecords.instance.write([
        (c: 'ssh_proxy', id: p2.id, h: h(4), d: p2.toJson()),
      ]);
      expect(Stores.server.fetchOneRaw('srv-new-2')!.ssh!.proxyId, isNull);

      // Case 3: ID change that switches to proxyCommand does NOT transfer pending.
      const s3 = Spi(
        id: 'srv-old-3',
        name: 'old-3',
        ssh: SshCredential(ip: '10.0.3.3', proxyId: 'p-pending-3'),
      );
      EntityRecords.instance.write([
        (c: 'server', id: s3.id, h: h(5), d: serverDoc(s3)),
      ]);
      final loaded3 = Stores.server.fetchOneRaw('srv-old-3')!;
      final renamedCmd = loaded3.copyWith(
        id: 'srv-new-3',
        ssh: loaded3.ssh!.copyWith(
          proxyId: () => null,
          proxyCommand: () => 'nc %h %p',
        ),
      );
      Stores.server.rename(loaded3, renamedCmd);
      expect(Stores.server.fetchOneRaw('srv-new-3')!.ssh!.proxyId, isNull);
      expect(Stores.server.fetchOneRaw('srv-new-3')!.ssh!.proxyCommand, 'nc %h %p');
    },
  );

  test(
    'BackupV2 excludes out-of-range proxy ports, avoids temp-name collisions with target names, and preserves unresolved server proxyId fail-closed',
    () async {
      // 1. Out-of-range port proxy cannot release its name to another proxy,
      //    and valid swaps still commit both final names.
      Stores.sshProxy.put(
        const SshProxy(id: 'pA', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pB', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pX', name: 'x-name', host: '10.0.0.3', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'pY', name: 'y-name', host: '10.0.0.4', port: 1080),
      );
      final badPortBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          // pA wants 'beta', currently held by pB.
          'pA': const SshProxy(id: 'pA', name: 'beta', host: '10.0.0.11', port: 1080).toJson(),
          // pB has an out-of-range port (rejected by CHECK constraint) and tries to move to 'gamma'.
          'pB': const SshProxy(id: 'pB', name: 'gamma', host: '10.0.0.22', port: 0).toJson(),
          // Valid swap between pX and pY.
          'pX': const SshProxy(id: 'pX', name: 'y-name', host: '10.0.0.33', port: 1080).toJson(),
          'pY': const SshProxy(id: 'pY', name: 'x-name', host: '10.0.0.44', port: 1080).toJson(),
        },
      );
      await badPortBackup.restoreStores(force: true);
      // pB was excluded so pB kept 'beta' and pA kept 'alpha' (no temp name).
      expect(Stores.sshProxy.fetchOne('pB')?.name, 'beta');
      expect(Stores.sshProxy.fetchOne('pB')?.port, 1080);
      expect(Stores.sshProxy.fetchOne('pA')?.name, 'alpha');
      // Valid swap succeeded.
      expect(Stores.sshProxy.fetchOne('pX')?.name, 'y-name');
      expect(Stores.sshProxy.fetchOne('pY')?.name, 'x-name');

      // 2. Temp-name reservation avoids colliding with target names of winning
      //    backup proxies even when an existing proxy claims targetTmpName first
      //    while p1 is still parked.
      await Stores.sshProxy.clear();
      Stores.sshProxy.put(
        const SshProxy(id: 'p1', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'p2', name: 'beta', host: '10.0.0.2', port: 1080),
      );
      Stores.sshProxy.put(
        const SshProxy(id: 'p3', name: 'gamma', host: '10.0.0.3', port: 1080),
      );
      final targetTmpName = '__sb_restore_tmp_p1_0';
      final tmpCollisionBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'p3': SshProxy(id: 'p3', name: targetTmpName, host: '10.0.0.30', port: 1080).toJson(),
          'p1': const SshProxy(id: 'p1', name: 'beta', host: '10.0.0.10', port: 1080).toJson(),
          'p2': const SshProxy(id: 'p2', name: 'alpha', host: '10.0.0.20', port: 1080).toJson(),
        },
      );
      await tmpCollisionBackup.restoreStores(force: true);
      expect(Stores.sshProxy.fetchOne('p1')?.name, 'beta');
      expect(Stores.sshProxy.fetchOne('p2')?.name, 'alpha');
      expect(Stores.sshProxy.fetchOne('p3')?.name, targetTmpName);

      // 3. Server restore retains unresolved nonempty proxyId via pending link
      //    (fail-closed), keeps direct servers direct, and relinks once proxy is restored.
      await Stores.sshProxy.clear();
      await Stores.server.clear();
      final unresolvedBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: {
          's-unresolved': jsonDecode(
            jsonEncode(
              const Spi(
                id: 's-unresolved',
                name: 'unresolved-srv',
                ssh: SshCredential(ip: '10.0.4.1', proxyId: 'p-missing-bak'),
              ).toJson(),
            ),
          ),
          's-direct-bak': jsonDecode(
            jsonEncode(
              const Spi(
                id: 's-direct-bak',
                name: 'direct-bak-srv',
                ssh: SshCredential(ip: '10.0.4.2'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: const {},
      );
      await unresolvedBackup.restoreStores(force: true);
      final restoredUnresolved = Stores.server.fetchOneRaw('s-unresolved')!;
      expect(restoredUnresolved.ssh!.proxyId, 'p-missing-bak');
      await expectLater(
        genClient(restoredUnresolved),
        throwsA(
          isA<SSHErr>().having(
            (e) => e.message,
            'message',
            contains('SSH proxy not found'),
          ),
        ),
      );
      expect(Stores.server.fetchOneRaw('s-direct-bak')!.ssh!.proxyId, isNull);

      // Restoring the missing proxy later relinks the pending server.
      final proxyFollowup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'p-missing-bak': const SshProxy(
            id: 'p-missing-bak',
            name: 'later-proxy',
            host: '10.0.0.50',
            port: 1080,
          ).toJson(),
        },
      );
      await proxyFollowup.restoreStores(force: false);
      expect(Stores.server.fetchOneRaw('s-unresolved')!.ssh!.proxyId, 'p-missing-bak');
      final pendingAfter = SqliteDb.instance.select(
        'SELECT v FROM sync_state WHERE k = ?;',
        ['${ServerStore.pendingProxySyncPrefix}s-unresolved'],
      );
      expect(pendingAfter, isEmpty);
    },
  );

  test(
    'BackupV2 resolves pending server proxies through restore ID mapping, clears pending links on backup deletion stamps, handles non-int stamps uniformly, and strips proxy creds in plaintext exports',
    () async {
      // 1. Pending server referencing remote proxy ID resolves through the
      //    restore's name-reconciled ID mapping when the mapped proxy exists.
      Stores.sshProxy.put(
        const SshProxy(
          id: 'local-corp',
          name: 'corp',
          host: '10.0.0.1',
          port: 1080,
        ),
      );
      const pendingRemapSrv = Spi(
        id: 's-pend-remap',
        name: 'pend-remap',
        ssh: SshCredential(ip: '10.0.6.1', proxyId: 'remote-corp'),
      );
      Stores.server.write(pendingRemapSrv);
      Stores.server.writeLinks(pendingRemapSrv, strict: false);
      Stores.server.dropCache();
      expect(Stores.server.fetchOneRaw('s-pend-remap')!.ssh!.proxyId, 'remote-corp');

      final remapBackup = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'remote-corp': const SshProxy(
            id: 'remote-corp',
            name: 'corp',
            host: '10.0.0.2',
            port: 1080,
          ).toJson(),
        },
      );
      await remapBackup.restoreStores(force: true);
      expect(Stores.server.fetchOneRaw('s-pend-remap')!.ssh!.proxyId, 'local-corp');
      expect(Stores.server.pendingProxyIdOf('s-pend-remap'), isNull);

      // 2. Backup deletion stamp clears pending server links even when no local
      //    ssh_proxy row or tombstone exists, while preserving pending links
      //    with neither a record nor a deletion stamp.
      await Stores.sshProxy.clear();
      await Stores.server.clear();
      const sPendDel = Spi(
        id: 's-pend-del',
        name: 'pend-del',
        ssh: SshCredential(ip: '10.0.6.2', proxyId: 'p-bak-deleted'),
      );
      const sPendKeep = Spi(
        id: 's-pend-keep',
        name: 'pend-keep',
        ssh: SshCredential(ip: '10.0.6.3', proxyId: 'p-bak-absent'),
      );
      Stores.server.write(sPendDel);
      Stores.server.writeLinks(sPendDel, strict: false);
      Stores.server.write(sPendKeep);
      Stores.server.writeLinks(sPendKeep, strict: false);
      Stores.server.dropCache();

      final delStampBackup = BackupV2(
        version: BackupV2.formatVer,
        date: SyncClock.now() + 5000,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          EntityStore.lastModKey: {'p-bak-deleted': SyncClock.now() + 5000},
        },
      );
      await delStampBackup.restoreStores(force: false);
      expect(Stores.server.fetchOneRaw('s-pend-del')!.ssh!.proxyId, isNull);
      expect(Stores.server.pendingProxyIdOf('s-pend-del'), isNull);
      expect(Stores.server.fetchOneRaw('s-pend-keep')!.ssh!.proxyId, 'p-bak-absent');
      expect(Stores.server.pendingProxyIdOf('s-pend-keep'), 'p-bak-absent');

      // ServerStore.clear removes pending proxy entries atomically with server rows.
      await Stores.server.clear();
      expect(Stores.server.pendingProxyIdOf('s-pend-keep'), isNull);

      // 2b. Newer local proxy tombstone still clears pending server links even
      //     when the backup carries an older deletion stamp for that proxy.
      await Stores.sshProxy.clear();
      Stores.sshProxy.put(
        const SshProxy(
          id: 'p-local-tomb',
          name: 'local-tomb',
          host: '10.0.0.9',
          port: 1080,
        ),
      );
      Stores.sshProxy.deleteById('p-local-tomb');
      final localTombTs = Stores.sshProxy.timestamps['p-local-tomb']!;
      final olderTombBackup = BackupV2(
        version: BackupV2.formatVer,
        date: localTombTs - 1000,
        spis: {
          's-older-tomb': jsonDecode(
            jsonEncode(
              const Spi(
                id: 's-older-tomb',
                name: 'older-tomb-srv',
                ssh: SshCredential(ip: '10.0.6.4', proxyId: 'p-local-tomb'),
              ).toJson(),
            ),
          ),
        },
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          EntityStore.lastModKey: {'p-local-tomb': localTombTs - 1000},
        },
      );
      await olderTombBackup.restoreStores(force: false);
      expect(Stores.server.fetchOneRaw('s-older-tomb')!.ssh!.proxyId, isNull);
      expect(Stores.server.pendingProxyIdOf('s-older-tomb'), isNull);

      // 3. Non-integer proxy stamps are rejected consistently by both the name
      //    planner and EntityStore.merge, preventing name collisions.
      await Stores.sshProxy.clear();
      Stores.sshProxy.put(
        const SshProxy(id: 'p-local', name: 'alpha', host: '10.0.0.1', port: 1080),
      );
      final localTs = Stores.sshProxy.timestamps['p-local']!;
      final nonIntStampBackup = BackupV2(
        version: BackupV2.formatVer,
        date: localTs + 5000,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          // Double timestamp is ignored by EntityStore.merge; planner must agree
          // so 'alpha' stays occupied and p-new receives a disambiguated name.
          'p-local': const SshProxy(
            id: 'p-local',
            name: 'gamma',
            host: '10.0.0.1',
            port: 1080,
          ).toJson(),
          'p-new': const SshProxy(
            id: 'p-new',
            name: 'alpha',
            host: '10.0.0.99',
            port: 1080,
          ).toJson(),
          EntityStore.lastModKey: {
            'p-local': (localTs + 5000).toDouble(),
            'p-new': localTs + 5000,
          },
        },
      );
      await nonIntStampBackup.restoreStores(force: false);
      expect(Stores.sshProxy.fetchOne('p-local')?.name, 'alpha');
      expect(Stores.sshProxy.fetchOne('p-new')?.name, 'alpha (p-new)');

      // 4. Plaintext export via withoutSecrets strips proxy credentials while
      //    preserving proxy routes; encrypted export keeps credentials.
      await Stores.sshProxy.clear();
      await Stores.server.clear();
      Stores.sshProxy.put(
        const SshProxy(
          id: 'p-secret',
          name: 'corp-auth',
          type: SshProxyType.socks5,
          host: 'proxy.corp.local',
          port: 1080,
          user: 'alice',
          pwd: 'top-secret-password',
        ),
      );
      Stores.server.put(
        const Spi(
          id: 's-secret-route',
          name: 'secret-route-srv',
          ssh: SshCredential(ip: '10.0.7.1', proxyId: 'p-secret'),
        ),
      );

      final loaded = await BackupV2.loadFromStore(only: const {});
      // Plaintext export strips proxy credentials via withoutSecrets() while
      // preserving the proxy host/port and server proxyId route.
      final plainBak = BackupV2.fromJsonString(
        loaded.withoutSecrets().toJsonString(),
      );
      final plainProxy = plainBak.sshProxies['p-secret'] as Map<String, dynamic>;
      expect(plainProxy['host'], 'proxy.corp.local');
      expect(plainProxy['port'], 1080);
      expect(plainProxy['user'], isNull);
      expect(plainProxy['pwd'], isNull);
      expect(
        ((plainBak.spis['s-secret-route'] as Map)['ssh'] as Map)['proxyId'],
        'p-secret',
      );

      // Encrypted export does not call withoutSecrets(), preserving credentials.
      final encProxy = loaded.sshProxies['p-secret'] as Map<String, dynamic>;
      expect(encProxy['user'], 'alice');
      expect(encProxy['pwd'], 'top-secret-password');

      // In-memory SshProxy instances inside sshProxies are also stripped by withoutSecrets().
      final inMemoryBak = BackupV2(
        version: BackupV2.formatVer,
        date: DateTime.now().millisecondsSinceEpoch,
        spis: const {},
        snippets: const {},
        keys: const {},
        container: const {},
        history: const {},
        settings: const {},
        sshProxies: {
          'p-obj': const SshProxy(
            id: 'p-obj',
            name: 'obj-proxy',
            host: '10.0.0.7',
            port: 1080,
            user: 'bob',
            pwd: 'obj-secret',
          ),
        },
      );
      final strippedObj = BackupV2.fromJsonString(
        inMemoryBak.withoutSecrets().toJsonString(),
      );
      final strippedObjMap = strippedObj.sshProxies['p-obj'] as Map<String, dynamic>;
      expect(strippedObjMap['host'], '10.0.0.7');
      expect(strippedObjMap['user'], isNull);
      expect(strippedObjMap['pwd'], isNull);
    },
  );

  test(
    'EntityRecords.write retains and restores linked servers across same-batch alias tombstone + surviving canonical proxy, and leaves them cleared on final delete',
    () {
      Map<String, Object?> serverDoc(Spi spi) => {
        'spi': jsonDecode(jsonEncode(spi.toJson())),
        'container': const <String, Object?>{},
        'pve': null,
      };

      const canon = SshProxy(
        id: 'p-canon-keep',
        name: 'canon-keep',
        host: '10.0.0.10',
        port: 1080,
      );
      Stores.sshProxy.put(canon);
      SqliteDb.instance.execute(
        'INSERT INTO sync_state (k, v) VALUES (?, ?);',
        ['alias:ssh_proxy:p-alias-del', 'p-canon-keep'],
      );
      const sKeep = Spi(
        id: 's-linked-keep',
        name: 'linked-keep',
        ssh: SshCredential(ip: '10.0.8.1', proxyId: 'p-canon-keep'),
      );
      const sChanged = Spi(
        id: 's-linked-changed',
        name: 'linked-changed',
        ssh: SshCredential(ip: '10.0.8.2', proxyId: 'p-canon-keep'),
      );
      Stores.server.put(sKeep);
      Stores.server.put(sChanged);

      // Use HLC stamps strictly newer than the local setup writes above.
      final opBaseMs = SyncClock.now() + 10000;
      String opH(int offset) =>
          syncStampOf(ms: BigInt.from(opBaseMs + offset), device: BigInt.one);

      // Same batch deletes the alias (triggering DELETE + ON DELETE SET NULL on
      // p-canon-keep) and re-writes p-canon-keep, while also switching
      // s-linked-changed to Direct.
      final updatedCanon = canon.copyWith(host: '10.0.0.11');
      final sChangedDirect = sChanged.copyWith(
        ssh: sChanged.ssh!.copyWith(proxyId: () => null),
      );
      final hAliasDel = opH(1);
      final hCanonUpdate = opH(2);
      final touched = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-alias-del', h: hAliasDel, d: null),
        (c: 'ssh_proxy', id: updatedCanon.id, h: hCanonUpdate, d: updatedCanon.toJson()),
        (c: 'server', id: sChanged.id, h: opH(3), d: serverDoc(sChangedDirect)),
      ]);
      expect(touched, contains('server'));
      // Canonical proxy update and alias deletion both persisted in store/sync state.
      Stores.sshProxy.dropCache();
      expect(Stores.sshProxy.fetchOne('p-canon-keep')?.host, '10.0.0.11');
      final aliasSyncRow = SqliteDb.instance
          .select(
            "SELECT hlc FROM sync_record WHERE c = 'ssh_proxy' AND id = ?;",
            ['p-alias-del'],
          )
          .singleOrNull;
      expect(aliasSyncRow?['hlc'], hAliasDel);
      final canonSyncRow = SqliteDb.instance
          .select(
            "SELECT hlc FROM sync_record WHERE c = 'ssh_proxy' AND id = ?;",
            ['p-canon-keep'],
          )
          .singleOrNull;
      expect(canonSyncRow?['hlc'], hCanonUpdate);
      // Unchanged server keeps its canonical proxy link; batch-changed server stays Direct.
      expect(Stores.server.fetchOneRaw('s-linked-keep')!.ssh!.proxyId, 'p-canon-keep');
      expect(Stores.server.fetchOneRaw('s-linked-changed')!.ssh!.proxyId, isNull);

      // Final tombstone with no surviving proxy leaves s-linked-keep cleared
      // and invalidates the server cache automatically.
      final touchedDel = EntityRecords.instance.write([
        (c: 'ssh_proxy', id: 'p-canon-keep', h: opH(4), d: null),
      ]);
      expect(touchedDel, contains('server'));
      expect(Stores.server.fetchOneRaw('s-linked-keep')!.ssh!.proxyId, isNull);
    },
  );
}
