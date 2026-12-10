import 'dart:typed_data';

/// BLAKE3 (hash mode, 32-byte output) in pure Dart, for digests computed where
/// the native bridge may be unavailable (worker isolates). Same output as the
/// `blake3` crate (`blake3Hex` over FFI).
String blake3HexDart(List<int> input) {
  final out = _Hasher()..update(input);
  final sb = StringBuffer();
  for (final b in out.finalize()) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

const _mask = 0xFFFFFFFF;
const _chunkLen = 1024;
const _blockLen = 64;
const _chunkStart = 1;
const _chunkEnd = 2;
const _parent = 4;
const _root = 8;

const _iv = <int>[
  0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A, //
  0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
];

const _permutation = <int>[2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & _mask;

void _g(List<int> s, int a, int b, int c, int d, int mx, int my) {
  s[a] = (s[a] + s[b] + mx) & _mask;
  s[d] = _rotr(s[d] ^ s[a], 16);
  s[c] = (s[c] + s[d]) & _mask;
  s[b] = _rotr(s[b] ^ s[c], 12);
  s[a] = (s[a] + s[b] + my) & _mask;
  s[d] = _rotr(s[d] ^ s[a], 8);
  s[c] = (s[c] + s[d]) & _mask;
  s[b] = _rotr(s[b] ^ s[c], 7);
}

List<int> _compress(
  List<int> cv,
  List<int> block,
  int counter,
  int blockLen,
  int flags,
) {
  final s = <int>[
    ...cv,
    _iv[0], _iv[1], _iv[2], _iv[3], //
    counter & _mask, (counter >> 32) & _mask, blockLen, flags,
  ];
  var m = List<int>.of(block);
  for (var round = 0; round < 7; round++) {
    _g(s, 0, 4, 8, 12, m[0], m[1]);
    _g(s, 1, 5, 9, 13, m[2], m[3]);
    _g(s, 2, 6, 10, 14, m[4], m[5]);
    _g(s, 3, 7, 11, 15, m[6], m[7]);
    _g(s, 0, 5, 10, 15, m[8], m[9]);
    _g(s, 1, 6, 11, 12, m[10], m[11]);
    _g(s, 2, 7, 8, 13, m[12], m[13]);
    _g(s, 3, 4, 9, 14, m[14], m[15]);
    if (round < 6) m = [for (final i in _permutation) m[i]];
  }
  for (var i = 0; i < 8; i++) {
    s[i] ^= s[i + 8];
    s[i + 8] ^= cv[i];
  }
  return s;
}

List<int> _words(Uint8List block) {
  final data = ByteData.sublistView(block);
  return [for (var i = 0; i < 16; i++) data.getUint32(i * 4, Endian.little)];
}

final class _Output {
  _Output(this.cv, this.block, this.counter, this.blockLen, this.flags);

  final List<int> cv;
  final List<int> block;
  final int counter;
  final int blockLen;
  final int flags;

  List<int> chainingValue() =>
      _compress(cv, block, counter, blockLen, flags).sublist(0, 8);

  Uint8List rootBytes() {
    final words = _compress(cv, block, 0, blockLen, flags | _root);
    final out = ByteData(32);
    for (var i = 0; i < 8; i++) {
      out.setUint32(i * 4, words[i], Endian.little);
    }
    return out.buffer.asUint8List();
  }
}

final class _ChunkState {
  _ChunkState(this.cv, this.counter);

  List<int> cv;
  final int counter;
  final block = Uint8List(_blockLen);
  var blockLen = 0;
  var blocksCompressed = 0;

  int get len => _blockLen * blocksCompressed + blockLen;
  int get _startFlag => blocksCompressed == 0 ? _chunkStart : 0;

  void update(List<int> input, int from, int to) {
    while (from < to) {
      if (blockLen == _blockLen) {
        cv = _compress(cv, _words(block), counter, _blockLen, _startFlag)
            .sublist(0, 8);
        blocksCompressed++;
        block.fillRange(0, _blockLen, 0);
        blockLen = 0;
      }
      final take = (_blockLen - blockLen).clamp(0, to - from);
      block.setRange(blockLen, blockLen + take, input, from);
      blockLen += take;
      from += take;
    }
  }

  _Output output() => _Output(
    cv,
    _words(block),
    counter,
    blockLen,
    _startFlag | _chunkEnd,
  );
}

_Output _parentOutput(List<int> left, List<int> right) =>
    _Output(_iv, [...left, ...right], 0, _blockLen, _parent);

final class _Hasher {
  var _chunk = _ChunkState(_iv, 0);
  final _stack = <List<int>>[];

  void update(List<int> input) {
    var from = 0;
    while (from < input.length) {
      if (_chunk.len == _chunkLen) {
        var cv = _chunk.output().chainingValue();
        var total = _chunk.counter + 1;
        while (total & 1 == 0) {
          cv = _parentOutput(_stack.removeLast(), cv).chainingValue();
          total >>= 1;
        }
        _stack.add(cv);
        _chunk = _ChunkState(_iv, _chunk.counter + 1);
      }
      final take = (_chunkLen - _chunk.len).clamp(0, input.length - from);
      _chunk.update(input, from, from + take);
      from += take;
    }
  }

  Uint8List finalize() {
    var output = _chunk.output();
    for (var i = _stack.length - 1; i >= 0; i--) {
      output = _parentOutput(_stack[i], output.chainingValue());
    }
    return output.rootBytes();
  }
}
