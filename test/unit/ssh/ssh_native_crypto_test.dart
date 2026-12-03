// The native SSH record cipher and MAC, checked against the pointycastle
// implementation they replace. Build the native library first:
// cargo build -p sbm_ffi
//
// The Rust side has its own vectors (crates/sbm_ffi/src/api/ssh_crypto.rs,
// NIST SP 800-38A and RFC 4231). What those cannot show is whether the Dart
// wrapper drives it the way dartssh2 drives a cipher: keyed once and then fed
// packet after packet, with the counter and the chaining block carrying across
// the calls, and a MAC that is reused for every packet of a connection. A
// mistake there does not fail loudly — it produces a valid-looking packet the
// peer cannot authenticate, some way into a session.

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
// Not exported from the barrel.
// ignore_for_file: implementation_imports
import 'package:dartssh2/src/hostkey/hostkey_ecdsa.dart';
import 'package:dartssh2/src/hostkey/hostkey_ed25519.dart';
import 'package:dartssh2/src/hostkey/hostkey_mldsa44_ed25519.dart';
import 'package:dartssh2/src/kex/kex_mlkem768_x25519.dart';
import 'package:dartssh2/src/kex/kex_mlkem_nist.dart';
import 'package:dartssh2/src/kex/kex_nist.dart';
import 'package:dartssh2/src/kex/kex_sntrup761_x25519.dart';
import 'package:dartssh2/src/kex/kex_x25519.dart';
import 'package:dartssh2/src/utils/bcrypt.dart' as builtin_bcrypt;
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:pinenacl/tweetnacl.dart';
import 'package:pointycastle/export.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/ssh/native_crypto.dart';

import '../../helpers/rust_lib_helper.dart';

/// A packet's worth of bytes, block-aligned, varying with [seed].
Uint8List _bytes(int length, [int seed = 1]) {
  return Uint8List.fromList(
    List.generate(length, (i) => (i * 31 + seed * 17) & 0xff),
  );
}

/// Every packet the transport would put through one direction of a connection,
/// concatenated, so that a state mistake at any packet shows up in the result.
Uint8List _runPackets(BlockCipher cipher, List<Uint8List> packets) {
  final out = BytesBuilder(copy: true);
  for (final packet in packets) {
    out.add(cipher.processAll(packet));
  }
  return out.takeBytes();
}

void main() {
  const native = NativeSshCrypto();

  setUpAll(initRustLibForTest);
  // Every 'agrees with pointycastle' comparison reaches its reference
  // implementation through `SSHCipherType.createCipher`, which reads this
  // global. A group that left it set would have those tests comparing the
  // native implementation with itself, and passing.
  setUp(() => sshCryptoBackend = null);
  tearDown(() => sshCryptoBackend = null);
  _asymmetricTests(native);

  group('record cipher', () {
    // Every block cipher the backend claims. AES-GCM goes through `createAead`
    // instead — see the group of its own below — and ChaCha20-Poly1305 is not
    // claimed at all.
    const ciphers = {
      SSHCipherType.aes128ctr: 16,
      SSHCipherType.aes192ctr: 24,
      SSHCipherType.aes256ctr: 32,
      SSHCipherType.aes128cbc: 16,
      SSHCipherType.aes192cbc: 24,
      SSHCipherType.aes256cbc: 32,
    };

    for (final entry in ciphers.entries) {
      final type = entry.key;
      final keySize = entry.value;

      for (final forEncryption in [true, false]) {
        final direction = forEncryption ? 'encrypting' : 'decrypting';

        test('${type.name} agrees with pointycastle when $direction', () {
          final key = _bytes(keySize, 3);
          final iv = _bytes(16, 5);
          // Sizes a real session produces: a keystroke, a window of output, a
          // large read. All block-aligned, which is what the framing gives.
          final packets = [
            _bytes(16, 1),
            _bytes(48, 2),
            _bytes(16, 3),
            _bytes(4096, 4),
          ];

          final fallback = type.createCipher(
            key,
            iv,
            forEncryption: forEncryption,
          );
          final backend = native.createBlockCipher(
            type.name,
            key,
            iv,
            forEncryption: forEncryption,
          );
          expect(backend, isNotNull, reason: '${type.name} should be native');

          expect(
            _runPackets(backend!, packets),
            _runPackets(fallback, packets),
          );
        });
      }
    }

    test('a CTR keystream does not depend on how the packets are cut', () {
      final key = _bytes(32, 3);
      final iv = _bytes(16, 5);
      final whole = _bytes(4096, 9);

      final once = native.createBlockCipher(
        'aes256-ctr',
        key,
        iv,
        forEncryption: true,
      )!;
      final split = native.createBlockCipher(
        'aes256-ctr',
        key,
        iv,
        forEncryption: true,
      )!;

      final cut = <Uint8List>[];
      for (var off = 0; off < whole.length; off += 16) {
        cut.add(Uint8List.sublistView(whole, off, off + 16));
      }

      expect(_runPackets(split, cut), _runPackets(once, [whole]));
    });

    test('CBC decrypting undoes CBC encrypting across packets', () {
      final key = _bytes(32, 3);
      final iv = _bytes(16, 5);
      final packets = [_bytes(32, 1), _bytes(16, 2), _bytes(64, 3)];

      final enc = native.createBlockCipher(
        'aes256-cbc',
        key,
        iv,
        forEncryption: true,
      )!;
      final dec = native.createBlockCipher(
        'aes256-cbc',
        key,
        iv,
        forEncryption: false,
      )!;

      for (final packet in packets) {
        expect(dec.processAll(enc.processAll(packet)), packet);
      }
    });

    test('processBlock writes one block at the offset it is given', () {
      final key = _bytes(32, 3);
      final iv = _bytes(16, 5);
      final data = _bytes(48, 7);

      final viaBlocks = native.createBlockCipher(
        'aes256-ctr',
        key,
        iv,
        forEncryption: true,
      )!;
      final viaBulk = native.createBlockCipher(
        'aes256-ctr',
        key,
        iv,
        forEncryption: true,
      )!;

      final out = Uint8List(data.length);
      for (var off = 0; off < data.length; off += 16) {
        expect(viaBlocks.processBlock(data, off, out, off), 16);
      }

      expect(out, viaBulk.processAll(data));
    });

    test('an algorithm the backend has no implementation for answers null', () {
      // What dartssh2 reads as "use pointycastle". The transport computes both
      // AEAD ciphers itself, so this is the path they take.
      expect(
        native.createBlockCipher(
          'aes256-gcm@openssh.com',
          _bytes(32),
          _bytes(16),
          forEncryption: true,
        ),
        isNull,
      );
    });

    test('re-keying is refused rather than silently ignored', () {
      final cipher = native.createBlockCipher(
        'aes256-ctr',
        _bytes(32),
        _bytes(16),
        forEncryption: true,
      )!;
      expect(() => cipher.reset(), throwsStateError);
      expect(() => cipher.init(true, null), throwsStateError);
    });
  });

  // pointycastle's GHASH is a bit at a time, 1.9 MiB/s
  // (lollipopkit/dartssh2#19). What the native one has to be is the same bytes.
  group('aes-gcm', () {
    Uint8List pointycastle(
      bool encrypt,
      Uint8List key,
      Uint8List nonce,
      Uint8List aad,
      Uint8List input,
    ) =>
        (GCMBlockCipher(AESEngine())
              ..init(encrypt, AEADParameters(KeyParameter(key), 128, nonce, aad)))
            .process(input);

    /// The nonce of the [n]th packet, as the transport counts them.
    Uint8List nonce(int n) => Uint8List.fromList([...List.filled(11, 7), n]);

    for (final (name, keySize) in [
      ('aes128-gcm@openssh.com', 16),
      ('aes256-gcm@openssh.com', 32),
    ]) {
      test('$name seals what pointycastle seals, packet after packet', () {
        final key = _bytes(keySize, 3);
        final aead = native.createAead(name, key)!;
        for (var n = 0; n < 4; n++) {
          final aad = _bytes(4, n);
          final packet = _bytes(32 + 16 * n, n + 5);
          expect(
            aead.seal(nonce(n), aad, packet),
            pointycastle(true, key, nonce(n), aad, packet),
            reason: 'packet $n',
          );
        }
      });

      test('$name opens what pointycastle sealed, and the reverse', () {
        final key = _bytes(keySize, 9);
        final aead = native.createAead(name, key)!;
        final aad = _bytes(4, 2);
        final packet = _bytes(64, 4);

        final theirs = pointycastle(true, key, nonce(1), aad, packet);
        expect(aead.open(nonce(1), aad, theirs), packet);

        final ours = aead.seal(nonce(2), aad, packet);
        expect(pointycastle(false, key, nonce(2), aad, ours), packet);
      });
    }

    test('anything altered is null, not an exception', () {
      final aead = native.createAead('aes256-gcm@openssh.com', _bytes(32))!;
      final aad = _bytes(4);
      final sealed = aead.seal(nonce(0), aad, _bytes(48));

      final flipped = Uint8List.fromList(sealed)..[3] ^= 1;
      expect(aead.open(nonce(0), aad, flipped), isNull);
      expect(aead.open(nonce(1), aad, sealed), isNull);
      expect(aead.open(nonce(0), _bytes(4, 9), sealed), isNull);
    });

    // The transfer worker's isolate: no `RustLib.init` there until it does
    // its own, and a transfer is where GCM's speed is felt.
    test('another isolate installs it once, and seals through it', () async {
      final lib = rustLibPathForTest();
      // `expect` belongs to the test's isolate, so the answers come back.
      final (once, sealed) = await Isolate.run(() async {
        final first = installNativeSshCrypto(
          library: ExternalLibrary.open(lib),
        );
        final once = identical(installNativeSshCrypto(), first);
        await first;
        final aead = sshCryptoBackend!.createAead(
          'aes128-gcm@openssh.com',
          Uint8List(16),
        );
        return (
          once,
          aead!.seal(Uint8List(12), Uint8List(0), Uint8List(32)).length,
        );
      });
      expect(once, isTrue);
      expect(sealed, 32 + 16);
    });

    test('ChaCha20-Poly1305 is left to pointycastle', () {
      expect(
        native.createAead('chacha20-poly1305@openssh.com', _bytes(64)),
        isNull,
      );
    });
  });

  group('packet mac', () {
    // Both the plain and the truncated forms of each hash. The `-etm` variants
    // are not listed because they resolve to the same `hmacName` and size — it
    // is `SSHMacType.hmacName` that strips the suffix, and that is covered by
    // the round trip through `createMac` below.
    const macs = [
      SSHMacType.hmacMd5,
      SSHMacType.hmacSha1,
      SSHMacType.hmacSha256,
      SSHMacType.hmacSha512,
      SSHMacType.hmacSha256_96,
      SSHMacType.hmacSha512_96,
    ];

    for (final type in macs) {
      test('${type.name} agrees with pointycastle', () {
        final key = _bytes(type.keySize, 11);
        final fallback = type.createMac(key);
        final backend = native.createMac(type.hmacName, key, type.macSize);
        expect(backend, isNotNull, reason: '${type.hmacName} should be native');
        expect(backend!.macSize, type.macSize);
        expect(fallback.macSize, type.macSize);

        // Fed the way the transport feeds it: a sequence number, then the
        // packet — and then again for the next packet on the same instance.
        for (var seq = 0; seq < 3; seq++) {
          final packet = _bytes(64 + seq * 16, seq);
          final sn = Uint8List(4)..buffer.asByteData().setUint32(0, seq);

          for (final mac in [fallback, backend]) {
            mac.update(sn, 0, sn.length);
            mac.update(packet, 0, packet.length);
          }

          final expected = Uint8List(fallback.macSize);
          fallback.doFinal(expected, 0);
          final got = Uint8List(backend.macSize);
          backend.doFinal(got, 0);

          expect(got, expected, reason: 'packet $seq');
        }
      });
    }

    test('the -etm variants resolve to the same tag as their base', () {
      final key = _bytes(SSHMacType.hmacSha256Etm.keySize, 11);
      final packet = _bytes(128, 2);

      final etm = SSHMacType.hmacSha256Etm.createMac(key);
      final base = SSHMacType.hmacSha256.createMac(key);

      expect(etm.process(packet), base.process(packet));
    });

    test('doFinal writes at the offset it is given and leaves no state', () {
      final key = _bytes(32, 11);
      final mac = native.createMac('hmac-sha2-256', key, 32)!;
      final packet = _bytes(64, 4);

      final first = Uint8List(40);
      mac.update(packet, 0, packet.length);
      expect(mac.doFinal(first, 8), 32);

      // The same input again must give the same tag — a leaked update from the
      // previous packet would show up here and nowhere else.
      final second = Uint8List(32);
      mac.update(packet, 0, packet.length);
      mac.doFinal(second, 0);

      expect(Uint8List.sublistView(first, 8), second);
      expect(Uint8List.sublistView(first, 0, 8), Uint8List(8));
    });

    test('an algorithm the backend has no implementation for answers null', () {
      expect(native.createMac('hmac-ripemd160', _bytes(20), 20), isNull);
    });

    test('re-keying is refused rather than silently ignored', () {
      final mac = native.createMac('hmac-sha2-256', _bytes(32), 32)!;
      expect(() => mac.init(KeyParameter(_bytes(32))), throwsStateError);
    });
  });

  group('installed backend', () {
    tearDown(() => sshCryptoBackend = null);

    test('is what SSHCipherType and SSHMacType then build', () {
      sshCryptoBackend = native;

      final cipher = SSHCipherType.aes256ctr.createCipher(
        _bytes(32, 3),
        _bytes(16, 5),
        forEncryption: true,
      );
      expect(cipher, isA<SSHBulkBlockCipher>());

      // And produces what the implementation it replaced produced.
      sshCryptoBackend = null;
      final fallback = SSHCipherType.aes256ctr.createCipher(
        _bytes(32, 3),
        _bytes(16, 5),
        forEncryption: true,
      );
      expect(fallback, isNot(isA<SSHBulkBlockCipher>()));

      final packet = _bytes(256, 6);
      expect(cipher.processAll(packet), fallback.processAll(packet));
    });

    test('leaves an algorithm it does not implement on pointycastle', () {
      sshCryptoBackend = native;

      // `hmac-md5` and every cipher in `SSHCipherType` are implemented, so the
      // only reachable unimplemented algorithm is one the backend is asked for
      // by name. `SSHMacType` is where that happens.
      expect(native.createMac('hmac-ripemd160', _bytes(20), 20), isNull);
      expect(
        native.createBlockCipher(
          'aes256-gcm@openssh.com',
          _bytes(32),
          _bytes(12),
          forEncryption: true,
        ),
        isNull,
      );

      // And an implemented one still comes back native, so the null above is a
      // refusal of that algorithm rather than of everything.
      expect(
        SSHCipherType.aes256ctr.createCipher(
          _bytes(32),
          _bytes(16),
          forEncryption: true,
        ),
        isA<SSHBulkBlockCipher>(),
      );
    });
  });
}

/// Generated by ssh-keygen. Private keys in a test file are what
/// `false_secrets` exists for.
const _ed25519Pem = '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACAmeIqTaKVgK3jyqh4LHAn/4XF3L+mFu2FuSIb2WCRxQwAAAIjjp0Dr46dA
6wAAAAtzc2gtZWQyNTUxOQAAACAmeIqTaKVgK3jyqh4LHAn/4XF3L+mFu2FuSIb2WCRxQw
AAAECuXvUxDg2J8RvI6EoCFTBjjLrotdM94vQdVdEEUghqRyZ4ipNopWArePKqHgscCf/h
cXcv6YW7YW5IhvZYJHFDAAAABHRlc3QB
-----END OPENSSH PRIVATE KEY-----''';

const _ed25519EncPem = '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAACmFlczI1Ni1jdHIAAAAGYmNyeXB0AAAAGAAAABAg5Riwua
5beS4snWWUidONAAAAGAAAAAEAAAAzAAAAC3NzaC1lZDI1NTE5AAAAIEDCcGtimUlgaIHj
G1FSAGBNXDjxJpZ4d+uUiVxL0N8oAAAAkDONlRPg/9bWYy0tjcW/wn00ojgtXOZUblfZHR
phdwU92jyvjO0h8UnsMsSXjJRGzdq/DdVbNTVoqgYAbCCK3hwrtJIj8c7j5T+l6KzhI7a3
FjyMnkPazhD4KqM6JIhL2ODTcXfue7n0u/gRKVYHjCRQEoxKqUGHs9AHgfp5LtKRkxUsN9
tnsPaek1tyG3JuTQ==
-----END OPENSSH PRIVATE KEY-----''';

/// One ECDSA key per curve, so nistp384 and nistp521 are exercised rather than
/// assumed to work because nistp256 does.
const _ecdsaPems = {
  'nistp256': '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAaAAAABNlY2RzYS
1zaGEyLW5pc3RwMjU2AAAACG5pc3RwMjU2AAAAQQQc1TjnppHiTdGaj+xNnQh++l3GSBgB
6B4BlLnkJ10nCLhqi2pNOgRaOLtKNOLNJ5MAamrAVozurBrjnMYUp5mUAAAAoCz+zxAs/s
8QAAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBBzVOOemkeJN0ZqP
7E2dCH76XcZIGAHoHgGUueQnXScIuGqLak06BFo4u0o04s0nkwBqasBWjO6sGuOcxhSnmZ
QAAAAgP0rwW2WsQ8RYnxy27cil8AleViluaY3v0eI2eO9/aYwAAAAEdGVzdAECAwQ=
-----END OPENSSH PRIVATE KEY-----''',
  'nistp384': '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAiAAAABNlY2RzYS
1zaGEyLW5pc3RwMzg0AAAACG5pc3RwMzg0AAAAYQRGaoYVZIzZ1y6JsatgxxaOAI8h2lqG
/gl7cmw+f+/hURgI1AMX/rEBCcWBBuIzm8ssuH1tedxlKSJWtdE1glWzCaF+9BbFGFRTEm
p6NuXMfSCSY1pFbXpBZz1egWUSFp4AAADQTIdrYUyHa2EAAAATZWNkc2Etc2hhMi1uaXN0
cDM4NAAAAAhuaXN0cDM4NAAAAGEERmqGFWSM2dcuibGrYMcWjgCPIdpahv4Je3JsPn/v4V
EYCNQDF/6xAQnFgQbiM5vLLLh9bXncZSkiVrXRNYJVswmhfvQWxRhUUxJqejblzH0gkmNa
RW16QWc9XoFlEhaeAAAAMQCIYAtyPzGXA5XKGckx3qGtgCVj4lnEg5WaWODamwpMaUBCxj
+OYsSChPCT+Je9LiAAAAAEdGVzdAECAw==
-----END OPENSSH PRIVATE KEY-----''',
  'nistp521': '''
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAArAAAABNlY2RzYS
1zaGEyLW5pc3RwNTIxAAAACG5pc3RwNTIxAAAAhQQB23gkXUanXJbChGTxtTXO4Noaj2N3
uYiAnB+IuSfIW12ow3NqXLoUtYfhFvjYMjAoE8uM2aw+/zwBmC1ExTsHkFIA18JEBY2THT
h0iUAy461UQn+llledNHN9wTbbpvdT9W3OrJwuRWAuy3yHnPDDyylit0/0bd4PNA+V9sUr
V6BK+mgAAAEIUBehllAXoZYAAAATZWNkc2Etc2hhMi1uaXN0cDUyMQAAAAhuaXN0cDUyMQ
AAAIUEAdt4JF1Gp1yWwoRk8bU1zuDaGo9jd7mIgJwfiLknyFtdqMNzaly6FLWH4Rb42DIw
KBPLjNmsPv88AZgtRMU7B5BSANfCRAWNkx04dIlAMuOtVEJ/pZZXnTRzfcE226b3U/Vtzq
ycLkVgLst8h5zww8spYrdP9G3eDzQPlfbFK1egSvpoAAAAQgGyv0+C8/Sq5hb4cHn3yxnQ
PeFOCqJ1FomMr7/kiopQLF50UlxoPfpTnx6zNKVWQlpUitFgb3UjZsxiFo6bD072QgAAAA
R0ZXN0AQIDBAUG
-----END OPENSSH PRIVATE KEY-----''',
};

void _asymmetricTests(NativeSshCrypto native) {
  final message = Uint8List.fromList(List.generate(48, (i) => i * 7 & 0xff));

  group('x25519', () {
    test('both implementations reach the same secret', () {
      final a = native.x25519KeyPair()!;
      final b = native.x25519KeyPair()!;

      // Native against native, then each side re-derived by the built-in.
      final nativeAb = native.x25519SharedSecret(a.$1, b.$2)!;
      final nativeBa = native.x25519SharedSecret(b.$1, a.$2)!;
      expect(nativeAb, nativeBa);

      // `SSHKexX25519` has no public constructor taking a known keypair, so
      // the built-in side is reached through the same pinenacl call its private
      // wrapper makes.
      final builtinAb = TweetNaCl.crypto_scalarmult(Uint8List(32), a.$1, b.$2);
      expect(builtinAb, nativeAb);
    });

    test('a low-order peer point is refused end to end', () async {
      // The refusal moved into `SSHKexX25519` so that it applies whether or not
      // a backend is installed. What is checked here is that installing one
      // does not route around it — the native side refuses, the seam falls
      // back, and the built-in refuses too.
      for (final backend in [null, native]) {
        sshCryptoBackend = backend;
        final kex = await SSHKexX25519.createAsync();
        expect(
          () => kex.computeSecretAsync(Uint8List(32)),
          throwsA(isA<SSHHandshakeError>()),
          reason: 'backend: ${backend == null ? 'none' : 'native'}',
        );
      }
    });
  });

  group('ed25519', () {
    late SSHKeyPair pair;
    late SSHEd25519PublicKey pub;

    setUp(() {
      sshCryptoBackend = null;
      pair = SSHKeyPair.fromPem(_ed25519Pem).first;
      pub = pair.toPublicKey() as SSHEd25519PublicKey;
    });
    tearDown(() => sshCryptoBackend = null);

    test('signs the same bytes as the built-in', () {
      // Ed25519 is deterministic, so this is a byte comparison rather than a
      // cross-verification.
      final builtin = pair.sign(message) as SSHEd25519Signature;
      sshCryptoBackend = native;
      final fromNative = pair.sign(message) as SSHEd25519Signature;
      expect(fromNative.signature, builtin.signature);
    });

    test('each accepts what the other signed', () {
      final builtin = pair.sign(message) as SSHEd25519Signature;
      expect(pub.verify(message, builtin), isTrue);
      expect(native.ed25519Verify(pub.key, message, builtin.signature), isTrue);

      sshCryptoBackend = native;
      final fromNative = pair.sign(message) as SSHEd25519Signature;
      expect(pub.verify(message, fromNative), isTrue);
      sshCryptoBackend = null;
      expect(pub.verify(message, fromNative), isTrue);
    });

    test('every tampering is refused by both', () {
      final good = pair.sign(message) as SSHEd25519Signature;

      for (var bit = 0; bit < 8; bit++) {
        final index = bit * 8 % good.signature.length;
        final bad = Uint8List.fromList(good.signature)..[index] ^= 1 << (bit % 8);
        expect(
          native.ed25519Verify(pub.key, message, bad),
          isFalse,
          reason: 'native accepted a signature with byte $index flipped',
        );
        sshCryptoBackend = null;
        expect(
          () => pub.verify(message, SSHEd25519Signature(bad)),
          throwsA(anything),
          reason: 'the built-in accepted byte $index flipped',
        );
      }

      // A different message under a valid signature, and a valid signature
      // under a different key.
      final otherMessage = Uint8List.fromList(message)..[0] ^= 1;
      expect(
        native.ed25519Verify(pub.key, otherMessage, good.signature),
        isFalse,
      );
      final otherKey = Uint8List.fromList(pub.key)..[0] ^= 1;
      expect(native.ed25519Verify(otherKey, message, good.signature), isFalse);
    });

    test('malformed input is false, and never an exception', () {
      expect(native.ed25519Verify(Uint8List(31), message, Uint8List(64)), isFalse);
      expect(native.ed25519Verify(Uint8List(32), message, Uint8List(63)), isFalse);
      expect(native.ed25519Verify(Uint8List(0), message, Uint8List(0)), isFalse);
    });
  });

  group('ecdsa', () {
    tearDown(() => sshCryptoBackend = null);

    for (final entry in _ecdsaPems.entries) {
      final curve = entry.key;

      // Cross-verification, not byte comparison: pointycastle's ECDSA is
      // randomised and the native one is RFC 6979 deterministic, so the two
      // never produce the same signature for the same input. What has to hold
      // is that each accepts the other's.
      test('$curve — each accepts what the other signed', () {
        sshCryptoBackend = null;
        final pair = SSHKeyPair.fromPem(entry.value).first;
        final pub = pair.toPublicKey() as SSHEcdsaPublicKey;

        final builtin = pair.sign(_ecdsaMessage) as SSHEcdsaSignature;
        expect(pub.verify(_ecdsaMessage, builtin), isTrue);
        expect(
          native.ecdsaVerify(curve, pub.q, _ecdsaMessage, builtin.r, builtin.s),
          isTrue,
          reason: 'native rejected a signature pointycastle made',
        );

        final fromNative = native.ecdsaSign(curve, _ecdsaD(pair), _ecdsaMessage)!;
        expect(
          pub.verify(
            _ecdsaMessage,
            SSHEcdsaSignature('ecdsa-sha2-$curve', fromNative.$1, fromNative.$2),
          ),
          isTrue,
          reason: 'pointycastle rejected a signature native made',
        );
      });

      test('$curve — tampering is refused by both', () {
        sshCryptoBackend = null;
        final pair = SSHKeyPair.fromPem(entry.value).first;
        final pub = pair.toPublicKey() as SSHEcdsaPublicKey;
        final good = pair.sign(_ecdsaMessage) as SSHEcdsaSignature;

        for (final bad in [
          SSHEcdsaSignature('ecdsa-sha2-$curve', good.r + BigInt.one, good.s),
          SSHEcdsaSignature('ecdsa-sha2-$curve', good.r, good.s + BigInt.one),
          SSHEcdsaSignature('ecdsa-sha2-$curve', good.s, good.r),
        ]) {
          expect(pub.verify(_ecdsaMessage, bad), isFalse);
          expect(
            native.ecdsaVerify(curve, pub.q, _ecdsaMessage, bad.r, bad.s),
            isFalse,
          );
        }

        final other = Uint8List.fromList(_ecdsaMessage)..[0] ^= 1;
        expect(pub.verify(other, good), isFalse);
        expect(
          native.ecdsaVerify(curve, pub.q, other, good.r, good.s),
          isFalse,
        );
      });

      test('$curve — signing through the seam verifies unchanged', () {
        // The path a real connection takes: the backend installed, and the
        // result checked by the implementation it replaced.
        final pair = SSHKeyPair.fromPem(entry.value).first;
        final pub = pair.toPublicKey() as SSHEcdsaPublicKey;
        sshCryptoBackend = native;
        final sig = pair.sign(_ecdsaMessage) as SSHEcdsaSignature;
        sshCryptoBackend = null;
        expect(pub.verify(_ecdsaMessage, sig), isTrue);
      });
    }

    test('a curve the backend does not implement falls back', () {
      expect(native.ecdsaSign('nistp192', BigInt.one, _ecdsaMessage), isNull);
      expect(
        native.ecdsaVerify(
          'nistp192',
          Uint8List(0),
          _ecdsaMessage,
          BigInt.one,
          BigInt.one,
        ),
        isNull,
      );
    });
  });

  group('bcrypt_pbkdf', () {
    tearDown(() => sshCryptoBackend = null);

    test('derives what the built-in derives', () {
      final pass = Uint8List.fromList('hunter2'.codeUnits);
      final salt = Uint8List.fromList(List.generate(16, (i) => i * 11 & 0xff));

      final builtin = Uint8List(48);
      builtin_bcrypt.bcrypt_pbkdf(
        pass,
        pass.length,
        salt,
        salt.length,
        builtin,
        builtin.length,
        16,
      );

      expect(native.bcryptPbkdf(pass, salt, 16, 48), builtin);
    });

    test('opens a key the built-in opens', () {
      sshCryptoBackend = native;
      final viaNative = SSHKeyPair.fromPem(_ed25519EncPem, 'hunter2').first;
      sshCryptoBackend = null;
      final viaBuiltin = SSHKeyPair.fromPem(_ed25519EncPem, 'hunter2').first;

      // Not `toPem()`: it writes a random check integer, so two encodings of
      // one key differ. The public half and a signature over a fixed message
      // are what identify the private key that came out.
      expect(viaNative.toPublicKey().encode(), viaBuiltin.toPublicKey().encode());
      expect(
        (viaNative.sign(_ecdsaMessage) as SSHEd25519Signature).signature,
        (viaBuiltin.sign(_ecdsaMessage) as SSHEd25519Signature).signature,
      );
    });

    test('a wrong passphrase still fails with the backend installed', () {
      sshCryptoBackend = native;
      expect(
        () => SSHKeyPair.fromPem(_ed25519EncPem, 'wrong'),
        throwsA(isA<SSHKeyDecryptError>()),
      );
    });
  });

  group('mlkem768x25519-sha256', () {
    tearDown(() => sshCryptoBackend = null);

    test('client and server reach the same 32-byte hybrid shared secret',
        () async {
      sshCryptoBackend = native;
      expect(native.supportsMlKem768, isTrue);

      final clientKex = await SSHKexMlKem768X25519.createAsync(native);
      expect(clientKex.publicKey.length, 1216);

      final clientEk = clientKex.publicKey.sublist(0, 1184);
      final clientX25519Pub = clientKex.publicKey.sublist(1184, 1216);
      final (ct, serverKPq) = native.mlKem768Encapsulate(clientEk)!;
      final serverX25519 = await SSHKexX25519.createAsync();
      final serverKCl = await serverX25519.computeRawSecretAsync(
        clientX25519Pub,
      );

      final serverReply = Uint8List(1120)
        ..setRange(0, 1088, ct)
        ..setRange(1088, 1120, serverX25519.publicKey);
      final clientSecret = await clientKex.computeSecretAsync(serverReply);

      final expected = SHA256Digest().process(
        Uint8List(64)
          ..setRange(0, 32, serverKPq)
          ..setRange(32, 64, serverKCl),
      );
      expect(clientSecret, expected);
    });
  });

  group('native NIST ECDH', () {
    tearDown(() => sshCryptoBackend = null);

    test('matches pointycastle across P-256, P-384, and P-521 (including compressed peer keys)',
        () async {
      for (final (curveName, sshCurve, width) in [
        ('p256', 'nistp256', 32),
        ('p384', 'nistp384', 48),
        ('p521', 'nistp521', 66),
      ]) {
        sshCryptoBackend = native;
        final nativeSide = await SSHKexNist.createAsync(curveName);
        sshCryptoBackend = null;
        final dartSide = await SSHKexNist.createAsync(curveName);

        final dartSecret = await dartSide.computeRawSecretAsync(
          nativeSide.publicKey,
        );
        sshCryptoBackend = native;
        final nativeSecret = await nativeSide.computeRawSecretAsync(
          dartSide.publicKey,
        );
        expect(nativeSecret.length, width, reason: sshCurve);
        expect(nativeSecret, dartSecret, reason: sshCurve);

        final compressedPeer = dartSide.curve.curve
            .decodePoint(dartSide.publicKey)!
            .getEncoded(true);
        final nativeCompressed = await nativeSide.computeRawSecretAsync(
          compressedPeer,
        );
        expect(nativeCompressed, dartSecret, reason: '$sshCurve compressed');

        final badPoint = Uint8List.fromList(dartSide.publicKey)
          ..[dartSide.publicKey.length - 1] ^= 1;
        await expectLater(
          nativeSide.computeRawSecretAsync(badPoint),
          throwsA(isA<SSHHandshakeError>()),
        );
        nativeSide.clear();
        dartSide.clear();
      }
    });
  });

  group('mlkem1024nistp384-sha384 & mlkem768nistp256-sha256', () {
    tearDown(() => sshCryptoBackend = null);

    test('mlkem1024nistp384-sha384 reaches the same 48-byte hybrid shared secret',
        () async {
      sshCryptoBackend = native;
      expect(native.supportsMlKem1024, isTrue);

      final clientKex = await SSHKexMlKemNist.createMlKem1024NistP384Async(
        native,
      );
      expect(clientKex.publicKey.length, 1568 + 97);

      final clientEk = clientKex.publicKey.sublist(0, 1568);
      final clientEcPub = clientKex.publicKey.sublist(1568);
      final (ct, serverKPq) = native.mlKem1024Encapsulate(clientEk)!;
      final serverEc = await SSHKexNist.p384Async();
      final serverKCl = await serverEc.computeRawSecretAsync(clientEcPub);

      final serverReply = Uint8List(1568 + 97)
        ..setRange(0, 1568, ct)
        ..setRange(1568, 1568 + 97, serverEc.publicKey);
      final clientSecret = await clientKex.computeSecretAsync(serverReply);
      final expected = SHA384Digest().process(
        Uint8List(80)
          ..setRange(0, 32, serverKPq)
          ..setRange(32, 80, serverKCl),
      );
      expect(clientSecret, expected);
      clientKex.clear();
      serverEc.clear();
    });

    test('mlkem768nistp256-sha256 reaches the same 32-byte hybrid shared secret',
        () async {
      sshCryptoBackend = native;
      final clientKex = await SSHKexMlKemNist.createMlKem768NistP256Async(
        native,
      );
      expect(clientKex.publicKey.length, 1184 + 65);

      final clientEk = clientKex.publicKey.sublist(0, 1184);
      final clientEcPub = clientKex.publicKey.sublist(1184);
      final (ct, serverKPq) = native.mlKem768Encapsulate(clientEk)!;
      final serverEc = await SSHKexNist.p256Async();
      final serverKCl = await serverEc.computeRawSecretAsync(clientEcPub);

      final serverReply = Uint8List(1088 + 65)
        ..setRange(0, 1088, ct)
        ..setRange(1088, 1088 + 65, serverEc.publicKey);
      final clientSecret = await clientKex.computeSecretAsync(serverReply);
      final expected = SHA256Digest().process(
        Uint8List(64)
          ..setRange(0, 32, serverKPq)
          ..setRange(32, 64, serverKCl),
      );
      expect(clientSecret, expected);
      clientKex.clear();
      serverEc.clear();
    });
  });

  group('sntrup761x25519-sha512', () {
    tearDown(() => sshCryptoBackend = null);

    test('client and server reach the same 64-byte hybrid shared secret',
        () async {
      sshCryptoBackend = native;
      expect(native.supportsSntrup761, isTrue);

      final clientKex = await SSHKexSntrup761X25519.createAsync(native);
      expect(clientKex.publicKey.length, 1158 + 32);

      final clientPk = clientKex.publicKey.sublist(0, 1158);
      final clientX25519Pub = clientKex.publicKey.sublist(1158);
      final (ct, serverKPq) = native.sntrup761Encapsulate(clientPk)!;
      final serverX25519 = await SSHKexX25519.createAsync();
      final serverKCl = await serverX25519.computeRawSecretAsync(
        clientX25519Pub,
      );

      final serverReply = Uint8List(1039 + 32)
        ..setRange(0, 1039, ct)
        ..setRange(1039, 1039 + 32, serverX25519.publicKey);
      final clientSecret = await clientKex.computeSecretAsync(serverReply);
      final expected = SHA512Digest().process(
        Uint8List(64)
          ..setRange(0, 32, serverKPq)
          ..setRange(32, 64, serverKCl),
      );
      expect(clientSecret, expected);
      clientKex.clear();
    });
  });

  group('ssh-mldsa44-ed25519', () {
    tearDown(() => sshCryptoBackend = null);

    test('generateSshKey, PEM round-trip, sign, and verify end to end',
        () async {
      sshCryptoBackend = native;
      expect(native.supportsMlDsa44, isTrue);
      expect(SshKeyAlgorithm.mldsa44Ed25519.isSupported, isTrue);

      final generated = await generateSshKey(
        algorithm: SshKeyAlgorithm.mldsa44Ed25519,
        comment: 'pq@serverbox',
        passphrase: 'secret-passphrase',
      );
      expect(generated.publicLine, startsWith('ssh-mldsa44-ed25519 '));
      expect(generated.publicLine, endsWith(' pq@serverbox'));

      final digest = describeSshKey(generated.privatePem);
      expect(digest.keyType, 'ssh-mldsa44-ed25519');
      expect(digest.fingerprint, startsWith('SHA256:'));

      final pair = SSHKeyPair.fromPem(
        generated.privatePem,
        'secret-passphrase',
      ).single as OpenSSHMldsa44Ed25519KeyPair;
      expect(pair.comment, 'pq@serverbox');

      final sig = pair.sign(message);
      final pub = pair.toPublicKey() as SSHMldsa44Ed25519PublicKey;
      expect(pub.verify(message, sig), isTrue);
      // The authorized_keys line names the key that signs, not just its type.
      expect(base64.decode(generated.publicLine.split(' ')[1]), pub.encode());

      // Tampering either half must fail.
      final badPq = Uint8List.fromList(sig.signature)..[0] ^= 1;
      expect(pub.verify(message, SSHMldsa44Ed25519Signature(badPq)), isFalse);
      final badEd = Uint8List.fromList(sig.signature)..[2483] ^= 1;
      expect(pub.verify(message, SSHMldsa44Ed25519Signature(badEd)), isFalse);
    });
  });
}


final _ecdsaMessage = Uint8List.fromList(List.generate(64, (i) => i * 3 & 0xff));

/// The private scalar out of a parsed ECDSA key pair. The field is public on
/// `OpenSSHEcdsaKeyPair` but that type is not exported, so this reaches it
/// dynamically rather than importing half of `ssh_key_pair.dart`.
BigInt _ecdsaD(SSHKeyPair pair) => (pair as dynamic).d as BigInt;
