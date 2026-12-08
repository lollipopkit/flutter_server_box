import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/entity_helpers.dart';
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

  void reload() {
    Stores.tailscaleAccount.dropCache();
    final fresh = _load();
    if (fresh == state) return;
    final prev = state.accounts;
    state = fresh;
    final freshById = {for (final a in fresh.accounts) a.id: a};
    for (final old in prev) {
      final updated = freshById[old.id];
      if (updated == null) {
        unawaited(TailscaleManager.shared.onAccountDeleted(old));
      } else if (!old.sameConnectionConfigAs(updated)) {
        unawaited(_reconcileAndRefresh(old, updated));
      }
    }
  }

  TailscaleAccountState _load() {
    final accounts = Stores.tailscaleAccount.fetch();
    return stateOrNull?.copyWith(accounts: accounts) ??
        TailscaleAccountState(accounts: accounts);
  }

  void add(TailscaleAccount account) {
    state = state.copyWith(
      accounts: entityAdd(Stores.tailscaleAccount, state.accounts, account),
    );
  }

  void update(
    TailscaleAccount old,
    TailscaleAccount fresh, {
    bool reconcile = true,
  }) {
    state = state.copyWith(
      accounts: entityUpdate(
        Stores.tailscaleAccount,
        state.accounts,
        old,
        fresh,
        (e) => e.id,
      ),
    );
    if (reconcile && !old.sameConnectionConfigAs(fresh)) {
      unawaited(_reconcileAndRefresh(old, fresh));
    }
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
      unawaited(ref.read(serverProvider(server.id).notifier).refresh());
    }
  }

  /// Deletes [account], clears `ssh.tailscaleAccountId` and
  /// `monitorHttp.tailscaleAccountId` on affected servers atomically, and
  /// tears down its device-local `tsnet` node and state directory.
  void delete(TailscaleAccount account) {
    final affected = Stores.server
        .fetch()
        .where(
          (server) =>
              server.ssh?.tailscaleAccountId == account.id ||
              server.monitorHttp?.tailscaleAccountId == account.id,
        )
        .toList();

    SqliteStore.transact(() {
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

    Stores.tailscaleAccount.invalidate();
    state = state.copyWith(
      accounts: state.accounts.where((e) => e.id != account.id).toList(),
    );
    unawaited(TailscaleManager.shared.onAccountDeleted(account));

    if (affected.isNotEmpty) {
      Stores.server.invalidate();
      for (final server in affected) {
        TryLimiter.reset(server.id);
      }
      unawaited(
        ref.read(serversProvider.notifier).reload(refreshConnections: false),
      );
    }
  }

  int serversUsing(String id) => Stores.tailscaleAccount.serversUsing(id);
}
