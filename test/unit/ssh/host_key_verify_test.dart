import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// What happens to the store when the user says no.
///
/// Accepting a host key had been exercised; refusing one never had, and the
/// reason was that everything around this needs a socket and a server that has
/// changed its key. The decision itself needs neither — it is a function of
/// what is already known, what was offered, and what the user answered — so
/// this is that table, every cell of it.
///
/// The cell that matters is the mismatch that was refused: the key already on
/// file has to still be there afterwards. Overwriting it would turn one
/// refusal into permanent trust of whatever answered next time, which is the
/// attack this dialog exists to stop.
void main() {
  String fingerprintOf(int seed) {
    final digest = List<int>.generate(32, (index) => (seed + index) & 0xff);
    return 'SHA256:${base64.encode(digest).replaceAll('=', '')}';
  }

  Uint8List key(int seed) => Uint8List.fromList(utf8.encode(fingerprintOf(seed)));

  /// A verifier over [cache], answering every prompt with [answer].
  ///
  /// [asked] collects what the user was shown, because "was the user asked at
  /// all" is half of what is under test — a host already known must connect
  /// without a dialog, or every reconnect interrupts.
  ({NodeHostKeyVerifier verifier, List<HostKeyPromptInfo> asked, List<String> wrote})
  build(
    Map<String, String> cache, {
    required bool answer,
    bool returnMismatchDirectly = false,
  }) {
    final asked = <HostKeyPromptInfo>[];
    final wrote = <String>[];
    return (
      verifier: NodeHostKeyVerifier(
        node: const SshNode(id: 'n-1', host: '10.0.0.1', port: 22, credentialId: 'c-1'),
        spi: const Spi(id: 'srv-1', name: 'srv'),
        cache: cache,
        returnMismatchDirectly: returnMismatchDirectly,
        prompt: (info) async {
          asked.add(info);
          return answer;
        },
        persistCallback: (storageKey, hex) => wrote.add('$storageKey=$hex'),
      ),
      asked: asked,
      wrote: wrote,
    );
  }

  group('a host nobody has seen', () {
    test('is trusted once the user says so, and written down', () async {
      final cache = <String, String>{};
      final t = build(cache, answer: true);

      expect(await t.verifier.call('ssh-ed25519', key(1)), SSHHostkeyVerdict.accept);

      expect(t.asked.single.isMismatch, isFalse);
      expect(t.wrote, ['n-1::ssh-ed25519=${fingerprintOf(1)}']);
      expect(cache['n-1::ssh-ed25519'], fingerprintOf(1));
    });

    test('is refused, and nothing is written down', () async {
      final cache = <String, String>{};
      final t = build(cache, answer: false);

      expect(await t.verifier.call('ssh-ed25519', key(1)), SSHHostkeyVerdict.reject);

      expect(t.asked, hasLength(1));
      expect(t.wrote, isEmpty, reason: 'a refusal is not a decision to store');
      expect(cache, isEmpty);
    });
  });

  group('a host already on file', () {
    test('offering the same key is not asked about again', () async {
      final cache = {'n-1::ssh-ed25519': fingerprintOf(1)};
      final t = build(cache, answer: false);

      expect(await t.verifier.call('ssh-ed25519', key(1)), SSHHostkeyVerdict.accept);

      expect(
        t.asked,
        isEmpty,
        reason: 'the answer would have been no — reaching the prompt at all '
            'means every reconnect asks again',
      );
      expect(t.wrote, isEmpty);
    });

    test('offering a different one is asked about as a mismatch', () async {
      final cache = {'n-1::ssh-ed25519': fingerprintOf(1)};
      final t = build(cache, answer: true);

      expect(await t.verifier.call('ssh-ed25519', key(9)), SSHHostkeyVerdict.accept);

      final info = t.asked.single;
      expect(info.isMismatch, isTrue);
      expect(
          info.previousFingerprint,
          fingerprintOf(1),
        reason: 'the dialog has to show what it is replacing, or the user is '
            'agreeing to nothing in particular',
      );
      expect(cache['n-1::ssh-ed25519'], fingerprintOf(9));
      expect(t.wrote, ['n-1::ssh-ed25519=${fingerprintOf(9)}']);
    });

    test('when dialling routes, it is a mismatch: nobody is asked, nothing moves', () async {
      // The default for a dial: the candidate is excluded and another route
      // tried, so a home LAN address reached from elsewhere never prompts.
      final cache = {'n-1::ssh-ed25519': fingerprintOf(1)};
      final t = build(cache, answer: true, returnMismatchDirectly: true);

      expect(await t.verifier.call('ssh-ed25519', key(9)), SSHHostkeyVerdict.mismatch);

      expect(t.asked, isEmpty);
      expect(t.wrote, isEmpty);
      expect(cache, {'n-1::ssh-ed25519': fingerprintOf(1)});
    });

    test('and refusing it leaves the key that was there', () async {
      final cache = {'n-1::ssh-ed25519': fingerprintOf(1)};
      final t = build(cache, answer: false);

      expect(await t.verifier.call('ssh-ed25519', key(9)), SSHHostkeyVerdict.reject);

      expect(
        cache['n-1::ssh-ed25519'],
        fingerprintOf(1),
        reason: 'replacing it here would trust whatever answered next time, '
            'which is what the user just refused',
      );
      expect(t.wrote, isEmpty);
    });
  });

  test('key types are filed apart, so one does not vouch for another', () async {
    // A server offers whichever type the client negotiated. Filed under one
    // key, an accepted ed25519 would silently vouch for an RSA key nobody has
    // seen — and the mismatch branch above would never run.
    final cache = {'n-1::ssh-ed25519': fingerprintOf(1)};
    final t = build(cache, answer: true);

    expect(await t.verifier.call('ssh-rsa', key(5)), SSHHostkeyVerdict.accept);

    expect(t.asked.single.isMismatch, isFalse);
    expect(cache, {
      'n-1::ssh-ed25519': fingerprintOf(1),
      'n-1::ssh-rsa': fingerprintOf(5),
    });
  });

  test('uses and migrates OpenSSH SHA256 fingerprints', () async {
    final fingerprint = fingerprintOf(3);
    final legacyMisencoded = utf8
        .encode(fingerprint)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join(':');
    final cache = {'n-1::ssh-ed25519': legacyMisencoded};
    final t = build(cache, answer: false);

    expect(fingerprintToOpenSsh(key(3)), fingerprint);
    expect(normalizeStoredFingerprint(legacyMisencoded), fingerprint);
    expect(await t.verifier.call('ssh-ed25519', key(3)), SSHHostkeyVerdict.accept);
    expect(t.asked, isEmpty);
    expect(cache['n-1::ssh-ed25519'], fingerprint);
    expect(t.wrote, ['n-1::ssh-ed25519=$fingerprint']);
  });

  test('accepts the raw SHA256 digest used by older dartssh2 versions', () {
    final digest = Uint8List.fromList(
      List<int>.generate(32, (index) => (3 + index) & 0xff),
    );

    expect(fingerprintToOpenSsh(digest), fingerprintOf(3));
  });
}
