import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/view/page/server/tab/card_height_cache.dart';
import 'package:server_box/view/widget/status/density.dart';

ServerCardItem _item(String id) => ServerCardItem(
  Spi(
    id: id,
    name: 'Host $id',
    ssh: const SshCredential(ip: '10.0.0.1'),
  ),
);

void main() {
  group('CardHeightCache', () {
    testWidgets('records, debounces, commits, looks up, and prunes stale heights', (
      tester,
    ) async {
      var mounted = true;
      var commits = 0;
      final cache = CardHeightCache(
        isMounted: () => mounted,
        onCommit: () => commits++,
      );
      addTearDown(cache.dispose);

      final itemA = _item('a');
      final items = {itemA.cardKey: itemA};

      cache.record(itemA.cardKey, state: 's1', height: 140.0);
      // Sub-threshold delta (<= 1.5) for same state is ignored.
      cache.record(itemA.cardKey, state: 's1', height: 141.0);
      expect(commits, 0);

      // Before debounce expires, lookup returns null.
      expect(cache.lookup(itemA.cardKey, 's1'), isNull);

      await tester.pump(const Duration(milliseconds: 120));
      expect(commits, 1);

      cache.commitPending(items, (_) => 's1');
      expect(cache.lookup(itemA.cardKey, 's1'), 140.0);
      expect(cache.lookup(itemA.cardKey, 's2'), isNull);

      // Recording a near-identical height against committed cache is a no-op.
      cache.record(itemA.cardKey, state: 's1', height: 141.2);
      await tester.pump(const Duration(milliseconds: 150));
      expect(commits, 1);

      // Pending entry whose state changed before commit is discarded.
      cache.record(itemA.cardKey, state: 's1', height: 200.0);
      await tester.pump(const Duration(milliseconds: 120));
      expect(commits, 2);
      cache.commitPending(items, (_) => 's2');
      expect(cache.lookup(itemA.cardKey, 's1'), 140.0);
      expect(cache.lookup(itemA.cardKey, 's2'), isNull);

      // Pruning when cache exceeds itemsByKey.length * 2 + 32.
      final many = {for (var i = 0; i < 40; i++) 'srv:k$i': _item('k$i')};
      for (final key in many.keys) {
        cache.record(key, state: 's1', height: 100.0);
      }
      await tester.pump(const Duration(milliseconds: 120));
      cache.commitPending(many, (_) => 's1');
      // Now commit with only itemA visible -> stale entries get pruned.
      cache.commitPending(items, (_) => 's1');
      expect(cache.lookup('srv:k0', 's1'), isNull);
      expect(cache.lookup(itemA.cardKey, 's1'), 140.0);

      // When unmounted, timer callback does not fire onCommit.
      mounted = false;
      cache.record(itemA.cardKey, state: 's3', height: 180.0);
      await tester.pump(const Duration(milliseconds: 150));
      expect(commits, 3);
    });

    testWidgets('syncLayout invalidates on significant text scale or column width change', (
      tester,
    ) async {
      final cache = CardHeightCache(isMounted: () => true, onCommit: () {});
      addTearDown(cache.dispose);

      expect(cache.epoch, 0);
      cache.syncLayout(const Size(400, 800), 1.0);
      expect(cache.epoch, 0);
      expect(cache.lastViewport, const Size(400, 800));

      // Small scale delta (<= 0.01) and small width delta (<= 48) do not invalidate.
      cache.syncLayout(const Size(420, 800), 1.005);
      expect(cache.epoch, 0);

      // Significant text scale change invalidates.
      cache.syncLayout(const Size(420, 800), 1.25);
      expect(cache.epoch, 1);

      // Significant column width change invalidates.
      cache.syncLayout(const Size(550, 800), 1.25);
      expect(cache.epoch, 2);
    });

    testWidgets('publishAuto coalesces updates in a frame and clearViewport resets it', (
      tester,
    ) async {
      final cache = CardHeightCache(isMounted: () => true, onCommit: () {});
      addTearDown(cache.dispose);

      cache.syncLayout(const Size(800, 600), 1.0);
      cache.publishAuto(ServerListDensity.cards);
      cache.publishAuto(ServerListDensity.rows);
      expect(cache.autoDensity.value, isNull);

      tester.binding.scheduleFrame();
      await tester.pump();
      expect(cache.autoDensity.value, ServerListDensity.rows);

      cache.clearViewport();
      expect(cache.lastViewport, isNull);
      tester.binding.scheduleFrame();
      await tester.pump();
      expect(cache.autoDensity.value, isNull);
    });
  });
}
