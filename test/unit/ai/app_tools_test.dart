import 'dart:convert';

import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/benchmark/benchmark_run.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/data/res/status.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/agent/app_tools.dart';

import '../../helpers/spi_fixture.dart';
import '../../helpers/test_db.dart';

class _FakeServersNotifier extends ServersNotifier {
  _FakeServersNotifier(this._servers);
  final Map<String, Spi> _servers;

  @override
  ServersState build() => ServersState(
    servers: _servers,
    serverOrder: _servers.keys.toList(),
  );
}

class _FakeServerNotifier extends ServerNotifier {
  _FakeServerNotifier(this._state);
  final ServerState _state;

  @override
  ServerState build(String id) => _state;
}

class _FakeVirtHosts extends VirtHosts {
  _FakeVirtHosts(this._state);
  final VirtHostsState _state;

  @override
  VirtHostsState build() => _state;
}

class _FakeVirtHostNotifier extends VirtHostNotifier {
  _FakeVirtHostNotifier(this._state);
  final VirtHostState _state;

  @override
  VirtHostState build(String serverId) => _state;
}

ToolCtx _ctx([String chatId = 'chat-1']) => ToolCtx(chatId, LlmCancelToken());

String _text(LlmToolResult r) => r.content.first['text'] as String;

Spi _monitorOnlySpi({required String id, required String name}) => Spi(
  id: id,
  name: name,
  monitorHttp: const MonitorHttpCredential(addr: 'http://127.0.0.1:3770', pwd: 'pw'),
);

void main() {
  late ProviderContainer container;

  setUp(() async {
    await openTestDb();
    addTearDown(closeTestDb);
    AppContainer.reset();
    addTearDown(AppContainer.reset);
  });

  void bindContainer({
    Map<String, Spi> servers = const {},
    Map<String, ServerState> serverStates = const {},
    VirtHostsState? virtHosts,
    Map<String, VirtHostState> virtHostStates = const {},
  }) {
    container = ProviderContainer(
      overrides: [
        serversProvider.overrideWith(() => _FakeServersNotifier(servers)),
        for (final e in serverStates.entries)
          serverProvider(e.key).overrideWith(() => _FakeServerNotifier(e.value)),
        if (virtHosts != null)
          virtHostsProvider.overrideWith(() => _FakeVirtHosts(virtHosts)),
        for (final e in virtHostStates.entries)
          virtHostProvider(e.key).overrideWith(() => _FakeVirtHostNotifier(e.value)),
      ],
    );
    addTearDown(container.dispose);
    final unbind = AppContainer.bind(container);
    addTearDown(unbind);
  }

  test('AppDataTools.all exposes all 4 app tools', () {
    bindContainer();
    expect(AppDataTools.all.map((t) => t.name).toList(), [
      'snippet',
      'virt_read',
      'benchmark',
      'remote_desktop',
    ]);
    expect(AppDataTools.all.map((t) => t.group).toList(), [
      AppDataTools.snippets,
      AppDataTools.virt,
      AppDataTools.benchmark,
      AppDataTools.remoteDesktop,
    ]);
  });

  group('SnippetTool', () {
    const tool = SnippetTool();

    test('metadata, effect, allowAlways, and summary', () {
      bindContainer();
      expect(tool.allowAlways, isFalse);
      expect(tool.effect({'action': 'list'}), LlmEffect.read);
      expect(tool.effect({'action': 'add'}), LlmEffect.change);
      expect(tool.effect({'action': 'update'}), LlmEffect.change);
      expect(tool.effect({'action': 'delete'}), LlmEffect.change);
      expect(tool.summary({'action': 'add', 'name': 'Disk check'}), 'add · Disk check');
      expect(tool.summary({'action': 'delete', 'id': 's1'}), 'delete · s1');
    });

    test('list, add, update, delete round-trip and validation errors', () async {
      bindContainer();
      final ctx = _ctx();

      // Empty list
      final empty = await tool.run({'action': 'list'}, ctx);
      expect(_text(empty), 'No snippets.');

      // Validation on add
      await expectLater(
        tool.run({'action': 'add', 'script': 'echo hi'}, ctx),
        throwsA(isA<LlmException>()),
      );
      await expectLater(
        tool.run({'action': 'add', 'name': 'Hi'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Add with tags (blank stripped) and note
      final added = await tool.run({
        'action': 'add',
        'name': 'Uptime',
        'script': 'uptime -p',
        'tags': [' ops ', '', '  ', 'health'],
        'note': 'Quick check',
      }, ctx);
      expect(_text(added), startsWith('Added Uptime ('));

      // List returns added snippet
      final listed = await tool.run({'action': 'list'}, ctx);
      final rows = (jsonDecode(_text(listed)) as List).cast<Map<String, dynamic>>();
      expect(rows.length, 1);
      final id = rows.single['id'] as String;
      expect(rows.single['name'], 'Uptime');
      expect(rows.single['script'], 'uptime -p');
      expect(rows.single['tags'], unorderedEquals(['ops', 'health']));
      expect(rows.single['note'], 'Quick check');
      expect(rows.single.containsKey('autoRunOn'), isFalse);

      // Update partial fields & clear note with empty string
      final updated = await tool.run({
        'action': 'update',
        'id': id,
        'name': 'Uptime v2',
        'note': '',
      }, ctx);
      expect(_text(updated), 'Updated Uptime v2 ($id).');

      final afterUpdate = (jsonDecode(_text(await tool.run({'action': 'list'}, ctx))) as List)
          .cast<Map<String, dynamic>>();
      expect(afterUpdate.single['name'], 'Uptime v2');
      expect(afterUpdate.single['script'], 'uptime -p');
      expect(afterUpdate.single.containsKey('note'), isFalse);

      // Delete
      final deleted = await tool.run({'action': 'delete', 'id': id}, ctx);
      expect(_text(deleted), 'Deleted Uptime v2 ($id).');
      expect(_text(await tool.run({'action': 'list'}, ctx)), 'No snippets.');

      // Unknown id / unknown action
      await expectLater(
        tool.run({'action': 'delete', 'id': 'missing'}, ctx),
        throwsA(isA<LlmException>()),
      );
      await expectLater(
        tool.run({'action': 'bogus'}, ctx),
        throwsA(isA<LlmException>()),
      );
    });
  });

  group('VirtReadTool', () {
    const tool = VirtReadTool();

    test('metadata and empty/unknown host responses', () async {
      bindContainer(virtHosts: const VirtHostsState());
      expect(tool.trusted, isTrue);
      expect(tool.summary({}), '*');
      expect(tool.summary({'server_id': 's1'}), 's1');

      final none = await tool.run({}, _ctx());
      expect(_text(none), contains('No virtualization host'));

      final unknown = await tool.run({'server_id': 'nope'}, _ctx());
      expect(_text(unknown), contains('nope is not a virtualization host'));
    });

    test('reports unloaded, loading, failed, and loaded hosts with guests and stats', () async {
      final sUnloaded = spiFixture(id: 's0', name: 'Cold', ip: '10.0.0.1');
      final sLoading = spiFixture(id: 's1', name: 'Busy', ip: '10.0.0.2');
      final sFailed = spiFixture(id: 's2', name: 'Broken', ip: '10.0.0.3');
      final sReady = spiFixture(id: 's3', name: 'PVE', ip: '10.0.0.4');

      bindContainer(
        servers: {
          's0': sUnloaded,
          's1': sLoading,
          's2': sFailed,
          's3': sReady,
        },
        virtHosts: const VirtHostsState(
          hosts: {
            's0': VirtHostKind.libvirt,
            's1': VirtHostKind.libvirt,
            's2': VirtHostKind.pve,
            's3': VirtHostKind.pve,
          },
        ),
        virtHostStates: {
          's1': const VirtHostState(serverId: 's1'),
          's2': const VirtHostState(
            serverId: 's2',
            error: VirtErr(type: VirtErrType.unknown, message: 'token expired'),
          ),
          's3': VirtHostState(
            serverId: 's3',
            updatedAt: DateTime.utc(2026, 6, 1, 12, 0),
            data: VirtSnapshot(
              host: const VirtHost(
                serverId: 's3',
                kind: VirtHostKind.pve,
                version: '8.2',
                hypervisor: 'Proxmox VE',
              ),
              guests: const [
                VirtGuest(
                  id: 'qemu/100',
                  name: 'web-01',
                  kind: VirtGuestKind.qemu,
                  state: VirtGuestState.running,
                  vmid: 100,
                  node: 'pve1',
                  vcpu: 4,
                  memBytes: 4 * 1024 * 1024 * 1024,
                  uptime: Duration(minutes: 90),
                  tags: ['prod'],
                ),
              ],
              stats: {
                'qemu/100': VirtStats(
                  at: 1700000000,
                  cpu: 12.5,
                  memUsed: BigInt.from(1024 * 1024 * 1024),
                  memTotal: BigInt.from(4 * 1024 * 1024 * 1024),
                ),
              },
              capabilities: const VirtCapabilities(),
            ),
          ),
        },
      );

      // Touch s1, s2, s3 so they exist in the container; leave s0 untouched
      container.read(virtHostProvider('s1'));
      container.read(virtHostProvider('s2'));
      container.read(virtHostProvider('s3'));

      final text = _text(await tool.run({}, _ctx()));
      expect(text, contains('## Cold (s0, libvirt)\nNot loaded this session.'));
      expect(text, contains('## Busy (s1, libvirt)\nLoading.'));
      expect(text, contains('## Broken (s2, pve)\nFailed to load:'));
      expect(text, contains('## PVE (s3, pve)'));
      expect(text, contains('version 8.2, Proxmox VE'));
      expect(text, contains('- web-01 [qemu/100]: qemu, running, vmid 100, node pve1, 4 vCPU'));
      expect(text, contains('cpu 12.5%'));
    });
  });

  group('BenchmarkTool', () {
    const tool = BenchmarkTool();

    test('metadata, effect, summary, and server validation', () async {
      bindContainer();
      expect(tool.allowAlways, isFalse);
      expect(tool.effect({'action': 'list'}), LlmEffect.read);
      expect(tool.effect({'action': 'read'}), LlmEffect.read);
      expect(tool.effect({'action': 'run'}), LlmEffect.change);
      expect(tool.effect({'action': 'cancel'}), LlmEffect.change);
      expect(tool.summary({'action': 'read', 'server_id': 's1', 'run_id': 'r1'}), 'read · s1 · r1');

      await expectLater(
        tool.run({'action': 'list'}, _ctx()),
        throwsA(isA<LlmException>()),
      );
      await expectLater(
        tool.run({'action': 'list', 'server_id': 'unknown'}, _ctx()),
        throwsA(isA<LlmException>()),
      );
    });

    test('list, read (with tail truncation), run without shell, cancel idle', () async {
      final spi = _monitorOnlySpi(id: 's1', name: 'Alpha');
      Stores.server.put(spi);
      bindContainer(
        servers: {'s1': spi},
        serverStates: {
          's1': ServerState(
            spi: spi,
            status: InitStatus.status,
          ),
        },
      );
      final ctx = _ctx();

      // Empty list & read
      expect(_text(await tool.run({'action': 'list', 'server_id': 's1'}, ctx)), 'No benchmark runs.');
      await expectLater(
        tool.run({'action': 'read', 'server_id': 's1'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Put a run with >4000 char log and no parsed result
      final longLog = '${'A' * 4500}TAIL_END';
      final run1 = BenchmarkRun(
        id: 'r1',
        serverId: 's1',
        startedAt: DateTime.utc(2026, 5, 1, 10, 0),
        finishedAt: DateTime.utc(2026, 5, 1, 10, 5),
        status: BenchmarkStatus.failed,
        options: const YabsOptions(disk: true, network: false, cpu: false),
        runDir: '/tmp/r1',
        log: longLog,
        exitCode: 1,
        error: 'disk full',
      );
      Stores.benchmark.put(run1);

      final listed = jsonDecode(_text(await tool.run({'action': 'list', 'server_id': 's1'}, ctx))) as List;
      expect(listed.length, 1);
      expect((listed.single as Map)['id'], 'r1');
      expect((listed.single as Map)['tests'], ['disk']);

      final read1 = jsonDecode(_text(await tool.run({'action': 'read', 'server_id': 's1', 'run_id': 'r1'}, ctx)))
          as Map<String, dynamic>;
      expect(read1['exit_code'], 1);
      expect(read1['error'], 'disk full');
      expect((read1['output_tail'] as String).length, 4000);
      expect((read1['output_tail'] as String).endsWith('TAIL_END'), isTrue);

      // Run on a server without shell capability throws
      await expectLater(
        tool.run({'action': 'run', 'server_id': 's1'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Cancel when no run is active
      expect(_text(await tool.run({'action': 'cancel', 'server_id': 's1'}, ctx)), 'No run in progress.');

      // Unknown action
      await expectLater(
        tool.run({'action': 'invalid', 'server_id': 's1'}, ctx),
        throwsA(isA<LlmException>()),
      );
    });
  });

  group('RemoteDesktopTool', () {
    const tool = RemoteDesktopTool();

    test('list, connect validation, disconnect, and unknown action', () async {
      final s1 = _monitorOnlySpi(id: 's1', name: 'Alpha');
      Stores.server.put(s1);
      bindContainer(
        servers: {'s1': s1},
        serverStates: {
          's1': ServerState(
            spi: s1,
            status: InitStatus.status,
          ),
        },
      );
      final ctx = _ctx();

      expect(tool.allowAlways, isFalse);
      expect(tool.effect({'action': 'list'}), LlmEffect.read);
      expect(tool.effect({'action': 'connect'}), LlmEffect.change);
      expect(tool.summary({'action': 'connect', 'profile_id': 'p1'}), 'connect · p1');

      // Empty list
      expect(_text(await tool.run({'action': 'list'}, ctx)), 'No remote desktop profiles.');

      // Save two profiles: one without password, one with password
      const pNoPwd = RemoteDesktopProfile(
        id: 'p1',
        serverId: 's1',
        name: 'WinBox',
        protocol: RemoteDesktopProtocol.rdp,
        host: '127.0.0.1',
        port: 3389,
      );
      const pWithPwd = RemoteDesktopProfile(
        id: 'p2',
        serverId: 's1',
        name: 'LinuxVNC',
        protocol: RemoteDesktopProtocol.vnc,
        host: '127.0.0.1',
        port: 5900,
        password: 'secret',
      );
      Stores.remoteDesktop.put(pNoPwd);
      Stores.remoteDesktop.put(pWithPwd);

      final listed = jsonDecode(_text(await tool.run({'action': 'list'}, ctx))) as List;
      expect(listed.length, 2);

      // Filter to non-existent server -> plain message
      expect(_text(await tool.run({'action': 'list', 'server_id': 'other'}, ctx)), 'No remote desktop profiles.');

      // Connect with missing/unknown profile_id
      await expectLater(
        tool.run({'action': 'connect'}, ctx),
        throwsA(isA<LlmException>()),
      );
      await expectLater(
        tool.run({'action': 'connect', 'profile_id': 'missing'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Connect on profile with no password
      await expectLater(
        tool.run({'action': 'connect', 'profile_id': 'p1'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Connect on server without tcpRelay
      await expectLater(
        tool.run({'action': 'connect', 'profile_id': 'p2'}, ctx),
        throwsA(isA<LlmException>()),
      );

      // Disconnect when tracker not started still returns Closed message
      expect(
        _text(await tool.run({'action': 'disconnect', 'profile_id': 'p2'}, ctx)),
        'Closed LinuxVNC.',
      );

      // Unknown action
      await expectLater(
        tool.run({'action': 'invalid'}, ctx),
        throwsA(isA<LlmException>()),
      );
    });
  });
}
