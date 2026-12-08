import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/server_sort.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/provider/server/sort.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/dist_icon.dart';
import 'package:server_box/view/widget/server_sort_rows.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

/// Which servers a picker offers, asked with the picker's own [ref] so an
/// answer read from a server's state follows it while the sheet is up.
typedef ServerFilter = bool Function(WidgetRef ref, Spi spi);

/// A row ahead of the servers that answers [value] rather than a server:
/// this device, every server.
final class ServerPickerExtra<T> {
  const ServerPickerExtra({
    required this.icon,
    required this.title,
    required this.value,
    this.selected = false,
  });

  final IconData icon;
  final String title;
  final T value;
  final bool selected;
}

/// What [pickServerOr] answers: a server, or one of its extra rows.
sealed class ServerPick<T> {
  const ServerPick();
}

final class PickedServer<T> extends ServerPick<T> {
  const PickedServer(this.spi);
  final Spi spi;
}

final class PickedExtra<T> extends ServerPick<T> {
  const PickedExtra(this.value);
  final T value;
}

/// Asks which server, in a sheet.
///
/// One implementation because a picker over this list is not a small thing:
/// somebody with thirty servers needs to search, somebody who groups by tag
/// needs the tags, and the order has to be the one they arranged rather than
/// whatever a caller happened to iterate. Every one of those was missing from
/// the first hand-rolled dropdown, and each would have been missing again from
/// the next one.
///
/// Returns the chosen server, or null if the sheet was dismissed.
///
/// [where] narrows the servers offered; the order stays the user's.
/// [trailingOf] marks a row with something only the caller knows — a benchmark
/// in flight, a transfer in progress. The tick for [selectedId] is drawn
/// regardless.
Future<Spi?> pickServer(
  BuildContext context, {
  String? title,
  ServerFilter? where,
  String? selectedId,
  Widget? Function(Spi spi)? trailingOf,
}) async {
  final pick = await pickServerOr<Never>(
    context,
    title: title,
    where: where,
    selectedId: selectedId,
    trailingOf: trailingOf,
  );
  return switch (pick) {
    PickedServer(:final spi) => spi,
    _ => null,
  };
}

/// [pickServer] with [extras] listed ahead of the servers.
///
/// Null only when dismissed.
Future<ServerPick<T>?> pickServerOr<T>(
  BuildContext context, {
  String? title,
  ServerFilter? where,
  String? selectedId,
  Widget? Function(Spi spi)? trailingOf,
  List<ServerPickerExtra<T>> extras = const [],
}) {
  // The list is as long as the user's server list, and there is a search
  // field in it — so it can take the window.
  return showResizableSheet<ServerPick<T>>(
    context,
    builder: (_) => _ServerPickerSheet(
      title: title,
      where: where,
      trailingOf: trailingOf,
      single: _Single(
        selectedId: selectedId,
        answerOf: PickedServer<T>.new,
        extras: [
          for (final e in extras)
            (
              icon: e.icon,
              title: e.title,
              selected: e.selected,
              answer: PickedExtra<T>(e.value),
            ),
        ],
      ),
    ),
  );
}

/// Asks which servers, ticked in a sheet and confirmed by OK.
///
/// Null when dismissed; a list, possibly empty, once confirmed. Without
/// [clearable] the last ticked server cannot be unticked. Ids in [initial]
/// that [where] does not offer are left out of the answer.
Future<List<Spi>?> pickServers(
  BuildContext context, {
  String? title,
  ServerFilter? where,
  Iterable<String> initial = const [],
  bool clearable = false,
  List<Widget> actions = const [],
}) {
  return showResizableSheet<List<Spi>>(
    context,
    builder: (_) => _ServerPickerSheet(
      title: title,
      where: where,
      multi: _Multi(
        initial: initial.toSet(),
        clearable: clearable,
        actions: actions,
      ),
    ),
  );
}

typedef _ExtraRow = ({
  IconData icon,
  String title,
  bool selected,
  Object answer,
});

final class _Single {
  const _Single({
    required this.selectedId,
    required this.answerOf,
    required this.extras,
  });

  final String? selectedId;
  final Object Function(Spi spi) answerOf;
  final List<_ExtraRow> extras;
}

final class _Multi {
  const _Multi({
    required this.initial,
    required this.clearable,
    required this.actions,
  });

  final Set<String> initial;
  final bool clearable;
  final List<Widget> actions;
}

class _ServerPickerSheet extends ConsumerStatefulWidget {
  const _ServerPickerSheet({
    this.title,
    this.where,
    this.trailingOf,
    this.single,
    this.multi,
  }) : assert((single == null) != (multi == null));

  final String? title;
  final ServerFilter? where;
  final Widget? Function(Spi spi)? trailingOf;
  final _Single? single;
  final _Multi? multi;

  @override
  ConsumerState<_ServerPickerSheet> createState() => _ServerPickerSheetState();
}

final class _ServerPickerState {
  const _ServerPickerState({
    this.needle = '',
    this.tag = TagSwitcher.kDefaultTag,
    this.onlySelected = false,
    this.chosen = const <String>{},
    this.sortRevision = 0,
  });

  final String needle;
  final String tag;
  final bool onlySelected;
  final Set<String> chosen;
  final int sortRevision;

  _ServerPickerState copyWith({
    String? needle,
    String? tag,
    bool? onlySelected,
    Set<String>? chosen,
    int? sortRevision,
  }) {
    return _ServerPickerState(
      needle: needle ?? this.needle,
      tag: tag ?? this.tag,
      onlySelected: onlySelected ?? this.onlySelected,
      chosen: chosen ?? this.chosen,
      sortRevision: sortRevision ?? this.sortRevision,
    );
  }
}

final _serverPickerProvider = NotifierProvider.autoDispose
    .family<_ServerPickerNotifier, _ServerPickerState, (Object, Set<String>)>(
      _ServerPickerNotifier.new,
    );

final class _ServerPickerNotifier extends Notifier<_ServerPickerState> {
  _ServerPickerNotifier(this._arg);

  final (Object, Set<String>) _arg;

  @override
  _ServerPickerState build() {
    ref.listen(tagRegistryProvider(TagScope.server), (prev, next) {
      final rename = next.lastRename;
      if (rename != null &&
          rename != prev?.lastRename &&
          state.tag == rename.from) {
        final resolved = next.isEnabled(rename.to)
            ? rename.to
            : TagSwitcher.kDefaultTag;
        if (resolved != state.tag) {
          state = state.copyWith(tag: resolved);
        }
      }
    });
    return _ServerPickerState(chosen: Set<String>.unmodifiable(_arg.$2));
  }

  void setNeedle(String value) {
    if (state.needle == value) return;
    state = state.copyWith(needle: value);
  }

  void setTag(String value) {
    if (state.tag == value) return;
    state = state.copyWith(tag: value);
  }

  void setOnlySelected(bool value) {
    if (state.onlySelected == value) return;
    state = state.copyWith(onlySelected: value);
  }

  void toggleOnlySelected() {
    state = state.copyWith(onlySelected: !state.onlySelected);
  }

  void toggleChosen(String id) {
    final next = {...state.chosen};
    if (!next.remove(id)) next.add(id);
    state = state.copyWith(chosen: Set<String>.unmodifiable(next));
  }

  void toggleVisible({
    required List<Spi> shown,
    required List<Spi> all,
    required bool allShownSelected,
    required bool clearable,
  }) {
    final next = {...state.chosen};
    if (allShownSelected) {
      final offeredIds = {for (final s in all) s.id};
      for (final spi in shown) {
        final remaining = next.where(offeredIds.contains).length;
        if (!clearable && remaining <= 1) break;
        next.remove(spi.id);
      }
    } else {
      for (final spi in shown) {
        next.add(spi.id);
      }
    }
    state = state.copyWith(chosen: Set<String>.unmodifiable(next));
  }

  void resetFilters() {
    state = state.copyWith(
      needle: '',
      tag: TagSwitcher.kDefaultTag,
      onlySelected: false,
    );
  }

  void bumpSort() {
    state = state.copyWith(sortRevision: state.sortRevision + 1);
  }
}

class _ServerPickerSheetState extends ConsumerState<_ServerPickerSheet> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  late final _stateKey = (Object(), widget.multi?.initial ?? const <String>{});

  /// The servers offered, in order, as of the last build.
  var _all = const <Spi>[];

  _ServerPickerNotifier get _notifier =>
      ref.read(_serverPickerProvider(_stateKey).notifier);

  _ServerPickerState get _ui => ref.read(_serverPickerProvider(_stateKey));

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_serverPickerProvider(_stateKey));
    final order = ref.watch(serversProvider.select((s) => s.serverOrder));
    final byId = {for (final spi in Stores.server.fetch()) spi.id: spi};
    final registry = ref.watch(tagRegistryProvider(TagScope.server));
    final where = widget.where;

    final offered = <Spi>[
      for (final id in order)
        if (byId[id] case final spi? when where == null || where(ref, spi))
          spi,
    ];

    final tagCounts = <String, int>{};
    var ungroupedCount = 0;
    for (final spi in offered) {
      final itemTags = spi.tags;
      if (itemTags == null || itemTags.isEmpty) {
        ungroupedCount++;
      } else {
        for (final t in itemTags.toSet()) {
          tagCounts[t] = (tagCounts[t] ?? 0) + 1;
        }
      }
    }

    final tags = <String>[
      for (final t in registry.enabledNames)
        if (tagCounts.containsKey(t)) t,
      for (final t in tagCounts.keys)
        if (registry.isEnabled(t) && !registry.enabledNames.contains(t)) t,
    ];
    final showUngrouped =
        registry.hasUngroupedFilter &&
        ungroupedCount > 0 &&
        (tags.isNotEmpty || ungroupedCount < offered.length);

    final activeTag = switch (ui.tag) {
      final t when isAllTagFilter(t) => t,
      final t when isUngroupedTagFilter(t) =>
        showUngrouped ? t : TagSwitcher.kDefaultTag,
      final t when tags.contains(t) => t,
      _ => TagSwitcher.kDefaultTag,
    };
    if (activeTag != ui.tag) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.setTag(activeTag);
      });
    }

    // The arrangement the user made, viewed however their sort setting says —
    // the same call the server tab makes, so the two lists never disagree.
    // Per tag, as there: the order under a tag is the one the tab shows
    // under it.
    final sort = ServerSortOrder.of(activeTag);
    // Watched for an order that reads a machine's state, as the tab does: a
    // reading that changes while this is open moves the row.
    final offeredIds = [for (final spi in offered) spi.id];
    final sorted = sort.apply(
      offeredIds,
      byId,
      (id) => sort.field.readsStatus
          ? ref.watch(serverProvider(id))
          : ref.read(serverProvider(id)),
    );

    _all = [for (final id in sorted) ?byId[id]];

    final selectedCount = widget.multi == null
        ? 0
        : _all.where((s) => ui.chosen.contains(s.id)).length;
    final effectiveOnlySelected = ui.onlySelected && selectedCount > 0;
    if (ui.onlySelected && selectedCount == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifier.setOnlySelected(false);
      });
    }

    final shown = [
      for (final spi in _all)
        if ((!effectiveOnlySelected || ui.chosen.contains(spi.id)) &&
            matchesTagFilter(activeTag, spi.tags) &&
            _matchesNeedle(spi, ui.needle))
          spi,
    ];
    // Rows with fixed names: under a filter they would read as results.
    final extras = ui.needle.isEmpty && isAllTagFilter(activeTag)
        ? widget.single?.extras ?? const <_ExtraRow>[]
        : const <_ExtraRow>[];
    final hasFilter =
        ui.needle.isNotEmpty ||
        !isAllTagFilter(activeTag) ||
        effectiveOnlySelected;

    return SheetScaffold(
      title: switch (widget.title) {
        final title? => Text(title),
        null => null,
      },
      contentPadding: EdgeInsets.zero,
      headerPadding: EdgeInsets.zero,
      header: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSearch(activeTag, sort),
          if (tags.isNotEmpty || showUngrouped)
            _buildTagStrip(
              tags: tags,
              tagCounts: tagCounts,
              activeTag: activeTag,
              totalCount: _all.length,
              ungroupedCount: showUngrouped ? ungroupedCount : 0,
            ),
          _hairline(),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: shown.isEmpty && extras.isEmpty
                ? _buildEmpty(hasFilter)
                : _buildList(extras, shown, registry, ui),
          ),
          if (widget.multi case final multi?)
            _buildMultiFooter(
              multi: multi,
              shown: shown,
              chosen: ui.chosen,
              selectedCount: selectedCount,
              onlySelected: effectiveOnlySelected,
            ),
        ],
      ),
    );
  }

  /// Name, tags and address, because a server is remembered by whichever of
  /// them the person happens to hold on to.
  bool _matchesNeedle(Spi spi, String needle) {
    if (needle.isEmpty) return true;
    if (spi.name.toLowerCase().contains(needle)) return true;
    if (spi.id.toLowerCase().contains(needle)) return true;
    if (spi.tags?.any(
          (t) =>
              t.toLowerCase().contains(needle) ||
              '#${t.toLowerCase()}'.contains(needle),
        ) ??
        false) {
      return true;
    }
    return _addrOf(spi).toLowerCase().contains(needle);
  }

  /// This device has no address of its own; one parked in its settings is
  /// another machine's.
  static String _addrOf(Spi spi) {
    if (spi.local) return 'localhost';
    final ssh = spi.ssh;
    if (ssh != null) {
      return (ssh.hasTailcat || ssh.ip.trim().isEmpty)
          ? SshCredential.tailcatDisplayHost
          : ssh.ip;
    }
    return spi.monitor?.addr ?? '';
  }
}

extension _Actions on _ServerPickerSheetState {
  bool _isSelected(Spi spi, Set<String> chosen) => switch (widget.multi) {
    null => spi.id == widget.single?.selectedId,
    _ => chosen.contains(spi.id),
  };

  void _onTap(Spi spi) {
    if (widget.single case final single?) {
      context.popSheet(single.answerOf(spi));
      return;
    }
    final chosen = _ui.chosen;
    final on = chosen.contains(spi.id);
    final last = _all.where((s) => chosen.contains(s.id)).length == 1;
    if (on && last && !widget.multi!.clearable) return;
    _notifier.toggleChosen(spi.id);
  }

  void _toggleVisible(List<Spi> shown, bool allShownSelected) {
    final multi = widget.multi;
    if (multi == null || shown.isEmpty) return;
    _notifier.toggleVisible(
      shown: shown,
      all: _all,
      allShownSelected: allShownSelected,
      clearable: multi.clearable,
    );
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _notifier.setNeedle('');
    _searchFocus.requestFocus();
  }

  void _resetFilters() {
    _searchCtrl.clear();
    _notifier.resetFilters();
  }

  void _confirm() {
    final chosen = _ui.chosen;
    context.popSheet([
      for (final spi in _all)
        if (chosen.contains(spi.id)) spi,
    ]);
  }
}

extension _Widgets on _ServerPickerSheetState {
  Widget _hairline() => Divider(
    height: Hairline.thickness,
    thickness: Hairline.thickness,
    color: Hairline.color(context),
  );

  Widget _buildSearch(String activeTag, ServerSortOrder sort) {
    final scheme = Theme.of(context).colorScheme;
    final customSort = sort.field != ServerSortField.manual;
    final hasInput = _searchCtrl.text.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: CallbackShortcuts(
              bindings: hasInput
                  ? {
                      const SingleActivator(LogicalKeyboardKey.escape):
                          _clearSearch,
                    }
                  : const {},
              child: Container(
                constraints: const BoxConstraints(minHeight: 42),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Hairline.color(context)),
                ),
                padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Input(
                        controller: _searchCtrl,
                        node: _searchFocus,
                        hint: libL10n.search,
                        icon: Icons.search,
                        suggestion: false,
                        noWrap: true,
                        onChanged: (v) =>
                            _notifier.setNeedle(v.trim().toLowerCase()),
                      ),
                    ),
                    if (hasInput)
                      Btn.icon(
                        icon: const Icon(Icons.close, size: 16),
                        text: libL10n.clear,
                        padding: const EdgeInsets.all(6),
                        onTap: _clearSearch,
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Btn.icon(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  sort.icon,
                  size: 19,
                  color: customSort ? scheme.primary : null,
                ),
                if (customSort)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            text: libL10n.sort,
            onTap: () => _showSort(activeTag),
          ),
        ],
      ),
    );
  }

  Widget _buildTagStrip({
    required List<String> tags,
    required Map<String, int> tagCounts,
    required String activeTag,
    required int totalCount,
    required int ungroupedCount,
  }) {
    return Padding(
      key: const ValueKey('server-picker-tag-strip'),
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 7,
            children: [
              TagOptionChip(
                key: const ValueKey('server-picker-tag-all'),
                label: libL10n.all,
                leadingIcon: MingCute.hashtag_line,
                showHashPrefix: false,
                selected: isAllTagFilter(activeTag),
                count: totalCount,
                showZeroCount: true,
                onTap: () => _notifier.setTag(TagSwitcher.kDefaultTag),
              ),
              for (final tag in tags)
                TagOptionChip(
                  key: ValueKey('server-picker-tag-$tag'),
                  label: tag,
                  selected: tag == activeTag,
                  count: tagCounts[tag] ?? 0,
                  onTap: () => _notifier.setTag(tag),
                ),
              if (ungroupedCount > 0)
                TagOptionChip(
                  key: const ValueKey('server-picker-tag-ungrouped'),
                  label: l10n.ungrouped,
                  leadingIcon: Icons.label_off_outlined,
                  showHashPrefix: false,
                  selected: isUngroupedTagFilter(activeTag),
                  count: ungroupedCount,
                  onTap: () => _notifier.setTag(kUngroupedTag),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The server tab's own setting: one answer for both lists.
  Future<void> _showSort(String activeTag) => showRowsSheet<void>(
    context,
    title: libL10n.sort,
    rows: (ctx) => serverSortRows(ctx, activeTag, () {
      if (mounted) _notifier.bumpSort();
    }),
  );

  Widget _buildEmpty(bool hasFilter) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 36,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            UIs.height7,
            Text(libL10n.empty, style: UIs.textGrey),
            if (hasFilter) ...[
              UIs.height7,
              Btn.text(text: libL10n.reset, onTap: _resetFilters),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildList(
    List<_ExtraRow> extras,
    List<Spi> shown,
    TagRegistryState registry,
    _ServerPickerState ui,
  ) {
    final divided = extras.isNotEmpty && shown.isNotEmpty;
    final lead = extras.length + (divided ? 1 : 0);
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      itemCount: lead + shown.length,
      itemBuilder: (_, i) {
        if (i < extras.length) return _buildExtra(extras[i]);
        if (i < lead) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: _hairline(),
          );
        }
        return _buildTile(shown[i - lead], registry, ui.chosen);
      },
    );
  }

  Widget _buildExtra(_ExtraRow extra) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selectedTileColor: scheme.secondaryContainer.withValues(alpha: 0.42),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
      leading: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: extra.selected
              ? scheme.secondaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Icon(
          extra.icon,
          size: 17,
          color: extra.selected
              ? scheme.onSecondaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        extra.title,
        style: extra.selected ? UIs.text15Bold : UIs.text15,
      ),
      selected: extra.selected,
      trailing: extra.selected ? _tick() : null,
      onTap: () => context.popSheet(extra.answer),
    );
  }

  Widget _buildTile(Spi spi, TagRegistryState registry, Set<String> chosen) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _isSelected(spi, chosen);
    final trailing = widget.trailingOf?.call(spi);
    // Null rather than an empty box when marks are off — see [distIcon]: a
    // zero-sized widget still reserves the whole leading column.
    final mark = distIcon(spi.id, size: 17);
    final addr = _ServerPickerSheetState._addrOf(spi);
    final tags = [
      for (final t in spi.tags ?? const <String>[])
        if (registry.isEnabled(t)) t,
    ];
    final isMulti = widget.multi != null;
    final hasTrailing = trailing != null || isMulti || selected;

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selectedTileColor: scheme.secondaryContainer.withValues(alpha: 0.42),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      leading: mark == null
          ? null
          : SizedBox(
              width: 30,
              height: 30,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: selected
                          ? scheme.secondaryContainer
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: mark,
                  ),
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: _ServerStatusDot(spi.id, ringColor: scheme.surface),
                  ),
                ],
              ),
            ),
      title: Row(
        children: [
          if (mark == null) _ServerStatusDot(spi.id, inline: true),
          Expanded(
            child: Text(
              spi.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: selected ? UIs.text15Bold : UIs.text15,
            ),
          ),
        ],
      ),
      subtitle: addr.isEmpty && tags.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (addr.isNotEmpty)
                    Text(
                      addr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
                    ),
                  for (final tag in tags)
                    _ServerTagPill(tag: tag, selected: selected),
                ],
              ),
            ),
      selected: selected,
      trailing: hasTrailing
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                ?trailing,
                if (isMulti)
                  _multiBox(selected)
                else if (selected)
                  _tick(),
              ],
            )
          : null,
      onTap: () => _onTap(spi),
    );
  }

  Widget _buildMultiFooter({
    required _Multi multi,
    required List<Spi> shown,
    required Set<String> chosen,
    required int selectedCount,
    required bool onlySelected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final allShownSelected =
        shown.isNotEmpty && shown.every((s) => chosen.contains(s.id));
    final canClearShown =
        !allShownSelected || multi.clearable || selectedCount > shown.length;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Hairline.color(context))),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Material(
                    color: onlySelected
                        ? scheme.secondaryContainer
                        : scheme.surfaceContainerHigh,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                      side: BorderSide(
                        color: onlySelected
                            ? scheme.primary.withValues(alpha: 0.45)
                            : Hairline.color(context),
                      ),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: InkWell(
                      onTap: selectedCount == 0
                          ? null
                          : _notifier.toggleOnlySelected,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            if (onlySelected)
                              Icon(
                                Icons.check,
                                size: 13,
                                color: scheme.onSecondaryContainer,
                              ),
                            Flexible(
                              child: Text(
                                l10n.selected(selectedCount),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: onlySelected
                                      ? scheme.onSecondaryContainer
                                      : scheme.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Btn.text(
                    text: allShownSelected
                        ? libL10n.clear
                        : l10n.discoverySelectAll,
                    onTap: shown.isEmpty || !canClearShown
                        ? null
                        : () => _toggleVisible(shown, allShownSelected),
                  ),
                ],
              ),
            ),
            ...multi.actions,
            Btn.ok(onTap: _confirm),
          ],
        ),
      ),
    );
  }

  Widget _multiBox(bool selected) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 19,
      height: 19,
      decoration: BoxDecoration(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Icon(Icons.check, size: 14, color: scheme.onPrimary)
          : null,
    );
  }

  Widget _tick() =>
      Icon(Icons.check, color: Theme.of(context).colorScheme.primary);
}

final class _ServerTagPill extends StatelessWidget {
  const _ServerTagPill({required this.tag, required this.selected});

  final String tag;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: selected
              ? scheme.primary.withValues(alpha: 0.45)
              : Hairline.color(context),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 110),
        child: Text(
          '#$tag',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

final class _ServerStatusDot extends ConsumerWidget {
  const _ServerStatusDot(
    this.serverId, {
    this.ringColor,
    this.inline = false,
  });

  final String serverId;
  final Color? ringColor;
  final bool inline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = ref.watch(
      serversProvider.select((s) => s.servers.containsKey(serverId)),
    );
    if (!known) return const SizedBox.shrink();
    final conn = ref.watch(serverProvider(serverId).select((s) => s.conn));
    final color = switch (conn) {
      ServerConn.connected || ServerConn.finished => StatePalette.running,
      ServerConn.connecting || ServerConn.loading => StatePalette.warn,
      ServerConn.failed => Theme.of(context).colorScheme.error,
      ServerConn.disconnected => null,
    };
    if (color == null) return const SizedBox.shrink();

    final dot = Container(
      width: inline ? 7 : 8,
      height: inline ? 7 : 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: ringColor == null
            ? null
            : Border.all(color: ringColor!, width: 1.5),
      ),
    );
    return inline
        ? Padding(padding: const EdgeInsets.only(right: 6), child: dot)
        : dot;
  }
}
