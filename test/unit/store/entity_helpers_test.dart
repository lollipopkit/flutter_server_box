import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/entity_helpers.dart';
import 'package:server_box/data/store/stores.dart';

import '../../helpers/test_db.dart';

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  String idOf(BmcCredential c) => c.id;

  const c1 = BmcCredential(id: 'id-1', name: 'Alpha', user: 'root', pwd: 'p1');
  const c2 = BmcCredential(id: 'id-2', name: 'Beta', user: 'admin', pwd: 'p2');

  group('EntityListOps', () {
    test('withUpdated replaces matching item in place without mutating source', () {
      final list = [c1, c2];
      const updated = BmcCredential(id: 'id-1', name: 'Alpha2', user: 'root', pwd: 'p3');

      final next = list.withUpdated(c1, updated, idOf);
      expect(next, [updated, c2]);
      expect(list, [c1, c2]);
    });

    test('withUpdated appends when old item is not present in list', () {
      final list = [c2];
      const updated = BmcCredential(id: 'id-1', name: 'Alpha2', user: 'root');

      final next = list.withUpdated(c1, updated, idOf);
      expect(next, [c2, updated]);
    });

    test('withUpdated throws ArgumentError when id changes', () {
      const differentId = BmcCredential(id: 'id-99', name: 'Alpha', user: 'root');
      expect(
        () => [c1].withUpdated(c1, differentId, idOf),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('withoutId removes matching item and leaves others intact', () {
      expect([c1, c2].withoutId('id-1', idOf), [c2]);
      expect([c1, c2].withoutId('missing', idOf), [c1, c2]);
    });
  });

  group('entityAdd / entityUpdate / entityDelete', () {
    test('persists add, update, and delete through EntityStore', () {
      final store = Stores.bmcCredential;

      final afterAdd1 = entityAdd<BmcCredential>(store, const [], c1);
      expect(afterAdd1, [c1]);
      expect(store.fetch(), [c1]);

      final afterAdd2 = entityAdd(store, afterAdd1, c2);
      expect(afterAdd2, [c1, c2]);

      const c1Edited = BmcCredential(id: 'id-1', name: 'Alpha Edited', user: 'ops', pwd: 'new');
      final afterUpdate = entityUpdate(store, afterAdd2, c1, c1Edited, idOf);
      expect(afterUpdate, [c1Edited, c2]);
      expect(store.fetch().firstWhere((e) => e.id == 'id-1'), c1Edited);

      final afterDelete = entityDelete(store, afterUpdate, c1Edited, idOf);
      expect(afterDelete, [c2]);
      expect(store.fetch().map((e) => e.id).toList(), ['id-2']);
    });

    test('entityUpdate throws before writing to store when id changes', () {
      final store = Stores.bmcCredential;
      final list = entityAdd<BmcCredential>(store, const [], c1);
      const bad = BmcCredential(id: 'id-other', name: 'Other', user: 'root');

      expect(
        () => entityUpdate(store, list, c1, bad, idOf),
        throwsA(isA<ArgumentError>()),
      );
      expect(store.fetch(), [c1]);
    });
  });
}
