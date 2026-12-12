import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/view/page/setting/seq/reorder_proxy_decorator.dart';
import 'package:server_box/view/widget/dist_icon.dart';

final _serverOrderProvider =
    NotifierProvider.autoDispose<_ServerOrderNotifier, List<String>>(
      _ServerOrderNotifier.new,
    );

final class _ServerOrderNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    final order = ref.watch(serversProvider.select((s) => s.serverOrder));
    return List<String>.from(order);
  }

  Future<void> reorder(int oldIndex, int newIndex) async {
    if (newIndex == oldIndex) return;
    final next = List<String>.from(state);
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    state = next;
    await ref.read(serversProvider.notifier).updateServerOrder(next);
  }
}

class ServerListOrderPage extends ConsumerWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  ///
  /// The pane already names what it is showing, in the one bar the page has;
  /// a second one under it would say it twice.
  final bool embedded;

  const ServerListOrderPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: ServerListOrderPage.new,
    path: '/settings/order/server',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Not the bottom: the list takes that as padding of its own, so it can
    // be scrolled through rather than cutting the page short of it.
    final body = SafeArea(bottom: false, child: _buildBody(context, ref));
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.serverOrder)),
      body: body,
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref) {
    final serverState = ref.watch(serversProvider);
    final order = ref.watch(_serverOrderProvider);

    if (order.isEmpty) {
      return Center(child: Text(libL10n.empty));
    }
    return ReorderableListView.builder(
      footer: const SizedBox(height: 77),
      onReorderItem: (oldIndex, newIndex) =>
          ref.read(_serverOrderProvider.notifier).reorder(oldIndex, newIndex),
      padding: context.padBottom(const EdgeInsets.all(8)),
      buildDefaultDragHandles: false,
      itemBuilder: (_, idx) {
        final id = order[idx];
        final spi = serverState.servers[id];
        return _buildItem(idx, id, spi);
      },
      itemCount: order.length,
      proxyDecorator: reorderProxyDecorator,
    );
  }

  Widget _buildItem(int index, String id, Spi? spi) {
    return ReorderableDelayedDragStartListener(
      key: ValueKey('server_item_$id'),
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: _buildCardTile(index, spi).cardx,
      ),
    );
  }

  Widget _buildCardTile(int index, Spi? spi) {
    if (spi == null) {
      return const SizedBox();
    }

    return ListTile(
      title: Text(
        spi.name,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(SpiRouteQuery.displayAddrOf(spi), style: UIs.textGrey),
      // The distribution rather than the name's first letter, which said
      // nothing a row already showing the name did not.
      leading: distIcon(spi.id, size: 22),
      trailing: ReorderableDragStartListener(
        index: index,
        child: const Icon(Icons.drag_handle),
      ),
    );
  }
}
