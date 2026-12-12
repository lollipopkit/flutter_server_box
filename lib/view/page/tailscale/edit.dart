import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh_discovery/tailscale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/route/topology.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';
import 'package:server_box/view/widget/tailscale_peers_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared status label + badge tint for a [TailscaleNodeState].
(String label, Color? bg, Color? fg) tailscaleStatusBadgeStyle(
  BuildContext context,
  TailscaleNodeState runtime,
) {
  final isDark = context.isDark;
  final scheme = Theme.of(context).colorScheme;
  return switch (runtime.state) {
    TailscaleBackendState.running => (
      l10n.tailscaleStateConnected,
      (isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D)).withValues(
        alpha: 0.15,
      ),
      isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
    ),
    TailscaleBackendState.starting => (
      l10n.tailscaleStateConnecting,
      (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8)).withValues(
        alpha: 0.15,
      ),
      isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    ),
    TailscaleBackendState.needsLogin => (
      l10n.tailscaleStateNeedsLogin,
      (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB86200)).withValues(
        alpha: 0.16,
      ),
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB86200),
    ),
    TailscaleBackendState.needsMachineAuth => (
      l10n.tailscaleStateNeedsApproval,
      (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB86200)).withValues(
        alpha: 0.16,
      ),
      isDark ? const Color(0xFFFBBF24) : const Color(0xFFB86200),
    ),
    TailscaleBackendState.stopped || TailscaleBackendState.noState => (
      l10n.tailscaleStateDisconnected,
      scheme.surfaceContainerHigh,
      scheme.onSurfaceVariant,
    ),
  };
}

final class TailscaleAccountEditPageArgs {
  /// The account being edited, or null to create one.
  final TailscaleAccount? account;
  final bool embedded;
  final ValueChanged<TailscaleAccount>? onSaved;
  final VoidCallback? onDeleted;
  final ValueChanged<bool>? onDirtyChanged;
  final void Function(BuildContext context, Spi spi)? onOpenServer;

  const TailscaleAccountEditPageArgs({
    this.account,
    this.embedded = false,
    this.onSaved,
    this.onDeleted,
    this.onDirtyChanged,
    this.onOpenServer,
  });
}

/// Creates or edits one reusable userspace Tailscale / Headscale account.
///
/// Mirrors `SshProxyEditPage`'s header, embedded/standalone layout, and linked
/// servers section, with a top Session & Login Status card that stays visible
/// immediately after saving so the user can manually sign in and monitor live
/// connection state.
class TailscaleAccountEditPage extends ConsumerStatefulWidget {
  final TailscaleAccountEditPageArgs? args;

  const TailscaleAccountEditPage({super.key, this.args});

  @override
  ConsumerState<TailscaleAccountEditPage> createState() =>
      _TailscaleAccountEditPageState();

  static const route = AppRoute<TailscaleAccount?, TailscaleAccountEditPageArgs>(
    page: TailscaleAccountEditPage.new,
    path: '/tailscale/edit',
  );
}

class _TailscaleAccountEditPageState
    extends ConsumerState<TailscaleAccountEditPage> {
  static const _kInlinePeerLimit = 5;

  final _nameCtrl = TextEditingController();
  final _controlUrlCtrl = TextEditingController();
  final _hostnameCtrl = TextEditingController();
  final _authKeyCtrl = TextEditingController();
  final _authMode = ValueNotifier<TailscaleAuthMode>(
    TailscaleAuthMode.interactive,
  );
  final _ephemeral = ValueNotifier<bool>(false);
  final _busy = ValueNotifier<bool>(false);

  late final _notifier = ref.read(tailscaleAccountProvider.notifier);

  TailscaleAccount? _account;
  String _baselineName = '';
  String _baselineControlUrl = '';
  String _baselineHostname = '';
  TailscaleAuthMode _baselineAuthMode = TailscaleAuthMode.interactive;
  String _baselineAuthKey = '';
  bool _baselineEphemeral = false;
  bool _lastReportedDirty = false;
  bool _syncing = false;

  bool _hasLocalState = false;
  int _authKeyRevision = 0;
  StreamSubscription<(String, TailscaleNodeState)>? _stateSub;
  bool _wasRunning = false;
  TailscaleTailnetStatus? _peersStatus;
  bool _peersLoading = false;
  String? _peersError;
  int _peersGen = 0;
  TailscalePeerAddressKind _peerAddrKind = TailscalePeerAddressKind.ip;

  bool get _embedded => widget.args?.embedded ?? false;

  bool get _hasUnsavedEdits =>
      _nameCtrl.text != _baselineName ||
      _controlUrlCtrl.text != _baselineControlUrl ||
      _hostnameCtrl.text != _baselineHostname ||
      _authMode.value != _baselineAuthMode ||
      _authKeyCtrl.text != _baselineAuthKey ||
      _ephemeral.value != _baselineEphemeral;

  void _notifyDirty() {
    if (_syncing) return;
    final dirty = _hasUnsavedEdits;
    if (dirty == _lastReportedDirty) return;
    _lastReportedDirty = dirty;
    widget.args?.onDirtyChanged?.call(dirty);
    if (mounted) setState(() {});
  }

  void _syncFromAccount(TailscaleAccount? existing) {
    _syncing = true;
    try {
      _account = existing;
      _baselineName = existing?.name ?? '';
      _baselineControlUrl = existing?.controlUrl ?? '';
      _baselineHostname = existing?.hostname ?? '';
      _baselineAuthMode = existing?.authMode ?? TailscaleAuthMode.interactive;
      _baselineAuthKey = existing?.authKey ?? '';
      _baselineEphemeral = existing?.ephemeral ?? false;

      _nameCtrl.text = _baselineName;
      _controlUrlCtrl.text = _baselineControlUrl;
      _hostnameCtrl.text = _baselineHostname;
      _authMode.value = _baselineAuthMode;
      _authKeyCtrl.text = _baselineAuthKey;
      _ephemeral.value = _baselineEphemeral;
      _authKeyRevision++;
    } finally {
      _syncing = false;
    }
    _notifyDirty();
    _attachStateWatch(existing);
  }

  void _attachStateWatch(TailscaleAccount? existing) {
    unawaited(_stateSub?.cancel());
    _stateSub = null;
    _peersGen++;
    _peersStatus = null;
    _peersLoading = false;
    _peersError = null;
    _hasLocalState = false;
    if (existing == null) {
      _wasRunning = false;
      return;
    }
    _wasRunning = TailscaleManager.shared.stateOf(existing.id).isRunning;
    if (_wasRunning) {
      unawaited(_loadPeers(existing, notify: false));
    }
    _stateSub = TailscaleManager.shared.stateChanges.listen((event) {
      final current = _account;
      if (current == null || event.$1 != current.id) return;
      if (event.$2.isRunning && !_wasRunning) {
        _wasRunning = true;
        unawaited(_loadPeers(current));
      } else if (!event.$2.isRunning && _wasRunning) {
        _wasRunning = false;
        _peersGen++;
        if (mounted) {
          setState(() {
            _peersStatus = null;
            _peersLoading = false;
            _peersError = null;
          });
        }
      }
    });
    unawaited(_refreshLocalState());
  }

  @override
  void initState() {
    super.initState();
    _syncFromAccount(widget.args?.account);
    _nameCtrl.addListener(_notifyDirty);
    _controlUrlCtrl.addListener(_notifyDirty);
    _hostnameCtrl.addListener(_notifyDirty);
    _authKeyCtrl.addListener(_notifyDirty);
    _authMode.addListener(_notifyDirty);
    _ephemeral.addListener(_notifyDirty);
  }

  @override
  void didUpdateWidget(covariant TailscaleAccountEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.args?.account;
    final prev = oldWidget.args?.account;
    if (next?.id != prev?.id) {
      _syncFromAccount(next);
    } else if (next != null && next != prev && !_hasUnsavedEdits) {
      _syncFromAccount(next);
    }
  }

  Future<void> _refreshLocalState() async {
    final account = _account;
    if (account == null) return;
    final has = await TailscaleManager.shared.hasLocalState(account);
    if (!mounted || has == _hasLocalState) return;
    setState(() => _hasLocalState = has);
  }

  void _setState(VoidCallback fn) => setState(fn);

  @override
  void dispose() {
    _nameCtrl.removeListener(_notifyDirty);
    _controlUrlCtrl.removeListener(_notifyDirty);
    _hostnameCtrl.removeListener(_notifyDirty);
    _authKeyCtrl.removeListener(_notifyDirty);
    _authMode.removeListener(_notifyDirty);
    _ephemeral.removeListener(_notifyDirty);
    unawaited(_stateSub?.cancel());
    _nameCtrl.dispose();
    _controlUrlCtrl.dispose();
    _hostnameCtrl.dispose();
    _authKeyCtrl.dispose();
    _authMode.dispose();
    _ephemeral.dispose();
    _busy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = _account;
    final serversState = ref.watch(serversProvider);
    ref.watch(routeNodesProvider);
    final orderedServers = serversState.serverOrder.isEmpty
        ? serversState.servers.values
        : [
            for (final id in serversState.serverOrder) ?serversState.servers[id],
            for (final entry in serversState.servers.entries)
              if (!serversState.serverOrder.contains(entry.key)) entry.value,
          ];
    final impact = existing == null
        ? null
        : Stores.tailscaleAccount.deleteImpact(existing.id);
    final linkedServers = impact == null
        ? const <Spi>[]
        : [
            for (final spi in orderedServers)
              if (impact.affectedServerIds.contains(spi.id)) spi,
          ];
    final shared = linkedServers.length;

    final body = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: SafeArea(
        top: !_embedded,
        child: SingleChildScrollView(
          padding: _embedded
              ? const EdgeInsets.fromLTRB(20, 14, 20, 32)
              : const EdgeInsets.fromLTRB(17, 10, 17, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (existing != null) ...[
                    _buildRuntimeSection(context, existing),
                    const SizedBox(height: 6),
                  ],
                  if (shared > 1) ...[
                    ListTile(
                      leading: const Icon(Icons.groups_outlined),
                      title: Text(l10n.bmcAccountShared(shared)),
                    ).cardx,
                    const SizedBox(height: 6),
                  ],
                  Input(
                    controller: _nameCtrl,
                    label: libL10n.name,
                    icon: Icons.label_outline,
                    hint: 'personal',
                    suggestion: false,
                    autoFocus: existing == null && !_embedded,
                  ),
                  _authMode.listenVal(
                    (mode) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.login_outlined),
                          title: Text(l10n.tailscaleAuthMode),
                          trailing: ContextMenuButton(
                            actions: () => [
                              for (final item in TailscaleAuthMode.values)
                                ContextMenuAction(
                                  text: _authModeLabel(item),
                                  checked: item == mode,
                                  onTap: () => _authMode.value = item,
                                ),
                            ],
                            child: ContextMenuButton.value(
                              Text(_authModeLabel(mode)),
                            ),
                          ),
                        ).cardx,
                        if (mode == TailscaleAuthMode.authKey)
                          Input(
                            key: ValueKey('ts-auth-key-$_authKeyRevision'),
                            controller: _authKeyCtrl,
                            label: l10n.tailscaleAuthKey,
                            icon: Icons.vpn_key_outlined,
                            hint: 'tskey-auth-...',
                            obscureText: true,
                            onReveal: (_account?.hasAuthKey ?? false)
                                ? AppAuth.confirm
                                : null,
                            suggestion: false,
                          ),
                      ],
                    ),
                  ),
                  Input(
                    controller: _controlUrlCtrl,
                    label: l10n.tailscaleControlUrl,
                    icon: Icons.dns_outlined,
                    hint: 'https://controlplane.tailscale.com',
                    type: TextInputType.url,
                    suggestion: false,
                  ),
                  Input(
                    controller: _hostnameCtrl,
                    label: l10n.tailscaleHostname,
                    icon: Icons.badge_outlined,
                    hint: 'serverbox',
                    suggestion: false,
                  ),
                  _ephemeral.listenVal(
                    (val) => ListTile(
                      leading: const Icon(Icons.schedule_outlined),
                      title: Text(l10n.tailscaleEphemeral),
                      trailing: SwitchX(
                        value: val,
                        onChanged: (next) => _ephemeral.value = next,
                      ),
                      onTap: () => _ephemeral.value = !val,
                    ).cardx,
                  ),
                  if (existing != null) ...[
                    const SizedBox(height: 8),
                    GroupTitle('${libL10n.server} (${linkedServers.length})'),
                    _buildLinkedServers(context, linkedServers),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (_embedded) {
      return Scaffold(
        body: Column(
          children: [
            _buildEmbeddedHeader(context, existing, shared),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(existing == null ? libL10n.add : existing.name),
        actions: _buildHeaderActions(existing, shared),
      ),
      body: body,
    );
  }

  Widget _buildEmbeddedHeader(
    BuildContext context,
    TailscaleAccount? existing,
    int shared,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: CustomAppBar.appBarHeight,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: existing == null
                      ? Text(
                          '${libL10n.add} ${l10n.tailscaleAccounts}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : StreamBuilder<(String, TailscaleNodeState)>(
                          stream: TailscaleManager.shared.stateChanges.where(
                            (e) => e.$1 == existing.id,
                          ),
                          builder: (context, _) {
                            final runtime = TailscaleManager.shared.stateOf(
                              existing.id,
                            );
                            final (label, bg, fg) = tailscaleStatusBadgeStyle(
                              context,
                              runtime,
                            );
                            return Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    existing.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SidePillBadge(
                                  label: label,
                                  backgroundColor: bg,
                                  foregroundColor: fg,
                                ),
                              ],
                            );
                          },
                        ),
                ),
                ..._buildHeaderActions(existing, shared),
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

  List<Widget> _buildHeaderActions(TailscaleAccount? existing, int shared) {
    return [
      if (existing != null)
        Btn.icon(
          text: libL10n.delete,
          onTap: () => _onDelete(existing, shared),
          icon: const Icon(Icons.delete_outline, size: 18),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 8, 0),
        child: FilledButton(
          onPressed: _onSave,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            visualDensity: VisualDensity.compact,
          ),
          child: Text(libL10n.save),
        ),
      ),
    ];
  }

  Widget _buildRuntimeSection(BuildContext context, TailscaleAccount existing) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<(String, TailscaleNodeState)>(
      stream: TailscaleManager.shared.stateChanges.where(
        (e) => e.$1 == existing.id,
      ),
      builder: (context, _) {
        final runtime = TailscaleManager.shared.stateOf(existing.id);
        final (statusLabel, badgeBg, badgeFg) = tailscaleStatusBadgeStyle(
          context,
          runtime,
        );
        final lastError = !runtime.isRunning ? runtime.lastError : null;
        final authUrl =
            runtime.state == TailscaleBackendState.needsLogin &&
                TailscaleAccount.isSafeAuthUrl(
                  runtime.authUrl,
                  controlUrl: existing.controlUrl,
                )
            ? runtime.authUrl
            : null;
        final canLogout =
            _hasLocalState ||
            runtime.isRunning ||
            runtime.state != TailscaleBackendState.stopped;

        return _busy.listenVal((busy) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardX(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: badgeBg ?? scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.hub_outlined,
                              size: 19,
                              color: badgeFg ?? scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: badgeFg ?? scheme.outline,
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        statusLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                _buildRuntimeSubtitle(
                                  context,
                                  existing,
                                  runtime,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (lastError != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer.withValues(
                              alpha: 0.45,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            lastError,
                            style: TextStyle(
                              color: scheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      if (authUrl != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(color: Hairline.color(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                authUrl,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11.5,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Btn.row(
                                    onTap: () => unawaited(
                                      _openOrCopyAuthUrl(
                                        authUrl,
                                        existing.controlUrl,
                                      ),
                                    ),
                                    icon: Icon(
                                      Icons.open_in_new,
                                      size: 15,
                                      color: scheme.primary,
                                    ),
                                    gap: 6,
                                    mainAxisSize: MainAxisSize.min,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 6,
                                    ),
                                    text: l10n.tailscaleSignIn,
                                    textStyle: UIs.text13.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Btn.row(
                                    onTap: () => _onCopyPeerAddress(authUrl),
                                    icon: Icon(
                                      Icons.copy,
                                      size: 15,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    gap: 6,
                                    mainAxisSize: MainAxisSize.min,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 6,
                                    ),
                                    text: libL10n.copy,
                                    textStyle: UIs.text13.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (busy)
                            SizedLoading.small
                          else if (runtime.isRunning ||
                              runtime.state == TailscaleBackendState.starting)
                            Btn.row(
                              onTap: () => _onDisconnect(existing),
                              icon: Icon(
                                Icons.link_off,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              gap: 6,
                              mainAxisSize: MainAxisSize.min,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              text: l10n.tailscaleDisconnect,
                              textStyle: UIs.text13.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            )
                          else
                            Btn.row(
                              onTap: () => _onConnect(existing),
                              icon: Icon(
                                Icons.login_outlined,
                                size: 16,
                                color: scheme.primary,
                              ),
                              gap: 6,
                              mainAxisSize: MainAxisSize.min,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              text:
                                  existing.authMode ==
                                          TailscaleAuthMode.interactive &&
                                      !_hasLocalState
                                  ? l10n.tailscaleSignIn
                                  : l10n.tailscaleConnect,
                              textStyle: UIs.text13.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          if (!busy && canLogout)
                            Btn.row(
                              onTap: () => _onLogout(existing),
                              icon: Icon(
                                Icons.logout,
                                size: 16,
                                color: scheme.error,
                              ),
                              gap: 6,
                              mainAxisSize: MainAxisSize.min,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              text: l10n.tailscaleLogout,
                              textStyle: UIs.text13.copyWith(
                                color: scheme.error,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (runtime.isRunning) ...[
                const SizedBox(height: 6),
                _buildPeersSection(context, existing),
              ],
            ],
          );
        });
      },
    );
  }

  Widget _buildRuntimeSubtitle(
    BuildContext context,
    TailscaleAccount existing,
    TailscaleNodeState runtime,
  ) {
    if (runtime.isRunning) {
      final chips = <Widget>[
        if (runtime.primaryIp case final ip?)
          InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: () => _onCopyPeerAddress(ip),
            child: SidePillBadge(label: ip, mono: true, maxWidth: 160),
          ),
        if (runtime.tailnet case final tn?) Text(tn, style: UIs.text12Grey),
        if (runtime.selfDnsName case final dns?)
          InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: () => _onCopyPeerAddress(dns),
            child: Text(
              dns,
              style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
            ),
          ),
      ];
      if (chips.isNotEmpty) {
        return Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: chips,
        );
      }
    }
    return Text(
      existing.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: UIs.text12Grey.copyWith(fontFamily: 'monospace'),
    );
  }

  Widget _buildLinkedServers(BuildContext context, List<Spi> servers) {
    if (servers.isEmpty) {
      return CardX(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(libL10n.none, style: UIs.text12Grey),
        ),
      );
    }
    final onOpenServer = widget.args?.onOpenServer;
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final spi in servers)
              if (onOpenServer != null)
                ActionChip(
                  avatar: const Icon(Icons.dns_outlined, size: 15),
                  label: Text(
                    spi.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onOpenServer(context, spi),
                )
              else
                Chip(
                  avatar: const Icon(Icons.dns_outlined, size: 15),
                  label: Text(
                    spi.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
          ],
        ),
      ),
    );
  }
}

extension on _TailscaleAccountEditPageState {
  String _authModeLabel(TailscaleAuthMode mode) => switch (mode) {
    TailscaleAuthMode.interactive => l10n.tailscaleAuthInteractive,
    TailscaleAuthMode.authKey => l10n.tailscaleAuthKey,
  };

  Future<void> _openOrCopyAuthUrl(String url, String? controlUrl) async {
    if (!TailscaleAccount.isSafeAuthUrl(url, controlUrl: controlUrl)) {
      if (mounted) {
        Toast.error(libL10n.fail, body: '${libL10n.invalid}: $url');
      }
      return;
    }
    final uri = Uri.tryParse(url);
    var launched = false;
    if (uri != null) {
      try {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        launched = false;
      }
    }
    if (!launched && mounted) {
      Pfs.copy(url);
      Toast.show('$url (${libL10n.copy})');
    }
  }

  Future<void> _onConnect(TailscaleAccount existing) async {
    if (!TailscaleManager.shared.isAvailable) {
      Toast.error(libL10n.fail, body: l10n.tailscaleUnavailable);
      return;
    }
    final candidate = _validateAndBuild();
    if (candidate == null) return;
    _busy.value = true;
    var configChanged = false;
    var target = existing;
    try {
      if (candidate != existing) {
        try {
          _notifier.update(existing, candidate, reconcile: false);
        } on DuplicateNameException catch (e) {
          Toast.error(l10n.nameAlreadyExistsFmt(e.name));
          return;
        }
        configChanged = !existing.sameConnectionConfigAs(candidate);
        target = candidate;
        _syncFromAccount(candidate);
        widget.args?.onSaved?.call(candidate);
        await TailscaleManager.shared.onAccountUpdated(existing, candidate);
      }
      if (!mounted) return;
      final live = ref
          .read(tailscaleAccountProvider)
          .accounts
          .firstWhereOrNull((e) => e.id == target.id);
      if (live == null || !live.sameConnectionConfigAs(target)) {
        return;
      }
      if (target.authMode == TailscaleAuthMode.interactive) {
        final state = await TailscaleManager.shared.startInteractiveLogin(
          target,
        );
        if (!mounted) return;
        final url = state.authUrl;
        if (url != null) {
          await _openOrCopyAuthUrl(url, target.controlUrl);
        } else if (!state.isRunning && mounted) {
          Toast.show(state.lastError ?? l10n.tailscaleStateNeedsLogin);
        }
      } else {
        await TailscaleManager.shared.ensureRunning(target);
      }
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
    } catch (e, s) {
      Loggers.app.warning('tailscale connect (${existing.id})', e, s);
      Toast.error(libL10n.fail, body: '$e');
    } finally {
      if (configChanged && mounted) {
        _notifier.refreshAffectedServers(target.id);
      }
      await _refreshLocalState();
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onDisconnect(TailscaleAccount existing) async {
    _busy.value = true;
    try {
      await TailscaleManager.shared.disconnect(existing.id);
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
    } catch (e, s) {
      Loggers.app.warning('tailscale disconnect (${existing.id})', e, s);
      Toast.error(libL10n.fail, body: '$e');
    } finally {
      await _refreshLocalState();
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onLogout(TailscaleAccount existing) async {
    final confirmed = await context.showSheet<bool>(
      title: l10n.tailscaleLogout,
      child: Text(l10n.tailscaleLogoutConfirm),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed != true || !mounted) return;
    _busy.value = true;
    try {
      await TailscaleManager.shared.logout(existing.id, account: existing);
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
    } catch (e, s) {
      Loggers.app.warning('tailscale logout (${existing.id})', e, s);
      Toast.error(libL10n.fail, body: '$e');
    } finally {
      await _refreshLocalState();
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onDelete(TailscaleAccount existing, int shared) async {
    void openServer(Spi spi) {
      final opener = widget.args?.onOpenServer;
      if (opener != null) {
        opener(context, spi);
      } else {
        ServerEditPage.route.go(context, args: ServerEditArgs(spi));
      }
    }

    final impact = Stores.tailscaleAccount.deleteImpact(existing.id);
    final confirmed = await confirmDeleteSharedObject(
      context,
      label: existing.name,
      affectedServerIds: impact.affectedServerIds,
      referencingNodeIds: impact.referencingNodeIds,
      onOpenServer: openServer,
    );
    if (!confirmed || !mounted) return;
    try {
      _notifier.delete(existing);
    } on SharedObjectInUseException catch (e) {
      if (mounted) {
        await confirmDeleteSharedObject(
          context,
          label: existing.name,
          affectedServerIds: e.affectedServerIds,
          referencingNodeIds: e.referencingNodeIds,
          onOpenServer: openServer,
        );
      }
      return;
    }
    if (_embedded) {
      widget.args?.onDeleted?.call();
    } else {
      context.pop();
    }
  }

  TailscaleAccount? _validateAndBuild() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Toast.show('${libL10n.empty}: ${libL10n.name}');
      return null;
    }
    final controlUrl = _controlUrlCtrl.text.trim();
    if (!TailscaleAccount.isValidControlUrl(controlUrl)) {
      Toast.show('${libL10n.invalid}: ${l10n.tailscaleControlUrl}');
      return null;
    }
    final hostname = _hostnameCtrl.text.trim();
    if (!TailscaleAccount.isValidHostname(hostname)) {
      Toast.show('${libL10n.invalid}: ${l10n.tailscaleHostname}');
      return null;
    }
    final mode = _authMode.value;
    final authKey = _authKeyCtrl.text.trim();
    if (mode == TailscaleAuthMode.authKey && authKey.isEmpty) {
      Toast.show('${libL10n.empty}: ${l10n.tailscaleAuthKey}');
      return null;
    }

    final existing = _account;
    return TailscaleAccount(
      id: existing?.id ?? ShortId.generate(),
      name: name,
      controlUrl: controlUrl.isEmpty ? null : controlUrl,
      hostname: hostname.isEmpty ? null : hostname,
      authMode: mode,
      authKey: mode == TailscaleAuthMode.authKey ? authKey : null,
      ephemeral: _ephemeral.value,
    );
  }

  void _onSave() {
    final saved = _validateAndBuild();
    if (saved == null) return;
    final existing = _account;
    try {
      if (existing != null) {
        _notifier.update(existing, saved);
      } else {
        _notifier.add(saved);
      }
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    }
    // Keep the saved account open in place so the Session & Login Status card
    // is immediately available for manual sign-in / connection checks.
    _syncFromAccount(saved);
    if (mounted) _setState(() {});
    Toast.success(libL10n.saved);
    widget.args?.onSaved?.call(saved);
  }

  Widget _buildPeersSection(BuildContext context, TailscaleAccount existing) {
    final scheme = Theme.of(context).colorScheme;
    final status = _peersStatus;
    final effectiveKind = (status?.canToggleMagicDns ?? false)
        ? _peerAddrKind
        : TailscalePeerAddressKind.ip;
    final peers = status?.peers ?? const <TailscalePeer>[];
    final hasNonMobile = peers.any((p) => !p.isMobile);
    final previewPeers = peers
        .take(_TailscaleAccountEditPageState._kInlinePeerLimit)
        .toList();

    return CardX(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
            child: Row(
              children: [
                Icon(Icons.devices_outlined, size: 19, color: scheme.primary),
                UIs.width7,
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.tailscalePeers,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (status != null)
                        Text(
                          l10n.tailscalePeersOnline(
                            status.onlineCount,
                            peers.length,
                          ),
                          style: UIs.text12Grey,
                        ),
                    ],
                  ),
                ),
                if (status != null && hasNonMobile)
                  Btn.icon(
                    text: l10n.tailscaleBatchImport,
                    icon: const Icon(Icons.playlist_add, size: 20),
                    onTap: () => unawaited(_onBatchImportPeers(existing)),
                  ),
                Btn.icon(
                  text: libL10n.refresh,
                  icon: const Icon(Icons.refresh, size: 20),
                  onTap: _peersLoading
                      ? null
                      : () => unawaited(_loadPeers(existing)),
                ),
              ],
            ),
          ),
          if (status != null && status.canToggleMagicDns)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SegmentedTabs<TailscalePeerAddressKind>(
                  trackColor: scheme.surfaceContainerHigh,
                  selected: effectiveKind,
                  segments: [
                    SegmentedTab(
                      value: TailscalePeerAddressKind.ip,
                      label: status.hasIpv4 ? 'IPv4' : 'IP',
                    ),
                    const SegmentedTab(
                      value: TailscalePeerAddressKind.magicDns,
                      label: 'MagicDNS',
                    ),
                  ],
                  onSelected: (v) => _setState(() => _peerAddrKind = v),
                ),
              ),
            ),
          if (_peersLoading && status != null)
            const LinearProgressIndicator(minHeight: 2),
          if (_peersLoading && status == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: SizedLoading.small),
            )
          else if (_peersError != null && status == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _peersError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error, fontSize: 12.5),
                  ),
                  UIs.height7,
                  Btn.text(
                    onTap: () => unawaited(_loadPeers(existing)),
                    text: libL10n.retry,
                  ),
                ],
              ),
            )
          else if (peers.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Text(l10n.tailscaleNoPeers, style: UIs.textGrey),
            )
          else ...[
            for (final (i, peer) in previewPeers.indexed) ...[
              if (i > 0)
                Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  indent: 16,
                  endIndent: 16,
                  color: Hairline.color(context),
                ),
              Builder(
                builder: (context) {
                  final addr = peer.addressFor(effectiveKind) ?? '';
                  return TailscalePeerTile(
                    dense: true,
                    peer: peer,
                    addressKind: effectiveKind,
                    onTap: () => _onCopyPeerAddress(addr),
                    trailing: peer.isMobile
                        ? null
                        : Btn.icon(
                            text: libL10n.add,
                            icon: const Icon(Icons.add, size: 20),
                            onTap: addr.isEmpty
                                ? null
                                : () => unawaited(
                                    _onAddServerFromPeer(existing, peer, addr),
                                  ),
                          ),
                  );
                },
              ),
            ],
            if (peers.length >
                _TailscaleAccountEditPageState._kInlinePeerLimit) ...[
              Divider(
                height: Hairline.thickness,
                thickness: Hairline.thickness,
                indent: 16,
                endIndent: 16,
                color: Hairline.color(context),
              ),
              InkWell(
                onTap: status == null
                    ? null
                    : () => unawaited(_onViewAllPeers(existing, status)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  child: Text(
                    l10n.tailscaleViewAllPeers(peers.length),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _loadPeers(
    TailscaleAccount account, {
    bool notify = true,
  }) async {
    final gen = ++_peersGen;
    if (notify && mounted) {
      _setState(() {
        _peersLoading = true;
        _peersError = null;
      });
    } else {
      _peersLoading = true;
      _peersError = null;
    }
    try {
      final status = await TailscaleManager.shared.fetchStatus(account);
      if (!mounted || gen != _peersGen) return;
      _setState(() {
        _peersStatus = status;
        _peersLoading = false;
      });
    } on TailscaleErr catch (e) {
      if (!mounted || gen != _peersGen) return;
      _handlePeersError(e.message);
    } catch (e) {
      if (!mounted || gen != _peersGen) return;
      _handlePeersError('$e');
    }
  }

  void _handlePeersError(String message) {
    if (_peersStatus != null) {
      _setState(() => _peersLoading = false);
      Toast.error(libL10n.fail, body: message);
      return;
    }
    _setState(() {
      _peersLoading = false;
      _peersError = message;
    });
  }

  void _onCopyPeerAddress(String address) {
    Pfs.copy(address);
    Toast.show('$address (${libL10n.copy})');
  }

  Future<void> _onAddServerFromPeer(
    TailscaleAccount account,
    TailscalePeer peer,
    String address,
  ) async {
    await ServerEditPage.route.go(
      context,
      args: ServerEditArgs.draft(
        (name: peer.name, host: address, port: null, user: null),
        tailscaleAccountId: account.id,
      ),
    );
  }

  Future<void> _onBatchImportPeers(TailscaleAccount account) async {
    await showSshDiscoverySheet(
      context,
      sources: [UserspaceTailscaleDiscovery(account)],
    );
  }

  Future<void> _onViewAllPeers(
    TailscaleAccount account,
    TailscaleTailnetStatus status,
  ) async {
    final action = await showTailscalePeersSheet(
      context,
      account: account,
      initialStatus: status,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case AddTailscalePeerServerAction(:final peer, :final address):
        await _onAddServerFromPeer(account, peer, address);
      case BatchImportTailscalePeersAction():
        await _onBatchImportPeers(account);
    }
  }
}
