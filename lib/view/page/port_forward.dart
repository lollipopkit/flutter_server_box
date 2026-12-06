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
import 'package:server_box/view/widget/status/server_side_tile.dart';

const _newForward = #newForward;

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
  late final PortForwardNotifier _notifier;

  /// Selected rule id in wide split view, [_newForward] when creating inline,
  /// or null to default to the first rule.
  Object? _selected;

  @override
  void initState() {
    super.initState();
    _notifier = ref.read(portForwardProvider(widget.args.spi.id).notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showBetaWarning();
    });
  }

  void _showBetaWarning() {
    if (!Feature.portForward.beta) return;
    if (Stores.setting.portForwardBetaWarned.fetch()) return;
    var noMore = false;
    context.showSheet(
      title: libL10n.attention,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(context.l10n.betaTip)),
          UIs.height13,
          StatefulBuilder(
            builder: (context, setState) {
              return Row(
                children: [
                  Checkbox(
                    value: noMore,
                    onChanged: (v) {
                      setState(() => noMore = v ?? false);
                      Stores.setting.portForwardBetaWarned.put(noMore);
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
    final state = ref.watch(portForwardProvider(widget.args.spi.id));
    final configs = state.configs;

    PortForwardConfig? activeConfig;
    if (_selected case final String id) {
      activeConfig = configs.firstWhereOrNull((c) => c.id == id);
      if (activeConfig == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _selected == id) setState(() => _selected = null);
        });
      }
    }

    return LayoutBuilder(
      builder: (context, cons) {
        final wide = cons.maxWidth >= 720;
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
              Btn.icon(
                text: libL10n.add,
                icon: const Icon(Icons.add, size: 19),
                onTap: () => _onAdd(wide: wide),
              ),
              const SizedBox(width: 4),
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
          body: wide
              ? _buildWide(
                  context,
                  state: state,
                  selected: _selected == _newForward
                      ? null
                      : (activeConfig ?? configs.firstOrNull),
                  isCreating: _selected == _newForward,
                )
              : _buildNarrow(context, state),
        );
      },
    );
  }

  Widget _buildWide(
    BuildContext context, {
    required PortForwardState state,
    required PortForwardConfig? selected,
    required bool isCreating,
  }) {
    final configs = state.configs;
    final server = ref.watch(serverProvider(widget.args.spi.id));
    final kinds = portForwardKinds(server);
    final listenUnavailable = portForwardUnavailable(server, listen: true);
    final scheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 300,
          child: configs.isEmpty
              ? Center(
                  child: EmptyMark(
                    icon: Icons.compare_arrows,
                    label: libL10n.empty,
                  ),
                )
              : ListView.builder(
                  padding: context.padBottom(
                    const EdgeInsets.fromLTRB(8, 8, 8, 16),
                  ),
                  itemCount: configs.length,
                  itemBuilder: (context, index) {
                    final config = configs[index];
                    final status = state.activeForwards[config.id];
                    final isActive = status?.isActive ?? false;
                    final hasError = status?.error != null;
                    final isSelected = !isCreating && selected?.id == config.id;
                    return StatusSideTile(
                      selected: isSelected,
                      useSidebarTheme: true,
                      outerPadding: const EdgeInsets.symmetric(vertical: 1.5),
                      onTap: () => setState(() => _selected = config.id),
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
                        onChanged: (_) => _notifier.toggleForward(config.id),
                      ),
                    );
                  },
                ),
        ),
        VerticalDivider(
          width: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
        Expanded(
          child: isCreating || selected != null
              ? SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: _PortForwardEditorForm(
                        key: ValueKey(
                          isCreating ? 'new-forward' : 'forward-${selected!.id}',
                        ),
                        existing: isCreating ? null : selected,
                        status: isCreating || selected == null
                            ? null
                            : state.activeForwards[selected.id],
                        serverId: widget.args.spi.id,
                        kinds: kinds,
                        listenUnavailable: listenUnavailable,
                        inline: true,
                        onSave: (config) async {
                          await _saveConfig(
                            isCreating ? null : selected,
                            config,
                          );
                          if (!mounted) return;
                          Toast.success(libL10n.saved);
                          setState(() => _selected = config.id);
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
                )
              : _buildEmpty(wide: true),
        ),
      ],
    );
  }

  Widget _buildNarrow(BuildContext context, PortForwardState state) {
    final configs = state.configs;
    if (configs.isEmpty) {
      return _buildEmpty(wide: false);
    }

    return ListView.builder(
      padding: context.padBottom(const EdgeInsets.symmetric(vertical: 8)),
      itemCount: configs.length,
      itemBuilder: (context, index) {
        final config = configs[index];
        final status = state.activeForwards[config.id];
        return _buildConfigTile(config, status);
      },
    );
  }

  Widget _buildEmpty({required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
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
    );
  }

  Widget _buildConfigTile(PortForwardConfig config, PortForwardStatus? status) {
    final isActive = status?.isActive ?? false;
    final hasError = status?.error != null;
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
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

  Future<void> _copyLocalAddress(PortForwardConfig config) async {
    final addr = '${config.localHost ?? '127.0.0.1'}:${config.localPort}';
    await Clipboard.setData(ClipboardData(text: addr));
    Toast.success(libL10n.success);
  }

  void _onAdd({required bool wide}) {
    if (wide) {
      setState(() => _selected = _newForward);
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
      if (mounted && _selected == config.id) {
        setState(() => _selected = null);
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

class _PortForwardConfigSheet extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final formKey = GlobalKey<_PortForwardEditorFormState>();
    return SheetScaffold(
      title: Text(existing == null ? libL10n.add : libL10n.edit),
      actions: [
        Btn.cancel(),
        Btn.ok(onTap: () => formKey.currentState?.submit()),
      ],
      child: SingleChildScrollView(
        child: _PortForwardEditorForm(
          key: formKey,
          existing: existing,
          serverId: serverId,
          kinds: kinds,
          listenUnavailable: listenUnavailable,
          inline: false,
          onSave: (config) async {
            await onSave(config);
            if (context.mounted) context.popSheet();
          },
        ),
      ),
    );
  }
}

class _PortForwardEditorForm extends StatefulWidget {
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
    this.onDelete,
    this.onCopyLocal,
    this.onToggle,
  });

  @override
  State<_PortForwardEditorForm> createState() => _PortForwardEditorFormState();
}

class _PortForwardEditorFormState extends State<_PortForwardEditorForm> {
  late final TextEditingController nameController;
  late final TextEditingController localHostController;
  late final TextEditingController localPortController;
  late final TextEditingController remoteHostController;
  late final TextEditingController remotePortController;
  late PortForwardType _selectedType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.existing?.name ?? '');
    localHostController = TextEditingController(
      text: widget.existing?.localHost ?? '127.0.0.1',
    );
    localPortController = TextEditingController(
      text: widget.existing?.localPort.toString() ?? '',
    );
    remoteHostController = TextEditingController(
      text: widget.existing?.remoteHost ?? '',
    );
    remotePortController = TextEditingController(
      text: widget.existing?.remotePort?.toString() ?? '',
    );
    _selectedType = widget.existing?.type ?? PortForwardType.local;
  }

  @override
  void dispose() {
    nameController.dispose();
    localHostController.dispose();
    localPortController.dispose();
    remoteHostController.dispose();
    remotePortController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
        _buildTypeSelector(),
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
        if (_selectedType != PortForwardType.dynamic) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Input(
                  controller: remoteHostController,
                  label: _remoteHostHint,
                  hint: '127.0.0.1',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Input(
                  controller: remotePortController,
                  label: _remotePortHint,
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
                onPressed: _saving ? null : submit,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(libL10n.save),
              ),
              if (widget.onCopyLocal != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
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

  String get _remoteHostHint => _selectedType == PortForwardType.dynamic
      ? ''
      : context.l10n.portForward_remoteHost;

  String get _remotePortHint => _selectedType == PortForwardType.dynamic
      ? ''
      : context.l10n.portForward_remotePort;

  Widget _buildTypeSelector() {
    return SegmentedButton<PortForwardType>(
      segments: [
        ButtonSegment(
          value: PortForwardType.local,
          enabled: widget.kinds.relay,
          label: Text(libL10n.local),
          icon: const Icon(Icons.arrow_forward, size: 16),
        ),
        ButtonSegment(
          value: PortForwardType.remote,
          enabled: widget.kinds.listen,
          label: Text(libL10n.remote),
          icon: const Icon(Icons.arrow_back, size: 16),
        ),
        ButtonSegment(
          value: PortForwardType.dynamic,
          enabled: widget.kinds.relay,
          label: const Text('SOCKS5'),
          icon: const Icon(Icons.hub, size: 16),
        ),
      ],
      selected: {_selectedType},
      onSelectionChanged: (selection) {
        setState(() {
          _selectedType = selection.first;
        });
      },
    );
  }

  Future<void> submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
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

      if (_selectedType != PortForwardType.dynamic) {
        if (remoteHost.isEmpty || remotePort <= 0 || remotePort > 65535) {
          if (mounted) Toast.show(libL10n.invalid);
          return;
        }
      }

      final config = PortForwardConfig(
        id: widget.existing?.id ?? ShortId.generate(),
        serverId: widget.serverId,
        name: name,
        type: _selectedType,
        localHost: localHost,
        localPort: localPort,
        remoteHost: _selectedType == PortForwardType.dynamic
            ? null
            : remoteHost,
        remotePort: _selectedType == PortForwardType.dynamic
            ? null
            : remotePort,
      );

      await widget.onSave(config);
    } catch (e, s) {
      Loggers.app.warning('PortForward save failed', e, s);
      if (mounted) Toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
