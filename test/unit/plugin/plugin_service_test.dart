import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/plugin/plugin_bundled.dart';
import 'package:server_box/core/plugin/plugin_catalog.dart';
import 'package:server_box/core/plugin/plugin_dev_server.dart';
import 'package:server_box/core/plugin/plugin_hooks.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/plugin/plugin_store.dart';
import 'package:server_box/core/plugin/plugin_web_preview.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugin_store.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/agent/plugin_tools.dart';
import 'package:server_box/view/page/plugin/error.dart';

import '../../helpers/test_db.dart';

final class _FakeCancelHandle implements PluginCancelHandle {
  final Completer<void> _cancelled = Completer<void>();
  @override
  bool isCancelled = false;
  bool disposed = false;

  @override
  Future<void> get onCancel => _cancelled.future;

  @override
  void cancel() {
    isCancelled = true;
    if (!_cancelled.isCompleted) _cancelled.complete();
  }

  @override
  void dispose() {
    cancel();
    disposed = true;
  }
}

final class _FakeFfiAdapter implements PluginFfiAdapter {
  int initCalls = 0;
  String? lastInvokeResult;
  final List<ffi.PluginHookEvent> dispatchedHooks = [];
  ffi.PluginHookEvent? lastHookEvent;
  Future<String> Function(
    ffi.PluginInvokeRequest req,
    PluginCancelHandle cancel,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  )? onInvokeCancellable;

  @override
  Future<void> init(String rootDir) async => initCalls++;

  @override
  Future<ffi.PluginEventCursor> subscribeEvents() =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginPreview> inspectFsba(List<int> bytes, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginPreview> inspectDevDir(String dir, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> installFsba(
    List<int> bytes,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
    List<String>? preApprovedPermissions,
    bool? initialEnabled,
  }) => throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> mountDevDir(
    String dir,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
  }) => throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> reload(String id, String locale) =>
      throw UnimplementedError();

  @override
  Future<ffi.PluginInfo> approvePermissions(
    String id,
    String locale, {
    List<String>? expectedPermissions,
  }) => throw UnimplementedError();

  @override
  Future<void> setEnabled(String id, bool enabled) async {}

  @override
  Future<void> remove(String id) async {}

  @override
  Future<List<ffi.PluginInfo>> list(String locale) async => const [];

  @override
  Future<bool> hasKnownId(String id) async => false;

  @override
  Future<bool> hasLiveOrUnresolvedDev(String id) async => false;

  @override
  Future<String> invoke(
    ffi.PluginInvokeRequest req,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) async {
    await hostCall(
      ffi.PluginHostCall.storeSet(
        bucket: PluginStore.defaultBucket,
        key: 'k',
        value: Uint8List.fromList(utf8.encode('"v"')),
      ),
    );
    final got = await hostCall(
      const ffi.PluginHostCall.storeGet(
        bucket: PluginStore.defaultBucket,
        key: 'k',
      ),
    );
    lastInvokeResult = switch (got) {
      ffi.PluginHostReply_OptionalBytes(:final value) when value != null =>
        utf8.decode(value),
      _ => null,
    };
    return jsonEncode({'type': 'text', 'text': 'hello'});
  }

  @override
  PluginCancelHandle createCancelHandle() => _FakeCancelHandle();

  @override
  Future<String> invokeCancellable(
    ffi.PluginInvokeRequest req,
    PluginCancelHandle cancel,
    FutureOr<ffi.PluginHostReply> Function(ffi.PluginHostCall) hostCall,
  ) {
    final cb = onInvokeCancellable;
    if (cb != null) return cb(req, cancel, hostCall);
    return invoke(req, hostCall);
  }

  @override
  Future<List<String>> dispatchHook(
    ffi.PluginHookEvent event,
    FutureOr<ffi.PluginHostReply> Function(String pluginId, ffi.PluginHostCall)
    hostCall, {
    String? targetId,
    List<String>? excludedPlugins,
  }) async {
    dispatchedHooks.add(event);
    lastHookEvent = event;
    await hostCall(
      'example.uptime',
      ffi.PluginHostCall.storeSet(
        bucket: PluginStore.defaultBucket,
        key: 'hook_ran',
        value: Uint8List.fromList(utf8.encode('true')),
      ),
    );
    return const ['example.uptime'];
  }

  @override
  Future<int> trimIdleInstances(Duration maxAge) async => 0;

  @override
  Future<bool> hasProbePlugins() async => false;

  @override
  Future<ffi.PluginProbeBatch?> planSshProbes({
    required String targetId,
    required String targetOs,
    required bool focused,
    List<String>? excludedPlugins,
  }) async => null;

  @override
  Future<ffi.PluginProbeRunSummary> completeSshProbes({
    required ffi.PluginProbeBatch batch,
    required Uint8List stdout,
    required String targetId,
    List<String>? excludedPlugins,
    required FutureOr<ffi.PluginHostReply> Function(
      String pluginId,
      ffi.PluginHostCall,
    )
    hostCall,
  }) async => ffi.PluginProbeRunSummary(
    parsedPlugins: const [],
    failedPlugins: const [],
    timings: const [],
    metricsRevision: BigInt.zero,
  );

  @override
  Future<ffi.PluginProbeRunSummary> runLocalProbes({
    required String targetId,
    required String targetOs,
    required bool focused,
    List<String>? excludedPlugins,
    required FutureOr<ffi.PluginHostReply> Function(
      String pluginId,
      ffi.PluginHostCall,
    )
    hostCall,
  }) async => ffi.PluginProbeRunSummary(
    parsedPlugins: const [],
    failedPlugins: const [],
    timings: const [],
    metricsRevision: BigInt.zero,
  );

  @override
  Future<void> removeProbeTarget(String targetId) async {}

  @override
  String validateUiJson(String jsonStr) => jsonStr;
}

void main() {
  test('pluginOsMatches mirrors Rust TargetOs::matches_str', () {
    expect(pluginOsMatches(const [], 'linux'), isTrue);
    expect(pluginOsMatches(const ['linux', 'macos'], 'macos'), isTrue);
    expect(pluginOsMatches(const ['darwin'], 'macos'), isTrue);
    expect(pluginOsMatches(const ['linux', 'macos'], 'freebsd'), isFalse);
    expect(pluginOsMatches(const ['freebsd'], 'bsd'), isTrue);
    expect(pluginOsMatches(const ['bsd'], 'bsd'), isTrue);
    expect(pluginOsMatches(const ['bsd'], 'openbsd'), isTrue);
    expect(pluginOsMatches(const ['bsd'], 'freebsd'), isFalse);
    expect(pluginOsMatches(const ['macos'], 'bsd'), isFalse);
    expect(pluginOsMatches(const ['other'], 'plan9'), isTrue);
  });

  group('PluginStore', () {
    late Directory tmp;
    late DateTime clock;
    late PluginStore store;

    Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));
    String? decode(Uint8List? b) => b == null ? null : utf8.decode(b);

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('sbm_plugin_store_test_');
      clock = DateTime.utc(2026, 12, 16, 12, 0, 0);
      store = PluginStore(tmp, maxStoreBytes: 64 * 1024, now: () => clock);
    });

    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('renameScope moves data and retainScopes prunes orphans', () async {
      await store.set('lk.a', 'default', 'k', bytes('old-id'), scope: 'srv-old');
      await store.set('lk.b', 'default', 'k', bytes('gone'), scope: 'srv-gone');
      await store.set('lk.b', 'default', 'k', bytes('kept'), scope: 'srv-kept');
      await store.set('lk.b', 'default', 'k', bytes('global'));

      await store.renameScope('srv-old', 'srv-new');
      expect(await store.get('lk.a', 'default', 'k', scope: 'srv-old'), isNull);
      expect(
        decode(await store.get('lk.a', 'default', 'k', scope: 'srv-new')),
        'old-id',
      );

      await store.retainScopes(() => const ['srv-new', 'srv-kept']);
      final reopened = PluginStore(tmp, maxStoreBytes: 64 * 1024, now: () => clock);
      expect(await reopened.get('lk.b', 'default', 'k', scope: 'srv-gone'), isNull);
      expect(
        decode(await reopened.get('lk.b', 'default', 'k', scope: 'srv-kept')),
        'kept',
      );
      expect(
        decode(await reopened.get('lk.a', 'default', 'k', scope: 'srv-new')),
        'old-id',
      );
      expect(decode(await reopened.get('lk.b', 'default', 'k')), 'global');

      // A scope becoming live between scan and barrier acquisition must survive.
      var call = 0;
      await store.retainScopes(() {
        call++;
        return call == 1 ? const ['srv-kept'] : const ['srv-kept', 'srv-new'];
      });
      expect(
        decode(await store.get('lk.a', 'default', 'k', scope: 'srv-new')),
        'old-id',
      );
    });

    test('LRU eviction keeps data readable from disk', () async {
      for (var i = 0; i < store.maxCachedSlots + 8; i++) {
        await store.set('lk.lru', 'default', 'k', bytes('v$i'), scope: 's$i');
      }
      for (var i = 0; i < store.maxCachedSlots + 8; i++) {
        expect(decode(await store.get('lk.lru', 'default', 'k', scope: 's$i')), 'v$i');
      }
    });

    test('large payloads round-trip through isolate encode/decode', () async {
      final big = Uint8List.fromList(List.generate(48 * 1024, (i) => i % 251));
      await store.set('lk.big', 'default', 'k', big);
      final reopened = PluginStore(tmp, maxStoreBytes: 64 * 1024, now: () => clock);
      expect(await reopened.get('lk.big', 'default', 'k'), big);
    });

    test('persists, serializes concurrent writes, and cleans up', () async {
      await Future.wait([
        store.set('example.uptime', 'default', 'a', bytes('1')),
        store.set('example.uptime', 'default', 'b', bytes('2')),
        store.set('example.uptime', 'cache', 'c', bytes('3')),
      ]);
      final reopened = PluginStore(tmp, maxStoreBytes: 64 * 1024, now: () => clock);
      expect(decode(await reopened.get('example.uptime', 'default', 'a')), '1');
      expect(decode(await reopened.get('example.uptime', 'default', 'b')), '2');
      expect(decode(await reopened.get('example.uptime', 'cache', 'c')), '3');
      expect(await reopened.get('example.uptime', 'default', 'c'), isNull);

      await reopened.delete('example.uptime', 'default', 'a');
      expect(await reopened.get('example.uptime', 'default', 'a'), isNull);

      expect(await reopened.clearBucket('example.uptime', 'cache'), 1);
      expect(await reopened.get('example.uptime', 'cache', 'c'), isNull);
      expect(decode(await reopened.get('example.uptime', 'default', 'b')), '2');

      await reopened.deletePlugin('example.uptime');
      expect(await reopened.get('example.uptime', 'default', 'b'), isNull);
    });

    test('supports TTL expiry, prefix listing, and usage accounting', () async {
      await store.set('example.uptime', 'cache', 'a_1', bytes('one'), ttlSecs: 10);
      await store.set('example.uptime', 'cache', 'a_2', bytes('two'));
      await store.set('example.uptime', 'cache', 'b_1', bytes('three'));

      final listed = await store.listEntries(
        'example.uptime',
        'cache',
        prefix: 'a_',
        limit: 10,
      );
      expect(listed.map((e) => e.key).toList(), ['a_1', 'a_2']);

      final usageBefore = await store.usage('example.uptime');
      expect(usageBefore.usedBytes, greaterThan(0));
      expect(usageBefore.maxBytes, 64 * 1024);

      clock = clock.add(const Duration(seconds: 11));
      expect(await store.get('example.uptime', 'cache', 'a_1'), isNull);
      final listedAfter = await store.listEntries(
        'example.uptime',
        'cache',
        prefix: 'a_',
        limit: 10,
      );
      expect(listedAfter.map((e) => e.key).toList(), ['a_2']);
    });

    test('isolates scoped stores per server and deletes all scopes with plugin', () async {
      await store.set('serverbox.benchmark', 'default', 'runs_v1', bytes('server-a'), scope: 'srv-a');
      await store.set('serverbox.benchmark', 'default', 'runs_v1', bytes('server-b'), scope: 'srv-b');
      await store.set('serverbox.benchmark', 'default', 'runs_v1', bytes('global'));

      final reopened = PluginStore(tmp, maxStoreBytes: 64 * 1024, now: () => clock);
      expect(decode(await reopened.get('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-a')), 'server-a');
      expect(decode(await reopened.get('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-b')), 'server-b');
      expect(decode(await reopened.get('serverbox.benchmark', 'default', 'runs_v1')), 'global');

      await reopened.delete('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-a');
      expect(await reopened.get('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-a'), isNull);
      expect(decode(await reopened.get('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-b')), 'server-b');

      await reopened.deletePlugin('serverbox.benchmark');
      expect(await reopened.get('serverbox.benchmark', 'default', 'runs_v1', scope: 'srv-b'), isNull);
      expect(await reopened.get('serverbox.benchmark', 'default', 'runs_v1'), isNull);
    });

    test('rejects invalid ids, invalid buckets/keys, and oversized payloads', () async {
      await expectLater(
        store.set('../escape', 'default', 'k', bytes('v')),
        throwsArgumentError,
      );
      await expectLater(
        store.set('example.uptime', '', 'k', bytes('v')),
        throwsArgumentError,
      );
      await expectLater(
        store.set('example.uptime', 'default', 'bad\nkey', bytes('v')),
        throwsArgumentError,
      );
      await expectLater(
        store.set('example.uptime', 'default', 'bad\u0085key', bytes('v')),
        throwsArgumentError,
      );
      await expectLater(
        store.set('example.uptime', 'default', 'k', bytes('v'), ttlSecs: -1),
        throwsArgumentError,
      );
      await expectLater(
        store.set(
          'example.uptime',
          'default',
          'k',
          bytes('v'),
          ttlSecs: PluginStore.maxTtlSecs + 1,
        ),
        throwsArgumentError,
      );
      await store.set('example.uptime', 'default', 'small', bytes('ok'));
      await expectLater(
        store.set(
          'example.uptime',
          'default',
          'huge',
          Uint8List(64 * 1024 + 1),
        ),
        throwsA(isA<PluginStorageFullException>()),
      );
      expect(decode(await store.get('example.uptime', 'default', 'small')), 'ok');
      expect(await store.get('example.uptime', 'default', 'huge'), isNull);
    });

    test('enforces encoded file size cap against small-key amplification', () async {
      final tiny = PluginStore(
        tmp,
        maxStoreBytes: 64 * 1024,
        maxEncodedBytes: 256,
        now: () => clock,
      );
      await tiny.set('example.amp', 'default', 'k0', bytes(''));
      await expectLater(() async {
        for (var i = 1; i < 40; i++) {
          await tiny.set('example.amp', 'default', 'k$i', bytes(''));
        }
      }, throwsA(isA<PluginStorageFullException>()));
      expect(decode(await tiny.get('example.amp', 'default', 'k0')), '');
    });

    test('serializes deletePlugin barrier against concurrent scoped ops', () async {
      await store.set('example.race', 'default', 'k', bytes('old'), scope: 'srv-a');
      final delFuture = store.deletePlugin('example.race');
      final readAfter = store.get('example.race', 'default', 'k', scope: 'srv-a');
      await delFuture;
      expect(await readAfter, isNull);
    });

    test('propagates read I/O errors without caching empty state', () async {
      final storeDir = Directory('${tmp.path}/store');
      await storeDir.create(recursive: true);
      final badPath = Directory('${storeDir.path}/example.broken.json');
      await badPath.create();

      await expectLater(
        store.get('example.broken', 'default', 'k'),
        throwsA(isA<FileSystemException>()),
      );
      await expectLater(
        store.set('example.broken', 'default', 'k', bytes('v')),
        throwsA(isA<FileSystemException>()),
      );

      await badPath.delete();
      await File('${storeDir.path}/example.broken.json').writeAsString(
        jsonEncode({
          'v': 1,
          'buckets': {
            'default': {
              'k': {'v': base64Encode(utf8.encode('saved')), 'u': 1},
            },
          },
        }),
      );
      expect(decode(await store.get('example.broken', 'default', 'k')), 'saved');
    });
  });

  group('PluginUiNode', () {
    test('parses nested camelCase nodes and rejects unknown types', () {
      final raw = jsonEncode({
        'type': 'column',
        'spacing': 12,
        'children': [
          {
            'type': 'card',
            'title': 'Host',
            'children': [
              {'type': 'stat', 'label': 'CPU', 'value': '15%', 'tone': 'success'},
              {'type': 'kvRow', 'label': 'OS', 'value': 'Linux', 'monospace': true},
              {
                'type': 'listTile',
                'title': 'Restart',
                'leadingIcon': 'refresh',
                'trailingText': 'Now',
                'actionId': 'restart',
              },
            ],
          },
          {'type': 'button', 'id': 'refresh', 'label': 'Refresh', 'primary': true},
        ],
      });
      final root = PluginUiNode.parseJson(raw);
      expect(root, isA<PluginUiColumn>());
      final card = (root as PluginUiColumn).children.first as PluginUiCard;
      final tile = card.children[2] as PluginUiListTile;
      expect(tile.leadingIcon, 'refresh');
      expect(tile.trailingText, 'Now');
      expect(tile.actionId, 'restart');
      expect(
        () => PluginUiNode.parseJson('{"type":"bogus"}'),
        throwsFormatException,
      );
    });

    test('parses table, tabs, select, and divider primitives', () {
      final raw = jsonEncode({
        'type': 'column',
        'children': [
          {
            'type': 'tabs',
            'id': 'section',
            'selected': 'procs',
            'options': [
              {'value': 'overview', 'label': 'Overview'},
              {'value': 'procs', 'label': 'Processes'},
            ],
          },
          {'type': 'divider'},
          {
            'type': 'table',
            'columns': ['PID', 'CMD'],
            'rows': [
              ['1', 'init'],
              ['42', 'sshd'],
            ],
          },
          {
            'type': 'select',
            'id': 'sort',
            'label': 'Sort by',
            'value': 'cpu',
            'options': [
              {'value': 'cpu', 'label': 'CPU'},
              {'value': 'mem', 'label': 'Memory'},
            ],
          },
        ],
      });
      final root = PluginUiNode.parseJson(raw) as PluginUiColumn;
      expect(root.children, hasLength(4));
      final tabs = root.children[0] as PluginUiTabs;
      expect(tabs.id, 'section');
      expect(tabs.selected, 'procs');
      expect(tabs.options.map((o) => o.value), ['overview', 'procs']);
      expect(root.children[1], isA<PluginUiDivider>());
      final table = root.children[2] as PluginUiTable;
      expect(table.columns, ['PID', 'CMD']);
      expect(table.rows, hasLength(2));
      final select = root.children[3] as PluginUiSelect;
      expect(select.id, 'sort');
      expect(select.label, 'Sort by');
      expect(select.value, 'cpu');
      expect(select.options, hasLength(2));

      final gridRaw = jsonEncode({
        'type': 'grid',
        'columns': 2,
        'spacing': 8,
        'children': [
          {
            'type': 'chipGroup',
            'id': 'tags',
            'multi': true,
            'selected': ['prod'],
            'options': [
              {'value': 'prod', 'label': 'Prod'},
              {'value': 'edge', 'label': 'Edge'},
            ],
          },
        ],
      });
      final grid = PluginUiNode.parseJson(gridRaw) as PluginUiGrid;
      expect(grid.columns, 2);
      final chips = grid.children.first as PluginUiChipGroup;
      expect(chips.multi, isTrue);
      expect(chips.selected, ['prod']);
    });
  });

  group('PluginService', () {
    test('serializes concurrent init, bridges KV, and maps storageFull', () async {
      final tmp = await Directory.systemTemp.createTemp('sbm_plugin_svc_test_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final fake = _FakeFfiAdapter();
      final svc = PluginService(ffiAdapter: fake);
      await Future.wait([svc.init(rootDir: tmp), svc.init(rootDir: tmp)]);
      expect(fake.initCalls, 1);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ui = await svc.invokeUi(
        container: container,
        pluginId: 'example.uptime',
        method: 'card',
      );
      expect(ui, isA<PluginUiText>());
      expect((ui as PluginUiText).text, 'hello');
      expect(fake.lastInvokeResult, '"v"');

      final fullReply = await svc.handleHostCall(
        container: container,
        pluginId: 'example.uptime',
        serverId: null,
        call: ffi.PluginHostCall.storeSet(
          bucket: PluginStore.defaultBucket,
          key: 'big',
          value: Uint8List(PluginStore.maxValueBytes + 1),
        ),
      );
      expect(fullReply, isA<ffi.PluginHostReply_ResourceExhausted>());

      final listReply = await svc.handleHostCall(
        container: container,
        pluginId: 'example.uptime',
        serverId: null,
        call: const ffi.PluginHostCall.storeList(
          bucket: PluginStore.defaultBucket,
          limit: 10,
        ),
      );
      expect(listReply, isA<ffi.PluginHostReply_StoreEntries>());
      expect(
        (listReply as ffi.PluginHostReply_StoreEntries).entries
            .map((e) => e.key)
            .toList(),
        ['k'],
      );

      final usageReply = await svc.handleHostCall(
        container: container,
        pluginId: 'example.uptime',
        serverId: null,
        call: const ffi.PluginHostCall.storeUsage(),
      );
      expect(usageReply, isA<ffi.PluginHostReply_StoreUsage>());
      expect(
        (usageReply as ffi.PluginHostReply_StoreUsage).usedBytes > BigInt.zero,
        isTrue,
      );

      final clearReply = await svc.handleHostCall(
        container: container,
        pluginId: 'example.uptime',
        serverId: null,
        call: const ffi.PluginHostCall.storeClearBucket(
          bucket: PluginStore.defaultBucket,
        ),
      );
      expect(clearReply, isA<ffi.PluginHostReply_Count>());
      expect((clearReply as ffi.PluginHostReply_Count).value, BigInt.one);

      final badHttp = await svc.handleHostCall(
        container: container,
        pluginId: 'example.uptime',
        serverId: null,
        call: const ffi.PluginHostCall.httpFetch(
          method: 'GET',
          url: 'file:///etc/passwd',
          headers: [],
          timeoutSecs: 5,
        ),
      );
      expect(badHttp, isA<ffi.PluginHostReply_InvalidArgument>());

      final fired = await svc.dispatchHook(
        container: container,
        event: const ffi.PluginHookEvent.serverConnected(
          serverId: 'srv-1',
          transport: 'ssh',
        ),
        serverId: 'srv-1',
      );
      expect(fired, ['example.uptime']);
      expect(
        fake.lastHookEvent,
        const ffi.PluginHookEvent.serverConnected(
          serverId: 'srv-1',
          transport: 'ssh',
        ),
      );
      expect(
        utf8.decode(
          (await svc.store.get(
            'example.uptime',
            PluginStore.defaultBucket,
            'hook_ran',
            scope: 'srv-1',
          ))!,
        ),
        'true',
      );
      expect(
        await svc.store.get(
          'example.uptime',
          PluginStore.defaultBucket,
          'hook_ran',
          scope: 'srv-2',
        ),
        isNull,
      );
    });

    test('downloadFsba validates scheme, downloads bytes, and enforces size cap', () async {
      final svc = PluginService(ffiAdapter: _FakeFfiAdapter());
      await expectLater(
        svc.downloadFsba('file:///tmp/evil.fsba'),
        throwsFormatException,
      );

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      server.listen((req) async {
        if (req.uri.path == '/redir') {
          req.response.statusCode = 302;
          req.response.headers.set('location', '/ok.fsba');
          await req.response.close();
          return;
        }
        if (req.uri.path == '/bad-scheme') {
          req.response.statusCode = 302;
          req.response.headers.set('location', 'file:///etc/passwd');
          await req.response.close();
          return;
        }
        if (req.uri.path == '/ok.fsba') {
          req.response.statusCode = 200;
          req.response.add([0x1f, 0x8b, 0x08, 0x00]);
          await req.response.close();
          return;
        }
        if (req.uri.path == '/huge.fsba') {
          req.response.statusCode = 200;
          final chunk = List<int>.filled(1024 * 1024, 0x41);
          try {
            for (var i = 0; i < 25; i++) {
              req.response.add(chunk);
              await req.response.flush();
            }
            await req.response.close();
          } catch (_) {
            // Client aborted once size cap tripped.
          }
          return;
        }
        req.response.statusCode = 404;
        await req.response.close();
      });

      final base = 'http://127.0.0.1:${server.port}';
      final bytes = await svc.downloadFsba('$base/ok.fsba');
      expect(bytes, [0x1f, 0x8b, 0x08, 0x00]);

      final redirected = await svc.downloadFsba('$base/redir');
      expect(redirected, [0x1f, 0x8b, 0x08, 0x00]);

      await expectLater(
        svc.downloadFsba('$base/bad-scheme'),
        throwsFormatException,
      );
      await expectLater(
        svc.downloadFsba('$base/missing'),
        throwsFormatException,
      );
      await expectLater(
        svc.downloadFsba('$base/huge.fsba'),
        throwsA(isA<ffi.PluginBridgeError_PackageTooLarge>()),
      );
    });

    test('formats typed PluginBridgeError variants exhaustively', () {
      expect(
        formatPluginBridgeError(const ffi.PluginBridgeError.badSignature()),
        contains('signature'),
      );
      expect(
        formatPluginBridgeError(
          const ffi.PluginBridgeError.idMismatch(
            expected: 'a.b',
            actual: 'c.d',
          ),
        ),
        contains('c.d'),
      );
      expect(
        formatPluginBridgeError(
          const ffi.PluginBridgeError.permissionsChanged(),
        ),
        contains('permissions changed'),
      );
      expect(
        formatPluginBridgeError(
          const ffi.PluginBridgeError.superseded(id: 'a.b'),
        ),
        contains('a.b'),
      );
    });
  });

  group('PluginStore (Riverpod)', () {
    test('isolates per-key updates with O(1) revision, evaluates derived DAG, and preserves state on hot reload', () {
      const sid = 'test-session-1';
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final rows = [
        {'pid': 1, 'cmd': 'systemd', 'kind': 'system', 'cpu': 1.2},
        {'pid': 42, 'cmd': 'nginx worker', 'kind': 'app', 'cpu': 18.5},
        {'pid': 99, 'cmd': 'postgres', 'kind': 'app', 'cpu': 7.4},
      ];
      final spec = PluginUiSpec(
        initialState: {
          'rows': rows,
          'query': '',
          'kind': 'all',
          'sortKey': 'cpu',
          'sortDesc': true,
          'unrelated': 'stay',
        },
        derived: const [
          PluginUiDerived(
            id: 'visibleRows',
            source: 'rows',
            ops: [
              PluginUiDerivedFilterEq(
                field: 'kind',
                valueKey: 'kind',
                ignoreValues: ['all'],
              ),
              PluginUiDerivedSearch(
                queryKey: 'query',
                fields: ['cmd', 'pid'],
              ),
              PluginUiDerivedSort(
                fieldKey: 'sortKey',
                descKey: 'sortDesc',
                numeric: true,
              ),
            ],
          ),
          PluginUiDerived(
            id: 'visibleCount',
            source: 'visibleRows',
            ops: [PluginUiDerivedCount()],
          ),
          PluginUiDerived(
            id: 'totalCpu',
            source: 'visibleRows',
            ops: [PluginUiDerivedSum(field: 'cpu')],
          ),
        ],
        root: const PluginUiDivider(),
      );

      final notifier = container.read(pluginStoreProvider(sid).notifier);
      notifier.mountSpec(spec);

      var unrelatedNotifies = 0;
      container.listen(pluginKeyProvider((sid, 'unrelated')), (_, _) {
        unrelatedNotifies++;
      });

      // Sorted descending by CPU: nginx (18.5), postgres (7.4), systemd (1.2).
      final initialRows =
          container.read(pluginValueProvider((sid, 'visibleRows'))).value
              as List<Object?>;
      expect(initialRows.map((r) => (r! as Map)['pid']), [42, 99, 1]);
      expect(
        container.read(pluginValueProvider((sid, 'visibleCount'))).value,
        3,
      );

      // Local search + filterEq mutate without touching `unrelated` listeners.
      notifier.setLocal('kind', 'app');
      expect(
        container.read(pluginValueProvider((sid, 'visibleCount'))).value,
        2,
      );
      notifier.setLocal('query', 'ngi');
      final matched =
          container.read(pluginValueProvider((sid, 'visibleRows'))).value
              as List<Object?>;
      expect(matched, hasLength(1));
      expect((matched.first! as Map)['cmd'], 'nginx worker');
      expect(
        container.read(pluginValueProvider((sid, 'totalCpu'))).value,
        closeTo(18.5, 0.01),
      );
      expect(unrelatedNotifies, 0);

      // Stateful Hot Reload preserves user's `query` and `kind` while adding new key.
      final specV2 = PluginUiSpec(
        initialState: {
          ...spec.initialState,
          'newFeatureFlag': true,
        },
        derived: spec.derived,
        root: const PluginUiDivider(),
      );
      notifier.mountSpec(specV2, preserveState: true);
      expect(container.read(pluginKeyProvider((sid, 'query'))).value, 'ngi');
      expect(container.read(pluginKeyProvider((sid, 'kind'))).value, 'app');
      expect(
        container.read(pluginKeyProvider((sid, 'newFeatureFlag'))).value,
        isTrue,
      );

      // sliceKeys only sends requested keys, never giant unrelated arrays.
      expect(notifier.sliceKeys(const ['query', 'kind']), {
        'query': 'ngi',
        'kind': 'app',
      });
    });
  });

  group('PluginAgentTools', () {
    test('builds valid tool names, filters disabled plugins, and maps effect by permissions', () {
      ffi.PluginInfo makeInfo(
        String id, {
        required bool enabled,
        required List<String> approved,
      }) => ffi.PluginInfo(
        id: id,
        version: '1.0.0',
        title: id,
        description: null,
        glyph: 'code',
        tone: 'teal',
        permissions: approved,
        os: const [],
        approvedPermissions: approved,
        pendingPermissions: const [],
        signer: null,
        wasmDigest: 'd',
        generation: BigInt.one,
        enabled: enabled,
        isDev: false,
        hasNativeUi: false,
        hasServerCard: false,
        hasProbes: false,
        hasHooks: false,
        subscribedHooks: const [],
        hasWebUi: false,
        methods: const [
          ffi.PluginMethodInfo(
            kind: ffi.PluginExportKind.api,
            name: 'status',
            params: [],
          ),
          ffi.PluginMethodInfo(
            kind: ffi.PluginExportKind.ui,
            name: 'spec',
            params: [],
          ),
        ],
        sourcePath: '/tmp/p',
      );

      final tools = PluginAgentTools.buildForPlugins([
        makeInfo('example.readonly', enabled: true, approved: const ['status']),
        makeInfo('example.exec', enabled: true, approved: const ['process']),
        makeInfo('example.off', enabled: false, approved: const ['status']),
      ]);

      expect(tools, hasLength(2));
      expect(tools[0].name, 'plugin_example__readonly__status');
      expect(tools[0].effect(const {}), LlmEffect.change);
      expect(tools[1].name, 'plugin_example__exec__status');
      expect(tools[1].effect(const {}), LlmEffect.danger);

      // Distinct publisher/name splits must never collide.
      expect(
        PluginAgentTools.makeToolName('pub_a.b', 'run'),
        isNot(PluginAgentTools.makeToolName('pub.a_b', 'run')),
      );

      final longName = PluginAgentTools.makeToolName(
        'very_long_publisher_name.very_long_plugin_identifier',
        'extremely_long_exported_method_name',
      );
      expect(longName.length, lessThanOrEqualTo(64));
      expect(RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(longName), isTrue);
    });
  });

  group('PluginDevServer', () {
    test('defaults to loopback bind address when allowNetwork is omitted', () async {
      final server = PluginDevServer();
      await server.start(onReload: (_) => throw UnimplementedError());
      addTearDown(server.stop);

      expect(server.isRunning, isTrue);
      expect(server.bindHost, '127.0.0.1');
      expect(server.endpoints.single.label, 'Local');
      expect(server.endpoints.single.host, '127.0.0.1');
    });

    test('enforces Bearer token, rejects Origin header, and reloads valid .fsba', () async {
      final server = PluginDevServer();
      List<int>? receivedBytes;
      await server.start(
        address: InternetAddress.loopbackIPv4,
        onReload: (bytes) async {
          receivedBytes = bytes;
          return ffi.PluginInfo(
            id: 'example.demo',
            version: '1.0.1',
            title: 'Demo',
            description: null,
            glyph: 'code',
            tone: 'teal',
            permissions: const ['status'],
            os: const [],
            approvedPermissions: const [],
            pendingPermissions: const ['status'],
            signer: null,
            wasmDigest: 'abc',
            generation: BigInt.from(2),
            enabled: true,
            isDev: false,
            hasNativeUi: true,
            hasServerCard: false,
            hasProbes: false,
            hasHooks: false,
            subscribedHooks: const [],
            hasWebUi: false,
            methods: const [],
            sourcePath: '/tmp/demo.fsba',
          );
        },
      );
      addTearDown(server.stop);

      final client = HttpClient();
      addTearDown(client.close);
      final uri = Uri.parse('http://127.0.0.1:${server.port}/reload');

      // 401 without token
      final r1 = await (await client.postUrl(uri)).close();
      expect(r1.statusCode, 401);
      await r1.drain<void>();

      // 403 when Origin header is present
      final req2 = await client.postUrl(uri);
      req2.headers.set('Origin', 'https://evil.example');
      req2.headers.set('Authorization', 'Bearer ${server.token}');
      final r2 = await req2.close();
      expect(r2.statusCode, 403);
      await r2.drain<void>();

      // 200 with valid Bearer token
      final req3 = await client.postUrl(uri);
      req3.headers.set('Authorization', 'Bearer ${server.token}');
      req3.add([1, 2, 3, 4]);
      final r3 = await req3.close();
      expect(r3.statusCode, 200);
      final body = jsonDecode(await utf8.decodeStream(r3)) as Map<String, Object?>;
      expect(body['id'], 'example.demo');
      expect(body['generation'], 2);
      expect(receivedBytes, [1, 2, 3, 4]);
    });

    test('streams real-time logs over authenticated /logs WebSocket', () async {
      final server = PluginDevServer();
      final logCtrl = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(logCtrl.close);
      await server.start(
        address: InternetAddress.loopbackIPv4,
        logStream: logCtrl.stream,
        onReload: (_) => throw UnimplementedError(),
      );
      addTearDown(server.stop);

      final ws = await WebSocket.connect(
        'ws://127.0.0.1:${server.port}/logs',
        headers: {'Authorization': 'Bearer ${server.token}'},
      );
      addTearDown(ws.close);

      final firstMsg = ws.first;
      logCtrl.add({'pluginId': 'example.demo', 'level': 'info', 'message': 'hi'});
      final received = jsonDecode(await firstMsg as String) as Map<String, Object?>;
      expect(received['pluginId'], 'example.demo');
      expect(received['message'], 'hi');
      expect(server.recentLogs, isNotEmpty);

      // Oversized log payloads with short message + huge extra field must not
      // throw RangeError, and stop() must clear cached recentLogs.
      logCtrl.add({
        'pluginId': 'p' * 200,
        'level': 'warn',
        'message': 'm' * 2500,
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(server.recentLogs.last['message'].toString().length, lessThan(1100));

      expect(PluginDevServer.isTailscaleIpv4('100.102.186.20'), isTrue);
      expect(PluginDevServer.isTailscaleIpv4('100.64.abc.999'), isFalse);
      expect(PluginDevServer.isTailscaleIpv4('192.168.31.79'), isFalse);

      // Unauthenticated and duplicate Authorization headers must return 401, not 500.
      final client = HttpClient();
      addTearDown(client.close);
      final logsUri = Uri.parse('http://127.0.0.1:${server.port}/logs');
      final noAuth = await (await client.getUrl(logsUri)).close();
      expect(noAuth.statusCode, 401);
      await noAuth.drain<void>();

      final dupReq = await client.getUrl(logsUri);
      dupReq.headers.add('Authorization', 'Bearer ${server.token}');
      dupReq.headers.add('Authorization', 'Bearer extra');
      final dupResp = await dupReq.close();
      expect(dupResp.statusCode, 401);
      await dupResp.drain<void>();

      await server.stop();
      expect(server.recentLogs, isEmpty);
    });
  });

  group('PluginCatalog', () {
    test('parses standalone catalog JSON, blocks invalid ids, verifies sha256, and compares SemVer 2.0', () async {
      final base = Uri.parse('https://plugins.example.com/catalog.json');
      final validBytes = Uint8List.fromList([1, 2, 3, 4]);
      final validSha = crypto.sha256.convert(validBytes).toString();
      final bytes = utf8.encode(jsonEncode({
        'apps': [
          {
            'id': 'example.demo',
            'version': '1.2.0',
            'sha256': validSha,
            'manifest': {
              'title': {'en': 'Demo', 'zh': '演示'},
              'permissions': ['status'],
            },
            'signed_by': 'serverbox-2026',
          },
          {
            'id': '../../escape',
            'version': '1.0.0',
            'title': 'Escape',
          },
          {
            'id': 'insecure.downgrade',
            'version': '1.0.0',
            'title': 'Downgraded',
            'url': 'http://evil.example/a.fsba',
          },
        ],
      }));
      final entries = PluginCatalog.parseBytes(bytes, base, locale: 'zh-CN');
      expect(entries, hasLength(1));
      expect(entries.first.id, 'example.demo');
      expect(entries.first.title, '演示');
      expect(entries.first.sha256, validSha);
      expect(entries.first.downloadUrl, 'https://plugins.example.com/example.demo.fsba');
      expect(entries.first.signedBy, 'serverbox-2026');

      // Verify SemVer 2.0.0 pre-release & +build metadata handling.
      expect(PluginCatalog.isUpdateAvailable('1.2.0', '1.1.9'), isTrue);
      expect(PluginCatalog.isUpdateAvailable('1.2.0', '1.2.0-rc.1'), isTrue);
      expect(PluginCatalog.isUpdateAvailable('1.2.0-beta.2', '1.2.0-beta.1'), isTrue);
      expect(PluginCatalog.isUpdateAvailable('1.2.0+20261210', '1.1.0+1'), isTrue);
      expect(PluginCatalog.isUpdateAvailable('1.2.0', '1.2.0+build1'), isFalse);
      expect(PluginCatalog.isUpdateAvailable('1.1.0', '1.2.0'), isFalse);

      // Verify SHA-256 enforcement during downloadAndVerify.
      final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(http.close);
      http.listen((req) async {
        req.response.statusCode = 200;
        req.response.add(req.uri.path == '/good.fsba' ? validBytes : [9, 9, 9]);
        await req.response.close();
      });
      final svc = PluginService(ffiAdapter: _FakeFfiAdapter());
      addTearDown(svc.dispose);
      final goodEntry = PluginCatalogEntry(
        id: 'example.demo',
        version: '1.2.0',
        title: 'Demo',
        downloadUrl: 'http://127.0.0.1:${http.port}/good.fsba',
        sha256: validSha,
      );
      expect(await PluginCatalog.downloadAndVerify(svc, goodEntry), validBytes);

      final badEntry = PluginCatalogEntry(
        id: 'example.demo',
        version: '1.2.0',
        title: 'Demo',
        downloadUrl: 'http://127.0.0.1:${http.port}/tampered.fsba',
        sha256: validSha,
      );
      await expectLater(
        PluginCatalog.downloadAndVerify(svc, badEntry),
        throwsFormatException,
      );
    });

    test('filters catalog entries by hosts and kind', () {
      final base = Uri.parse('https://plugins.example.com/index.json');
      final mixed = utf8.encode(jsonEncode({
        'plugins': [
          {'id': 'acme.monitor_only', 'version': '1.0.0', 'hosts': ['monitor']},
          {'id': 'acme.web_legacy', 'version': '1.0.0', 'kind': 'web'},
          {'id': 'acme.dual', 'version': '1.0.0', 'hosts': ['app', 'monitor']},
          {'id': 'acme.bad', 'version': '1.0.0', 'hosts': ['cli']},
        ],
      }));
      final entries = PluginCatalog.parseBytes(mixed, base);
      expect(entries.map((e) => e.id).toList(), ['acme.dual']);

      final monitorOnly = utf8.encode(jsonEncode({
        'plugins': [
          {'id': 'acme.monitor_only', 'version': '1.0.0', 'hosts': ['monitor']},
        ],
      }));
      expect(PluginCatalog.parseBytes(monitorOnly, base), isEmpty);

      final invalidOnly = utf8.encode(jsonEncode({
        'plugins': [
          {'id': 'acme.bad', 'version': '1.0.0', 'hosts': ['cli']},
        ],
      }));
      expect(() => PluginCatalog.parseBytes(invalidOnly, base), throwsFormatException);
    });

    test('parses glyph/tone/os/size, survives cross-origin 302, enforces official signing, and falls back across mirrors', () async {
      final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(http.close);
      final sha = 'a' * 64;
      http.listen((req) async {
        if (req.uri.path == '/primary/index.json') {
          // Non-empty index whose entries are all invalid (or unsigned when
          // official signature is required) must fall back to the next mirror.
          req.response.statusCode = 200;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'schema': 1,
            'plugins': [
              {
                'id': 'serverbox.gpu',
                'version': '9.9.9',
                'url': 'http://[::1',
                'sha256': sha,
                'signedBy': 'serverbox-2026',
              },
              {
                'id': 'lk.unsigned',
                'version': '0.1.0',
                'url': 'lk.unsigned-0.1.0.fsba',
                'sha256': sha,
              },
            ],
          }));
          await req.response.close();
          return;
        }
        if (req.uri.path == '/releases/download/plugins-latest/index.json') {
          // Simulate GitHub Releases cross-origin 302 to presigned storage URL.
          req.response.statusCode = 302;
          req.response.headers.set(
            HttpHeaders.locationHeader,
            'http://localhost:${http.port}/github-production-release-asset/12345/uuid-index?sp=r&sig=secret',
          );
          await req.response.close();
          return;
        }
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'schema': 1,
          'plugins': [
            {
              'id': 'serverbox.gpu',
              'version': '0.2.0',
              'url': 'serverbox.gpu-0.2.0.fsba',
              'sha256': sha,
              'size': 155000,
              'glyph': 'memory',
              'tone': 'violet',
              'os': ['linux', 'windows'],
              'signedBy': 'serverbox-2026',
              'title': {'en': 'GPU', 'zh': '显卡'},
            },
          ],
        }));
        await req.response.close();
      });

      final svc = PluginService(ffiAdapter: _FakeFfiAdapter());
      addTearDown(svc.dispose);
      final primary = 'http://127.0.0.1:${http.port}/primary/index.json';
      final fallback =
          'http://127.0.0.1:${http.port}/releases/download/plugins-latest/index.json';
      final res = await PluginCatalog.fetchWithFallback(
        svc,
        [primary, fallback],
        locale: 'zh',
        requireOfficialSignature: true,
      );
      expect(res.sourceUrl, fallback);
      expect(res.entries, hasLength(1));
      final entry = res.entries.first;
      expect(entry.id, 'serverbox.gpu');
      expect(entry.title, '显卡');
      expect(entry.glyph, 'memory');
      expect(entry.tone, 'violet');
      expect(entry.os, ['linux', 'windows']);
      expect(entry.size, 155000);
      expect(entry.hasTrustedFirstPartyClaim, isTrue);
      // Relative URL must resolve against the release endpoint (not the
      // cross-origin presigned storage redirect target).
      expect(
        entry.downloadUrl,
        'http://127.0.0.1:${http.port}/releases/download/plugins-latest/serverbox.gpu-0.2.0.fsba',
      );
    });
  });

  group('PluginWebPreviewServer', () {
    test('normalizes ui paths, blocks symlinked ui/ & gzip bombs, and sets strict headers', () async {
      expect(PluginWebPreviewServer.normalizeUiPath('ui/index.html'), 'index.html');
      expect(PluginWebPreviewServer.normalizeUiPath('ui/../manifest.json'), isNull);
      expect(PluginWebPreviewServer.normalizeUiPath('backend.wasm'), isNull);

      final tmp = await Directory.systemTemp.createTemp('sbm_web_preview_test_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      // Symlinked ui/ directory pointing outside plugin root must be refused.
      final outside = await Directory('${tmp.path}/outside').create();
      await File('${outside.path}/index.html').writeAsString('<h1>secret</h1>');
      final pluginDir = await Directory('${tmp.path}/plugin').create();
      await Link('${pluginDir.path}/ui').create(outside.path);
      await expectLater(
        PluginWebPreviewServer.loadUiAssets(pluginDir.path),
        throwsFormatException,
      );

      // Valid .fsba archive loads ui/index.html cleanly.
      final arc = Archive()
        ..addFile(ArchiveFile.bytes('ui/index.html', utf8.encode('<h1>fsba</h1>')));
      final tarBytes = TarEncoder().encode(arc);
      final gzBytes = gzip.encode(tarBytes);
      final fsbaFile = File('${tmp.path}/good.fsba');
      await fsbaFile.writeAsBytes(gzBytes);
      final loaded = await PluginWebPreviewServer.loadUiAssets(fsbaFile.path);
      expect(utf8.decode(loaded['index.html']!), '<h1>fsba</h1>');

      final preview = PluginWebPreviewServer();
      addTearDown(preview.stop);
      final uri = await preview.serveAssets(loaded);

      final client = HttpClient();
      addTearDown(client.close);

      // Missing/wrong token returns 404 without CORS wildcard.
      final bad = await (await client.getUrl(uri.replace(path: '/wrong/index.html'))).close();
      expect(bad.statusCode, 404);
      expect(bad.headers.value('access-control-allow-origin'), isNull);
      await bad.drain<void>();

      // Valid tokenized URL returns 200 with strict sandbox CSP, no-referrer, and CORS for ES modules.
      final ok = await (await client.getUrl(uri)).close();
      expect(ok.statusCode, 200);
      expect(ok.headers.value('content-type'), 'text/html; charset=utf-8');
      expect(ok.headers.value('x-content-type-options'), 'nosniff');
      expect(ok.headers.value('referrer-policy'), 'no-referrer');
      expect(ok.headers.value('access-control-allow-origin'), '*');
      expect(ok.headers.value('content-security-policy'), contains('sandbox allow-scripts'));
      expect(await utf8.decodeStream(ok), '<h1>fsba</h1>');
    });
  });

  group('PluginHookDispatcher', () {
    test('skips when pluginsProvider is uninitialized and throttles status hooks', () async {
      final dispatcher = PluginHookDispatcher();
      final fake = _FakeFfiAdapter();
      final svc = PluginService(ffiAdapter: fake);
      final tmp = await Directory.systemTemp.createTemp('sbm_hook_test_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
      await svc.init(rootDir: tmp);

      // Container without pluginsProvider touched must not eagerly boot plugins.
      final cold = ProviderContainer(
        overrides: [pluginServiceProvider.overrideWithValue(svc)],
      );
      addTearDown(cold.dispose);
      await dispatcher.onServerRefreshed(
        container: cold,
        serverId: 'srv-1',
        justConnected: true,
        transport: 'ssh',
      );
      expect(fake.dispatchedHooks, isEmpty);

      // Warm container with an enabled plugin exporting hooks dispatches cleanly.
      final warm = ProviderContainer(
        overrides: [
          pluginServiceProvider.overrideWithValue(svc),
          pluginsProvider.overrideWith(
            () => _FixedPluginsNotifier(
              PluginsState(
                plugins: [
                  ffi.PluginInfo(
                    id: 'example.hooked',
                    version: '1.0.0',
                    title: 'Hooked',
                    description: null,
                    glyph: 'code',
                    tone: 'teal',
                    permissions: const ['status'],
                    os: const [],
                    approvedPermissions: const ['status'],
                    pendingPermissions: const [],
                    signer: null,
                    wasmDigest: 'd',
                    generation: BigInt.one,
                    enabled: true,
                    isDev: false,
                    hasNativeUi: false,
                    hasServerCard: false,
                    hasProbes: false,
                    hasHooks: true,
                    subscribedHooks: const [
                      ffi.PluginHookKind.serverConnected,
                      ffi.PluginHookKind.serverStatus,
                    ],
                    hasWebUi: false,
                    methods: const [],
                    sourcePath: '/tmp/h',
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      addTearDown(warm.dispose);
      await warm.read(pluginsProvider.future);

      await dispatcher.onServerRefreshed(
        container: warm,
        serverId: 'srv-1',
        justConnected: true,
        transport: 'ssh',
      );
      // Second immediate refresh should throttle `serverStatus` and not fire connected.
      await dispatcher.onServerRefreshed(
        container: warm,
        serverId: 'srv-1',
        justConnected: false,
        transport: 'ssh',
      );
      expect(fake.dispatchedHooks, const [
        ffi.PluginHookEvent.serverConnected(
          serverId: 'srv-1',
          transport: 'ssh',
        ),
        ffi.PluginHookEvent.serverStatus(
          serverId: 'srv-1',
          transport: 'ssh',
        ),
      ]);

      // Disposed container must be ignored without throwing unhandled StateError.
      warm.dispose();
      await dispatcher.onServerRefreshed(
        container: warm,
        serverId: 'srv-2',
        justConnected: true,
        transport: 'ssh',
      );
    });
    test('startJob streams job.line output and propagates cancellation', () async {
      final tmp = await Directory.systemTemp.createTemp('plugin_job_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final fake = _FakeFfiAdapter();
      final lines = <String>[];
      final gate = Completer<void>();

      fake.onInvokeCancellable = (req, cancel, hostCall) async {
        expect(req.kind, ffi.PluginExportKind.job);
        expect(req.method, 'reindex');
        await hostCall(const ffi.PluginHostCall.jobLine(text: 'step 1'));
        await hostCall(const ffi.PluginHostCall.jobLine(text: 'step 2'));
        await gate.future;
        if (cancel.isCancelled) {
          throw const ffi.PluginBridgeError.cancelled();
        }
        return jsonEncode({'ok': true});
      };

      final svc = PluginService(ffiAdapter: fake);
      await svc.init(rootDir: tmp);
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final session = svc.startJob(
        container: container,
        pluginId: 'acme.demo',
        method: 'reindex',
        onLine: lines.add,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(lines, ['step 1', 'step 2']);

      session.cancel.cancel();
      gate.complete();
      await expectLater(
        session.result,
        throwsA(isA<ffi.PluginBridgeError_Cancelled>()),
      );
      session.cancel.dispose();
    });

    test('BundledPluginTracker respects dismissal, supports upgrades, and excludes demos', () async {
      // Never ship example/demo plugins in release bundled assets.
      expect(
        kBundledPlugins.where((d) => d.id.startsWith('example.')),
        isEmpty,
      );

      final tmp = await Directory.systemTemp.createTemp('plugin_bundled_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final tracker = BundledPluginTracker(tmp.path);
      const def = BundledPluginDef(
        id: 'serverbox.cron',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.cron.fsba',
      );

      // Fresh install -> seed bundled plugin.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: null,
          installedIsDev: false,
        ),
        isTrue,
      );
      // Older installed version (0.1.0) -> upgrade to bundled 0.2.0.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.1.0',
          installedIsDev: false,
        ),
        isTrue,
      );
      // User already updated bundled plugin to a newer version (0.3.0) via
      // catalog / .fsba -> NEVER downgrade back to bundled 0.2.0.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.3.0',
          installedIsDev: false,
        ),
        isFalse,
      );
      // Same version -> no redundant reinstall.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.2.0',
          installedIsDev: false,
        ),
        isFalse,
      );
      // Dev mount -> never overwrite.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.1.0',
          installedIsDev: true,
        ),
        isFalse,
      );

      // Installed copy signed by another key (or bundled unsigned) -> skip.
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.1.0',
          installedIsDev: false,
          installedSigner: 'key-a',
          bundledSigner: null,
        ),
        isFalse,
      );
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.1.0',
          installedIsDev: false,
          installedSigner: 'key-a',
          bundledSigner: 'key-b',
        ),
        isFalse,
      );
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: const {},
          installedVersion: '0.1.0',
          installedIsDev: false,
          installedSigner: 'key-a',
          bundledSigner: 'key-a',
        ),
        isTrue,
      );

      await tracker.markDismissed('serverbox.cron');
      final dismissed = await tracker.loadDismissed();
      expect(dismissed, {'serverbox.cron'});
      expect(
        BundledPluginTracker.shouldSeed(
          def: def,
          dismissed: dismissed,
          installedVersion: null,
          installedIsDev: false,
        ),
        isFalse,
      );
      await tracker.clearDismissed('serverbox.cron');
      expect(await tracker.loadDismissed(), isEmpty);

      expect(await tracker.loadAutoGranted(), isEmpty);
      await tracker.markAutoGranted('serverbox.benchmark');
      expect(await tracker.loadAutoGranted(), {'serverbox.benchmark'});
    });

    test('ensureBundledPlugins auto-grants only fresh bundled installs, preserving existing installs', () async {
      final tmp = await Directory.systemTemp.createTemp('plugin_seed_autogrant_');
      addTearDown(() => tmp.delete(recursive: true));

      const defFresh = BundledPluginDef(
        id: 'serverbox.benchmark',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.benchmark.fsba',
      );
      const defExistingSame = BundledPluginDef(
        id: 'serverbox.cron',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.cron.fsba',
      );
      const defExistingUpgrade = BundledPluginDef(
        id: 'serverbox.users',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.users.fsba',
      );
      const defUnresolvedInstalled = BundledPluginDef(
        id: 'serverbox.process',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.process.fsba',
      );
      const defUnresolvedDev = BundledPluginDef(
        id: 'serverbox.firewall',
        version: '0.2.0',
        assetPath: 'assets/plugins/serverbox.firewall.fsba',
      );

      final installed = <String, ffi.PluginInfo>{
        // Pre-existing equal-version install with pending permission (could be
        // a prior user revocation or an unrecorded non-bundled sideload).
        'serverbox.cron': _stubPluginInfo(
          id: 'serverbox.cron',
          version: '0.2.0',
          permissions: const ['process'],
          pendingPermissions: const ['process'],
        ),
        // Pre-existing older-version install without an auto-grant ledger entry.
        'serverbox.users': _stubPluginInfo(
          id: 'serverbox.users',
          version: '0.1.0',
          permissions: const ['process'],
          pendingPermissions: const ['process'],
        ),
      };
      final installApprovals = <String, bool>{};
      var approveCalls = 0;

      final fake = _SeedFfiAdapter(
        onList: (_) async => installed.values.toList(),
        onHasKnownId: (id) async =>
            installed.containsKey(id) ||
            id == 'serverbox.process' ||
            id == 'serverbox.firewall',
        onHasLiveOrUnresolvedDev: (id) async =>
            installed.containsKey(id) || id == 'serverbox.firewall',
        onInstallFsba: (bytes, locale, approvePermissions) async {
          final id = utf8.decode(bytes);
          installApprovals[id] = approvePermissions;
          final info = _stubPluginInfo(
            id: id,
            version: '0.2.0',
            permissions: const ['process'],
            approvedPermissions: approvePermissions ? const ['process'] : const [],
            pendingPermissions: approvePermissions ? const [] : const ['process'],
          );
          installed[id] = info;
          return info;
        },
        onApprovePermissions: (id) async {
          approveCalls++;
          return installed[id]!;
        },
      );

      final svc = PluginService(
        ffiAdapter: fake,
        bundledDefs: const [
          defFresh,
          defExistingSame,
          defExistingUpgrade,
          defUnresolvedInstalled,
          defUnresolvedDev,
        ],
        bundledLoader: (path) async {
          final id = path.split('/').last.replaceAll('.fsba', '');
          return Uint8List.fromList(utf8.encode(id));
        },
      );
      await svc.init(rootDir: tmp);
      await svc.ensureBundledPlugins(locale: 'en');

      expect(installApprovals['serverbox.benchmark'], isTrue);
      expect(installApprovals.containsKey('serverbox.cron'), isFalse);
      expect(installApprovals['serverbox.users'], isFalse);
      // Pre-ledger unresolved installed record recovers without silent auto-approval.
      expect(installApprovals['serverbox.process'], isFalse);
      // Unresolved dev mount is never clobbered by bundled seeding.
      expect(installApprovals.containsKey('serverbox.firewall'), isFalse);
      expect(approveCalls, 0);
      expect(installed['serverbox.benchmark']!.pendingPermissions, isEmpty);
      expect(installed['serverbox.cron']!.pendingPermissions, ['process']);
      expect(installed['serverbox.users']!.pendingPermissions, ['process']);
      expect(installed['serverbox.process']!.pendingPermissions, ['process']);
      expect(installed.containsKey('serverbox.firewall'), isFalse);
    });

    test('ensureBundledPlugins cleans up legacy lk.* and avoids auto-granting added permissions', () async {
      final tmp = await Directory.systemTemp.createTemp('sb_legacy_mig_');
      addTearDown(() => tmp.delete(recursive: true));

      final tracker = BundledPluginTracker(tmp.path);
      await tracker.markDismissed('serverbox.iperf');

      const defInstalled = BundledPluginDef(
        id: 'serverbox.cron',
        version: '0.2.3',
        assetPath: 'assets/plugins/serverbox.cron.fsba',
      );
      const defDismissed = BundledPluginDef(
        id: 'serverbox.iperf',
        version: '0.2.3',
        assetPath: 'assets/plugins/serverbox.iperf.fsba',
      );
      const defAddedPerms = BundledPluginDef(
        id: 'serverbox.gpu',
        version: '0.2.2',
        assetPath: 'assets/plugins/serverbox.gpu.fsba',
      );

      final installed = <String, ffi.PluginInfo>{
        'serverbox.cron': _stubPluginInfo(
          id: 'serverbox.cron',
          version: '0.2.3',
          permissions: const ['process'],
          approvedPermissions: const ['process'],
        ),
        'lk.cron': _stubPluginInfo(
          id: 'lk.cron',
          version: '0.2.2',
          permissions: const ['process'],
          approvedPermissions: const ['process'],
        ),
        'lk.iperf': _stubPluginInfo(
          id: 'lk.iperf',
          version: '0.2.2',
          permissions: const ['process'],
          approvedPermissions: const ['process'],
        ),
        'lk.gpu': _stubPluginInfo(
          id: 'lk.gpu',
          version: '0.2.1',
          permissions: const ['status'],
          approvedPermissions: const ['status'],
        ),
      };
      final removed = <String>[];
      final installApprovals = <String, bool>{};
      final installPreGrants = <String, List<String>?>{};
      final fake = _SeedFfiAdapter(
        onList: (_) async => installed.values.toList(),
        onInspectFsba: (bytes, locale) async => const ffi.PluginPreview(
          id: 'serverbox.gpu',
          version: '0.2.2',
          title: 'GPU',
          glyph: 'memory',
          tone: 'teal',
          permissions: ['status', 'process'],
          os: ['linux'],
          hasWebUi: false,
        ),
        onRemove: (id) async {
          removed.add(id);
          installed.remove(id);
        },
        onInstallFsba: (bytes, locale, approvePermissions) async {
          final id = utf8.decode(bytes);
          installApprovals[id] = approvePermissions;
          final info = _stubPluginInfo(
            id: id,
            version: '0.2.2',
            permissions: const ['status', 'process'],
            approvedPermissions: approvePermissions ? const ['status', 'process'] : const [],
            pendingPermissions: approvePermissions ? const [] : const ['status', 'process'],
          );
          installed[id] = info;
          return info;
        },
        onPreApprovedCaptured: (id, grants) => installPreGrants[id] = grants,
        onApprovePermissions: (id) async => installed[id]!,
      );

      final svc = PluginService(
        ffiAdapter: fake,
        bundledDefs: const [defInstalled, defDismissed, defAddedPerms],
        bundledLoader: (path) async {
          final id = path.split('/').last.replaceAll('.fsba', '');
          return Uint8List.fromList(utf8.encode(id));
        },
      );
      addTearDown(svc.dispose);
      await svc.init(rootDir: tmp);
      await svc.ensureBundledPlugins(locale: 'en');

      expect(removed, containsAll(['lk.cron', 'lk.iperf', 'lk.gpu']));
      expect(installApprovals['serverbox.gpu'], isFalse);
      expect(installPreGrants['serverbox.gpu'], ['status']);
      expect(installed.containsKey('serverbox.iperf'), isFalse);
      expect(await tracker.loadDismissed(), {'serverbox.iperf'});
    });

    test('ensureBundledPlugins migrates legacy lk.* pluginAllowedServers with serverbox.* precedence', () async {
      await openTestDb();
      addTearDown(closeTestDb);
      Stores.setting.pluginAllowedServers.put({
        'lk.cron': <String>[],
        'lk.gpu': ['srv-old'],
        'serverbox.gpu': ['srv-new'],
      });
      final tmp = await Directory.systemTemp.createTemp('sb_legacy_scope_');
      addTearDown(() => tmp.delete(recursive: true));
      final fake = _SeedFfiAdapter(
        onList: (_) async => const [],
        onInstallFsba: (bytes, locale, approvePermissions) async =>
            throw UnimplementedError(),
        onApprovePermissions: (id) async => throw UnimplementedError(),
      );
      final svc = PluginService(
        ffiAdapter: fake,
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.cron',
            version: '0.2.3',
            assetPath: 'assets/plugins/serverbox.cron.fsba',
          ),
        ],
        bundledLoader: (_) async => null,
      );
      addTearDown(svc.dispose);
      await svc.init(rootDir: tmp);
      await svc.ensureBundledPlugins(locale: 'en');
      // Legacy keys stay restricted until the legacy plugin is actually retired.
      expect(Stores.setting.pluginAllowedServers.fetch(), {
        'lk.cron': <String>[],
        'lk.gpu': ['srv-old'],
        'serverbox.cron': <String>[],
        'serverbox.gpu': ['srv-new'],
      });
      expect(svc.allowedServersFor('serverbox.cron'), isEmpty);
      expect(svc.isServerAllowed('serverbox.cron', 'srv-1'), isFalse);
      expect(svc.isServerAllowed('lk.cron', 'srv-1'), isFalse);

      // Verify non-sensitive StoreSet bumps pluginStateUpdatedAtMs while sensitive keys do not.
      final container = ProviderContainer();
      addTearDown(container.dispose);
      Stores.setting.pluginStateUpdatedAtMs.put(10);
      await svc.handleHostCall(
        container: container,
        pluginId: 'serverbox.gpu',
        serverId: 'srv-new',
        call: ffi.PluginHostCall.storeSet(
          bucket: 'prefs',
          key: 'api_token',
          value: Uint8List.fromList(utf8.encode('secret')),
        ),
      );
      expect(Stores.setting.pluginStateUpdatedAtMs.fetch(), 10);
      await svc.handleHostCall(
        container: container,
        pluginId: 'serverbox.gpu',
        serverId: 'srv-new',
        call: ffi.PluginHostCall.storeSet(
          bucket: 'prefs',
          key: 'unit',
          value: Uint8List.fromList(utf8.encode('C')),
        ),
      );
      final afterFirstWrite = Stores.setting.pluginStateUpdatedAtMs.fetch();
      expect(afterFirstWrite, greaterThan(10));

      // Re-writing identical bytes or deleting a missing key must not bump timestamp.
      await svc.handleHostCall(
        container: container,
        pluginId: 'serverbox.gpu',
        serverId: 'srv-new',
        call: ffi.PluginHostCall.storeSet(
          bucket: 'prefs',
          key: 'unit',
          value: Uint8List.fromList(utf8.encode('C')),
        ),
      );
      await svc.handleHostCall(
        container: container,
        pluginId: 'serverbox.gpu',
        serverId: 'srv-new',
        call: const ffi.PluginHostCall.storeDelete(
          bucket: 'prefs',
          key: 'missing',
        ),
      );
      expect(Stores.setting.pluginStateUpdatedAtMs.fetch(), afterFirstWrite);

      // Verify probe scheduling forwards excludedPlugins and records per-plugin timing.
      final probeFake = _ProbeTestFfiAdapter();
      final probeSvc = PluginService(ffiAdapter: probeFake);
      addTearDown(probeSvc.dispose);
      await probeSvc.init(rootDir: tmp);
      await probeSvc.runScheduledLocalProbes(
        container: container,
        serverId: 'srv-new',
        targetOs: 'linux',
      );
      expect(
        probeFake.lastExcludedPlugins,
        unorderedEquals(['lk.cron', 'lk.gpu', 'serverbox.cron']),
      );
      expect(
        probeSvc.diagnostics.callsFor('serverbox.process').single.durationMs,
        7,
      );
    });

    test('ensureBundledPlugins cleans up legacy lk.* when same-version serverbox.* is skipped by live signer check', () async {
      await openTestDb();
      addTearDown(closeTestDb);
      Stores.setting.pluginAllowedServers.put({'lk.gpu': ['srv-1']});
      Stores.setting.pluginCardPlacements.put({'lk.gpu': 'hidden'});
      final tmp = await Directory.systemTemp.createTemp('sb_legacy_same_ver_');
      addTearDown(() => tmp.delete(recursive: true));
      final installed = <String, ffi.PluginInfo>{
        'lk.gpu': _stubPluginInfo(
          id: 'lk.gpu',
          version: '0.2.2',
          permissions: const ['status'],
          approvedPermissions: const ['status'],
        ),
        'serverbox.gpu': _stubPluginInfo(
          id: 'serverbox.gpu',
          version: '0.2.2',
          permissions: const ['status'],
          approvedPermissions: const ['status'],
          signer: 'serverbox-2026',
        ),
      };
      final removed = <String>[];
      final fake = _SeedFfiAdapter(
        onList: (_) async => installed.values.toList(),
        onInspectFsba: (_, _) async => const ffi.PluginPreview(
          id: 'serverbox.gpu',
          version: '0.2.2',
          title: 'GPU',
          glyph: 'memory',
          tone: 'teal',
          permissions: ['status'],
          os: [],
          signer: 'serverbox-2026',
          hasWebUi: false,
        ),
        onInstallFsba: (bytes, locale, approvePermissions) async =>
            throw StateError('should not reinstall same-version signed plugin'),
        onApprovePermissions: (id) async => throw UnimplementedError(),
        onRemove: (id) async {
          removed.add(id);
          installed.remove(id);
        },
      );
      final svc = PluginService(
        ffiAdapter: fake,
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.gpu',
            version: '0.2.2',
            assetPath: 'assets/plugins/serverbox.gpu.fsba',
          ),
        ],
        bundledLoader: (_) async => Uint8List.fromList([1, 2, 3]),
      );
      addTearDown(svc.dispose);
      await svc.init(rootDir: tmp);
      await svc.ensureBundledPlugins(locale: 'en');

      expect(removed, ['lk.gpu']);
      expect(Stores.setting.pluginAllowedServers.fetch(), {
        'serverbox.gpu': ['srv-1'],
      });
      expect(Stores.setting.pluginCardPlacements.fetch(), {
        'serverbox.gpu': 'hidden',
      });
    });

    test('PluginStore ignores cyclic derived definitions without infinite recursion', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final spec = PluginUiSpec(
        initialState: const {'raw': 42},
        derived: const [
          PluginUiDerived(id: 'a', source: 'b', ops: [PluginUiDerivedCount()]),
          PluginUiDerived(id: 'b', source: 'a', ops: [PluginUiDerivedCount()]),
        ],
        root: const PluginUiText(text: 'ok'),
      );
      container
          .read(pluginStoreProvider('cycle-session').notifier)
          .mountSpec(spec);
      expect(
        container.read(pluginValueProvider(('cycle-session', 'a'))).value,
        isNull,
      );
      expect(
        container.read(pluginValueProvider(('cycle-session', 'raw'))).value,
        42,
      );
    });
    test(
      'PluginService probe focus ref-counting, non-reentrancy, and revision sync',
      () async {
        final gate = Completer<void>();
        final adapter = _ProbeTestFfiAdapter(blockLocal: gate);
        final svc = PluginService(ffiAdapter: adapter, bundledDefs: const []);
        final tmp = await Directory.systemTemp.createTemp('sbm_probe_svc_');
        addTearDown(() => tmp.delete(recursive: true));
        await svc.init(rootDir: tmp);

        final container = ProviderContainer();
        addTearDown(container.dispose);

        expect(svc.isProbeFocused('srv-1'), isFalse);
        svc.acquireProbeFocus('srv-1');
        svc.acquireProbeFocus('srv-1');
        expect(svc.isProbeFocused('srv-1'), isTrue);
        svc.releaseProbeFocus('srv-1');
        expect(svc.isProbeFocused('srv-1'), isTrue);

        // Concurrent call for same serverId is dropped while one is in flight.
        final first = svc.runScheduledLocalProbes(
          container: container,
          serverId: 'srv-1',
          targetOs: 'linux',
        );
        final second = svc.runScheduledLocalProbes(
          container: container,
          serverId: 'srv-1',
          targetOs: 'linux',
        );
        gate.complete();
        await Future.wait([first, second]);

        expect(adapter.localCalls, 1);
        expect(adapter.lastFocused, isTrue);
        expect(adapter.lastTargetOs, 'linux');
        expect(container.read(pluginMetricsRevisionProvider('srv-1')), 1);

        // Same-ID reconfiguration drops timing state without clearing open detail-page focus.
        await svc.removeProbeTarget('srv-1');
        expect(adapter.removedTarget, 'srv-1');
        expect(svc.isProbeFocused('srv-1'), isTrue);

        // Actual deletion (`clearFocus: true`) clears focus.
        await svc.removeProbeTarget('srv-1', clearFocus: true);
        expect(svc.isProbeFocused('srv-1'), isFalse);

        // In-flight probe interrupted by `removeProbeTarget` must not resurrect revision.
        final gate2 = Completer<void>();
        final adapter2 = _ProbeTestFfiAdapter(blockLocal: gate2);
        final svc2 = PluginService(ffiAdapter: adapter2, bundledDefs: const []);
        await svc2.init(rootDir: tmp);
        final inFlight = svc2.runScheduledLocalProbes(
          container: container,
          serverId: 'srv-2',
          targetOs: 'linux',
        );
        await Future<void>.delayed(Duration.zero);
        await svc2.removeProbeTarget('srv-2', clearFocus: true);
        gate2.complete();
        await inFlight;
        expect(container.read(pluginMetricsRevisionProvider('srv-2')), 0);

        svc.dispose();
        svc2.dispose();
      },
    );

    test('mapMonitorScheduleReply translates Monitor HTTP statuses accurately', () {
      final okList = PluginService.mapMonitorScheduleReply(
        const MonitorPluginScheduleResponse(
          statusCode: 200,
          schedules: [
            {
              'taskId': 'scrub',
              'every': 'weekly',
              'atTime': '03:00',
              'day': 6,
              'lastRun': null,
              'lastError': null,
            },
          ],
        ),
      );
      expect(okList, isA<ffi.PluginHostReply_Text>());
      expect(
        jsonDecode((okList as ffi.PluginHostReply_Text).value),
        hasLength(1),
      );

      final okRun = PluginService.mapMonitorScheduleReply(
        const MonitorPluginScheduleResponse(statusCode: 202),
        unitReply: true,
      );
      expect(okRun, isA<ffi.PluginHostReply_Unit>());

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(
            statusCode: 400,
            error: 'invalidArgument',
            message: 'invalidSchedule',
          ),
        ),
        isA<ffi.PluginHostReply_InvalidArgument>().having(
          (r) => r.detail,
          'detail',
          'invalidSchedule',
        ),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(
            statusCode: 403,
            error: 'permissionDenied',
            message: 'background',
          ),
        ),
        isA<ffi.PluginHostReply_PermissionDenied>().having(
          (r) => r.detail,
          'detail',
          'background',
        ),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(statusCode: 404),
        ),
        isA<ffi.PluginHostReply_Unimplemented>().having(
          (r) => r.detail,
          'detail',
          'schedulesNotSupported',
        ),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(
            statusCode: 409,
            error: 'failedPrecondition',
            message: 'unsupportedOs',
          ),
        ),
        isA<ffi.PluginHostReply_FailedPrecondition>().having(
          (r) => r.detail,
          'detail',
          'unsupportedOs',
        ),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(
            statusCode: 503,
            error: 'unavailable',
            message: 'taskAlreadyRunning',
          ),
        ),
        isA<ffi.PluginHostReply_Unavailable>().having(
          (r) => r.detail,
          'detail',
          'taskAlreadyRunning',
        ),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(statusCode: 499),
        ),
        isA<ffi.PluginHostReply_Cancelled>(),
      );

      expect(
        PluginService.mapMonitorScheduleReply(
          const MonitorPluginScheduleResponse(
            statusCode: 504,
            error: 'deadlineExceeded',
            message: 'timedOut',
          ),
        ),
        isA<ffi.PluginHostReply_DeadlineExceeded>(),
      );
    });

    test('parseScheduleResponse rejects malformed 2xx payloads', () {
      Response<dynamic> makeResp(int status, dynamic data) => Response<dynamic>(
        requestOptions: RequestOptions(path: '/api/v1/apps/serverbox.storage/schedules'),
        statusCode: status,
        data: data,
      );

      // HTML or non-object 200 throws invalidResponse.
      expect(
        () => MonitorHttpClient.parseScheduleResponse(
          makeResp(200, '<html>ok</html>'),
          expectSchedules: true,
        ),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.invalidResponse,
          ),
        ),
      );

      // Missing `schedules` key on GET/PUT throws invalidResponse.
      expect(
        () => MonitorHttpClient.parseScheduleResponse(
          makeResp(200, {'ok': true}),
          expectSchedules: true,
        ),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.invalidResponse,
          ),
        ),
      );

      // Non-map item in `schedules` throws invalidResponse.
      expect(
        () => MonitorHttpClient.parseScheduleResponse(
          makeResp(200, {'schedules': ['not-a-map']}),
          expectSchedules: true,
        ),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.invalidResponse,
          ),
        ),
      );

      // POST .../run requires `started == true`.
      expect(
        () => MonitorHttpClient.parseScheduleResponse(
          makeResp(202, {'started': false}),
          expectSchedules: false,
        ),
        throwsA(
          isA<MonitorHttpErr>().having(
            (e) => e.type,
            'type',
            MonitorHttpErrType.invalidResponse,
          ),
        ),
      );

      final validRun = MonitorHttpClient.parseScheduleResponse(
        makeResp(202, {'started': true}),
        expectSchedules: false,
      );
      expect(validRun.isOk, isTrue);
    });

    test('isVerifiedBundled matches exact bundled archive bytes and rejects tampering, dev mounts, and symlinks', () async {
      final tmp = await Directory.systemTemp.createTemp('plugin_verify_bundled_');
      addTearDown(() => tmp.delete(recursive: true));

      final bundledBytes = Uint8List.fromList([0x1f, 0x8b, 1, 2, 3, 4, 5]);
      final installedFile = File('${tmp.path}/serverbox.firewall.fsba');
      await installedFile.writeAsBytes(bundledBytes);

      final tamperedFile = File('${tmp.path}/serverbox.firewall.tampered.fsba');
      final tamperedBytes = Uint8List.fromList(bundledBytes)..[6] ^= 0xff;
      await tamperedFile.writeAsBytes(tamperedBytes);

      final linkFile = Link('${tmp.path}/serverbox.firewall.link.fsba');
      await linkFile.create(installedFile.path);

      final svc = PluginService(
        ffiAdapter: _FakeFfiAdapter(),
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.firewall',
            version: '0.2.1',
            assetPath: 'assets/plugins/serverbox.firewall.fsba',
          ),
        ],
        bundledLoader: (path) async =>
            path == 'assets/plugins/serverbox.firewall.fsba' ? bundledBytes : null,
      );

      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: installedFile.path,
          ),
        ),
        isTrue,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: tamperedFile.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            isDev: true,
            sourcePath: installedFile.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.2',
            sourcePath: installedFile.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'thirdparty.firewall',
            version: '0.2.1',
            sourcePath: installedFile.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: linkFile.path,
          ),
        ),
        isFalse,
      );

      // Missing, empty, directory, and mismatched-length source paths fail closed.
      final shorterFile = File('${tmp.path}/serverbox.firewall.short.fsba');
      await shorterFile.writeAsBytes(bundledBytes.sublist(0, 3));
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: shorterFile.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: tmp.path,
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: '${tmp.path}/does_not_exist.fsba',
          ),
        ),
        isFalse,
      );
      expect(
        await svc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: '',
          ),
        ),
        isFalse,
      );

      // Throwing or empty asset loader degrades safely to false.
      final throwingSvc = PluginService(
        ffiAdapter: _FakeFfiAdapter(),
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.firewall',
            version: '0.2.1',
            assetPath: 'assets/plugins/serverbox.firewall.fsba',
          ),
        ],
        bundledLoader: (_) async => throw StateError('asset error'),
      );
      expect(
        await throwingSvc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: installedFile.path,
          ),
        ),
        isFalse,
      );
      final emptySvc = PluginService(
        ffiAdapter: _FakeFfiAdapter(),
        bundledDefs: const [
          BundledPluginDef(
            id: 'serverbox.firewall',
            version: '0.2.1',
            assetPath: 'assets/plugins/serverbox.firewall.fsba',
          ),
        ],
        bundledLoader: (_) async => Uint8List(0),
      );
      expect(
        await emptySvc.isVerifiedBundled(
          _stubPluginInfo(
            id: 'serverbox.firewall',
            version: '0.2.1',
            sourcePath: installedFile.path,
          ),
        ),
        isFalse,
      );
    });
  });
}

final class _FixedPluginsNotifier extends PluginsNotifier {
  final PluginsState _state;
  _FixedPluginsNotifier(this._state);

  @override
  Future<PluginsState> build() async => _state;
}

ffi.PluginInfo _stubPluginInfo({
  required String id,
  required String version,
  List<String> permissions = const [],
  List<String> approvedPermissions = const [],
  List<String> pendingPermissions = const [],
  bool isDev = false,
  String? signer,
  String? sourcePath,
}) => ffi.PluginInfo(
  id: id,
  version: version,
  title: id,
  glyph: 'extension',
  tone: 'neutral',
  permissions: permissions,
  os: const [],
  approvedPermissions: approvedPermissions,
  pendingPermissions: pendingPermissions,
  signer: signer,
  wasmDigest: 'digest-$id-$version',
  generation: BigInt.one,
  enabled: true,
  isDev: isDev,
  hasNativeUi: true,
  hasServerCard: true,
  hasProbes: false,
  hasHooks: false,
  subscribedHooks: const [],
  hasWebUi: false,
  methods: const [],
  sourcePath: sourcePath ?? '/tmp/$id.fsba',
);

final class _SeedFfiAdapter extends _FakeFfiAdapter {
  final Future<List<ffi.PluginInfo>> Function(String locale) onList;
  final Future<bool> Function(String id)? onHasKnownId;
  final Future<bool> Function(String id)? onHasLiveOrUnresolvedDev;
  final Future<ffi.PluginInfo> Function(
    List<int> bytes,
    String locale,
    bool approvePermissions,
  )
  onInstallFsba;
  final Future<ffi.PluginPreview> Function(List<int> bytes, String locale)?
  onInspectFsba;
  final Future<void> Function(String id)? onRemove;
  final void Function(String id, List<String>? grants)? onPreApprovedCaptured;
  final Future<ffi.PluginInfo> Function(String id) onApprovePermissions;

  _SeedFfiAdapter({
    required this.onList,
    this.onHasKnownId,
    this.onHasLiveOrUnresolvedDev,
    this.onInspectFsba,
    this.onRemove,
    this.onPreApprovedCaptured,
    required this.onInstallFsba,
    required this.onApprovePermissions,
  });

  @override
  Future<ffi.PluginPreview> inspectFsba(List<int> bytes, String locale) =>
      onInspectFsba?.call(bytes, locale) ?? super.inspectFsba(bytes, locale);

  @override
  Future<void> remove(String id) => onRemove?.call(id) ?? super.remove(id);

  @override
  Future<List<ffi.PluginInfo>> list(String locale) => onList(locale);

  @override
  Future<bool> hasKnownId(String id) =>
      onHasKnownId?.call(id) ?? super.hasKnownId(id);

  @override
  Future<bool> hasLiveOrUnresolvedDev(String id) =>
      onHasLiveOrUnresolvedDev?.call(id) ?? super.hasLiveOrUnresolvedDev(id);

  @override
  Future<ffi.PluginInfo> installFsba(
    List<int> bytes,
    String locale, {
    required bool approvePermissions,
    List<String>? reviewedPermissions,
    List<String>? preApprovedPermissions,
    bool? initialEnabled,
  }) {
    onPreApprovedCaptured?.call(utf8.decode(bytes), preApprovedPermissions);
    return onInstallFsba(bytes, locale, approvePermissions);
  }

  @override
  Future<ffi.PluginInfo> approvePermissions(
    String id,
    String locale, {
    List<String>? expectedPermissions,
  }) => onApprovePermissions(id);
}

final class _ProbeTestFfiAdapter extends _FakeFfiAdapter {
  int localCalls = 0;
  bool? lastFocused;
  String? lastTargetOs;
  List<String>? lastExcludedPlugins;
  String? removedTarget;
  final Completer<void>? blockLocal;

  _ProbeTestFfiAdapter({this.blockLocal});

  @override
  Future<bool> hasProbePlugins() async => true;

  @override
  Future<ffi.PluginProbeRunSummary> runLocalProbes({
    required String targetId,
    required String targetOs,
    required bool focused,
    List<String>? excludedPlugins,
    required FutureOr<ffi.PluginHostReply> Function(
      String pluginId,
      ffi.PluginHostCall,
    )
    hostCall,
  }) async {
    localCalls++;
    lastFocused = focused;
    lastTargetOs = targetOs;
    lastExcludedPlugins = excludedPlugins;
    if (blockLocal != null) {
      await blockLocal!.future;
    }
    return ffi.PluginProbeRunSummary(
      parsedPlugins: const ['serverbox.process'],
      failedPlugins: const [],
      timings: [
        ffi.PluginProbeTiming(
          pluginId: 'serverbox.process',
          durationMs: BigInt.from(7),
          ok: true,
        ),
      ],
      metricsRevision: BigInt.from(localCalls),
    );
  }

  @override
  Future<void> removeProbeTarget(String targetId) async {
    removedTarget = targetId;
  }
}
