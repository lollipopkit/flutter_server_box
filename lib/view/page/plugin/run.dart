import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/local/device.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/plugin/error.dart';
import 'package:server_box/view/widget/actions_sink.dart';
import 'package:server_box/view/widget/plugin_diagnostics_sheet.dart';
import 'package:server_box/view/widget/plugin_glyph.dart';
import 'package:server_box/view/widget/plugin_job_sheet.dart';
import 'package:server_box/view/widget/plugin_permission_sheet.dart';
import 'package:server_box/view/widget/plugin_reactive_view.dart';
import 'package:server_box/view/widget/plugin_ui.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/surface_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

final class PluginRunArgs {
  final String pluginId;
  final String? initialServerId;

  const PluginRunArgs(this.pluginId, {this.initialServerId});
}

class PluginRunPage extends ConsumerStatefulWidget {
  final PluginRunArgs? args;

  /// Where the bar's buttons go when a host draws the bar (e.g. a workspace
  /// pane). Null draws the page's own [CustomAppBar].
  final ActionsSink? actionsSink;

  const PluginRunPage({super.key, this.args, this.actionsSink});

  static const route = AppRoute<void, PluginRunArgs>(
    page: PluginRunPage.new,
    path: '/plugins/run',
  );

  @override
  ConsumerState<PluginRunPage> createState() => _PluginRunPageState();
}

class _PluginRunPageState extends ConsumerState<PluginRunPage> {
  late String _pluginId;
  String? _serverId;

  // Declarative / reactive native UI state
  static int _sessionSeq = 0;
  late String _reactiveSessionBase;
  final PluginReactiveController _reactiveController =
      PluginReactiveController();
  (String, BigInt, String?, String, String)? _attemptedRenderKey;
  int _uiRequestSeq = 0;
  PluginUiSpec? _uiSpec;
  String? _uiTreeServerId;
  String? _uiError;
  bool _loadingUi = false;

  // Cached reactive `PluginUiSpec`s scoped per `PluginService` (only specs with
  // `initAction != null` so non-reactive specs embedding live data directly in
  // `spec()` are never stale).
  static final _specCaches =
      Expando<
        Map<(String, String, BigInt, String, String?, String), PluginUiSpec>
      >('plugin_spec_cache');
  static const _kSpecCacheLimit = 24;

  static Map<(String, String, BigInt, String, String?, String), PluginUiSpec>
  _specCacheFor(PluginService svc) => _specCaches[svc] ??= {};

  static PluginUiSpec? _readCachedSpec(
    PluginService svc,
    (String, String, BigInt, String, String?, String) key,
  ) {
    final cache = _specCacheFor(svc);
    final hit = cache.remove(key);
    if (hit != null) cache[key] = hit;
    return hit;
  }

  static void _writeCachedSpec(
    PluginService svc,
    (String, String, BigInt, String, String?, String) key,
    PluginUiSpec spec,
  ) {
    final cache = _specCacheFor(svc);
    cache.remove(key);
    cache[key] = spec;
    if (cache.length > _kSpecCacheLimit) {
      cache.remove(cache.keys.first);
    }
  }

  // Latest embedded-bar action inputs so busyListenable updates republish to actionsSink.
  List<PluginUiHeaderAction> _sinkHeaderActions = const [];
  bool _sinkHasRefresh = false;
  PluginUiFabSpec? _sinkPrimaryAction;
  Object? _lastSinkSignature;
  /// Actions last written into the sink, cleared on dispose if still shown.
  List<BarAction>? _appliedActions;

  // API console state notified directly to an open developer sheet.
  final ValueNotifier<int> _apiRevision = ValueNotifier<int>(0);
  String? _lastCallOutput;
  String? _lastCallError;
  bool _calling = false;
  bool _openingWebUi = false;
  bool _openingPermissionSheet = false;
  String? _usageRecordedPluginId;

  @override
  void initState() {
    super.initState();
    _pluginId = widget.args?.pluginId ?? '';
    _serverId = widget.args?.initialServerId;
    _reactiveSessionBase = 'plugin_run_${++_sessionSeq}_$_pluginId';
    _reactiveController.busyListenable.addListener(_onReactiveBusyChanged);
  }

  @override
  void didUpdateWidget(covariant PluginRunPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextPluginId = widget.args?.pluginId ?? '';
    final nextServerId = widget.args?.initialServerId;
    if (oldWidget.actionsSink != widget.actionsSink) {
      oldWidget.actionsSink?.publish(this, const []);
      _lastSinkSignature = null;
    }
    if (nextPluginId != _pluginId ||
        (widget.actionsSink != null && nextServerId != _serverId) ||
        (oldWidget.args?.initialServerId != nextServerId &&
            nextServerId != null)) {
      _pluginId = nextPluginId;
      _serverId = nextServerId;
      _reactiveSessionBase = 'plugin_run_${++_sessionSeq}_$_pluginId';
      _uiRequestSeq++;
      _attemptedRenderKey = null;
      _uiSpec = null;
      _uiTreeServerId = null;
      _uiError = null;
      _loadingUi = false;
      _sinkHeaderActions = const [];
      _sinkHasRefresh = false;
      _sinkPrimaryAction = null;
    }
  }

  void _onReactiveBusyChanged() {
    if (!mounted || widget.actionsSink == null) return;
    _publishActionsSink();
  }

  void _publishActionsSink() {
    final sink = widget.actionsSink;
    if (sink == null) return;
    final busy = _reactiveController.busyListenable.value;
    final sig = (
      identityHashCode(_uiSpec),
      busy,
      _sinkHasRefresh,
      _sinkHasRefresh ? libL10n.refresh : null,
      _sinkPrimaryAction?.icon,
      _sinkPrimaryAction?.label,
      Object.hashAll([
        for (final ha in _sinkHeaderActions) (ha.icon, ha.label),
      ]),
    );
    if (_lastSinkSignature == sig) return;
    _lastSinkSignature = sig;
    final actions = <BarAction>[
      for (final ha in _sinkHeaderActions)
        BarAction(
          icon: resolvePluginUiIcon(ha.icon),
          label: ha.label,
          onTap: busy ? null : () => _reactiveController.dispatch(ha.action),
        ),
      if (_sinkPrimaryAction case final fab?)
        BarAction(
          icon: resolvePluginUiIcon(fab.icon),
          label: fab.label,
          onTap: busy ? null : () => _reactiveController.dispatch(fab.action),
        ),
      if (_sinkHasRefresh)
        BarAction(
          icon: Icons.refresh,
          label: libL10n.refresh,
          loading: busy,
          onTap: busy ? null : _reactiveController.refresh,
        ),
    ];
    // Deferred like `ActionsSinkX.publish`, but records what actually landed
    // so [dispose] can retract it even if a later publish never applied.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(widget.actionsSink, sink)) return;
      sink.value = actions;
      _appliedActions = actions;
    });
  }

  Future<String?> _sudoPrompt(String serverId, String? label) {
    if (!mounted) return Future.value(null);
    return SudoPassword.ask(context, serverId, label: label);
  }

  @override
  void dispose() {
    final sink = widget.actionsSink;
    final last = _appliedActions;
    if (sink != null && last != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          if (identical(sink.value, last)) {
            sink.value = const [];
          }
        } catch (_) {
          // Ignore if the host already disposed the sink.
        }
      });
    }
    _reactiveController.busyListenable.removeListener(_onReactiveBusyChanged);
    _reactiveController.dispose();
    _apiRevision.dispose();
    super.dispose();
  }

  bool get _offersLocalDevice =>
      GetIt.I.isRegistered<SettingStore>() && LocalDevice.isOffered;

  List<(String id, String label)> _targetChoices(ServersState servers) {
    final list = <(String, String)>[];
    if (_offersLocalDevice) {
      list.add((LocalDevice.id, libL10n.local));
    }
    final seen = <String>{};
    for (final id in servers.serverOrder) {
      final spi = servers.servers[id];
      if (spi != null && seen.add(id)) {
        list.add((spi.id, spi.name));
      }
    }
    for (final spi in servers.servers.values) {
      if (seen.add(spi.id)) {
        list.add((spi.id, spi.name));
      }
    }
    return list;
  }

  void _ensureTargetSelected(List<(String id, String label)> choices) {
    // Embedded panes (workspace tabs) stay pinned to their tab's server and
    // must never silently redirect to a different host.
    if (widget.actionsSink != null && widget.args?.initialServerId != null) {
      _serverId = widget.args!.initialServerId;
      return;
    }
    if (choices.isEmpty) {
      _serverId = null;
      return;
    }
    if (_serverId == null || !choices.any((e) => e.$1 == _serverId)) {
      _serverId = choices.first.$1;
    }
  }

  static (String, BigInt, String?, String, String) _renderKeyFor(
    ffi.PluginInfo plugin,
    String? serverId,
    String locale,
  ) => (
    plugin.wasmDigest,
    plugin.generation,
    serverId,
    plugin.approvedPermissions.join(','),
    locale,
  );

  ffi.PluginMethodInfo? _findUiMethod(ffi.PluginInfo plugin, String name) {
    for (final m in plugin.methods) {
      if (m.kind == ffi.PluginExportKind.ui && m.name == name) return m;
    }
    return null;
  }

  Map<String, Object?> _filteredArgs(
    ffi.PluginMethodInfo? method,
    Map<String, Object?> candidates,
  ) {
    if (method == null || method.params.isEmpty) return const {};
    return {
      for (final p in method.params)
        if (candidates.containsKey(p)) p: candidates[p],
    };
  }

  Future<void> _renderUi(ffi.PluginInfo plugin) async {
    if (!plugin.enabled || !plugin.hasNativeUi) return;
    final reqSeq = ++_uiRequestSeq;
    final targetServerId = _serverId;
    final uiMethod = _findUiMethod(plugin, 'spec');
    final locale = Localizations.localeOf(context).toLanguageTag();
    final cacheKey = (
      plugin.id,
      plugin.wasmDigest,
      plugin.generation,
      locale,
      targetServerId,
      plugin.approvedPermissions.join(','),
    );
    final svc = ref.read(pluginServiceProvider);
    final cached = _readCachedSpec(svc, cacheKey);
    if (cached != null) {
      setState(() {
        _attemptedRenderKey = _renderKeyFor(plugin, targetServerId, locale);
        _uiSpec = cached;
        _uiTreeServerId = targetServerId;
        _loadingUi = false;
        _uiError = null;
      });
      return;
    }
    setState(() {
      _attemptedRenderKey = _renderKeyFor(plugin, targetServerId, locale);
      if (_uiTreeServerId != targetServerId) {
        _uiSpec = null;
        _uiTreeServerId = null;
      }
      _loadingUi = true;
      _uiError = null;
    });
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final args = _filteredArgs(uiMethod, {
        'serverId': ?targetServerId,
        'locale': locale,
      });
      final spec = await svc.invokeUiSpec(
        container: container,
        pluginId: plugin.id,
        args: args,
        serverId: targetServerId,
        locale: locale,
        sudoPrompt: _sudoPrompt,
      );
      if (!mounted || reqSeq != _uiRequestSeq) return;
      if (spec.initAction != null && spec.initAction!.isNotEmpty) {
        _writeCachedSpec(svc, cacheKey, spec);
      }
      setState(() {
        _uiSpec = spec;
        _uiTreeServerId = targetServerId;
        _loadingUi = false;
      });
    } on ffi.PluginBridgeError catch (e) {
      if (!mounted || reqSeq != _uiRequestSeq) return;
      setState(() {
        _uiError = formatPluginBridgeError(e);
        _loadingUi = false;
      });
    } catch (e) {
      if (!mounted || reqSeq != _uiRequestSeq) return;
      setState(() {
        _uiError = e.toString();
        _loadingUi = false;
      });
    }
  }

  Future<PluginUiActionResult> _onReactiveAction(
    ffi.PluginInfo plugin,
    String actionId,
    Map<String, Object?> payload, {
    required bool isPoll,
  }) {
    final targetServerId = _serverId;
    final actionMethod = _findUiMethod(plugin, 'action');
    final svc = ref.read(pluginServiceProvider);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return svc.invokeUiAction(
      container: ProviderScope.containerOf(context, listen: false),
      pluginId: plugin.id,
      args: _filteredArgs(actionMethod, {
        'actionId': actionId,
        'payload': jsonEncode(payload),
        'serverId': ?targetServerId,
        'locale': locale,
      }),
      serverId: targetServerId,
      locale: locale,
      // Suppress interactive sudo prompts on background poll ticks.
      sudoPrompt: isPoll ? null : _sudoPrompt,
    );
  }

  Future<void> _approvePendingPermissions(ffi.PluginInfo plugin) async {
    if (_openingPermissionSheet) return;
    _openingPermissionSheet = true;
    try {
      final hasPending = plugin.pendingPermissions.isNotEmpty;
      final isBuiltIn =
          plugin.signer == null &&
          await ref.read(pluginServiceProvider).isVerifiedBundled(plugin);
      if (!mounted) return;
      final ok = await showPluginPermissionSheet(
        context,
        title: plugin.title,
        id: plugin.id,
        version: plugin.version,
        permissions: plugin.permissions,
        glyph: plugin.glyph,
        tone: plugin.tone,
        signer: plugin.signer,
        isBuiltIn: isBuiltIn,
        readOnly: !hasPending,
      );
      if (!ok || !hasPending || !mounted) return;
      try {
        await ref
            .read(pluginsProvider.notifier)
            .approvePermissions(
              plugin.id,
              expectedPermissions: plugin.permissions,
            );
        // Updated approvedPermissions changes `_renderKeyFor`, so build() triggers
        // a single fresh `_renderUi` without duplicate concurrent invocations.
      } on ffi.PluginBridgeError catch (e) {
        Toast.error(formatPluginBridgeError(e));
      } catch (e) {
        Toast.error(e.toString());
      }
    } finally {
      _openingPermissionSheet = false;
    }
  }

  void _notifyApiSheet() {
    if (mounted) _apiRevision.value++;
  }

  Future<void> _callApiMethod(
    ffi.PluginInfo plugin,
    ffi.PluginMethodInfo method,
  ) async {
    if (_calling || !plugin.enabled) return;
    final args = <String, Object?>{};
    for (final param in method.params) {
      final value = await context.showInputSheet(
        title: '${method.name} · $param',
        hint: param,
      );
      if (value == null || !mounted) return;
      args[param] = value;
    }
    setState(() {
      _calling = true;
      _lastCallError = null;
      _lastCallOutput = null;
    });
    _notifyApiSheet();
    try {
      final svc = ref.read(pluginServiceProvider);
      final raw = await svc.invoke(
        container: ProviderScope.containerOf(context, listen: false),
        pluginId: plugin.id,
        kind: method.kind,
        method: method.name,
        args: args,
        serverId: _serverId,
      );
      if (!mounted) return;
      setState(() => _lastCallOutput = _prettyJson(raw));
    } on ffi.PluginBridgeError catch (e) {
      if (!mounted) return;
      setState(() => _lastCallError = formatPluginBridgeError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => _lastCallError = e.toString());
    } finally {
      if (mounted) {
        setState(() => _calling = false);
        _notifyApiSheet();
      }
    }
  }

  String _prettyJson(String raw) {
    try {
      return const JsonEncoder.withIndent('  ').convert(jsonDecode(raw));
    } catch (_) {
      return raw;
    }
  }

  Future<void> _openWebUi(ffi.PluginInfo plugin) async {
    if (_openingWebUi) return;
    _openingWebUi = true;
    final preview = ref.read(pluginWebPreviewProvider);
    try {
      final uri = await preview.serve(plugin.sourcePath);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        unawaited(preview.stop());
        if (mounted) Toast.error(l10n.cloudflareBrowserNotOpened);
      }
    } catch (e) {
      unawaited(preview.stop());
      Toast.error(e.toString());
    } finally {
      _openingWebUi = false;
    }
  }

  Future<void> _pickServer(ffi.PluginInfo plugin) async {
    final pick = await pickServerOr<String>(
      context,
      title: libL10n.server,
      selectedId: _serverId == LocalDevice.id ? null : _serverId,
      extras: [
        if (_offersLocalDevice)
          ServerPickerExtra(
            icon: Icons.computer_outlined,
            title: libL10n.local,
            value: LocalDevice.id,
            selected: _serverId == LocalDevice.id,
          ),
      ],
    );
    final picked = switch (pick) {
      PickedServer(:final spi) => spi.id,
      PickedExtra(:final value) => value,
      null => null,
    };
    if (picked == null || picked == _serverId || !mounted) return;
    final pluginsData = ref.read(pluginsProvider).asData?.value;
    final latest = pluginsData != null ? pluginsData.byId(_pluginId) : plugin;
    if (latest == null) return;
    final choices = _targetChoices(ref.read(serversProvider));
    if (!choices.any((c) => c.$1 == picked)) return;
    setState(() {
      _serverId = picked;
      _uiRequestSeq++;
      _attemptedRenderKey = null;
      _uiSpec = null;
      _uiTreeServerId = null;
      _uiError = null;
      _loadingUi = false;
    });
    if (latest.hasNativeUi && latest.enabled) await _renderUi(latest);
  }

  Future<void> _showApiConsoleSheet(ffi.PluginInfo plugin) async {
    final apiMethods = plugin.methods
        .where((m) => m.kind == ffi.PluginExportKind.api)
        .toList(growable: false);
    await context.showSheet<void>(
      title: '${plugin.title} · API',
      child: _apiRevision.listenVal(
        (_) => Builder(
          builder: (ctx) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                if (apiMethods.isEmpty)
                  Text(libL10n.empty, style: UIs.text13Grey)
                else
                  for (final m in apiMethods)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.play_arrow_rounded),
                      title: Text(
                        m.name,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                      subtitle: m.params.isEmpty
                          ? null
                          : Text(m.params.join(', '), style: UIs.text12Grey),
                      enabled: plugin.enabled && !_calling,
                      onTap: () => _callApiMethod(plugin, m),
                    ),
                if (_calling)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(child: LoadingRing.small),
                  ),
                if (_lastCallError case final err?)
                  Text(
                    err,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                if (_lastCallOutput case final out?)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SelectableText(
                      out,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: Btnx.oks,
    );
  }

  Future<void> _showPluginActionsSheet(
    ffi.PluginInfo plugin, {
    List<PluginUiHeaderAction> overflowHeaderActions = const [],
  }) async {
    final apiCount = plugin.methods
        .where((m) => m.kind == ffi.PluginExportKind.api)
        .length;
    final jobMethods = plugin.methods
        .where((m) => m.kind == ffi.PluginExportKind.job)
        .toList();
    final action = await showRowsSheet<String>(
      context,
      title: plugin.title,
      rows: (sheetCtx) => [
        for (var i = 0; i < overflowHeaderActions.length; i++)
          ListTile(
            leading: Icon(resolvePluginUiIcon(overflowHeaderActions[i].icon)),
            title: Text(overflowHeaderActions[i].label),
            onTap: () => sheetCtx.popSheet('hdr:$i'),
          ),
        ListTile(
          leading: const Icon(Icons.shield_outlined),
          title: Text(l10n.pluginPermissions),
          trailing: Text(
            '${plugin.approvedPermissions.length}/${plugin.permissions.length}',
            style: UIs.text12Grey,
          ),
          onTap: () => sheetCtx.popSheet('perms'),
        ),
        ListTile(
          leading: const Icon(Icons.dns_outlined),
          title: Text(l10n.pluginServerScope),
          trailing: Text(
            () {
              final allowed = ref
                  .read(pluginServiceProvider)
                  .allowedServersFor(plugin.id);
              return allowed == null
                  ? l10n.pluginAllServers
                  : '${allowed.length}';
            }(),
            style: UIs.text12Grey,
          ),
          onTap: () => sheetCtx.popSheet('scope'),
        ),
        ListTile(
          leading: const Icon(Icons.analytics_outlined),
          title: Text(l10n.pluginDiagnostics),
          trailing: Text(
            '${ref.read(pluginServiceProvider).diagnostics.callsFor(plugin.id).length}',
            style: UIs.text12Grey,
          ),
          onTap: () => sheetCtx.popSheet('diag'),
        ),
        ListTile(
          leading: const Icon(Icons.refresh),
          title: Text(l10n.pluginReload),
          trailing: Text(
            'gen ${plugin.generation}',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          onTap: () => sheetCtx.popSheet('reload'),
        ),
        if (apiCount > 0)
          ListTile(
            leading: const Icon(Icons.terminal_rounded),
            title: const Text('API'),
            trailing: Text('$apiCount', style: UIs.text12Grey),
            onTap: () => sheetCtx.popSheet('api'),
          ),
        if (jobMethods.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.play_circle_outline_rounded),
            title: Text(l10n.pluginJobs),
            trailing: Text('${jobMethods.length}', style: UIs.text12Grey),
            onTap: () => sheetCtx.popSheet('jobs'),
          ),
        if (plugin.hasWebUi)
          ListTile(
            leading: const Icon(Icons.public),
            title: Text('${libL10n.open} Web UI'),
            onTap: () => sheetCtx.popSheet('web'),
          ),
        ListTile(
          leading: Icon(
            Icons.delete_outline,
            color: Theme.of(sheetCtx).colorScheme.error,
          ),
          title: Text(
            libL10n.delete,
            style: TextStyle(color: Theme.of(sheetCtx).colorScheme.error),
          ),
          onTap: () => sheetCtx.popSheet('delete'),
        ),
      ],
      actions: (_) => [Btn.cancel()],
    );
    if (!mounted || action == null) return;
    if (action.startsWith('hdr:')) {
      final idx = int.tryParse(action.substring(4));
      if (idx != null && idx >= 0 && idx < overflowHeaderActions.length) {
        await _reactiveController.dispatch(overflowHeaderActions[idx].action);
      }
      return;
    }
    switch (action) {
      case 'perms':
        await _approvePendingPermissions(plugin);
      case 'scope':
        await showPluginServerScopeSheet(
          context,
          plugin: plugin,
          service: ref.read(pluginServiceProvider),
          choices: _targetChoices(ref.read(serversProvider)),
        );
      case 'diag':
        await showPluginDiagnosticsSheet(
          context,
          plugin: plugin,
          service: ref.read(pluginServiceProvider),
        );
      case 'reload':
        try {
          final next = await ref
              .read(pluginsProvider.notifier)
              .reloadPlugin(plugin.id);
          if (mounted) {
            Toast.success('gen ${next.generation}');
            // Bumped generation updates `_renderKeyFor`, triggering a single reload in build().
          }
        } on ffi.PluginBridgeError catch (e) {
          Toast.error(formatPluginBridgeError(e));
        }
      case 'api':
        await _showApiConsoleSheet(plugin);
      case 'jobs':
        await _showJobsSheet(plugin, jobMethods);
      case 'web':
        await _openWebUi(plugin);
      case 'delete':
        final ok = await context.showSheet<bool>(
          title: libL10n.delete,
          child: Text('${plugin.title} (${plugin.id})'),
          actions: Btnx.cancelRedOk,
        );
        if (ok == true && mounted) {
          try {
            await ref.read(pluginsProvider.notifier).remove(plugin.id);
            if (mounted) Navigator.of(context).maybePop();
          } on ffi.PluginBridgeError catch (e) {
            Toast.error(formatPluginBridgeError(e));
          }
        }
    }
  }

  Future<void> _showJobsSheet(
    ffi.PluginInfo plugin,
    List<ffi.PluginMethodInfo> jobs,
  ) async {
    if (!plugin.enabled || jobs.isEmpty || !mounted) return;
    // Capture the active server before opening sheets so concurrent server-list
    // updates can never silently redirect the job to a different host.
    final targetServerId = _serverId;
    final chosen = jobs.length == 1
        ? jobs.first
        : await showRowsSheet<ffi.PluginMethodInfo>(
            context,
            title: l10n.pluginJobs,
            rows: (sheetCtx) => [
              for (final m in jobs)
                ListTile(
                  leading: const Icon(Icons.play_arrow_rounded),
                  title: Text(m.name),
                  onTap: () => sheetCtx.popSheet(m),
                ),
            ],
            actions: (_) => [Btn.cancel()],
          );
    if (chosen == null || !mounted) return;
    final args = <String, Object?>{};
    for (final param in chosen.params) {
      final value = await context.showInputSheet(
        title: '${chosen.name} · $param',
        hint: param,
      );
      if (value == null || !mounted) return;
      args[param] = value;
    }
    if (targetServerId != null) {
      final choices = _targetChoices(ref.read(serversProvider));
      if (!choices.any((c) => c.$1 == targetServerId)) {
        Toast.error(l10n.pluginServerUnavailable);
        return;
      }
    }
    await showPluginJobSheet(
      context,
      pluginId: plugin.id,
      method: chosen.name,
      args: args,
      title: chosen.name,
      serverId: targetServerId,
      sudoPrompt: _sudoPrompt,
    );
  }

  Widget _buildAppBarTitle(
    BuildContext context, {
    required String title,
    required ffi.PluginInfo? plugin,
    required String? selectedLabel,
    required List<(String id, String label)> choices,
  }) {
    if (selectedLabel == null) {
      return Text(
        title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    }
    if (plugin == null || choices.length <= 1) {
      return TwoLineText(up: title, down: selectedLabel);
    }
    final scheme = Theme.of(context).colorScheme;
    final subColor = scheme.onSurfaceVariant;
    return Tooltip(
      message: libL10n.server,
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _pickServer(plugin),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: CustomAppBar.appBarHeight,
              minWidth: 44,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            selectedLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.15,
                              color: subColor,
                              fontWeight: FontWeight.w400,
                            ),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.expand_more, size: 13, color: subColor),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (pluginsLoading, plugin) = ref.watch(
      pluginsProvider.select(
        (async) => (async.isLoading, async.asData?.value.byId(_pluginId)),
      ),
    );
    final choices = ref
        .watch(serversProvider.select((s) => _TargetChoices(_targetChoices(s))))
        .items;
    _ensureTargetSelected(choices);

    if (plugin != null && _usageRecordedPluginId != plugin.id) {
      _usageRecordedPluginId = plugin.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) recordPluginUsage(plugin.id);
      });
    }

    if (plugin != null && plugin.hasNativeUi && plugin.enabled) {
      final locale = Localizations.localeOf(context).toLanguageTag();
      final desiredKey = _renderKeyFor(plugin, _serverId, locale);
      if (_attemptedRenderKey != desiredKey) {
        _attemptedRenderKey = desiredKey;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _renderUi(plugin);
        });
      }
    }

    final selectedLabel = choices.isEmpty
        ? null
        : choices
              .firstWhere((e) => e.$1 == _serverId, orElse: () => choices.first)
              .$2;
    final warnColor = PluginGlyphBadge.resolveTone(context, 'warn');

    final hasCurrentUi = _uiTreeServerId == _serverId;
    final currentSpec = hasCurrentUi && (plugin?.enabled ?? false)
        ? _uiSpec
        : null;

    return LayoutBuilder(
      builder: (context, cons) {
        final wide = cons.maxWidth >= 720;
        final fabSpec = currentSpec?.fab;
        final refreshAction = currentSpec?.refreshAction;
        final allHeaderActions = [
          for (final ha
              in currentSpec?.headerActions ?? const <PluginUiHeaderAction>[])
            if (!_isDuplicateRefreshHeaderAction(ha, refreshAction)) ha,
        ];
        final inlineHeaderActions = wide
            ? allHeaderActions
            : allHeaderActions.take(1).toList(growable: false);
        final overflowHeaderActions = wide
            ? const <PluginUiHeaderAction>[]
            : allHeaderActions.skip(1).toList(growable: false);
        final sink = widget.actionsSink;
        if (sink != null) {
          _sinkHeaderActions = allHeaderActions;
          _sinkHasRefresh = currentSpec?.refreshAction != null;
          _sinkPrimaryAction = fabSpec;
          _publishActionsSink();
        }
        return Scaffold(
          appBar: sink != null
              ? null
              : CustomAppBar(
                  title: _buildAppBarTitle(
                    context,
                    title: plugin?.title ?? _pluginId,
                    plugin: plugin,
                    selectedLabel: selectedLabel,
                    choices: choices,
                  ),
                  actions: [
                    if (currentSpec != null)
                      _reactiveController.busyListenable.listenVal(
                        (busy) {
                          final disabledColor = busy
                              ? Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.38)
                              : null;
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final ha in inlineHeaderActions)
                                Btn.icon(
                                  icon: Icon(
                                    resolvePluginUiIcon(ha.icon),
                                    size: 18,
                                    color: disabledColor,
                                  ),
                                  text: ha.label,
                                  onTap: busy
                                      ? null
                                      : () => _reactiveController.dispatch(
                                          ha.action,
                                        ),
                                ),
                              if (fabSpec != null)
                                Btn.icon(
                                  icon: Icon(
                                    resolvePluginUiIcon(fabSpec.icon),
                                    size: 18,
                                    color: disabledColor,
                                  ),
                                  text: fabSpec.label,
                                  onTap: busy
                                      ? null
                                      : () => _reactiveController.dispatch(
                                          fabSpec.action,
                                        ),
                                ),
                              if (currentSpec.refreshAction != null)
                                if (busy)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: LoadingRing.inline,
                                  )
                                else
                                  Btn.icon(
                                    icon: const Icon(Icons.refresh, size: 18),
                                    text: libL10n.refresh,
                                    onTap: _reactiveController.refresh,
                                  ),
                            ],
                          );
                        },
                      ),
                    if (plugin != null)
                      Btn.icon(
                        icon: const Icon(Icons.more_vert),
                        text: MaterialLocalizations.of(context).showMenuTooltip,
                        onTap: () => _showPluginActionsSheet(
                          plugin,
                          overflowHeaderActions: overflowHeaderActions,
                        ),
                      ),
                  ],
                ),
          body: pluginsLoading && plugin == null
              ? const Center(child: LoadingRing.medium)
              : plugin == null
              ? Center(child: Text(libL10n.empty, style: UIs.text13Grey))
              : _buildScrollBody(context, plugin, warnColor, wide: wide),
        );
      },
    );
  }

  Widget _buildScrollBody(
    BuildContext context,
    ffi.PluginInfo plugin,
    Color warnColor, {
    required bool wide,
  }) {
    final hasCurrentUi = _uiTreeServerId == _serverId;
    final currentSpec = hasCurrentUi ? _uiSpec : null;
    final hPad = wide ? 20.0 : 13.0;
    final pagePadding = EdgeInsets.fromLTRB(hPad, 12, hPad, 24);
    final pendingPermsCard = plugin.pendingPermissions.isEmpty
        ? null
        : CardX(
            radius: kSurfaceCardRadius,
            child: ListTile(
              leading: Icon(Icons.gpp_maybe_outlined, color: warnColor),
              title: Text(l10n.pluginPermissionsPending),
              subtitle: Text(
                plugin.pendingPermissions.join(', '),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Btn.text(
                text: l10n.pluginGrant,
                textStyle: TextStyle(
                  color: warnColor,
                  fontWeight: FontWeight.w600,
                ),
                onTap: () => _approvePendingPermissions(plugin),
              ),
            ),
          );
    final uiErrorCard = _uiError == null
        ? null
        : CardX(
            radius: kSurfaceCardRadius,
            child: ListTile(
              leading: Icon(
                Icons.error_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(_uiError!),
              trailing: Btn.icon(
                icon: const Icon(Icons.refresh, size: 18),
                text: libL10n.refresh,
                onTap: () => _renderUi(plugin),
              ),
            ),
          );

    if (plugin.enabled && plugin.hasNativeUi && currentSpec != null) {
      final headers = <Widget>[
        if (pendingPermsCard != null)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 10),
            sliver: SliverToBoxAdapter(child: pendingPermsCard),
          ),
        if (uiErrorCard != null)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 10),
            sliver: SliverToBoxAdapter(child: uiErrorCard),
          ),
      ];
      return PluginReactiveView(
        sessionId:
            '${_reactiveSessionBase}_${_serverId ?? ''}_${Localizations.localeOf(context).toLanguageTag()}',
        spec: currentSpec,
        serverId: _serverId,
        controller: _reactiveController,
        scrollable: true,
        headerSlivers: headers,
        scrollPadding: pagePadding,
        scrollPhysics: currentSpec.refreshAction != null
            ? const AlwaysScrollableScrollPhysics()
            : null,
        onRefresh: currentSpec.refreshAction != null
            ? _reactiveController.refresh
            : null,
        onRunJob: (method, args, title) => showPluginJobSheet(
          context,
          pluginId: plugin.id,
          method: method,
          args: args,
          title: title,
          serverId: _serverId,
          sudoPrompt: _sudoPrompt,
        ),
        onRemoteAction: (actionId, payload, {required isPoll}) =>
            _onReactiveAction(
              plugin,
              actionId,
              payload,
              isPoll: isPoll,
            ),
      );
    }

    if (plugin.enabled &&
        plugin.hasNativeUi &&
        currentSpec == null &&
        (_loadingUi || uiErrorCard == null)) {
      if (pendingPermsCard == null) {
        return const Center(child: LoadingRing.medium);
      }
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: kPluginWorkspaceMaxWidth,
                  ),
                  child: pendingPermsCard,
                ),
              ),
            ),
          ),
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: LoadingRing.medium),
          ),
        ],
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pendingPermsCard != null) ...[
          pendingPermsCard,
          const SizedBox(height: 10),
        ],
        if (!plugin.enabled)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: FilledButton.tonal(
                onPressed: () async {
                  try {
                    await ref
                        .read(pluginsProvider.notifier)
                        .setEnabled(plugin.id, enabled: true);
                  } on ffi.PluginBridgeError catch (e) {
                    Toast.error(formatPluginBridgeError(e));
                  }
                },
                child: Text(l10n.enable),
              ),
            ),
          )
        else if (plugin.hasNativeUi) ...[
          if (uiErrorCard != null) ...[
            uiErrorCard,
            const SizedBox(height: 10),
          ],
        ] else if (plugin.hasWebUi)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: FilledButton.icon(
                onPressed: () => _openWebUi(plugin),
                icon: const Icon(Icons.public, size: 18),
                label: Text('${libL10n.open} Web UI'),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: FilledButton.tonalIcon(
                onPressed: () => _showApiConsoleSheet(plugin),
                icon: const Icon(Icons.terminal_rounded, size: 18),
                label: const Text('API'),
              ),
            ),
          ),
      ],
    );
    return ListView(
      padding: pagePadding,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: kPluginWorkspaceMaxWidth,
            ),
            child: content,
          ),
        ),
      ],
    );
  }
}

final class _TargetChoices {
  final List<(String id, String label)> items;
  const _TargetChoices(this.items);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _TargetChoices || other.items.length != items.length) {
      return false;
    }
    for (var i = 0; i < items.length; i++) {
      if (other.items[i] != items[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(items);
}

bool _isDuplicateRefreshHeaderAction(
  PluginUiHeaderAction ha,
  String? refreshAction,
) {
  if (refreshAction == null) return false;
  return switch (ha.action) {
    PluginUiActionRemote(
      :final action,
      :final args,
      :final sendKeys,
      :final fromRow,
      :final confirm,
    ) =>
      action == refreshAction &&
          args.isEmpty &&
          sendKeys.isEmpty &&
          fromRow.isEmpty &&
          confirm == null,
    _ => false,
  };
}
