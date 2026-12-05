
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:server_box/data/model/server/status/time_seq.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/src/rust/api/parser.dart' show diskIsStorage;

class Disk {
  final String path;
  final String? fsTyp;
  final String mount;
  final int usedPercent;
  final BigInt used;
  final BigInt size;
  final BigInt avail;

  /// Device name (e.g., sda1, nvme0n1p1)
  final String? name;

  /// Internal kernel device name
  final String? kname;

  /// Filesystem UUID
  final String? uuid;

  /// Child disks (partitions)
  final List<Disk> children;

  const Disk({
    required this.path,
    this.fsTyp,
    required this.mount,
    required this.usedPercent,
    required this.used,
    required this.size,
    required this.avail,
    this.name,
    this.kname,
    this.uuid,
    this.children = const [],
  });

  // Parsing implementation migrated to the shared Rust library sbm_parser

  /// Whether this describes storage worth showing, rather than a kernel mount,
  /// a read-only image, a container layer or a swap area.
  ///
  /// The parser drops the rest while reading `lsblk`/`df`. A [Disk] built from
  /// a monitor agent's `disk_details` never went through it, so an agent older
  /// than a given rule still sends what that rule removes.
  ///
  /// A [Disk] carries both a source and, where known, a filesystem type, so each
  /// is classified in its own context. Otherwise a `df` source named
  /// `squashfs` is mistaken for that type, while a squashfs whose mount point
  /// is not under `/snap` is missed if only the source is checked.
  bool get isStorage => diskIsStorage(source: path, fsType: fsTyp, mount: mount);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Disk &&
          path == other.path &&
          name == other.name &&
          kname == other.kname &&
          fsTyp == other.fsTyp &&
          mount == other.mount &&
          usedPercent == other.usedPercent &&
          used == other.used &&
          size == other.size &&
          avail == other.avail &&
          uuid == other.uuid &&
          listEquals(children, other.children);

  @override
  int get hashCode => Object.hash(
    path,
    name,
    kname,
    fsTyp,
    mount,
    usedPercent,
    used,
    size,
    avail,
    uuid,
    Object.hashAll(children),
  );
}

class DiskIO extends TimeSeq<DiskIOPiece> {
  DiskIO({this._system = SystemType.linux});

  DiskIO.copy(DiskIO source) : _system = source._system, super.copy(source) {
    cachedAllSpeed = source.cachedAllSpeed;
  }

  SystemType _system;

  /// `/proc/diskstats` reports in 512-byte units regardless of the drive's
  /// physical sector size
  static const _sectorBytes = 512;

  /// Issue #314: real block devices only, not loop/ram/dm entries
  static const _devPrefixes = ['nvme', 'sd', 'vd', 'hd', 'mmcblk', 'sr'];

  @override
  bool advances(List<DiskIOPiece> next) {
    if (next.isEmpty || now.isEmpty) return true;
    return next.first.time > now.first.time;
  }

  @override
  void onUpdate() {
    final (read, write) = allSpeedBytes;
    cachedAllSpeed = (_fmt(read), _fmt(write));
  }

  void updateForSystem(List<DiskIOPiece> next, SystemType system) {
    _system = system;
    update(next);
  }

  /// Bytes per second for [dev]. Either both components are present or both
  /// are `null`: a window with no baseline, no elapsed time, or counters that
  /// went backwards has no rate at all. The old code divided by that
  /// zero-width window and rendered `NaN B/s`; clamping to 0 instead would
  /// have been indistinguishable from a genuinely idle disk.
  (double?, double?) speedBytes(String dev) {
    final searchDev = dev.startsWith('/dev/') ? dev.substring(5) : dev;
    final old = pre.firstWhereOrNull((e) => e.dev == searchDev);
    final new_ = now.firstWhereOrNull((e) => e.dev == searchDev);
    if (old == null || new_ == null) return (null, null);

    final elapsed = elapsedSeconds(old.time, new_.time);
    if (elapsed == null) return (null, null);

    final read = counterDelta(old.sectorsRead, new_.sectorsRead);
    final write = counterDelta(old.sectorsWrite, new_.sectorsWrite);
    if (read == null || write == null) return (null, null);

    return (read * _sectorBytes / elapsed, write * _sectorBytes / elapsed);
  }

  (String?, String?) getSpeed(String dev) {
    final (read, write) = speedBytes(dev);
    return (_fmt(read), _fmt(write));
  }

  /// A partition of the device it is named after: `sda1`, `nvme0n1p2`.
  static final _partition = RegExp(r'^p?\d+$');

  /// The devices a rate is read from: real disks, without the partitions
  /// sitting on them.
  ///
  /// `/proc/diskstats` lists `sda` and each of `sda1`, `sda2`…, and every one
  /// of those rows counts the same bytes, so summing all of them reported a
  /// machine as writing twice what it wrote. A partition whose whole disk is
  /// absent from the list is kept: it is then the only row those bytes have.
  ///
  /// The Linux prefix filter keeps out the loop, ram and device-mapper rows.
  /// Windows and BSD samplers already return the logical disks the UI shows,
  /// whose names do not use Linux block-device prefixes (`C:`, `D:`, mount
  /// paths, ...).
  List<String> get devices {
    if (_system != SystemType.linux) return [for (final e in now) e.dev];
    final named = [
      for (final e in now)
        if (_devPrefixes.any(e.dev.startsWith)) e.dev,
    ];
    return [
      for (final dev in named)
        if (!named.any(
          (parent) =>
              parent.length < dev.length &&
              dev.startsWith(parent) &&
              _partition.hasMatch(dev.substring(parent.length)),
        ))
          dev,
    ];
  }

  /// Summed across [devices]; `null` when none produced a reading
  (double?, double?) get allSpeedBytes {
    double? read, write;
    for (final dev in devices) {
      final (r, w) = speedBytes(dev);
      if (r == null || w == null) continue;
      read = (read ?? 0) + r;
      write = (write ?? 0) + w;
    }
    return (read, write);
  }

  (String?, String?) cachedAllSpeed = (null, null);

  static String? _fmt(double? bytesPerSec) =>
      bytesPerSec == null ? null : '${bytesPerSec.bytes2Str}/s';

}

class DiskIOPiece extends TimeSeqIface<DiskIOPiece> {
  final String dev;
  final int sectorsRead;
  final int sectorsWrite;
  final int time;

  DiskIOPiece({
    required this.dev,
    required this.sectorsRead,
    required this.sectorsWrite,
    required this.time,
  });

  @override
  bool same(DiskIOPiece other) => dev == other.dev;
}

class DiskUsage {
  final BigInt used;
  final BigInt size;

  DiskUsage({required this.used, required this.size});

  double get usedPercent {
    // Avoid division by zero
    if (size == BigInt.zero) return 0;
    return used / size * 100;
  }
}
