import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/server.dart';

extension PresentServerX on WidgetRef {
  /// [serverProvider] for [id], or null once that server is gone.
  ///
  /// A terminal outlives its server: the route carries a snapshot, and a tab
  /// restored after the server was deleted — here or by a sync — has nothing
  /// behind it. Asked anyway, the provider's first build throws "not found"
  /// (SERVERBOX-D). Nothing connected is what a missing server has, and
  /// connecting from the snapshot then fails the ordinary way, on screen.
  ServerState? readPresentServer(String id) {
    if (!GetIt.I.isRegistered<ServerStore>()) return null;
    return read(serversProvider).servers[id] == null
        ? null
        : read(serverProvider(id));
  }

  /// Watches [ServerState.effectiveTransport] for [id] when the server is
  /// still registered, or returns null otherwise without throwing.
  ServerTransport? watchPresentEffectiveTransport(String id) {
    if (!GetIt.I.isRegistered<ServerStore>()) return null;
    final present = watch(serversProvider.select((s) => s.servers.containsKey(id)));
    if (!present) return null;
    return watch(serverProvider(id).select((s) => s.effectiveTransport));
  }

  /// Watches [ServerState.transportLabel] for [id] when the server is still
  /// registered, or returns null otherwise without throwing.
  String? watchPresentTransportLabel(String id) {
    if (!GetIt.I.isRegistered<ServerStore>()) return null;
    final present = watch(serversProvider.select((s) => s.servers.containsKey(id)));
    if (!present) return null;
    return watch(serverProvider(id).select((s) => s.transportLabel));
  }
}
