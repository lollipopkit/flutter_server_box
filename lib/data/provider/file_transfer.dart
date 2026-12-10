import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_status.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

part 'file_transfer.freezed.dart';
part 'file_transfer.g.dart';

@freezed
abstract class FileTransferState with _$FileTransferState {
  const factory FileTransferState({
    @Default(<FileTransferStatus>[]) List<FileTransferStatus> transfers,
    @Default(0) int revision,
  }) = _FileTransferState;
}

/// Every transfer this app has been asked to run, wherever its two ends are.
@Riverpod(keepAlive: true)
class FileTransferNotifier extends _$FileTransferNotifier {
  /// Caps concurrent transfer workers/streams so bulk transfers do not spawn
  /// dozens of Isolates, RustLib runtimes, and SSH sessions simultaneously.
  static const maxConcurrent = 4;

  final List<FileTransferStatus> _queue = [];
  final Set<FileTransferStatus> _active = {};

  @override
  FileTransferState build() {
    return const FileTransferState();
  }

  FileTransferStatus? get(int id) {
    try {
      return state.transfers.singleWhere((element) => element.id == id);
    } catch (e) {
      return null;
    }
  }

  /// [completer] is answered when the transfer ends, with whether it finished.
  /// A cancellation removes the row, so a caller that read [get] alone could
  /// not tell one from a success.
  int add(FileTransfer job, {Completer<bool>? completer}) {
    final status = FileTransferStatus(
      notifyListeners: _notifyUpdated,
      completer: completer,
      job: job,
      autoStart: false,
    );
    _setTransfers([...state.transfers, status]);
    _queue.add(status);
    _drainQueue();
    return status.id;
  }

  void _drainQueue() {
    while (_active.length < maxConcurrent && _queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      if (!state.transfers.contains(next)) continue;
      _active.add(next);
      next.start();
      unawaited(
        next.settled.whenComplete(() {
          _active.remove(next);
          if (ref.mounted) _drainQueue();
        }),
      );
    }
  }

  void dispose() {
    _queue.clear();
    _active.clear();
    for (final item in state.transfers) {
      item.dispose();
    }
    _setTransfers([]);
  }

  void cancel(int id) {
    final idx = state.transfers.indexWhere((e) => e.id == id);
    if (idx < 0 || idx >= state.transfers.length) {
      dprint('FileTransferNotifier.cancel: id $id not found');
      return;
    }
    final item = state.transfers[idx];
    // A transfer swapping in a replaced tree finishes or fails on its own;
    // its row stays so that end, and any error naming where the old tree is,
    // is still shown.
    if (!item.cancel()) return;
    _queue.remove(item);
    _active.remove(item);
    final next = List<FileTransferStatus>.from(state.transfers)..removeAt(idx);
    _setTransfers(next);
    _drainQueue();
  }

  /// Returns all Tailscale account IDs referenced by currently active transfers.
  Set<String> activeTailscaleAccountIds() {
    final ids = <String>{};
    void collect(FileRef ref) {
      switch (ref) {
        case LocalFileRef():
          break;
        case MonitorFileRef():
          ids.addAll(ref.tailscaleAccountIds);
        case SshFileRef(:final creds):
          if (creds.routeGraph case final g?) {
            for (final id in g.tailscaleAccounts.keys) {
              final trimmed = id.trim();
              if (trimmed.isNotEmpty) ids.add(trimmed);
            }
          }
          final sId = creds.spi.ssh?.tailscaleAccountId?.trim();
          if (sId != null && sId.isNotEmpty) ids.add(sId);
          if (creds.tailscaleAccountsById case final map?) {
            for (final id in map.keys) {
              final trimmed = id.trim();
              if (trimmed.isNotEmpty) ids.add(trimmed);
            }
          }
      }
    }

    for (final item in state.transfers) {
      collect(item.job.from);
      collect(item.job.to);
      collect(item.activeJob.from);
      collect(item.activeJob.to);
    }
    return ids;
  }

  /// Cancels any active transfer whose SSH or Monitor endpoint references
  /// [accountId] so background workers stop using a deleted Tailscale account.
  ///
  /// Returns a [Future] that completes once any committing transfer (currently
  /// swapping in a replaced tree) has finished or failed, so node teardown does
  /// not cut off an in-progress tree swap. When [account] (or an embedded
  /// transfer snapshot) is available, committing transfers receive a route
  /// token scoped exclusively to that transfer until it settles.
  Future<void> cancelUsingTailscaleAccount(
    String accountId, {
    TailscaleAccount? account,
  }) {
    final targetId = accountId.trim();
    if (targetId.isEmpty) return Future<void>.value();
    TailscaleAccount? embeddedAccount(FileRef ref) => switch (ref) {
      LocalFileRef() => null,
      MonitorFileRef(:final routeGraph, :final tailscale) =>
        routeGraph?.tailscaleAccounts[accountId] ??
            routeGraph?.tailscaleAccounts.values
                .where((a) => a.id.trim() == targetId)
                .firstOrNull ??
            (tailscale?.account.id.trim() == targetId
                ? tailscale!.account
                : null),
      SshFileRef(:final creds) =>
        creds.routeGraph?.tailscaleAccounts[accountId] ??
            creds.routeGraph?.tailscaleAccounts.values
                .where((a) => a.id.trim() == targetId)
                .firstOrNull ??
            creds.tailscaleAccountsById?[accountId] ??
            creds.tailscaleAccountsById?.values
                .where((a) => a.id.trim() == targetId)
                .firstOrNull,
    };
    bool usesAccount(FileRef ref) => switch (ref) {
      LocalFileRef() => false,
      MonitorFileRef() => ref.tailscaleAccountIds.contains(targetId),
      SshFileRef(:final creds) =>
        (creds.routeGraph?.tailscaleAccounts.keys.any(
                  (k) => k.trim() == targetId,
                ) ??
                false) ||
            creds.spi.ssh?.tailscaleAccountId?.trim() == targetId ||
            (creds.tailscaleAccountsById?.keys.any(
                  (k) => k.trim() == targetId,
                ) ??
                false),
    };
    final matching = [
      for (final item in state.transfers)
        if (usesAccount(item.job.from) ||
            usesAccount(item.job.to) ||
            usesAccount(item.activeJob.from) ||
            usesAccount(item.activeJob.to))
          item,
    ];
    final pendingCommitting = <Future<void>>[];
    final cancelledIds = <int>{};
    for (final item in matching) {
      if (item.cancel()) {
        cancelledIds.add(item.id);
      } else {
        final routeAccount =
            account ??
            embeddedAccount(item.activeJob.from) ??
            embeddedAccount(item.activeJob.to) ??
            embeddedAccount(item.job.from) ??
            embeddedAccount(item.job.to);
        if (routeAccount != null) {
          item.retainTailscaleRoute(routeAccount);
        }
        pendingCommitting.add(item.settled);
      }
    }
    if (cancelledIds.isNotEmpty) {
      _queue.removeWhere((item) => cancelledIds.contains(item.id));
      _active.removeWhere((item) => cancelledIds.contains(item.id));
      final remaining = state.transfers
          .where((item) => !cancelledIds.contains(item.id))
          .toList();
      _setTransfers(remaining);
      _drainQueue();
    }
    return pendingCommitting.isEmpty
        ? Future<void>.value()
        : Future.wait(pendingCommitting).then((_) {});
  }

  /// Removes all transfers that are no longer running (finished or failed).
  void clearFinished() {
    final remaining = <FileTransferStatus>[];
    var changed = false;
    for (final item in state.transfers) {
      final isRunning =
          item.status != FileTransferStage.finished && item.error == null;
      if (isRunning) {
        remaining.add(item);
      } else {
        item.dispose();
        changed = true;
      }
    }
    if (changed) _setTransfers(remaining);
  }

  void refreshTransferSpeeds([DateTime? now]) {
    final sampleTime = now ?? DateTime.now();
    var changed = false;
    for (final item in state.transfers) {
      changed = item.refreshSpeed(sampleTime) || changed;
    }
    if (changed) _notifyUpdated();
  }

  void _setTransfers(List<FileTransferStatus> transfers) {
    state = state.copyWith(transfers: transfers, revision: state.revision + 1);
  }

  void _notifyUpdated() {
    // FileTransferStatus is mutable, so bump revision to make updates
    // observable.
    state = state.copyWith(
      transfers: List<FileTransferStatus>.from(state.transfers),
      revision: state.revision + 1,
    );
  }
}
