import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/status/time_seq.dart';

class _Sample implements TimeSeqIface<_Sample> {
  _Sample(this.id, this.value);

  final String id;
  final int value;

  @override
  bool same(_Sample other) => id == other.id;

  @override
  String toString() => '_Sample($id:$value)';
}

class _TestSeq extends TimeSeq<_Sample> {
  _TestSeq();

  _TestSeq.copy(_TestSeq super.source) : allowAdvance = source.allowAdvance, super.copy();

  bool allowAdvance = true;
  int updateCalls = 0;

  @override
  bool advances(List<_Sample> next) => allowAdvance;

  @override
  void onUpdate() {
    updateCalls++;
  }
}

void main() {
  group('Fifo', () {
    test('defaults to capacity 30 and evicts oldest elements past capacity', () {
      final fifo = Fifo<int>(capacity: 3);
      expect(fifo.capacity, 3);
      expect(fifo, isEmpty);

      fifo.add(1);
      fifo.add(2);
      fifo.add(3);
      expect(fifo, [1, 2, 3]);

      fifo.add(4);
      expect(fifo, [2, 3, 4]);

      fifo.add(5);
      expect(fifo, [3, 4, 5]);
    });

    test('supports indexed access, mutation, and clear', () {
      final fifo = Fifo<String>(capacity: 4, list: ['a', 'b']);
      expect(fifo[0], 'a');
      fifo[1] = 'B';
      expect(fifo, ['a', 'B']);

      fifo.clear();
      expect(fifo, isEmpty);
      expect(fifo.length, 0);
    });

    test('throws UnsupportedError when setting length directly', () {
      final fifo = Fifo<int>(capacity: 5);
      expect(() => fifo.length = 2, throwsUnsupportedError);
    });

    test('evicts excess items when constructed with an oversized list', () {
      final fifo = Fifo<int>(capacity: 2, list: [1, 2, 3, 4]);
      fifo.add(5);
      expect(fifo, [4, 5]);
    });
  });

  group('TimeSeq', () {
    test('tracks baseline and window across updates', () {
      final seq = _TestSeq();
      expect(seq.pre, isEmpty);
      expect(seq.now, isEmpty);
      expect(seq.hasWindow, isFalse);
      expect(seq.appeared(0), isFalse);

      final a1 = _Sample('a', 10);
      final b1 = _Sample('b', 20);
      seq.update([a1, b1]);

      expect(seq.pre, isEmpty);
      expect(seq.now, [a1, b1]);
      expect(seq.hasWindow, isFalse);
      expect(seq.updateCalls, 1);

      final a2 = _Sample('a', 15);
      final b2 = _Sample('b', 30);
      seq.update([a2, b2]);

      expect(seq.hasWindow, isTrue);
      expect(seq.pre, [a1, b1]);
      expect(seq.now, [a2, b2]);
      expect(seq.appeared(0), isFalse);
      expect(seq.appeared(1), isFalse);
      expect(seq.updateCalls, 2);
    });

    test('aligns previous samples when order changes or items appear/disappear', () {
      final seq = _TestSeq();
      final a1 = _Sample('a', 1);
      final b1 = _Sample('b', 2);
      seq.update([a1, b1]);

      // Swap order and add a brand-new device 'c'.
      final b2 = _Sample('b', 20);
      final c2 = _Sample('c', 30);
      final a2 = _Sample('a', 10);
      seq.update([b2, c2, a2]);

      expect(seq.hasWindow, isTrue);
      expect(seq.pre[0], same(b1));
      expect(seq.pre[1], same(c2)); // newly appeared: paired with itself
      expect(seq.pre[2], same(a1));

      expect(seq.appeared(0), isFalse);
      expect(seq.appeared(1), isTrue);
      expect(seq.appeared(2), isFalse);
      expect(seq.appeared(99), isFalse);

      // Remove 'b' and 'c'.
      final a3 = _Sample('a', 100);
      seq.update([a3]);
      expect(seq.hasWindow, isTrue);
      expect(seq.pre, [a2]);
      expect(seq.now, [a3]);
      expect(seq.appeared(0), isFalse);
    });

    test('clears window on empty update and rebuilds baseline on next update', () {
      final seq = _TestSeq();
      seq.update([_Sample('a', 1)]);
      seq.update([_Sample('a', 2)]);
      expect(seq.hasWindow, isTrue);

      seq.update(const []);
      expect(seq.now, isEmpty);
      expect(seq.hasWindow, isFalse);

      seq.update([_Sample('a', 3)]);
      expect(seq.pre, isEmpty);
      expect(seq.hasWindow, isFalse);
    });

    test('skips update when advances returns false', () {
      final seq = _TestSeq();
      final a1 = _Sample('a', 1);
      final a2 = _Sample('a', 2);
      seq.update([a1]);
      seq.update([a2]);
      expect(seq.updateCalls, 2);

      seq.allowAdvance = false;
      seq.update([_Sample('a', 3)]);

      expect(seq.pre, [a1]);
      expect(seq.now, [a2]);
      expect(seq.updateCalls, 2);
    });

    test('TimeSeq.copy snapshots pre and now independently of live source', () {
      final live = _TestSeq();
      final a1 = _Sample('a', 1);
      final a2 = _Sample('a', 2);
      live.update([a1]);
      live.update([a2]);

      final snap = _TestSeq.copy(live);
      expect(snap.hasWindow, isTrue);
      expect(snap.pre, [a1]);
      expect(snap.now, [a2]);

      final a3 = _Sample('a', 3);
      live.update([a3]);

      expect(live.pre, [a2]);
      expect(live.now, [a3]);
      expect(snap.pre, [a1]);
      expect(snap.now, [a2]);
    });
  });

  group('window arithmetic helpers', () {
    test('elapsedSeconds returns positive difference or null', () {
      expect(elapsedSeconds(null, 100), isNull);
      expect(elapsedSeconds(100, 100), isNull);
      expect(elapsedSeconds(105, 100), isNull);
      expect(elapsedSeconds(100, 105), 5.0);
    });

    test('counterDelta returns non-negative delta or null on wrap/reset', () {
      expect(counterDelta(10, 10), 0);
      expect(counterDelta(10, 25), 15);
      expect(counterDelta(25, 10), isNull);
    });

    test('counterDeltaBig handles large BigInt counters and backwards jumps', () {
      final big = BigInt.parse('18446744073709551615');
      final bigger = big + BigInt.from(4096);
      expect(counterDeltaBig(big, big), BigInt.zero);
      expect(counterDeltaBig(big, bigger), BigInt.from(4096));
      expect(counterDeltaBig(bigger, big), isNull);
    });
  });
}
