import 'dart:async';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/try_limiter.dart';
import 'package:server_box/data/store/stores.dart';

part 'ssh_proxy.freezed.dart';
part 'ssh_proxy.g.dart';

@freezed
abstract class SshProxyState with _$SshProxyState {
  const factory SshProxyState({
    @Default(<SshProxy>[]) List<SshProxy> proxies,
  }) = _SshProxyState;
}

/// Reusable SSH proxies (SOCKS5 / HTTP CONNECT).
@Riverpod(keepAlive: true)
class SshProxyNotifier extends _$SshProxyNotifier {
  @override
  SshProxyState build() => _load();

  void reload() {
    Stores.sshProxy.dropCache();
    final fresh = _load();
    if (fresh == state) return;
    state = fresh;
  }

  SshProxyState _load() {
    final proxies = Stores.sshProxy.fetch();
    return stateOrNull?.copyWith(proxies: proxies) ??
        SshProxyState(proxies: proxies);
  }

  void add(SshProxy proxy) {
    Stores.sshProxy.put(proxy);
    state = state.copyWith(proxies: [...state.proxies, proxy]);
  }

  void update(SshProxy old, SshProxy fresh) {
    Stores.sshProxy.update(old, fresh);
    state = state.copyWith(
      proxies: [
        for (final item in state.proxies) item.id == old.id ? fresh : item,
      ],
    );
    if (!old.sameTargetAs(fresh)) {
      final affectedIds = Stores.sshProxy.serverIdsUsing(fresh.id);
      for (final serverId in affectedIds) {
        TryLimiter.reset(serverId);
        unawaited(
          ref.read(serverProvider(serverId).notifier).refresh(),
        );
      }
    }
  }

  /// Deletes [proxy] and detaches nodes traversing it atomically via
  /// `SshProxyStore.deleteById`.
  void delete(SshProxy proxy) {
    final affectedIds = Stores.sshProxy.serverIdsUsing(proxy.id);
    Stores.sshProxy.deleteById(proxy.id, notify: false);
    Stores.sshProxy.invalidate();
    state = state.copyWith(
      proxies: state.proxies.where((e) => e.id != proxy.id).toList(),
    );

    if (affectedIds.isNotEmpty) {
      for (final serverId in affectedIds) {
        TryLimiter.reset(serverId);
      }
      unawaited(
        ref.read(serversProvider.notifier).reloadRoutes(),
      );
    }
  }

  int serversUsing(String id) => Stores.sshProxy.serversUsing(id);
}
