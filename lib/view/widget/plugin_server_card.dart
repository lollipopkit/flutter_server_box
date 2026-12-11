import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/plugin/error.dart';
import 'package:server_box/view/page/plugin/run.dart';
import 'package:server_box/view/widget/plugin_glyph.dart';
import 'package:server_box/view/widget/plugin_ui.dart';

/// Native server-detail card slot rendered for any enabled plugin exporting `ui.card`.
///
/// Automatically refreshes in place when the plugin hot-reloads or gains
/// newly approved permissions, and resets immediately when switching servers.
class PluginServerCard extends ConsumerStatefulWidget {
  final ffi.PluginInfo plugin;
  final String serverId;

  const PluginServerCard({
    super.key,
    required this.plugin,
    required this.serverId,
  });

  @override
  ConsumerState<PluginServerCard> createState() => _PluginServerCardState();
}

class _PluginServerCardState extends ConsumerState<PluginServerCard> {
  int _seq = 0;
  PluginUiNode? _node;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loading = true;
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
      _node = null;
      _error = null;
      _loading = true;
      unawaited(_loadCard(notifyStart: false));
    } else if (versionOrGrantChanged) {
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
      setState(() => _node = node);
    } on ffi.PluginBridgeError catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() => _error = formatPluginBridgeError(e));
    } catch (e) {
      if (!mounted || reqSeq != _seq) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && reqSeq == _seq) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _onAction(String actionId, Map<String, Object?> payload) async {
    if (_loading) return;
    final eventMethod = _findUiMethod('onEvent');
    if (eventMethod == null) return;
    final reqSeq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final svc = ref.read(pluginServiceProvider);
      await svc.invokeUi(
        container: ProviderScope.containerOf(context, listen: false),
        pluginId: widget.plugin.id,
        method: 'onEvent',
        args: _filteredArgs(eventMethod, {
          'actionId': actionId,
          'payload': jsonEncode(payload),
          'serverId': widget.serverId,
        }),
        serverId: widget.serverId,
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

  @override
  Widget build(BuildContext context) {
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Row(
              children: [
                PluginGlyphBadge(
                  glyph: widget.plugin.glyph,
                  tone: widget.plugin.tone,
                  size: 26,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.plugin.title,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.plugin.isDev) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'gen ${widget.plugin.generation}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Btn.icon(
                  icon: const Icon(Icons.refresh, size: 16),
                  text: libL10n.refresh,
                  onTap: _loading ? null : _loadCard,
                ),
                Btn.icon(
                  icon: const Icon(Icons.open_in_new, size: 16),
                  text: libL10n.open,
                  onTap: () => PluginRunPage.route.go(
                    context,
                    args: PluginRunArgs(
                      widget.plugin.id,
                      initialServerId: widget.serverId,
                    ),
                  ),
                ),
              ],
            ),
            if (_loading && _node == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: SizedLoading.small,
              ),
            if (_error case final err?)
              Text(
                err,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            if (_node case final node?)
              PluginUiView(
                root: node,
                busy: _loading,
                onAction: _onAction,
              ),
          ],
        ),
      ),
    );
  }
}
