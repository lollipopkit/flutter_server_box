import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/view/widget/tag_switcher.dart';

/// What the page shows with no cards on it, which is three different
/// things.
///
/// A tag or category with nothing under it is a filter to undo — the servers
/// are still there, and an empty page that does not say so reads as having
/// lost them. A search with no hits is the same again, and the one that would
/// be read most wrongly: with no tag on it used to answer "no servers yet" and
/// offer to add one, on a page whose servers are all still there. No servers at
/// all is the first thing a new install sees, and the one place worth
/// spelling out what to do.
///
/// Each gets a name for what is empty, a sentence saying why, and one way
/// out — in that order, because the way out is what the sentence leads to.
class ServerListEmpty extends StatelessWidget {
  /// Keyed by which of the three it is, rather than by the caller: an
  /// [AnimatedSwitcher] above this tells two children apart by key, and going
  /// from a filtered-out tag to no servers at all is a crossing rather than
  /// one pane updated into the other.
  ServerListEmpty({
    required this.query,
    required this.tag,
    this.kinds = const {},
    required this.onClearSearch,
    required this.onClearFilter,
    required this.onAdd,
  }) : super(
         key: ValueKey(
           query.isNotEmpty
               ? 'empty-search'
               : (tag.isNotEmpty || kinds.isNotEmpty)
               ? 'empty-filter'
               : 'empty-none',
         ),
       );

  /// What the list is searched for, as it is matched against the servers, or
  /// empty for no search. Shown as the title of an empty search.
  final String query;

  /// The tag the list is narrowed to, or empty for all of them.
  final String tag;

  /// The categories the list is narrowed to, or empty for all of them.
  final Set<StatusCardKind> kinds;

  /// Clears the search, which is the way out of an empty one.
  final VoidCallback onClearSearch;

  /// Goes back to every tag and category, which is the way out of an empty one.
  final VoidCallback onClearFilter;

  /// Starts adding a server, which is the way out of there being none. Given
  /// the button, which is what the choices drop from.
  final ValueChanged<BuildContext> onAdd;

  @override
  Widget build(BuildContext context) {
    if (query.isNotEmpty) {
      return EmptyPane(
        icon: Icons.search_off,
        title: query,
        // What was searched, since it is neither everything about a server nor
        // an obvious subset of it: a machine is found by what it is called and
        // where it is, which are the two the editor asks for first.
        label: l10n.searchServerTip,
        action: Btn.text(text: libL10n.clear, onTap: onClearSearch),
      );
    }

    if (tag.isNotEmpty || kinds.isNotEmpty) {
      final ungrouped = isUngroupedTagFilter(tag);
      final kindText = kinds.isEmpty ? null : formatStatusCardKinds(kinds);
      final tagText = tag.isEmpty
          ? null
          : (ungrouped ? l10n.ungrouped : '#$tag');
      final title = [?tagText, ?kindText].join(' · ');
      final icon = tagText == null
          ? (kinds.length == 1 ? kinds.single.icon : Icons.filter_list)
          : (ungrouped ? Icons.label_off_outlined : MingCute.hashtag_line);
      final label = tag.isNotEmpty && !ungrouped && kinds.isEmpty
          ? l10n.tagEmptyState(tag)
          : libL10n.empty;
      return EmptyPane(
        icon: icon,
        title: title,
        label: label,
        action: Btn.text(text: libL10n.clear, onTap: onClearFilter),
      );
    }

    return EmptyPane(
      icon: BoxIcons.bx_server,
      title: l10n.serverTabEmpty,
      label: l10n.addServerTip,
      action: Builder(
        builder: (ctx) => Btn.text(text: libL10n.add, onTap: () => onAdd(ctx)),
      ),
    );
  }
}
