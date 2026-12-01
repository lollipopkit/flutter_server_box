library;

// Parsing implementations migrated to the shared Rust library sbm_parser.
// This file is the single source for vendor-neutral GPU, memory and process
// models.

class GpuItem {
  final String id;
  final String vendor;
  final String name;
  final double? utilization;
  final int? temperature;
  final String? power;
  final GpuSmiMem? memory;
  final int? fanSpeed;
  final int? clockSpeed;

  const GpuItem({
    required this.id,
    required this.vendor,
    required this.name,
    this.utilization,
    this.temperature,
    this.power,
    this.memory,
    this.fanSpeed,
    this.clockSpeed,
  });

  factory GpuItem.fromJson(Map<String, dynamic> json) {
    final rawMemory = json['memory'];
    final memory = rawMemory is Map ? rawMemory : null;
    final rawProcesses = memory?['processes'];
    return GpuItem(
      id: json['id'] is String ? json['id'] as String : '',
      vendor: json['vendor'] is String ? json['vendor'] as String : '',
      name: json['name'] is String ? json['name'] as String : '',
      utilization: switch (json['utilization']) {
        final num n => n.toDouble(),
        _ => null,
      },
      temperature: switch (json['temperature']) {
        final num n => n.toInt(),
        _ => null,
      },
      power: json['power'] is String ? json['power'] as String : null,
      memory: memory == null
          ? null
          : GpuSmiMem(
              switch (memory['total']) {
                final num n => n.toInt(),
                _ => 0,
              },
              switch (memory['used']) {
                final num n => n.toInt(),
                _ => 0,
              },
              memory['unit'] is String ? memory['unit'] as String : '',
              [
                if (rawProcesses is List)
                  for (final rawProcess in rawProcesses)
                    if (rawProcess is Map)
                      GpuSmiMemProcess(
                        switch (rawProcess['pid']) {
                          final num n => n.toInt(),
                          _ => 0,
                        },
                        rawProcess['name'] is String
                            ? rawProcess['name'] as String
                            : '',
                        switch (rawProcess['memory']) {
                          final num n => n.toInt(),
                          _ => 0,
                        },
                      ),
              ],
            ),
      fanSpeed: switch (json['fan_speed']) {
        final num n => n.toInt(),
        _ => null,
      },
      clockSpeed: switch (json['clock_speed']) {
        final num n => n.toInt(),
        _ => null,
      },
    );
  }
}

class GpuSmiMemProcess {
  final int pid;
  final String name;
  final int memory;

  const GpuSmiMemProcess(this.pid, this.name, this.memory);

  @override
  String toString() =>
      'GpuSmiMemProcess{pid: $pid, name: $name, memory: $memory}';
}

class GpuSmiMem {
  final int total;
  final int used;
  final String unit;
  final List<GpuSmiMemProcess> processes;

  const GpuSmiMem(this.total, this.used, this.unit, this.processes);

  @override
  String toString() =>
      'GpuSmiMem{total: $total, used: $used, unit: $unit, processes: ${processes.length}}';
}
