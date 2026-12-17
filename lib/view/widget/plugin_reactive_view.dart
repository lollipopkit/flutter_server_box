import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugin_store.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/plugin_charts.dart';
import 'package:server_box/view/widget/plugin_ui.dart';
import 'package:server_box/view/widget/progress_line.dart';
import 'package:server_box/view/widget/search_pill.dart';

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
  Future<void> Function(PluginUiActionSpec action)? _onDispatch;
  final ValueNotifier<bool> _busy = ValueNotifier<bool>(false);
  bool _disposed = false;
  bool _desiredBusy = false;

  ValueListenable<bool> get busyListenable => _busy;

  Future<void> refresh() => _onRefresh?.call() ?? Future<void>.value();

  Future<void> dispatch(PluginUiActionSpec action) =>
      _onDispatch?.call(action) ?? Future<void>.value();

  void _setBusy(bool value, {bool defer = false}) {
    if (_disposed) return;
    _desiredBusy = value;
    final phase = SchedulerBinding.instance.schedulerPhase;
    final mustDefer =
        defer ||
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.transientCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
    if (mustDefer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && _busy.value != _desiredBusy) {
          _busy.value = _desiredBusy;
        }
      });
      return;
    }
    if (_busy.value != value) _busy.value = value;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _onRefresh = null;
    _onDispatch = null;
    _busy.dispose();
  }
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
typedef PluginRunJobExecutor =
    Future<void> Function(
      String method,
      Map<String, Object?> args,
      String? title,
    );

class PluginReactiveView extends ConsumerStatefulWidget {
  final String sessionId;
  final PluginUiSpec spec;
  final String? serverId;
  final PluginRemoteActionExecutor onRemoteAction;
  final PluginRunJobExecutor? onRunJob;
  final PluginReactiveController? controller;
  final bool preserveStateOnSpecUpdate;

  const PluginReactiveView({
    super.key,
    required this.sessionId,
    required this.spec,
    this.serverId,
    required this.onRemoteAction,
    this.onRunJob,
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
    _attachController(widget.controller);
    _mountSpec(preserve: false, runInit: true);
  }

  void _attachController(PluginReactiveController? ctrl) {
    if (ctrl == null) return;
    ctrl._onRefresh = _handleManualRefresh;
    ctrl._onDispatch = (action) => _dispatch(action);
    ctrl._setBusy(_userBusy.value, defer: true);
  }

  void _detachController(PluginReactiveController? ctrl) {
    if (ctrl == null) return;
    ctrl._onRefresh = null;
    ctrl._onDispatch = null;
    ctrl._setBusy(false, defer: true);
  }

  @override
  void didUpdateWidget(covariant PluginReactiveView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _detachController(oldWidget.controller);
      _attachController(widget.controller);
    }
    if (oldWidget.sessionId != widget.sessionId) {
      _actionSeq++;
      _inFlightUser = 0;
      _pollInFlight = false;
      if (_userBusy.value) _userBusy.value = false;
      widget.controller?._setBusy(false, defer: true);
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
    _detachController(widget.controller);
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
        :final fromRow,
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
                      onTap: () => context.popSheet(true),
                    ),
                  ]
                : (confirm.destructive ? Btnx.cancelRedOk : Btnx.cancelOk),
          );
          if (ok != true || !mounted || widget.sessionId != sid) return;
        }
        final payload = <String, Object?>{
          ...notifier.sliceKeys(sendKeys),
          ...args,
          if (row != null)
            for (final entry in fromRow.entries) entry.key: row[entry.value],
        };
        await _runRemote(action, payload, isPoll: false, depth: depth);
    }
  }

  Future<void> _runRemote(
    String actionId,
    Map<String, Object?> payload, {
    required bool isPoll,
    required int depth,
    int? ownerSeq,
  }) async {
    final targetSession = widget.sessionId;
    final seq = ownerSeq ?? ++_actionSeq;
    if (isPoll) {
      _pollInFlight = true;
    } else {
      _inFlightUser++;
      if (!_userBusy.value) {
        _userBusy.value = true;
        widget.controller?._setBusy(true);
      }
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
        if (!mounted ||
            widget.sessionId != targetSession ||
            seq != _actionSeq) {
          break;
        }
        await _applyEffect(
          eff,
          depth: depth,
          ownerSeq: seq,
          targetSession: targetSession,
        );
      }
    } catch (e) {
      if (mounted &&
          !isPoll &&
          widget.sessionId == targetSession &&
          seq == _actionSeq) {
        Toast.error(e.toString());
      }
    } finally {
      if (widget.sessionId == targetSession) {
        if (isPoll) {
          _pollInFlight = false;
        } else {
          _inFlightUser = math.max(0, _inFlightUser - 1);
          if (mounted && _inFlightUser == 0 && _userBusy.value) {
            _userBusy.value = false;
            widget.controller?._setBusy(false);
          }
        }
      }
    }
  }

  Future<void> _applyEffect(
    PluginUiEffect effect, {
    required int depth,
    required int ownerSeq,
    required String targetSession,
  }) async {
    if (!mounted || widget.sessionId != targetSession || ownerSeq != _actionSeq) {
      return;
    }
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
          await _runRemote(
            action,
            const {},
            isPoll: false,
            depth: depth + 1,
            ownerSeq: ownerSeq,
          );
        }
      case PluginUiEffectRunJob(:final method, :final args, :final title):
        if (!mounted ||
            widget.sessionId != targetSession ||
            ownerSeq != _actionSeq) {
          return;
        }
        final runner = widget.onRunJob;
        if (runner != null) {
          final resolvedTitle = title != null
              ? interpolatePluginTemplate(ref, sid, title)
              : null;
          unawaited(runner(method, args, resolvedTitle));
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
            child: _PluginTargetScope(
              serverId: widget.serverId,
              child: _ReactiveNode(
                sessionId: sid,
                node: sheet.body,
                userBusy: _userBusy,
                dispatch: _dispatch,
              ),
            ),
          );
        },
      ),
      actions: [
        Btn.cancel(),
        if (sheet.submitAction case final submit?)
          _userBusy.listenVal(
            (busy) => Builder(
              builder: (ctx) => Btn.text(
                text: sheet.submitLabel ?? libL10n.ok,
                textStyle: sheet.destructive
                    ? TextStyle(color: Theme.of(ctx).colorScheme.error)
                    : null,
                onTap: busy ? null : () => unawaited(_dispatch(submit)),
              ),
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
            body: _PluginTargetScope(
              serverId: widget.serverId,
              child: ListView(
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
        ),
      );
    } finally {
      _pushedSubPages = math.max(0, _pushedSubPages - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _PluginTargetScope(
      serverId: widget.serverId,
      child: _ReactiveNode(
        sessionId: widget.sessionId,
        node: widget.spec.root,
        userBusy: _userBusy,
        dispatch: _dispatch,
      ),
    );
  }
}

final class _PluginTargetScope extends InheritedWidget {
  final String? serverId;

  const _PluginTargetScope({required this.serverId, required super.child});

  static String? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PluginTargetScope>()
      ?.serverId;

  @override
  bool updateShouldNotify(_PluginTargetScope oldWidget) =>
      serverId != oldWidget.serverId;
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
    PluginUiRow(:final spacing, :final justify, :final children) =>
      justify == null && !children.any(_rowShouldExpand)
          ? Wrap(
              spacing: spacing ?? 8,
              runSpacing: spacing ?? 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final c in children)
                  _ReactiveNode(
                    sessionId: sessionId,
                    node: c,
                    userBusy: userBusy,
                    dispatch: dispatch,
                  ),
              ],
            )
          : Row(
              mainAxisAlignment: switch (justify) {
                'between' => MainAxisAlignment.spaceBetween,
                'end' => MainAxisAlignment.end,
                _ => MainAxisAlignment.start,
              },
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: spacing ?? 8,
              children: [
                for (final c in children)
                  if (_rowShouldExpand(c))
                    Expanded(
                      child: _ReactiveNode(
                        sessionId: sessionId,
                        node: c,
                        userBusy: userBusy,
                        dispatch: dispatch,
                      ),
                    )
                  else if (children.any(_rowShouldExpand) &&
                      (c is PluginUiButton || c is PluginUiBadge))
                    _ReactiveNode(
                      sessionId: sessionId,
                      node: c,
                      userBusy: userBusy,
                      dispatch: dispatch,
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
    PluginUiMarkdown(:final data) => PluginSafeMarkdown(data: data),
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
    final PluginUiSectionHeader n => _BoundSectionHeader(
      sessionId: sessionId,
      node: n,
    ),
    final PluginUiBanner n => _BoundBanner(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
    final PluginUiExpand n => _BoundExpand(
      sessionId: sessionId,
      node: n,
      userBusy: userBusy,
      dispatch: dispatch,
    ),
    final PluginUiItemList n => _BoundItemList(
      sessionId: sessionId,
      node: n,
      userBusy: userBusy,
      dispatch: dispatch,
    ),
    final PluginUiSparkline n => _BoundSparkline(
      sessionId: sessionId,
      node: n,
    ),
    final PluginUiTimeSeriesChart n => _BoundTimeSeriesChart(
      sessionId: sessionId,
      node: n,
    ),
    final PluginUiHeatGrid n => _BoundHeatGrid(
      sessionId: sessionId,
      node: n,
    ),
    PluginUiDivider() => Divider(
      height: Hairline.thickness,
      thickness: Hairline.thickness,
      color: Hairline.color(context),
    ),
    PluginUiHidden() => const SizedBox.shrink(),
    PluginUiEmpty(:final title, :final icon) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: EmptyMark(
        icon: resolvePluginUiIcon(icon ?? 'extension'),
        label: title,
      ),
    ),
  };
}

bool _rowShouldExpand(PluginUiNode node) =>
    node is PluginUiStat ||
    node is PluginUiInput ||
    node is PluginUiSearchBar ||
    node is PluginUiSelect ||
    node is PluginUiProgress ||
    node is PluginUiSparkline;

List<double>? _parseNumericList(Object? raw) {
  if (raw is! List<Object?>) return null;
  final out = <double>[];
  for (final item in raw) {
    if (item is num && item.toDouble().isFinite) {
      out.add(item.toDouble());
    }
  }
  if (out.length > 300) {
    return out.sublist(out.length - 300);
  }
  return out;
}

final class _BoundSparkline extends ConsumerWidget {
  final String sessionId;
  final PluginUiSparkline node;

  const _BoundSparkline({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeVals = node.valuesKey != null
        ? _parseNumericList(
            ref.watch(pluginValueProvider((sessionId, node.valuesKey!))).value,
          )
        : null;
    return PluginSparklineWidget(
      node: node,
      serverId: _PluginTargetScope.maybeOf(context),
      storeValues: storeVals,
    );
  }
}

final class _BoundTimeSeriesChart extends ConsumerWidget {
  final String sessionId;
  final PluginUiTimeSeriesChart node;

  const _BoundTimeSeriesChart({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeSeries = <List<double>?>[
      for (final s in node.series)
        s.valuesKey != null
            ? _parseNumericList(
                ref.watch(pluginValueProvider((sessionId, s.valuesKey!))).value,
              )
            : null,
    ];
    return PluginTimeSeriesChartWidget(
      node: node,
      serverId: _PluginTargetScope.maybeOf(context),
      storeSeriesValues: storeSeries,
    );
  }
}

final class _BoundHeatGrid extends ConsumerWidget {
  final String sessionId;
  final PluginUiHeatGrid node;

  const _BoundHeatGrid({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    List<PluginUiHeatCell>? storeCells;
    if (node.cellsKey != null) {
      final raw = ref
          .watch(pluginValueProvider((sessionId, node.cellsKey!)))
          .value;
      if (raw is List<Object?>) {
        final parsed = <PluginUiHeatCell>[];
        for (final item in raw) {
          if (parsed.length >= 256) break;
          if (item is Map) {
            final normalized = <String, Object?>{
              for (final e in item.entries) e.key.toString(): e.value,
            };
            parsed.add(PluginUiHeatCell.fromMap(normalized));
          }
        }
        storeCells = parsed;
      }
    }
    return PluginHeatGridWidget(
      node: node,
      serverId: _PluginTargetScope.maybeOf(context),
      storeCells: storeCells,
    );
  }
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
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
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
    final scheme = Theme.of(context).colorScheme;
    final hasTone = node.tone != null;
    final color = hasTone ? resolvePluginUiTone(context, node.tone) : scheme.onSurface;
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1.0,
      child: Container(
        padding: EdgeInsets.fromLTRB(node.icon != null ? 9 : 8, 4, 11, 4),
        decoration: BoxDecoration(
          color: hasTone ? color.withValues(alpha: 0.14) : scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (node.icon != null) ...[
              Icon(
                resolvePluginUiIcon(node.icon!),
                size: 15,
                color: hasTone ? color : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: hasTone ? 11.5 : 13,
                  fontWeight: hasTone ? FontWeight.w600 : FontWeight.normal,
                  color: color,
                ),
              ),
            ),
          ],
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
        ProgressLine(value: value),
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
      if (node.destructive) {
        final style = OutlinedButton.styleFrom(
          foregroundColor: errColor,
          side: BorderSide(color: errColor.withValues(alpha: 0.5)),
        );
        return node.icon != null
            ? OutlinedButton.icon(
                style: style,
                onPressed: onTap,
                icon: Icon(resolvePluginUiIcon(node.icon!), size: 18),
                label: Text(node.label),
              )
            : OutlinedButton(
                style: style,
                onPressed: onTap,
                child: Text(node.label),
              );
      }
      if (node.icon != null) {
        return FilledButton.tonalIcon(
          onPressed: onTap,
          icon: Icon(resolvePluginUiIcon(node.icon!), size: 18),
          label: Text(node.label),
        );
      }
      return FilledButton.tonal(
        onPressed: onTap,
        child: Text(node.label),
      );
    }

    if (!isRemote) return buildBtn(false);
    return userBusy.listenVal(buildBtn);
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
    return SearchPill(
      controller: _ctrl,
      focusNode: _focus,
      hint: widget.node.placeholder ?? libL10n.search,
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
    void toggle(bool next) {
      ref.read(pluginStoreProvider(sessionId).notifier).setLocal(key, next);
      if (node.action case final act?) {
        unawaited(dispatch(act));
      }
    }

    return ListTile(
      title: Text(node.label),
      subtitle: node.subtitle != null ? Text(node.subtitle!) : null,
      trailing: SwitchX(value: value, onChanged: toggle),
      onTap: () => toggle(!value),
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
    final unique = dedupePluginUiOptions(node.options);
    if (unique.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value?.toString();
    final selected = unique.any((o) => o.value == raw)
        ? raw!
        : (unique.any((o) => o.value == node.selected)
              ? node.selected
              : unique.first.value);
    return LayoutBuilder(
      builder: (_, cons) => SegmentedTabs<String>(
        expand: cons.hasBoundedWidth,
        segments: [
          for (final o in unique)
            SegmentedTab(value: o.value, label: o.label),
        ],
        selected: selected,
        onSelected: (next) {
          ref.read(pluginStoreProvider(sessionId).notifier).setLocal(key, next);
          if (node.action case final act?) {
            unawaited(dispatch(act));
          }
        },
      ),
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
    final unique = dedupePluginUiOptions(node.options);
    if (unique.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final raw = ref.watch(pluginKeyProvider((sessionId, key))).value?.toString();
    final current = unique.firstWhere(
      (o) => o.value == (raw ?? node.value),
      orElse: () => unique.first,
    );
    final labelByValue = {for (final o in unique) o.value: o.label};
    return InputDropdown<String>(
      label: node.label ?? node.id,
      value: current.value,
      items: [for (final o in unique) o.value],
      itemText: (v) => labelByValue[v] ?? v,
      onChanged: (picked) {
        if (!context.mounted || picked == current.value) return;
        ref
            .read(pluginStoreProvider(sessionId).notifier)
            .setLocal(key, picked);
        if (node.action case final act?) {
          unawaited(dispatch(act));
        }
      },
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
    final unique = dedupePluginUiOptions(node.options);
    if (unique.isEmpty) return const SizedBox.shrink();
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
    final labelByValue = {for (final o in unique) o.value: o.label};
    final items = [for (final o in unique) o.value];
    final validSet = labelByValue.keys.toSet();
    final selected = [
      for (final s in selectedSet)
        if (validSet.contains(s)) s,
    ];
    final currentSingle = selected.isNotEmpty ? selected.first : null;
    return ChoiceWidget<String>(
      multi: node.multi,
      clearable: node.multi,
      items: items,
      selected: node.multi
          ? selected
          : (currentSingle != null ? [currentSingle] : const []),
      display: (v) => labelByValue[v] ?? v,
      onChanged: (next) {
        final notifier = ref.read(pluginStoreProvider(sessionId).notifier);
        if (node.multi) {
          notifier.setLocal(key, next);
        } else {
          if (next.isEmpty || next.first == currentSingle) return;
          notifier.setLocal(key, next.first);
        }
        if (node.action case final act?) {
          unawaited(dispatch(act));
        }
      },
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
          Expanded(child: ProgressLine(value: ratio, height: 6)),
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

final class _BoundSectionHeader extends ConsumerWidget {
  final String sessionId;
  final PluginUiSectionHeader node;

  const _BoundSectionHeader({required this.sessionId, required this.node});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = node.countKey != null
        ? ref.watch(pluginValueProvider((sessionId, node.countKey!))).value
        : null;
    final text = count == null ? node.label : '${node.label} · $count';
    return GroupTitle(text, padding: const EdgeInsets.fromLTRB(4, 10, 4, 2));
  }
}

final class _BoundBanner extends ConsumerWidget {
  final String sessionId;
  final PluginUiBanner node;
  final _ActionDispatcher dispatch;

  const _BoundBanner({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = node.titleKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.titleKey!))).value
                  ?.toString() ??
              node.title)
        : node.title;
    final trailing = node.trailingKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.trailingKey!))).value
                  ?.toString() ??
              node.trailing)
        : node.trailing;
    final scheme = Theme.of(context).colorScheme;
    final accent = resolvePluginUiTone(
      context,
      node.tone ?? PluginUiTone.primary,
    );
    final trailingWidget = trailing != null && trailing.isNotEmpty
        ? Flexible(
            flex: 2,
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: accent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          )
        : null;

    return CardX(
      color: scheme.surfaceContainer,
      child: InkWell(
        onTap: node.action == null ? null : () => unawaited(dispatch(node.action!)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: LayoutBuilder(
            builder: (_, cons) {
              final wide = cons.maxWidth >= 660;
              if (wide) {
                return Row(
                  children: [
                    if (node.icon != null) ...[
                      Icon(resolvePluginUiIcon(node.icon!), size: 20, color: accent),
                      const SizedBox(width: 11),
                    ],
                    Flexible(
                      child: Text(
                        node.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Container(
                      width: 1,
                      height: 15,
                      color: Hairline.color(context),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      flex: 3,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: node.monospace ? 'monospace' : null,
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (trailingWidget != null) ...[
                      const SizedBox(width: 9),
                      trailingWidget,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  if (node.icon != null) ...[
                    Icon(resolvePluginUiIcon(node.icon!), size: 20, color: accent),
                    const SizedBox(width: 11),
                  ],
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          node.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text12Grey,
                        ),
                        if (title.isNotEmpty)
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: node.monospace ? 'monospace' : null,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailingWidget != null) ...[
                    const SizedBox(width: 9),
                    trailingWidget,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

final class _BoundExpand extends ConsumerWidget {
  final String sessionId;
  final PluginUiExpand node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;

  const _BoundExpand({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = node.subtitleKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.subtitleKey!))).value
                  ?.toString() ??
              node.subtitle)
        : node.subtitle;
    return CardX(
      child: ExpandTile(
        leading: node.icon != null
            ? Icon(resolvePluginUiIcon(node.icon!), size: 18, color: UIs.textGrey.color)
            : null,
        title: Text(node.title, style: const TextStyle(fontSize: 14)),
        subtitle: subtitle != null && subtitle.isNotEmpty
            ? Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey,
              )
            : null,
        childrenPadding: const EdgeInsets.fromLTRB(17, 0, 17, 13),
        children: [
          for (final c in node.children)
            _ReactiveNode(
              sessionId: sessionId,
              node: c,
              userBusy: userBusy,
              dispatch: dispatch,
            ),
        ],
      ),
    );
  }
}

final class _BoundItemList extends ConsumerWidget {
  final String sessionId;
  final PluginUiItemList node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;

  const _BoundItemList({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = ref.watch(pluginValueProvider((sessionId, node.itemsKey))).value;
    final rows = raw is List<Object?>
        ? raw.whereType<Map<String, Object?>>().toList(growable: false)
        : const <Map<String, Object?>>[];
    if (rows.isEmpty) {
      if (node.emptyText == null || node.emptyText!.isEmpty) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: EmptyMark(
          icon: resolvePluginUiIcon(node.emptyIcon ?? 'alarm_off'),
          label: node.emptyText!,
        ),
      );
    }

    final rowKeys = _uniqueRowKeys(rows, node.itemKey);
    return LayoutBuilder(
      builder: (ctx, cons) {
        final wide = cons.maxWidth >= 680;
        return userBusy.listenVal((busy) {
          // Virtualize large lists so `MAX_DATA_ROWS = 2000` never builds all
          // cards synchronously, while short lists flow naturally in the page.
          if (rows.length > 50) {
            return ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 560),
              child: ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 7),
                itemBuilder: (_, i) => _buildCard(
                  ctx,
                  rows[i],
                  rowKey: rowKeys[i],
                  wide: wide,
                  busy: busy,
                ),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              for (var i = 0; i < rows.length; i++)
                _buildCard(
                  ctx,
                  rows[i],
                  rowKey: rowKeys[i],
                  wide: wide,
                  busy: busy,
                ),
            ],
          );
        });
      },
    );
  }

  static List<String> _uniqueRowKeys(
    List<Map<String, Object?>> rows,
    String itemKey,
  ) {
    final counts = <String, int>{};
    return [
      for (var i = 0; i < rows.length; i++)
        () {
          final base = rows[i][itemKey]?.toString() ?? '$i';
          final n = counts[base] ?? 0;
          counts[base] = n + 1;
          return n == 0 ? base : '$base#$n';
        }(),
    ];
  }

  Widget _buildCard(
    BuildContext context,
    Map<String, Object?> row, {
    required String rowKey,
    required bool wide,
    required bool busy,
  }) {
    return KeyedSubtree(
      key: ValueKey<String>(rowKey),
      child: CardX(
        child: InkWell(
          onTap: busy || node.rowAction == null
              ? null
              : () => unawaited(dispatch(node.rowAction!, row: row)),
          child: wide
              ? _buildWideRow(context, row, busy: busy)
              : _buildNarrowRow(context, row, busy: busy),
        ),
      ),
    );
  }

  bool _isEnabled(Map<String, Object?> row) {
    if (node.enabledField == null) return true;
    final v = row[node.enabledField!];
    return v is bool ? v : _isTruthyValue(v);
  }

  String _str(Map<String, Object?> row, String? field) {
    if (field == null) return '';
    return row[field]?.toString() ?? '';
  }

  Widget _buildWideRow(
    BuildContext context,
    Map<String, Object?> row, {
    required bool busy,
  }) {
    final enabled = _isEnabled(row);
    final title = _str(row, node.titleField);
    final subtitle = _str(row, node.subtitleField);
    final badge = _str(row, node.badgeField);
    final tag = _str(row, node.tagField);
    final meta = _str(row, node.metaField);
    final showBadge = badge.isNotEmpty && badge != title;
    final hasSwitch = node.enabledField != null && node.toggleAction != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
      child: Row(
        children: [
          if (hasSwitch) ...[
            _buildSwitch(row, enabled: enabled, busy: busy),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: enabled ? null : UIs.textGrey.color,
                        ),
                      ),
                    ),
                    if (showBadge) ...[
                      const SizedBox(width: 9),
                      Flexible(child: _buildExprChip(context, badge, enabled)),
                    ],
                    if (tag.isNotEmpty) ...[
                      const SizedBox(width: 7),
                      Flexible(child: _buildTag(context, tag)),
                    ],
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  _buildSubtitle(context, subtitle, enabled),
                ],
              ],
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(width: 11),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 156),
              child: Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (node.menuActions.isNotEmpty) ...[
            const SizedBox(width: 11),
            _buildMenu(row, busy: busy),
          ],
        ],
      ),
    );
  }

  Widget _buildNarrowRow(
    BuildContext context,
    Map<String, Object?> row, {
    required bool busy,
  }) {
    final enabled = _isEnabled(row);
    final title = _str(row, node.titleField);
    final subtitle = _str(row, node.subtitleField);
    final badge = _str(row, node.badgeField);
    final tag = _str(row, node.tagField);
    final meta = _str(row, node.metaField);
    final showBadge = badge.isNotEmpty && badge != title;
    final hasSwitch = node.enabledField != null && node.toggleAction != null;
    final hasFooter = showBadge || tag.isNotEmpty || meta.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 6, 9, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: enabled ? null : UIs.textGrey.color,
                  ),
                ),
              ),
              if (hasSwitch) ...[
                const SizedBox(width: 9),
                _buildSwitch(row, enabled: enabled, busy: busy),
              ],
              if (node.menuActions.isNotEmpty) ...[
                const SizedBox(width: 4),
                _buildMenu(row, busy: busy),
              ],
            ],
          ),
          if (subtitle.isNotEmpty) _buildSubtitle(context, subtitle, enabled),
          if (hasFooter) ...[
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showBadge)
                        Flexible(child: _buildExprChip(context, badge, enabled)),
                      if (tag.isNotEmpty) ...[
                        if (showBadge) const SizedBox(width: 7),
                        Flexible(child: _buildTag(context, tag)),
                      ],
                    ],
                  ),
                ),
                if (meta.isNotEmpty)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 9),
                      child: Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSwitch(
    Map<String, Object?> row, {
    required bool enabled,
    required bool busy,
  }) {
    return SwitchX(
      value: enabled,
      onChanged: busy
          ? null
          : (next) {
              final act = node.toggleAction;
              if (act == null) return;
              unawaited(dispatch(act, row: {...row, '__value': next}));
            },
    );
  }

  Widget _buildMenu(Map<String, Object?> row, {required bool busy}) {
    return ContextMenuButton(
      enabled: !busy,
      tooltip: libL10n.more,
      actions: () => [
        for (final item in node.menuActions)
          ContextMenuAction(
            text: item.label,
            icon: item.icon != null ? resolvePluginUiIcon(item.icon!) : null,
            destructive: item.destructive,
            onTap: () => unawaited(dispatch(item.action, row: row)),
          ),
      ],
      child: const Padding(
        padding: EdgeInsets.all(7),
        child: Icon(Icons.more_horiz, size: 18),
      ),
    );
  }

  Widget _buildSubtitle(BuildContext context, String text, bool enabled) {
    final scheme = Theme.of(context).colorScheme;
    final color = enabled ? scheme.onSurfaceVariant : UIs.textGrey.color;
    return Row(
      children: [
        if (node.subtitlePrefix case final prefix? when prefix.isNotEmpty) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 40),
            child: Text(
              prefix,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: node.subtitleMonospace ? 'monospace' : null,
                fontSize: 13,
                color: UIs.textGrey.color,
              ),
            ),
          ),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: node.subtitleMonospace ? 'monospace' : null,
              fontSize: 13,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExprChip(BuildContext context, String text, bool enabled) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: enabled
            ? scheme.surfaceContainerHighest
            : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(7),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          color: enabled ? scheme.onSurfaceVariant : UIs.textGrey.color,
        ),
      ),
    );
  }

  Widget _buildTag(BuildContext context, String text) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(7),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: UIs.text11Grey,
      ),
    );
  }
}
