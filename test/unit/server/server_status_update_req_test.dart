import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/scripts/cmd_types.dart';
import 'package:server_box/data/model/server/dist.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/status/battery.dart';
import 'package:server_box/data/model/server/status/cpu.dart';
import 'package:server_box/data/model/server/status/disk.dart';
import 'package:server_box/data/model/server/status/sensors.dart';
import 'package:server_box/data/model/server/status/server_status_update_req.dart';
import 'package:server_box/data/model/server/status/status_history.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/res/status.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  group('Server status snapshot parsing', () {
    test('top processes are what happened between two polls', () async {
      // Process output stays literal: it is what the server printed.
      String cpu(int busy, int idle, String procs) =>
          'cpu  $busy 0 0 $idle 0 0 0 0 0 0\ncpu0 0 0 0 0\ncpu1 0 0 0 0\n'
          '__SBM_PROCS__ 4096\n$procs';
      Future<ServerStatus> poll(ServerStatus ss, String raw) => getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: ss,
          parsedOutput: {
            StatusCmdType.time.name: '1710000000',
            StatusCmdType.cpu.name: raw,
          },
        ),
      );

      // Busy at boot, idle now; and one that has just started spinning.
      var status = await poll(
        InitStatus.status,
        cpu(0, 1000, '10 900 0 old\n20 5 0 java\n'),
      );
      expect(status.topProcs, isEmpty);
      status = await poll(
        status,
        cpu(200, 1200, '10 900 0 old\n20 205 0 java\n'),
      );

      expect(status.topProcs.first.command, 'java');
      expect(status.topProcs.first.cpuPercent, 100);
    });

    test('a poll with no CPU lines still reports the frequency', () async {
      // The frequency comes from the CPU brand command, not from the CPU
      // delta: a poll whose `cpu` lines did not parse still carries it, and
      // returning on the missing cores dropped it for that poll.
      //
      // The process table is the other way round: a figure is the difference
      // between two samples, so a sample carrying no CPU ticks must not
      // become the baseline — the next poll would divide one interval's ticks
      // by the whole boot's. It stays empty here, on purpose.
      Future<ServerStatus> poll(String cpuLines) => getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: InitStatus.status,
          parsedOutput: {
            StatusCmdType.time.name: '1710000000',
            StatusCmdType.cpu.name:
                '${cpuLines}__SBM_PROCS__ 4096\n10 900 0 old\n20 205 0 java\n',
            StatusCmdType.cpuBrand.name: 'cpu MHz : 2400.000\n',
          },
        ),
      );

      final withoutCores = await poll('');
      expect(withoutCores.cpu.now, isEmpty, reason: 'nothing parsed as CPU');
      expect(withoutCores.cpuFreqMhz, 2400);
      expect(withoutCores.topProcs, isEmpty);

      // With the cores, both arrive.
      final withCores = await poll('cpu  200 0 0 1200 0 0 0 0 0 0\ncpu0 100 0 0 600 0 0 0 0 0 0\n');
      expect(withCores.cpu.now, isNotEmpty);
      expect(withCores.cpuFreqMhz, 2400);
    });

    test(
      'invalid linux payload does not reuse previous disk and metadata state',
      () async {
        final previous = _createPreviousStatus();

        final result = await getStatus(
          ServerStatusUpdateReq(
            system: SystemType.linux,
            ss: previous,
            parsedOutput: {
              StatusCmdType.time.name: '1710000000',
              StatusCmdType.disk.name: 'not a valid disk payload',
              StatusCmdType.host.name: '',
              StatusCmdType.sensors.name: '',
            },
          ),
        );

        _expectClearedResult(result);
        _expectPreviousStatusImmutableFields(previous);
      },
    );

    test(
      'invalid bsd payload does not reuse previous disk and metadata state',
      () async {
        final previous = _createPreviousStatus();

        final result = await getStatus(
          ServerStatusUpdateReq(
            system: SystemType.bsd,
            ss: previous,
            parsedOutput: {
              BSDStatusCmdType.time.name: '1710000000',
              BSDStatusCmdType.disk.name: 'not a valid disk payload',
              BSDStatusCmdType.host.name: '',
            },
          ),
        );

        _expectBsdClearedResult(result);
        _expectPreviousStatusImmutableFields(previous);
      },
    );

    test(
      'invalid windows payload does not reuse previous disk and metadata state',
      () async {
        final previous = _createPreviousStatus();

        final result = await getStatus(
          ServerStatusUpdateReq(
            system: SystemType.windows,
            ss: previous,
            parsedOutput: {
              WindowsStatusCmdType.time.name: '1710000000',
              WindowsStatusCmdType.disk.name: 'not a valid disk payload',
              WindowsStatusCmdType.host.name: '',
              WindowsStatusCmdType.temp.name: '',
            },
          ),
        );

        _expectClearedResult(result);
        _expectPreviousStatusImmutableFields(previous);
      },
    );

    test('valid bsd disk payload computes disk usage summary', () async {
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.bsd,
          ss: InitStatus.status,
          parsedOutput: {
            BSDStatusCmdType.disk.name: '''
Filesystem  1024-blocks   Used Available Capacity Mounted on
/dev/disk1s1     100000  40000     60000      40% /
''',
          },
        ),
      );

      expect(result.disk, isNotEmpty);
      expect(result.diskUsage, isNotNull);
      expect(result.diskUsage!.size, greaterThan(BigInt.zero));
      expect(result.diskUsage!.used, greaterThan(BigInt.zero));
    });

    test('linux reads each swap area after the totals (#1829)', () async {
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: InitStatus.status,
          parsedOutput: {
            StatusCmdType.mem.name: '''
MemTotal:        8040600 kB
MemFree:         1000000 kB
MemAvailable:    4000000 kB
SwapCached:         1024 kB
SwapTotal:       6291452 kB
SwapFree:        5242876 kB
__SBM_SWAPS__
Filename				Type		Size		Used		Priority
/dev/zram0                              partition	4194300		1048576		100
/swapfile                               file		2097152		0		-2
''',
          },
        ),
      );

      expect(result.swap.total, 6291452);
      expect(result.mem.total, 8040600);
      expect(result.swapAreas.map((a) => a.path), ['/dev/zram0', '/swapfile']);
      expect(result.swapAreas.first.used, 1048576 * 1024);
      expect(result.swapAreas.last.priority, -2);
    });

    test('linux lsblk lists a disk nothing is mounted from (#1829)', () async {
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: InitStatus.status,
          parsedOutput: {
            StatusCmdType.disk.name: '''
{"blockdevices": [
  {"fstype":null, "path":"/dev/loop0", "name":"loop0", "mountpoint":"/snap/core22/1380", "type":"loop", "model":null, "size":77365248, "tran":null},
  {"fstype":null, "path":"/dev/sdb", "name":"sdb", "mountpoint":null, "type":"disk", "model":"ST4000VN008", "size":4000787030016, "tran":"sata"},
  {"fstype":null, "path":"/dev/sda", "name":"sda", "mountpoint":null, "type":"disk", "model":"QEMU HARDDISK", "size":21474836480, "tran":null,
   "children": [{"fstype":"ext4", "path":"/dev/sda1", "name":"sda1", "mountpoint":"/", "fssize":"21000000000", "fsused":"7000000000", "fsavail":"14000000000", "fsuse%":"33%", "type":"part", "model":null, "size":"21473787904", "tran":null}]}
]}
__SBM_DF__
Filesystem     Type 1K-blocks    Used Available Use% Mounted on
/dev/sda1      ext4  20507812 6835937  13671875  33% /
''',
          },
        ),
      );

      expect(result.blockDevices.map((d) => d.name), ['sdb', 'sda']);
      final sdb = result.blockDevices.first;
      expect(sdb.model, 'ST4000VN008');
      expect(sdb.children, isEmpty);
      expect(sdb.mount, isNull);
      expect(sdb.inUse, isFalse);
      expect(result.blockDevices.last.inUse, isTrue);
      expect(result.blockDevices.last.children.single.mount, '/');
      // The blank disk is hardware, not a filesystem to count.
      expect(result.disk.map((d) => d.mount), isNot(contains('')));
    });

    test('generic GPU readings map optional fields without zero filling', () async {
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: InitStatus.status,
          parsedOutput: {
            StatusCmdType.gpu.name: '''
__SBM_GPU_BEGIN__
vendor=intel
id=0000:00:02.0
name=Intel Integrated Graphics
source=intel_gpu_top
[{"frequency":{"actual":750},"engines":{"Video/0":{"busy":68.25}}}]
__SBM_GPU_END__
''',
          },
        ),
      );

      expect(result.gpus, hasLength(1));
      final gpu = result.gpus.single;
      expect(gpu.id, '0000:00:02.0');
      expect(gpu.vendor, 'intel');
      expect(gpu.utilization, 68.25);
      expect(gpu.clockSpeed, 750);
      expect(gpu.temperature, isNull);
      expect(gpu.memory, isNull);
      expect(gpu.fanSpeed, isNull);
    });

    test('status parsing copies rolling history objects', () async {
      final previous = InitStatus.status;

      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.bsd,
          ss: previous,
          parsedOutput: {
            BSDStatusCmdType.cpu.name:
                'CPU usage: 14.70% user, 12.76% sys, 72.52% idle',
          },
        ),
      );

      // `getStatus` parses into the status it was handed; the private copy is
      // made by `ServerNotifier._copyStatus` before it gets here. What matters
      // is that a copy is independent, which `Cpus.copy` is asserted on below.
      // The summary row in front, then the one pseudo-core: a single reading
      // with no `hw.ncpu` after it is one core.
      expect(result.cpu.now.map((c) => c.id), ['cpu', 'cpu0']);
      expect(result.cpu.now.first.user, 14);

      final snapshot = Cpus.copy(result.cpu);
      result.cpu.update([SingleCpuCore('cpu', 99, 0, 0, 1, 0, 0, 0)]);
      expect(
        snapshot.now.first.user,
        14,
        reason: 'a copy must stop tracking the original',
      );
    });

    test('the trend buffer carries over between refreshes', () async {
      // What the chart cards are drawn from. Handing every refresh a fresh
      // buffer left them holding only the sample taken moments ago, which
      // fl_chart plots as a single point against the left edge.
      final previous = InitStatus.status;
      previous.history.add(StatusHistorySample(timeMs: 1, cpu: 1));
      previous.history.add(StatusHistorySample(timeMs: 2, cpu: 2));

      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.bsd,
          ss: previous,
          parsedOutput: const {},
        ),
      );

      expect(identical(result.history, previous.history), isTrue);
      expect(result.history.length, 2);
    });

    test('a macOS CPU has a reading from its second poll on', () async {
      // `top` gives percentages, not the cumulative ticks usage is the
      // difference of. Two snapshots each sum to about 100, so taken as
      // counters the window's total barely moves and the reading was "none"
      // on most polls — with both of these it would be 0 over 0.
      Future<ServerStatus> poll(ServerStatus prev, String line) => getStatus(
        ServerStatusUpdateReq(
          system: SystemType.bsd,
          ss: prev,
          parsedOutput: {BSDStatusCmdType.cpu.name: '$line\n4'},
        ),
      );
      var ss = await poll(
        InitStatus.status,
        'CPU usage: 10.00% user, 10.00% sys, 80.00% idle',
      );
      ss = await poll(ss, 'CPU usage: 30.00% user, 10.00% sys, 60.00% idle');

      expect(ss.cpu.usedPercent(), closeTo(40, 0.5));
      // The four cores `hw.ncpu` reported, behind the summary row.
      expect(ss.cpu.coresCount, 4);
    });

    test('Windows CPU brand comes from the processor record', () async {
      // One WMI record carries Name alongside the core counts, so the brand
      // and the count it applies to can't disagree. Upstream reads the brand
      // from a second, plain-text command instead.
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.windows,
          ss: InitStatus.status,
          parsedOutput: {
            WindowsStatusCmdType.cpu.name:
                '{"Name":"Example CPU","LoadPercentage":50,'
                '"NumberOfCores":4,"NumberOfLogicalProcessors":8}',
          },
        ),
      );

      expect(result.cpu.brand, {'Example CPU': 4});
      // The logical processors, without the aggregate row in front of them.
      expect(result.cpu.coresCount, 8);
    });

    test('Windows interfaces carry counters, not rates', () async {
      // The WMI `*Persec` fields of the raw class are cumulative. Read as
      // rates, the totals were a rate and the speed a difference of two.
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.windows,
          ss: InitStatus.status,
          parsedOutput: {
            WindowsStatusCmdType.net.name:
                '[[{"Name":"Ethernet","BytesReceivedPersec":1000,'
                '"BytesSentPersec":500,"Timestamp_Sys100NS":10000000}],'
                '[{"Name":"Ethernet","BytesReceivedPersec":3000,'
                '"BytesSentPersec":1500,"Timestamp_Sys100NS":20000000}]]',
          },
        ),
      );

      final ns = result.netSpeed;
      expect(ns.devices, ['Ethernet']);
      // Totals add it up although no prefix matches its name.
      expect(ns.sizeInBytesOf(), BigInt.from(3000));
      expect(ns.sizeOutBytesOf(), BigInt.from(1500));
    });

    test('Windows Celsius temperatures ignore Unix divisor settings', () async {
      for (final divisor in [1.0, 1000.0]) {
        final result = await getStatus(
          ServerStatusUpdateReq(
            system: SystemType.windows,
            ss: InitStatus.status,
            parsedOutput: {
              WindowsStatusCmdType.temp.name:
                  '{"InstanceName":"zone","Temperature":45.0}',
            },
            tempDivisor: divisor,
          ),
        );
        expect(result.temps.first, 45);
      }
    });

    test('Windows full batteries and hardware sections are retained', () async {
      final result = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.windows,
          ss: InitStatus.status,
          parsedOutput: {
            WindowsStatusCmdType.battery.name:
                '{"EstimatedChargeRemaining":100,"BatteryStatus":3}',
            WindowsStatusCmdType.sensors.name:
                '{"Name":"Probe","CurrentReading":42}',
            WindowsStatusCmdType.diskSmart.name:
                '{"DeviceId":"0","Temperature":35,"PowerOnHours":10}',
          },
        ),
      );

      expect(result.batteries.single.status, BatteryStatus.full);
      expect(result.sensors.single.device, 'Probe');
      expect(result.diskSmart.single.device, '0');
      expect(result.diskSmart.single.temperature, 35);
    });
  });

  /// The wiring between the parser's JSON and the fields the marks are drawn
  /// from. Every failure here is silent: a key that stopped arriving leaves
  /// `osId` null and the prose match answers instead, usually with the parent.
  group('what the sys segment fills in', () {
    Future<ServerStatus> parse(String sys) => getStatus(
      ServerStatusUpdateReq(
        system: SystemType.linux,
        ss: InitStatus.status,
        parsedOutput: {StatusCmdType.sys.name: sys},
      ),
    );

    test('the os-release identifiers reach the status', () async {
      final result = await parse(
        'ID=linuxmint\nID_LIKE="ubuntu debian"\nPRETTY_NAME="Linux Mint 21.3"\n',
      );

      expect(result.osId, 'linuxmint');
      expect(result.osIdLike, ['ubuntu', 'debian']);
      // The prose stays what it was — it is the line the detail page shows.
      expect(result.more[StatusCmdType.sys], 'Linux Mint 21.3');
      expect(result.dist, Dist.mint);
    });

    test('and the id decides, not the prose', () async {
      // A Mint install whose `PRETTY_NAME` still says Ubuntu — which is what
      // several derivatives ship. Matching the prose reads it as the parent.
      final result = await parse('ID=linuxmint\nPRETTY_NAME="Ubuntu 22.04.3 LTS"\n');

      expect(result.dist, Dist.mint);
    });

    test('what a poll cannot read is kept, not cleared', () async {
      // BSD, Windows, and any Linux too old for `/etc/os-release` answer with
      // no identifiers at all. The mark beside a server's name is drawn from
      // these, so losing them on every poll made it blink out and come back.
      final first = await parse('ID=alpine\nPRETTY_NAME="Alpine Linux v3.20"\n');
      expect(first.osId, 'alpine');

      final second = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: first,
          parsedOutput: {StatusCmdType.sys.name: 'PRETTY_NAME="Something"'},
        ),
      );

      expect(second.osId, 'alpine', reason: 'the last successful read stands');
      expect(second.dist, Dist.alpine);
    });

    test('a parent it stopped declaring is not kept', () async {
      // A derivative that becomes a distribution of its own answers with an
      // empty `ID_LIKE`, which is an answer rather than a silence. Kept, it
      // would be what `resolveDist` fell through to whenever the new id was
      // one this build does not know.
      final first = await parse(
        'ID=frobnix\nID_LIKE="ubuntu debian"\nPRETTY_NAME="Frobnix 1.0"\n',
      );
      expect(first.osIdLike, ['ubuntu', 'debian']);
      expect(first.dist, Dist.ubuntu, reason: 'via the parent');

      final second = await getStatus(
        ServerStatusUpdateReq(
          system: SystemType.linux,
          ss: first,
          parsedOutput: {
            StatusCmdType.sys.name: 'ID=frobnix\nPRETTY_NAME="Frobnix 2.0"\n',
          },
        ),
      );

      expect(second.osIdLike, isEmpty);
      expect(second.dist, isNull, reason: 'it declares no parent any more');
    });

    test('a remote with no os-release still reads by its prose', () async {
      final result = await parse('PRETTY_NAME="Debian GNU/Linux 12 (bookworm)"\n');

      expect(result.osId, isNull);
      expect(result.osIdLike, isEmpty);
      expect(result.dist, Dist.debian);
    });
  });

  /// Telling a machine that has no such hardware from one whose command could
  /// not run.
  ///
  /// The status function sends stderr to stdout, so a command that failed has
  /// said so inside its own segment. Nothing said and nothing parsed is
  /// absence; something said and nothing parsed is a failure, and what was said
  /// is the reason the page prints where the reading would be.
  group('a section that could not be read says why', () {
    Future<ServerStatus> parse(
      Map<String, String> output, {
      SystemType system = SystemType.linux,
    }) => getStatus(
      ServerStatusUpdateReq(
        system: system,
        ss: InitStatus.status,
        parsedOutput: {StatusCmdType.time.name: '1710000000', ...output},
      ),
    );

    test('a command that is not installed is the section reason', () async {
      final result = await parse({
        StatusCmdType.sensors.name: 'sh: 1: sensors: not found',
      });

      expect(result.sectionErrs['sensors'], 'sh: 1: sensors: not found');
    });

    test('a section that said nothing is absent, not broken', () async {
      final result = await parse({
        StatusCmdType.sensors.name: '',
        StatusCmdType.tempType.name: '',
        StatusCmdType.battery.name: '',
      });

      expect(result.sectionErrs.keys, isNot(contains('sensors')));
      expect(result.sectionErrs.keys, isNot(contains('temps')));
      expect(result.sectionErrs.keys, isNot(contains('battery')));
    });

    test('a command absent from the output is not a failure', () async {
      // What a disabled command leaves behind, and what an older script that
      // never had this segment leaves behind: no key at all.
      final result = await parse(const {});

      expect(result.sectionErrs, isEmpty);
    });

    test('memory that ran and said nothing is a failure', () async {
      // Every machine has memory, so an empty segment is not absence (#1082).
      final result = await parse({StatusCmdType.mem.name: ''});

      expect(result.mem.total, 0);
      expect(result.sectionErrs['mem'], isNotNull);
      expect(result.sectionErrs['swap'], isNotNull);
    });

    test('swap that parsed is not failed with memory', () async {
      final result = await parse({
        StatusCmdType.mem.name: 'SwapTotal: 1024 kB\nSwapFree: 512 kB\n',
      });

      expect(result.sectionErrs['mem'], isNotNull);
      expect(result.swap.total, 1024);
      expect(result.sectionErrs.keys, isNot(contains('swap')));
    });

    test('a BSD memory failure is not a swap failure', () async {
      // Only Linux reads swap.
      final result = await parse({
        StatusCmdType.mem.name: '',
      }, system: SystemType.bsd);

      expect(result.sectionErrs['mem'], isNotNull);
      expect(result.sectionErrs.keys, isNot(contains('swap')));
    });

    test('one command feeding two sections fails both', () async {
      final result = await parse({
        StatusCmdType.mem.name: 'cat: /proc/meminfo: Permission denied',
      });

      expect(result.sectionErrs['mem'], contains('Permission denied'));
      expect(
        result.sectionErrs['swap'],
        contains('Permission denied'),
        reason: 'swap is read out of the same /proc/meminfo',
      );
    });

    test('a reading that arrived is not a failure', () async {
      final result = await parse({
        StatusCmdType.mem.name: 'MemTotal: 2048 kB\nMemFree: 1024 kB\n',
      });

      expect(result.mem.total, 2048);
      expect(result.sectionErrs.keys, isNot(contains('mem')));
      expect(
        result.sectionErrs.keys,
        isNot(contains('swap')),
        reason: 'a machine with no swap is not a machine that could not read it',
      );
    });

    test('the reason is a few lines, not the whole segment', () async {
      // The section that "failed" may be one whose output the parser did not
      // understand, and this is held on every status object from here on.
      final result = await parse({
        StatusCmdType.mem.name: List.generate(
          400,
          (i) => 'line $i ${'x' * 40}',
        ).join('\n'),
      });

      final reason = result.sectionErrs['mem']!;
      expect(reason.split('\n'), hasLength(lessThanOrEqualTo(5)));
      expect(reason.length, lessThanOrEqualTo(501));
      expect(reason, startsWith('line 0 '));
    });

    test('missing NVIDIA driver or nvidia-smi is treated as absent', () async {
      final winResult = await parse({
        StatusCmdType.nvidia.name: 'NVIDIA driver not found',
      }, system: SystemType.windows);
      expect(winResult.sectionErrs.keys, isNot(contains('nvidia')));

      final linuxResult = await parse({
        StatusCmdType.nvidia.name: 'sh: 1: nvidia-smi: not found',
      });
      expect(linuxResult.sectionErrs.keys, isNot(contains('nvidia')));
    });

    test('real NVIDIA probe failure is recorded under nvidia section', () async {
      final mismatch = await parse({
        StatusCmdType.nvidia.name:
            'Failed to initialize NVML: Driver/library version mismatch',
      });
      expect(
        mismatch.sectionErrs['nvidia'],
        'Failed to initialize NVML: Driver/library version mismatch',
      );

      final commErr = await parse({
        StatusCmdType.nvidia.name:
            "NVIDIA-SMI has failed because it couldn't communicate with the NVIDIA driver.",
      });
      expect(
        commErr.sectionErrs['nvidia'],
        "NVIDIA-SMI has failed because it couldn't communicate with the NVIDIA driver.",
      );
    });
  });
}

// These tests rely on `InitStatus.status` returning a fresh `ServerStatus`
// instance on each call so this helper can safely seed per-test state.
ServerStatus _createPreviousStatus() {
  final previous = InitStatus.status;
  previous.disk = [
    Disk(
      path: '/dev/old',
      mount: '/',
      usedPercent: 50,
      used: BigInt.from(500),
      size: BigInt.from(1000),
      avail: BigInt.from(500),
    ),
  ];
  previous.diskUsage = DiskUsage(used: BigInt.from(500), size: BigInt.from(1000));
  previous.more[StatusCmdType.host] = 'old-host';
  previous.sensors.add(
    const SensorItem(
      device: 'old-sensor',
      adapter: SensorAdaptor(SensorAdaptor.isaRaw),
      details: {'temp1': '+40.0C'},
    ),
  );
  return previous;
}

void _expectClearedResult(ServerStatus result) {
  expect(result.disk, isEmpty);
  expect(result.diskUsage, isNull);
  expect(result.more.containsKey(StatusCmdType.host), isFalse);
  expect(result.sensors, isEmpty);
}

void _expectBsdClearedResult(ServerStatus result) {
  expect(result.disk, isEmpty);
  expect(result.diskUsage, isNull);
  expect(result.sensors, isEmpty);
}

void _expectPreviousStatusImmutableFields(ServerStatus previous) {
  expect(previous.disk, hasLength(1));
  expect(previous.disk.single.path, '/dev/old');
  expect(previous.diskUsage, isNotNull);
  expect(previous.more[StatusCmdType.host], 'old-host');
  expect(previous.sensors, hasLength(1));
}
