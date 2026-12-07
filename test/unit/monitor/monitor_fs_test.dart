import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/server/monitor/monitor_fs.dart';

void main() {
  group('MonitorFsEntry', () {
    test('fromJson parses all fields for a file entry', () {
      const mtime = 1700000123;
      final fs = MonitorFsEntry.fromJson(const {
        'name': 'config.toml',
        'kind': 'file',
        'size': 2048,
        'modified': mtime,
        'mode': 0x81a4,
        'version': 'v1-abc',
      });

      expect(fs.entry.name, 'config.toml');
      expect(fs.entry.kind, FileKind.file);
      expect(fs.entry.size, 2048);
      expect(
        fs.entry.modified,
        DateTime.fromMillisecondsSinceEpoch(mtime * 1000),
      );
      expect(fs.entry.mode, 0x81a4);
      expect(fs.entry.linkTarget, isNull);
      expect(fs.version, 'v1-abc');
    });

    test('fromJson maps dir, file, link, and unknown kinds', () {
      expect(
        MonitorFsEntry.fromJson(const {'name': 'etc', 'kind': 'dir'}).entry.kind,
        FileKind.dir,
      );
      expect(
        MonitorFsEntry.fromJson(const {'name': 'a', 'kind': 'file'}).entry.kind,
        FileKind.file,
      );
      final link = MonitorFsEntry.fromJson(const {
        'name': 'current',
        'kind': 'link',
        'link_target': '/opt/app/v2',
      });
      expect(link.entry.kind, FileKind.link);
      expect(link.entry.linkTarget, '/opt/app/v2');

      expect(
        MonitorFsEntry.fromJson(const {'name': 'sock', 'kind': 'socket'}).entry.kind,
        FileKind.other,
      );
      expect(
        MonitorFsEntry.fromJson(const {'name': 'x'}).entry.kind,
        FileKind.other,
      );
    });

    test('fromJson handles missing optional fields and numeric types', () {
      final empty = MonitorFsEntry.fromJson(const {});
      expect(empty.entry.name, '');
      expect(empty.entry.kind, FileKind.other);
      expect(empty.entry.size, isNull);
      expect(empty.entry.modified, isNull);
      expect(empty.entry.mode, isNull);
      expect(empty.entry.linkTarget, isNull);
      expect(empty.version, isNull);

      final withFloat = MonitorFsEntry.fromJson(const {
        'name': 'log',
        'kind': 'file',
        'size': 1024.0,
        'modified': 1700000000.9,
        'mode': 420.0,
      });
      expect(withFloat.entry.size, 1024);
      expect(
        withFloat.entry.modified,
        DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
      );
      expect(withFloat.entry.mode, 420);

      final badModified = MonitorFsEntry.fromJson(const {
        'name': 'bad',
        'modified': '2026-01-01',
      });
      expect(badModified.entry.modified, isNull);
    });
  });
}
