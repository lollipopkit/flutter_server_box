import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/core/lkc.dart';
import 'package:server_box/core/sync/file_log.dart';
import 'package:server_box/core/sync/lkc_log.dart';
import 'package:server_box/core/sync/lkc_prefs.dart';
import 'package:server_box/core/sync/remotes.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/res/misc.dart';
import 'package:server_box/data/store/schema.dart';

/// Where the backup syncs automatically: one at a time.
enum SyncDestination {
  off,
  icloud,
  webdav,
  lkc;

  /// Destinations offered by this build, [off] first.
  static List<SyncDestination> get offered => [
    off,
    if (isICloudSupported) icloud,
    webdav,
    if (Lkc.enabled) lkc,
  ];

  /// The destination currently enabled.
  static SyncDestination get current {
    if (isICloudSupported && PrefProps.icloudSync.get()) return icloud;
    if (PrefProps.webdavSync.get()) return webdav;
    if (Lkc.enabled && LkcSyncPrefs.enabled.get()) return lkc;
    return off;
  }

  /// Preference that turns this destination on; null for [off].
  PrefPropDefault<bool>? get pref => switch (this) {
    off => null,
    icloud => PrefProps.icloudSync,
    webdav => PrefProps.webdavSync,
    lkc => LkcSyncPrefs.enabled,
  };

  /// Remote key id matching entries in [SyncKeyring.passwordMismatch].
  String? get remoteId => _remoteIdOf(this);

  /// Notifies whenever [current] or the signed-in LK Cloud account changes.
  static Listenable get changes => Listenable.merge([
    for (final d in offered)
      if (d.pref case final p?) p.listenable(),
    if (Lkc.enabled) Lkc.client.user,
  ]);
}

String? _remoteIdOf(SyncDestination dest) => switch (dest) {
  SyncDestination.off => null,
  SyncDestination.icloud => fileLog.storeIdOf(icloud),
  SyncDestination.webdav => fileLog.storeIdOf(SyncRemotes.webdav),
  SyncDestination.lkc => Lkc.client.user.value?.id,
};

/// Outcome of attempting the initial sync when enabling a [SyncDestination].
sealed class SyncEnableResult {
  const SyncEnableResult();
}

final class SyncEnableOk extends SyncEnableResult {
  const SyncEnableOk();
}

/// The backup password does not open the remote's sync key, or the key is
/// missing on the remote.
final class SyncEnablePasswordMismatch extends SyncEnableResult {
  const SyncEnablePasswordMismatch(this.error);

  final Object error;
}

/// The remote holds data written by a newer build than this one.
final class SyncEnableRemoteTooNew extends SyncEnableResult {
  const SyncEnableRemoteTooNew(this.error);

  final Object error;
}

/// The initial sync failed with another error (network, auth, server, etc.).
final class SyncEnableFailed extends SyncEnableResult {
  const SyncEnableFailed(this.error, [this.stackTrace]);

  final Object error;
  final StackTrace? stackTrace;
}

/// LK Cloud sync finished without error and without writing the backup file.
final class SyncEnableNotWritten extends SyncEnableResult {
  const SyncEnableNotWritten();
}

/// Aggregated sync status across [bakSync], [lkcLog], [fileLog], and
/// [SyncKeyring] for the active [SyncDestination].
sealed class SyncStatus {
  const SyncStatus({this.lastSyncAt});

  final int? lastSyncAt;
}

final class SyncStatusRunning extends SyncStatus {
  const SyncStatusRunning({super.lastSyncAt});
}

final class SyncStatusPasswordMismatch extends SyncStatus {
  const SyncStatusPasswordMismatch({super.lastSyncAt});
}

final class SyncStatusRemoteTooNew extends SyncStatus {
  const SyncStatusRemoteTooNew({super.lastSyncAt});
}

final class SyncStatusFailed extends SyncStatus {
  const SyncStatusFailed(this.error, {super.lastSyncAt});

  final Object error;
}

final class SyncStatusDone extends SyncStatus {
  const SyncStatusDone({required int super.lastSyncAt});
}

final class SyncStatusIdle extends SyncStatus {
  const SyncStatusIdle();
}

/// Coordinates destination enabling, manual sync, and aggregated status so UI
/// code never mutates sync internals directly.
abstract final class SyncCoordinator {
  /// Last failure returned by [enableDestination] before rolling back shared
  /// sync state, exposed for tests verifying error classification.
  @visibleForTesting
  static Object? lastEnableFailure;

  /// Whether any sync channel currently reports a password mismatch.
  static bool get hasPasswordMismatch =>
      SyncKeyring.passwordMismatch.value.isNotEmpty ||
      bakSync.lastFailure.value is SyncPasswordMismatch ||
      lkcLog.lastFailure.value is SyncPasswordMismatch ||
      fileLog.lastFailure.value is SyncPasswordMismatch;

  /// Clears transient failure markers when disabling automatic sync.
  static void clearFailures() {
    bakSync.lastFailure.value = null;
    BakSyncer.remoteTooNew.value = null;
  }

  /// Runs a full backup + log sync now, rechecking the keyring first if any
  /// channel reported a password mismatch.
  static Future<void> syncNow() async {
    if (hasPasswordMismatch) {
      await SyncKeyring.recheck();
    }
    await bakSync.sync(throttleMilli: 0);
    await Future.wait([lkcLog.sync(), fileLog.sync()]);
  }

  /// Attempts the initial sync for [dest], encapsulating checkpoint reset,
  /// written-tag verification (LK Cloud), and rollback of failure/keyring state
  /// if enabling does not succeed.
  static Future<SyncEnableResult> enableDestination(SyncDestination dest) async {
    lastEnableFailure = null;
    if (dest == SyncDestination.off) return const SyncEnableOk();

    final prevFailure = bakSync.lastFailure.value;
    final prevTooNew = BakSyncer.remoteTooNew.value;
    final remoteId = dest.remoteId;

    void rollback() {
      if (SyncDestination.current == dest) return;
      if (remoteId != null) SyncKeyring.release(remoteId);
      bakSync.lastFailure.value = prevFailure;
      BakSyncer.remoteTooNew.value = prevTooNew;
    }

    try {
      switch (dest) {
        case SyncDestination.off:
          return const SyncEnableOk();
        case SyncDestination.icloud:
          await bakSync.sync(rs: icloud, throttleMilli: 0);
          final err = bakSync.lastFailure.value;
          if (err == null) return const SyncEnableOk();
          rollback();
          return _classify(err);
        case SyncDestination.webdav:
          await bakSync.sync(rs: SyncRemotes.webdav, throttleMilli: 0);
          final err = bakSync.lastFailure.value;
          if (err == null) return const SyncEnableOk();
          rollback();
          return _classify(err);
        case SyncDestination.lkc:
          final storage = LkcSyncPrefs.storage;
          // A checkpoint left from an earlier time on would skip the write
          // this needs to see.
          await BakSyncer.forgetCheckpoint();
          final before = storage.writtenTag(Miscs.bakFileName);
          await bakSync.sync(rs: storage, throttleMilli: 0);
          final after = storage.writtenTag(Miscs.bakFileName);
          if (after == null || after == before) {
            final err = bakSync.lastFailure.value;
            rollback();
            if (err == null) return const SyncEnableNotWritten();
            return _classify(err);
          }
          return const SyncEnableOk();
      }
    } catch (e, s) {
      rollback();
      return _classify(e, s);
    }
  }

  static SyncEnableResult _classify(Object error, [StackTrace? stackTrace]) {
    lastEnableFailure = error;
    return switch (error) {
      SyncPasswordMismatch() ||
      SyncKeyNotHere() ||
      WrongPasswordException() ||
      SyncPasswordMissing() ||
      RemoteBackupPasswordMissing() => SyncEnablePasswordMismatch(error),
      SchemaTooNewException() ||
      SyncLogTooNew() => SyncEnableRemoteTooNew(error),
      _ => SyncEnableFailed(error, stackTrace),
    };
  }

  /// Computes the current [SyncStatus] for [dest].
  static SyncStatus statusFor(SyncDestination dest, {bool running = false}) {
    final at = bakSync.syncCheckpoint?.$3;
    if (running || bakSync.running.value) {
      return SyncStatusRunning(lastSyncAt: at);
    }

    final mismatches = SyncKeyring.passwordMismatch.value;
    final hasMismatch =
        mismatches.isNotEmpty &&
        switch (dest.remoteId) {
          final id? => mismatches.contains(id),
          null => false,
        };
    if (hasMismatch) {
      return SyncStatusPasswordMismatch(lastSyncAt: at);
    }

    final isTooNew =
        SchemaVersion.readsAhead ||
        BakSyncer.remoteTooNew.value != null ||
        switch (dest) {
          SyncDestination.lkc => lkcLog.tooNew.value,
          SyncDestination.icloud || SyncDestination.webdav => fileLog.tooNew.value,
          SyncDestination.off => false,
        };
    if (isTooNew) {
      return SyncStatusRemoteTooNew(lastSyncAt: at);
    }

    Object? activeFailure(Object? e) =>
        e is SyncPasswordMismatch && !hasMismatch ? null : e;
    final logFailure = switch (dest) {
      SyncDestination.lkc => lkcLog.lastFailure.value,
      SyncDestination.icloud || SyncDestination.webdav => fileLog.lastFailure.value,
      SyncDestination.off => null,
    };
    final failure =
        activeFailure(bakSync.lastFailure.value) ?? activeFailure(logFailure);
    if (failure != null) {
      return SyncStatusFailed(failure, lastSyncAt: at);
    }
    if (at != null) {
      return SyncStatusDone(lastSyncAt: at);
    }
    return const SyncStatusIdle();
  }
}

/// Derived [ValueListenable] aggregating sync state across [bakSync],
/// [lkcLog], [fileLog], [SyncKeyring], and [SyncDestination].
final class SyncStatusListenable extends ChangeNotifier
    implements ValueListenable<SyncStatus> {
  SyncStatusListenable({this._extraRunning}) {
    _merged = Listenable.merge([
      if (_extraRunning != null) _extraRunning,
      bakSync.running,
      bakSync.lastFailure,
      lkcLog.lastFailure,
      fileLog.lastFailure,
      SyncKeyring.passwordMismatch,
      BakSyncer.remoteTooNew,
      lkcLog.tooNew,
      fileLog.tooNew,
      SyncDestination.changes,
    ]);
    _merged.addListener(notifyListeners);
  }

  final ValueListenable<bool>? _extraRunning;
  late final Listenable _merged;

  @override
  SyncStatus get value => SyncCoordinator.statusFor(
    SyncDestination.current,
    running: _extraRunning?.value ?? false,
  );

  @override
  void dispose() {
    _merged.removeListener(notifyListeners);
    super.dispose();
  }
}
