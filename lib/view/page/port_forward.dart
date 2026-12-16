import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/server/port_forward.dart';
import 'package:server_box/data/provider/port_forward.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';

const _newForward = #newForward;
const _unset = Object();

final class _PortForwardListState {
  const _PortForwardListState({this.query = '', this.selected});

  final String query;
  final Object? selected;

  _PortForwardListState copyWith({String? query, Object? selected = _unset}) =>
      _PortForwardListState(
        query: query ?? this.query,
        selected: identical(selected, _unset) ? this.selected : selected,
      );
}

final class _PortForwardListNotifier extends Notifier<_PortForwardListState> {
  _PortForwardListNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _PortForwardListState build() => const _PortForwardListState();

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

final _portForwardListProvider = NotifierProvider.autoDispose
    .family<_PortForwardListNotifier, _PortForwardListState, Object>(
      _PortForwardListNotifier.new,
    );

final class _BoolFlagNotifier extends Notifier<bool> {
  _BoolFlagNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final _boolFlagProvider = NotifierProvider.autoDispose
    .family<_BoolFlagNotifier, bool, Object>(_BoolFlagNotifier.new);

typedef _PortForwardFormKey = ({Object key, PortForwardType initialType});

final class _PortForwardFormState {
  const _PortForwardFormState({required this.type, this.saving = false});

  final PortForwardType type;
  final bool saving;

  _PortForwardFormState copyWith({PortForwardType? type, bool? saving}) =>
      _PortForwardFormState(
        type: type ?? this.type,
        saving: saving ?? this.saving,
      );
}

final class _PortForwardFormNotifier extends Notifier<_PortForwardFormState> {
  _PortForwardFormNotifier(this._arg);

  final _PortForwardFormKey _arg;

  @override
  _PortForwardFormState build() =>
      _PortForwardFormState(type: _arg.initialType);

  void setType(PortForwardType type) => state = state.copyWith(type: type);

  void setSaving(bool saving) => state = state.copyWith(saving: saving);
}

final _portForwardFormProvider = NotifierProvider.autoDispose
    .family<_PortForwardFormNotifier, _PortForwardFormState, _PortForwardFormKey>(
      _PortForwardFormNotifier.new,
    );

final class PortForwardPage extends ConsumerStatefulWidget {
  final SpiRequiredArgs args;

  const PortForwardPage({super.key, required this.args});

  static const route = AppRouteArg<void, SpiRequiredArgs>(
    page: PortForwardPage.new,
    path: '/port_forward',
  );

  @override
  ConsumerState<PortForwardPage> createState() => _PortForwardPageState();
}

final class _PortForwardPageState extends ConsumerState<PortForwardPage> {
  final _stateKey = Object();
  late final PortForwardNotifier _notifier;
  final _searchCtrl = TextEditingController();
  bool _editorDirty = false;
  Object? _editorTarget;
  GlobalKey _editorKey = GlobalKey();

  _PortForwardListState get _ui => ref.read(_portForwardListProvider(_stateKey));

  _PortForwardListNotifier get _uiNotifier =>
      ref.read(_portForwardListProvider(_stateKey).notifier);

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
  void initState() {
    super.initState();
    _notifier = ref.read(portForwardProvider(widget.args.spi.id).notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showBetaWarning();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showBetaWarning() {
    if (!Feature.portForward.beta) return;
    if (Stores.setting.portForwardBetaWarned.fetch()) return;
    final noMoreKey = Object();
    context.showSheet(
      title: libL10n.attention,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(context.l10n.betaTip)),
          UIs.height13,
          Consumer(
            builder: (context, sheetRef, _) {
              final noMore = sheetRef.watch(_boolFlagProvider(noMoreKey));
              return Row(
                children: [
                  Checkbox(
                    value: noMore,
                    onChanged: (v) {
                      final next = v ?? false;
                      sheetRef
                          .read(_boolFlagProvider(noMoreKey).notifier)
                          .set(next);
                      Stores.setting.portForwardBetaWarned.put(next);
                    },
                  ),
                  Expanded(child: Text(l10n.noPromptAgain)),
                ],
              );
            },
          ),
        ],
      ),
      actions: [Btnx.ok],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(_portForwardListProvider(_stateKey));
    final state = ref.watch(portForwardProvider(widget.args.spi.id));
    final configs = state.configs;
    final needle = ui.query.trim().toLowerCase();
    final filtered = [
      for (final config in configs)
        if (needle.isEmpty ||
            config.name.toLowerCase().contains(needle) ||
            config.displayAddr.toLowerCase().contains(needle))
          config,
    ];

    PortForwardConfig? activeConfig;
    if (ui.selected case final String id) {
      activeConfig = configs.firstWhereOrNull((c) => c.id == id);
      if (activeConfig == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _uiNotifier.clearSelectedIf(id);
        });
      }
    }

    // What forwards it can make, not the whole state: the status poll
    // replaces that every few seconds.
    final (:kinds, :listenUnavailable) = ref.watch(
      serverProvider(widget.args.spi.id).select(
        (s) => (
          kinds: portForwardKinds(s),
          listenUnavailable: portForwardUnavailable(s, listen: true),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, cons) {
        final wide = cons.maxWidth >= 720;
        final isCreating = ui.selected == _newForward;
        final detailConfig = isCreating
            ? null
            : (activeConfig ??
                  (needle.isEmpty ? configs.firstOrNull : filtered.firstOrNull));
        final editor = _buildInlineEditor(
          context,
          state: state,
          selected: detailConfig,
          isCreating: isCreating,
          kinds: kinds,
          listenUnavailable: listenUnavailable,
        );
        return Scaffold(
          appBar: CustomAppBar(
            title: TwoLineText(
              // The word rather than `portForwardBetaTitle`, whose `(Beta)`
              // suffix the mark beside it now says — and says in the same shape
              // on every page that carries one.
              up: libL10n.portForward,
              down: widget.args.spi.name,
              mark: Feature.portForward.mark(tip: context.l10n.betaTip),
            ),
            actions: [
              if (!wide) ...[
                Btn.icon(
                  text: libL10n.add,
                  icon: const Icon(Icons.add, size: 19),
                  onTap: () => _onAdd(wide: false),
                ),
                const SizedBox(width: 4),
              ],
            ],
            bottom: wide
                ? PreferredSize(
                    preferredSize: const Size.fromHeight(Hairline.thickness),
                    child: Divider(
                      height: Hairline.thickness,
                      thickness: Hairline.thickness,
                      color: Hairline.color(context),
                    ),
                  )
                : null,
          ),
          body: SafeArea(
            bottom: false,
            child: wide
                ? _buildWide(
                    context,
                    query: ui.query,
                    state: state,
                    filtered: filtered,
                    selected: detailConfig,
                    isCreating: isCreating,
                    editor: editor,
                  )
                : _buildNarrowWithDraft(
                    context,
                    ui.query,
                    state,
                    filtered,
                    editor,
                    isCreating,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildNarrowWithDraft(
    BuildContext context,
    String rawQuery,
    PortForwardState state,
    List<PortForwardConfig> filtered,
    Widget? editor,
    bool isCreating,
  ) {
    final narrow = _buildNarrow(context, rawQuery, state, filtered);
    if (editor == null || (!_editorDirty && !isCreating)) return narrow;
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

  Widget? _buildInlineEditor(
    BuildContext context, {
    required PortForwardState state,
    required PortForwardConfig? selected,
    required bool isCreating,
    required ({bool relay, bool listen}) kinds,
    required String? listenUnavailable,
  }) {
    if (!isCreating && selected == null) return null;
    final target = isCreating ? _newForward : selected!.id;
    return SingleChildScrollView(
      padding: context.padBottom(const EdgeInsets.fromLTRB(20, 14, 20, 32)),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: _PortForwardEditorForm(
            key: _keyForEditor(target),
            existing: isCreating ? null : selected,
            status: isCreating || selected == null
                ? null
                : state.activeForwards[selected.id],
            serverId: widget.args.spi.id,
            kinds: kinds,
            listenUnavailable: listenUnavailable,
            inline: true,
            onDirtyChanged: (dirty) {
              _editorDirty = dirty;
              if (dirty && !isCreating && selected != null) {
                _uiNotifier.selectIfUnset(selected.id);
              }
            },
            onSave: (config) async {
              final selectionAtStart = _ui.selected;
              await _saveConfig(isCreating ? null : selected, config);
              if (!mounted) return;
              Toast.success(libL10n.saved);
              final stillPresent = ref
                  .read(portForwardProvider(widget.args.spi.id))
                  .configs
                  .any((c) => c.id == config.id);
              if (_ui.selected == selectionAtStart && stillPresent) {
                _selectTarget(config.id);
              }
            },
            onDelete: isCreating || selected == null
                ? null
                : () => _onDelete(selected),
            onCopyLocal: isCreating || selected == null
                ? null
                : () => _copyLocalAddress(selected),
            onToggle: isCreating || selected == null
                ? null
                : () => _notifier.toggleForward(selected.id),
          ),
        ),
      ),
    );
  }

  Widget _buildWide(
    BuildContext context, {
    required String query,
    required PortForwardState state,
    required List<PortForwardConfig> filtered,
    required PortForwardConfig? selected,
    required bool isCreating,
    required Widget? editor,
  }) {
    final trimmedQuery = query.trim();
    final needle = trimmedQuery.toLowerCase();
    final scheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: Column(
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
                        onTap: () => _onAdd(wide: true),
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
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: EmptyMark(
                          icon: needle.isEmpty
                              ? Icons.compare_arrows
                              : Icons.search_off,
                          label: needle.isEmpty ? libL10n.empty : trimmedQuery,
                        ),
                      )
                    : ListView.builder(
                        padding: context.padBottom(
                          const EdgeInsets.fromLTRB(8, 8, 8, 16),
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final config = filtered[index];
                          final status = state.activeForwards[config.id];
                          final isActive = status?.isActive ?? false;
                          final hasError = status?.error != null;
                          final isSelected =
                              !isCreating && selected?.id == config.id;
                          return StatusSideTile(
                            selected: isSelected,
                            useSidebarTheme: true,
                            outerPadding: const EdgeInsets.symmetric(
                              vertical: 1.5,
                            ),
                            onTap: () => _selectTarget(config.id),
                            dotColor: hasError
                                ? scheme.error
                                : isActive
                                ? Colors.green
                                : scheme.outlineVariant,
                            title: config.name,
                            inlineBadge: _DirectionBadge(type: config.type),
                            subtitle: config.displayAddr,
                            monoSubtitle: true,
                            trailingAction: SwitchX(
                              value: isActive,
                              onChanged: (_) =>
                                  _notifier.toggleForward(config.id),
                            ),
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
          color: Hairline.color(context),
        ),
        Expanded(
          child: editor ?? _buildEmpty(wide: true),
        ),
      ],
    );
  }

  Widget _buildNarrow(
    BuildContext context,
    String rawQuery,
    PortForwardState state,
    List<PortForwardConfig> filtered,
  ) {
    final configs = state.configs;
    if (configs.isEmpty) {
      return _buildEmpty(wide: false);
    }
    final query = rawQuery.trim();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(13, 8, 13, 4),
          child: SearchPill(
            controller: _searchCtrl,
            hint: libL10n.search,
            compact: true,
            onChanged: _uiNotifier.setQuery,
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: context.padBottom(const EdgeInsets.all(24)),
                        child: Center(
                          child: EmptyMark(
                            icon: Icons.search_off,
                            label: query,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  padding: context.padBottom(
                    const EdgeInsets.symmetric(vertical: 4),
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final config = filtered[index];
                    final status = state.activeForwards[config.id];
                    return _buildConfigTile(config, status);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildEmpty({required bool wide}) {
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
                    Icons.compare_arrows,
                    size: 48,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                  ),
                  const SizedBox(height: 12),
                  Text(libL10n.empty, style: UIs.textGrey),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.portForward_startPrompt,
                    style: UIs.text13Grey,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    onPressed: () => _onAdd(wide: wide),
                    icon: const Icon(Icons.add, size: 18),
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

  Widget _buildConfigTile(PortForwardConfig config, PortForwardStatus? status) {
    final isActive = status?.isActive ?? false;
    final hasError = status?.error != null;
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      onTap: () => _onEdit(config),
      leading: Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: hasError
              ? colorScheme.error
              : isActive
              ? Colors.green
              : colorScheme.outlineVariant,
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              config.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          _DirectionBadge(type: config.type),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            config.displayAddr,
            style: UIs.text13Grey.copyWith(fontFamily: 'monospace'),
          ),
          if (hasError)
            Text(
              status!.error!,
              style: TextStyle(color: colorScheme.error, fontSize: 12),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchX(
            value: isActive,
            onChanged: (_) => _notifier.toggleForward(config.id),
          ),
          ContextMenuButton(
            tooltip: libL10n.more,
            actions: () => [
              ContextMenuAction(
                text: libL10n.copy,
                icon: Icons.copy_outlined,
                onTap: () => _copyLocalAddress(config),
              ),
              ContextMenuAction(
                text: libL10n.edit,
                icon: Icons.edit_outlined,
                onTap: () => _onEdit(config),
              ),
              ContextMenuAction(
                text: libL10n.delete,
                icon: Icons.delete_outline,
                destructive: true,
                onTap: () => _onDelete(config),
              ),
            ],
          ),
        ],
      ),
      isThreeLine: hasError,
    ).cardx.paddingSymmetric(horizontal: 13, vertical: 4);
  }

  String _formatHostPort(String host, int port) {
    final trimmed = host.trim();
    if (trimmed.contains(':') && !trimmed.startsWith('[')) {
      return '[$trimmed]:$port';
    }
    return '$trimmed:$port';
  }

  Future<void> _copyLocalAddress(PortForwardConfig config) async {
    final addr = config.type == PortForwardType.remote
        ? _formatHostPort(
            config.remoteHost ?? '127.0.0.1',
            config.remotePort ?? config.localPort,
          )
        : _formatHostPort(config.localHost ?? '127.0.0.1', config.localPort);
    await Clipboard.setData(ClipboardData(text: addr));
    Toast.success(libL10n.success);
  }

  void _onAdd({required bool wide}) {
    if (wide) {
      _selectTarget(_newForward);
    } else {
      _showConfigSheet(null);
    }
  }

  void _onEdit(PortForwardConfig config) {
    _showConfigSheet(config);
  }

  Future<void> _onDelete(PortForwardConfig config) async {
    final sure = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(context.l10n.portForward_deleteConfirmFmt(config.name)),
      actions: Btnx.cancelOk,
    );
    if (sure == true) {
      await _notifier.removeConfig(config.id);
      if (mounted && _ui.selected == config.id) {
        _selectTarget(null);
      }
    }
  }

  Future<void> _saveConfig(
    PortForwardConfig? existing,
    PortForwardConfig config,
  ) async {
    if (existing == null) {
      _notifier.addConfig(config);
    } else {
      final wasActive =
          ref
              .read(portForwardProvider(widget.args.spi.id))
              .activeForwards[existing.id]
              ?.isActive ??
          false;
      await _notifier.updateConfig(existing, config);
      if (wasActive) {
        await _notifier.startForward(config.id);
      }
    }
  }

  void _showConfigSheet(PortForwardConfig? existing) {
    final server = ref.read(serverProvider(widget.args.spi.id));
    showResizableSheet<void>(
      context,
      restLimit: SheetScaffold.restLimit,
      builder: (ctx) => _PortForwardConfigSheet(
        existing: existing,
        serverId: widget.args.spi.id,
        kinds: portForwardKinds(server),
        listenUnavailable: portForwardUnavailable(server, listen: true),
        onSave: (config) => _saveConfig(existing, config),
      ),
    );
  }
}

final class _DirectionBadge extends StatelessWidget {
  const _DirectionBadge({required this.type});

  final PortForwardType type;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (label, bg, fg) = switch (type) {
      PortForwardType.local => (
        libL10n.local,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      PortForwardType.remote => (
        libL10n.remote,
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      PortForwardType.dynamic => (
        'SOCKS5',
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
    };
    return SidePillBadge(
      label: label,
      backgroundColor: bg,
      foregroundColor: fg,
    );
  }
}

class _PortForwardConfigSheet extends ConsumerStatefulWidget {
  final PortForwardConfig? existing;
  final String serverId;
  final ({bool relay, bool listen}) kinds;
  final String? listenUnavailable;
  final Future<void> Function(PortForwardConfig config) onSave;

  const _PortForwardConfigSheet({
    required this.existing,
    required this.serverId,
    required this.kinds,
    required this.listenUnavailable,
    required this.onSave,
  });

  @override
  ConsumerState<_PortForwardConfigSheet> createState() =>
      _PortForwardConfigSheetState();
}

class _PortForwardConfigSheetState
    extends ConsumerState<_PortForwardConfigSheet> {
  final _formKey = GlobalKey<_PortForwardEditorFormState>();
  final _savingKey = Object();

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(_boolFlagProvider(_savingKey));
    return SheetScaffold(
      title: Text(widget.existing == null ? libL10n.add : libL10n.edit),
      actions: [
        Btn.cancel(),
        Btn.ok(
          onTap: saving ? null : () => _formKey.currentState?.submit(),
        ),
      ],
      child: SingleChildScrollView(
        child: _PortForwardEditorForm(
          key: _formKey,
          existing: widget.existing,
          serverId: widget.serverId,
          kinds: widget.kinds,
          listenUnavailable: widget.listenUnavailable,
          inline: false,
          onSavingChanged: (next) {
            if (mounted && ref.read(_boolFlagProvider(_savingKey)) != next) {
              ref.read(_boolFlagProvider(_savingKey).notifier).set(next);
            }
          },
          onSave: (config) async {
            await widget.onSave(config);
            if (context.mounted) context.popSheet();
          },
        ),
      ),
    );
  }
}

class _PortForwardEditorForm extends ConsumerStatefulWidget {
  final PortForwardConfig? existing;
  final PortForwardStatus? status;
  final String serverId;

  /// Which kinds the server can make — see [portForwardKinds].
  final ({bool relay, bool listen}) kinds;

  /// Why a remote forward cannot be made here, or null — see
  /// [portForwardUnavailable].
  final String? listenUnavailable;
  final bool inline;
  final Future<void> Function(PortForwardConfig config) onSave;
  final ValueChanged<bool>? onSavingChanged;
  final ValueChanged<bool>? onDirtyChanged;
  final VoidCallback? onDelete;
  final VoidCallback? onCopyLocal;
  final VoidCallback? onToggle;

  const _PortForwardEditorForm({
    super.key,
    required this.existing,
    this.status,
    required this.serverId,
    required this.kinds,
    required this.listenUnavailable,
    required this.inline,
    required this.onSave,
    this.onSavingChanged,
    this.onDirtyChanged,
    this.onDelete,
    this.onCopyLocal,
    this.onToggle,
  });

  @override
  ConsumerState<_PortForwardEditorForm> createState() =>
      _PortForwardEditorFormState();
}

class _PortForwardEditorFormState
    extends ConsumerState<_PortForwardEditorForm> {
  late final _PortForwardFormKey _formStateKey;
  late final TextEditingController nameController;
  late final TextEditingController localHostController;
  late final TextEditingController localPortController;
  late final TextEditingController remoteHostController;
  late final TextEditingController remotePortController;
  late String _baselineName;
  late String _baselineLocalHost;
  late String _baselineLocalPort;
  late String _baselineRemoteHost;
  late String _baselineRemotePort;
  late PortForwardType _baselineType;
  bool _lastReportedDirty = false;

  _PortForwardFormState get _form =>
      ref.read(_portForwardFormProvider(_formStateKey));

  _PortForwardFormNotifier get _formNotifier =>
      ref.read(_portForwardFormProvider(_formStateKey).notifier);

  bool get _hasUnsavedEdits =>
      nameController.text != _baselineName ||
      localHostController.text != _baselineLocalHost ||
      localPortController.text != _baselineLocalPort ||
      remoteHostController.text != _baselineRemoteHost ||
      remotePortController.text != _baselineRemotePort ||
      _form.type != _baselineType;

  bool _syncing = false;

  void _notifyDirty({bool? forceDirty}) {
    if (_syncing) return;
    final dirty = forceDirty ?? _hasUnsavedEdits;
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    widget.onDirtyChanged?.call(dirty);
  }

  void _recordBaseline(PortForwardConfig? cfg) {
    _baselineName = cfg?.name ?? '';
    _baselineLocalHost = cfg?.localHost ?? '127.0.0.1';
    _baselineLocalPort = cfg?.localPort.toString() ?? '';
    _baselineRemoteHost = cfg?.remoteHost ?? '';
    _baselineRemotePort = cfg?.remotePort?.toString() ?? '';
    _baselineType = cfg?.type ?? PortForwardType.local;
  }

  void _syncFromExisting(PortForwardConfig? cfg, {bool fromUpdate = false}) {
    _recordBaseline(cfg);
    _syncing = true;
    try {
      nameController.text = _baselineName;
      localHostController.text = _baselineLocalHost;
      localPortController.text = _baselineLocalPort;
      remoteHostController.text = _baselineRemoteHost;
      remotePortController.text = _baselineRemotePort;
    } finally {
      _syncing = false;
    }
    final targetType = _baselineType;
    if (fromUpdate) {
      _notifyDirty(forceDirty: false);
      Future.microtask(() {
        if (!mounted) return;
        _formNotifier.setType(targetType);
      });
    } else {
      _formNotifier.setType(targetType);
      _notifyDirty();
    }
  }

  @override
  void initState() {
    super.initState();
    _recordBaseline(widget.existing);
    _formStateKey = (key: Object(), initialType: _baselineType);
    nameController = TextEditingController(text: _baselineName);
    localHostController = TextEditingController(text: _baselineLocalHost);
    localPortController = TextEditingController(text: _baselineLocalPort);
    remoteHostController = TextEditingController(text: _baselineRemoteHost);
    remotePortController = TextEditingController(text: _baselineRemotePort);
    nameController.addListener(_notifyDirty);
    localHostController.addListener(_notifyDirty);
    localPortController.addListener(_notifyDirty);
    remoteHostController.addListener(_notifyDirty);
    remotePortController.addListener(_notifyDirty);
  }

  @override
  void didUpdateWidget(covariant _PortForwardEditorForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.existing?.id != oldWidget.existing?.id) {
      _syncFromExisting(widget.existing, fromUpdate: true);
    } else if (widget.existing != oldWidget.existing && !_hasUnsavedEdits) {
      _syncFromExisting(widget.existing, fromUpdate: true);
    }
  }

  @override
  void dispose() {
    nameController.removeListener(_notifyDirty);
    localHostController.removeListener(_notifyDirty);
    localPortController.removeListener(_notifyDirty);
    remoteHostController.removeListener(_notifyDirty);
    remotePortController.removeListener(_notifyDirty);
    nameController.dispose();
    localHostController.dispose();
    localPortController.dispose();
    remoteHostController.dispose();
    remotePortController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(_portForwardFormProvider(_formStateKey));
    final scheme = Theme.of(context).colorScheme;
    final status = widget.status;
    final isActive = status?.isActive ?? false;
    final error = status?.error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.inline) ...[
          Row(
            children: [
              Expanded(
                child: GroupTitle(
                  widget.existing == null ? libL10n.add : libL10n.edit,
                ),
              ),
              if (widget.existing != null && widget.onToggle != null) ...[
                const SizedBox(width: 8),
                SwitchX(
                  value: isActive,
                  onChanged: (_) => widget.onToggle!(),
                ),
              ],
            ],
          ),
          if (error != null) ...[
            CardX(
              color: scheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 17,
                      color: scheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        error,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
        ],
        Input(
          controller: nameController,
          label: libL10n.name,
          hint: libL10n.name,
        ),
        const SizedBox(height: 8),
        _buildTypeSelector(form.type),
        // Only an agent-led server can lack one, SSH always listens: the
        // agent refuses this link.
        if (widget.listenUnavailable case final reason?) ...[
          const SizedBox(height: 5),
          Text(reason, style: UIs.text12Grey),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 5,
              child: Input(
                controller: localHostController,
                label: _localHostHint,
                hint: '127.0.0.1',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: Input(
                controller: localPortController,
                label: _localPortHint,
                hint: '8080',
                type: TextInputType.number,
              ),
            ),
          ],
        ),
        if (form.type != PortForwardType.dynamic) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Input(
                  controller: remoteHostController,
                  label: _remoteHostHint(form.type),
                  hint: '127.0.0.1',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Input(
                  controller: remotePortController,
                  label: _remotePortHint(form.type),
                  hint: '80',
                  type: TextInputType.number,
                ),
              ),
            ],
          ),
        ],
        if (widget.inline) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              FilledButton(
                onPressed: form.saving ? null : submit,
                child: form.saving
                    ? const SizedLoading(
                        15,
                        padding: 0,
                        builder: SizedLoading.circularBuilder,
                      )
                    : Text(libL10n.save),
              ),
              if (widget.onCopyLocal != null) ...[
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: widget.onCopyLocal,
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: Text(libL10n.copy),
                ),
              ],
              const Spacer(),
              if (widget.onDelete != null)
                Btn.icon(
                  text: libL10n.delete,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: scheme.error,
                  ),
                  onTap: widget.onDelete,
                ),
            ],
          ),
        ],
      ],
    );
  }

  String get _localHostHint => context.l10n.portForward_localHost;

  String get _localPortHint => context.l10n.portForward_localPort;

  String _remoteHostHint(PortForwardType type) =>
      type == PortForwardType.dynamic ? '' : context.l10n.portForward_remoteHost;

  String _remotePortHint(PortForwardType type) =>
      type == PortForwardType.dynamic ? '' : context.l10n.portForward_remotePort;

  bool _kindAllowed(PortForwardType type) => switch (type) {
    PortForwardType.local || PortForwardType.dynamic => widget.kinds.relay,
    PortForwardType.remote => widget.kinds.listen,
  };

  Widget _buildTypeSelector(PortForwardType selectedType) {
    return SegmentedTabs<PortForwardType>(
      expand: true,
      segments: [
        if (widget.kinds.relay || selectedType == PortForwardType.local)
          SegmentedTab(
            value: PortForwardType.local,
            label: libL10n.local,
            icon: Icons.arrow_forward,
          ),
        if (widget.kinds.listen || selectedType == PortForwardType.remote)
          SegmentedTab(
            value: PortForwardType.remote,
            label: libL10n.remote,
            icon: Icons.arrow_back,
          ),
        if (widget.kinds.relay || selectedType == PortForwardType.dynamic)
          const SegmentedTab(
            value: PortForwardType.dynamic,
            label: 'SOCKS5',
            icon: Icons.hub,
          ),
      ],
      selected: selectedType,
      onSelected: (next) {
        if (!_kindAllowed(next)) return;
        _formNotifier.setType(next);
        _notifyDirty();
      },
    );
  }

  Future<void> submit() async {
    if (_form.saving) return;
    _formNotifier.setSaving(true);
    widget.onSavingChanged?.call(true);
    try {
      final selectedType = _form.type;
      final name = nameController.text.trim();
      final localHost = localHostController.text.trim();
      final localPort = int.tryParse(localPortController.text.trim()) ?? 0;
      final remoteHost = remoteHostController.text.trim();
      final remotePort = int.tryParse(remotePortController.text.trim()) ?? 0;

      if (name.isEmpty ||
          localHost.isEmpty ||
          localPort <= 0 ||
          localPort > 65535) {
        if (mounted) Toast.show(libL10n.invalid);
        return;
      }

      if (selectedType != PortForwardType.dynamic) {
        if (remoteHost.isEmpty || remotePort <= 0 || remotePort > 65535) {
          if (mounted) Toast.show(libL10n.invalid);
          return;
        }
      }

      final config = PortForwardConfig(
        id: widget.existing?.id ?? ShortId.generate(),
        serverId: widget.serverId,
        name: name,
        type: selectedType,
        localHost: localHost,
        localPort: localPort,
        remoteHost: selectedType == PortForwardType.dynamic ? null : remoteHost,
        remotePort: selectedType == PortForwardType.dynamic ? null : remotePort,
      );

      await widget.onSave(config);
      if (mounted) {
        _syncFromExisting(config);
      }
    } catch (e, s) {
      Loggers.app.warning('PortForward save failed', e, s);
      if (mounted) Toast.error(libL10n.fail);
    } finally {
      if (mounted) _formNotifier.setSaving(false);
      widget.onSavingChanged?.call(false);
    }
  }
}
