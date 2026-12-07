import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/provider/server/sort.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

/// Display label and icon for each [StatusCardKind].
extension StatusCardKindUi on StatusCardKind {
  String get label => switch (this) {
    StatusCardKind.server => libL10n.server,
    StatusCardKind.bmc => 'BMC',
    StatusCardKind.uptimer => l10n.uptimer,
  };

  IconData get icon => switch (this) {
    StatusCardKind.server => BoxIcons.bx_server,
    StatusCardKind.bmc => Icons.developer_board,
    StatusCardKind.uptimer => Icons.monitor_heart_outlined,
  };
}

/// Ordered display text for a non-empty subset of [StatusCardKind]s.
String formatStatusCardKinds(Set<StatusCardKind> kinds) => [
  for (final kind in StatusCardKind.values)
    if (kinds.contains(kind)) kind.label,
].join(', ');

/// The tag (and optional category) a list is filtered by, as the switcher of a
/// [SwitcherBar]: "All", "Ungrouped", `#tag`, or category label, and the sheet
/// of the others.
///
/// [onTap] null is a label rather than a way anywhere — for a list with no
/// tags and nothing to say about where they come from.
SessionSwitcherLabel tagSwitcherLabel({
  required List<String> tags,
  required String current,
  required VoidCallback? onTap,
  Set<StatusCardKind> kinds = const {},
}) {
  final kindText = kinds.isEmpty ? null : formatStatusCardKinds(kinds);
  if (isUngroupedTagFilter(current)) {
    return SessionSwitcherLabel(
      name: kindText == null ? l10n.ungrouped : '${l10n.ungrouped} · $kindText',
      position: null,
      total: tags.length,
      icon: Icons.label_off_outlined,
      onTap: onTap,
    );
  }
  if (isAllTagFilter(current) && kindText != null) {
    return SessionSwitcherLabel(
      name: kindText,
      position: null,
      total: tags.length,
      icon: kinds.length == 1 ? kinds.single.icon : Icons.filter_list,
      onTap: onTap,
    );
  }
  final at = tags.indexOf(current);
  final baseName = current.isEmpty ? libL10n.all : '#$current';
  return SessionSwitcherLabel(
    name: kindText == null ? baseName : '$baseName · $kindText',
    // Counting from 1, and null on "all" — which is not one of the tags but
    // the absence of a choice among them, so it shows the icon instead.
    position: at < 0 ? null : at + 1,
    total: tags.length,
    icon: MingCute.hashtag_line,
    onTap: onTap,
  );
}

/// Live tag filter sheet backed by [tagRegistryProvider] for [scope], with a
/// direct entry into [showTagManagerSheet] on the same [SheetStack].
///
/// When [kinds] is provided, also renders live Server / BMC / Uptimer category
/// filter chips in the same sheet.
Future<void> showManagedTagSheet(
  BuildContext context, {
  required TagScope scope,
  required String current,
  required ValueChanged<String> onPick,
  ValueNotifier<Set<StatusCardKind>>? kinds,
  bool? showGroupByTag,
  String? emptyTip,
}) {
  final stateKey = Object();
  return showResizableSheet<void>(
    context,
    restLimit: SheetScaffold.restLimit,
    builder: (ctx) => _ManagedTagSheet(
      stateKey: stateKey,
      scope: scope,
      initialCurrent: current,
      onPick: onPick,
      kinds: kinds,
      showGroupByTag: showGroupByTag ?? (scope == TagScope.server),
      emptyTip: emptyTip,
    ),
  );
}

final _managedTagCurrentProvider = NotifierProvider.autoDispose
    .family<_ManagedTagCurrentNotifier, String, (Object, TagScope, String)>(
      _ManagedTagCurrentNotifier.new,
    );

final class _ManagedTagCurrentNotifier extends Notifier<String> {
  _ManagedTagCurrentNotifier(this._arg);

  final (Object, TagScope, String) _arg;

  @override
  String build() {
    ref.listen(tagRegistryProvider(_arg.$2), (prev, next) {
      final rename = next.lastRename;
      if (rename != null &&
          rename != prev?.lastRename &&
          state == rename.from) {
        final resolved = next.resolveFilter(rename.to);
        if (resolved != state) state = resolved;
        return;
      }
      final resolved = next.resolveFilter(state);
      if (resolved != state) state = resolved;
    });
    return _arg.$3;
  }
}

final class _ManagedTagSheet extends ConsumerWidget {
  const _ManagedTagSheet({
    required this.stateKey,
    required this.scope,
    required this.initialCurrent,
    required this.onPick,
    this.kinds,
    required this.showGroupByTag,
    this.emptyTip,
  });

  final Object stateKey;
  final TagScope scope;
  final String initialCurrent;
  final ValueChanged<String> onPick;
  final ValueNotifier<Set<StatusCardKind>>? kinds;
  final bool showGroupByTag;
  final String? emptyTip;

  void _toggleKind(StatusCardKind kind) {
    final notifier = kinds;
    if (notifier == null) return;
    final next = {...notifier.value};
    if (!next.remove(kind)) next.add(kind);
    notifier.value =
        next.length == StatusCardKind.values.length ? const {} : next;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(
      _managedTagCurrentProvider((stateKey, scope, initialCurrent)),
    );
    final registry = ref.watch(tagRegistryProvider(scope));
    final counts = ref.watch(tagUsageCountsProvider(scope));
    final kindCounts = kinds == null
        ? null
        : ref.watch(statusKindCountsProvider);
    final enabled = registry.enabledNames;
    final showUngrouped = registry.hasUngroupedFilter;
    final effectiveCurrent = registry.resolveFilter(current);

    void pick(String tag) {
      if (isAllTagFilter(tag) &&
          isAllTagFilter(effectiveCurrent) &&
          kinds != null &&
          kinds!.value.isNotEmpty) {
        kinds!.value = const {};
      }
      context.popSheet();
      onPick(tag);
    }

    final scheme = Theme.of(context).colorScheme;
    return SheetScaffold(
      title: Row(
        children: [
          Expanded(child: Text(libL10n.tag)),
          Btn.row(
            mainAxisSize: MainAxisSize.min,
            icon: Icon(Icons.tune_rounded, size: 17, color: scheme.primary),
            text: libL10n.manage,
            textStyle: TextStyle(
              color: scheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            onTap: () => unawaited(showTagManagerSheet(context, scope: scope)),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(17, 8, 17, 16),
      child: SingleChildScrollView(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TagOptionChip(
                    label: libL10n.all,
                    leadingIcon: MingCute.hashtag_line,
                    showHashPrefix: false,
                    selected: isAllTagFilter(effectiveCurrent),
                    count: counts.total,
                    showZeroCount: true,
                    onTap: () => pick(TagSwitcher.kDefaultTag),
                  ),
                  for (final tag in enabled)
                    TagOptionChip(
                      key: ValueKey(tag),
                      label: tag,
                      selected: tag == effectiveCurrent,
                      count: counts.byTag[tag] ?? 0,
                      showZeroCount: true,
                      onTap: () => pick(tag),
                    ),
                  if (showUngrouped)
                    TagOptionChip(
                      label: l10n.ungrouped,
                      leadingIcon: Icons.label_off_outlined,
                      showHashPrefix: false,
                      selected: isUngroupedTagFilter(effectiveCurrent),
                      count: counts.ungrouped,
                      showZeroCount: true,
                      onTap: () => pick(kUngroupedTag),
                    ),
                ],
              ),
              if (kinds case final kindsNotifier?) ...[
                const Divider(height: 24),
                kindsNotifier.listenVal(
                  (selectedKinds) => Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in StatusCardKind.values)
                        TagOptionChip(
                          key: ValueKey(kind),
                          label: kind.label,
                          leadingIcon: kind.icon,
                          showHashPrefix: false,
                          selected: selectedKinds.contains(kind),
                          count: kindCounts?[kind] ?? 0,
                          showZeroCount: true,
                          onTap: () => _toggleKind(kind),
                        ),
                    ],
                  ),
                ),
              ],
              if (showGroupByTag && getIt.isRegistered<SettingStore>()) ...[
                const Divider(height: 24),
                Stores.setting.serverListGroup.listenable().listenVal((_) {
                  final on =
                      ServerListGrouping.of(effectiveCurrent) ==
                      ServerListGrouping.tag;
                  void setGrouping(bool next) => ServerListGrouping.put(
                    effectiveCurrent,
                    next ? ServerListGrouping.tag : ServerListGrouping.none,
                  );
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setGrouping(!on),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            MingCute.hashtag_line,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                          UIs.width7,
                          Expanded(
                            child: Text(
                              l10n.groupByTag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          SwitchX(value: on, onChanged: setGrouping),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              if (enabled.isEmpty && !showUngrouped) ...[
                const SizedBox(height: 16),
                if (registry.entries.isNotEmpty) ...[
                  Text(
                    l10n.tagAllHidden,
                    style: UIs.textGrey,
                    textAlign: TextAlign.center,
                  ),
                  UIs.height13,
                  Center(
                    child: Btn.row(
                      mainAxisSize: MainAxisSize.min,
                      icon: Icon(
                        Icons.tune_rounded,
                        size: 17,
                        color: scheme.primary,
                      ),
                      text: libL10n.manage,
                      textStyle: TextStyle(
                        color: scheme.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      onTap: () => unawaited(
                        showTagManagerSheet(context, scope: scope),
                      ),
                    ),
                  ),
                ] else ...[
                  if (emptyTip != null) ...[
                    Text(
                      emptyTip!,
                      style: UIs.textGrey,
                      textAlign: TextAlign.center,
                    ),
                    UIs.height13,
                  ],
                  Center(
                    child: Btn.row(
                      mainAxisSize: MainAxisSize.min,
                      icon: Icon(Icons.add, size: 18, color: scheme.primary),
                      text: l10n.tagNewHint,
                      textStyle: TextStyle(
                        color: scheme.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      onTap: () =>
                          unawaited(showTagFormSheet(context, scope: scope)),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
