import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugin_store.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/plugin_ui.dart';

/// Invokes a plugin's remote `ui.action` handler and returns a validated
/// sparse state patch + host side effects. [isPoll] lets the host suppress
/// interactive prompts (e.g. sudo password sheets) during background polling.
typedef PluginRemoteActionExecutor =
    Future<PluginUiActionResult> Function(
      String actionId,
      Map<String, Object?> payload, {
      required bool isPoll,
    });

typedef _ActionDispatcher =
    Future<void> Function(
      PluginUiActionSpec action, {
      Map<String, Object?>? row,
    });

/// Handle allowing an enclosing scroll view (such as [PluginRunPage]'s outer
/// `RefreshIndicator`) to invoke the reactive spec's `refreshAction` without
/// nesting a second vertical `SingleChildScrollView`.
final class PluginReactiveController {
  Future<void> Function()? _onRefresh;

  Future<void> refresh() => _onRefresh?.call() ?? Future<void>.value();
}

/// High-performance Riverpod-backed reactive renderer for [PluginUiSpec].
///
/// - Mounts [spec] into `pluginStoreProvider(sessionId)` once per mount / hot
///   reload, preserving existing user state on Stateful Hot Reload.
/// - Local interactions (search, sort, filter, tabs, switches, inputs, opening
///   sheets/sub-pages) mutate Riverpod keys in 0ms without invoking Wasm.
/// - Every bound widget subscribes only to its own key or derived DAG node via
///   `pluginValueProvider` with O(1) revision equality.
/// - Remote actions slice only `sendKeys`, track in-flight counts accurately,
///   discard stale or cross-session responses, and apply sparse patches +
///   non-blocking host effects (`Toast`, `Sheet`, `Page`, `Copy`, `Trigger`).
class PluginReactiveView extends ConsumerStatefulWidget {
  final String sessionId;
  final PluginUiSpec spec;
  final PluginRemoteActionExecutor onRemoteAction;
  final PluginReactiveController? controller;
  final bool preserveStateOnSpecUpdate;

  const PluginReactiveView({
    super.key,
    required this.sessionId,
    required this.spec,
    required this.onRemoteAction,
    this.controller,
    this.preserveStateOnSpecUpdate = true,
  });

  @override
  ConsumerState<PluginReactiveView> createState() => _PluginReactiveViewState();
}

class _PluginReactiveViewState extends ConsumerState<PluginReactiveView> {
  static const _maxTriggerDepth = 3;

  Timer? _pollTimer;
  int _actionSeq = 0;
  int _inFlightUser = 0;
  bool _pollInFlight = false;
  final ValueNotifier<bool> _userBusy = ValueNotifier<bool>(false);
  int _sheetTokenSeq = 0;
  final List<({int token, BuildContext ctx})> _sheetStack = [];
  int _pushedSubPages = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._onRefresh = _handleManualRefresh;
    _mountSpec(preserve: false, runInit: true);
  }

  @override
  void didUpdateWidget(covariant PluginReactiveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller?._onRefresh = null;
      widget.controller?._onRefresh = _handleManualRefresh;
    }
    if (oldWidget.sessionId != widget.sessionId) {
      _actionSeq++;
      _mountSpec(preserve: false, runInit: true);
    } else if (!identical(oldWidget.spec, widget.spec)) {
      _mountSpec(
        preserve: widget.preserveStateOnSpecUpdate,
        runInit: false,
      );
    }
  }

  @override
  void dispose() {
    widget.controller?._onRefresh = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    _sheetStack.clear();
    _userBusy.dispose();
    super.dispose();
  }

  Future<void> _handleManualRefresh() {
    final action = widget.spec.refreshAction ?? widget.spec.initAction;
    if (action == null || action.isEmpty) return Future<void>.value();
    return _runRemote(action, const {}, isPoll: false, depth: 0);
  }

  void _mountSpec({required bool preserve, required bool runInit}) {
    _pollTimer?.cancel();
    _pollTimer = null;
    final targetSession = widget.sessionId;
    final targetSpec = widget.spec;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.sessionId != targetSession ||
          !identical(widget.spec, targetSpec)) {
        return;
      }
      ref
          .read(pluginStoreProvider(targetSession).notifier)
          .mountSpec(targetSpec, preserveState: preserve);
      _configurePoll();
      if (runInit && targetSpec.initAction != null) {
        unawaited(
          _runRemote(
            targetSpec.initAction!,
            const {},
            isPoll: false,
            depth: 0,
          ),
        );
      }
    });
  }

  void _configurePoll() {
    _pollTimer?.cancel();
    final poll = widget.spec.poll;
    if (poll == null || poll.action.isEmpty) return;
    final ms = poll.intervalMs.clamp(1000, 3600000);
    _pollTimer = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (!mounted || _pollInFlight || _inFlightUser > 0) return;
      unawaited(_runRemote(poll.action, const {}, isPoll: true, depth: 0));
    });
  }

  Future<void> _dispatch(
    PluginUiActionSpec action, {
    Map<String, Object?>? row,
    int depth = 0,
  }) async {
    if (!mounted) return;
    final sid = widget.sessionId;
    final notifier = ref.read(pluginStoreProvider(sid).notifier);
    switch (action) {
      case PluginUiActionSet(:final key, :final value):
        notifier.setLocal(key, value);
      case PluginUiActionToggle(:final key):
        notifier.toggleLocal(key);
      case PluginUiActionOpenSheet(:final sheet, :final set, :final fromRow):
        notifier.applyRowContext(row, fromRow, set);
        unawaited(_openSheet(sheet));
      case PluginUiActionCloseSheet():
        _closeTopSheet();
      case PluginUiActionPushPage(:final page, :final set, :final fromRow):
        notifier.applyRowContext(row, fromRow, set);
        unawaited(_pushPage(page));
      case PluginUiActionPopPage():
        _popSubPage();
      case PluginUiActionCopy(:final text):
        final resolved = interpolatePluginTemplate(ref, sid, text, row: row);
        Pfs.copy(resolved);
        Toast.show(libL10n.copy);
      case PluginUiActionRemote(
        :final action,
        :final sendKeys,
        :final args,
        :final confirm,
      ):
        if (confirm != null) {
          final msg = interpolatePluginTemplate(
            ref,
            sid,
            confirm.message,
            row: row,
          );
          final title = interpolatePluginTemplate(
            ref,
            sid,
            confirm.title,
            row: row,
          );
          final ok = await context.showSheet<bool>(
            title: title,
            child: Text(msg),
            actions: confirm.confirmLabel != null
                ? [
                    Btn.cancel(),
                    Btn.text(
                      text: confirm.confirmLabel!,
                      textStyle: confirm.destructive
                          ? TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            )
                          : null,
                      onTap: () => Navigator.of(context, rootNavigator: true).pop(true),
                    ),
                  ]
                : (confirm.destructive ? Btnx.cancelRedOk : Btnx.cancelOk),
          );
          if (ok != true || !mounted || widget.sessionId != sid) return;
        }
        final payload = <String, Object?>{
          ...notifier.sliceKeys(sendKeys),
          ...args,
        };
        await _runRemote(action, payload, isPoll: false, depth: depth);
    }
  }

  Future<void> _runRemote(
    String actionId,
    Map<String, Object?> payload, {
    required bool isPoll,
    required int depth,
  }) async {
    final targetSession = widget.sessionId;
    final seq = ++_actionSeq;
    if (isPoll) {
      _pollInFlight = true;
    } else {
      _inFlightUser++;
      if (!_userBusy.value) _userBusy.value = true;
    }
    try {
      final result = await widget.onRemoteAction(
        actionId,
        payload,
        isPoll: isPoll,
      );
      if (!mounted || widget.sessionId != targetSession) return;
      // Discard superseded responses (both poll and out-of-order mutations).
      if (seq != _actionSeq) return;
      final notifier = ref.read(pluginStoreProvider(targetSession).notifier);
      notifier.applyPatch(result.patch);
      for (final eff in result.effects) {
        if (!mounted || widget.sessionId != targetSession) break;
        await _applyEffect(eff, depth: depth);
      }
    } catch (e) {
      if (mounted && !isPoll && widget.sessionId == targetSession) {
        Toast.error(e.toString());
      }
    } finally {
      if (isPoll) {
        _pollInFlight = false;
      } else {
        _inFlightUser = math.max(0, _inFlightUser - 1);
        if (_inFlightUser == 0 && _userBusy.value) {
          _userBusy.value = false;
        }
      }
    }
  }

  Future<void> _applyEffect(PluginUiEffect effect, {required int depth}) async {
    final sid = widget.sessionId;
    switch (effect) {
      case PluginUiEffectToast(:final message, :final tone):
        final text = interpolatePluginTemplate(ref, sid, message);
        switch (tone) {
          case PluginUiTone.success:
            Toast.success(text);
          case PluginUiTone.danger || PluginUiTone.warning:
            Toast.error(text);
          case PluginUiTone.neutral || PluginUiTone.primary || PluginUiTone.info:
            Toast.show(text);
        }
      case PluginUiEffectOpenSheet(:final sheet):
        // Non-blocking so subsequent effects (e.g. Toast) run immediately and
        // `_inFlightUser` is not held open while the user interacts with the sheet.
        unawaited(_openSheet(sheet));
      case PluginUiEffectCloseSheet():
        _closeTopSheet();
      case PluginUiEffectPushPage(:final page):
        unawaited(_pushPage(page));
      case PluginUiEffectPopPage():
        _popSubPage();
      case PluginUiEffectCopy(:final text):
        Pfs.copy(interpolatePluginTemplate(ref, sid, text));
        Toast.show(libL10n.copy);
      case PluginUiEffectTrigger(:final action):
        if (depth < _maxTriggerDepth) {
          await _runRemote(action, const {}, isPoll: false, depth: depth + 1);
        }
    }
  }

  void _closeTopSheet() {
    while (_sheetStack.isNotEmpty) {
      final top = _sheetStack.removeLast();
      if (top.ctx.mounted) {
        top.ctx.popSheet();
        return;
      }
    }
  }

  void _popSubPage() {
    if (_pushedSubPages <= 0 || !mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _openSheet(String sheetId) async {
    final sheet = widget.spec.sheets[sheetId];
    if (sheet == null || !mounted) return;
    final sid = widget.sessionId;
    final token = ++_sheetTokenSeq;
    final title = interpolatePluginTemplate(ref, sid, sheet.title);
    await context.showSheet<void>(
      title: title,
      child: Builder(
        builder: (sheetCtx) {
          if (!_sheetStack.any((e) => e.token == token)) {
            _sheetStack.add((token: token, ctx: sheetCtx));
          }
          return SingleChildScrollView(
            child: _ReactiveNode(
              sessionId: sid,
              node: sheet.body,
              userBusy: _userBusy,
              dispatch: _dispatch,
            ),
          );
        },
      ),
      actions: [
        Btn.cancel(),
        if (sheet.submitAction case final submit?)
          ValueListenableBuilder<bool>(
            valueListenable: _userBusy,
            builder: (ctx, busy, _) => Btn.text(
              text: sheet.submitLabel ?? libL10n.ok,
              textStyle: sheet.destructive
                  ? TextStyle(color: Theme.of(ctx).colorScheme.error)
                  : null,
              onTap: busy ? null : () => unawaited(_dispatch(submit)),
            ),
          ),
      ],
    );
    _sheetStack.removeWhere((e) => e.token == token);
  }

  Future<void> _pushPage(String pageId) async {
    final page = widget.spec.pages[pageId];
    if (page == null || !mounted) return;
    final sid = widget.sessionId;
    final title = interpolatePluginTemplate(ref, sid, page.title);
    _pushedSubPages++;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: CustomAppBar(title: Text(title)),
            body: ListView(
              padding: const EdgeInsets.all(13),
              children: [
                _ReactiveNode(
                  sessionId: sid,
                  node: page.body,
                  userBusy: _userBusy,
                  dispatch: _dispatch,
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      _pushedSubPages = math.max(0, _pushedSubPages - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _ReactiveNode(
      sessionId: widget.sessionId,
      node: widget.spec.root,
      userBusy: _userBusy,
      dispatch: _dispatch,
    );
  }
}

/// Stateless template dispatcher. Only leaf widgets that bind to a store/derived
/// key become [ConsumerWidget]s so state updates never rebuild sibling branches.
final class _ReactiveNode extends StatelessWidget {
  final String sessionId;
  final PluginUiNode node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;

  const _ReactiveNode({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context) => switch (node) {
    PluginUiColumn(:final spacing, :final children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: spacing ?? 10,
      children: [
        for (final c in children)
          _ReactiveNode(
            sessionId: sessionId,
            node: c,
            userBusy: userBusy,
            dispatch: dispatch,
          ),
      ],
    ),
    PluginUiRow(:final spacing, :final children) => Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: spacing ?? 8,
      children: [
        for (final c in children)
          if (c is PluginUiStat || c is PluginUiInput || c is PluginUiProgress)
            Expanded(
              child: _ReactiveNode(
                sessionId: sessionId,
                node: c,
                userBusy: userBusy,
                dispatch: dispatch,
              ),
            )
          else
            Flexible(
              child: _ReactiveNode(
                sessionId: sessionId,
                node: c,
                userBusy: userBusy,
                dispatch: dispatch,
              ),
            ),
      ],
    ),
    PluginUiGrid(:final columns, :final spacing, :final children) =>
      LayoutBuilder(
        builder: (_, constraints) {
          final gap = spacing ?? 8;
          final cols = columns.clamp(1, 6);
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 360.0;
          final rawW = (maxW - gap * (cols - 1)) / cols;
          final itemW = math.max(0.0, rawW - 0.5);
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final c in children)
                SizedBox(
                  width: itemW,
                  child: _ReactiveNode(
                    sessionId: sessionId,
                    node: c,
                    userBusy: userBusy,
                    dispatch: dispatch,
                  ),
                ),
            ],
          );
        },
      ),
    PluginUiCard(:final title, :final subtitle, :final children) => CardX(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (title != null && title.isNotEmpty)
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(subtitle, style: UIs.text12Grey),
            for (final c in children)
              _ReactiveNode(
                sessionId: sessionId,
                node: c,
                userBusy: userBusy,
                dispatch: dispatch,
              ),
          ],
        ),
      ),
    ),
    PluginUiSettingsGroup(:final title, :final children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null && title.isNotEmpty) GroupTitle(title),
        CardX(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in children)
                _ReactiveNode(
                  sessionId: sessionId,
                  node: c,
                  userBusy: userBusy,
                  dispatch: dispatch,
                ),
            ],
          ),
        ),
      ],
    ),
    PluginUiListTile(
      :final title,
      :final subtitle,
      :final leadingIcon,
      :final trailingText,
      :final actionId,
      :final action,
    ) =>
      ListTile(
        leading: leadingIcon != null
            ? Icon(resolvePluginUiIcon(leadingIcon))
            : null,
        title: Text(title),
        subtitle: subtitle != null ? Text(subtitle) : null,
        trailing: trailingText != null
            ? Text(trailingText, style: UIs.text12Grey)
            : (action != null || actionId != null
                  ? const Icon(Icons.chevron_right)
                  : null),
        onTap: action != null
            ? () => unawaited(dispatch(action))
            : (actionId != null
                  ? () => unawaited(
                      dispatch(PluginUiActionRemote(action: actionId)),
                    )
                  : null),
      ),
    final PluginUiKvRow n => _BoundKvRow(sessionId: sessionId, node: n),
    final PluginUiStat n => _BoundStat(sessionId: sessionId, node: n),
    final PluginUiBadge n => _BoundBadge(sessionId: sessionId, node: n),
    final PluginUiText n => _BoundText(sessionId: sessionId, node: n),
    PluginUiMarkdown(:final data) => MarkdownBody(data: data, selectable: true),
    final PluginUiLogView n => _BoundLogView(sessionId: sessionId, node: n),
    final PluginUiProgress n => _BoundProgress(sessionId: sessionId, node: n),
    final PluginUiButton n => _BoundButton(
      sessionId: sessionId,
      node: n,
      userBusy: userBusy,
      dispatch: dispatch,
    ),
    final PluginUiInput n => _BoundInput(sessionId: sessionId, node: n),
    final PluginUiSwitch n => _BoundSwitch(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    PluginUiTable(:final columns, :final rows) => CardX(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 38,
          dataRowMinHeight: 36,
          dataRowMaxHeight: 48,
          columns: [for (final col in columns) DataColumn(label: Text(col))],
          rows: [
            for (final row in rows)
              DataRow(
                cells: [
                  for (var i = 0; i < columns.length; i++)
                    DataCell(Text(i < row.length ? row[i] : '')),
                ],
              ),
          ],
        ),
      ),
    ),
    final PluginUiTabs n => _BoundTabs(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    final PluginUiSelect n => _BoundSelect(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    final PluginUiChipGroup n => _BoundChipGroup(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    final PluginUiSearchBar n => _BoundSearchBar(sessionId: sessionId, node: n),
    final PluginUiDataTable n => _BoundDataTable(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    final PluginUiCond n => _BoundCond(
      sessionId: sessionId,
      node: n,
      userBusy: userBusy,
      dispatch: dispatch,
    ),
    PluginUiDivider() => Divider(
      height: Hairline.thickness,
      thickness: Hairline.thickness,
      color: Hairline.color(context),
    ),
    PluginUiEmpty(:final title, :final icon) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Icon(
            resolvePluginUiIcon(icon ?? 'extension'),
            size: 36,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          Text(title, style: UIs.text13Grey, textAlign: TextAlign.center),
        ],
      ),
    ),
  };
}

bool _isTruthyValue(Object? v) => switch (v) {
  null => false,
  final bool b => b,
  final num n => n != 0 && n.isFinite,
  final String s => s.isNotEmpty,
  final List<Object?> l => l.isNotEmpty,
  final Map<Object?, Object?> m => m.isNotEmpty,
  _ => true,
};

double? _safeRatio(Object? raw) {
  double? v;
  if (raw is num) {
    v = raw.toDouble();
  } else if (raw is String) {
    v = double.tryParse(raw);
  }
  if (v == null || !v.isFinite) return null;
  return v.clamp(0.0, 1.0);
}

final class _BoundKvRow extends ConsumerWidget {
  final String sessionId;
  final PluginUiKvRow node;

  const _BoundKvRow({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final val = node.valueKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.valueKey!))).value
                  ?.toString() ??
              node.value)
        : node.value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(node.label, style: UIs.text13Grey),
          Expanded(
            child: Text(
              val,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontFamily: node.monospace ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _BoundStat extends ConsumerWidget {
  final String sessionId;
  final PluginUiStat node;

  const _BoundStat({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final val = node.valueKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.valueKey!))).value
                  ?.toString() ??
              node.value)
        : node.value;
    final delta = node.deltaKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.deltaKey!))).value
                  ?.toString() ??
              node.delta)
        : node.delta;
    final toneColor = resolvePluginUiTone(context, node.tone);
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(node.label, style: UIs.text12Grey),
            Text(
              val,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: toneColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (delta != null && delta.isNotEmpty)
              Text(delta, style: UIs.text11Grey),
          ],
        ),
      ),
    );
  }
}

final class _BoundBadge extends ConsumerWidget {
  final String sessionId;
  final PluginUiBadge node;

  const _BoundBadge({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = node.textKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.textKey!))).value
                  ?.toString() ??
              node.text)
        : node.text;
    final color = resolvePluginUiTone(context, node.tone);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}

final class _BoundText extends ConsumerWidget {
  final String sessionId;
  final PluginUiText node;

  const _BoundText({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = node.textKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.textKey!))).value
                  ?.toString() ??
              node.text)
        : node.text;
    final base = switch (node.style) {
      'title' => Theme.of(context).textTheme.titleMedium,
      'headline' => Theme.of(context).textTheme.titleLarge,
      'caption' => UIs.text12Grey,
      _ => Theme.of(context).textTheme.bodyMedium,
    };
    return Text(
      text,
      style: (base ?? const TextStyle()).copyWith(
        fontFamily: node.monospace ? 'monospace' : null,
        color: node.tone == null
            ? null
            : resolvePluginUiTone(context, node.tone),
      ),
    );
  }
}

final class _BoundLogView extends ConsumerWidget {
  final String sessionId;
  final PluginUiLogView node;

  const _BoundLogView({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<String> lines = node.lines;
    if (node.linesKey != null) {
      final raw = ref
          .watch(pluginValueProvider((sessionId, node.linesKey!)))
          .value;
      if (raw is List<Object?>) {
        lines = [for (final e in raw) e?.toString() ?? ''];
      }
    }
    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          lines.join('\n'),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}

final class _BoundProgress extends ConsumerWidget {
  final String sessionId;
  final PluginUiProgress node;

  const _BoundProgress({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = node.valueKey != null
        ? ref.watch(pluginValueProvider((sessionId, node.valueKey!))).value
        : node.value;
    final value = _safeRatio(raw);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (node.label != null) Text(node.label!, style: UIs.text12Grey),
        LinearProgressIndicator(value: value),
      ],
    );
  }
}

final class _BoundButton extends ConsumerWidget {
  final String sessionId;
  final PluginUiButton node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;

  const _BoundButton({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var disabled = node.disabled;
    if (!disabled && node.disabledKey != null) {
      final raw = ref
          .watch(pluginValueProvider((sessionId, node.disabledKey!)))
          .value;
      disabled = _isTruthyValue(raw);
    }
    final action = node.action ?? PluginUiActionRemote(action: node.id);
    final isRemote = action is PluginUiActionRemote;

    Widget buildBtn(bool busy) {
      final onTap = (disabled || (isRemote && busy))
          ? null
          : () => unawaited(dispatch(action));
      final errColor = Theme.of(context).colorScheme.error;
      if (node.primary) {
        final style = node.destructive
            ? FilledButton.styleFrom(
                backgroundColor: errColor,
                foregroundColor: Theme.of(context).colorScheme.onError,
              )
            : null;
        return node.icon != null
            ? FilledButton.icon(
                style: style,
                onPressed: onTap,
                icon: Icon(resolvePluginUiIcon(node.icon!), size: 18),
                label: Text(node.label),
              )
            : FilledButton(
                style: style,
                onPressed: onTap,
                child: Text(node.label),
              );
      }
      if (node.icon != null) {
        return Btn.row(
          icon: Icon(
            resolvePluginUiIcon(node.icon!),
            size: 18,
            color: node.destructive ? errColor : null,
          ),
          text: node.label,
          onTap: onTap,
          textStyle: node.destructive ? TextStyle(color: errColor) : null,
        );
      }
      return Btn.text(
        text: node.label,
        onTap: onTap,
        textStyle: node.destructive ? TextStyle(color: errColor) : null,
      );
    }

    if (!isRemote) return buildBtn(false);
    return ValueListenableBuilder<bool>(
      valueListenable: userBusy,
      builder: (_, busy, _) => buildBtn(busy),
    );
  }
}

final class _BoundInput extends ConsumerStatefulWidget {
  final String sessionId;
  final PluginUiInput node;

  const _BoundInput({required this.sessionId, required this.node});

  @override
  ConsumerState<_BoundInput> createState() => _BoundInputState();
}

class _BoundInputState extends ConsumerState<_BoundInput> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  String get _key => widget.node.bind ?? widget.node.id;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _readStoreText());
    _focus = FocusNode();
  }

  String _readStoreText() =>
      ref.read(pluginStoreProvider(widget.sessionId)).valueOf(_key)?.toString() ??
      widget.node.value;

  @override
  void didUpdateWidget(covariant _BoundInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldKey = oldWidget.node.bind ?? oldWidget.node.id;
    if (oldWidget.sessionId != widget.sessionId || oldKey != _key) {
      final nextText = _readStoreText();
      if (_ctrl.text != nextText) {
        _ctrl.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.clear();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Use Riverpod's side-effect listener instead of mutating controller in build().
    ref.listen<PluginKeySlot>(pluginKeyProvider((widget.sessionId, _key)), (
      _,
      next,
    ) {
      final nextText = next.value?.toString() ?? widget.node.value;
      if (!_focus.hasFocus && _ctrl.text != nextText) {
        _ctrl.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    });
    return Input(
      controller: _ctrl,
      node: _focus,
      label: widget.node.label,
      hint: widget.node.placeholder,
      obscureText: widget.node.obscure,
      onChanged: (v) => ref
          .read(pluginStoreProvider(widget.sessionId).notifier)
          .setLocal(_key, v),
    );
  }
}

final class _BoundSearchBar extends ConsumerStatefulWidget {
  final String sessionId;
  final PluginUiSearchBar node;

  const _BoundSearchBar({required this.sessionId, required this.node});

  @override
  ConsumerState<_BoundSearchBar> createState() => _BoundSearchBarState();
}

class _BoundSearchBarState extends ConsumerState<_BoundSearchBar> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _readStoreText());
    _focus = FocusNode();
  }

  String _readStoreText() =>
      ref
          .read(pluginStoreProvider(widget.sessionId))
          .valueOf(widget.node.bind)
          ?.toString() ??
      '';

  @override
  void didUpdateWidget(covariant _BoundSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionId != widget.sessionId ||
        oldWidget.node.bind != widget.node.bind) {
      final nextText = _readStoreText();
      if (_ctrl.text != nextText) {
        _ctrl.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PluginKeySlot>(
      pluginKeyProvider((widget.sessionId, widget.node.bind)),
      (_, next) {
        final nextText = next.value?.toString() ?? '';
        if (!_focus.hasFocus && _ctrl.text != nextText) {
          _ctrl.value = TextEditingValue(
            text: nextText,
            selection: TextSelection.collapsed(offset: nextText.length),
          );
        }
      },
    );
    final hasText =
        (ref
                    .watch(
                      pluginKeyProvider((widget.sessionId, widget.node.bind)),
                    )
                    .value
                    ?.toString() ??
                '')
            .isNotEmpty;
    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search, size: 18),
        suffixIcon: !hasText
            ? null
            : IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: () {
                  _ctrl.clear();
                  ref
                      .read(pluginStoreProvider(widget.sessionId).notifier)
                      .setLocal(widget.node.bind, '');
                },
              ),
        hintText: widget.node.placeholder ?? libL10n.search,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
      ),
      onChanged: (v) => ref
          .read(pluginStoreProvider(widget.sessionId).notifier)
          .setLocal(widget.node.bind, v),
    );
  }
}

final class _BoundSwitch extends ConsumerWidget {
  final String sessionId;
  final PluginUiSwitch node;
  final _ActionDispatcher dispatch;

  const _BoundSwitch({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value;
    final value = raw is bool ? raw : node.value;
    return ListTile(
      title: Text(node.label),
      subtitle: node.subtitle != null ? Text(node.subtitle!) : null,
      trailing: SwitchX(
        value: value,
        onChanged: (v) {
          ref.read(pluginStoreProvider(sessionId).notifier).setLocal(key, v);
          if (node.action case final act?) {
            unawaited(dispatch(act));
          }
        },
      ),
    );
  }
}

final class _BoundTabs extends ConsumerWidget {
  final String sessionId;
  final PluginUiTabs node;
  final _ActionDispatcher dispatch;

  const _BoundTabs({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (node.options.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value?.toString();
    final selected = node.options.any((o) => o.value == raw)
        ? raw!
        : (node.options.any((o) => o.value == node.selected)
              ? node.selected
              : node.options.first.value);
    return SegmentedTabs<String>(
      expand: true,
      segments: [
        for (final o in node.options)
          SegmentedTab(value: o.value, label: o.label),
      ],
      selected: selected,
      onSelected: (next) {
        ref.read(pluginStoreProvider(sessionId).notifier).setLocal(key, next);
        if (node.action case final act?) {
          unawaited(dispatch(act));
        }
      },
    );
  }
}

final class _BoundSelect extends ConsumerWidget {
  final String sessionId;
  final PluginUiSelect node;
  final _ActionDispatcher dispatch;

  const _BoundSelect({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (node.options.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value?.toString();
    final current = node.options.firstWhere(
      (o) => o.value == (raw ?? node.value),
      orElse: () => node.options.first,
    );
    return CardX(
      child: ListTile(
        title: Text(node.label ?? node.id),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(current.label, style: UIs.text13Grey),
            const Icon(Icons.unfold_more, size: 18),
          ],
        ),
        onTap: () async {
          final picked = await context.showPickSingleSheet<String>(
            title: node.label ?? node.id,
            items: [for (final o in node.options) o.value],
            initial: current.value,
            display: (v) => node.options
                .firstWhere(
                  (o) => o.value == v,
                  orElse: () => PluginUiOption(value: v, label: v),
                )
                .label,
          );
          if (!context.mounted) return;
          if (picked != null && picked != current.value) {
            ref
                .read(pluginStoreProvider(sessionId).notifier)
                .setLocal(key, picked);
            if (node.action case final act?) {
              unawaited(dispatch(act));
            }
          }
        },
      ),
    );
  }
}

final class _BoundChipGroup extends ConsumerWidget {
  final String sessionId;
  final PluginUiChipGroup node;
  final _ActionDispatcher dispatch;

  const _BoundChipGroup({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (node.options.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value;
    final selectedSet = <String>{
      if (raw is List<Object?>)
        for (final v in raw) v.toString()
      else if (raw is String && raw.isNotEmpty)
        raw
      else
        ...node.selected,
    };
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final opt in node.options)
          FilterChip(
            label: Text(opt.label),
            selected: selectedSet.contains(opt.value),
            onSelected: (checked) {
              final notifier = ref.read(
                pluginStoreProvider(sessionId).notifier,
              );
              if (node.multi) {
                final next = Set<String>.of(selectedSet);
                if (checked) {
                  next.add(opt.value);
                } else {
                  next.remove(opt.value);
                }
                notifier.setLocal(key, next.toList(growable: false));
              } else {
                notifier.setLocal(key, opt.value);
              }
              if (node.action case final act?) {
                unawaited(dispatch(act));
              }
            },
          ),
      ],
    );
  }
}

final class _BoundCond extends ConsumerWidget {
  final String sessionId;
  final PluginUiCond node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;

  const _BoundCond({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final val = ref.watch(pluginValueProvider((sessionId, node.key))).value;
    final matches = node.hasEquals
        ? val == node.equals
        : (node.truthy != null
              ? _isTruthyValue(val) == node.truthy
              : _isTruthyValue(val));
    final branch = matches ? node.then : node.otherwise;
    if (branch.isEmpty) return const SizedBox.shrink();
    if (branch.length == 1) {
      return _ReactiveNode(
        sessionId: sessionId,
        node: branch.first,
        userBusy: userBusy,
        dispatch: dispatch,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        for (final child in branch)
          _ReactiveNode(
            sessionId: sessionId,
            node: child,
            userBusy: userBusy,
            dispatch: dispatch,
          ),
      ],
    );
  }
}

/// Virtualized, sortable, responsive DataTable backed by Riverpod derived rows.
///
/// Uses fixed [itemExtent] inside a bounded [ListView.builder] with collision-safe
/// `ValueKey` row identities so 1,000+ rows scroll smoothly and duplicate
/// `itemKey` values from untrusted plugins can never throw `Duplicate keys`.
final class _BoundDataTable extends ConsumerWidget {
  static const _narrowBreakpoint = 600.0;
  static const _maxViewportHeight = 460.0;

  final String sessionId;
  final PluginUiDataTable node;
  final _ActionDispatcher dispatch;

  const _BoundDataTable({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsRaw = ref
        .watch(pluginValueProvider((sessionId, node.itemsKey)))
        .value;
    final rows = itemsRaw is List<Object?> ? itemsRaw : const <Object?>[];
    final sortKey = node.sortKeyBind != null
        ? ref
              .watch(pluginKeyProvider((sessionId, node.sortKeyBind!)))
              .value
              ?.toString()
        : null;
    final sortDescRaw = node.sortDescBind != null
        ? ref.watch(pluginKeyProvider((sessionId, node.sortDescBind!))).value
        : null;
    final sortDesc = sortDescRaw is bool ? sortDescRaw : false;

    final rowHeight = node.dense ? 40.0 : 48.0;

    // Precompute collision-safe keys in O(N) so unique rows preserve exact
    // identity across refreshes while duplicate itemKeys never crash Flutter.
    final seenCounts = <Object?, int>{};
    final rowKeys = List<Object>.generate(rows.length, (i) {
      final raw = rows[i];
      final base = raw is Map<String, Object?> ? raw[node.itemKey] : null;
      final candidate = base ?? '__idx_$i';
      final count = seenCounts[candidate] ?? 0;
      seenCounts[candidate] = count + 1;
      return count == 0 ? candidate : (candidate, count);
    }, growable: false);

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final narrow = constraints.maxWidth < _narrowBreakpoint;
        var cols = narrow
            ? [
                for (final c in node.columns)
                  if (!c.hideOnNarrow) c,
              ]
            : node.columns;
        if (cols.isEmpty && node.columns.isNotEmpty) {
          cols = [node.columns.first];
        }

        final scheme = Theme.of(ctx).colorScheme;
        final listHeight = rows.isEmpty
            ? 0.0
            : math.min(rows.length * rowHeight, _maxViewportHeight);

        return CardX(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: Hairline.thickness,
                      color: Hairline.color(ctx),
                    ),
                  ),
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final col in cols)
                      Expanded(
                        flex: col.flex,
                        child: _buildHeaderCell(
                          ctx,
                          ref,
                          col,
                          active: sortKey == col.key,
                          desc: sortDesc,
                        ),
                      ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    node.emptyText ?? libL10n.empty,
                    style: UIs.text13Grey,
                  ),
                )
              else
                SizedBox(
                  height: listHeight,
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemExtent: rowHeight,
                    itemBuilder: (_, index) {
                      final raw = rows[index];
                      final map = raw is Map<String, Object?>
                          ? raw
                          : <String, Object?>{'value': raw};
                      return InkWell(
                        key: ValueKey(rowKeys[index]),
                        onTap: node.rowAction == null
                            ? null
                            : () => unawaited(
                                dispatch(node.rowAction!, row: map),
                              ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            border: index == rows.length - 1
                                ? null
                                : Border(
                                    bottom: BorderSide(
                                      width: Hairline.thickness,
                                      color: Hairline.color(ctx),
                                    ),
                                  ),
                          ),
                          child: Row(
                            spacing: 8,
                            children: [
                              for (final col in cols)
                                Expanded(
                                  flex: col.flex,
                                  child: _buildDataCell(
                                    ctx,
                                    col,
                                    map[col.key],
                                    scheme,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderCell(
    BuildContext context,
    WidgetRef ref,
    PluginUiDataColumn col, {
    required bool active,
    required bool desc,
  }) {
    final canSort = col.sortable && node.sortKeyBind != null;
    final label = Row(
      mainAxisAlignment: col.numeric
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        Flexible(
          child: Text(
            col.label,
            style: UIs.text12Grey.copyWith(
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? Theme.of(context).colorScheme.primary : null,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (active)
          Icon(
            desc ? Icons.arrow_downward : Icons.arrow_upward,
            size: 13,
            color: Theme.of(context).colorScheme.primary,
          ),
      ],
    );
    if (!canSort) return label;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        final notifier = ref.read(pluginStoreProvider(sessionId).notifier);
        if (active && node.sortDescBind != null) {
          notifier.toggleLocal(node.sortDescBind!);
        } else {
          notifier.setLocal(node.sortKeyBind!, col.key);
          if (node.sortDescBind != null) {
            notifier.setLocal(node.sortDescBind!, col.numeric);
          }
        }
      },
      child: label,
    );
  }

  Widget _buildDataCell(
    BuildContext context,
    PluginUiDataColumn col,
    Object? value,
    ColorScheme scheme,
  ) {
    if (col.progress) {
      final ratio = _safeRatio(value) ?? 0.0;
      return Row(
        spacing: 6,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: ratio, minHeight: 6),
            ),
          ),
          Text(
            '${(ratio * 100).round()}%',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
          ),
        ],
      );
    }
    final text = value?.toString() ?? '';
    if (col.badge && text.isNotEmpty) {
      return Align(
        alignment: col.numeric ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSecondaryContainer,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    return Text(
      text,
      textAlign: col.numeric ? TextAlign.end : TextAlign.start,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        fontFamily: col.monospace ? 'monospace' : null,
      ),
    );
  }
}
