import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/utils/server_dedup.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

void main() {
  test('a taken name gets the first free suffix, across the batch too', () {
    final resolved = ServerDeduplication.resolveNameConflicts(
      [
        const Spi(id: 'a', name: 'web'),
        const Spi(id: 'b', name: 'web'),
        const Spi(id: 'c', name: 'db'),
      ],
      existingServers: [
        const Spi(id: 'x', name: 'web'),
        const Spi(id: 'y', name: 'web (1)'),
      ],
    );
    expect(resolved.map((e) => (e.id, e.name)), [
      ('a', 'web (2)'),
      ('b', 'web (3)'),
      ('c', 'db'),
    ]);
  });

  test('uniqueName keeps a free name', () {
    expect(ServerDeduplication.uniqueName('nas', taken: (_) => false), 'nas');
  });
}
