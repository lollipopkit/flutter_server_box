import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/block_device.dart';

void main() {
  group('BlockDevice', () {
    test('uses expected defaults when optional fields are omitted', () {
      const dev = BlockDevice(name: 'sda', kind: 'disk');

      expect(dev.name, 'sda');
      expect(dev.path, '');
      expect(dev.kind, 'disk');
      expect(dev.model, isNull);
      expect(dev.size, 0);
      expect(dev.tran, isNull);
      expect(dev.fsType, isNull);
      expect(dev.mount, isNull);
      expect(dev.inUse, isFalse);
      expect(dev.children, isEmpty);
    });

    test('deserializes snake_case JSON with nested children', () {
      final json = <String, dynamic>{
        'name': 'nvme0n1',
        'path': '/dev/nvme0n1',
        'kind': 'disk',
        'model': 'Samsung SSD 980 PRO',
        'size': 1000204886016,
        'tran': 'nvme',
        'in_use': true,
        'children': [
          {
            'name': 'nvme0n1p1',
            'path': '/dev/nvme0n1p1',
            'kind': 'part',
            'size': 536870912,
            'fs_type': 'vfat',
            'mount': '/boot/efi',
            'in_use': true,
          },
          {
            'name': 'nvme0n1p2',
            'path': '/dev/nvme0n1p2',
            'kind': 'part',
            'size': 8589934592,
            'fs_type': 'swap',
            'mount': '[SWAP]',
            'in_use': true,
          },
        ],
      };

      final dev = BlockDevice.fromJson(json);

      expect(dev.name, 'nvme0n1');
      expect(dev.path, '/dev/nvme0n1');
      expect(dev.kind, 'disk');
      expect(dev.model, 'Samsung SSD 980 PRO');
      expect(dev.size, 1000204886016);
      expect(dev.tran, 'nvme');
      expect(dev.fsType, isNull);
      expect(dev.mount, isNull);
      expect(dev.inUse, isTrue);
      expect(dev.children, hasLength(2));

      expect(dev.children[0].name, 'nvme0n1p1');
      expect(dev.children[0].fsType, 'vfat');
      expect(dev.children[0].mount, '/boot/efi');
      expect(dev.children[1].mount, '[SWAP]');
    });

    test('applies defaults in fromJson when optional keys are absent', () {
      final dev = BlockDevice.fromJson(const {'name': 'loop0', 'kind': 'loop'});

      expect(dev.name, 'loop0');
      expect(dev.kind, 'loop');
      expect(dev.path, '');
      expect(dev.size, 0);
      expect(dev.inUse, isFalse);
      expect(dev.children, isEmpty);
    });

    test('serializes to snake_case JSON and round-trips', () {
      const original = BlockDevice(
        name: 'sda',
        path: '/dev/sda',
        kind: 'disk',
        model: 'WDC WD10EZEX',
        size: 1000204886016,
        tran: 'sata',
        inUse: true,
        children: [
          BlockDevice(
            name: 'sda1',
            path: '/dev/sda1',
            kind: 'part',
            size: 500107862016,
            fsType: 'ext4',
            mount: '/',
            inUse: true,
          ),
        ],
      );

      final map = original.toJson();
      expect(map['in_use'], isTrue);
      expect(map.containsKey('fs_type'), isTrue);

      // Re-serialize nested child maps for full JSON round-trip.
      final childMaps = (map['children'] as List<BlockDevice>)
          .map((c) => c.toJson())
          .toList();
      final decoded = BlockDevice.fromJson({...map, 'children': childMaps});

      expect(decoded.name, original.name);
      expect(decoded.path, original.path);
      expect(decoded.model, original.model);
      expect(decoded.size, original.size);
      expect(decoded.tran, original.tran);
      expect(decoded.inUse, original.inUse);
      expect(decoded.children.single.fsType, 'ext4');
      expect(decoded.children.single.mount, '/');
    });
  });
}
