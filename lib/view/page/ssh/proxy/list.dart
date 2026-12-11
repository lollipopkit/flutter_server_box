// TODO(#2107): remove legacy SSH proxy UI in PR 7 once SharedNodesPage replaces it completely.
import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_proxy.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/ssh_proxy.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/ssh/proxy/edit.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

const _newProxy = #newSshProxy;
const _unset = Object();

final class _SshProxiesListState {
  const _SshProxiesListState({this.query = '', this.selected});

  final String query;
  final Object? selected;

  _SshProxiesListState copyWith({String? query, Object? selected = _unset}) =>
      _SshProxiesListState(
        query: query ?? this.query,
        selected: identical(selected, _unset) ? this.selected : selected,
      );
}

final class _SshProxiesListNotifier extends Notifier<_SshProxiesListState> {
  _SshProxiesListNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _SshProxiesListState build() => const _SshProxiesListState();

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

final _sshProxiesListProvider = NotifierProvider.autoDispose
    .family<_SshProxiesListNotifier, _SshProxiesListState, Object>(
      _SshProxiesListNotifier.new,
    );

/// Lists reusable SSH proxies (SOCKS5 / HTTP CONNECT).
class SshProxiesListPage extends ConsumerStatefulWidget {
  const SshProxiesListPage({super.key});

  @override
  ConsumerState<SshProxiesListPage> createState() => _SshProxiesListPageState();
}

class _SshProxiesListPageState extends ConsumerState<SshProxiesListPage> {
  final _stateKey = Object();
  final _searchCtrl = TextEditingController();
  bool _editorDirty = false;
  Object? _editorTarget;
  GlobalKey _editorKey = GlobalKey();

  _SshProxiesListNotifier get _uiNotifier =>
      ref.read(_sshProxiesListProvider(_stateKey).notifier);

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
    final ui = ref.watch(_sshProxiesListProvider(_stateKey));
    final proxies = ref.watch(sshProxyProvider).proxies;
    final servers = ref.watch(serversProvider).servers.values;

    final needle = ui.query.trim().toLowerCase();
    final filtered = [
      for (final proxy in proxies)
        if (_matches(proxy, needle)) proxy,
    ];
    final usageCount = <String, int>{};
    for (final spi in servers) {
      final proxyId = spi.ssh?.proxyId;
      if (proxyId != null && proxyId.isNotEmpty) {
        usageCount[proxyId] = (usageCount[proxyId] ?? 0) + 1;
      }
    }

    SshProxy? activeProxy;
    if (ui.selected case final String id) {
      activeProxy = proxies.firstWhereOrNull((p) => p.id == id);
      if (activeProxy == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _uiNotifier.clearSelectedIf(id);
        });
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, cons) {
            final wide = cons.maxWidth >= 720;
            final isCreating = ui.selected == _newProxy;
            final detailProxy = isCreating
                ? null
                : (activeProxy ??
                      (needle.isEmpty
                          ? proxies.firstOrNull
                          : filtered.firstOrNull));
            final editor = _buildEditor(
              isCreating: isCreating,
              selectedProxy: detailProxy,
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
                      child: SizedBox(width: 600, height: 600, child: editor),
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
              selectedProxy: detailProxy,
              isCreating: isCreating,
              editor: editor,
            );
          },
        ),
      ),
    );
  }

  static void _openServer(BuildContext context, Spi spi) {
    unawaited(
      ServerEditPage.route.go(
        context,
        args: ServerEditArgs(spi),
      ),
    );
  }

  Widget? _buildEditor({
    required bool isCreating,
    required SshProxy? selectedProxy,
  }) {
    if (isCreating) {
      return SshProxyEditPage(
        key: _keyForEditor(_newProxy),
        args: SshProxyEditPageArgs(
          embedded: true,
          onDirtyChanged: (dirty) => _editorDirty = dirty,
          onSaved: (saved) => _selectTarget(saved.id),
          onOpenServer: _openServer,
        ),
      );
    }
    if (selectedProxy != null) {
      return SshProxyEditPage(
        key: _keyForEditor(selectedProxy.id),
        args: SshProxyEditPageArgs(
          proxy: selectedProxy,
          embedded: true,
          onDirtyChanged: (dirty) {
            _editorDirty = dirty;
            if (dirty) _uiNotifier.selectIfUnset(selectedProxy.id);
          },
          onSaved: (saved) => _selectTarget(saved.id),
          onDeleted: () => _selectTarget(null),
          onOpenServer: _openServer,
        ),
      );
    }
    return null;
  }

  bool _matches(SshProxy proxy, String needle) {
    if (needle.isEmpty) return true;
    return proxy.name.toLowerCase().contains(needle) ||
        proxy.endpoint.toLowerCase().contains(needle) ||
        proxy.type.label.toLowerCase().contains(needle);
  }

  Widget _buildWide(
    BuildContext context, {
    required String query,
    required List<SshProxy> filtered,
    required Map<String, int> usageCount,
    required SshProxy? selectedProxy,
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
                              ? Icons.alt_route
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
                          final proxy = filtered[index];
                          final selected =
                              !isCreating && selectedProxy?.id == proxy.id;
                          final count = usageCount[proxy.id] ?? 0;
                          return StatusSideTile(
                            selected: selected,
                            useSidebarTheme: true,
                            outerPadding: const EdgeInsets.symmetric(
                              vertical: 1.5,
                            ),
                            onTap: () => _selectTarget(proxy.id),
                            title: proxy.name,
                            inlineBadge: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SidePillBadge(
                                  label: proxy.type.label,
                                  mono: true,
                                  onSelectedRow: selected,
                                ),
                                if (proxy.hasAuth) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.lock_outline,
                                    size: 12,
                                    color: scheme.primary,
                                  ),
                                ],
                              ],
                            ),
                            subtitle: proxy.endpoint,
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
        Expanded(
          child: editor ?? _buildEmptyDetail(context, wide: true),
        ),
      ],
    );
  }

  Widget _buildNarrow(
    BuildContext context,
    String rawQuery,
    List<SshProxy> filtered,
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
                    final proxy = filtered[index];
                    final count = usageCount[proxy.id] ?? 0;
                    return CardX(
                      child: ListTile(
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                proxy.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            SidePillBadge(label: proxy.type.label, mono: true),
                            if (proxy.hasAuth) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.lock_outline,
                                size: 13,
                                color: scheme.primary,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          proxy.endpoint,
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
                        onTap: () => SshProxyEditPage.route.go(
                          context,
                          args: SshProxyEditPageArgs(
                            proxy: proxy,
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
                    Icons.alt_route,
                    size: 36,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 10),
                  Text(libL10n.empty, style: UIs.textGrey),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: () => _onAdd(wide: wide),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(libL10n.add),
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
      _selectTarget(_newProxy);
    } else {
      unawaited(SshProxyEditPage.route.go(context));
    }
  }
}
