import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/app_navigator.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';

/// Asks for a key's passphrase and answers with it, or null if the person
/// declined. Throws when it cannot ask at all. Closes itself once [withdrawn]
/// is cancelled: no one is waiting for the answer any more.
typedef PassphrasePrompt =
    Future<String?> Function({
      required String keyName,
      required bool retry,
      required DialCancel withdrawn,
    });

/// Thrown when a key's stored material or generation changed while a caller
/// was waiting to unlock an obsolete PEM revision.
final class PrivateKeyChangedException implements Exception {
  const PrivateKeyChangedException(this.cacheKey);

  final String cacheKey;

  @override
  String toString() => 'PrivateKeyChangedException($cacheKey)';
}

/// Opening a private key that is stored encrypted.
///
/// The app stores the key as it was given: one generated here with a
/// passphrase, or imported still encrypted, stays that way in the database.
/// Something has to open it before a connection can use it, and that is here.
///
/// Once per key per run. The opened form is held in memory only, and dropped
/// when the key is edited or deleted; the passphrase may outlive the run in
/// the system vault ([KeyPassphrases]), which is tried before asking.
abstract final class PrivateKeyUnlock {
  /// Opened keys, by the reference that named them, bound to the encrypted
  /// source PEM revision (when known) so replacing an on-disk `IdentityFile`
  /// invalidates the cached unlock automatically.
  static final _opened = <String, ({String? sourcePem, String openedPem})>{};

  /// The ask in progress for a key, so several servers reaching for the same
  /// one at the same moment produce one dialog rather than a stack of them.
  static final _inFlight = <String, _Ask>{};

  /// Keys whose prompt was refused, or answered wrongly until it gave up,
  /// keyed to the refused PEM revision so rotating an on-disk file re-enables
  /// prompting.
  ///
  /// Without this, a refusal is forgotten the moment it happens and the next
  /// reconnect asks again — and the status poller reconnects on a timer, so
  /// declining once means a dialog per poll per server sharing the key.
  /// Cleared by [forget], which is what editing the key does.
  static final _declined = <String, String>{};

  /// Bumped by [forget]. An ask already on screen when the key is replaced
  /// answers for bytes that are no longer stored, and dropping it from
  /// [_inFlight] only stops *new* callers joining it — the one already running
  /// still returns, and would otherwise put the old key in the cache for every
  /// connection after it.
  static final _generation = <String, int>{};

  /// How many times a wrong passphrase may be given before the attempt is
  /// abandoned. Not a security limit — the person can start again — it is what
  /// stops a loop with no way out when the dialog cannot be shown.
  static const maxAttempts = 3;

  /// Whether [pem] cannot be used without a passphrase.
  ///
  /// Returns false instead of throwing for unreadable input. Parsing then fails
  /// later with the specific key error.
  static bool isLocked(String pem) {
    try {
      return SSHKeyPair.isEncryptedPem(pem);
    } catch (_) {
      return false;
    }
  }

  /// [pem] in a form dartssh2 can load, opening it first if it needs opening.
  ///
  /// [cacheKey] names the key (`route.SshCredential.keyRefsAt`), so a key named by
  /// id and the same key referred to by path are not confused for one another.
  /// [keyName] is what to call it when asking.
  ///
  /// [cancel]: this caller stops waiting once it is cancelled; the dialog
  /// closes when every caller waiting on it has (one without [cancel] waits
  /// for the answer), and that is no refusal.
  static Future<String> open(
    String pem, {
    required String cacheKey,
    required String keyName,
    PassphrasePrompt? prompt,
    NonInteractiveSsh? unattended,
    DialCancel? cancel,
  }) async {
    if (!isLocked(pem)) return pem;

    final already = _opened[cacheKey];
    if (already != null) {
      if (already.sourcePem == null || already.sourcePem == pem) {
        return already.openedPem;
      }
      // On-disk or stored bytes changed under the same reference: drop the
      // stale unlock before re-prompting.
      forget(cacheKey);
    }

    if (unattended != null) {
      // Never join an interactive prompt or register a refusal in its cache.
      return _ask(pem, cacheKey: cacheKey, keyName: keyName,
        withdrawn: DialCancel(),
        prompt: ({required keyName, required retry, required withdrawn}) async {
          unattended.decline();
          throw SshInteractionRequired();
        });
    }

    // Asked and refused already for these exact bytes. Reported the same way,
    // without putting the same dialog up again.
    if (_declined[cacheKey] case final declinedPem?) {
      if (declinedPem == pem) throw _locked(keyName);
      _declined.remove(cacheKey);
    }

    cancel?.throwIfCancelled();
    var ask = _inFlight[cacheKey];
    if (ask != null && ask.sourcePem != pem) {
      // The bytes changed under this reference while another ask (active or
      // already withdrawn) was unlocking the older revision: bump generation
      // and detach the obsolete ask so it cannot poison the cache and this
      // caller unlocks the current bytes immediately.
      forget(cacheKey);
      ask = null;
    }
    final startGen = _generation[cacheKey] ?? 0;
    // A withdrawn ask may still be opening an answer given just before: its
    // result is waited for rather than a second dialog put up beside it.
    while (ask != null && ask.withdrawn.isCancelled) {
      final withdrawnAsk = ask;
      await Future.any<void>([
        withdrawnAsk.future.then<void>((_) {}, onError: (Object _) {}),
        if (cancel != null) cancel.onCancel,
      ]);
      cancel?.throwIfCancelled();
      // If `forget` bumped the generation while waiting, this caller's `pem`
      // is obsolete: fail without prompting so callers reload the current key.
      if ((_generation[cacheKey] ?? 0) != startGen) {
        throw PrivateKeyChangedException(cacheKey);
      }
      if (_opened[cacheKey] case final opened?) {
        if (opened.sourcePem == null || opened.sourcePem == pem) {
          return opened.openedPem;
        }
        throw PrivateKeyChangedException(cacheKey);
      }
      if (_declined[cacheKey] == pem) throw _locked(keyName);
      if (identical(_inFlight[cacheKey], withdrawnAsk)) {
        _inFlight.remove(cacheKey);
      }
      ask = _inFlight[cacheKey];
      if (ask != null && ask.sourcePem != pem) {
        throw PrivateKeyChangedException(cacheKey);
      }
    }
    if (ask == null) {
      final started = ask = _Ask(pem);
      started.future = _ask(
        pem,
        cacheKey: cacheKey,
        keyName: keyName,
        prompt: prompt ?? _showSheet,
        withdrawn: started.withdrawn,
        expectedGeneration: startGen,
      );
      _inFlight[cacheKey] = started;
      unawaited(
        started.future.then<void>((_) {}, onError: (Object _) {}).whenComplete(
          () {
            // Identity, not presence: [forget] may have dropped this one and a
            // later connection put its own ask in its place.
            if (identical(_inFlight[cacheKey], started)) {
              _inFlight.remove(cacheKey);
            }
          },
        ),
      );
    }
    return ask.join(cancel);
  }

  /// Whether the key named [cacheKey] was opened this run, so [open] returns
  /// without asking.
  ///
  /// When [pem] is supplied, returns true only if the cached unlock matches
  /// that PEM revision (so rotating an on-disk `IdentityFile` requires a fresh
  /// unlock).
  static bool isOpen(String cacheKey, {String? pem}) {
    final entry = _opened[cacheKey];
    if (entry == null) return false;
    if (pem != null && entry.sourcePem != null) {
      return entry.sourcePem == pem;
    }
    return true;
  }

  /// Forgets an opened key, which the next connection will ask for again.
  ///
  /// Called when the key changes or goes away: the passphrase held here is for
  /// the bytes that were there when it was given.
  static void forget(String cacheKey) {
    _opened.remove(cacheKey);
    _declined.remove(cacheKey);
    // The ask still running was for the bytes that have just been replaced, so
    // its answer must not land in the cache afterwards.
    _inFlight.remove(cacheKey);
    _generation[cacheKey] = (_generation[cacheKey] ?? 0) + 1;
  }

  static void forgetAll() {
    // Bumped, not cleared: clearing would reset every generation to zero and
    // let an ask that is still running match again — which is the whole thing
    // this counter exists to stop. A restore replaces every key at once, so
    // every one of them has a dialog that may be up.
    for (final key in {
      ..._opened.keys,
      ..._inFlight.keys,
      ..._generation.keys,
    }) {
      _generation[key] = (_generation[key] ?? 0) + 1;
    }
    _opened.clear();
    _declined.clear();
    _inFlight.clear();
  }

  /// Records a key already known to be open, so the next connection does not
  /// ask for a passphrase that was just typed.
  ///
  /// The import page verifies the passphrase it was given; throwing that away
  /// and asking again seconds later is the same question twice.
  static void remember(
    String cacheKey,
    String openedPem, {
    String? sourcePem,
  }) {
    _declined.remove(cacheKey);
    _opened[cacheKey] = (sourcePem: sourcePem, openedPem: openedPem);
  }

  /// [cancelled]: the person dismissed the prompt just now, which no other
  /// transport answers for them. A refusal remembered from before is not.
  static SSHErr _locked(String keyName, {bool cancelled = false}) => SSHErr(
    type: SSHErrType.noPrivateKey,
    message: l10n.sshKeyLockedFmt(keyName),
    cause: cancelled ? const SshAuthCancelled() : null,
  );

  /// Whether [error] is a passphrase prompt the person dismissed.
  static bool isCancelled(Object error) =>
      error is SSHErr && isSshAuthCancelled(error);

  static Future<String> _ask(
    String pem, {
    required String cacheKey,
    required String keyName,
    required PassphrasePrompt prompt,
    required DialCancel withdrawn,
    int? expectedGeneration,
  }) async {
    final generation = expectedGeneration ?? (_generation[cacheKey] ?? 0);
    bool current() => (_generation[cacheKey] ?? 0) == generation;

    final kept = KeyPassphrases.read(pem);
    if (kept != null) {
      try {
        final opened = await compute(decryptPem, [pem, kept]);
        if (current()) {
          _opened[cacheKey] = (sourcePem: pem, openedPem: opened);
        }
        return opened;
      } on SSHKeyDecryptError {
        // Not for these bytes after all: asked for instead, and replaced by
        // the answer.
        KeyPassphrases.delete(pem);
      }
    }

    var guesses = 0;
    var rounds = 0;
    // Two counters: an empty field is not a guess — `open` is only reached for
    // a key that needs a passphrase, so the empty string cannot be the right
    // one and spending an attempt and a full bcrypt round on it would be
    // punishing a slip. The outer bound is what stops a dialog that keeps
    // answering empty from looping for ever.
    while (guesses < maxAttempts && rounds < maxAttempts * 3) {
      rounds++;
      withdrawn.throwIfCancelled();
      final passphrase = await prompt(
        keyName: keyName,
        retry: guesses > 0,
        withdrawn: withdrawn,
      );
      if (passphrase == null) {
        // Closed because nobody waits any more: no one declined.
        withdrawn.throwIfCancelled();
        if (current()) _declined[cacheKey] = pem;
        throw _locked(keyName, cancelled: true);
      }
      if (passphrase.isEmpty) continue;
      guesses++;

      try {
        // On another isolate: bcrypt_pbkdf is deliberately slow, which is the
        // point of it, and 16 rounds is long enough to drop frames.
        //
        // `compute`, not `Computer.shared`: that one has to be turned on, and
        // is not in the transfer isolate — which reaches this file through
        // the route dialer — nor under `flutter test`.
        final opened = await compute(decryptPem, [pem, passphrase]);
        // Cached only if the key is still the one this was asked about. The
        // caller gets it either way — it passed those bytes in — but a later
        // connection reads whatever is stored now, and must not be handed the
        // key that was replaced while this dialog was up.
        if (current()) {
          _opened[cacheKey] = (sourcePem: pem, openedPem: opened);
          KeyPassphrases.write(pem, passphrase);
        }
        return opened;
      } on SSHKeyDecryptError {
        // Round again, saying so. Any other failure is not about the
        // passphrase and belongs to the caller.
        continue;
      }
    }

    withdrawn.throwIfCancelled();
    if (current()) _declined[cacheKey] = pem;
    throw _locked(keyName);
  }

  static Future<String?> _showSheet({
    required String keyName,
    required bool retry,
    required DialCancel withdrawn,
  }) async {
    final context = AppNavigator.context;
    if (context == null || !context.mounted) throw _locked(keyName);

    final controller = TextEditingController();
    void Function()? disposeWithdrawn;
    // Disposed with the field, not when the dialog answers. See [DisposeWith].
    final answer = await context.showSheet<String>(
      title: libL10n.authRequired,
      onShown: (close) => disposeWithdrawn = withdrawn.listen(close),
      childBuilder: (dialogContext) => DisposeWith(
        notifiers: [controller],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dialogContext.l10n.sshKeyUnlockTip(keyName)),
            if (retry) ...[
              const SizedBox(height: 8),
              Text(
                dialogContext.l10n.sshKeyPassphraseWrong,
                style: TextStyle(
                  color: Theme.of(dialogContext).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Input(
              controller: controller,
              autoFocus: true,
              obscureText: true,
              label: libL10n.pwd,
              icon: Icons.password,
              suggestion: false,
              onSubmitted: (_) =>
                  Navigator.of(dialogContext).pop(controller.text),
            ),
          ],
        ),
      ),
      actionsBuilder: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(libL10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(controller.text),
          child: Text(libL10n.ok),
        ),
      ],
    );
    disposeWithdrawn?.call();
    return answer;
  }
}

/// One passphrase dialog for a key and the callers waiting on its answer.
final class _Ask {
  _Ask(this.sourcePem);

  /// Encrypted PEM revision this dialog is unlocking.
  final String sourcePem;

  /// Cancelled once no caller waits: the dialog closes itself.
  final withdrawn = DialCancel();
  late final Future<String> future;
  var _waiters = 0;

  /// A caller without a cancel waits for the answer whatever happens.
  var _pinned = false;

  Future<String> join(DialCancel? cancel) {
    if (cancel == null) {
      _pinned = true;
      return future;
    }
    _waiters++;
    final answer = Completer<String>();
    var left = false;
    void leave() {
      if (left) return;
      left = true;
      _waiters--;
      if (_waiters <= 0 && !_pinned) withdrawn.cancel();
    }

    final disposeCancel = cancel.listen(() {
      leave();
      if (!answer.isCompleted) {
        answer.completeError(const DialCancelledException());
      }
    });
    future.then<void>(
      (value) {
        disposeCancel();
        left = true;
        if (!answer.isCompleted) answer.complete(value);
      },
      onError: (Object e, StackTrace s) {
        disposeCancel();
        left = true;
        if (!answer.isCompleted) answer.completeError(e, s);
      },
    );
    return answer.future;
  }
}

/// Decrypts an encrypted PEM private key.
///
/// Must also be a top-level function because it is called via [Computer]
/// (isolate).
///
/// [args] : [key, pwd]
String decryptPem(List<String> args) {
  /// skip when the key is not encrypted, or will throw exception
  if (!SSHKeyPair.isEncryptedPem(args[0])) return args[0];
  final sshKey = SSHKeyPair.fromPem(args[0], args[1]);
  return sshKey.first.toPem();
}
