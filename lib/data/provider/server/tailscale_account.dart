import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/entity_helpers.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/stores.dart';

part 'tailscale_account.freezed.dart';
part 'tailscale_account.g.dart';

@freezed
abstract class TailscaleAccountState with _$TailscaleAccountState {
  const factory TailscaleAccountState({
    @Default(<TailscaleAccount>[]) List<TailscaleAccount> accounts,
  }) = _TailscaleAccountState;
}

/// Reusable userspace Tailscale / Headscale accounts.
@Riverpod(keepAlive: true)
class TailscaleAccountNotifier extends _$TailscaleAccountNotifier {
  @override
  TailscaleAccountState build() => _load();

  /// Reads the store again; [TailscaleManager.reconcileAccounts] brings the
  /// running nodes in line.
  void reload() {
    Stores.tailscaleAccount.dropCache();
    state = _load();
  }

  TailscaleAccountState _load() {
    final accounts = Stores.tailscaleAccount.fetch();
    return stateOrNull?.copyWith(accounts: accounts) ??
        TailscaleAccountState(accounts: accounts);
  }

  void add(TailscaleAccount account) {
    TailscaleManager.shared.clearAccountDeleted(account.id);
    state = state.copyWith(
      accounts: entityAdd(Stores.tailscaleAccount, state.accounts, account),
    );
  }

  void update(
    TailscaleAccount old,
    TailscaleAccount fresh, {
    bool reconcile = true,
  }) {
    final updatedAccounts = entityUpdate(
      Stores.tailscaleAccount,
      state.accounts,
      old,
      fresh,
      (e) => e.id,
    );
    // Start node reconciliation before notifying Riverpod listeners so
    // `onAccountUpdated` establishes `_authoritativeAccounts` and the close
    // barrier before any open peer sheet refreshes for [fresh].
    if (reconcile && !old.sameConnectionConfigAs(fresh)) {
      unawaited(
        _reconcileAndRefresh(old, fresh).catchError((Object e, StackTrace s) {
          Loggers.app.warning('tailscale update reconcile (${fresh.id})', e, s);
        }),
      );
    }
    state = state.copyWith(accounts: updatedAccounts);
  }

  Future<void> _reconcileAndRefresh(
    TailscaleAccount old,
    TailscaleAccount fresh,
  ) async {
    await TailscaleManager.shared.onAccountUpdated(old, fresh);
    if (!ref.mounted) return;
    refreshAffectedServers(fresh.id);
  }

  void refreshAffectedServers(String accountId) {
    final affected = Stores.server
        .fetch()
        .where(
          (server) =>
              server.ssh?.tailscaleAccountId == accountId ||
              server.monitorHttp?.tailscaleAccountId == accountId,
        )
        .toList();
    for (final server in affected) {
      TryLimiter.reset(server.id);
      unawaited(
        ref.read(serverProvider(server.id).notifier).refresh().catchError((Object e, StackTrace s) {
          Loggers.app.warning('tailscale refresh server (${server.id})', e, s);
        }),
      );
    }
  }

  /// Deletes [account], clears `ssh.tailscaleAccountId` and
  /// `monitorHttp.tailscaleAccountId` on affected servers atomically, and
  /// tears down its device-local `tsnet` node and state directory.
  void delete(TailscaleAccount account) {
    // Block cross-isolate worker dials before tearing down storage; reverse
    // the native + Dart deletion mark if the transaction fails so the account
    // stays usable.
    TailscaleManager.shared.markAccountDeleted(account.id);

    late final List<String> affectedIds;
    try {
      SqliteStore.transact(() {
        final affected = Stores.server
            .fetch()
            .where(
              (server) =>
                  server.ssh?.tailscaleAccountId == account.id ||
                  server.monitorHttp?.tailscaleAccountId == account.id,
            )
            .toList();
        affectedIds = [for (final server in affected) server.id];
        for (final server in affected) {
          final cleared = server.copyWith(
            ssh: server.ssh?.tailscaleAccountId == account.id
                ? server.ssh!.copyWith(tailscaleAccountId: () => null)
                : server.ssh,
            monitorHttp: server.monitorHttp?.tailscaleAccountId == account.id
                ? server.monitorHttp!.withTailscaleAccountId(null)
                : server.monitorHttp,
          );
          Stores.server.write(cleared);
          Stores.server.writeLinks(cleared, strict: true);
          Stores.server.synced.stamp(cleared.id);
        }
        Stores.tailscaleAccount.deleteById(account.id, notify: false);
      });
    } catch (_) {
      TailscaleManager.shared.clearAccountDeleted(account.id);
      rethrow;
    }

    final pendingCommitting = ref
        .read(fileTransferProvider.notifier)
        .cancelUsingTailscaleAccount(account.id, account: account);

    Stores.tailscaleAccount.invalidate();
    state = state.copyWith(
      accounts: state.accounts.where((e) => e.id != account.id).toList(),
    );
    unawaited(
      TailscaleManager.shared
          .onAccountDeleted(account, waitFor: pendingCommitting)
          .catchError((Object e, StackTrace s) {
            Loggers.app.warning('tailscale delete cleanup (${account.id})', e, s);
          }),
    );

    if (affectedIds.isNotEmpty) {
      Stores.server.invalidate();
      for (final serverId in affectedIds) {
        TryLimiter.reset(serverId);
      }
      unawaited(
        ref
            .read(serversProvider.notifier)
            .reload(refreshConnections: false)
            .catchError((Object e, StackTrace s) {
              Loggers.app.warning('tailscale reload servers after delete', e, s);
            }),
      );
    }
  }

  int serversUsing(String id) => Stores.tailscaleAccount.serversUsing(id);
}
