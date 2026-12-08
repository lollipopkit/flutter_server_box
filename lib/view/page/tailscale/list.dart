import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/tailscale/edit.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

const _newTailscaleAccount = #newTailscaleAccount;
const _unset = Object();

final class _TailscaleListState {
  const _TailscaleListState({this.query = '', this.selected});

  final String query;
  final Object? selected;

  _TailscaleListState copyWith({String? query, Object? selected = _unset}) =>
      _TailscaleListState(
        query: query ?? this.query,
        selected: identical(selected, _unset) ? this.selected : selected,
      );
}

final class _TailscaleListNotifier extends Notifier<_TailscaleListState> {
  _TailscaleListNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _TailscaleListState build() => const _TailscaleListState();

  void setQuery(String value) => state = state.copyWith(query: value);

  void selectTarget(Object? target) => state = state.copyWith(selected: target);

  void selectIfUnset(Object target) {
    if (state.selected == null) state = state.copyWith(selected: target);
  }

  void clearSelectedIf(Object expected) {
    if (ref.mounted && state.selected == expected) {
      state = state.copyWith(selected: null);
    }
  }
}

final _tailscaleListProvider = NotifierProvider.autoDispose
    .family<_TailscaleListNotifier, _TailscaleListState, Object>(
      _TailscaleListNotifier.new,
    );

/// Lists reusable userspace Tailscale / Headscale accounts under Credentials,
/// matching `SshProxiesListPage`'s adaptive master-detail layout.
class TailscaleAccountsListPage extends ConsumerStatefulWidget {
  const TailscaleAccountsListPage({super.key});

  @override
  ConsumerState<TailscaleAccountsListPage> createState() =>
      _TailscaleAccountsListPageState();
}

class _TailscaleAccountsListPageState
    extends ConsumerState<TailscaleAccountsListPage> {
  final _stateKey = Object();
  final _searchCtrl = TextEditingController();
  bool _editorDirty = false;
  Object? _editorTarget;
  GlobalKey _editorKey = GlobalKey();

  _TailscaleListNotifier get _uiNotifier =>
      ref.read(_tailscaleListProvider(_stateKey).notifier);

  GlobalKey _keyForEditor(Object target) {
    if (_editorTarget != target) {
      _editorTarget = target;
      _editorKey = GlobalKey();
    }
    return _editorKey;
  }

  void _selectTarget(Object? target) {
    _editorDirty = false;
    _uiNotifier.selectTarget(target);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_tailscaleListProvider(_stateKey));
    final accounts = ref.watch(tailscaleAccountProvider).accounts;
    final servers = ref.watch(serversProvider).servers.values;

    final usageCount = <String, int>{};
    for (final spi in servers) {
      final ids = <String>{
        if (spi.ssh?.tailscaleAccountId case final id? when id.isNotEmpty) id,
        if (spi.monitorHttp?.tailscaleAccountId case final id?
            when id.isNotEmpty)
          id,
      };
      for (final id in ids) {
        usageCount[id] = (usageCount[id] ?? 0) + 1;
      }
    }

    TailscaleAccount? activeAccount;
    if (ui.selected case final String id) {
      activeAccount = accounts.firstWhereOrNull((a) => a.id == id);
      if (activeAccount == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _uiNotifier.clearSelectedIf(id);
        });
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<(String, TailscaleNodeState)>(
          stream: TailscaleManager.shared.stateChanges,
          builder: (context, _) {
            final needle = ui.query.trim().toLowerCase();
            final filtered = [
              for (final account in accounts)
                if (_matches(
                  account,
                  TailscaleManager.shared.stateOf(account.id),
                  needle,
                ))
                  account,
            ];

            return LayoutBuilder(
              builder: (context, cons) {
                final wide = cons.maxWidth >= 720;
                final isCreating = ui.selected == _newTailscaleAccount;
                final detailAccount = isCreating
                    ? null
                    : (activeAccount ??
                          (needle.isEmpty
                              ? accounts.firstOrNull
                              : filtered.firstOrNull));
                final editor = _buildEditor(
                  isCreating: isCreating,
                  selectedAccount: detailAccount,
                );
                if (!wide) {
                  final narrow = _buildNarrow(
                    context,
                    ui.query,
                    filtered,
                    usageCount,
                  );
                  if (editor == null || (!_editorDirty && !isCreating)) {
                    return narrow;
                  }
                  return Stack(
                    children: [
                      narrow,
                      Offstage(
                        offstage: true,
                        child: ExcludeFocus(
                          child: SizedBox(
                            width: 600,
                            height: 600,
                            child: editor,
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return _buildWide(
                  context,
                  query: ui.query,
                  filtered: filtered,
                  usageCount: usageCount,
                  selectedAccount: detailAccount,
                  isCreating: isCreating,
                  editor: editor,
                );
              },
            );
          },
        ),
      ),
    );
  }

  static void _openServer(BuildContext context, Spi spi) {
    unawaited(ServerEditPage.route.go(context, args: ServerEditArgs(spi)));
  }

  Widget? _buildEditor({
    required bool isCreating,
    required TailscaleAccount? selectedAccount,
  }) {
    if (isCreating) {
      return TailscaleAccountEditPage(
        key: _keyForEditor(_newTailscaleAccount),
        args: TailscaleAccountEditPageArgs(
          embedded: true,
          onDirtyChanged: (dirty) => _editorDirty = dirty,
          onSaved: (saved) => _selectTarget(saved.id),
          onOpenServer: _openServer,
        ),
      );
    }
    if (selectedAccount != null) {
      return TailscaleAccountEditPage(
        key: _keyForEditor(selectedAccount.id),
        args: TailscaleAccountEditPageArgs(
          account: selectedAccount,
          embedded: true,
          onDirtyChanged: (dirty) {
            _editorDirty = dirty;
            if (dirty) _uiNotifier.selectIfUnset(selectedAccount.id);
          },
          onSaved: (saved) => _selectTarget(saved.id),
          onDeleted: () => _selectTarget(null),
          onOpenServer: _openServer,
        ),
      );
    }
    return null;
  }

  bool _matches(
    TailscaleAccount account,
    TailscaleNodeState runtime,
    String needle,
  ) {
    if (needle.isEmpty) return true;
    return account.name.toLowerCase().contains(needle) ||
        account.label.toLowerCase().contains(needle) ||
        (runtime.primaryIp?.toLowerCase().contains(needle) ?? false) ||
        (runtime.tailnet?.toLowerCase().contains(needle) ?? false);
  }

  Widget _buildWide(
    BuildContext context, {
    required String query,
    required List<TailscaleAccount> filtered,
    required Map<String, int> usageCount,
    required TailscaleAccount? selectedAccount,
    required bool isCreating,
    required Widget? editor,
  }) {
    final hairline = Hairline.color(context);
    final scheme = Theme.of(context).colorScheme;
    final trimmedQuery = query.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 276,
          child: Column(
            children: [
              _buildSearchHeader(context, wide: true),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: EmptyMark(
                          icon: trimmedQuery.isEmpty
                              ? Icons.hub_outlined
                              : Icons.search_off,
                          label: trimmedQuery.isEmpty
                              ? libL10n.empty
                              : trimmedQuery,
                        ),
                      )
                    : ListView.builder(
                        padding: context.padBottom(
                          const EdgeInsets.fromLTRB(8, 8, 8, 16),
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final account = filtered[index];
                          final selected =
                              !isCreating && selectedAccount?.id == account.id;
                          final count = usageCount[account.id] ?? 0;
                          final runtime = TailscaleManager.shared.stateOf(
                            account.id,
                          );
                          final subtitle = runtime.primaryIp != null
                              ? '${runtime.primaryIp} · ${account.controlHostLabel}'
                              : account.label;
                          return StatusSideTile(
                            selected: selected,
                            useSidebarTheme: true,
                            outerPadding: const EdgeInsets.symmetric(
                              vertical: 1.5,
                            ),
                            onTap: () => _selectTarget(account.id),
                            title: account.name,
                            inlineBadge: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildStatusBadge(
                                  context,
                                  runtime,
                                  onSelectedRow: selected,
                                ),
                                if (account.authMode ==
                                    TailscaleAuthMode.authKey) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.vpn_key_outlined,
                                    size: 12,
                                    color: scheme.primary,
                                  ),
                                ],
                              ],
                            ),
                            subtitle: subtitle,
                            monoSubtitle: true,
                            trailingBadge: count > 0
                                ? SidePillBadge(label: '$count', primary: true)
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        VerticalDivider(
          width: Hairline.thickness,
          thickness: Hairline.thickness,
          color: hairline,
        ),
        Expanded(child: editor ?? _buildEmptyDetail(context, wide: true)),
      ],
    );
  }

  Widget _buildNarrow(
    BuildContext context,
    String rawQuery,
    List<TailscaleAccount> filtered,
    Map<String, int> usageCount,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final query = rawQuery.trim();
    return Column(
      children: [
        _buildSearchHeader(context, wide: false),
        Expanded(
          child: filtered.isEmpty
              ? (query.isNotEmpty
                    ? _buildSearchEmpty(context, query)
                    : _buildEmptyDetail(context, wide: false))
              : ListView.builder(
                  padding: context.padBottom(
                    const EdgeInsets.fromLTRB(12, 8, 12, 24),
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (_, index) {
                    final account = filtered[index];
                    final count = usageCount[account.id] ?? 0;
                    final runtime = TailscaleManager.shared.stateOf(account.id);
                    final subtitle = runtime.primaryIp != null
                        ? '${runtime.primaryIp} · ${account.controlHostLabel}'
                        : account.label;
                    return CardX(
                      child: ListTile(
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                account.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _buildStatusBadge(context, runtime),
                            if (account.authMode ==
                                TailscaleAuthMode.authKey) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.vpn_key_outlined,
                                size: 13,
                                color: scheme.primary,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          subtitle,
                          style: UIs.textGrey.copyWith(fontFamily: 'monospace'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (count > 0) ...[
                              SidePillBadge(label: '$count', primary: true),
                              const SizedBox(width: 6),
                            ],
                            const Icon(Icons.chevron_right, size: 18),
                          ],
                        ),
                        onTap: () => TailscaleAccountEditPage.route.go(
                          context,
                          args: TailscaleAccountEditPageArgs(
                            account: account,
                            onOpenServer: _openServer,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  static Widget _buildStatusBadge(
    BuildContext context,
    TailscaleNodeState runtime, {
    bool onSelectedRow = false,
  }) {
    final (label, bg, fg) = tailscaleStatusBadgeStyle(context, runtime);
    return SidePillBadge(
      label: label,
      backgroundColor: bg,
      foregroundColor: fg,
      onSelectedRow: onSelectedRow,
    );
  }

  Widget _buildSearchHeader(BuildContext context, {required bool wide}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CustomAppBar.appBarHeight,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: SearchPill(
                    controller: _searchCtrl,
                    hint: libL10n.search,
                    compact: true,
                    onChanged: _uiNotifier.setQuery,
                  ),
                ),
                const SizedBox(width: 4),
                Btn.icon(
                  text: libL10n.add,
                  icon: const Icon(Icons.add, size: 19),
                  onTap: () => _onAdd(wide: wide),
                ),
              ],
            ),
          ),
        ),
        Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
      ],
    );
  }

  Widget _buildSearchEmpty(BuildContext context, String query) {
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: context.padBottom(const EdgeInsets.all(24)),
            child: Center(
              child: EmptyMark(icon: Icons.search_off, label: query),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyDetail(BuildContext context, {required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: context.padBottom(const EdgeInsets.all(24)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.hub_outlined,
                    size: 36,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 10),
                  Text(libL10n.empty, style: UIs.textGrey),
                  const SizedBox(height: 16),
                  Btn.row(
                    onTap: () => _onAdd(wide: wide),
                    icon: Icon(Icons.add, size: 18, color: scheme.primary),
                    gap: 6,
                    mainAxisSize: MainAxisSize.min,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    text: libL10n.add,
                    textStyle: TextStyle(
                      color: scheme.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _onAdd({required bool wide}) {
    if (wide) {
      _selectTarget(_newTailscaleAccount);
    } else {
      unawaited(
        TailscaleAccountEditPage.route.go(
          context,
          args: const TailscaleAccountEditPageArgs(onOpenServer: _openServer),
        ),
      );
    }
  }
}
