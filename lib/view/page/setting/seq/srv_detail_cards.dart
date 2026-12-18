import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/server_detail_card.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/widget/plugin_glyph.dart';

final _detailCardsDisabledProvider =
    NotifierProvider.autoDispose<_DetailCardsDisabledNotifier, Set<String>>(
      _DetailCardsDisabledNotifier.new,
    );

final class _DetailCardsDisabledNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() =>
      Set<String>.from(Stores.setting.detailCardDisabled.fetch());

  void toggle(String key) {
    final next = Set<String>.from(state);
    if (!next.remove(key)) next.add(key);
    state = next;
    Stores.setting.detailCardDisabled.put(next.toList());
  }
}

/// Which cards the server detail page draws.
///
/// The page is the metrics — one chart and a row each — and what is left are
/// the cards for what cannot be a row: a table, or a reading with no line over
/// time. Their order is the order they are declared in.
class ServerDetailCardsPage extends ConsumerWidget {
  const ServerDetailCardsPage({super.key});

  /// The cards this page can switch. The metrics are not among them: they are
  /// the page itself. About is, because it was one before this and an install
  /// that switched it off is still switching this one off.
  ///
  /// Temperature is gone from here for the opposite reason: it is a metric row
  /// now, and a switch for it would be a switch over part of the page the
  /// others cannot be switched off either.
  static const _cards = [
    ServerDetailCards.about,
    ServerDetailCards.sensor,
    ServerDetailCards.pve,
    ServerDetailCards.bmc,
    ServerDetailCards.webApps,
    ServerDetailCards.custom,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final disabled = ref.watch(_detailCardsDisabledProvider);
    final cardPlugins = ref.watch(
      pluginsProvider.select(
        (s) => s.asData?.value.serverCards ?? const ServerCardPlugins(),
      ),
    ).items;
    final placements = ref.watch(pluginCardPlacementsProvider);
    // Not the bottom: the list takes that as padding of its own, so it can
    // be scrolled through rather than cutting the page short of it.
    return SafeArea(
      bottom: false,
      child: ListView(
        key: const PageStorageKey('srv_detail_cards'),
        padding: context.padBottom(const EdgeInsets.all(7)),
        children: [
          for (final card in _cards) _buildListItem(ref, card, disabled),
          if (cardPlugins.isNotEmpty) ...[
            CenterGreyTitle(l10n.plugins),
            for (final plugin in cardPlugins)
              _buildPluginPlacementItem(context, ref, plugin, placements),
          ],
        ],
      ),
    );
  }

  static String _placementLabel(PluginCardPlacement p) => switch (p) {
    PluginCardPlacement.inline => l10n.pluginPlacementInline,
    PluginCardPlacement.card => l10n.pluginPlacementCard,
    PluginCardPlacement.hidden => l10n.pluginPlacementHidden,
  };

  Widget _buildPluginPlacementItem(
    BuildContext context,
    WidgetRef ref,
    ffi.PluginInfo plugin,
    Map<String, String> placements,
  ) {
    final canInline = plugin.declaredHostSlot != null;
    final current = plugin.effectiveCardPlacement(placements);
    final defaultPlacement = canInline
        ? PluginCardPlacement.inline
        : PluginCardPlacement.card;
    final options = [
      if (canInline) PluginCardPlacement.inline,
      PluginCardPlacement.card,
      PluginCardPlacement.hidden,
    ];
    final scheme = Theme.of(context).colorScheme;

    void select(PluginCardPlacement picked) {
      ref
          .read(pluginCardPlacementsProvider.notifier)
          .setPlacement(plugin.id, picked == defaultPlacement ? null : picked);
    }

    return CardX(
      child: PopupMenuButton<PluginCardPlacement>(
        initialValue: current,
        onSelected: select,
        itemBuilder: (_) => [
          for (final opt in options)
            PopupMenuItem<PluginCardPlacement>(
              value: opt,
              child: Row(
                children: [
                  Expanded(child: Text(_placementLabel(opt))),
                  if (opt == current)
                    Icon(Icons.check_rounded, size: 17, color: scheme.primary),
                ],
              ),
            ),
        ],
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 17, right: 13),
          leading: PluginGlyphBadge(
            glyph: plugin.glyph,
            tone: plugin.tone,
            size: 26,
          ),
          title: Text(plugin.title),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _placementLabel(current),
                style: UIs.text13Grey,
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.unfold_more_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListItem(
    WidgetRef ref,
    ServerDetailCards card,
    Set<String> disabled,
  ) {
    final enabled = !disabled.contains(card.name);
    void toggle() =>
        ref.read(_detailCardsDisabledProvider.notifier).toggle(card.name);
    return CardX(
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 17, right: 11),
        leading: Icon(card.icon),
        title: card.listTitle,
        trailing: SwitchX(value: enabled, onChanged: (_) => toggle()),
        onTap: toggle,
      ),
    );
  }
}
