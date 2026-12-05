import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/entity_helpers.dart';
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
    state = state.copyWith(
      proxies: entityAdd(Stores.sshProxy, state.proxies, proxy),
    );
  }

  void update(SshProxy old, SshProxy fresh) {
    state = state.copyWith(
      proxies: entityUpdate(
        Stores.sshProxy,
        state.proxies,
        old,
        fresh,
        (e) => e.id,
      ),
    );
    if (!old.sameTargetAs(fresh)) {
      final affected = Stores.server
          .fetch()
          .where((server) => server.ssh?.proxyId == fresh.id)
          .toList();
      for (final server in affected) {
        TryLimiter.reset(server.id);
        unawaited(
          ref.read(serverProvider(server.id).notifier).refresh(),
        );
      }
    }
  }

  /// Deletes [proxy] and clears `ssh.proxyId` on affected servers atomically so
  /// their sync stamps advance and [ServerStore]'s cache never holds a
  /// dangling foreign key.
  void delete(SshProxy proxy) {
    final affected = Stores.server
        .fetch()
        .where((server) => server.ssh?.proxyId == proxy.id)
        .toList();

    SqliteStore.transact(() {
      for (final server in affected) {
        final cleared = server.copyWith(
          ssh: server.ssh?.copyWith(proxyId: () => null),
        );
        Stores.server.write(cleared);
        Stores.server.writeLinks(cleared, strict: true);
        Stores.server.synced.stamp(cleared.id);
      }
      Stores.sshProxy.deleteById(proxy.id, notify: false);
    });

    Stores.sshProxy.invalidate();
    state = state.copyWith(
      proxies: state.proxies.where((e) => e.id != proxy.id).toList(),
    );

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

  int serversUsing(String id) => Stores.sshProxy.serversUsing(id);
}
