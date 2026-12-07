import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/setting/seq/reorder_proxy_decorator.dart';

final class _VirtualKeyState {
  const _VirtualKeyState({
    required this.order,
    required this.enabled,
    required this.virtualKeyRows,
  });

  final List<VirtualKey> order;
  final Set<VirtualKey> enabled;
  final int virtualKeyRows;

  _VirtualKeyState copyWith({
    List<VirtualKey>? order,
    Set<VirtualKey>? enabled,
    int? virtualKeyRows,
  }) => _VirtualKeyState(
    order: order ?? this.order,
    enabled: enabled ?? this.enabled,
    virtualKeyRows: virtualKeyRows ?? this.virtualKeyRows,
  );
}

final _virtualKeyProvider =
    NotifierProvider.autoDispose<_VirtualKeyNotifier, _VirtualKeyState>(
      _VirtualKeyNotifier.new,
    );

final class _VirtualKeyNotifier extends Notifier<_VirtualKeyState> {
  @override
  _VirtualKeyState build() {
    // Through [SettingStore.virtualKeys], which is where a name this build
    // cannot place is dropped. Read straight out of the store, one such entry —
    // a restore from a newer build — reached `VirtualKey.values[key]` below and
    // threw while the list was building, so the page came up as a red box
    // rather than as a list missing a row.
    final keys = Stores.setting.virtualKeys();
    final disabled = Stores.setting.sshVirtKeysDisabled.fetch();
    final order = List<VirtualKey>.from(keys);
    for (final name in disabled) {
      final key = VirtualKeyX.byName(name);
      if (key == null) continue;
      if (!order.contains(key)) order.add(key);
    }
    // A key absent from both stored lists has never been configured. This is
    // the normal state for every optional key on an older install, and for a
    // key added by a newer build. Keep it available in settings, but disabled,
    // so opening this page does not silently add it to the terminal strip.
    for (final key in VirtualKey.values) {
      if (!order.contains(key)) order.add(key);
    }
    final enabled = keys.where((k) => !disabled.contains(k.name)).toSet();
    return _VirtualKeyState(
      order: order,
      enabled: enabled,
      virtualKeyRows: Stores.setting.virtualKeyRows.fetch(),
    );
  }

  void setVirtualKeyRows(int rows) {
    Stores.setting.virtualKeyRows.put(rows);
    state = state.copyWith(virtualKeyRows: rows);
  }

  void reorder(int oldIndex, int newIndex) {
    if (newIndex == oldIndex) return;
    final nextOrder = List<VirtualKey>.from(state.order);
    final item = nextOrder.removeAt(oldIndex);
    nextOrder.insert(newIndex, item);
    state = state.copyWith(order: nextOrder);
    _save(nextOrder, state.enabled);
  }

  void toggleEnabled(VirtualKey key) {
    final nextEnabled = Set<VirtualKey>.from(state.enabled);
    if (!nextEnabled.remove(key)) nextEnabled.add(key);
    state = state.copyWith(enabled: nextEnabled);
    _save(state.order, nextEnabled);
  }

  void _save(List<VirtualKey> order, Set<VirtualKey> enabled) {
    Stores.setting.sshVirtKeys.put(order.map((e) => e.name).toList());
    final disabledList = order
        .where((k) => !enabled.contains(k))
        .map((e) => e.name)
        .toList();
    Stores.setting.sshVirtKeysDisabled.put(disabledList);
  }
}

class SSHVirtualKeySettingPage extends ConsumerWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  ///
  /// The pane already names what it is showing, in the one bar the page has;
  /// a second one under it would say it twice.
  final bool embedded;

  const SSHVirtualKeySettingPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: SSHVirtualKeySettingPage.new,
    path: '/settings/ssh_virt_key',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vk = ref.watch(_virtualKeyProvider);
    // Not the bottom: the list takes that as padding of its own, so it can
    // be scrolled through rather than cutting the page short of it.
    final body = SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(7),
            child: _buildVirtKeyRows(context, ref, vk).cardx,
          ),
          Expanded(child: _buildBody(context, ref, vk)),
        ],
      ),
    );
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.editVirtKeys)),
      body: body,
    );
  }

  /// How many rows of keys the terminal shows at once.
  ///
  /// The switch this replaced said "one row, scrolled sideways", which was the
  /// only alternative to all of them. What anyone actually wants is a strip a
  /// chosen number of rows tall, and the keys that do not fit within reach —
  /// which is what a page swiped sideways is.
  Widget _buildVirtKeyRows(
    BuildContext context,
    WidgetRef ref,
    _VirtualKeyState vk,
  ) {
    final rows = (vk.enabled.length / kVirtKeysPerRow).ceil();
    // What the terminal will actually do with the stored number, which is not
    // always the number: a count at or above the rows there are shows all of
    // them, the same as 0. The store keeps what was asked for, so turning keys
    // back on restores it, but the row has to say what is in force rather than
    // what would be if there were more keys.
    final stored = vk.virtualKeyRows;
    final effective = stored >= rows ? 0 : stored;
    return ListTile(
      title: Text(l10n.virtKeyRows),
      subtitle: Text(l10n.virtKeyRowsTip, style: UIs.textGrey),
      // Nothing to page while every row already fits. The row stays rather
      // than going away, so it does not appear and disappear as keys are
      // turned on and off in the list under it.
      enabled: rows > 1,
      trailing: Text(
        effective <= 0 ? libL10n.all : '$effective',
        style: UIs.text15,
      ),
      onTap: () => _pickVirtKeyRows(context, ref, rows, effective),
    );
  }

  Future<void> _pickVirtKeyRows(
    BuildContext context,
    WidgetRef ref,
    int rows,
    int current,
  ) async {
    // 0 is "all of them", and so is the row count itself — offering both would
    // be two entries doing one thing.
    final picked = await context.showPickSingleSheet<int>(
      title: l10n.virtKeyRows,
      items: [0, for (var i = 1; i < rows; i++) i],
      // The effective value, so the dialog opens on the entry the row above
      // shows. A stored count no longer in the list would open it on nothing.
      initial: current,
      display: (value) => value <= 0 ? libL10n.all : '$value',
    );
    if (picked == null || !context.mounted) return;
    ref.read(_virtualKeyProvider.notifier).setVirtualKeyRows(picked);
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    _VirtualKeyState vk,
  ) {
    return ReorderableListView.builder(
      key: const PageStorageKey('virt_key'),
      padding: context.padBottom(const EdgeInsets.all(7)),
      buildDefaultDragHandles: false,
      itemCount: vk.order.length,
      proxyDecorator: reorderProxyDecorator,
      itemBuilder: (_, idx) => _buildListItem(ref, vk.order[idx], idx, vk),
      onReorderItem: (oldIndex, newIndex) =>
          ref.read(_virtualKeyProvider.notifier).reorder(oldIndex, newIndex),
    );
  }

  Widget _buildListItem(
    WidgetRef ref,
    VirtualKey item,
    int idx,
    _VirtualKeyState vk,
  ) {
    final help = item.help;
    final isEnabled = vk.enabled.contains(item);
    return ReorderableDelayedDragStartListener(
      key: ValueKey(item),
      index: idx,
      child: CardX(
        child: ListTile(
          title: _buildTitle(item, isEnabled),
          subtitle: help == null ? null : Text(help, style: UIs.textGrey),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCheckBox(ref, item, isEnabled),
              if (!isDesktop) ...[
                const SizedBox(width: 7),
                ReorderableDragStartListener(
                  index: idx,
                  child: const Icon(Icons.drag_handle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTitle(VirtualKey key, bool isEnabled) {
    final text = key.icon == null
        ? Text(key.text)
        : Row(
            children: [
              Text(key.text),
              const SizedBox(width: 10),
              Icon(key.icon),
            ],
          );
    return IgnorePointer(
      child: Opacity(opacity: isEnabled ? 1.0 : 0.5, child: text),
    );
  }

  Widget _buildCheckBox(WidgetRef ref, VirtualKey key, bool isEnabled) {
    return Checkbox(
      value: isEnabled,
      onChanged: (_) =>
          ref.read(_virtualKeyProvider.notifier).toggleEnabled(key),
    );
  }
}
