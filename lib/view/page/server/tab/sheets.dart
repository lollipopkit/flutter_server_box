part of 'tab.dart';

extension _Sheets on _ServerPageState {
  Future<void> _showDensitySheet(List<StatusCardItem> items) async {
    final stored = ServerDensityPref.of(_tag.value);
    await showRowsSheet<void>(
      context,
      rows: (ctx) => [
        for (final density in ServerListDensity.values)
          SheetChoiceTile(
            icon: density.icon,
            title: density.label,
            // What `auto` means right now, said where the choice is made: the
            // control otherwise gives no clue which of the three it picked.
            selected: density == stored,
            onTap: () {
              Navigator.of(ctx).pop();
              _setDensity(density);
            },
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(17, 7, 17, 27),
          child: Text(
            '${libL10n.auto} · ${items.length} → '
            '${_resolvedDensity(ServerListDensity.auto, items).label}',
            style: UIs.text11Grey,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  /// How to order the list.
  Future<void> _showSortSheet() => showRowsSheet<void>(
    context,
    rows: (ctx) => serverSortRows(ctx, _tag.value, _sortVersion.notify),
  );

  /// Opens the live tag & category filter sheet with a direct entry to Manage tags.
  Future<void> _showTagSheet({bool includeKinds = true}) => showManagedTagSheet(
    context,
    scope: TagScope.server,
    current: _tag.value,
    kinds: includeKinds ? _kinds : null,
    showGroupByTag: includeKinds,
    onPick: (tag) => _tag.value = tag,
    emptyTip: l10n.tagsEmptyTip,
  );

  /// Every machine, for picking one without going back to the grid.
  ///
  /// The column beside an open card is this same list, where there is room
  /// for one; this is for where there is not, and for a list long enough to
  /// want something to type into and the tags to group by.
  Future<void> _showItemSheet(
    List<StatusCardItem> filtered,
    StatusCardItem openItem,
  ) async {
    final hasNonServer = filtered.any((i) => i is! ServerCardItem);
    if (!hasNonServer && openItem is ServerCardItem) {
      final picked = await showServerSwitcher(
        context,
        ids: [for (final i in filtered) i.id],
        current: openItem.id,
      );
      if (picked == null || !mounted) return;
      final item = filtered.firstWhereOrNull((i) => i.id == picked);
      if (item != null) _openDetail(item);
      return;
    }

    final picked = await showRowsSheet<StatusCardItem>(
      context,
      rows: (ctx) => [
        for (final item in filtered)
          SheetChoiceTile(
            icon: switch (item) {
              ServerCardItem() => BoxIcons.bx_server,
              BmcCardItem() => Icons.developer_board,
              UptimerCardItem(:final monitor) => uptimerTypeIcon(monitor.type),
            },
            title: item.name,
            subtitle: item.displayAddr,
            selected: item.cardKey == openItem.cardKey,
            onTap: () => Navigator.of(ctx).pop(item),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    _openDetail(picked);
  }
}
