import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/home_tab.dart';
import 'package:server_box/view/page/setting/seq/reorder_proxy_decorator.dart';

List<AppTab> availableHomeTabs(Iterable<AppTab> selectedTabs) {
  final selected = selectedTabs.toSet();
  return AppTab.values
      .where((tab) => !selected.contains(tab))
      .toList(growable: false);
}

/// Where a drag leaves the two halves of the list, or null when it moves
/// nothing.
///
/// [oldIndex] and [newIndex] address the joined list — enabled, the separator,
/// then disabled — which is what the reorderable is built from, so crossing the
/// separator and moving within one half are the same arithmetic. Whether the
/// result is allowed is the caller's to say.
({List<AppTab> enabled, List<AppTab> disabled})? reorderHomeTabs({
  required List<AppTab> enabled,
  required List<AppTab> disabled,
  required int oldIndex,
  required int newIndex,
}) {
  if (oldIndex == newIndex) return null;
  final items = <AppTab?>[...enabled, null, ...disabled];
  // The separator is not draggable, so this is a reorder of something else's
  // making.
  if (items[oldIndex] == null) return null;

  items.insert(newIndex, items.removeAt(oldIndex));
  final split = items.indexOf(null);
  return (
    enabled: items.take(split).whereType<AppTab>().toList(),
    disabled: items.skip(split + 1).whereType<AppTab>().toList(),
  );
}

final class _HomeTabsState {
  const _HomeTabsState({required this.enabled, required this.disabled});

  /// The tabs the home page shows, in the order it shows them.
  final List<AppTab> enabled;

  /// The rest, kept as a list rather than derived on every build so that a tab
  /// dragged out stays where it was dropped instead of jumping to wherever the
  /// enum happens to put it.
  final List<AppTab> disabled;

  /// The list as the reorderable sees it: enabled, the separator, disabled.
  List<AppTab?> get items => [...enabled, null, ...disabled];
}

final _homeTabsProvider =
    NotifierProvider.autoDispose<_HomeTabsNotifier, _HomeTabsState>(
      _HomeTabsNotifier.new,
    );

final class _HomeTabsNotifier extends Notifier<_HomeTabsState> {
  @override
  _HomeTabsState build() {
    final enabled = List<AppTab>.from(Stores.setting.homeTabs.fetch());
    final disabled = List<AppTab>.from(availableHomeTabs(enabled));
    return _HomeTabsState(enabled: enabled, disabled: disabled);
  }

  bool reorder(int oldIndex, int newIndex) {
    final next = reorderHomeTabs(
      enabled: state.enabled,
      disabled: state.disabled,
      oldIndex: oldIndex,
      newIndex: newIndex,
    );
    if (next == null) return true;
    // Nothing else to fall back to: the server tab is what the app opens on.
    if (!next.enabled.contains(AppTab.server)) return false;

    state = _HomeTabsState(enabled: next.enabled, disabled: next.disabled);
    Stores.setting.homeTabs.put(next.enabled);
    return true;
  }
}

class HomeTabsConfigPage extends ConsumerWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  ///
  /// The pane already names what it is showing, in the one bar the page has;
  /// a second one under it would say it twice.
  final bool embedded;

  const HomeTabsConfigPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: HomeTabsConfigPage.new,
    path: '/settings/home-tabs',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabsState = ref.watch(_homeTabsProvider);
    // Not the bottom: the list takes that as padding of its own, so it can be
    // scrolled through rather than cutting the page short of it.
    final body = SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: CardX(
              child: ListTile(
                leading: const Icon(Icons.looks_two_outlined),
                title: Text(l10n.serverTabConnBadge),
                subtitle: Text(l10n.serverTabConnBadgeTip, style: UIs.textGrey),
                trailing: StoreSwitch(prop: Stores.setting.serverTabConnBadge),
              ),
            ),
          ),
          // Only where there is a column for the rail to stand in.
          ValueListenableBuilder(
            valueListenable: WindowControls.verticalBar,
            builder: (_, bar, _) => bar == null
                ? UIs.placeholder
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: CardX(child: _buildHandedness(context)),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 13, 17, 7),
            child: Text(l10n.homeTabsCustomizeDesc, style: UIs.textGrey),
          ),
          Expanded(child: _buildList(context, ref, tabsState)),
        ],
      ),
    );
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.homeTabs)),
      body: body,
    );
  }

  Widget _buildHandedness(BuildContext context) {
    final prop = Stores.setting.rightHanded;
    return prop.listenable().listenVal(
      (right) => ListTile(
        leading: const Icon(Icons.back_hand_outlined),
        title: Text(l10n.handedness),
        subtitle: Text(l10n.handednessTip, style: UIs.textGrey),
        trailing: Text(right ? l10n.handednessRight : l10n.handednessLeft),
        onTap: () => showRowsSheet<void>(
          context,
          rows: (ctx) => [
            for (final choice in [false, true])
              SheetChoiceTile(
                title: choice ? l10n.handednessRight : l10n.handednessLeft,
                selected: choice == right,
                onTap: () {
                  Navigator.of(ctx).pop();
                  prop.put(choice);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// One list rather than two, with [_buildSeparator] standing between the two
  /// halves of it. Enabling a tab is then the same gesture as ordering one —
  /// dragging it across that line — and there is nothing left to save.
  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    _HomeTabsState tabsState,
  ) {
    final items = tabsState.items;
    return ReorderableListView.builder(
      key: const PageStorageKey('home_tabs'),
      padding: context.padBottom(const EdgeInsets.symmetric(horizontal: 7)),
      buildDefaultDragHandles: false,
      proxyDecorator: reorderProxyDecorator,
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final tab = items[idx];
        // The separator itself, which is not draggable: it is where the list
        // is cut, so it has to keep its meaning while something moves past it.
        if (tab == null) return _buildSeparator();
        return _buildTabItem(tab, idx, idx < tabsState.enabled.length);
      },
      onReorderItem: (oldIndex, newIndex) {
        if (!ref.read(_homeTabsProvider.notifier).reorder(oldIndex, newIndex)) {
          Toast.show(l10n.serverTabRequired);
        }
      },
    );
  }

  Widget _buildSeparator() {
    return Padding(
      key: const ValueKey('separator'),
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Text(l10n.availableTabs, style: UIs.textGrey),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  Widget _buildTabItem(AppTab tab, int idx, bool enabled) {
    return ReorderableDelayedDragStartListener(
      key: ValueKey(tab.name),
      index: idx,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.5,
        child: CardX(
          child: ListTile(
            leading: tab.icon,
            title: tab.listTitle,
            trailing: ReorderableDragStartListener(
              index: idx,
              child: const Icon(Icons.drag_handle),
            ),
          ),
        ),
      ),
    );
  }
}
