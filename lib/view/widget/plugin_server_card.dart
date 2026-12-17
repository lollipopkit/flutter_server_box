import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/plugin/error.dart';
import 'package:server_box/view/page/plugin/run.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/plugin_ui.dart';

/// Native server-detail card slot rendered for any enabled plugin exporting `ui.card`.
///
/// Mirrors the visual chrome of native detail cards ([ServerDetailInfoCard],
/// `DetailTopProcsTable`) across Bento and Crisp styles, automatically refreshes
/// in place when the plugin hot-reloads or gains newly approved permissions, and
/// resets immediately when switching servers.
class PluginServerCard extends ConsumerStatefulWidget {
  final ffi.PluginInfo plugin;
  final String serverId;
  final StatusLayoutStyle style;

  const PluginServerCard({
    super.key,
    required this.plugin,
    required this.serverId,
    this.style = StatusLayoutStyle.bento,
  });

  @override
  ConsumerState<PluginServerCard> createState() => _PluginServerCardState();
}

class _PluginServerCardState extends ConsumerState<PluginServerCard> {
  int _seq = 0;
  PluginUiNode? _node;
  String? _error;
  bool _loading = false;
  int _lastLoadedRevision = 0;
  bool _metricsRefreshPending = false;
  Timer? _metricsRefreshTimer;
  DateTime? _lastMetricsRefreshAt;

  static const _metricsRefreshCooldown = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    _loading = true;
    unawaited(_loadCard(notifyStart: false));
  }

  @override
  void dispose() {
    _metricsRefreshTimer?.cancel();
    super.dispose();
  }

  bool get _listensToMetrics =>
      widget.plugin.hasProbes ||
      widget.plugin.approvedPermissions.contains('status') ||
      widget.plugin.approvedPermissions.contains('metrics');

  void _scheduleMetricsRefresh() {
    if (!mounted || !_listensToMetrics) return;
    if (_loading) {
      _metricsRefreshPending = true;
      return;
    }
    final now = DateTime.now();
    final last = _lastMetricsRefreshAt;
    if (last != null && now.difference(last) < _metricsRefreshCooldown) {
      _metricsRefreshTimer ??= Timer(
        _metricsRefreshCooldown - now.difference(last),
        () {
          _metricsRefreshTimer = null;
          if (!mounted) return;
          if (_loading) {
            _metricsRefreshPending = true;
            return;
          }
          _lastMetricsRefreshAt = DateTime.now();
          unawaited(_loadCard(notifyStart: false));
        },
      );
      return;
    }
    _lastMetricsRefreshAt = now;
    unawaited(_loadCard(notifyStart: false));
  }

  @override
  void didUpdateWidget(covariant PluginServerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final identityChanged =
        widget.serverId != oldWidget.serverId ||
        widget.plugin.id != oldWidget.plugin.id;
    final versionOrGrantChanged =
        widget.plugin.generation != oldWidget.plugin.generation ||
        !listEquals(
          widget.plugin.approvedPermissions,
          oldWidget.plugin.approvedPermissions,
        );
    if (identityChanged) {
      _metricsRefreshTimer?.cancel();
      _metricsRefreshTimer = null;
      _lastMetricsRefreshAt = null;
      _lastLoadedRevision = 0;
      _metricsRefreshPending = false;
      _node = null;
      _error = null;
      _loading = true;
      unawaited(_loadCard(notifyStart: false));
    } else if (versionOrGrantChanged) {
      _error = null;
      _loading = true;
      unawaited(_loadCard(notifyStart: false));
    }
  }

  ffi.PluginMethodInfo? _findUiMethod(String name) {
    for (final m in widget.plugin.methods) {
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

  Future<void> _loadCard({bool notifyStart = true}) async {
    final reqSeq = ++_seq;
    final method = _findUiMethod('card');
    if (notifyStart && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final svc = ref.read(pluginServiceProvider);
      final node = await svc.invokeUi(
        container: ProviderScope.containerOf(context, listen: false),
        pluginId: widget.plugin.id,
        method: 'card',
        args: _filteredArgs(method, {'serverId': widget.serverId}),
        serverId: widget.serverId,
      );
      if (!mounted || reqSeq != _seq) return;
      _lastLoadedRevision = ref.read(
        pluginMetricsRevisionProvider(widget.serverId),
      );
      setState(() {
        _node = node;
        _error = null;
      });
    } on ffi.PluginBridgeError catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() => _error = formatPluginBridgeError(e));
    } catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && reqSeq == _seq) {
        setState(() => _loading = false);
        if (_metricsRefreshPending) {
          _metricsRefreshPending = false;
          _scheduleMetricsRefresh();
        }
      }
    }
  }

  Future<void> _onAction(String actionId, Map<String, Object?> payload) async {
    if (_loading) return;
    final actionMethod = _findUiMethod('action');
    if (actionMethod == null) return;
    final reqSeq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final svc = ref.read(pluginServiceProvider);
      await svc.invokeUiAction(
        container: ProviderScope.containerOf(context, listen: false),
        pluginId: widget.plugin.id,
        args: _filteredArgs(actionMethod, {
          'actionId': actionId,
          'payload': jsonEncode(payload),
          'serverId': widget.serverId,
        }),
        serverId: widget.serverId,
        sudoPrompt: (sid, label) => mounted
            ? SudoPassword.ask(context, sid, label: label)
            : Future.value(null),
      );
      if (!mounted || reqSeq != _seq) return;
      await _loadCard();
    } on ffi.PluginBridgeError catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() {
        _error = formatPluginBridgeError(e);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _openPlugin() => PluginRunPage.route.go(
    context,
    args: PluginRunArgs(widget.plugin.id, initialServerId: widget.serverId),
  );

  @override
  Widget build(BuildContext context) {
    if (_listensToMetrics) {
      ref.listen<int>(pluginMetricsRevisionProvider(widget.serverId), (
        prev,
        next,
      ) {
        if (prev != null && next != prev && next > _lastLoadedRevision) {
          _scheduleMetricsRefresh();
        }
      });
    }
    if (_node is PluginUiHidden && _error == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = widget.style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.48 : 0.28,
    );

    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isCrisp ? widget.plugin.title.toUpperCase() : widget.plugin.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: isCrisp
                    ? TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: scheme.onSurface,
                      )
                    : const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
              ),
            ),
            if (widget.plugin.isDev) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'gen ${widget.plugin.generation}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (_loading && _node != null)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: SizedLoading(
                  14,
                  padding: 0,
                  builder: SizedLoading.circularBuilder,
                ),
              ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
        if (_loading && _node == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: SizedLoading.small,
          ),
        if (_error case final err?)
          Text(
            err,
            style: TextStyle(fontSize: 12, color: scheme.error),
          ),
        if (_node case final node?)
          PluginUiView(
            root: node,
            busy: _loading,
            compact: true,
            serverId: widget.serverId,
            onAction: _onAction,
          ),
      ],
    );

    if (isCrisp) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: hairline, width: 1)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _openPlugin,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 11, 4, 4),
                child: inner,
              ),
            ),
          ),
        ),
      );
    }

    return CardX(
      radius: BorderRadius.circular(14),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: hairline, width: 0.9),
        ),
        child: InkWell(
          onTap: _openPlugin,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: inner,
          ),
        ),
      ),
    );
  }
}
