import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/data/model/bmc/bmc_credential.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc_credential.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/view/page/bmc/common.dart';
import 'package:server_box/view/page/bmc/credential/edit.dart';
import 'package:server_box/view/page/bmc/edit.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

const _newCred = #newBmcCred;
const _unset = Object();

final class _BmcCredListState {
  final String query;

  /// Selected account id in wide master-detail mode, [_newCred] when creating
  /// inline, or null to default to the first visible account.
  final Object? selected;

  const _BmcCredListState({this.query = '', this.selected});

  _BmcCredListState copyWith({String? query, Object? selected = _unset}) =>
      _BmcCredListState(
        query: query ?? this.query,
        selected: identical(selected, _unset) ? this.selected : selected,
      );
}

final _bmcCredListProvider = NotifierProvider.autoDispose
    .family<_BmcCredListNotifier, _BmcCredListState, Object>(
      _BmcCredListNotifier.new,
    );

final class _BmcCredListNotifier extends Notifier<_BmcCredListState> {
  _BmcCredListNotifier(Object _);

  @override
  _BmcCredListState build() => const _BmcCredListState();

  void setQuery(String query) => state = state.copyWith(query: query);

  void select(Object? target) => state = state.copyWith(selected: target);
}

/// The BMC accounts, and how many targets each one opens.
///
/// Its own page because the account outlives the target it was first typed
/// into: a rack shares one, so rotating a password is one edit here rather
/// than twenty in the target editor.
class BmcCredentialsListPage extends ConsumerStatefulWidget {
  const BmcCredentialsListPage({super.key});

  @override
  ConsumerState<BmcCredentialsListPage> createState() =>
      _BmcCredentialsListPageState();
}

class _BmcCredentialsListPageState
    extends ConsumerState<BmcCredentialsListPage> {
  final _stateKey = Object();
  final _searchCtrl = TextEditingController();

  bool _editorDirty = false;
  Object? _editorTarget;
  GlobalKey _editorKey = GlobalKey();

  _BmcCredListNotifier get _notifier =>
      ref.read(_bmcCredListProvider(_stateKey).notifier);

  GlobalKey _keyForEditor(Object target) {
    if (_editorTarget != target) {
      _editorTarget = target;
      _editorKey = GlobalKey();
    }
    return _editorKey;
  }

  void _selectTarget(Object? target) {
    _editorDirty = false;
    _notifier.select(target);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final creds = ref.watch(bmcCredentialProvider).creds;
    final targets = ref.watch(bmcTargetsProvider).targets.values;
    ref.listen(bmcCredentialProvider, (_, next) {
      final selected = ref.read(_bmcCredListProvider(_stateKey)).selected;
      if (selected is String && !next.creds.any((c) => c.id == selected)) {
        _notifier.select(null);
      }
    });
    final listState = ref.watch(_bmcCredListProvider(_stateKey));
    final query = listState.query;
    final selected = listState.selected;

    final needle = query.trim().toLowerCase();
    final filtered = [
      for (final cred in creds)
        if (_matches(cred, needle)) cred,
    ];
    final usageCount = <String, int>{};
    for (final target in targets) {
      final credId = target.credId;
      if (credId != null && credId.isNotEmpty) {
        usageCount[credId] = (usageCount[credId] ?? 0) + 1;
      }
    }

    final BmcCredential? activeCred = selected is String
        ? creds.firstWhereOrNull((c) => c.id == selected)
        : null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, cons) {
            final wide = cons.maxWidth >= 720;
            final isCreating = selected == _newCred;
            final detailCred = isCreating
                ? null
                : (activeCred ??
                      (needle.isEmpty
                          ? creds.firstOrNull
                          : filtered.firstOrNull));
            final editor = _buildEditor(
              isCreating: isCreating,
              selectedCred: detailCred,
            );
            if (!wide) {
              final narrow = _buildNarrow(context, query, filtered, usageCount);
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
              query: query,
              filtered: filtered,
              usageCount: usageCount,
              selectedCred: detailCred,
              isCreating: isCreating,
              editor: editor,
            );
          },
        ),
      ),
    );
  }

  static void _openTarget(BuildContext context, BmcTarget target) {
    unawaited(
      BmcTargetEditPage.route.go(
        context,
        args: BmcTargetEditArgs(target: target),
      ),
    );
  }

  Widget? _buildEditor({
    required bool isCreating,
    required BmcCredential? selectedCred,
  }) {
    if (isCreating) {
      return BmcCredentialEditPage(
        key: _keyForEditor(_newCred),
        args: BmcCredentialEditPageArgs(
          embedded: true,
          onDirtyChanged: (dirty) => _editorDirty = dirty,
          onSaved: (saved) => _selectTarget(saved.id),
          onOpenTarget: _openTarget,
        ),
      );
    }
    if (selectedCred != null) {
      return BmcCredentialEditPage(
        key: _keyForEditor(selectedCred.id),
        args: BmcCredentialEditPageArgs(
          cred: selectedCred,
          embedded: true,
          onDirtyChanged: (dirty) {
            _editorDirty = dirty;
            if (dirty &&
                ref.read(_bmcCredListProvider(_stateKey)).selected == null) {
              _notifier.select(selectedCred.id);
            }
          },
          onSaved: (saved) => _selectTarget(saved.id),
          onDeleted: () => _selectTarget(null),
          onOpenTarget: _openTarget,
        ),
      );
    }
    return null;
  }

  bool _matches(BmcCredential cred, String needle) {
    if (needle.isEmpty) return true;
    return cred.name.toLowerCase().contains(needle) ||
        cred.user.toLowerCase().contains(needle);
  }

  Widget _buildWide(
    BuildContext context, {
    required String query,
    required List<BmcCredential> filtered,
    required Map<String, int> usageCount,
    required BmcCredential? selectedCred,
    required bool isCreating,
    required Widget? editor,
  }) {
    final hairline = Hairline.color(context);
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
                          icon: query.trim().isEmpty
                              ? Icons.developer_board
                              : Icons.search_off,
                          label: query.trim().isEmpty
                              ? libL10n.empty
                              : query.trim(),
                        ),
                      )
                    : ListView.builder(
                        padding: context.padBottom(
                          const EdgeInsets.fromLTRB(8, 8, 8, 16),
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final cred = filtered[index];
                          final selected =
                              !isCreating && selectedCred?.id == cred.id;
                          final count = usageCount[cred.id] ?? 0;
                          return StatusSideTile(
                            selected: selected,
                            useSidebarTheme: true,
                            outerPadding: const EdgeInsets.symmetric(
                              vertical: 1.5,
                            ),
                            onTap: () => _selectTarget(cred.id),
                            title: cred.name,
                            subtitle: cred.user,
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
    List<BmcCredential> filtered,
    Map<String, int> usageCount,
  ) {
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
                    final cred = filtered[index];
                    final count = usageCount[cred.id] ?? 0;
                    return CardX(
                      child: ListTile(
                        title: Text(
                          cred.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          cred.user,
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
                        onTap: () => BmcCredentialEditPage.route.go(
                          context,
                          args: BmcCredentialEditPageArgs(
                            cred: cred,
                            onOpenTarget: _openTarget,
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
                    onChanged: _notifier.setQuery,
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
                    Icons.developer_board,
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
      _selectTarget(_newCred);
    } else {
      unawaited(BmcCredentialEditPage.route.go(context));
    }
  }
}
