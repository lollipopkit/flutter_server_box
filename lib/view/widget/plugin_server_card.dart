import 'dart:async';
import 'dart:convert';

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/plugin/plugin_metrics.dart';
import 'package:server_box/core/plugin/plugin_service.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/page/plugin/error.dart';
import 'package:server_box/view/page/plugin/run.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/widget/plugin_glyph.dart';
import 'package:server_box/view/widget/plugin_ui.dart';
import 'package:server_box/view/widget/surface_widgets.dart';

/// How [PluginServerCard] frames a plugin's `ui.card` output.
enum PluginCardPresentation {
  /// Full standalone detail card with its own card container.
  standalone,

  /// Borderless inline row or sub-section blended inside a host detail card.
  inline,
}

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
  final PluginCardPresentation presentation;

  const PluginServerCard({
    super.key,
    required this.plugin,
    required this.serverId,
    this.style = StatusLayoutStyle.bento,
    this.presentation = PluginCardPresentation.standalone,
  });

  @override
  ConsumerState<PluginServerCard> createState() => _PluginServerCardState();
}

/// Group of inline plugin slots embedded inside a native host detail card.
class PluginInlineSlotGroup extends StatelessWidget {
  final List<ffi.PluginInfo> plugins;
  final String serverId;
  final StatusLayoutStyle style;

  const PluginInlineSlotGroup({
    super.key,
    required this.plugins,
    required this.serverId,
    this.style = StatusLayoutStyle.bento,
  });

  @override
  Widget build(BuildContext context) {
    if (plugins.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final plugin in plugins)
          PluginServerCard(
            key: ValueKey('plugin_inline_${plugin.id}'),
            plugin: plugin,
            serverId: serverId,
            style: style,
            presentation: PluginCardPresentation.inline,
          ),
      ],
    );
  }
}

final class _CardLoadGate {
  static const _maxConcurrent = 3;
  static int _active = 0;
  static final List<Completer<void>> _waiters = [];

  static Future<void> acquire() {
    if (_active < _maxConcurrent) {
      _active++;
      return Future<void>.value();
    }
    final c = Completer<void>();
    _waiters.add(c);
    return c.future;
  }

  static void release() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeAt(0);
      next.complete();
    } else if (_active > 0) {
      _active--;
    }
  }
}

class _PluginServerCardState extends ConsumerState<PluginServerCard> {
  static final _cardCaches =
      Expando<
        Map<
          (String, String, String, BigInt, String, String),
          ({PluginUiNode node, DateTime fetchedAt, int revision})
        >
      >('plugin_card_cache');
  static const _kCardCacheLimit = 96;
  static const _kCacheFreshWindow = Duration(seconds: 15);

  static Map<
    (String, String, String, BigInt, String, String),
    ({PluginUiNode node, DateTime fetchedAt, int revision})
  >
  _cacheFor(PluginService svc) => _cardCaches[svc] ??= {};

  static ({PluginUiNode node, DateTime fetchedAt, int revision})?
  _readCachedCard(
    PluginService svc,
    (String, String, String, BigInt, String, String) key,
  ) {
    final cache = _cacheFor(svc);
    final hit = cache.remove(key);
    if (hit != null) cache[key] = hit;
    return hit;
  }

  static void _writeCachedCard(
    PluginService svc,
    (String, String, String, BigInt, String, String) key,
    PluginUiNode node, {
    required int revision,
  }) {
    final cache = _cacheFor(svc);
    cache.remove(key);
    cache[key] = (
      node: node,
      fetchedAt: DateTime.now(),
      revision: revision,
    );
    if (cache.length > _kCardCacheLimit) {
      cache.remove(cache.keys.first);
    }
  }

  int _seq = 0;
  int _activeLoadSeq = 0;
  PluginUiNode? _node;
  DateTime? _cachedFetchedAt;
  String? _error;
  bool _loading = false;
  bool _inFlight = false;
  int _lastLoadedRevision = 0;
  bool _metricsRefreshPending = false;
  Timer? _metricsRefreshTimer;
  DateTime? _lastMetricsRefreshAt;
  bool _initialLoadScheduled = false;
  String _locale = 'en';
  Animation<double>? _deferredRouteAnim;

  static const _metricsRefreshCooldown = Duration(seconds: 3);

  (String, String, String, BigInt, String, String) get _cacheKey => (
    widget.serverId,
    widget.plugin.id,
    widget.plugin.wasmDigest,
    widget.plugin.generation,
    widget.plugin.approvedPermissions.join(','),
    _locale,
  );

  @override
  void initState() {
    super.initState();
  }

  bool _isCacheFresh() {
    final fetchedAt = _cachedFetchedAt;
    if (_node == null || fetchedAt == null) return false;
    if (DateTime.now().difference(fetchedAt) >= _kCacheFreshWindow) {
      return false;
    }
    if (_listensToMetrics) {
      final currentRev = ref.read(_revisionProvider);
      if (currentRev > _lastLoadedRevision) return false;
    }
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextLocale = Localizations.localeOf(context).toLanguageTag();
    final localeChanged = _initialLoadScheduled && nextLocale != _locale;
    _locale = nextLocale;
    if (!_initialLoadScheduled) {
      _initialLoadScheduled = true;
      final hit = _readCachedCard(ref.read(pluginServiceProvider), _cacheKey);
      if (hit != null) {
        _node = hit.node;
        _cachedFetchedAt = hit.fetchedAt;
        _lastLoadedRevision = hit.revision;
      }
      _loading = _node == null;
      if (!_isCacheFresh()) {
        _startLoadAfterTransition();
      }
    } else if (localeChanged) {
      _seq++;
      _activeLoadSeq++;
      _inFlight = false;
      _detachRouteAnim();
      _metricsRefreshTimer?.cancel();
      _metricsRefreshTimer = null;
      _metricsRefreshPending = false;
      final hit = _readCachedCard(ref.read(pluginServiceProvider), _cacheKey);
      _node = hit?.node;
      _cachedFetchedAt = hit?.fetchedAt;
      _lastLoadedRevision = hit?.revision ?? 0;
      _error = null;
      _loading = _node == null;
      if (!_isCacheFresh()) {
        unawaited(_loadCard(notifyStart: false));
      }
    }
  }

  void _detachRouteAnim() {
    _deferredRouteAnim?.removeStatusListener(_onRouteStatus);
    _deferredRouteAnim = null;
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _detachRouteAnim();
      if (mounted) unawaited(_loadCard(notifyStart: false));
    } else if (status == AnimationStatus.dismissed) {
      _detachRouteAnim();
    }
  }

  void _startLoadAfterTransition() {
    final anim = ModalRoute.of(context)?.animation;
    if (anim == null || anim.isCompleted) {
      unawaited(_loadCard(notifyStart: false));
      return;
    }
    _detachRouteAnim();
    _deferredRouteAnim = anim;
    anim.addStatusListener(_onRouteStatus);
  }

  @override
  void dispose() {
    _detachRouteAnim();
    _metricsRefreshTimer?.cancel();
    super.dispose();
  }

  bool get _listensToPluginMetrics =>
      widget.plugin.hasProbes ||
      widget.plugin.approvedPermissions.contains('metrics');

  bool get _listensToCoreStatus =>
      widget.plugin.approvedPermissions.contains('status');

  bool get _listensToMetrics => _listensToPluginMetrics || _listensToCoreStatus;

  Provider<int> get _revisionProvider => _listensToCoreStatus
      ? pluginMetricsRevisionProvider(widget.serverId)
      : pluginOnlyMetricsRevisionProvider(widget.serverId);

  void _scheduleMetricsRefresh() {
    if (!mounted || !_listensToMetrics) return;
    if (_loading || _inFlight) {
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
          if (_loading || _inFlight) {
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
        widget.plugin.wasmDigest != oldWidget.plugin.wasmDigest ||
        !listEquals(
          widget.plugin.approvedPermissions,
          oldWidget.plugin.approvedPermissions,
        );
    if (identityChanged) {
      _seq++;
      _activeLoadSeq++;
      _inFlight = false;
      _detachRouteAnim();
      _metricsRefreshTimer?.cancel();
      _metricsRefreshTimer = null;
      _lastMetricsRefreshAt = null;
      _metricsRefreshPending = false;
      final hit = _readCachedCard(ref.read(pluginServiceProvider), _cacheKey);
      _node = hit?.node;
      _cachedFetchedAt = hit?.fetchedAt;
      _lastLoadedRevision = hit?.revision ?? 0;
      _error = null;
      _loading = _node == null;
      if (!_isCacheFresh()) {
        unawaited(_loadCard(notifyStart: false));
      }
    } else if (versionOrGrantChanged) {
      _detachRouteAnim();
      _metricsRefreshTimer?.cancel();
      _metricsRefreshTimer = null;
      _metricsRefreshPending = false;
      _error = null;
      _loading = _node == null;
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
    final loadSeq = ++_activeLoadSeq;
    final method = _findUiMethod('card');
    final cacheKey = _cacheKey;
    _inFlight = true;
    if (notifyStart && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    await _CardLoadGate.acquire();
    try {
      if (!mounted || reqSeq != _seq) return;
      final svc = ref.read(pluginServiceProvider);
      final node = await svc.invokeUi(
        container: ProviderScope.containerOf(context, listen: false),
        pluginId: widget.plugin.id,
        method: 'card',
        args: _filteredArgs(method, {'serverId': widget.serverId}),
        serverId: widget.serverId,
        locale: _locale,
      );
      if (!mounted || reqSeq != _seq) return;
      final loadedRev = _listensToMetrics ? ref.read(_revisionProvider) : 0;
      _lastLoadedRevision = loadedRev;
      _cachedFetchedAt = DateTime.now();
      _writeCachedCard(svc, cacheKey, node, revision: loadedRev);
      setState(() {
        _node = node;
        _error = null;
        _loading = false;
      });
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
    } finally {
      _CardLoadGate.release();
      if (loadSeq == _activeLoadSeq) {
        _inFlight = false;
        if (mounted) {
          if (reqSeq == _seq && _loading) {
            setState(() => _loading = false);
          }
          if (_metricsRefreshPending) {
            _metricsRefreshPending = false;
            _scheduleMetricsRefresh();
          }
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
        locale: _locale,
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
      ref.listen<int>(_revisionProvider, (prev, next) {
        if (prev != null && next != prev && next > _lastLoadedRevision) {
          _scheduleMetricsRefresh();
        }
      });
    }
    if (_node is PluginUiHidden && _error == null) {
      return const SizedBox.shrink();
    }
    if (widget.presentation == PluginCardPresentation.inline) {
      return _buildInlineSlot(context);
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
                child: LoadingRing(size: 14, padding: 0),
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
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: LoadingRing.small),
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
      radius: kSurfaceCardRadius,
      child: InkWell(
        onTap: _openPlugin,
        borderRadius: kSurfaceCardRadius,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: inner,
        ),
      ),
    );
  }

  Widget _buildInlineSlot(BuildContext context) {
    // Keep inline slots silent during initial cold load so empty/hidden plugins
    // never flash skeleton boxes inside native cards.
    if (_node == null && _error == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final isCrisp = widget.style == StatusLayoutStyle.crisp;
    final hairline = scheme.outlineVariant.withValues(
      alpha: isCrisp ? 0.34 : 0.24,
    );
    final hPad = isCrisp ? 4.0 : 16.0;
    final node = _node;
    final rich = node != null && _hasRichInlineNodes(node);
    final summary = node != null && !rich ? _extractInlineSummary(node) : null;

    Widget content;
    if (_error case final err?) {
      content = _buildInlineHeaderRow(
        context,
        trailing: Text(
          err,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: TextStyle(fontSize: 11.5, color: scheme.error),
        ),
      );
    } else if (rich) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildInlineHeaderRow(context),
          const SizedBox(height: 6),
          PluginUiView(
            root: node,
            busy: _loading,
            compact: true,
            serverId: widget.serverId,
            onAction: _onAction,
          ),
        ],
      );
    } else if (summary != null && !summary.isEmpty) {
      final hasBadge = summary.badgeText != null;
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildInlineHeaderRow(
            context,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (hasBadge)
                  Flexible(
                    child: StatusChip(
                      text: summary.badgeText!,
                      color:
                          resolvePluginUiAccent(context, summary.badgeTone) ??
                          scheme.onSurfaceVariant,
                      monospace: true,
                      compact: true,
                      bordered: false,
                      borderRadius: 7,
                    ),
                  ),
                if (summary.detailText case final detail?
                    when detail.isNotEmpty) ...[
                  if (hasBadge) const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: summary.detailMono ? 'monospace' : null,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (final banner in summary.banners) ...[
            const SizedBox(height: 6),
            PluginUiView(
              root: banner,
              busy: _loading,
              compact: true,
              serverId: widget.serverId,
              onAction: _onAction,
            ),
          ],
        ],
      );
    } else {
      return const SizedBox.shrink();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad),
          child: Divider(height: 1, thickness: 0.7, color: hairline),
        ),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: _openPlugin,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 9),
              child: content,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInlineHeaderRow(BuildContext context, {Widget? trailing}) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, cons) {
        final maxTitleWidth = cons.maxWidth.isFinite
            ? (cons.maxWidth * 0.36).clamp(72.0, 140.0)
            : 140.0;
        return Row(
          children: [
            PluginGlyphBadge(
              glyph: widget.plugin.glyph,
              tone: widget.plugin.tone,
              size: 24,
            ),
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxTitleWidth),
              child: Text(
                widget.plugin.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (trailing != null)
              Expanded(
                child: Align(alignment: Alignment.centerRight, child: trailing),
              )
            else
              const Spacer(),
            if (_loading && _node != null)
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: LoadingRing(size: 12, padding: 0),
              ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
            ),
          ],
        );
      },
    );
  }

  static bool _hasRichInlineNodes(PluginUiNode node) => switch (node) {
    PluginUiProgress() ||
    PluginUiSparkline() ||
    PluginUiTimeSeriesChart() ||
    PluginUiHeatGrid() ||
    PluginUiTable() ||
    PluginUiDataTable() ||
    PluginUiTabs() ||
    PluginUiItemList() ||
    PluginUiButton() ||
    PluginUiInput() ||
    PluginUiSwitch() ||
    PluginUiSelect() ||
    PluginUiSort() ||
    PluginUiChipGroup() ||
    PluginUiSearchBar() ||
    PluginUiLogView() ||
    PluginUiMarkdown() ||
    PluginUiCond() => true,
    PluginUiListTile(:final action, :final actionId) =>
      action != null || actionId != null,
    PluginUiColumn(:final children) ||
    PluginUiRow(:final children) ||
    PluginUiGrid(:final children) ||
    PluginUiCard(:final children) ||
    PluginUiSettingsGroup(:final children) ||
    PluginUiExpand(:final children) => children.any(_hasRichInlineNodes),
    _ => false,
  };

  static _InlineSummary _extractInlineSummary(PluginUiNode root) {
    String? badgeText;
    PluginUiTone? badgeTone;
    final statParts = <String>[];
    final textParts = <String>[];
    var detailMono = false;
    final banners = <PluginUiBanner>[];

    void walk(PluginUiNode n) {
      switch (n) {
        case PluginUiBadge(:final text, :final tone):
          final cleaned = text.trim();
          if (cleaned.isEmpty) return;
          if (badgeText == null) {
            badgeText = cleaned;
            badgeTone = tone;
          } else {
            textParts.add(cleaned);
          }
        case PluginUiStat(:final label, :final value, :final tone):
          final v = value.trim();
          final l = label.trim();
          if (v.isEmpty) return;
          final part = l.isEmpty ? v : '$v ${l.toLowerCase()}';
          // Promote non-neutral warning/danger stats (e.g. failed services)
          // into the lead badge so alerts stand out immediately.
          if (badgeText == null &&
              (tone == PluginUiTone.danger || tone == PluginUiTone.warning) &&
              v != '0') {
            badgeText = part;
            badgeTone = tone;
          } else {
            statParts.add(part);
          }
        case PluginUiText(:final text, :final monospace):
          final cleaned = text.trim();
          if (cleaned.isEmpty) return;
          if (textParts.isEmpty) detailMono = monospace;
          textParts.add(cleaned);
        case PluginUiKvRow(:final label, :final value, :final monospace):
          final v = value.trim();
          if (v.isEmpty) return;
          if (textParts.isEmpty) detailMono = monospace;
          textParts.add(label.trim().isEmpty ? v : '${label.trim()} $v');
        case PluginUiListTile(:final title, :final subtitle, :final trailingText):
          final parts = [
            title.trim(),
            if (subtitle != null && subtitle.trim().isNotEmpty) subtitle.trim(),
            if (trailingText != null && trailingText.trim().isNotEmpty)
              trailingText.trim(),
          ];
          if (parts.isNotEmpty) textParts.add(parts.join(' · '));
        case PluginUiBanner():
          final hasAlertTone =
              n.tone == PluginUiTone.danger || n.tone == PluginUiTone.warning;
          if (hasAlertTone) {
            banners.add(n);
          } else {
            final parts = [
              if (n.label.trim().isNotEmpty) n.label.trim(),
              if (n.trailing != null && n.trailing!.trim().isNotEmpty)
                n.trailing!.trim()
              else if (n.title.trim().isNotEmpty)
                n.title.trim(),
            ];
            if (parts.isNotEmpty) textParts.add(parts.join(' · '));
          }
        case PluginUiEmpty(:final title):
          if (title.trim().isNotEmpty) textParts.add(title.trim());
        case PluginUiColumn(:final children) ||
            PluginUiRow(:final children) ||
            PluginUiGrid(:final children) ||
            PluginUiCard(:final children) ||
            PluginUiSettingsGroup(:final children) ||
            PluginUiExpand(:final children):
          for (final c in children) {
            walk(c);
          }
        default:
          break;
      }
    }

    walk(root);

    String? detail;
    if (statParts.isNotEmpty) {
      if (badgeText == null) {
        badgeText = statParts.first;
        badgeTone = PluginUiTone.neutral;
        final parts = [
          ...statParts.skip(1).take(2),
          if (textParts.isNotEmpty) textParts.first,
        ];
        detail = parts.isEmpty ? null : parts.join(' · ');
      } else {
        final parts = [
          ...statParts.take(2),
          if (textParts.isNotEmpty) textParts.first,
        ];
        detail = parts.join(' · ');
      }
      detailMono = true;
    } else if (textParts.isNotEmpty) {
      detail = textParts.take(2).join(' · ');
    }

    return _InlineSummary(
      badgeText: badgeText,
      badgeTone: badgeTone,
      detailText: detail,
      detailMono: detailMono,
      banners: banners,
    );
  }
}

final class _InlineSummary {
  final String? badgeText;
  final PluginUiTone? badgeTone;
  final String? detailText;
  final bool detailMono;
  final List<PluginUiBanner> banners;

  const _InlineSummary({
    required this.badgeText,
    required this.badgeTone,
    required this.detailText,
    required this.detailMono,
    required this.banners,
  });

  bool get isEmpty =>
      badgeText == null &&
      (detailText == null || detailText!.isEmpty) &&
      banners.isEmpty;
}
