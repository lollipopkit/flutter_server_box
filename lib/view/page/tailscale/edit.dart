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
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';
import 'package:server_box/view/widget/tailscale_peers_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

final class TailscaleAccountEditPageArgs {
  /// The account being edited, or null to create one.
  final TailscaleAccount? account;

  const TailscaleAccountEditPageArgs({this.account});
}

/// Creates or edits one reusable userspace Tailscale / Headscale account.
class TailscaleAccountEditPage extends ConsumerStatefulWidget {
  final TailscaleAccountEditPageArgs? args;

  const TailscaleAccountEditPage({super.key, this.args});

  @override
  ConsumerState<TailscaleAccountEditPage> createState() =>
      _TailscaleAccountEditPageState();

  static const route = AppRoute(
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
  bool _hasLocalState = false;
  StreamSubscription<(String, TailscaleNodeState)>? _stateSub;
  bool _wasRunning = false;
  TailscaleTailnetStatus? _peersStatus;
  bool _peersLoading = false;
  String? _peersError;
  int _peersGen = 0;
  TailscalePeerAddressKind _peerAddrKind = TailscalePeerAddressKind.ip;

  @override
  void initState() {
    super.initState();
    final existing = _account = widget.args?.account;
    if (existing == null) return;
    _nameCtrl.text = existing.name;
    _controlUrlCtrl.text = existing.controlUrl ?? '';
    _hostnameCtrl.text = existing.hostname ?? '';
    _authMode.value = existing.authMode;
    _authKeyCtrl.text = existing.authKey ?? '';
    _ephemeral.value = existing.ephemeral;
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

  Future<void> _refreshLocalState() async {
    final id = _account?.id;
    if (id == null) return;
    final has = await TailscaleManager.shared.hasLocalState(id);
    if (!mounted || has == _hasLocalState) return;
    setState(() => _hasLocalState = has);
  }

  void _setState(VoidCallback fn) => setState(fn);

  @override
  void dispose() {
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
    final shared = existing == null ? 0 : _notifier.serversUsing(existing.id);

    return Scaffold(
      appBar: CustomAppBar(
        title: Text(existing == null ? libL10n.add : l10n.tailscaleAccount),
        actions: [
          if (existing != null)
            IconButton(
              tooltip: libL10n.delete,
              onPressed: () => _onDelete(existing, shared),
              icon: const Icon(Icons.delete),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 17),
          children: [
            if (shared > 1)
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: Text(l10n.bmcAccountShared(shared)),
                subtitle: Text(
                  l10n.tailscaleAccountSharedTip,
                  style: UIs.textGrey,
                ),
              ).cardx,
            Input(
              controller: _nameCtrl,
              label: libL10n.name,
              icon: Icons.label_outline,
              hint: 'personal',
              suggestion: false,
              autoFocus: existing == null,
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
                trailing: Switch(
                  value: val,
                  onChanged: (next) => _ephemeral.value = next,
                ),
                onTap: () => _ephemeral.value = !val,
              ).cardx,
            ),
            if (existing != null) _buildRuntimeSection(context, existing),
            const SizedBox(height: 17),
            Btn.tile(
              text: libL10n.save,
              icon: const Icon(Icons.save),
              onTap: _onSave,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRuntimeSection(BuildContext context, TailscaleAccount existing) {
    return StreamBuilder<(String, TailscaleNodeState)>(
      stream: TailscaleManager.shared.stateChanges.where(
        (e) => e.$1 == existing.id,
      ),
      builder: (context, _) {
        final runtime = TailscaleManager.shared.stateOf(existing.id);
        final subtitleParts = <String>[
          _runtimeStatusLabel(runtime),
          ?runtime.primaryIp,
          ?runtime.tailnet,
        ];
        final lastError = !runtime.isRunning ? runtime.lastError : null;
        return _busy.listenVal((busy) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.hub_outlined,
                  color: runtime.isRunning
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                title: Text(l10n.tailscaleSession),
                subtitle: lastError == null
                    ? Text(subtitleParts.join(' · '), style: UIs.textGrey)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(subtitleParts.join(' · '), style: UIs.textGrey),
                          Text(
                            lastError,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                trailing: busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (runtime.isRunning)
                            TextButton(
                              onPressed: () => _onDisconnect(existing),
                              child: Text(l10n.tailscaleDisconnect),
                            )
                          else
                            TextButton(
                              onPressed: () => _onConnect(existing),
                              child: Text(
                                existing.authMode ==
                                        TailscaleAuthMode.interactive
                                    ? l10n.tailscaleSignIn
                                    : l10n.tailscaleConnect,
                              ),
                            ),
                          if (_hasLocalState ||
                              runtime.isRunning ||
                              runtime.state != TailscaleBackendState.stopped)
                            IconButton(
                              tooltip: l10n.tailscaleLogout,
                              onPressed: () => _onLogout(existing),
                              icon: const Icon(Icons.logout),
                            ),
                        ],
                      ),
              ).cardx,
              if (runtime.isRunning) _buildPeersSection(context, existing),
            ],
          );
        });
      },
    );
  }
}

extension on _TailscaleAccountEditPageState {
  String _authModeLabel(TailscaleAuthMode mode) => switch (mode) {
    TailscaleAuthMode.interactive => l10n.tailscaleAuthInteractive,
    TailscaleAuthMode.authKey => l10n.tailscaleAuthKey,
  };

  String _runtimeStatusLabel(TailscaleNodeState state) => switch (state.state) {
    TailscaleBackendState.running => l10n.tailscaleStateConnected,
    TailscaleBackendState.needsLogin => l10n.tailscaleStateNeedsLogin,
    TailscaleBackendState.needsMachineAuth => l10n.tailscaleStateNeedsApproval,
    TailscaleBackendState.starting => l10n.tailscaleStateConnecting,
    TailscaleBackendState.stopped ||
    TailscaleBackendState.noState => l10n.tailscaleStateDisconnected,
  };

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
        if (mounted) {
          _setState(() => _account = candidate);
        } else {
          _account = candidate;
        }
        await TailscaleManager.shared.onAccountUpdated(existing, candidate);
      }
      if (target.authMode == TailscaleAuthMode.interactive) {
        final state = await TailscaleManager.shared.startInteractiveLogin(
          target,
        );
        final url = state.authUrl;
        if (url != null) {
          final uri = Uri.tryParse(url);
          var launched = false;
          if (uri != null) {
            try {
              launched = await launchUrl(
                uri,
                mode: LaunchMode.externalApplication,
              );
            } catch (_) {
              launched = false;
            }
          }
          if (!launched && mounted) {
            Pfs.copy(url);
            Toast.show('$url (${libL10n.copy})');
          }
        } else if (!state.isRunning && mounted) {
          Toast.show(state.lastError ?? l10n.tailscaleStateNeedsLogin);
        }
      } else {
        await TailscaleManager.shared.ensureRunning(target);
      }
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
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
    } finally {
      await _refreshLocalState();
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onLogout(TailscaleAccount existing) async {
    final confirmed = await context.showSheet<bool>(
      title: l10n.tailscaleLogout,
      child: Text(l10n.tailscaleLogoutConfirm),
      actions: Btnx.cancelOk,
    );
    if (confirmed != true || !mounted) return;
    _busy.value = true;
    try {
      await TailscaleManager.shared.logout(existing.id);
    } finally {
      await _refreshLocalState();
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onDelete(TailscaleAccount existing, int shared) async {
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        shared > 0
            ? l10n.tailscaleAccountInUse(shared)
            : libL10n.askContinue('${libL10n.delete} ${existing.name}'),
      ),
      actions: Btnx.cancelOk,
    );
    if (confirmed != true || !mounted) return;
    _notifier.delete(existing);
    context.pop();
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
    _account = saved;
    context.pop(saved);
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
                  IconButton(
                    tooltip: l10n.tailscaleBatchImport,
                    icon: const Icon(Icons.playlist_add, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => unawaited(_onBatchImportPeers(existing)),
                  ),
                IconButton(
                  tooltip: libL10n.refresh,
                  icon: const Icon(Icons.refresh, size: 20),
                  visualDensity: VisualDensity.compact,
                  onPressed: _peersLoading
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
                  TextButton(
                    onPressed: () => unawaited(_loadPeers(existing)),
                    child: Text(libL10n.retry),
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
                        : IconButton(
                            tooltip: libL10n.add,
                            icon: const Icon(Icons.add, size: 20),
                            visualDensity: VisualDensity.compact,
                            onPressed: addr.isEmpty
                                ? null
                                : () => unawaited(
                                    _onAddServerFromPeer(existing, peer, addr),
                                  ),
                          ),
                  );
                },
              ),
            ],
            if (peers.length > _TailscaleAccountEditPageState._kInlinePeerLimit) ...[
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
