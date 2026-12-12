import 'dart:async';
import 'dart:convert';

import 'package:dartssh2/dartssh2.dart' show SSHHostkeyType, SSHHostkeyVerdict;
import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/ssh/algorithms.dart';
import 'package:server_box/data/file/prompt_queue.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';

typedef HostKeyPersistCallback =
    FutureOr<void> Function(String storageKey, String fingerprint);

class HostKeyPromptInfo {
  HostKeyPromptInfo({
    required this.spi,
    required this.keyType,
    required this.fingerprint,
    required this.isMismatch,
    this.previousFingerprint,
    this.endpoint,
    this.cancel,
  });

  final Spi spi;
  final String keyType;

  /// OpenSSH-style fingerprint, normally `SHA256:<base64-without-padding>`.
  final String fingerprint;
  final bool isMismatch;
  final String? previousFingerprint;

  /// `host:port` of the SSH node presenting [fingerprint], when it is not
  /// [spi]'s own address.
  final String? endpoint;

  /// Withdraws the question: the sheet closes itself once this is cancelled.
  /// Holds closures: never sent to another isolate ([withCancel] strips it).
  final DialCancel? cancel;

  HostKeyPromptInfo withCancel(DialCancel? cancel) => HostKeyPromptInfo(
    spi: spi,
    keyType: keyType,
    fingerprint: fingerprint,
    isMismatch: isMismatch,
    previousFingerprint: previousFingerprint,
    endpoint: endpoint,
    cancel: cancel,
  );
}

/// What `onVerifyHostKey` decides, and what it writes down when it decides it.
///
/// Public because this is the whole of "the user vetted this host": the store
/// is written here and nowhere else, and the one answer that must never be
/// recorded is "no". Everything above it needs a socket and a server that has
/// changed its key — so left inside [genClient] the refusal path could only be
/// reached by hand, and never was.
class HostKeyVerifier {
  HostKeyVerifier({
    required this.spi,
    required this._cache,
    required this.prompt,
    this.persistCallback,
  });

  final Spi spi;
  final Map<String, String> _cache;
  final HostKeyPersistCallback? persistCallback;
  final Future<bool> Function(HostKeyPromptInfo info) prompt;

  /// The key types already trusted for this host, which the algorithm list
  /// prefers — see [SshAlgorithms.of].
  Set<String> get pinnedKeyTypes {
    final ids = hostKeyOwnerIds(spi);
    return {
      for (final key in _cache.keys)
        if (splitHostKeyStorageKey(key) case (final id, final type)
            when ids.contains(id) && type.isNotEmpty)
          type,
    };
  }

  Future<bool> call(String keyType, Uint8List fingerprintBytes) async {
    // Written under the server id; [persistHostKeyFingerprint] files it under
    // each of the server's SSH nodes.
    // TODO(#2107): verify per SshNode once PR 3 dials routes.
    final storageKey = hostKeyStorageKey(spi, keyType);
    final readKey = [
      storageKey,
      for (final id in hostKeyOwnerIds(spi)) '$id::$keyType',
    ].firstWhereOrNull(_cache.containsKey);
    final stored = readKey == null ? null : _cache[readKey];
    final fingerprint = fingerprintToOpenSsh(fingerprintBytes);
    final existing = stored == null ? null : normalizeStoredFingerprint(stored);
    if (stored != null && existing != stored) {
      // Rewritten where it was read only: the spelling changes, not the pin,
      // and another node's pin is its own.
      _cache[readKey!] = existing!;
      await persistCallback?.call(readKey, existing);
    }

    if (existing == null) {
      final accepted = await prompt(
        HostKeyPromptInfo(
          spi: spi,
          keyType: keyType,
          fingerprint: fingerprint,
          isMismatch: false,
        ),
      );
      if (!accepted) {
        Loggers.app.warning(
          'User rejected new SSH host key for ${spi.name} ($keyType).',
        );
        return false;
      }
      _cache[storageKey] = fingerprint;
      await persistCallback?.call(storageKey, fingerprint);
      Loggers.app.info('Trusted SSH host key for ${spi.name} ($keyType).');
      return true;
    }

    if (existing == fingerprint) {
      return true;
    }

    final accepted = await prompt(
      HostKeyPromptInfo(
        spi: spi,
        keyType: keyType,
        fingerprint: fingerprint,
        isMismatch: true,
        previousFingerprint: existing,
      ),
    );
    if (!accepted) {
      Loggers.app.warning(
        'SSH host key mismatch for ${spi.name}',
        'expected $existing but received $fingerprint ($keyType)',
      );
      return false;
    }

    _cache[storageKey] = fingerprint;
    if (readKey != null && readKey != storageKey) {
      _cache[readKey] = fingerprint;
    }
    await persistCallback?.call(storageKey, fingerprint);
    Loggers.app.warning(
      'Updated stored SSH host key for ${spi.name} ($keyType) after user confirmation.',
    );
    return true;
  }
}

/// Per-`SshNode` host-key verifier returning typed [SSHHostkeyVerdict]
/// (`accept` / `reject` / `mismatch`) for `dartssh2`'s `onCheckHostKey` (#2107).
class NodeHostKeyVerifier {
  NodeHostKeyVerifier({
    required this.node,
    required this.spi,
    required this.cache,
    required this.prompt,
    this.siblingNodeIds = const {},
    this.persistCallback,
    this.returnMismatchDirectly = true,
    this.beforeFirstContactPrompt,
    this.cancel,
    PromptQueue? promptQueue,
  }) : _promptQueue = promptQueue ?? PromptQueue.shared;

  final SshNode node;
  final Spi spi;
  final Map<String, String> cache;
  final Set<String> siblingNodeIds;
  final HostKeyPersistCallback? persistCallback;
  final Future<bool> Function(HostKeyPromptInfo info) prompt;
  final bool returnMismatchDirectly;
  final Future<void> Function()? beforeFirstContactPrompt;
  final DialCancel? cancel;
  final PromptQueue _promptQueue;

  bool get _cancelled => cancel?.isCancelled ?? false;

  String get _endpoint => node.host.contains(':')
      ? '[${node.host}]:${node.port}'
      : '${node.host}:${node.port}';

  /// Whether this node (or a sibling destination node of the same server, or
  /// the legacy server id) already has at least one recorded host key.
  bool get hasRecordedKey => pinnedKeyTypes.isNotEmpty;

  /// Key types already recorded for this node or its sibling destination nodes.
  Set<String> get pinnedKeyTypes {
    final ids = <String>{node.id, ...siblingNodeIds, spi.id};
    return {
      for (final key in cache.keys)
        if (splitHostKeyStorageKey(key) case (final id, final type)
            when ids.contains(id) && type.isNotEmpty)
          type,
    };
  }

  /// Callback compatible with `SSHClient.onCheckHostKey`.
  Future<SSHHostkeyVerdict> check(
    SSHHostkeyType type,
    Uint8List fingerprintBytes,
  ) => call(type.name, fingerprintBytes);

  Map<String, String> _authoritativePins() {
    if (persistCallback != null &&
        !identical(persistCallback, persistHostKeyFingerprint)) {
      return cache;
    }
    final live = loadKnownHostFingerprints();
    if (live.isEmpty) return cache;
    return {...cache, ...live};
  }

  /// Resolves [storageKey] against [pins], returning:
  /// - `accept` when [fingerprint] matches this node or a sibling destination,
  /// - `mismatch` (with [previous]) when this node or legacy `spi.id` pins a
  ///   different fingerprint,
  /// - `null` when no matching/conflicting pin exists yet (first contact).
  Future<({SSHHostkeyVerdict verdict, String? previous})?> _checkKnownPins(
    Map<String, String> pins,
    String storageKey,
    String keyType,
    String fingerprint,
  ) async {
    // 1. Check this node's own recorded fingerprint first.
    final ownRaw = pins[storageKey];
    if (ownRaw != null) {
      final own = normalizeStoredFingerprint(ownRaw);
      if (own != ownRaw) {
        cache[storageKey] = own;
        await persistCallback?.call(storageKey, own);
      }
      if (own == fingerprint) {
        cache[storageKey] = fingerprint;
        return (verdict: SSHHostkeyVerdict.accept, previous: null);
      }
      return (verdict: SSHHostkeyVerdict.mismatch, previous: own);
    }

    // 2. Check sibling destination nodes of the same server (KEX proves same
    //    private key) and legacy serverId key.
    String? siblingMismatch;
    for (final otherId in <String>{...siblingNodeIds, spi.id}) {
      if (otherId == node.id) continue;
      final otherKey = '$otherId::$keyType';
      final raw = pins[otherKey];
      if (raw == null) continue;
      final normalized = normalizeStoredFingerprint(raw);
      if (normalized == fingerprint) {
        cache[storageKey] = fingerprint;
        await persistCallback?.call(storageKey, fingerprint);
        return (verdict: SSHHostkeyVerdict.accept, previous: null);
      }
      if (otherId == spi.id) {
        siblingMismatch ??= normalized;
      }
    }

    if (siblingMismatch != null) {
      return (verdict: SSHHostkeyVerdict.mismatch, previous: siblingMismatch);
    }
    return null;
  }

  Future<SSHHostkeyVerdict> call(
    String keyType,
    Uint8List fingerprintBytes,
  ) async {
    if (cancel != null && cancel!.isCancelled) {
      return SSHHostkeyVerdict.reject;
    }
    final storageKey = '${node.id}::$keyType';
    final fingerprint = fingerprintToOpenSsh(fingerprintBytes);

    final initial = await _checkKnownPins(
      _authoritativePins(),
      storageKey,
      keyType,
      fingerprint,
    );
    if (initial != null) {
      if (initial.verdict == SSHHostkeyVerdict.accept) {
        return SSHHostkeyVerdict.accept;
      }
      return _handleMismatch(
        storageKey,
        keyType,
        fingerprint,
        initial.previous!,
      );
    }

    // 3. First contact: wait for any recorded-key race candidates first.
    if (beforeFirstContactPrompt case final gate?) {
      try {
        await gate();
      } on DialCancelledException {
        return SSHHostkeyVerdict.reject;
      }
    }
    if (cancel != null && cancel!.isCancelled) {
      return SSHHostkeyVerdict.reject;
    }

    try {
      return await _promptQueue.add<SSHHostkeyVerdict>(
        () async {
          // Recheck authoritative pins once this prompt gets its turn: another
          // concurrent dial may have already accepted and persisted a pin for
          // this node while we waited in the queue.
          final rechecked = await _checkKnownPins(
            _authoritativePins(),
            storageKey,
            keyType,
            fingerprint,
          );
          if (rechecked != null) {
            if (rechecked.verdict == SSHHostkeyVerdict.accept) {
              return SSHHostkeyVerdict.accept;
            }
            return _resolveMismatchUnlocked(
              storageKey,
              keyType,
              fingerprint,
              rechecked.previous!,
            );
          }

          final accepted = await prompt(
            HostKeyPromptInfo(
              spi: spi,
              keyType: keyType,
              fingerprint: fingerprint,
              isMismatch: false,
              endpoint: _endpoint,
              cancel: cancel,
            ),
          );
          // A dial cancelled while its sheet was up trusts nothing.
          if (!accepted || _cancelled) {
            Loggers.app.warning(
              'User rejected new SSH host key for ${spi.name} (${node.id}, $keyType).',
            );
            return SSHHostkeyVerdict.reject;
          }
          cache[storageKey] = fingerprint;
          await persistCallback?.call(storageKey, fingerprint);
          Loggers.app.info(
            'Trusted SSH host key for ${spi.name} (${node.id}, $keyType).',
          );
          return SSHHostkeyVerdict.accept;
        },
        cancel: cancel,
      );
    } on DialCancelledException {
      return SSHHostkeyVerdict.reject;
    }
  }

  Future<SSHHostkeyVerdict> _handleMismatch(
    String storageKey,
    String keyType,
    String fingerprint,
    String previous,
  ) async {
    if (returnMismatchDirectly) {
      Loggers.app.warning(
        'SSH host key mismatch for ${spi.name} (${node.id})',
        'expected $previous but received $fingerprint ($keyType)',
      );
      return SSHHostkeyVerdict.mismatch;
    }
    if (cancel != null && cancel!.isCancelled) {
      return SSHHostkeyVerdict.reject;
    }
    try {
      return await _promptQueue.add<SSHHostkeyVerdict>(
        () async {
          // Another dial may have replaced the pin while this one waited.
          final rechecked = await _checkKnownPins(
            _authoritativePins(),
            storageKey,
            keyType,
            fingerprint,
          );
          if (rechecked?.verdict == SSHHostkeyVerdict.accept) {
            return SSHHostkeyVerdict.accept;
          }
          return _resolveMismatchUnlocked(
            storageKey,
            keyType,
            fingerprint,
            rechecked?.previous ?? previous,
          );
        },
        cancel: cancel,
      );
    } on DialCancelledException {
      return SSHHostkeyVerdict.reject;
    }
  }

  Future<SSHHostkeyVerdict> _resolveMismatchUnlocked(
    String storageKey,
    String keyType,
    String fingerprint,
    String previous,
  ) async {
    if (returnMismatchDirectly) {
      Loggers.app.warning(
        'SSH host key mismatch for ${spi.name} (${node.id})',
        'expected $previous but received $fingerprint ($keyType)',
      );
      return SSHHostkeyVerdict.mismatch;
    }
    if (_cancelled) {
      return SSHHostkeyVerdict.reject;
    }
    final accepted = await prompt(
      HostKeyPromptInfo(
        spi: spi,
        keyType: keyType,
        fingerprint: fingerprint,
        isMismatch: true,
        previousFingerprint: previous,
        endpoint: _endpoint,
        cancel: cancel,
      ),
    );
    if (!accepted || _cancelled) {
      return SSHHostkeyVerdict.reject;
    }
    cache[storageKey] = fingerprint;
    await persistCallback?.call(storageKey, fingerprint);
    return SSHHostkeyVerdict.accept;
  }
}

/// The trusted host certificate authorities, or none when they cannot be read.
List<HostCertAuthority> loadHostCertAuthorities() {
  try {
    return Stores.setting.sshHostCertAuthorities.get();
  } catch (e, stack) {
    Loggers.app.warning('Load SSH host certificate authorities failed', e, stack);
    return const [];
  }
}

/// The remembered host key fingerprints, or none when they cannot be read.
Map<String, String> loadKnownHostFingerprints() {
  try {
    final prop = Stores.setting.sshKnownHostFingerprints;
    return Map<String, String>.from(prop.get());
  } catch (e, stack) {
    Loggers.app.warning('Load SSH host key fingerprints failed', e, stack);
    return <String, String>{};
  }
}

/// One queue for every change to the remembered fingerprints.
///
/// Read-modify-write over a whole map, from callers that do not know about
/// each other: an acceptance arriving from a transfer isolate, a forget from
/// the settings page, a server being deleted. Interleaving two of those loses
/// one of them, and when the pair is an acceptance and a forget, the one lost
/// can be the forget — the queued write reads the map as it was before the
/// pruning and puts the fingerprint the user just revoked straight back.
Future<void> _hostKeyPersistence = Future.value();

Future<void> _enqueueHostKeyWrite(String what, void Function() body) {
  _hostKeyPersistence = _hostKeyPersistence.then((_) async {
    try {
      body();
    } catch (e, stack) {
      Loggers.app.warning('$what failed', e, stack);
    }
  });
  return _hostKeyPersistence;
}

/// Remembers [fingerprint] under [storageKey], or, when its id is a stored
/// server's, under each SSH node that server owns.
///
/// TODO(#2107): take node ids only once PR 3 verifies per SshNode.
Future<void> persistHostKeyFingerprint(String storageKey, String fingerprint) {
  _hostKeyPersistence = _hostKeyPersistence.then((_) async {
    try {
      final (id, keyType) = splitHostKeyStorageKey(storageKey);
      final homes = getIt.isRegistered<ServerStore>()
          ? Stores.server.sshNodeIdsOf(id)
          : const <String>[];
      final prop = Stores.setting.sshKnownHostFingerprints;
      final known = prop.get();
      final updated = homes.isEmpty
          ? {...known, storageKey: fingerprint}
          : {
              for (final e in known.entries)
                if (e.key != storageKey) e.key: e.value,
              for (final home in homes) '$home::$keyType': fingerprint,
            };
      if (mapEquals(updated, known)) return;
      await prop.set(updated);
      Loggers.app.info('Stored SSH host key fingerprint for $storageKey');
    } catch (e, stack) {
      Loggers.app.warning('Persist SSH host key fingerprint failed', e, stack);
    }
  });
  return _hostKeyPersistence;
}

/// Moves the keys filed under each id of [homes] onto its homes that lack
/// that key type, then forgets the id; an id with no home is only forgotten.
/// Entries under [copyOnly] are copied onto homes that lack that key type
/// without removing the source id (used when a referenced/shared node remains
/// alive after a server stops routing to it).
///
/// When [stamp] is false, writes unstamped so an incoming sync lift never
/// overwrites the HLC stamp of `kv:setting:sshKnownHostFingerprints`.
///
/// For a server whose SSH nodes were replaced by a save of its legacy fields:
/// a node replaced by one at the same address is the same host. Synchronous,
/// so inside a store's transaction it commits or rolls back with the save
/// (the settings are rows of the same database).
/// TODO(#2107): remove with the legacy `Spi` fields (PR 7).
void rehomeHostKeys(
  Map<String, List<String>> homes, {
  Map<String, List<String>> copyOnly = const {},
  bool stamp = true,
}) {
  if (homes.isEmpty && copyOnly.isEmpty) return;
  final prop = Stores.setting.sshKnownHostFingerprints;
  final known = prop.get();
  final afterMove = homes.isEmpty
      ? known
      : remapHostKeys(
          known: {
            for (final e in known.entries)
              if (homes[splitHostKeyStorageKey(e.key).$1]?.isEmpty != true)
                e.key: e.value,
          },
          homes: homes,
        );
  final updated = Map<String, String>.from(afterMove);
  if (copyOnly.isNotEmpty) {
    for (final e in known.entries) {
      final (id, type) = splitHostKeyStorageKey(e.key);
      if (type.isEmpty) continue;
      for (final home in copyOnly[id] ?? const <String>[]) {
        updated.putIfAbsent('$home::$type', () => e.value);
      }
    }
  }
  if (mapEquals(updated, known)) return;
  if (stamp) {
    prop.put(updated);
  } else {
    Stores.setting.set(prop.key, updated, updateLastUpdateTsOnSet: false);
  }
}

/// Forgets every entry of [known] under one of [ids] whose type is [keyType]
/// (every type when null).
Future<void> forgetHostKeysOf(Set<String> ids, {String? keyType}) =>
    _enqueueHostKeyWrite('Forget SSH host keys', () {
      final prop = Stores.setting.sshKnownHostFingerprints;
      final known = prop.get();
      final updated = {
        for (final e in known.entries)
          if (splitHostKeyStorageKey(e.key) case (final id, final type)
              when !ids.contains(id) || (keyType != null && type != keyType))
            e.key: e.value,
      };
      if (updated.length != known.length) prop.put(updated);
    });

/// [known] with each entry under an id in [homes] filed under that id's homes
/// instead; an entry already under a home wins.
Map<String, String> remapHostKeys({
  required Map<String, String> known,
  required Map<String, List<String>> homes,
}) {
  if (known.isEmpty || homes.isEmpty) return known;
  final out = <String, String>{};
  final moved = <String, String>{};
  for (final entry in known.entries) {
    final (id, keyType) = splitHostKeyStorageKey(entry.key);
    final to = homes[id];
    if (to == null || to.isEmpty || keyType.isEmpty) {
      out[entry.key] = entry.value;
      continue;
    }
    for (final home in to) {
      moved.putIfAbsent('$home::$keyType', () => entry.value);
    }
  }
  for (final e in moved.entries) {
    out.putIfAbsent(e.key, () => e.value);
  }
  return out;
}

/// Forgets every host key filed under one server id.
///
/// For an ad-hoc connection that was never kept: it accepted a key under an id
/// nothing will ever look up again, and one entry per trial connection is a
/// setting that only grows.
/// Queued behind any acceptance still waiting to be written — see
/// [_hostKeyPersistence]. Awaiting the returned future is optional; joining the
/// queue is not.
Future<void> forgetHostKeyFingerprints(String serverId) =>
    _enqueueHostKeyWrite('Forget SSH host key fingerprints', () {
      final prop = Stores.setting.sshKnownHostFingerprints;
      final known = Map<String, String>.from(prop.get());
      final updated = withoutHostKeysFor(known, serverId);
      if (updated.length == known.length) return;
      prop.put(updated);
    });

/// A stored key read back as the server id and the key type it was built from.
///
/// The separator carries the whole of the correctness here, and which one to
/// split on follows from what each half can contain. A key type is an SSH
/// algorithm name — `ssh-ed25519`, `rsa-sha2-512` — and never holds a `::`,
/// while an id can: one restored from a backup is whatever that file said.
/// So the id is everything before the **last** separator.
///
/// It was the first one, which reads a key belonging to `a::b` as server `a`
/// with the type `b::ssh-rsa`: listed under a server that is not its own, and
/// forgetting the real `a` took it along with `a`'s.
///
/// A key with no separator at all is its whole self as the id and an empty
/// type — unreadable rather than absent, and a list that dropped it would
/// leave something trusted and invisible.
(String serverId, String keyType) splitHostKeyStorageKey(String storageKey) {
  final at = storageKey.lastIndexOf('::');
  if (at < 0) return (storageKey, '');
  return (storageKey.substring(0, at), storageKey.substring(at + 2));
}

/// [known] without the entries belonging to [serverId].
///
/// Compared as a whole id rather than as a prefix, for the reason
/// [splitHostKeyStorageKey] gives: `startsWith('$serverId::')` also matched
/// every server whose id merely *begins* with this one followed by `::`, so
/// forgetting `a` reached into `a::b`.
@visibleForTesting
Map<String, String> withoutHostKeysFor(
  Map<String, String> known,
  String serverId,
) {
  if (serverId.isEmpty) return known;
  return {
    for (final entry in known.entries)
      if (splitHostKeyStorageKey(entry.key).$1 != serverId)
        entry.key: entry.value,
  };
}

/// The host key question a server is being asked right now.
///
/// Keyed by server because that is what the user sees: one dialog, naming one
/// server. Several parts of the app hold their own connection to the same
/// server — status polling, a terminal, an SFTP browser, each with its own
/// `onVerifyHostKey` — and a connection that failed is retried, so without
/// this every attempt raises a dialog of its own and they stack up.
final _pendingHostKeyPrompts = <String, _PendingHostKeyPrompt>{};

class _PendingHostKeyPrompt {
  _PendingHostKeyPrompt(this.question) {
    // Nobody may ever join this one, and a completer that carries an error
    // with no listener reports it to the zone as unhandled.
    answer.future.then<void>((_) {}, onError: (Object _) {});
  }

  /// Which key type, and which fingerprint. Two attempts that agree on this
  /// are asking the same thing; anything else is a different decision and gets
  /// a dialog of its own, once this one is gone.
  final String question;

  final answer = Completer<bool>();

  /// The dialog closed because the attempt that raised it was cancelled: its
  /// answer is no one's decision, so an attempt that joined asks again.
  var withdrawn = false;
}

/// Shows at most one host key dialog per server at a time.
///
/// An attempt whose question matches the one on screen joins it and takes its
/// answer. An attempt with a different question for the same server waits for
/// the screen to clear before asking, rather than covering it.
///
/// [show] is what actually puts the dialog up, passed in so a test can drive
/// this without a navigator.
@visibleForTesting
Future<bool> promptHostKeyExclusively(
  HostKeyPromptInfo info,
  Future<bool> Function() show,
) async {
  final server = hostKeyServerId(info.spi);
  // Joined on a byte neither half can contain, so no key type and fingerprint
  // can spell the same question as another pair — the ambiguity
  // [splitHostKeyStorageKey] records `::` walking into. Written as an escape:
  // it was a literal control byte, which made `rg` and `grep` read this whole
  // file as binary and skip it.
  final question = '${info.keyType}\x00${info.fingerprint}';

  final cancel = info.cancel;
  while (true) {
    if (cancel?.isCancelled == true) return false;
    final pending = _pendingHostKeyPrompts[server];
    if (pending == null) break;
    if (pending.question == question) {
      final answer = cancel == null
          ? await pending.answer.future
          : await Future.any<bool?>([
              pending.answer.future,
              cancel.onCancel.then<bool?>((_) => null),
            ]);
      if (cancel?.isCancelled == true) return false;
      if (!pending.withdrawn) return answer ?? false;
      continue;
    }
    // Whatever that dialog answers, and whether it fails, belongs to the
    // attempt that raised it. This one only needs the screen back.
    final done = pending.answer.future.then<void>((_) {}, onError: (Object _) {});
    if (cancel == null) {
      await done;
    } else {
      await Future.any<void>([done, cancel.onCancel]);
      if (cancel.isCancelled) return false;
    }
  }
  if (cancel?.isCancelled == true) return false;

  final entry = _PendingHostKeyPrompt(question);
  _pendingHostKeyPrompts[server] = entry;
  Future<bool> running;
  try {
    running = show();
  } catch (e, s) {
    entry.answer.completeError(e, s);
    if (identical(_pendingHostKeyPrompts[server], entry)) {
      _pendingHostKeyPrompts.remove(server);
    }
    rethrow;
  }
  running = running.whenComplete(
    () => entry.withdrawn = info.cancel?.isCancelled ?? false,
  );
  entry.answer.complete(running);
  try {
    return await running;
  } finally {
    // Identity, not presence: a caller that gave up before this returned could
    // have left a later question in its place.
    if (identical(_pendingHostKeyPrompts[server], entry)) {
      _pendingHostKeyPrompts.remove(server);
    }
  }
}

/// Whether anything is remembered for [spi] at all.
///
/// Compared as a whole id, not as a prefix, for the reason
/// [splitHostKeyStorageKey] gives: `startsWith('$id::')` also answered yes for
/// server `a` on a key belonging to the distinct server `a::b`.
///
/// Any key type counts. Which one a connection ends up negotiating is not
/// knowable without making it, so a server that offered `ssh-rsa` when this
/// was remembered and negotiates `ssh-ed25519` now still reaches the prompt on
/// the connection itself — the same prompt a first connection raises, in a
/// flow that had hoped to have settled it here.
bool hasKnownHostFingerprint(Spi spi, Map<String, String> cache) {
  final ids = hostKeyOwnerIds(spi);
  return cache.keys.any((key) => ids.contains(splitHostKeyStorageKey(key).$1));
}

/// The ids [spi]'s host keys are filed under: its own, and its SSH nodes'
/// (where they are since m052) — from its routes, and from the store for a
/// record built from the legacy fields, which carries none.
///
/// TODO(#2107): replace with per-`SshNode` lookup in PR 3.
Set<String> hostKeyOwnerIds(Spi spi) {
  final id = hostKeyServerId(spi);
  return {
    id,
    for (final r in spi.routes) r.nodeId,
    if (getIt.isRegistered<ServerStore>()) ...Stores.server.sshNodeIdsOf(id),
  };
}

/// The entries of [cache] filed under one of [hostKeyOwnerIds].
///
/// TODO(#2107): replace with per-`SshNode` lookup in PR 3.
Map<String, String> knownHostKeysFor(Spi spi, Map<String, String> cache) {
  final ids = hostKeyOwnerIds(spi);
  return {
    for (final e in cache.entries)
      if (ids.contains(splitHostKeyStorageKey(e.key).$1)) e.key: e.value,
  };
}

String hostKeyStorageKey(Spi spi, String keyType) {
  final base = hostKeyServerId(spi);
  return '$base::$keyType';
}

/// Storage key for a per-node host key fingerprint (`nodeId::keyType`).
String hostKeyStorageKeyForNode(String nodeId, String keyType) =>
    '$nodeId::$keyType';

String hostKeyServerId(Spi spi) => spi.id.isNotEmpty ? spi.id : spi.oldId;

String _fingerprintToHex(Uint8List fingerprint) {
  final buffer = StringBuffer();
  for (var i = 0; i < fingerprint.length; i++) {
    if (i > 0) buffer.write(':');
    buffer.write(fingerprint[i].toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

final _openSshSha256 = RegExp(r'^SHA256:[A-Za-z0-9+/]{43}$');
final _colonHexFingerprint = RegExp(r'^(?:[0-9a-fA-F]{2}:)*[0-9a-fA-F]{2}$');

String fingerprintToOpenSsh(Uint8List fingerprint) {
  try {
    final encoded = utf8.decode(fingerprint);
    if (_openSshSha256.hasMatch(encoded)) return encoded;
  } on FormatException {
    // Older dartssh2 versions passed digest bytes instead of the formatted
    // OpenSSH fingerprint.
  }

  if (fingerprint.length == 32) {
    final encoded = base64.encode(fingerprint).replaceAll('=', '');
    return 'SHA256:$encoded';
  }
  return 'MD5:${_fingerprintToHex(fingerprint)}';
}

@visibleForTesting
String normalizeStoredFingerprint(String fingerprint) {
  if (_openSshSha256.hasMatch(fingerprint) || fingerprint.startsWith('MD5:')) {
    return fingerprint;
  }
  if (!_colonHexFingerprint.hasMatch(fingerprint)) return fingerprint;

  final bytes = Uint8List.fromList(
    fingerprint.split(':').map((part) => int.parse(part, radix: 16)).toList(),
  );
  try {
    final decoded = utf8.decode(bytes);
    if (_openSshSha256.hasMatch(decoded)) return decoded;
  } on FormatException {
    // A legacy raw digest is handled by length below.
  }
  if (bytes.length == 32) {
    final encoded = base64.encode(bytes).replaceAll('=', '');
    return 'SHA256:$encoded';
  }
  if (bytes.length == 16) return 'MD5:${_fingerprintToHex(bytes)}';
  return fingerprint;
}

/// One remembered host key: which server it was filed under, which algorithm
/// the host offered, and the fingerprint that was accepted.
class KnownHostKey {
  const KnownHostKey({
    required this.storageKey,
    required this.serverId,
    required this.keyType,
    required this.fingerprint,
  });

  /// The map key it is stored under, so removing one takes exactly one.
  final String storageKey;

  final String serverId;

  /// `ssh-ed25519`, `ssh-rsa`, and so on — what the host offered.
  final String keyType;

  final String fingerprint;
}

/// [known] read out as entries, grouped by the server they belong to.
///
/// Pure, and split out for the same reason [withoutHostKeysFor] is: the
/// separator is the whole of the correctness, and [splitHostKeyStorageKey] is
/// where that decision lives so the two sides cannot disagree about it.
///
/// [groupOf] names the group an id's keys are listed under (the server owning
/// an SSH node, since keys are filed per node).
Map<String, List<KnownHostKey>> groupHostKeysByServer(
  Map<String, String> known, {
  String Function(String id)? groupOf,
}) {
  final grouped = <String, List<KnownHostKey>>{};
  for (final entry in known.entries) {
    final (id, keyType) = splitHostKeyStorageKey(entry.key);
    final serverId = groupOf?.call(id) ?? id;
    grouped
        .putIfAbsent(serverId, () => [])
        .add(
          KnownHostKey(
            storageKey: entry.key,
            serverId: serverId,
            keyType: keyType,
            fingerprint: entry.value,
          ),
        );
  }
  for (final list in grouped.values) {
    list.sort((a, b) => a.keyType.compareTo(b.keyType));
  }
  return grouped;
}

/// Forgets exactly one remembered key, by the map key it is stored under.
///
/// Beside [forgetHostKeyFingerprints], which takes every type a server
/// offered. A host that rotated one algorithm and kept another is the case
/// this exists for.
Future<void> forgetHostKey(String storageKey) =>
    _enqueueHostKeyWrite('Forget SSH host key', () {
      final prop = Stores.setting.sshKnownHostFingerprints;
      final known = Map<String, String>.from(prop.get());
      if (known.remove(storageKey) == null) return;
      prop.put(known);
    });

/// How a host key question reaches the user: the sheet the app installs at
/// launch (`installHostKeySheet`). Until then every question is refused, as
/// it is with no screen to ask on.
abstract final class HostKeySheet {
  static Future<bool> Function(HostKeyPromptInfo info, BuildContext? context) show =
      (_, _) async => false;
}

/// Asks about [info] once per server at a time — see [promptHostKeyExclusively].
Future<bool> showHostKeyPrompt(
  HostKeyPromptInfo info, {
  BuildContext? context,
}) => promptHostKeyExclusively(info, () => HostKeySheet.show(info, context));

/// [known] with each entry filed under an SSH node filed under every server
/// routing to it instead, for a caller comparing hosts server by server.
///
/// TODO(#2107): drop once callers compare per SshNode (PR 3).
Map<String, String> hostKeysByServer(Map<String, String> known) {
  if (known.isEmpty || !getIt.isRegistered<ServerStore>()) return known;
  final servers = Stores.server.serversBySshNode();
  return {
    for (final e in known.entries)
      if (splitHostKeyStorageKey(e.key) case (final id, final type))
        if (type.isEmpty)
          e.key: e.value
        else
          for (final server in servers[id] ?? {id}) '$server::$type': e.value,
  };
}

/// The host key a server presents, as its type and OpenSSH fingerprint.
typedef HostKeyId = ({String type, String fingerprint});

/// The servers in [servers] whose remembered host key is [key].
///
/// Only those: a key filed under an id no server has, from a session that was
/// never kept, says nothing about what is already here.
Set<String> serversWithHostKey(
  HostKeyId key,
  Map<String, String> known,
  Set<String> servers,
) => {
  for (final MapEntry(key: storageKey, value: stored) in known.entries)
    if (splitHostKeyStorageKey(storageKey) case (final id, final type)
        when servers.contains(id) &&
            type == key.type &&
            normalizeStoredFingerprint(stored) == key.fingerprint)
      id,
};

/// The key types remembered for any of [servers].
Set<String> hostKeyTypesOf(Map<String, String> known, Set<String> servers) => {
  for (final storageKey in known.keys)
    if (splitHostKeyStorageKey(storageKey) case (final id, final type)
        when servers.contains(id))
      type,
};
