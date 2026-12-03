import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/data/store/entity_store.dart';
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

  TailscaleAccount? get account => widget.args?.account;

  @override
  void initState() {
    super.initState();
    final existing = account;
    if (existing == null) return;
    _nameCtrl.text = existing.name;
    _controlUrlCtrl.text = existing.controlUrl ?? '';
    _hostnameCtrl.text = existing.hostname ?? '';
    _authMode.value = existing.authMode;
    _authKeyCtrl.text = existing.authKey ?? '';
    _ephemeral.value = existing.ephemeral;
  }

  @override
  void dispose() {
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
    final existing = account;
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
                      onReveal: (account?.hasAuthKey ?? false)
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
                subtitle: Text(
                  subtitleParts.join(' · '),
                  style: UIs.textGrey,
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
                          if (runtime.isRunning ||
                              runtime.state != TailscaleBackendState.stopped)
                            IconButton(
                              tooltip: l10n.tailscaleLogout,
                              onPressed: () => _onLogout(existing),
                              icon: const Icon(Icons.logout),
                            ),
                        ],
                      ),
              ).cardx,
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
    _busy.value = true;
    try {
      if (existing.authMode == TailscaleAuthMode.interactive) {
        final state = await TailscaleManager.shared.startInteractiveLogin(
          existing,
        );
        final url = state.authUrl;
        if (url != null) {
          final uri = Uri.tryParse(url);
          if (uri != null) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        }
      } else {
        await TailscaleManager.shared.ensureRunning(existing);
      }
    } on TailscaleErr catch (e) {
      Toast.error(libL10n.fail, body: e.message);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  Future<void> _onDisconnect(TailscaleAccount existing) async {
    _busy.value = true;
    try {
      await TailscaleManager.shared.disconnect(existing.id);
    } finally {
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

  void _onSave() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      Toast.show('${libL10n.empty}: ${libL10n.name}');
      return;
    }
    final controlUrl = _controlUrlCtrl.text.trim();
    if (!TailscaleAccount.isValidControlUrl(controlUrl)) {
      Toast.show('${libL10n.invalid}: ${l10n.tailscaleControlUrl}');
      return;
    }
    final hostname = _hostnameCtrl.text.trim();
    if (!TailscaleAccount.isValidHostname(hostname)) {
      Toast.show('${libL10n.invalid}: ${l10n.tailscaleHostname}');
      return;
    }
    final mode = _authMode.value;
    final authKey = _authKeyCtrl.text.trim();
    if (mode == TailscaleAuthMode.authKey && authKey.isEmpty) {
      Toast.show('${libL10n.empty}: ${l10n.tailscaleAuthKey}');
      return;
    }

    final existing = account;
    final saved = TailscaleAccount(
      id: existing?.id ?? ShortId.generate(),
      name: name,
      controlUrl: controlUrl.isEmpty ? null : controlUrl,
      hostname: hostname.isEmpty ? null : hostname,
      authMode: mode,
      authKey: mode == TailscaleAuthMode.authKey ? authKey : null,
      ephemeral: _ephemeral.value,
    );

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
    context.pop(saved);
  }
}
