import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/dist.dart';
import 'package:server_box/data/model/server/monitor/monitor_metrics.dart';
import 'package:server_box/data/model/server/monitor/monitor_metrics_mapper.dart';
import 'package:server_box/data/res/status.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);
  test('ignores the monitor-only disk I/O rate field', () {
    final metrics = MonitorMetrics.fromJson({
      'timestamp': '2026-08-22T00:00:00Z',
      'extended_updated_at': '2026-08-22T00:00:00Z',
      'server_name': 'test-server',
      'cpu_usage': 12.5,
      'cpu_cores': const [],
      'memory': const {
        'total': 1024,
        'used': 512,
        'free': 512,
        'usage_percent': 50.0,
      },
      'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': const {
        'total': 2048,
        'used': 1024,
        'free': 1024,
        'usage_percent': 50.0,
      },
      'network': const {'rx_bytes': 10, 'tx_bytes': 20},
      'diskio': const [
        {'dev': 'sda', 'sectors_read': 100, 'sectors_write': 200},
      ],
      'diskio_rate': const [
        {
          'dev': 'sda',
          'read_bytes_per_sec': 4096.0,
          'write_bytes_per_sec': 8192.0,
        },
      ],
    });

    expect(metrics.serverName, 'test-server');
    expect(metrics.diskio.single.dev, 'sda');
  });

  group('the block devices (#1829)', () {
    Map<String, Object?> body(Map<String, Object?> extra) => {
      'timestamp': '2026-08-22T00:00:00Z',
      'server_name': 'test-server',
      'cpu_usage': 0.0,
      'memory': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'network': const {'rx_bytes': 0, 'tx_bytes': 0},
      ...extra,
    };

    test('arrive as the agent serialises them, unmounted included', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          body({
            'block_devices': const [
              {
                'name': 'sda',
                'path': '/dev/sda',
                'kind': 'disk',
                'model': 'WDC WD40EFRX',
                'size': 4000787030016,
                'tran': 'sata',
                'fs_type': null,
                'mount': null,
                'in_use': true,
                'children': [
                  {
                    'name': 'sda1',
                    'path': '/dev/sda1',
                    'kind': 'part',
                    'model': null,
                    'size': 4000785104896,
                    'tran': null,
                    'fs_type': 'ext4',
                    'mount': null,
                    'in_use': false,
                    'children': [],
                  },
                ],
              },
            ],
          }),
        ),
      );

      final sda = status.blockDevices.single;
      expect(sda.model, 'WDC WD40EFRX');
      expect(sda.size, 4000787030016);
      expect(sda.children.single.fsType, 'ext4');
      expect(sda.inUse, isTrue);
      expect(sda.children.single.mount, isNull);
      expect(sda.children.single.inUse, isFalse);
    });

    test('and an agent predating them sends none', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(body(const {})),
      );
      expect(status.blockDevices, isEmpty);
      expect(status.swapAreas, isEmpty);
    });

    test('each swap area, in bytes as the agent sends them', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          body({
            'swap_areas': const [
              {'path': '/dev/zram0', 'kind': 'partition', 'size': 4294967296, 'used': 1073741824, 'priority': 100},
            ],
          }),
        ),
      );
      final zram = status.swapAreas.single;
      expect(zram.path, '/dev/zram0');
      expect(zram.usedPercent, 0.25);
      expect(zram.priority, 100);
    });
  });

  group('the os-release identifiers', () {
    /// The smallest body the agent can send, so a case here says what it adds
    /// and nothing else.
    Map<String, Object?> body(Map<String, Object?> extra) => {
      'timestamp': '2026-08-22T00:00:00Z',
      'extended_updated_at': '2026-08-22T00:00:00Z',
      'server_name': 'test-server',
      'cpu_usage': 0.0,
      'cpu_cores': const [],
      'memory': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'network': const {'rx_bytes': 0, 'tx_bytes': 0},
      ...extra,
    };

    test('arrive under the names the agent serialises them as', () {
      final metrics = MonitorMetrics.fromJson(
        body({
          'sys': 'Linux Mint 21.3',
          'os_id': 'linuxmint',
          'os_id_like': const ['ubuntu', 'debian'],
        }),
      );

      expect(metrics.osId, 'linuxmint');
      expect(metrics.osIdLike, ['ubuntu', 'debian']);
    });

    test('and an agent predating them still parses', () {
      // Every agent released so far. The prose is all it sends, and the mark
      // falls back to matching that.
      final metrics = MonitorMetrics.fromJson(body({'sys': 'Linux Mint 21.3'}));

      expect(metrics.osId, isNull);
      expect(metrics.osIdLike, isEmpty);
      expect(metrics.sys, 'Linux Mint 21.3');
    });

    test('and reach the status the marks are drawn from', () {
      // The monitor half of what `server_status_update_req_test.dart` asserts
      // for SSH: two paths fill the same three fields, and either one can be
      // forgotten on its own.
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          body({
            'sys': 'Ubuntu 22.04.3 LTS',
            'os_id': 'linuxmint',
            'os_id_like': const ['ubuntu', 'debian'],
          }),
        ),
      );

      expect(status.osId, 'linuxmint');
      expect(status.osIdLike, ['ubuntu', 'debian']);
      expect(status.dist, Dist.mint, reason: 'the id decides, not the prose');
    });

    test('and an agent that sends only the prose still marks the row', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(body({'sys': 'Alpine Linux v3.20'})),
      );

      expect(status.osId, isNull);
      expect(status.dist, Dist.alpine);
    });

    test('and a parent is dropped when the next sample declares none', () {
      var status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          body({
            'os_id': 'linuxmint',
            'os_id_like': const ['ubuntu'],
          }),
        ),
      );
      expect(status.osIdLike, ['ubuntu']);

      // The same machine, reinstalled as something that declares no parent.
      // Keeping the old one made `resolveDist` fall through to Ubuntu for any
      // id this build does not know.
      status = applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(body({'os_id': 'gentoo'})),
      );
      expect(status.osId, 'gentoo');
      expect(status.osIdLike, isEmpty);
    });
  });

  group('a payload from an agent older than this build', () {
    /// Everything a released agent sends, and nothing this branch added.
    Map<String, Object?> legacyBody(Map<String, Object?> extra) => {
      'timestamp': '2026-08-22T00:00:00Z',
      'server_name': 'test-server',
      'cpu_usage': 40.0,
      'memory': const {
        'total': 2048,
        'used': 1024,
        'free': 1024,
        'usage_percent': 50.0,
      },
      'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': const {
        'total': 4096,
        'used': 1024,
        'free': 3072,
        'usage_percent': 25.0,
      },
      'network': const {'rx_bytes': 0, 'tx_bytes': 0},
      ...extra,
    };

    test('interface addresses: absent keeps them, an empty list clears', () {
      var status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          legacyBody({
            'iface_addrs': const [
              ['eth0', '10.0.0.2/24'],
            ],
          }),
        ),
      );
      expect(status.ifaceAddrs, {'eth0': '10.0.0.2/24'});

      // An agent predating the field says nothing about addresses.
      status = applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(legacyBody(const {})),
      );
      expect(status.ifaceAddrs, {'eth0': '10.0.0.2/24'});

      // One that has it carries them forward itself, so empty is empty.
      status = applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(legacyBody(const {'iface_addrs': []})),
      );
      expect(status.ifaceAddrs, isEmpty);
    });

    test('decodes without the fields this build added', () {
      // The two were `required` and force-cast, so one missing key threw
      // before the mapper's per-section tolerance could keep anything.
      final metrics = MonitorMetrics.fromJson(legacyBody(const {}));

      expect(metrics.extendedUpdatedAt, isNull);
      expect(metrics.cpuCores, isEmpty);
      expect(metrics.cpuUsage, 40.0);
    });

    test('and its aggregate CPU still moves the reading', () {
      // Two samples, because a percentage is what happened *between* two —
      // the mapper accumulates `cpu_usage` into a synthetic monotonic counter
      // exactly as the Windows SSH path does.
      var status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(legacyBody(const {})),
      );
      status = applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(legacyBody(const {})),
      );

      // One synthetic core carrying `cpu_usage`. Returning early on an empty
      // `cpu_cores` left `ss.cpu` on its previous sample, and the history
      // buffer then recorded that as the current figure.
      expect(status.cpu.now.length, 2);
      expect(status.cpu.usedPercent(), closeTo(40.0, 0.1));
    });

    test('and its aggregate disk is shown rather than nothing', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(legacyBody(const {})),
      );

      expect(status.disk.length, 1);
      expect(status.disk.single.mount, '/');
      expect(status.disk.single.usedPercent, 25);
    });

    test('and its snap images are dropped from the detail list', () {
      // The parser drops these now, but an agent older than that change keeps
      // sending one row per installed snap revision.
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          legacyBody({
            'disk_details': const [
              {
                'path': '/dev/vda1',
                'mount': '/',
                'fs_type': 'ext4',
                'used': 1024,
                'total': 4096,
                'usage_percent': 25.0,
              },
              {
                'path': '/dev/loop0',
                'mount': '/snap/copilot-cli/57',
                'fs_type': 'squashfs',
                'used': 304087040,
                'total': 304087040,
                'usage_percent': 100.0,
              },
              {
                'path': 'snapfuse',
                'mount': '/snap/lxd/31333',
                'used': 132120576,
                'total': 132120576,
                'usage_percent': 100.0,
              },
            ],
          }),
        ),
      );

      expect(status.disk.length, 1);
      expect(status.disk.single.path, '/dev/vda1');
      expect(status.diskUsage?.size, BigInt.from(4));
    });

    test('and a source named like an excluded filesystem type is kept', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          legacyBody({
            'disk_details': const [
              {
                'path': 'squashfs',
                'mount': '/srv/archive',
                'used': 2048,
                'total': 8192,
                'usage_percent': 25.0,
              },
            ],
          }),
        ),
      );

      expect(status.disk.single.path, 'squashfs');
      // The agent's own total, not one summed again from the detail list.
      expect(status.diskUsage?.used, BigInt.from(1));
      expect(status.diskUsage?.size, BigInt.from(4));
    });

    test('and aggregate network data replaces stale temperature detail', () {
      final status = InitStatus.status;
      status.temps.setAll({'old': 99});

      applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(
          legacyBody({
            'timestamp': '2026-08-22T00:00:00Z',
            'network': const {'rx_bytes': 10, 'tx_bytes': 20},
          }),
        ),
      );
      applyMonitorMetrics(
        status,
        MonitorMetrics.fromJson(
          legacyBody({
            'timestamp': '2026-08-22T00:00:01Z',
            'network': const {'rx_bytes': 110, 'tx_bytes': 220},
          }),
        ),
      );

      expect(status.netSpeed.devices, ['eth-monitor-total']);
      expect(status.netSpeed.sizeInBytes(0), BigInt.from(110));
      expect(status.temps.isEmpty, isTrue);
    });

    test('and GPUs with no vendor field retain inferred identities', () {
      final status = applyMonitorMetrics(
        InitStatus.status,
        MonitorMetrics.fromJson(
          legacyBody({
            'gpus': const [
              {
                'name': 'NVIDIA GeForce RTX 4090',
                'usage_percent': 30.0,
                'temperature': 50,
                'power': '100 W / 350 W',
                'memory_used': 1024,
                'memory_total': 24576,
                'memory_unit': 'MiB',
              },
              {
                'name': 'AMD Radeon RX 7900 XTX',
                'usage_percent': 10.0,
                'temperature': 40,
                'power': '50 W / 355 W',
                'memory_used': 512,
                'memory_total': 24576,
                'memory_unit': 'MiB',
              },
            ],
          }),
        ),
      );

      expect(status.gpus, hasLength(2));
      expect(status.gpus[0].vendor, 'nvidia');
      expect(status.gpus[0].id, 'nvidia:0');
      expect(status.gpus[1].vendor, 'amd');
      expect(status.gpus[1].id, 'amd:1');
    });
  });

  test('the vendor and stable id the agent reports win over inference', () {
    final status = applyMonitorMetrics(
      InitStatus.status,
      MonitorMetrics.fromJson({
        'timestamp': '2026-08-22T00:00:00Z',
        'server_name': 'test-server',
        'cpu_usage': 0.0,
        'memory': const {
          'total': 1,
          'used': 0,
          'free': 1,
          'usage_percent': 0.0,
        },
        'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
        'disk': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
        'network': const {'rx_bytes': 0, 'tx_bytes': 0},
        'gpus': const [
          {
            // Named after neither vendor, which is why the field exists.
            'id': '0000:04:00.0',
            'name': 'Instinct MI300X',
            'vendor': 'amd',
            'usage_percent': 5.0,
            'temperature': 35,
            'power': '20 W / 750 W',
            'memory_used': 1,
            'memory_total': 2,
            'memory_unit': 'MiB',
          },
        ],
      }),
    );

    expect(status.gpus.single.id, '0000:04:00.0');
    expect(status.gpus.single.vendor, 'amd');
    expect(status.gpus.single.name, 'Instinct MI300X');
  });

  test("a GPU's processes reach the card, and an agent without them parses", () {
    Map<String, dynamic> body(Map<String, dynamic> gpu) => {
      'timestamp': '2026-10-10T00:00:00Z',
      'server_name': 'test-server',
      'cpu_usage': 0.0,
      'memory': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
      'disk': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
      'network': const {'rx_bytes': 0, 'tx_bytes': 0},
      'gpus': [gpu],
    };
    const gpu = {
      'id': 'nvidia:0',
      'vendor': 'nvidia',
      'name': 'Tesla T10',
      'usage_percent': 91.0,
      'temperature': 86,
      'power': null,
      'memory_used': 9493,
      'memory_total': 16384,
      'memory_unit': 'MiB',
    };

    final status = applyMonitorMetrics(
      InitStatus.status,
      MonitorMetrics.fromJson(
        body({
          ...gpu,
          'processes': [
            {'pid': 854129, 'name': '/python3.12', 'memory': 0},
          ],
        }),
      ),
    );
    final process = status.gpus.single.memory!.processes.single;
    expect(process.pid, 854129);
    expect(process.name, '/python3.12');
    expect(process.memory, 0);

    final older = applyMonitorMetrics(
      InitStatus.status,
      MonitorMetrics.fromJson(body(gpu)),
    );
    expect(older.gpus.single.memory!.processes, isEmpty);
  });

  test('an Intel GPU keeps unavailable metrics null', () {
    final status = applyMonitorMetrics(
      InitStatus.status,
      MonitorMetrics.fromJson({
        'timestamp': '2026-08-22T00:00:00Z',
        'server_name': 'test-server',
        'cpu_usage': 0.0,
        'memory': const {
          'total': 1,
          'used': 0,
          'free': 1,
          'usage_percent': 0.0,
        },
        'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
        'disk': const {'total': 1, 'used': 0, 'free': 1, 'usage_percent': 0.0},
        'network': const {'rx_bytes': 0, 'tx_bytes': 0},
        'gpus': const [
          {
            'id': '0000:00:02.0',
            'vendor': 'intel',
            'name': 'Intel Integrated Graphics',
            'usage_percent': 68.25,
            'clock_speed': 750,
          },
        ],
      }),
    );

    final gpu = status.gpus.single;
    expect(gpu.id, '0000:00:02.0');
    expect(gpu.utilization, 68.25);
    expect(gpu.clockSpeed, 750);
    expect(gpu.temperature, isNull);
    expect(gpu.memory, isNull);
  });

  group('MonitorHistoryPoint detail', () {
    Map<String, Object?> basePoint() => {
      'timestamp': '2026-11-16T00:00:00Z',
      'cpu': 12.5,
      'memory': 45.0,
      'swap': 5.0,
      'disk': 30.0,
      'net_rx_speed': 1024.0,
      'net_tx_speed': 512.0,
      'temperature': 48.0,
      'diskio_read_speed': 0.0,
      'diskio_write_speed': 0.0,
      'battery_percent': 88.0,
    };

    test('decodes and encodes per-device detail lists cleanly', () {
      final point = MonitorHistoryPoint.fromJson({
        ...basePoint(),
        'mounts': const [
          {'mount': '/', 'used': 1000, 'total': 4000},
        ],
        'ifaces': const [
          {'name': 'eth0', 'rx_bytes_per_sec': 20000.0, 'tx_bytes_per_sec': 10000.0},
        ],
        'gpus': const [
          {
            'id': 'nvidia:0',
            'name': 'RTX 4090',
            'usage_percent': 55.0,
            'memory_used': 4096,
            'memory_total': 24576,
          },
        ],
        'temps': const [
          {'device': 'coretemp', 'celsius': 48.0},
        ],
      });

      expect(point.mounts.single.mount, '/');
      expect(point.mounts.single.used, 1000);
      expect(point.ifaces.single.name, 'eth0');
      expect(point.ifaces.single.rxBytesPerSec, 20000.0);
      expect(point.gpus.single.name, 'RTX 4090');
      expect(point.gpus.single.memoryUsed, 4096);
      expect(point.temps.single.device, 'coretemp');

      final encoded = jsonEncode(point.toJson());
      final decoded = MonitorHistoryPoint.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
      expect(decoded.mounts.single.total, 4000);
      expect(decoded.ifaces.single.txBytesPerSec, 10000.0);
      expect(decoded.gpus.single.usagePercent, 55.0);
      expect(decoded.temps.single.celsius, 48.0);
    });

    test('decodes legacy points without per-device detail fields', () {
      final point = MonitorHistoryPoint.fromJson(basePoint());
      expect(point.mounts, isEmpty);
      expect(point.ifaces, isEmpty);
      expect(point.gpus, isEmpty);
      expect(point.temps, isEmpty);
    });
  });

  group('a cycle with no CPU baseline', () {
    test('still reports the processes and frequency it carries', () {
      // The agent's first Linux cycle has no per-core baseline yet, so it
      // sends `usage_percent: null` — and still sends the process table and
      // the frequency it measured beside it. Returning on the missing
      // percentages dropped both for that cycle.
      final metrics = MonitorMetrics.fromJson({
        'timestamp': '2026-08-22T00:00:00Z',
        'extended_updated_at': '2026-08-22T00:00:00Z',
        'server_name': 'test-server',
        'cpu_usage': 0.0,
        'cpu_cores': const [
          {'used': 0, 'total': 0},
        ],
        'cpu_freq_mhz': 2400.0,
        'top_procs': const [
          {
            'pid': 20,
            'command': 'java',
            'cpu_percent': 100.0,
            'mem_percent': 25.0,
          },
        ],
        'memory': const {'total': 1024, 'used': 512, 'free': 512, 'usage_percent': 50.0},
        'swap': const {'total': 0, 'used': 0, 'usage_percent': 0.0},
        'disk': const {'total': 2048, 'used': 1024, 'free': 1024, 'usage_percent': 50.0},
        'network': const {'rx_bytes': 10, 'tx_bytes': 20},
      });

      final status = applyMonitorMetrics(InitStatus.status, metrics);

      expect(status.cpu.now, isEmpty, reason: 'no percentages to accumulate');
      expect(status.cpuFreqMhz, 2400);
      expect(status.topProcs.single.command, 'java');
      expect(status.topProcs.single.cpuPercent, 100);
    });
  });
}
