import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/plugin/plugin_backup.dart';
import 'package:server_box/core/plugin/plugin_bundled.dart';
import 'package:server_box/core/plugin/plugin_store.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

void main() {
  test('PluginStore export/import filters sensitive keys and migrates plugin IDs', () async {
    final dir = await Directory.systemTemp.createTemp('plugin_backup_test_');
    addTearDown(() => dir.delete(recursive: true));

    final store = PluginStore(dir);
    await store.set('serverbox.gpu', 'prefs', 'unit', Uint8List.fromList(utf8.encode('celsius')));
    await store.set('serverbox.gpu', 'prefs', 'api_token', Uint8List.fromList(utf8.encode('secret')));
    await store.set('serverbox.gpu', 'auth', 'bearer', Uint8List.fromList(utf8.encode('secret2')));
    await store.set(
      'serverbox.gpu',
      'prefs',
      'serverLabel',
      Uint8List.fromList(utf8.encode('pve')),
      scope: 'srv-1',
    );
    await store.set('lk.cron', 'jobs', 'draft', Uint8List.fromList(utf8.encode('0 * * * *')));

    final exported = await store.exportSnapshot();
    final gpuGlobal =
        ((exported['serverbox.gpu']! as Map)['global']! as Map)['prefs']! as Map;
    expect(gpuGlobal.containsKey('unit'), isTrue);
    expect(gpuGlobal.containsKey('api_token'), isFalse);
    expect(((exported['serverbox.gpu']! as Map)['global']! as Map).containsKey('auth'), isFalse);

    final targetDir = await Directory.systemTemp.createTemp('plugin_backup_restore_');
    addTearDown(() => targetDir.delete(recursive: true));
    final target = PluginStore(targetDir);
    await target.importSnapshot(exported);
    expect(
      utf8.decode((await target.get('serverbox.gpu', 'prefs', 'unit'))!),
      'celsius',
    );
    expect(await target.get('serverbox.gpu', 'prefs', 'api_token'), isNull);
    expect(
      utf8.decode((await target.get('serverbox.gpu', 'prefs', 'serverLabel', scope: 'srv-1'))!),
      'pve',
    );

    await store.migratePlugin('lk.cron', 'serverbox.cron');
    expect(
      utf8.decode((await store.get('serverbox.cron', 'jobs', 'draft'))!),
      '0 * * * *',
    );
  });

  test('PluginBackup roundtrips dismissed state and excludes permissions', () async {
    final dir = await Directory.systemTemp.createTemp('plugin_backup_meta_');
    addTearDown(() => dir.delete(recursive: true));
    final tracker = BundledPluginTracker(dir.path);
    await tracker.markDismissed('serverbox.iperf');

    final snap = await PluginBackup.exportSnapshot(rootDir: dir);
    expect(snap['dismissed'], ['serverbox.iperf']);
    expect(snap.containsKey('approvedPermissions'), isFalse);

    final restoreDir = await Directory.systemTemp.createTemp('plugin_backup_meta_r_');
    addTearDown(() => restoreDir.delete(recursive: true));
    await PluginBackup.restoreSnapshot(
      {
        ...snap,
        'approvedPermissions': ['process', 'root'],
      },
      rootDir: restoreDir,
    );
    expect(
      await BundledPluginTracker(restoreDir.path).loadDismissed(),
      {'serverbox.iperf'},
    );

    expect(PluginBackup.normalizeCatalogUrl('ftp://bad.example/index.json'), isNull);
    expect(
      PluginBackup.normalizeCatalogUrl('https://example.com/plugins/index.json'),
      'https://example.com/plugins/index.json',
    );

    final bak = BackupV2(
      version: BackupV2.formatVer,
      date: 1,
      spis: const {},
      snippets: const {},
      keys: const {},
      container: const {},
      history: const {},
      settings: const {},
      plugins: snap,
    );
    final decoded = BackupV2.fromJson(bak.toJson());
    expect(decoded.plugins['dismissed'], ['serverbox.iperf']);
  });

  test('PluginBackup remaps legacy lk.* aliases with serverbox.* precedence and clears catalog URL', () async {
    await openTestDb();
    addTearDown(closeTestDb);
    final setting = Stores.setting;

    setting.pluginCustomCatalogUrl.put('https://custom.example/index.json');
    final dir = await Directory.systemTemp.createTemp('plugin_backup_alias_');
    addTearDown(() => dir.delete(recursive: true));

    await PluginBackup.restoreSnapshot(
      {
        'schema': PluginBackup.schemaVersion,
        'updatedAtMs': 500,
        'customCatalogUrl': '',
        'cardPlacements': {
          'lk.cron': 'hidden',
          'serverbox.cron': 'inline',
          'lk.gpu': 'card',
        },
        'dismissed': ['lk.iperf'],
        'store': {
          'lk.cron': {
            'global': {
              'prefs': {
                'k': {'v': base64Encode(utf8.encode('legacy')), 'u': 1},
              },
            },
          },
          'serverbox.cron': {
            'global': {
              'prefs': {
                'k': {'v': base64Encode(utf8.encode('current')), 'u': 2},
              },
            },
          },
          'lk.gpu': {
            'global': {
              'prefs': {
                'unit': {'v': base64Encode(utf8.encode('C')), 'u': 1},
              },
            },
          },
        },
      },
      rootDir: dir,
    );

    expect(setting.pluginCustomCatalogUrl.fetch(), '');
    expect(setting.pluginCardPlacements.fetch(), {
      'serverbox.cron': 'inline',
      'serverbox.gpu': 'card',
    });
    expect(
      await BundledPluginTracker(dir.path).loadDismissed(),
      {'serverbox.iperf'},
    );
    final store = PluginStore(dir);
    expect(
      utf8.decode((await store.get('serverbox.cron', 'prefs', 'k'))!),
      'current',
    );
    expect(
      utf8.decode((await store.get('serverbox.gpu', 'prefs', 'unit'))!),
      'C',
    );

    // Non-string customCatalogUrl in a corrupt backup must not throw or wipe local value.
    setting.pluginCustomCatalogUrl.put('https://keep.example/index.json');
    await PluginBackup.restoreSnapshot(
      {'customCatalogUrl': 12345},
      rootDir: dir,
    );
    expect(
      setting.pluginCustomCatalogUrl.fetch(),
      'https://keep.example/index.json',
    );

    // lacksLocal compares pluginStateUpdatedAtMs against remote updatedAtMs.
    setting.pluginStateUpdatedAtMs.put(1000);
    expect(PluginBackup.lacksLocal({'updatedAtMs': 500}), isTrue);
    expect(PluginBackup.lacksLocal({'updatedAtMs': 1500}), isFalse);
  });

  test('PluginStore importSnapshot tolerates corrupt shapes and accepts entries within quota', () async {
    final dir = await Directory.systemTemp.createTemp('plugin_store_quota_');
    addTearDown(() => dir.delete(recursive: true));
    final store = PluginStore(dir, maxStoreBytes: 64);

    await store.importSnapshot({
      'serverbox.gpu': {
        'global': {
          'p': {
            'a': {'v': base64Encode(utf8.encode('1234567890')), 'u': 1},
            'bad': {'v': '!!!not-base64!!!', 'u': 1},
            'huge': {'v': base64Encode(utf8.encode('x' * 200)), 'u': 1},
            'b': {'v': base64Encode(utf8.encode('ok')), 'u': 2},
          },
          'corruptBucket': 'not-a-map',
        },
        'scoped': 'not-a-map',
      },
    });
    expect(utf8.decode((await store.get('serverbox.gpu', 'p', 'a'))!), '1234567890');
    expect(utf8.decode((await store.get('serverbox.gpu', 'p', 'b'))!), 'ok');
    expect(await store.get('serverbox.gpu', 'p', 'huge'), isNull);
  });

  test('PluginStore exportSnapshot shares maxPluginBytes across global and scoped data', () async {
    final dir = await Directory.systemTemp.createTemp('plugin_store_budget_');
    addTearDown(() => dir.delete(recursive: true));
    final store = PluginStore(dir);
    // Each entry costs ~90B with base64 + JSON overhead estimate.
    final payload = Uint8List.fromList(utf8.encode('123456789012345'));
    await store.set('serverbox.gpu', 'p', 'g1', payload);
    await store.set('serverbox.gpu', 'p', 's1', payload, scope: 'srv-1');

    final exported = await store.exportSnapshot(maxPluginBytes: 100);
    final gpu = exported['serverbox.gpu'] as Map<String, Object?>?;
    final hasGlobal = gpu?.containsKey('global') ?? false;
    final hasScoped = gpu?.containsKey('scoped') ?? false;
    expect(hasGlobal && hasScoped, isFalse);
  });

  test('PluginStore migratePlugin rolls back newly staged files on action failure and serializes concurrent barriers', () async {
    final dir = await Directory.systemTemp.createTemp('plugin_store_migrate_');
    addTearDown(() => dir.delete(recursive: true));
    final store = PluginStore(dir);
    final payload = Uint8List.fromList(utf8.encode('keep'));
    await store.set('lk.gpu', 'p', 'k', payload);
    await store.set('lk.gpu', 'p', 's', payload, scope: 'srv-1');

    await expectLater(
      store.migratePlugin(
        'lk.gpu',
        'serverbox.gpu',
        overwrite: true,
        action: (_, _) async => throw StateError('install failed'),
      ),
      throwsStateError,
    );
    expect(await store.get('serverbox.gpu', 'p', 'k'), isNull);
    expect(await store.get('serverbox.gpu', 'p', 's', scope: 'srv-1'), isNull);
    expect(utf8.decode((await store.get('lk.gpu', 'p', 'k'))!), 'keep');

    // Once commit() runs (canonical install succeeded), later cleanup failure
    // must preserve the migrated destination files for recovery.
    await expectLater(
      store.migratePlugin(
        'lk.gpu',
        'serverbox.gpu',
        overwrite: true,
        action: (_, commit) async {
          commit();
          throw StateError('legacy cleanup failed');
        },
      ),
      throwsStateError,
    );
    expect(utf8.decode((await store.get('serverbox.gpu', 'p', 'k'))!), 'keep');
    expect(
      utf8.decode((await store.get('serverbox.gpu', 'p', 's', scope: 'srv-1'))!),
      'keep',
    );

    // Overlapping migratePlugin + deletePlugin must run mutually exclusively.
    final events = <String>[];
    final gate = Completer<void>();
    final m1 = store.migratePlugin(
      'lk.gpu',
      'serverbox.gpu',
      action: (deleteLegacy, commit) async {
        events.add('m1-start');
        commit();
        await gate.future;
        await deleteLegacy();
        events.add('m1-end');
      },
    );
    await Future<void>.delayed(Duration.zero);
    final d1 = store.deletePlugin('lk.gpu').then((_) => events.add('d1'));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(events, ['m1-start']);
    gate.complete();
    await Future.wait([m1, d1]);
    expect(events, ['m1-start', 'm1-end', 'd1']);
    expect(await store.get('lk.gpu', 'p', 'k'), isNull);
    expect(utf8.decode((await store.get('serverbox.gpu', 'p', 'k'))!), 'keep');
  });
}
