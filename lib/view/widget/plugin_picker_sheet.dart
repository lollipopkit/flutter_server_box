import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/widget/plugin_glyph.dart';
import 'package:server_box/view/widget/search_pill.dart';

/// Sort modes supported by [showPluginPickerSheet].
enum PluginPickerSort {
  frequent('frequent', defaultDesc: true),
  installed('installed', defaultDesc: false),
  name('name', defaultDesc: false);

  const PluginPickerSort(this.storageKey, {required this.defaultDesc});

  final String storageKey;
  final bool defaultDesc;

  static PluginPickerSort fromKey(String raw) => switch (raw) {
    'installed' => PluginPickerSort.installed,
    'name' => PluginPickerSort.name,
    _ => PluginPickerSort.frequent,
  };
}

/// Filters [plugins] by [query] (matching title, ID, or description) and sorts
/// them by [sort] and [descending].
List<ffi.PluginInfo> filterAndSortPlugins({
  required List<ffi.PluginInfo> plugins,
  required String query,
  required PluginPickerSort sort,
  required bool descending,
  required Map<String, int> usageCounts,
  required List<String> installOrder,
}) {
  final q = query.trim().toLowerCase();
  final indexed = <(int, ffi.PluginInfo)>[];
  for (var i = 0; i < plugins.length; i++) {
    final p = plugins[i];
    if (q.isEmpty ||
        p.title.toLowerCase().contains(q) ||
        p.id.toLowerCase().contains(q) ||
        (p.description?.toLowerCase().contains(q) ?? false)) {
      indexed.add((i, p));
    }
  }

  final installRank = <String, int>{};
  for (var i = 0; i < installOrder.length; i++) {
    installRank.putIfAbsent(installOrder[i], () => i);
  }
  final fallbackBase = installOrder.length;
  int rankOf(int origIdx, ffi.PluginInfo p) =>
      installRank[p.id] ?? (fallbackBase + origIdx);

  final dir = descending ? -1 : 1;
  indexed.sort((a, b) {
    final (idxA, pa) = a;
    final (idxB, pb) = b;
    switch (sort) {
      case PluginPickerSort.frequent:
        final ua = usageCounts[pa.id] ?? 0;
        final ub = usageCounts[pb.id] ?? 0;
        if (ua != ub) return ua.compareTo(ub) * dir;
        // When usage counts tie (e.g. fresh install where all counts are 0),
        // default descending keeps original install order while toggling to
        // ascending visibly flips the list.
        final tieDir = descending ? 1 : -1;
        final ra = rankOf(idxA, pa).compareTo(rankOf(idxB, pb));
        if (ra != 0) return ra * tieDir;
        return pa.title.toLowerCase().compareTo(pb.title.toLowerCase()) *
            tieDir;
      case PluginPickerSort.installed:
        final cmp = rankOf(idxA, pa).compareTo(rankOf(idxB, pb));
        if (cmp != 0) return cmp * dir;
        return pa.title.toLowerCase().compareTo(pb.title.toLowerCase()) * dir;
      case PluginPickerSort.name:
        final cmp = pa.title.toLowerCase().compareTo(pb.title.toLowerCase());
        if (cmp != 0) return cmp * dir;
        return pa.id.compareTo(pb.id) * dir;
    }
  });

  return [for (final (_, p) in indexed) p];
}

/// Raises a searchable, sortable bottom sheet to pick a runnable plugin.
Future<ffi.PluginInfo?> showPluginPickerSheet(
  BuildContext context, {
  required List<ffi.PluginInfo> plugins,
}) {
  return showResizableSheet<ffi.PluginInfo>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (_) => _PluginPickerSheet(plugins: plugins),
  );
}

class _PluginPickerSheet extends StatefulWidget {
  const _PluginPickerSheet({required this.plugins});

  final List<ffi.PluginInfo> plugins;

  @override
  State<_PluginPickerSheet> createState() => _PluginPickerSheetState();
}

class _PluginPickerSheetState extends State<_PluginPickerSheet> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  late PluginPickerSort _sort;
  late bool _desc;
  late Map<String, int> _usageCounts;
  late List<String> _installOrder;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _sort = PluginPickerSort.frequent;
    _desc = _sort.defaultDesc;
    _usageCounts = const {};
    _installOrder = const [];
    if (getIt.isRegistered<SettingStore>()) {
      try {
        _sort = PluginPickerSort.fromKey(
          Stores.setting.pluginSheetSort.fetch(),
        );
        _desc = Stores.setting.pluginSheetSortDesc.fetch();
        _usageCounts = Stores.setting.pluginUsageCounts.fetch();
        _installOrder = Stores.setting.pluginInstallOrder.fetch();
      } catch (e, s) {
        Loggers.app.warning('Read plugin sheet prefs failed', e, s);
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() => _query = '');
    _searchFocus.requestFocus();
  }

  IconData _sortIcon(PluginPickerSort mode) => switch (mode) {
    PluginPickerSort.frequent => Icons.trending_up_rounded,
    PluginPickerSort.installed => Icons.schedule_rounded,
    PluginPickerSort.name => Icons.sort_by_alpha_rounded,
  };

  String _sortLabel(PluginPickerSort mode) => switch (mode) {
    PluginPickerSort.frequent => l10n.pluginSortFrequent,
    PluginPickerSort.installed => l10n.pluginSortInstalled,
    PluginPickerSort.name => libL10n.name,
  };

  void _selectSort(PluginPickerSort next) {
    final nextDesc = next == _sort ? !_desc : next.defaultDesc;
    setState(() {
      _sort = next;
      _desc = nextDesc;
    });
    if (getIt.isRegistered<SettingStore>()) {
      try {
        Stores.setting.pluginSheetSort.put(next.storageKey);
        Stores.setting.pluginSheetSortDesc.put(nextDesc);
      } catch (e, s) {
        Loggers.app.warning('Persist plugin sheet sort failed', e, s);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = filterAndSortPlugins(
      plugins: widget.plugins,
      query: _query,
      sort: _sort,
      descending: _desc,
      usageCounts: _usageCounts,
      installOrder: _installOrder,
    );
    final countText = _query.trim().isEmpty
        ? '${filtered.length}'
        : '${filtered.length}/${widget.plugins.length}';

    return SheetScaffold(
      contentPadding: EdgeInsets.zero,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              l10n.plugins,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            countText,
            style: UIs.text12Grey.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      header: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: CallbackShortcuts(
                bindings: _query.isNotEmpty
                    ? {
                        const SingleActivator(LogicalKeyboardKey.escape):
                            _clearSearch,
                      }
                    : const {},
                child: SearchPill(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  hint: libL10n.search,
                  onChanged: (v) => setState(() => _query = v),
                  onClear: _clearSearch,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: scheme.surfaceContainer,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: ContextMenuButton(
                key: const ValueKey('plugin_picker_sort_btn'),
                tooltip: libL10n.sort,
                actions: () => [
                  for (final mode in PluginPickerSort.values)
                    ContextMenuAction(
                      icon: _sortIcon(mode),
                      text: _sortLabel(mode),
                      checked: _sort == mode,
                      trailing: _sort == mode
                          ? ContextMenuTrailing(
                              icon: _desc
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                              tooltip: libL10n.sort,
                              onTap: () => _selectSort(mode),
                            )
                          : null,
                      onTap: () => _selectSort(mode),
                    ),
                ],
                child: SizedBox(
                  height: 36,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.swap_vert_rounded,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 5),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: Text(
                            _sortLabel(_sort),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _desc
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                          size: 15,
                          color: scheme.onSurface,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: EmptyMark(
                        icon: Icons.extension_outlined,
                        label: libL10n.empty,
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) {
                      final plugin = filtered[i];
                      return _buildRow(
                        ctx,
                        plugin,
                        _usageCounts[plugin.id] ?? 0,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, ffi.PluginInfo plugin, int uses) {
    final showUses = _sort == PluginPickerSort.frequent && uses > 0;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 17),
      leading: PluginGlyphBadge(
        glyph: plugin.glyph,
        tone: plugin.tone,
        size: 30,
      ),
      title: Text(
        plugin.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showUses) ...[
            Text(
              '$uses',
              style: UIs.text11Grey.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 4),
          ],
          const Icon(Icons.chevron_right_rounded, size: 18),
        ],
      ),
      onTap: () => context.popSheet(plugin),
    );
  }
}
