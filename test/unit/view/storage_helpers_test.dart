import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/admin/storage.dart';
import 'package:server_box/view/page/storage/helpers.dart';

BlockDevice _dev({
  required String name,
  String? path,
  String kind = 'disk',
  int size = 1024,
  List<BlockDevice> children = const [],
}) => BlockDevice(
  name: name,
  path: path ?? '/dev/$name',
  kind: kind,
  size: BigInt.from(size),
  rotational: false,
  removable: false,
  readOnly: false,
  mountpoints: const [],
  mounted: false,
  mountable: false,
  expandable: false,
  children: children,
);

StorageView _view(List<BlockDevice> disks) => StorageView(
  disks: disks,
  busy: const {},
  system: const [],
  free: const [],
  overlaps: const {},
  growablePartitions: const [],
  nextMd: '/dev/md0',
  raidLevels: const [],
  poolLayouts: const [],
  arrays: const [],
  pools: const [],
  tools: const [],
);

void main() {
  group('storage helpers', () {
    test('storageDisks excludes rom devices and zero-sized disks', () {
      final sda = _dev(name: 'sda', kind: 'disk', size: 1000);
      final sr0 = _dev(name: 'sr0', kind: 'rom', size: 1000);
      final empty = _dev(name: 'sdb', kind: 'disk', size: 0);

      final result = storageDisks(_view([sda, sr0, empty]));
      expect(result, [sda]);
    });

    test('storageVolumes returns partitions when present, else the disk itself', () {
      final p1 = _dev(name: 'sda1', kind: 'part', size: 500);
      final p2 = _dev(name: 'sda2', kind: 'part', size: 500);
      final crypt = _dev(name: 'crypt0', kind: 'crypt', size: 500);

      final partitioned = _dev(name: 'sda', children: [p1, crypt, p2]);
      expect(storageVolumes(partitioned), [p1, p2]);

      final wholeDisk = _dev(name: 'sdb', children: [crypt]);
      expect(storageVolumes(wholeDisk), [wholeDisk]);
    });

    test('storageShortName strips leading /dev/ only once', () {
      expect(storageShortName('/dev/nvme0n1p1'), 'nvme0n1p1');
      expect(storageShortName('/dev/mapper/vg-root'), 'mapper/vg-root');
      expect(storageShortName('sda'), 'sda');
    });

    test('storageArrayDevice finds nested md device by /dev/<name> or returns null', () {
      final md0 = _dev(name: 'md0', kind: 'raid1', size: 2000);
      final sda = _dev(name: 'sda', children: [md0]);
      final view = _view([sda]);

      expect(storageArrayDevice(view, 'md0'), md0);
      expect(storageArrayDevice(view, 'md1'), isNull);
    });
  });
}
