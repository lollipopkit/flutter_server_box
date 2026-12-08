import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/file/transfer_status.dart';
import 'package:server_box/data/model/file/file_ref.dart';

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
    );
    _setTransfers([...state.transfers, status]);
    return status.id;
  }

  void dispose() {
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
    final next = List<FileTransferStatus>.from(state.transfers)..removeAt(idx);
    _setTransfers(next);
  }

  /// Cancels any active transfer whose SSH or Monitor endpoint references
  /// [accountId] so background workers stop using a deleted Tailscale account.
  ///
  /// Returns a [Future] that completes once any committing transfer (currently
  /// swapping in a replaced tree) has finished or failed, so node teardown does
  /// not cut off an in-progress tree swap.
  Future<void> cancelUsingTailscaleAccount(String accountId) {
    bool usesAccount(FileRef ref) => switch (ref) {
      LocalFileRef() => false,
      MonitorFileRef(:final monitor, :final tailscale) =>
        monitor.tailscaleAccountId == accountId ||
            tailscale?.account.id == accountId,
      SshFileRef(:final creds) =>
        creds.spi.ssh?.tailscaleAccountId == accountId ||
            (creds.tailscaleAccountsById?.containsKey(accountId) ?? false),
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
        pendingCommitting.add(item.settled);
      }
    }
    if (cancelledIds.isNotEmpty) {
      final remaining = state.transfers
          .where((item) => !cancelledIds.contains(item.id))
          .toList();
      _setTransfers(remaining);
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
