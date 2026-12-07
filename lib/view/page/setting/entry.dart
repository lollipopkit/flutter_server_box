import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/theme.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/app/keybinding.dart';
import 'package:server_box/data/provider/app/keybindings.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/level.dart';
import 'package:server_box/view/page/setting/menu.dart';
import 'package:server_box/view/page/setting/nodes.dart';
import 'package:server_box/view/widget/crash_debug.dart';
import 'package:server_box/view/widget/nav_rail.dart';
import 'package:server_box/view/widget/pane_settings.dart';

part 'layout.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

// `_kMenuWidth` was here, at 232. The menu is laid out by `AdaptivePanes`
// now and takes the width every other list column in the app has — the one the
// user drags, stored in `paneListWidth`.

/// How wide the content beside that menu is allowed to get.
///
/// Left to fill a desktop window, a settings row put its label against one
/// edge and its control against the other, a hand's width apart, and stopped
/// reading as one thing. Two [PageColumns] columns' worth stops that without
/// making the pane a narrow strip in the middle of a wide window — and it is
/// also what lets the pages here that are a grid rather than a list keep two
/// columns.
///
/// Written as the grid's own arithmetic rather than as a number, so that the
/// form inside really does get its second column: a cap a few points under
/// this one leaves [PageColumns] measuring room for one and laying the whole
/// form out in a single column the width of two.
final _kContentMaxWidth = PageColumns.widthFor(
  2,
  padding: kSettingsGridPadding,
  spacing: kSettingsGridSpacing,
);

const _unset = Object();

final class _SettingsPageUiState {
  const _SettingsPageUiState({
    this.path = const [],
    this.selectedId,
    this.query = '',
    this.contentCanPop = false,
    this.installedRevision = 0,
  });

  /// Which branch the narrow tabs are inside, innermost last.
  final List<SettingsNode> path;

  final String? selectedId;

  /// What the search field holds, trimmed. Empty is the ordinary state.
  final String query;

  /// Whether `_contentNav` has a page to go back from, as it last said.
  final bool contentCanPop;

  final int installedRevision;

  bool get searching => query.isNotEmpty;

  _SettingsPageUiState copyWith({
    List<SettingsNode>? path,
    Object? selectedId = _unset,
    String? query,
    bool? contentCanPop,
    int? installedRevision,
  }) => _SettingsPageUiState(
    path: path ?? this.path,
    selectedId: identical(selectedId, _unset)
        ? this.selectedId
        : selectedId as String?,
    query: query ?? this.query,
    contentCanPop: contentCanPop ?? this.contentCanPop,
    installedRevision: installedRevision ?? this.installedRevision,
  );
}

final _settingsPageProvider = NotifierProvider.autoDispose
    .family<_SettingsPageNotifier, _SettingsPageUiState, Object>(
      _SettingsPageNotifier.new,
    );

final class _SettingsPageNotifier extends Notifier<_SettingsPageUiState> {
  _SettingsPageNotifier(this.key);

  final Object key;

  @override
  _SettingsPageUiState build() {
    // Which appearance rows there are follows what is installed: the icon
    // pack row is one only once a pack is — see [ThemeAppearance.themeRows].
    void onInstalledChanged() {
      if (!ref.mounted) return;
      state = state.copyWith(installedRevision: state.installedRevision + 1);
    }

    ThemePackages.installedChanged.addListener(onInstalledChanged);
    ref.onDispose(
      () => ThemePackages.installedChanged.removeListener(onInstalledChanged),
    );
    // A wide window has to be showing something from the start, so it opens on
    // the first page there is. A narrow one opens on the list and `path` stays
    // empty until a row is picked.
    return _SettingsPageUiState(
      selectedId: buildSettingsNodes().firstOrNull?.firstLeaf?.id,
    );
  }

  void select(String id, {bool clearSearch = false}) {
    state = state.copyWith(
      selectedId: id,
      query: clearSearch ? '' : state.query,
    );
  }

  void setQuery(String query) {
    if (query == state.query) return;
    // A narrow window shows the results where the list is, which is the
    // root — so a search started there cannot leave a level open under it.
    state = state.copyWith(
      query: query,
      path: query.isNotEmpty ? const [] : state.path,
    );
  }

  void openHit(SettingsHit hit) {
    // Where the narrow tabs have to be for the page to be on screen: inside
    // its subject, or on the page itself when it has no subject over it.
    state = state.copyWith(
      query: '',
      selectedId: hit.leaf.id,
      path: [hit.parent ?? hit.leaf],
    );
  }

  void openTab(SettingsNode node) {
    if (node.isLeaf && state.path.isNotEmpty) {
      state = state.copyWith(selectedId: node.id);
      return;
    }
    final leaf = node.firstLeaf;
    state = state.copyWith(
      path: [...state.path, node],
      selectedId: leaf != null ? leaf.id : state.selectedId,
    );
  }

  void popPath() {
    if (state.path.isEmpty) return;
    state = state.copyWith(
      path: state.path.sublist(0, state.path.length - 1),
    );
  }

  void popPathIfMatches(Object? keyVal) {
    if (state.path.isEmpty) return;
    if (keyVal == state.path.last.id) popPath();
  }

  void setContentCanPop(bool canPop) {
    if (canPop == state.contentCanPop) return;
    state = state.copyWith(contentCanPop: canPop);
  }
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _stateKey = Object();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  _SettingsPageUiState get _ui => ref.read(_settingsPageProvider(_stateKey));
  _SettingsPageNotifier get _notifier =>
      ref.read(_settingsPageProvider(_stateKey).notifier);

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _onSelect(SettingsNode node) async {
    if (!await _leavePushedPages() || !mounted) return;
    final searching = _ui.searching;
    if (searching) _searchCtrl.clear();
    _notifier.select(node.id, clearSearch: searching);
  }

  /// A row of the flat menu, which names a subject rather than a page.
  ///
  /// Picking one shows what is first inside it; the rest of what it holds is
  /// the row of tabs over the content.
  void _onMenuTap(SettingsNode node) {
    final leaf = node.firstLeaf;
    if (leaf != null) _onSelect(leaf);
  }

  void _onSearch(String value) {
    _notifier.setQuery(value.trim());
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _onSearch('');
  }

  /// Every page whose own name, the subject it is under, or the id the code
  /// knows it by carries [query].
  ///
  /// The id is matched deliberately. Three pages are called "General" and
  /// `app.setting` is what tells them apart; it is also the only thing that
  /// answers an untranslated word — `privacy`, `sftp` — in a locale that
  /// spells the title differently.
  List<SettingsHit> _hits(List<SettingsNode> nodes, String query) {
    final needle = query.toLowerCase();
    // A page's `BetaTag` is part of what it is called: the word was in the
    // title before it became a mark, and searching for it still finds it.
    bool matches(SettingsNode leaf, SettingsNode? parent) =>
        leaf.title.toLowerCase().contains(needle) ||
        leaf.id.toLowerCase().contains(needle) ||
        (leaf.keywords?.toLowerCase().contains(needle) ?? false) ||
        (leaf.beta && 'beta'.contains(needle)) ||
        (parent?.title.toLowerCase().contains(needle) ?? false) ||
        (parent?.keywords?.toLowerCase().contains(needle) ?? false);

    final hits = <SettingsHit>[];
    for (final node in nodes) {
      if (node.isLeaf) {
        if (matches(node, null)) hits.add(SettingsHit(leaf: node));
        continue;
      }
      for (final child in node.children) {
        if (child.isLeaf && matches(child, node)) {
          hits.add(SettingsHit(leaf: child, parent: node));
        }
      }
    }
    return hits;
  }

  /// Goes to what was found, and drops the search on the way.
  ///
  /// The search is a way *to* a page, not a place — leaving it up behind the
  /// page it just opened would mean two things on screen claiming to be what
  /// the content is showing.
  Future<void> _onHit(SettingsHit hit) async {
    if (!await _leavePushedPages() || !mounted) return;
    _searchCtrl.clear();
    _notifier.openHit(hit);
  }

  /// Jumps directly to the settings page owning [section], closing the search.
  Future<void> _onSectionJump(
    SettingsSection section,
    List<SettingsNode> nodes,
  ) async {
    final targetId = section.nodeId;
    SettingsHit? found;
    for (final node in nodes) {
      if (node.isLeaf && node.id == targetId) {
        found = SettingsHit(leaf: node);
        break;
      }
      for (final child in node.children) {
        if (child.isLeaf && child.id == targetId) {
          found = SettingsHit(leaf: child, parent: node);
          break;
        }
      }
      if (found != null) break;
    }
    if (found != null) await _onHit(found);
  }

  /// The navigator holding the right-hand side, so a selection can reach it.
  final _contentNav = GlobalKey<NavigatorState>();

  /// Removes anything pushed on top of the levels `path` describes, once
  /// each page that would lose something agreed; false when one refused.
  ///
  /// The content navigator is driven declaratively — the pages come from the
  /// selection — but a page inside it may push a route by hand: the raw
  /// settings editor does, from `entries/app.dart`. A pushed route sits above
  /// every declarative page, so changing the selection rebuilt the pages
  /// underneath one and left it on screen. Tapping the menu looked like it did
  /// nothing at all, and the editor stayed put whichever section was picked.
  ///
  /// `route.settings is Page` is what tells the two apart: the declarative ones
  /// each come from an `AppPage`, and a hand-pushed one does not.
  Future<bool> _leavePushedPages() async {
    final nav = _contentNav.currentState;
    if (nav == null) return true;
    return nav.popUntilGuarded((route) => route.settings is Page);
  }

  /// A tab is a tab: it shows something. Tapping a branch goes into it *and*
  /// selects what is first inside, rather than leaving a row of tabs with none
  /// of them on. The same applies to a row of the list.
  Future<void> _onTab(SettingsNode node) async {
    if (!await _leavePushedPages() || !mounted) return;
    _notifier.openTab(node);
  }

  /// Out one level. What was selected stays selected — it is inside the branch
  /// just left, and that branch is a tab here, lit to say so.
  Future<void> _onTabBack() async {
    if (_ui.path.isEmpty) return;
    // The back button lives in the `Scaffold`'s app bar, outside the content
    // navigator — so with the raw editor pushed on top it is still visible and
    // still tappable, and rebuilding the pages underneath would leave the
    // editor on screen describing a level that is no longer showing.
    if (!await _leavePushedPages() || !mounted || _ui.path.isEmpty) return;
    _notifier.popPath();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_settingsPageProvider(_stateKey));
    final nodes = buildSettingsNodes();
    final leaves = [
      for (final node in nodes) ...node.flattened.where((e) => e.isLeaf),
    ];
    // Falls back rather than asserts: a node can go away between builds — the
    // fullscreen one does, on a window that stops being narrow.
    final selected =
        leaves.firstWhereOrNull((e) => e.id == ui.selectedId) ?? leaves.first;

    final hits = ui.searching ? _hits(nodes, ui.query) : const <SettingsHit>[];

    final menu = SettingsMenu(
      nodes: nodes,
      selectedId: selected.id,
      onSelect: _onMenuTap,
      search: _buildSearchField(),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // The width `AdaptivePanes` splits at, so that a window wide enough for
        // two columns gets two columns here as well.
        final wide = constraints.maxWidth >= AdaptivePanes.kSplitWidth;
        return _buildScaffold(
          ui: ui,
          wide: wide,
          menu: menu,
          nodes: nodes,
          selected: selected,
          hits: hits,
        );
      },
    );
  }
}
