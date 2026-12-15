import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/server/monitor/monitor_api_token.dart';
import 'package:server_box/data/provider/app_mcp/app_mcp.dart';
import 'package:server_box/data/provider/app_mcp/app_mcp_tokens.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';

enum _McpListenPreset { all, lan, local, custom }

extension McpSettingEntries on AppSettingsHost {
  List<SettingsGroup> buildMcpSettings() {
    final l10n = context.l10n;
    return [
      SettingsGroup(l10n.connection, [
        SettingsRow(
          l10n.enable,
          () => ValueListenableBuilder(
            valueListenable: appMcpListener,
            builder: (context, server, _) {
              Future<void> set(bool enabled) async {
                if (enabled && !await AppAuth.confirm()) return;
                if (!context.mounted) return;
                try {
                  await configureAppMcp(
                    ProviderScope.containerOf(context, listen: false),
                    enabled: enabled,
                  );
                } catch (e, s) {
                  if (context.mounted) context.showErrSheet(e, s, 'MCP');
                }
              }

              return ListTile(
                leading: const Icon(Icons.power_settings_new),
                title: Text(l10n.enable),
                trailing: SwitchX(value: server != null, onChanged: set),
                onTap: () => set(server == null),
              );
            },
          ),
        ),
        SettingsRow(
          l10n.virtHwListen,
          () => ListenBuilder(
            listenable: Stores.setting.appMcp.listenable(),
            builder: () => ListTile(
              leading: const Icon(Icons.settings_ethernet),
              title: Text(l10n.virtHwListen),
              subtitle: Text(appMcpListen),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: _chooseMcpListen,
            ),
          ),
          keywords: 'IP port Wi-Fi LAN Tailscale',
        ),
        SettingsRow(
          l10n.monitorMcpEndpoint,
          () => ListenBuilder(
            listenable: Stores.setting.appMcp.listenable(),
            builder: () => const _McpEndpoints(),
          ),
        ),
      ]),
      SettingsGroup(l10n.monitorMcpTokens, [
        SettingsRow(
          l10n.monitorMcpNewToken,
          () => const _McpTokens(),
          keywords: 'API token',
        ),
      ]),
    ];
  }

  Future<void> _chooseMcpListen() async {
    final l10n = context.l10n;
    final current = appMcpListen;
    final endpoint = appMcpEndpoint(current);
    final ipv6 = endpoint.host.contains(':');
    final all = ipv6 ? InternetAddress.anyIPv6 : InternetAddress.anyIPv4;
    final local = ipv6
        ? InternetAddress.loopbackIPv6
        : InternetAddress.loopbackIPv4;
    final preset = await context.showPickSingleSheet(
      title: l10n.virtHwListen,
      items: _McpListenPreset.values,
      display: (preset) => switch (preset) {
        _McpListenPreset.all => '${libL10n.all} (${all.address})',
        _McpListenPreset.lan => '${l10n.lan} (Wi-Fi / Tailscale)',
        _McpListenPreset.local => '${l10n.thisDevice} (${local.address})',
        _McpListenPreset.custom => libL10n.custom,
      },
    );
    if (preset == null || !mounted) return;
    try {
      final listen = switch (preset) {
        _McpListenPreset.all => appMcpListenAt(all, endpoint.port),
        _McpListenPreset.local => appMcpListenAt(local, endpoint.port),
        _McpListenPreset.lan => await _chooseMcpInterface(endpoint.port),
        _McpListenPreset.custom => await context.showInputSheet(
          title: l10n.virtHwListen,
          label: l10n.appMcpAddress,
          initial: current,
        ),
      };
      if (listen == null || !mounted) return;
      if (!await AppAuth.confirm() || !mounted) return;
      await configureAppMcp(
        ProviderScope.containerOf(context, listen: false),
        enabled: appMcpListener.value != null,
        listen: listen,
      );
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, 'MCP');
    }
  }

  Future<String?> _chooseMcpInterface(int port) async {
    final interfaces = await appMcpInterfaces();
    if (!mounted) return null;
    if (interfaces.isEmpty) {
      await context.showSheet(
        title: context.l10n.lan,
        child: Text(libL10n.empty),
      );
      return null;
    }
    final selected = await context.showPickSingleSheet(
      title: context.l10n.lan,
      items: interfaces,
      display: (item) => '${item.interfaceName} · ${item.address.address}',
    );
    return selected == null ? null : appMcpListenAt(selected.address, port);
  }
}

/// Where a client reaches the listener: the address it is bound to, or on
/// a wildcard every address another machine can reach.
class _McpEndpoints extends StatelessWidget {
  const _McpEndpoints();

  @override
  Widget build(BuildContext context) {
    final bound = appMcpEndpoint(appMcpListen);
    if (bound.host != '0.0.0.0' && bound.host != '::') {
      return _tile(context, bound);
    }
    return FutureBuilder(
      future: appMcpInterfaces(),
      builder: (context, snapshot) {
        final ipv6 = bound.host == '::';
        final items = snapshot.data;
        final urls = [
          if (items != null)
            for (final item in items)
              if (ipv6 || item.address.type == InternetAddressType.IPv4)
                bound.replace(host: item.address.address),
        ];
        if (urls.isEmpty) return _tile(context, null);
        return Column(children: [for (final url in urls) _tile(context, url)]);
      },
    );
  }

  Widget _tile(BuildContext context, Uri? url) => ListTile(
    leading: const Icon(Icons.link),
    title: Text(context.l10n.monitorMcpEndpoint),
    subtitle: url == null ? Text(libL10n.empty) : SelectableText('$url'),
    trailing: url == null
        ? null
        : IconButton(
            icon: const Icon(Icons.copy),
            tooltip: libL10n.copy,
            onPressed: () => Pfs.copy('$url'),
          ),
  );
}

String _mcpScopeName(String scope) => switch (scope) {
  MonitorApiToken.scopeRead => l10n.monitorMcpScopeRead,
  MonitorApiToken.scopeExec => l10n.monitorMcpScopeExec,
  MonitorApiToken.scopeProcess => l10n.monitorMcpScopeProcess,
  MonitorApiToken.scopeService => l10n.monitorMcpScopeService,
  MonitorApiToken.scopeContainer => l10n.monitorMcpScopeContainer,
  appMcpScopeSettings => libL10n.setting,
  _ => scope,
};

final _mcpRegistryProvider = FutureProvider.autoDispose(
  (_) => loadMcpRegistry(appMcpRegistryFile),
  retry: (_, _) => null,
);

class _McpTokens extends ConsumerWidget {
  const _McpTokens();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final registryAsync = ref.watch(_mcpRegistryProvider);
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.add),
          title: Text(l10n.monitorMcpNewToken),
          onTap: () => _add(context, ref),
        ),
        registryAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => ListTile(
            title: Text('$error'),
            trailing: IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: libL10n.retry,
              onPressed: () => ref.invalidate(_mcpRegistryProvider),
            ),
          ),
          data: (registry) {
            if (registry.tokens.isEmpty) {
              return ListTile(
                title: Text(l10n.monitorMcpNoTokens, style: UIs.textGrey),
              );
            }
            return Column(
              children: [
                for (final token in registry.tokens)
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: Text(token.name),
                    subtitle: Text(
                      token.scopes?.map(_mcpScopeName).join(' · ') ??
                          libL10n.all,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: l10n.monitorMcpRevoke,
                      onPressed: () => _revoke(context, ref, token),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    AppMcpToken token,
  ) async {
    final ok = await context.showSheet<bool>(
      title: l10n.monitorMcpRevoke,
      child: Text(l10n.monitorMcpRevokeHint(token.name)),
      actions: Btnx.cancelOk,
    );
    if (ok != true || !context.mounted) return;
    try {
      await revokeMcpToken(appMcpRegistryFile, token.id);
      if (context.mounted) ref.invalidate(_mcpRegistryProvider);
    } catch (e, s) {
      if (context.mounted) context.showErrSheet(e, s, 'MCP');
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    if (!await AppAuth.confirm() || !context.mounted) return;
    final name = await context.showInputSheet(
      title: l10n.monitorMcpNewToken,
      label: libL10n.name,
    );
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    final all = appMcpScopes();
    final scopes = await context.showPickSheet<String>(
      title: name.trim(),
      items: all,
      display: _mcpScopeName,
      initial: all,
    );
    if (scopes == null || scopes.isEmpty || !context.mounted) return;
    try {
      final token = await createMcpToken(
        appMcpRegistryFile,
        name,
        // Every scope is stored as none named, so a newer build's reach too.
        scopes: scopes.length == all.length ? null : scopes,
      );
      if (!context.mounted) return;
      ref.invalidate(_mcpRegistryProvider);
      await context.showSheet<void>(
        title: name.trim(),
        child: SelectableText(token),
        actions: [
          Btn.text(text: libL10n.copy, onTap: () => Pfs.copy(token)),
          Btn.ok(onTap: () => context.popSheet()),
        ],
      );
    } catch (e, s) {
      if (context.mounted) context.showErrSheet(e, s, 'MCP');
    }
  }
}
