import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/plugin/plugin_dev_server.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';

Future<Directory> _prepareNativeDemoDir(Directory tmp) async {
  final dir = await Directory('${tmp.path}/demo_pkg').create();
  await File('monitor/examples/plugin-native-demo/manifest.json')
      .copy('${dir.path}/manifest.json');

  final targetDir = '${Directory.current.path}/target/app-guests';
  final wasmPath = '$targetDir/wasm32-wasip2/release/plugin_native_demo.wasm';
  if (!File(wasmPath).existsSync()) {
    final res = await Process.run('cargo', [
      'build',
      '--release',
      '--target',
      'wasm32-wasip2',
      '--manifest-path',
      'monitor/examples/plugin-native-demo/Cargo.toml',
      '--target-dir',
      targetDir,
    ]);
    if (res.exitCode != 0) {
      fail('cargo build plugin-native-demo failed: ${res.stderr}');
    }
  }
  await File(wasmPath).copy('${dir.path}/backend.wasm');
  return dir;
}

void main() {
  test(
    'real FFI + Wasmtime + PluginDevServer + plugin-dev.py E2E roundtrip',
    () async {
      final tmp = await Directory.systemTemp.createTemp('sbm_real_ffi_e2e_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });

      final demoDir = await _prepareNativeDemoDir(tmp);
      final svc = PluginService();
      addTearDown(svc.dispose);
      await svc.init(rootDir: Directory('${tmp.path}/runtime'));

      // Clean any pre-existing singleton plugin state from prior runs.
      try {
        await svc.remove('example.native_demo');
      } catch (_) {}

      final devServer = PluginDevServer();
      addTearDown(devServer.dispose);
      await devServer.start(
        address: InternetAddress.loopbackIPv4,
        logStream: svc.devLogs.map((e) => e.toJson()),
        onReload: (bytes) => svc.installFsba(
          bytes,
          locale: 'en',
          approvePermissions: false,
        ),
      );

      final ws = await WebSocket.connect(
        'ws://127.0.0.1:${devServer.port}/logs',
        headers: {'Authorization': 'Bearer ${devServer.token}'},
      );
      addTearDown(ws.close);
      final firstWsEvent = ws.first;

      // Push initial .fsba through the real `scripts/plugin-dev.py push` CLI.
      final push1 = await Process.run('python3', [
        'scripts/plugin-dev.py',
        'push',
        '--url',
        'http://127.0.0.1:${devServer.port}',
        '--token',
        devServer.token!,
        demoDir.path,
      ]);
      expect(push1.exitCode, 0, reason: '${push1.stdout}\n${push1.stderr}');
      expect(push1.stdout.toString(), contains('example.native_demo'));

      final reloadLog =
          jsonDecode(await firstWsEvent as String) as Map<String, Object?>;
      expect(reloadLog['level'], 'reload');
      expect(reloadLog['pluginId'], 'example.native_demo');

      // Pushed packages must NOT auto-approve permissions.
      final listed = await svc.list(locale: 'en');
      final info1 = listed.firstWhere((p) => p.id == 'example.native_demo');
      expect(info1.hasNativeUi, isTrue);
      expect(info1.hasReactiveUi, isTrue);
      expect(info1.hasServerCard, isTrue);
      expect(info1.pendingPermissions, contains('status'));

      // Approve permissions explicitly, then run real Wasmtime calls across FFI.
      final approved = await svc.approvePermissions(
        'example.native_demo',
        locale: 'en',
      );
      expect(approved.pendingPermissions, isEmpty);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // 0. Reactive `ui.spec` + `ui.action` roundtrip validated inline in Rust (single FFI hop).
      final spec = await svc.invokeUiSpec(
        container: container,
        pluginId: 'example.native_demo',
      );
      expect(spec.version, 1);
      expect(spec.sheets.containsKey('metricDetail'), isTrue);
      expect(spec.derivedById.containsKey('visibleRows'), isTrue);
      final actionRes = await svc.invokeUiAction(
        container: container,
        pluginId: 'example.native_demo',
        args: {
          'actionId': 'save',
          'payload': jsonEncode({'note': 'reactive-ffi-ok'}),
        },
      );
      expect(actionRes.patch['note'], 'reactive-ffi-ok');
      expect(actionRes.effects, isNotEmpty);

      // 1. Dispatch lifecycle hook `onServerConnected`.
      final hookPlugins = await svc.dispatchHook(
        container: container,
        hookName: 'onServerConnected',
        args: const {'serverId': 'local-e2e', 'extraField': 1},
        serverId: null,
      );
      expect(hookPlugins, contains('example.native_demo'));

      // 2. Render full declarative UI and compact server card.
      final ui = await svc.invokeUi(
        container: container,
        pluginId: 'example.native_demo',
        method: 'render',
      );
      expect(ui, isA<PluginUiColumn>());

      final card = await svc.invokeUi(
        container: container,
        pluginId: 'example.native_demo',
        method: 'card',
      );
      expect(card, isA<PluginUiRow>());

      // 3. Fire interactive `save`, `bump`, and `tab: metrics` events backed by real KV.
      await svc.invokeUi(
        container: container,
        pluginId: 'example.native_demo',
        method: 'onEvent',
        args: {
          'actionId': 'save',
          'payload': jsonEncode({
            'values': {'note': 'e2e-real-ffi'},
          }),
        },
      );
      await svc.invokeUi(
        container: container,
        pluginId: 'example.native_demo',
        method: 'onEvent',
        args: {'actionId': 'bump', 'payload': '{}'},
      );
      final metricsUi = await svc.invokeUi(
        container: container,
        pluginId: 'example.native_demo',
        method: 'onEvent',
        args: {
          'actionId': 'tab',
          'payload': jsonEncode({'value': 'metrics'}),
        },
      );
      expect(metricsUi, isA<PluginUiColumn>());
      expect(await svc.kv.get('example.native_demo', 'note'), '"e2e-real-ffi"');
      expect(await svc.kv.get('example.native_demo', 'last_server'), '"local-e2e"');

      // 4. Push hot reload via CLI again and verify generation advances cleanly.
      final push2 = await Process.run('python3', [
        'scripts/plugin-dev.py',
        'push',
        '--url',
        'http://127.0.0.1:${devServer.port}',
        '--token',
        devServer.token!,
        demoDir.path,
      ]);
      expect(push2.exitCode, 0, reason: '${push2.stdout}\n${push2.stderr}');
      final afterReload = (await svc.list(locale: 'en')).firstWhere(
        (p) => p.id == 'example.native_demo',
      );
      expect(afterReload.generation, greaterThan(info1.generation));

      // Cleanup installed test plugin.
      await svc.remove('example.native_demo');
      expect(
        (await svc.list(locale: 'en')).any((p) => p.id == 'example.native_demo'),
        isFalse,
      );
    },
  );
}
