import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/tag_group.dart';
import 'package:server_box/data/model/app/app_link.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/view/page/snippet/edit.dart';
import 'package:server_box/view/page/ssh/snippet_run.dart';
import 'package:server_box/view/widget/app_link.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';
import 'package:server_box/view/widget/tag_switcher.dart';

class SnippetListPage extends ConsumerStatefulWidget {
  const SnippetListPage({super.key});

  @override
  ConsumerState<SnippetListPage> createState() => _SnippetListPageState();
}

/// What the editor pane is on when it is not on a saved snippet.
const _newSnippet = #newSnippet;

class _SnippetListPageState extends ConsumerState<SnippetListPage>
    with AutomaticKeepAliveClientMixin {
  final _tag = ''.vn;

  /// The bar's search: what is typed, and whether the bar is a field at all.
  final _search = InlineSearchController();

  /// The id of the snippet being edited, [_newSnippet] for one being created,
  /// or null for nothing.
  Object? _editing;

  void _closeDetail() => setState(() => _editing = null);

  void _openTagManager() => unawaited(
    showTagManagerSheet(context, scope: TagScope.snippet),
  );

  @override
  void dispose() {
    _tag.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onTagRegistryChanged(TagRegistryState? prev, TagRegistryState next) {
    final rename = next.lastRename;
    if (rename != null &&
        rename != prev?.lastRename &&
        _tag.value == rename.from) {
      _tag.value = next.resolveFilter(rename.to);
      return;
    }
    final resolved = next.resolveFilter(_tag.value);
    if (resolved != _tag.value) {
      _tag.value = resolved;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(tagRegistryProvider(TagScope.snippet), _onTagRegistryChanged);
    final snippets = ref.watch(snippetProvider).snippets;
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.snippet));
    final editing = switch (_editing) {
      final String id => snippets.firstWhereOrNull((e) => e.id == id),
      _ => null,
    };
    final hasDetail = _editing == _newSnippet || editing != null;
    // A snippet deleted from under the pane. Cleared next frame rather than
    // now, because this runs during a build.
    if (_editing case final String missing when editing == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _editing == missing) setState(() => _editing = null);
      });
    }

    return PaneSettings.listenAll((paneWidth, paneCollapsed) {
      return _tag.listenVal((tag) {
        return AdaptivePanes.detail(
          listWidth: paneWidth,
          onListWidthChanged: PaneSettings.saveWidth,
          collapsed: paneCollapsed,
          onCollapsedChanged: PaneSettings.saveCollapsed,
          collapseTooltip: libL10n.fold,
          expandTooltip: libL10n.open,
          detailId: hasDetail ? _editing : null,
          onCloseDetail: hasDetail ? _closeDetail : null,
          // Never null, so the two columns are what this tab looks like from
          // the moment it opens.
          detailBuilder: (_) => !hasDetail
              ? _SnippetEmptyCanvas(onCreate: () => _edit(null, true))
              : SnippetEditPage(args: SnippetEditPageArgs(snippet: editing)),
          listBuilder: (_, split) =>
              _buildScaffold(snippets, tagRegistry, tag, split),
        );
      });
    });
  }

  Widget _buildScaffold(
    List<Snippet> snippets,
    TagRegistryState tagRegistry,
    String tag,
    bool split,
  ) {
    return ListenBuilder(
      listenable: _search,
      builder: () {
        final needle = _search.needle;
        final tagCounts = <String, int>{};
        var ungroupedCount = 0;
        for (final s in snippets) {
          final itemTags = s.tags;
          if (itemTags == null || itemTags.isEmpty) {
            ungroupedCount++;
          } else {
            for (final t in itemTags.toSet()) {
              tagCounts[t] = (tagCounts[t] ?? 0) + 1;
            }
          }
        }
        final visibleTags = <String>[
          for (final t in tagRegistry.enabledNames)
            if (tagCounts.containsKey(t)) t,
          for (final t in tagCounts.keys)
            if (tagRegistry.isEnabled(t) &&
                !tagRegistry.enabledNames.contains(t))
              t,
        ];
        final activeTag = tagRegistry.resolveFilter(tag);
        if (activeTag != tag) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _tag.value != activeTag) _tag.value = activeTag;
          });
        }

        final stripTags = <String>[
          ...visibleTags,
          if (!isAllTagFilter(activeTag) &&
              !isUngroupedTagFilter(activeTag) &&
              !visibleTags.contains(activeTag))
            activeTag,
        ];
        final showUngrouped =
            tagRegistry.hasUngroupedFilter &&
            (isUngroupedTagFilter(activeTag) ||
                (ungroupedCount > 0 &&
                    (stripTags.isNotEmpty || ungroupedCount < snippets.length)));
        final showTagStrip =
            split &&
            (stripTags.isNotEmpty ||
                showUngrouped ||
                tagRegistry.entries.isNotEmpty);

        final filtered = [
          for (final snippet in snippets)
            if (matchesTagFilter(activeTag, snippet.tags))
              // Match script and note as well as name: snippets are often
              // remembered by the command inside them.
              if (needle.isEmpty ||
                  snippet.name.toLowerCase().contains(needle) ||
                  snippet.script.toLowerCase().contains(needle) ||
                  (snippet.note?.toLowerCase().contains(needle) ?? false))
                snippet,
        ];

        return Scaffold(
          appBar: split
              ? _buildWideRailBar(context, showTagManage: !showTagStrip)
              : _buildNarrowBar(tagRegistry, activeTag),
          body: _buildSnippetList(
            filtered,
            tagRegistry: tagRegistry,
            visibleTags: stripTags,
            showUngrouped: showUngrouped,
            showTagStrip: showTagStrip,
            activeTag: activeTag,
            split: split,
            searching: needle.isNotEmpty,
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildWideRailBar(
    BuildContext context, {
    required bool showTagManage,
  }) {
    return CustomAppBar(
      title: SearchPill(
        controller: _search.text,
        hint: libL10n.search,
        compact: true,
        onChanged: (v) => _search.value = v.isEmpty ? null : v,
      ),
      actions: [
        if (showTagManage)
          Btn.icon(
            text: l10n.tagManage,
            icon: const Icon(Icons.tune_rounded, size: 17),
            onTap: _openTagManager,
          ),
        Btn.icon(
          text: libL10n.add,
          icon: const Icon(Icons.add),
          onTap: () => _edit(null, true),
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(Hairline.thickness),
        child: Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildNarrowBar(
    TagRegistryState registry,
    String activeTag,
  ) {
    return SwitcherBar(
      search: _search,
      switcher: tagSwitcherLabel(
        tags: registry.enabledNames,
        current: activeTag,
        onTap: () => unawaited(
          showManagedTagSheet(
            context,
            scope: TagScope.snippet,
            current: activeTag,
            onPick: (t) => _tag.value = t,
          ),
        ),
      ),
      actions: [
        BarAction(
          icon: Icons.search,
          label: libL10n.search,
          onTap: _search.start,
        ),
        BarAction(
          icon: Icons.add,
          label: libL10n.add,
          onTap: () => _edit(null, false),
        ),
      ],
    );
  }

  /// Opens [snippet] — or a new one when null — beside the list, or over it
  /// when there is no room for a second column.
  void _edit(Snippet? snippet, bool split) {
    if (split) {
      setState(() => _editing = snippet?.id ?? _newSnippet);
      return;
    }
    SnippetEditPage.route.go(
      context,
      args: snippet == null ? null : SnippetEditPageArgs(snippet: snippet),
    );
  }

  Future<void> _runSnippet(Snippet snippet) async {
    if (ref.read(serversProvider).servers.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }
    final chosen = await pickServer(context, title: libL10n.server);
    if (chosen == null || !mounted) return;
    unawaited(
      SnippetRunPage.route.go(
        context,
        SnippetRunPageArgs(spi: chosen, snippet: snippet),
      ),
    );
  }

  Future<void> _confirmDelete(Snippet snippet) async {
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        libL10n.askContinue(
          '${libL10n.delete} ${libL10n.snippet}(${snippet.name})',
        ),
      ),
      actions: Btn.ok(red: true).toList,
    );
    if (confirmed != true || !mounted) return;
    ref.read(snippetProvider.notifier).delete(snippet);
    if (_editing == snippet.id) {
      setState(() => _editing = null);
    }
  }

  List<ContextMenuAction> _snippetMenu(Snippet snippet) => [
    ContextMenuAction(
      icon: Icons.play_arrow_rounded,
      text: libL10n.run,
      onTap: () => unawaited(_runSnippet(snippet)),
    ),
    ContextMenuAction(
      icon: Icons.link,
      text: l10n.copyLink,
      onTap: () => AppLinkUi.copy(SnippetLink(snippet.id)),
    ),
    ContextMenuAction(
      icon: Icons.delete_outline,
      text: libL10n.delete,
      destructive: true,
      onTap: () => unawaited(_confirmDelete(snippet)),
    ),
  ];

  Widget _buildSnippetList(
    List<Snippet> filtered, {
    required TagRegistryState tagRegistry,
    required List<String> visibleTags,
    required bool showUngrouped,
    required bool showTagStrip,
    required String activeTag,
    required bool split,
    required bool searching,
  }) {
    if (filtered.isEmpty) {
      final empty = (!searching && !isAllTagFilter(activeTag))
          ? EmptyPane(
              icon: isUngroupedTagFilter(activeTag)
                  ? Icons.label_off_outlined
                  : MingCute.hashtag_line,
              title: isUngroupedTagFilter(activeTag)
                  ? l10n.ungrouped
                  : '#$activeTag',
              label: isUngroupedTagFilter(activeTag)
                  ? libL10n.empty
                  : l10n.tagEmptyState(activeTag),
              action: Btn.text(
                text: libL10n.clear,
                onTap: () => _tag.value = TagSwitcher.kDefaultTag,
              ),
            )
          : EmptyPane(
              icon: searching ? Icons.search_off : Icons.code_outlined,
              label: searching ? _search.needle : null,
            );
      if (!showTagStrip) return empty;
      return Column(
        children: [
          _buildTagStrip(
            visibleTags: visibleTags,
            showUngrouped: showUngrouped,
            activeTag: activeTag,
          ),
          Expanded(child: empty),
        ],
      );
    }

    if (split) {
      final groups = groupByTag(
        filtered,
        (e) => e.tags,
        tagOrder: tagRegistry.allNames,
      );
      return ListView(
        padding: context.padBottom(const EdgeInsets.fromLTRB(8, 8, 8, 16)),
        children: [
          if (showTagStrip)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: _buildTagStripContent(
                visibleTags: visibleTags,
                showUngrouped: showUngrouped,
                activeTag: activeTag,
              ),
            ),
          for (var g = 0; g < groups.length; g++) ...[
            if (groups[g].label case final label?)
              GroupTitle(
                label,
                right: '${groups[g].items.length}',
                padding: EdgeInsets.fromLTRB(8, g == 0 ? 2 : 12, 8, 6),
              ),
            for (final snippet in groups[g].items)
              _buildWideRailTile(context, snippet),
          ],
        ],
      );
    }

    return MasonryList.builder(
      padding: context.padBottom(MasonryList.kPadding),
      itemCount: filtered.length,
      itemBuilder: (_, index) => _buildNarrowItem(context, filtered[index]),
    );
  }

  Widget _buildTagStrip({
    required List<String> visibleTags,
    required bool showUngrouped,
    required String activeTag,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: _buildTagStripContent(
        visibleTags: visibleTags,
        showUngrouped: showUngrouped,
        activeTag: activeTag,
      ),
    );
  }

  Widget _buildTagStripContent({
    required List<String> visibleTags,
    required bool showUngrouped,
    required String activeTag,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 6,
        children: [
          TagOptionChip(
            label: libL10n.all,
            showHashPrefix: false,
            compact: true,
            selected: isAllTagFilter(activeTag),
            onTap: () => _tag.value = TagSwitcher.kDefaultTag,
          ),
          for (final tag in visibleTags)
            TagOptionChip(
              label: tag,
              showHashPrefix: false,
              compact: true,
              selected: tag == activeTag,
              onTap: () => _tag.value = tag,
            ),
          if (showUngrouped)
            TagOptionChip(
              label: l10n.ungrouped,
              leadingIcon: Icons.label_off_outlined,
              showHashPrefix: false,
              compact: true,
              selected: isUngroupedTagFilter(activeTag),
              onTap: () => _tag.value = kUngroupedTag,
            ),
          Btn.icon(
            text: l10n.tagManage,
            icon: Icon(
              Icons.tune_rounded,
              size: 15,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onTap: _openTagManager,
          ),
        ],
      ),
    );
  }

  Widget _buildWideRailTile(BuildContext context, Snippet snippet) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _editing == snippet.id;
    final autoCount = snippet.autoRunOn?.length ?? 0;
    final preview = _snippetPreviewLine(snippet);

    return StatusSideTile(
      key: ValueKey(snippet.id),
      title: snippet.name,
      subtitle: preview,
      monoSubtitle: snippet.script.trim().isNotEmpty,
      leadingWidth: 24,
      leading: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: selected
              ? scheme.surfaceContainerHighest
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(7),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.terminal,
          size: 14,
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
      inlineBadge: autoCount > 0 ? _AutoRunPill(count: autoCount) : null,
      trailingAction: _RunIconButton(
        tooltip: libL10n.run,
        onTap: () => unawaited(_runSnippet(snippet)),
      ),
      showTrailingActionOnHover: true,
      showTrailingActionWhenSelected: true,
      liveBarColor: selected ? scheme.primary : null,
      outerPadding: const EdgeInsets.only(bottom: 2),
      contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 7, 6, 7),
      useSidebarTheme: true,
      selected: selected,
      onTap: () => _edit(snippet, true),
      onMenu: (pos) => showContextMenu(
        context,
        _snippetMenu(snippet),
        title: pos == null ? snippet.name : null,
        at: pos,
      ),
    );
  }

  Widget _buildNarrowItem(BuildContext context, Snippet snippet) {
    final scheme = Theme.of(context).colorScheme;
    final autoCount = snippet.autoRunOn?.length ?? 0;
    final preview = _snippetPreviewLine(snippet);
    return CardX(
      margin: EdgeInsets.zero,
      child: ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(13, 2, 6, 2),
        leading: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(7),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.terminal, size: 15, color: scheme.onSurfaceVariant),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                snippet.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (autoCount > 0) ...[
              const SizedBox(width: 6),
              _AutoRunPill(count: autoCount),
            ],
          ],
        ),
        subtitle: preview == null
            ? null
            : Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey.copyWith(
                  fontFamily: snippet.script.trim().isNotEmpty
                      ? 'monospace'
                      : null,
                ),
              ),
        trailing: Btn.icon(
          text: libL10n.run,
          icon: Icon(Icons.play_arrow_rounded, size: 18, color: scheme.primary),
          onTap: () => unawaited(_runSnippet(snippet)),
        ),
        onTap: () => _edit(snippet, false),
        onLongPress: () => showContextMenu(
          context,
          _snippetMenu(snippet),
          title: snippet.name,
        ),
      ),
    ).onSecondary(
      (pos) => showContextMenu(context, _snippetMenu(snippet), at: pos),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

String? _snippetPreviewLine(Snippet snippet) {
  for (final line in snippet.script.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  final note = snippet.note?.trim();
  return (note != null && note.isNotEmpty) ? note : null;
}

final class _AutoRunPill extends StatelessWidget {
  const _AutoRunPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? const Color(0xFF34D399) : const Color(0xFF15803D);
    return Tooltip(
      message: l10n.autoRun,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt_rounded, size: 10.5, color: fg),
            const SizedBox(width: 1.5),
            Text(
              '$count',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _RunIconButton extends StatelessWidget {
  const _RunIconButton({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Hover(
        builder: (hovered) => Material(
          color: hovered ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 24,
              height: 24,
              child: Icon(
                Icons.play_arrow_rounded,
                size: 16,
                color: hovered
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty detail state shown beside the snippet rail before a snippet is
/// opened, keeping the header hairline continuous across both panes.
final class _SnippetEmptyCanvas extends StatelessWidget {
  const _SnippetEmptyCanvas({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final hairline = Hairline.color(context);
    return Scaffold(
      appBar: CustomAppBar(
        title: Text(
          libL10n.snippet,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(Hairline.thickness),
          child: Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: hairline,
          ),
        ),
      ),
      body: EmptyPane(
        icon: Icons.code_outlined,
        action: FilledButton.tonal(
          onPressed: onCreate,
          child: Text(libL10n.add),
        ),
      ),
    );
  }
}
