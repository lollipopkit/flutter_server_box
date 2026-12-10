import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/ssh/identities.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/core/ssh/key_unlock.dart';
import 'package:server_box/core/ssh/keygen.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/credential.dart' as route;
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/digest.dart';

import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

/// Opening a key that is stored encrypted.
///
/// The prompt is a parameter, so what is exercised here is the policy: when it
/// asks, when it does not ask again, and what a refusal does. None of that is
/// reachable through a dialog in a test, and all of it decides whether a
/// connection happens.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String lockedPem;
  late String plainPem;
  late PassphrasePrompt prompt;
  const passphrase = 'let me in';

  setUpAll(() async {
    await initRustLibForTest();
    lockedPem = generateSshKeyPair([
      SshKeyAlgorithm.ed25519.name,
      'test',
      passphrase,
    ])[0];
    plainPem = generateSshKeyPair([
      SshKeyAlgorithm.ed25519.name,
      'test',
      '',
    ])[0];
  });

  setUp(() async {
    await openTestDb();
    PrivateKeyUnlock.forgetAll();
    // Off unless a test is about it: the rest is the policy of one run.
    KeyPassphrases.enabled = () => false;
    prompt = ({required keyName, required retry, required withdrawn}) async =>
        throw StateError('unexpected passphrase prompt for $keyName');
  });

  tearDown(() async {
    PrivateKeyUnlock.forgetAll();
    await getIt.reset();
    await closeTestDb();
  });

  Future<String> open(
    String pem, {
    required String cacheKey,
    required String keyName,
  }) => PrivateKeyUnlock.open(
    pem,
    cacheKey: cacheKey,
    keyName: keyName,
    prompt: prompt,
  );

  test('an unattended locked key leaves interactive unlocking available', () async {
    final handshake = NonInteractiveSsh();
    await expectLater(
      PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', unattended: handshake),
      throwsA(isA<SshInteractionRequired>()),
    );
    // A question for the person, which the connect path does not count as a
    // failed attempt.
    expect(handshake.needsUser, true);
    prompt = ({required keyName, required retry, required withdrawn}) async => passphrase;
    final unlocked = await open(lockedPem, cacheKey: 'k', keyName: 'k');
    final next = NonInteractiveSsh();
    expect(await PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', unattended: next), unlocked);
    expect(next.needsUser, false);
  });

  test('a key that needs no passphrase is never asked about', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return passphrase;
    };

    expect(PrivateKeyUnlock.isLocked(plainPem), isFalse);
    expect(
      await open(plainPem, cacheKey: 'k', keyName: 'k'),
      plainPem,
      reason: 'it should come back untouched, not re-encoded',
    );
    expect(asked, 0);
  });

  test('a locked key is asked about once and remembered', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return passphrase;
    };

    expect(PrivateKeyUnlock.isLocked(lockedPem), isTrue);
    final opened = await open(lockedPem, cacheKey: 'k', keyName: 'work laptop');
    expect(PrivateKeyUnlock.isLocked(opened), isFalse);

    await open(lockedPem, cacheKey: 'k', keyName: 'x');
    expect(asked, 1, reason: 'once per key per run, not once per connection');
  });

  test('the key is named when asking', () async {
    String? seen;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      seen = keyName;
      return passphrase;
    };
    await open(lockedPem, cacheKey: 'k', keyName: 'work laptop');
    expect(seen, 'work laptop');
  });

  test('two connections at once produce one prompt', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      // Long enough that the second caller arrives while this is pending,
      // which is the case being tested — a stack of identical dialogs.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return passphrase;
    };

    final results = await Future.wait([
      open(lockedPem, cacheKey: 'k', keyName: 'k'),
      open(lockedPem, cacheKey: 'k', keyName: 'k'),
    ]);
    expect(asked, 1);
    expect(results[0], results[1]);
  });

  test('a wrong passphrase is asked again, and says so', () async {
    final retries = <bool>[];
    prompt = ({required keyName, required retry, required withdrawn}) async {
      retries.add(retry);
      return retries.length == 1 ? 'wrong' : passphrase;
    };

    final opened = await open(lockedPem, cacheKey: 'k', keyName: 'k');
    expect(PrivateKeyUnlock.isLocked(opened), isFalse);
    expect(retries, [false, true], reason: 'the second ask has to say why');
  });

  test('a wrong passphrase every time gives up rather than looping', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return 'wrong';
    };

    await expectLater(
      open(lockedPem, cacheKey: 'k', keyName: 'k'),
      throwsA(isA<SSHErr>()),
    );
    expect(asked, PrivateKeyUnlock.maxAttempts);
  });

  test(
    'declining fails the connection rather than trying without a key',
    () async {
      prompt = ({required keyName, required retry, required withdrawn}) async => null;

      await expectLater(
        open(lockedPem, cacheKey: 'k', keyName: 'k'),
        throwsA(predicate(PrivateKeyUnlock.isCancelled)),
      );
      // Remembered, but no longer an answer given now.
      await expectLater(
        open(lockedPem, cacheKey: 'k', keyName: 'k'),
        throwsA(isA<SSHErr>().having(PrivateKeyUnlock.isCancelled, 'cancelled', isFalse)),
      );
    },
  );

  test('a prompt that cannot be shown is no refusal', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      throw const SSHErr(type: SSHErrType.noPrivateKey);
    };

    for (var i = 0; i < 2; i++) {
      await expectLater(
        open(lockedPem, cacheKey: 'k', keyName: 'k'),
        throwsA(isA<SSHErr>().having(PrivateKeyUnlock.isCancelled, 'cancelled', isFalse)),
      );
    }
    expect(asked, 2);
  });

  test('forget makes the next connection ask again', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return passphrase;
    };

    await open(lockedPem, cacheKey: 'k', keyName: 'k');
    // What editing or deleting the key does: the passphrase held was for the
    // bytes that were there when it was given.
    PrivateKeyUnlock.forget('k');
    await open(lockedPem, cacheKey: 'k', keyName: 'k');
    expect(asked, 2);
  });

  test('a refusal is remembered, so the poller does not ask again', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return null;
    };

    for (var i = 0; i < 3; i++) {
      await expectLater(
        open(lockedPem, cacheKey: 'k', keyName: 'k'),
        throwsA(isA<SSHErr>()),
      );
    }
    // Reconnects are on a timer. Asking once per poll, per server sharing the
    // key, is a dialog nobody can get out of.
    expect(asked, 1);

    // Editing the key is what offers it again.
    PrivateKeyUnlock.forget('k');
    await expectLater(
      open(lockedPem, cacheKey: 'k', keyName: 'k'),
      throwsA(isA<SSHErr>()),
    );
    expect(asked, 2);
  });

  test('an empty passphrase is not a guess', () async {
    final answers = ['', '', passphrase];
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      // Never a retry: nothing was guessed yet, so saying "wrong
      // passphrase" would be reporting a failure that did not happen.
      expect(retry, isFalse);
      return answers[asked++];
    };

    final opened = await open(lockedPem, cacheKey: 'k', keyName: 'k');
    expect(PrivateKeyUnlock.isLocked(opened), isFalse);
    expect(asked, 3, reason: 'the two empty answers cost no attempts');
  });

  test('editing a key mid-prompt does not let the old answer land', () async {
    // The dialog is up when the key is replaced. Its answer describes bytes
    // that are no longer stored, and caching it would authenticate every later
    // connection with the key that was just replaced.
    final released = Completer<void>();
    prompt = ({required keyName, required retry, required withdrawn}) async {
      await released.future;
      return passphrase;
    };

    final pending = open(lockedPem, cacheKey: 'k', keyName: 'k');
    PrivateKeyUnlock.forget('k');
    released.complete();
    await pending;

    var askedAgain = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      askedAgain++;
      return passphrase;
    };
    await open(lockedPem, cacheKey: 'k', keyName: 'k');
    expect(askedAgain, 1, reason: 'the stale answer must not be cached');
  });

  test('an old ask finishing does not drop the one that replaced it', () async {
    final first = Completer<void>();
    prompt = ({required keyName, required retry, required withdrawn}) async {
      await first.future;
      return passphrase;
    };
    final stale = open(lockedPem, cacheKey: 'k', keyName: 'k');
    PrivateKeyUnlock.forget('k');

    final second = Completer<void>();
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      await second.future;
      return passphrase;
    };
    final current = open(lockedPem, cacheKey: 'k', keyName: 'k');
    first.complete();
    await stale;

    // Arrives while the replacement is still on screen, and joins it.
    final joined = open(lockedPem, cacheKey: 'k', keyName: 'k');
    second.complete();
    await Future.wait([current, joined]);
    expect(asked, 1);
  });

  test('remember seeds what the import page already verified', () async {
    var asked = 0;
    prompt = ({required keyName, required retry, required withdrawn}) async {
      asked++;
      return passphrase;
    };

    PrivateKeyUnlock.remember('k', plainPem);
    expect(await open(lockedPem, cacheKey: 'k', keyName: 'k'), plainPem);
    expect(asked, 0, reason: 'the passphrase was typed seconds ago');
  });

  group('kept passphrases', () {
    setUp(() => KeyPassphrases.enabled = () => true);

    test('one given is kept, and opens the key after a restart', () async {
      var asked = 0;
      prompt = ({required keyName, required retry, required withdrawn}) async {
        asked++;
        return passphrase;
      };
      await open(lockedPem, cacheKey: 'k', keyName: 'k');
      expect(asked, 1);

      // What a restart leaves: nothing opened in memory.
      PrivateKeyUnlock.forgetAll();
      final opened = await open(lockedPem, cacheKey: 'k', keyName: 'k');
      expect(PrivateKeyUnlock.isLocked(opened), isFalse);
      expect(asked, 1, reason: 'the vault had it');
    });

    test('one that does not open the key is dropped and asked for', () async {
      KeyPassphrases.write(lockedPem, 'not it');
      var asked = 0;
      prompt = ({required keyName, required retry, required withdrawn}) async {
        asked++;
        return passphrase;
      };
      await open(lockedPem, cacheKey: 'k', keyName: 'k');
      expect(asked, 1);
      expect(KeyPassphrases.read(lockedPem), passphrase);
    });

    test('none is kept while the setting is off', () async {
      KeyPassphrases.enabled = () => false;
      var asked = 0;
      prompt = ({required keyName, required retry, required withdrawn}) async {
        asked++;
        return passphrase;
      };
      await open(lockedPem, cacheKey: 'k', keyName: 'k');
      PrivateKeyUnlock.forgetAll();
      await open(lockedPem, cacheKey: 'k', keyName: 'k');
      expect(asked, 2);
    });

    test('only the bytes no key holds any more are forgotten', () async {
      KeyPassphrases.write(lockedPem, passphrase);
      KeyPassphrases.write(plainPem, 'gone');
      // A key referred to by path is in neither list, and stays.
      KeyPassphrases.write('path key', 'stays');
      KeyPassphrases.forgetGone([lockedPem, plainPem], [lockedPem]);
      expect(KeyPassphrases.read(lockedPem), passphrase);
      expect(KeyPassphrases.read(plainPem), isNull);
      expect(KeyPassphrases.read('path key'), 'stays');
    });

    test('clear drops every one here, and sends no delete', () {
      KeyPassphrases.write(lockedPem, passphrase);
      KeyPassphrases.write(plainPem, 'other');
      SyncRecorder.record('kv:keyPassphrase', 'x');
      KeyPassphrases.clear();
      expect(KeyPassphrases.read(lockedPem), isNull);
      expect(KeyPassphrases.read(plainPem), isNull);
      expect(SyncRecorder.all().where((r) => r.c == 'kv:keyPassphrase'), isEmpty);
    });

    test('the ones the keychain held are moved into the store', () async {
      final name = 'sshKeyPassphrase.${blake3Hex(data: utf8.encode(lockedPem))}';
      FlutterSecureStorage.setMockInitialValues({
        'sshKeyPassphrases': jsonEncode([name]),
        name: passphrase,
      });
      await KeyPassphrases.init();
      expect(KeyPassphrases.read(lockedPem), passphrase);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
    });
  });

  test('unreadable input is not locked, so it fails where it is parsed', () {
    // `isLocked` decides whether to put up a dialog. A key that is not a key
    // must not turn into a passphrase prompt.
    expect(PrivateKeyUnlock.isLocked('not a pem at all'), isFalse);
    expect(PrivateKeyUnlock.isLocked(''), isFalse);
  });

  group('withdrawing a shared dialog', () {
    test('it closes only once every waiter has cancelled, and refuses nothing', () async {
      final asked = Completer<void>();
      DialCancel? seen;
      final answer = Completer<String?>();
      prompt = ({required keyName, required retry, required withdrawn}) {
        seen = withdrawn;
        withdrawn.listen(() {
          if (!answer.isCompleted) answer.complete(null);
        });
        if (!asked.isCompleted) asked.complete();
        return answer.future;
      };
      final a = DialCancel();
      final b = DialCancel();
      final first = PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', prompt: prompt, cancel: a);
      final second = PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', prompt: prompt, cancel: b);
      final firstFailed = expectLater(first, throwsA(isA<DialCancelledException>()));
      final secondFailed = expectLater(second, throwsA(isA<DialCancelledException>()));
      await asked.future;

      a.cancel();
      await firstFailed;
      expect(seen!.isCancelled, isFalse, reason: 'the other waiter still waits');

      b.cancel();
      await secondFailed;
      expect(seen!.isCancelled, isTrue);

      // Not remembered as declined: the next connection asks again.
      prompt = ({required keyName, required retry, required withdrawn}) async =>
          passphrase;
      expect(await open(lockedPem, cacheKey: 'k', keyName: 'k'), isNotEmpty);
    });

    test('an answer given as the last waiter leaves is still kept', () async {
      prompt = ({required keyName, required retry, required withdrawn}) async {
        withdrawn.cancel();
        return passphrase;
      };
      final a = DialCancel();
      await expectLater(
        PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', prompt: prompt, cancel: a)
            .whenComplete(a.cancel),
        completes,
      );
      expect(PrivateKeyUnlock.isOpen('k'), isTrue);
    });

    test('a waiter without a cancel keeps it open', () async {
      final asked = Completer<void>();
      DialCancel? seen;
      final answer = Completer<String?>();
      prompt = ({required keyName, required retry, required withdrawn}) {
        seen = withdrawn;
        if (!asked.isCompleted) asked.complete();
        return answer.future;
      };
      final a = DialCancel();
      final cancelled = PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', prompt: prompt, cancel: a);
      final failed = expectLater(cancelled, throwsA(isA<DialCancelledException>()));
      final pinned = PrivateKeyUnlock.open(lockedPem, cacheKey: 'k', keyName: 'k', prompt: prompt);
      await asked.future;
      a.cancel();
      await failed;
      expect(seen!.isCancelled, isFalse);
      answer.complete(passphrase);
      expect(await pinned, isNotEmpty);
    });

    test('forget during withdrawn wait fails without prompting stale pem and keeps new generation cache', () async {
      final secondPair = generateSshKeyPair([
        SshKeyAlgorithm.ed25519.name,
        'test2',
        'other-pass',
      ]);
      final newLockedPem = secondPair[0];

      final askStarted = Completer<void>();
      final askRelease = Completer<String?>();
      final firstCancel = DialCancel();
      final first = PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: 'k-rot',
        keyName: 'k-rot',
        prompt: ({required keyName, required retry, required withdrawn}) {
          if (!askStarted.isCompleted) askStarted.complete();
          return askRelease.future;
        },
        cancel: firstCancel,
      );
      final firstErr = expectLater(first, throwsA(isA<DialCancelledException>()));
      await askStarted.future;
      firstCancel.cancel();
      await firstErr;

      // Second caller arrives with old `lockedPem` while withdrawn ask is still finishing.
      var stalePrompted = false;
      final staleFuture = PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: 'k-rot',
        keyName: 'k-rot',
        prompt: ({required keyName, required retry, required withdrawn}) async {
          stalePrompted = true;
          return passphrase;
        },
      );
      final staleErr = expectLater(
        staleFuture,
        throwsA(isA<PrivateKeyChangedException>()),
      );

      // Key is replaced and opened under the new generation while staleFuture waits.
      PrivateKeyUnlock.forget('k-rot');
      final openedNew = await PrivateKeyUnlock.open(
        newLockedPem,
        cacheKey: 'k-rot',
        keyName: 'k-rot',
        prompt: ({required keyName, required retry, required withdrawn}) async =>
            'other-pass',
      );
      askRelease.complete(null);

      await staleErr;
      expect(stalePrompted, isFalse);
      // Cache must still hold the new key's decrypted PEM.
      final cached = await PrivateKeyUnlock.open(
        newLockedPem,
        cacheKey: 'k-rot',
        keyName: 'k-rot',
        prompt: ({required keyName, required retry, required withdrawn}) async =>
            fail('should return cached new key'),
      );
      expect(cached, openedNew);
    });

    test('open and isOpen bind cached unlock to PEM revision and re-prompt when bytes change', () async {
      final secondPair = generateSshKeyPair([
        SshKeyAlgorithm.ed25519.name,
        'rotated',
        'new-pass',
      ]);
      final rotatedLockedPem = secondPair[0];
      const ref = 'path:/tmp/id_ed25519';
      const label = '/tmp/id_ed25519';

      final labelsSeen = <String>[];
      final openedV1 = await PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: ref,
        keyName: label,
        prompt: ({required keyName, required retry, required withdrawn}) async {
          labelsSeen.add(keyName);
          return passphrase;
        },
      );
      expect(labelsSeen, [label]);
      expect(PrivateKeyUnlock.isOpen(ref, pem: lockedPem), isTrue);
      expect(PrivateKeyUnlock.isOpen(ref, pem: rotatedLockedPem), isFalse);

      // Unchanged bytes reuse cached unlock without prompting.
      final reusedV1 = await PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: ref,
        keyName: label,
        prompt: ({required keyName, required retry, required withdrawn}) async =>
            fail('unchanged bytes must reuse cached unlock'),
      );
      expect(reusedV1, openedV1);

      // Rotated bytes under the same path require a fresh unlock with the path label.
      final openedV2 = await PrivateKeyUnlock.open(
        rotatedLockedPem,
        cacheKey: ref,
        keyName: label,
        prompt: ({required keyName, required retry, required withdrawn}) async {
          labelsSeen.add(keyName);
          return 'new-pass';
        },
      );
      expect(labelsSeen, [label, label]);
      expect(openedV2, isNot(equals(openedV1)));
      expect(PrivateKeyUnlock.isOpen(ref, pem: rotatedLockedPem), isTrue);
      expect(PrivateKeyUnlock.isOpen(ref, pem: lockedPem), isFalse);
    });

    test('cancelling after max wrong guesses does not mark key declined', () async {
      var attempts = 0;
      final cancel = DialCancel();
      final future = PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: 'k-max-cancel',
        keyName: 'k-max-cancel',
        cancel: cancel,
        prompt: ({required keyName, required retry, required withdrawn}) async {
          attempts++;
          if (attempts == PrivateKeyUnlock.maxAttempts) {
            // Cancel right as the final wrong guess starts decrypting.
            scheduleMicrotask(cancel.cancel);
          }
          return 'wrong-$attempts';
        },
      );
      await expectLater(future, throwsA(isA<DialCancelledException>()));

      // Must NOT have been recorded in `_declined`: next open asks again.
      var reasked = false;
      final opened = await PrivateKeyUnlock.open(
        lockedPem,
        cacheKey: 'k-max-cancel',
        keyName: 'k-max-cancel',
        prompt: ({required keyName, required retry, required withdrawn}) async {
          reasked = true;
          return passphrase;
        },
      );
      expect(reasked, isTrue);
      expect(opened, isNotEmpty);
    });

    test('identityFileRef and privateKeyDisplayName handle colons in nodeId unambiguously', () {
      final ref1 = route.SshCredential.identityFileRef('~/.ssh/%h_key', 'ssh:10.0.0.1:22');
      final ref2 = route.SshCredential.identityFileRef('10.0.0.1:22:~/.ssh/%h_key', 'ssh');
      expect(ref1, isNot(equals(ref2)));
      expect(privateKeyDisplayName(ref1), '~/.ssh/%h_key');
      expect(privateKeyDisplayName(ref2), '10.0.0.1:22:~/.ssh/%h_key');
    });
  });
}
