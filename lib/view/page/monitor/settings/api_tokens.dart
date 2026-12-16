import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart' show llmL10n;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_api_token.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

const _unset = Object();

typedef _ApiTokensKey = ({Object token, Spi spi});

final class _MonitorApiTokensState {
  final List<MonitorApiToken>? tokens;
  final MonitorMcpPolicy? policy;
  final String? mcpEndpointUrl;
  final String? error;

  const _MonitorApiTokensState({
    this.tokens,
    this.policy,
    this.mcpEndpointUrl,
    this.error,
  });

  _MonitorApiTokensState copyWith({
    Object? tokens = _unset,
    Object? policy = _unset,
    Object? mcpEndpointUrl = _unset,
    Object? error = _unset,
  }) => _MonitorApiTokensState(
    tokens: identical(tokens, _unset)
        ? this.tokens
        : tokens as List<MonitorApiToken>?,
    policy: identical(policy, _unset)
        ? this.policy
        : policy as MonitorMcpPolicy?,
    mcpEndpointUrl: identical(mcpEndpointUrl, _unset)
        ? this.mcpEndpointUrl
        : mcpEndpointUrl as String?,
    error: identical(error, _unset) ? this.error : error as String?,
  );
}

final _apiTokensProvider = NotifierProvider.autoDispose
    .family<_MonitorApiTokensNotifier, _MonitorApiTokensState, _ApiTokensKey>(
      _MonitorApiTokensNotifier.new,
    );

final class _MonitorApiTokensNotifier extends Notifier<_MonitorApiTokensState> {
  _MonitorApiTokensNotifier(this._key);
  final _ApiTokensKey _key;

  late RouteMonitorHolder _holder;
  var _loadSeq = 0;

  Future<T> run<T>(Future<T> Function(MonitorHttpClient client) action) =>
      _holder.run(action);

  @override
  _MonitorApiTokensState build() {
    final holder = _holder = RouteMonitorHolder(
      (cancel) => RouteDialService.acquireMonitor(_key.spi, cancel: cancel),
    );
    ref.onDispose(holder.release);
    Future.microtask(load);
    return const _MonitorApiTokensState();
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final holder = _holder;
    final seq = ++_loadSeq;
    bool current() => ref.mounted && identical(holder, _holder) && seq == _loadSeq;
    try {
      final result = await holder.run((client) async {
        final results = await Future.wait([
          client.apiTokens(),
          client.mcpPolicy(),
        ]);
        return (
          tokens: results[0] as List<MonitorApiToken>,
          policy: results[1] as MonitorMcpPolicy,
          endpointUrl: client.mcpEndpointUrl,
        );
      });
      if (!current()) return;
      state = state.copyWith(
        tokens: result.tokens,
        policy: result.policy,
        mcpEndpointUrl: result.endpointUrl,
        error: null,
      );
    } catch (e) {
      if (!current()) return;
      state = state.copyWith(error: monitorTokenErrText(e));
    }
  }

  void setPolicy(MonitorMcpPolicy policy) =>
      state = state.copyWith(policy: policy);
}

final class _PermFieldsKey {
  final Set<String> initialScopes;
  final String initialMode;

  _PermFieldsKey({required this.initialScopes, required this.initialMode});
}

final class _PermFieldsState {
  final Set<String> scopes;
  final String mode;

  const _PermFieldsState({required this.scopes, required this.mode});

  _PermFieldsState copyWith({Set<String>? scopes, String? mode}) =>
      _PermFieldsState(
        scopes: scopes ?? this.scopes,
        mode: mode ?? this.mode,
      );
}

final _permFieldsProvider = NotifierProvider.autoDispose
    .family<_PermFieldsNotifier, _PermFieldsState, _PermFieldsKey>(
      _PermFieldsNotifier.new,
    );

final class _PermFieldsNotifier extends Notifier<_PermFieldsState> {
  _PermFieldsNotifier(this._key);
  final _PermFieldsKey _key;

  @override
  _PermFieldsState build() => _PermFieldsState(
    scopes: {..._key.initialScopes},
    mode: _key.initialMode,
  );

  void setScope(String scope, bool enabled) {
    final next = {...state.scopes};
    if (enabled) {
      next.add(scope);
    } else {
      next.remove(scope);
    }
    state = state.copyWith(scopes: next);
  }

  void setMode(String mode) => state = state.copyWith(mode: mode);
}

/// MCP access (`/api/v1/api-tokens*`, #1681): endpoint URL, global permission
/// ceiling, and per-token scopes and command rules.
final class MonitorApiTokensArgs {
  final Spi spi;

  const MonitorApiTokensArgs(this.spi);
}

final class MonitorApiTokensPage extends ConsumerStatefulWidget {
  final MonitorApiTokensArgs args;

  const MonitorApiTokensPage({super.key, required this.args});

  static const route = AppRouteArg<void, MonitorApiTokensArgs>(
    page: MonitorApiTokensPage.new,
    path: '/server/monitor_settings/api_tokens',
  );

  @override
  ConsumerState<MonitorApiTokensPage> createState() =>
      _MonitorApiTokensPageState();
}

final class _MonitorApiTokensPageState
    extends ConsumerState<MonitorApiTokensPage> {
  final _stateKey = Object();

  _ApiTokensKey get _key => (token: _stateKey, spi: widget.args.spi);

  @override
  Widget build(BuildContext context) => _buildPage(context);
}

// --- Build ---

extension on _MonitorApiTokensPageState {
  Widget _buildPage(BuildContext context) {
    final key = _key;
    final s = ref.watch(_apiTokensProvider(key));
    final notifier = ref.read(_apiTokensProvider(key).notifier);
    final tokens = s.tokens;
    final policy = s.policy;
    final endpointUrl = s.mcpEndpointUrl;
    return Scaffold(
      appBar: CustomAppBar(
        title: Text(l10n.monitorMcpAccess),
        actions: [
          Btn.icon(
            text: l10n.monitorMcpNewToken,
            icon: Icon(
              Icons.add,
              color: (tokens != null && s.error == null)
                  ? null
                  : Theme.of(context).disabledColor,
            ),
            onTap: (tokens != null && s.error == null) ? _create : null,
          ),
        ],
      ),
      body: s.error != null
          ? PageIssueView(
              title: libL10n.error,
              detail: s.error!,
              onRetry: notifier.load,
            )
          : tokens == null
          ? const Center(
              child: SizedLoading(
                36,
                padding: 0,
                builder: SizedLoading.circularBuilder,
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              children: [
                if (endpointUrl != null)
                  ListTile(
                    leading: const Icon(Icons.link),
                    title: Text(l10n.monitorMcpEndpoint),
                    subtitle: Text(endpointUrl, style: UIs.textGrey),
                    trailing: Btn.icon(
                      icon: const Icon(Icons.copy, size: 18),
                      onTap: () => Pfs.copy(endpointUrl),
                    ),
                  ).cardx,
                if (policy != null)
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: Text(l10n.monitorMcpGlobalPolicy),
                    subtitle: Text(
                      _scopesSummary(
                        _effectivePolicyScopes(policy),
                        policy.commands,
                      ),
                      style: UIs.textGrey,
                    ),
                    trailing: const Icon(Icons.keyboard_arrow_right),
                    onTap: () => _editGlobalPolicy(policy),
                  ).cardx,
                CenterGreyTitle(l10n.monitorMcpTokens),
                if (tokens.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 27),
                    child: Center(
                      child: Text(l10n.monitorMcpNoTokens, style: UIs.textGrey),
                    ),
                  )
                else
                  for (final token in tokens)
                    ListTile(
                      leading: const Icon(Icons.key_outlined),
                      title: Text(
                        token.expired
                            ? '${token.name} (${l10n.monitorMcpExpired})'
                            : token.name,
                      ),
                      subtitle: Text(
                        _tokenSubtitle(token),
                        style: UIs.textGrey,
                        maxLines: 3,
                      ),
                      onTap: () => _editToken(token),
                      trailing: Btn.icon(
                        icon: const Icon(Icons.delete_outline),
                        onTap: () => _revoke(token),
                      ),
                    ).cardx,
              ],
            ),
    );
  }
}

// --- Actions ---

extension on _MonitorApiTokensPageState {
  bool _isSameKey(_ApiTokensKey key) =>
      mounted && widget.args.spi == key.spi;

  Future<void> _editGlobalPolicy(MonitorMcpPolicy current) async {
    final key = _key;
    final notifier = ref.read(_apiTokensProvider(key).notifier);
    final edited = await _askPolicy(context, ref, current);
    if (edited == null || !_isSameKey(key)) return;
    try {
      final saved = await notifier.run(
        (client) => client.saveMcpPolicy(
          scopes: edited.scopes,
          commands: edited.commands,
        ),
      );
      if (!_isSameKey(key)) return;
      notifier.setPolicy(saved);
      Toast.show(libL10n.saved);
    } catch (e) {
      if (!_isSameKey(key)) return;
      Toast.show(monitorTokenErrText(e));
    }
  }

  Future<void> _create() async {
    final key = _key;
    final notifier = ref.read(_apiTokensProvider(key).notifier);
    final secret = await _askAndMintToken(
      context,
      ref,
      notifier.run,
      isActive: () => _isSameKey(key),
    );
    if (secret == null || !_isSameKey(key)) return;
    await _showToken(context, secret);
    if (!_isSameKey(key)) return;
    await notifier.load();
  }

  Future<void> _editToken(MonitorApiToken token) async {
    final key = _key;
    final notifier = ref.read(_apiTokensProvider(key).notifier);
    final edited = await _askEditToken(context, ref, token);
    if (edited == null || !_isSameKey(key)) return;
    try {
      await notifier.run(
        (client) => client.updateApiToken(
          token.id,
          name: edited.name,
          scopes: edited.scopes,
          commands: edited.commands,
        ),
      );
      if (!_isSameKey(key)) return;
      await notifier.load();
      Toast.show(libL10n.saved);
    } catch (e) {
      if (!_isSameKey(key)) return;
      Toast.show(monitorTokenErrText(e));
    }
  }

  Future<void> _revoke(MonitorApiToken token) async {
    final key = _key;
    final notifier = ref.read(_apiTokensProvider(key).notifier);
    final ok = await context.showSheet<bool>(
      title: l10n.monitorMcpRevoke,
      child: Text(l10n.monitorMcpRevokeHint(token.name)),
      actions: Btnx.cancelOk,
    );
    if (ok != true || !_isSameKey(key)) return;
    try {
      await notifier.run((client) => client.revokeApiToken(token.id));
      if (!_isSameKey(key)) return;
      await notifier.load();
    } catch (e) {
      if (!_isSameKey(key)) return;
      Toast.show(monitorTokenErrText(e));
    }
  }
}

// --- Utils & Sheets ---

String monitorScopeLabel(String scope) => switch (scope) {
  MonitorApiToken.scopeRead => l10n.monitorMcpScopeRead,
  MonitorApiToken.scopeFsRead => l10n.monitorMcpScopeFsRead,
  MonitorApiToken.scopeFsWrite => l10n.monitorMcpScopeFsWrite,
  MonitorApiToken.scopeExec => l10n.monitorMcpScopeExec,
  MonitorApiToken.scopeProcess => l10n.monitorMcpScopeProcess,
  MonitorApiToken.scopeService => l10n.monitorMcpScopeService,
  MonitorApiToken.scopeContainer => l10n.monitorMcpScopeContainer,
  MonitorApiToken.scopeCron => l10n.monitorMcpScopeCron,
  MonitorApiToken.scopeVirt => l10n.monitorMcpScopeVirt,
  MonitorApiToken.scopeStacks => l10n.monitorMcpScopeStacks,
  MonitorApiToken.scopePower => l10n.monitorMcpScopePower,
  _ => scope,
};

String monitorTokenErrText(Object e) {
  if (e is! MonitorHttpErr) return '$e';
  return switch (e.type) {
    MonitorHttpErrType.reauth => l10n.monitorErrReauth,
    MonitorHttpErrType.forbidden => l10n.monitorNoRemoteAccess,
    _ => e.message ?? '$e',
  };
}

List<String> _effectivePolicyScopes(MonitorMcpPolicy p) => [
  for (final s in p.scopes)
    if (p.configScopes.contains(s)) s,
];

String _formatUtcStamp(String raw) {
  final iso = raw.contains('T') ? raw : '${raw.replaceFirst(' ', 'T')}Z';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return raw;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
}

String _scopesSummary(List<String> scopes, MonitorMcpCommandPolicy cmds) {
  final all = MonitorApiToken.allScopes.every(scopes.contains);
  final scopePart = all
      ? l10n.monitorMcpAllScopes
      : scopes.isEmpty
      ? '—'
      : scopes.map(monitorScopeLabel).join(' · ');
  final cmdPart = cmds.mode == MonitorMcpCommandPolicy.modeAllowlist
      ? l10n.monitorMcpAllowlist
      : cmds.deny.isNotEmpty
      ? '${llmL10n.permModeBypass} (-${cmds.deny.length})'
      : null;
  return cmdPart == null ? scopePart : '$scopePart · $cmdPart';
}

String _tokenSubtitle(MonitorApiToken token) {
  final used = token.lastUsedAt == null
      ? l10n.monitorMcpNeverUsed
      : '${l10n.monitorMcpLastUsed}: ${_formatUtcStamp(token.lastUsedAt!)}';
  final exp = '${l10n.monitorMcpExpires}: ${_formatUtcStamp(token.expiresAt)}';
  return '${_scopesSummary(token.scopes, token.commands)} · $used · $exp';
}

List<String> _orderedScopes(Set<String> picked) => [
  for (final s in MonitorApiToken.allScopes)
    if (picked.contains(s)) s,
];

List<String> _parseLines(String raw) => raw
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .toList();

Widget _buildPermissionFields({
  required Set<String> scopes,
  Set<String>? configScopes,
  required String mode,
  required void Function(String scope, bool enabled) onScopeChanged,
  required ValueChanged<String> onModeChanged,
  required TextEditingController denyCtrl,
  required TextEditingController allowCtrl,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 7,
        runSpacing: 5,
        children: [
          for (final scope in MonitorApiToken.allScopes)
            FilterChip(
              label: Text(monitorScopeLabel(scope)),
              selected:
                  scopes.contains(scope) &&
                  (configScopes?.contains(scope) ?? true),
              onSelected:
                  (configScopes != null && !configScopes.contains(scope))
                  ? null
                  : (on) => onScopeChanged(scope, on),
            ),
        ],
      ),
      if (scopes.contains(MonitorApiToken.scopeExec)) ...[
        UIs.height13,
        SegmentedTabs<String>(
          expand: true,
          segments: [
            SegmentedTab(
              value: MonitorMcpCommandPolicy.modeAllowAll,
              label: llmL10n.permModeBypass,
            ),
            SegmentedTab(
              value: MonitorMcpCommandPolicy.modeAllowlist,
              label: l10n.monitorMcpAllowlist,
            ),
          ],
          selected: mode,
          onSelected: onModeChanged,
        ),
        UIs.height7,
        Input(
          controller: denyCtrl,
          label: llmL10n.permDeny,
          hint: 'rm -rf *',
          maxLines: 3,
          minLines: 1,
          suggestion: false,
        ),
        if (mode == MonitorMcpCommandPolicy.modeAllowlist)
          Input(
            controller: allowCtrl,
            label: llmL10n.permAllow,
            hint: 'df *',
            maxLines: 3,
            minLines: 1,
            suggestion: false,
          ),
      ],
    ],
  );
}

final class _EditedPolicy {
  final List<String> scopes;
  final MonitorMcpCommandPolicy commands;

  const _EditedPolicy(this.scopes, this.commands);
}

Future<_EditedPolicy?> _askPolicy(
  BuildContext context,
  WidgetRef ref,
  MonitorMcpPolicy initial,
) async {
  final configScopes = {...initial.configScopes};
  final permKey = _PermFieldsKey(
    initialScopes: {
      for (final s in initial.scopes)
        if (configScopes.contains(s)) s,
    },
    initialMode: initial.commands.mode,
  );
  final denyCtrl = TextEditingController(text: initial.commands.deny.join('\n'));
  final allowCtrl = TextEditingController(
    text: initial.commands.allow.join('\n'),
  );

  return context.showSheet<_EditedPolicy>(
    title: l10n.monitorMcpGlobalPolicy,
    child: DisposeWith(
      notifiers: [denyCtrl, allowCtrl],
      child: Consumer(
        builder: (_, sheetRef, _) {
          final perm = sheetRef.watch(_permFieldsProvider(permKey));
          final permNotifier = sheetRef.read(
            _permFieldsProvider(permKey).notifier,
          );
          return SingleChildScrollView(
            child: _buildPermissionFields(
              scopes: perm.scopes,
              configScopes: configScopes,
              mode: perm.mode,
              onScopeChanged: permNotifier.setScope,
              onModeChanged: permNotifier.setMode,
              denyCtrl: denyCtrl,
              allowCtrl: allowCtrl,
            ),
          );
        },
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.ok(
        onTap: () {
          final perm = ref.read(_permFieldsProvider(permKey));
          context.popSheet(
            _EditedPolicy(
              _orderedScopes(perm.scopes),
              MonitorMcpCommandPolicy(
                mode: perm.mode,
                allow: _parseLines(allowCtrl.text),
                deny: _parseLines(denyCtrl.text),
              ),
            ),
          );
        },
      ),
    ],
  );
}

Future<String?> _askAndMintToken(
  BuildContext context,
  WidgetRef ref,
  Future<T> Function<T>(Future<T> Function(MonitorHttpClient client)) run, {
  required bool Function() isActive,
}) async {
  final nameCtrl = TextEditingController();
  final daysCtrl = TextEditingController(text: '90');
  final passwordCtrl = TextEditingController();
  final denyCtrl = TextEditingController();
  final allowCtrl = TextEditingController();
  final permKey = _PermFieldsKey(
    initialScopes: {...MonitorApiToken.allScopes},
    initialMode: MonitorMcpCommandPolicy.modeAllowAll,
  );
  var submitting = false;
  BuildContext? sheetContext;

  return context.showSheet<String>(
    title: l10n.monitorMcpNewToken,
    child: DisposeWith(
      notifiers: [nameCtrl, daysCtrl, passwordCtrl, denyCtrl, allowCtrl],
      child: Consumer(
        builder: (innerContext, sheetRef, _) {
          sheetContext = innerContext;
          final perm = sheetRef.watch(_permFieldsProvider(permKey));
          final permNotifier = sheetRef.read(
            _permFieldsProvider(permKey).notifier,
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Input(
                  controller: nameCtrl,
                  label: libL10n.name,
                  icon: Icons.label_outline,
                  autoFocus: true,
                ),
                Input(
                  controller: daysCtrl,
                  label: l10n.monitorMcpDays,
                  icon: Icons.timer_outlined,
                  type: TextInputType.number,
                  suggestion: false,
                ),
                Input(
                  controller: passwordCtrl,
                  label: l10n.monitorCurrentPassword,
                  icon: Icons.password,
                  obscureText: true,
                  suggestion: false,
                ),
                UIs.height7,
                _buildPermissionFields(
                  scopes: perm.scopes,
                  mode: perm.mode,
                  onScopeChanged: permNotifier.setScope,
                  onModeChanged: permNotifier.setMode,
                  denyCtrl: denyCtrl,
                  allowCtrl: allowCtrl,
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.ok(
        onTap: () async {
          if (submitting || !isActive()) return;
          final perm = ref.read(_permFieldsProvider(permKey));
          final trimmed = nameCtrl.text.trim();
          final life = int.tryParse(daysCtrl.text.trim());
          if (trimmed.isEmpty) {
            Toast.show(l10n.monitorMcpNameRequired);
            return;
          }
          if (perm.scopes.isEmpty) {
            Toast.show(l10n.monitorMcpScopesRequired);
            return;
          }
          if (life == null || life < 1 || life > 3650) {
            Toast.show('${libL10n.invalid}: ${l10n.monitorMcpDays}');
            return;
          }
          if (passwordCtrl.text.isEmpty) {
            Toast.show(l10n.monitorMcpPasswordRequired);
            return;
          }
          submitting = true;
          try {
            final created = await run(
              (client) => client.createApiToken(
                name: trimmed,
                password: passwordCtrl.text,
                scopes: _orderedScopes(perm.scopes),
                commands: MonitorMcpCommandPolicy(
                  mode: perm.mode,
                  allow: _parseLines(allowCtrl.text),
                  deny: _parseLines(denyCtrl.text),
                ),
                days: life,
              ),
            );
            final ctx = sheetContext;
            if (ctx != null && ctx.mounted) {
              ctx.popSheet(created.value);
            }
          } catch (e) {
            if (sheetContext?.mounted == true) {
              Toast.show(monitorTokenErrText(e));
            }
          } finally {
            submitting = false;
          }
        },
      ),
    ],
  );
}

final class _EditedToken {
  final String name;
  final List<String> scopes;
  final MonitorMcpCommandPolicy commands;

  const _EditedToken(this.name, this.scopes, this.commands);
}

Future<_EditedToken?> _askEditToken(
  BuildContext context,
  WidgetRef ref,
  MonitorApiToken token,
) async {
  final nameCtrl = TextEditingController(text: token.name);
  final denyCtrl = TextEditingController(text: token.commands.deny.join('\n'));
  final allowCtrl = TextEditingController(
    text: token.commands.allow.join('\n'),
  );
  final permKey = _PermFieldsKey(
    initialScopes: {...token.scopes},
    initialMode: token.commands.mode,
  );

  return context.showSheet<_EditedToken>(
    title: token.name,
    child: DisposeWith(
      notifiers: [nameCtrl, denyCtrl, allowCtrl],
      child: Consumer(
        builder: (_, sheetRef, _) {
          final perm = sheetRef.watch(_permFieldsProvider(permKey));
          final permNotifier = sheetRef.read(
            _permFieldsProvider(permKey).notifier,
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Input(
                  controller: nameCtrl,
                  label: libL10n.name,
                  icon: Icons.label_outline,
                ),
                UIs.height7,
                _buildPermissionFields(
                  scopes: perm.scopes,
                  mode: perm.mode,
                  onScopeChanged: permNotifier.setScope,
                  onModeChanged: permNotifier.setMode,
                  denyCtrl: denyCtrl,
                  allowCtrl: allowCtrl,
                ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      Btn.cancel(),
      Btn.ok(
        onTap: () {
          final perm = ref.read(_permFieldsProvider(permKey));
          final trimmed = nameCtrl.text.trim();
          if (trimmed.isEmpty) {
            Toast.show(l10n.monitorMcpNameRequired);
            return;
          }
          if (perm.scopes.isEmpty) {
            Toast.show(l10n.monitorMcpScopesRequired);
            return;
          }
          context.popSheet(
            _EditedToken(
              trimmed,
              _orderedScopes(perm.scopes),
              MonitorMcpCommandPolicy(
                mode: perm.mode,
                allow: _parseLines(allowCtrl.text),
                deny: _parseLines(denyCtrl.text),
              ),
            ),
          );
        },
      ),
    ],
  );
}

Future<void> _showToken(BuildContext context, String value) async {
  await context.showSheet<void>(
    title: l10n.monitorMcpCreated,
    child: SelectableText(
      value,
      style: const TextStyle(fontFamily: 'monospace', height: 1.5),
    ),
    actions: [
      Btn.text(text: libL10n.copy, onTap: () => Pfs.copy(value)),
      Btn.ok(onTap: () => context.popSheet()),
    ],
  );
}
