import 'dart:async';
import 'dart:math' as math;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';
import 'package:server_box/data/provider/plugin/plugin_store.dart';
import 'package:server_box/view/page/server/card/style.dart' show MiniProgressBar;
import 'package:server_box/view/widget/plugin_charts.dart';
import 'package:server_box/view/widget/plugin_ui.dart';
import 'package:server_box/view/widget/progress_line.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/sort_menu_button.dart';
import 'package:server_box/view/widget/surface_widgets.dart';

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

  /// When true, renders a full-page [CustomScrollView] where top-level lists
  /// and tables become lazily virtualized slivers without nested scroll boxes.
  final bool scrollable;
  final List<Widget> headerSlivers;
  final EdgeInsetsGeometry? scrollPadding;
  final ScrollPhysics? scrollPhysics;
  final Future<void> Function()? onRefresh;

  const PluginReactiveView({
    super.key,
    required this.sessionId,
    required this.spec,
    this.serverId,
    required this.onRemoteAction,
    this.onRunJob,
    this.controller,
    this.preserveStateOnSpecUpdate = true,
    this.scrollable = false,
    this.headerSlivers = const [],
    this.scrollPadding,
    this.scrollPhysics,
    this.onRefresh,
  });

  @override
  ConsumerState<PluginReactiveView> createState() => _PluginReactiveViewState();
}

class _PluginReactiveViewState extends ConsumerState<PluginReactiveView>
    with WidgetsBindingObserver {
  static const _maxTriggerDepth = 3;

  Timer? _pollTimer;
  int _actionSeq = 0;
  int _initSeq = 0;
  int _inFlightUser = 0;
  bool _pollInFlight = false;
  bool _initInFlight = false;
  bool _initializing = false;
  bool _hasInitialized = false;
  bool _tickersEnabled = true;
  bool _appActive = true;
  final ValueNotifier<bool> _userBusy = ValueNotifier<bool>(false);
  int _sheetTokenSeq = 0;
  final List<({int token, BuildContext ctx})> _sheetStack = [];
  int _pushedSubPages = 0;
  bool _disposed = false;

  static bool _isAppBackgrounded(AppLifecycleState? state) =>
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.paused ||
      state == AppLifecycleState.detached;

  @override
  void initState() {
    super.initState();
    _appActive = !_isAppBackgrounded(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
    _attachController(widget.controller);
    _mountSpec(preserve: false, runInit: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tickers = TickerMode.valuesOf(context).enabled;
    if (tickers != _tickersEnabled) {
      _tickersEnabled = tickers;
      _configurePoll();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = !_isAppBackgrounded(state);
    if (active != _appActive) {
      _appActive = active;
      _configurePoll();
    }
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
      _initSeq++;
      _inFlightUser = 0;
      _pollInFlight = false;
      _initInFlight = false;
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
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _detachController(widget.controller);
    _pollTimer?.cancel();
    _pollTimer = null;
    _sheetStack.clear();
    if (_pushedSubPages == 0) {
      _userBusy.dispose();
    }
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
    final initAction = targetSpec.initAction;
    final hasInit = initAction != null && initAction.isNotEmpty;
    if (runInit) {
      _initSeq++;
      _initInFlight = false;
      _hasInitialized = false;
      _initializing = hasInit;
    } else if (_initializing && !hasInit) {
      _initSeq++;
      _initInFlight = false;
      _initializing = false;
      _hasInitialized = true;
    }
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
      final shouldInit = (runInit || (!_hasInitialized && !_initInFlight)) && hasInit;
      if (shouldInit) {
        final initSeq = ++_initSeq;
        _initInFlight = true;
        unawaited(_runInitialLoad(initAction, targetSession, initSeq));
      } else if (_initializing && !_initInFlight) {
        _hasInitialized = true;
        setState(() => _initializing = false);
      }
    });
  }

  Future<void> _runInitialLoad(
    String actionId,
    String targetSession,
    int initSeq,
  ) async {
    try {
      await _runRemote(actionId, const {}, isPoll: false, depth: 0);
    } finally {
      if (mounted &&
          widget.sessionId == targetSession &&
          initSeq == _initSeq) {
        _initInFlight = false;
        _hasInitialized = true;
        if (_initializing) {
          setState(() => _initializing = false);
        }
      }
    }
  }

  bool get _pollAllowed => _appActive && (_tickersEnabled || _pushedSubPages > 0);

  void _configurePoll() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!_pollAllowed) return;
    final poll = widget.spec.poll;
    if (poll == null || poll.action.isEmpty) return;
    final ms = poll.intervalMs.clamp(1000, 3600000);
    _pollTimer = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (!mounted ||
          !_pollAllowed ||
          _pollInFlight ||
          _inFlightUser > 0) {
        return;
      }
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
    _configurePoll();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: CustomAppBar(title: Text(title)),
            body: _PluginTargetScope(
              serverId: widget.serverId,
              child: _buildCenteredSliverScrollView(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 24),
                buildSliver: (bottomSpacing) => _ReactiveSliverNode(
                  sessionId: sid,
                  node: page.body,
                  userBusy: _userBusy,
                  dispatch: _dispatch,
                  bottomSpacing: bottomSpacing,
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      _pushedSubPages = math.max(0, _pushedSubPages - 1);
      if (_disposed) {
        if (_pushedSubPages == 0) _userBusy.dispose();
      } else {
        _configurePoll();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep the auto-disposed session store alive across the initial `initAction`
    // loading gate (before any reactive child mounts to watch it) without
    // rebuilding on key mutations.
    ref.watch(pluginStoreProvider(widget.sessionId).select((s) => s.specRev));
    final fadeDuration = context.motion(Durations.short3);
    if (!widget.scrollable) {
      final child = _initializing
          ? const Padding(
              key: ValueKey('plugin_reactive_init_loading'),
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: LoadingRing.medium),
            )
          : KeyedSubtree(
              key: const ValueKey('plugin_reactive_content'),
              child: _ReactiveNode(
                sessionId: widget.sessionId,
                node: widget.spec.root,
                userBusy: _userBusy,
                dispatch: _dispatch,
              ),
            );
      return _PluginTargetScope(
        serverId: widget.serverId,
        child: AnimatedSwitcher(
          duration: fadeDuration,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            alignment: AlignmentDirectional.topStart,
            fit: StackFit.passthrough,
            children: [...previousChildren, ?currentChild],
          ),
          child: child,
        ),
      );
    }
    final padding =
        widget.scrollPadding ?? const EdgeInsets.fromLTRB(13, 12, 13, 24);
    if (widget.headerSlivers.isNotEmpty) {
      // Keep headerSlivers mounted once so cross-fading never duplicates them.
      final scrollView = _buildCenteredSliverScrollView(
        padding: padding,
        physics: _initializing ? null : widget.scrollPhysics,
        headerSlivers: widget.headerSlivers,
        buildSliver: (bottomSpacing) => _initializing
            ? const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: LoadingRing.medium),
              )
            : _ReactiveSliverNode(
                sessionId: widget.sessionId,
                node: widget.spec.root,
                userBusy: _userBusy,
                dispatch: _dispatch,
                bottomSpacing: bottomSpacing,
              ),
      );
      return _PluginTargetScope(
        serverId: widget.serverId,
        child: widget.onRefresh == null
            ? scrollView
            : RefreshIndicator(
                onRefresh: widget.onRefresh!,
                notificationPredicate: _initializing
                    ? (_) => false
                    : defaultScrollNotificationPredicate,
                child: scrollView,
              ),
      );
    }
    final Widget body;
    if (_initializing) {
      body = const KeyedSubtree(
        key: ValueKey('plugin_reactive_init_loading'),
        child: Center(child: LoadingRing.medium),
      );
    } else {
      final scrollView = _buildCenteredSliverScrollView(
        padding: padding,
        physics: widget.scrollPhysics,
        buildSliver: (bottomSpacing) => _ReactiveSliverNode(
          sessionId: widget.sessionId,
          node: widget.spec.root,
          userBusy: _userBusy,
          dispatch: _dispatch,
          bottomSpacing: bottomSpacing,
        ),
      );
      body = KeyedSubtree(
        key: const ValueKey('plugin_reactive_content'),
        child: widget.onRefresh == null
            ? scrollView
            : RefreshIndicator(
                onRefresh: widget.onRefresh!,
                child: scrollView,
              ),
      );
    }
    // Avoid AnimatedSwitcher (Opacity saveLayer) over the whole CustomScrollView.
    return _PluginTargetScope(
      serverId: widget.serverId,
      child: body,
    );
  }
}

Widget _buildCenteredSliverScrollView({
  required EdgeInsetsGeometry padding,
  required Widget Function(double bottomSpacing) buildSliver,
  List<Widget> headerSlivers = const [],
  ScrollPhysics? physics,
}) {
  return LayoutBuilder(
    builder: (context, cons) {
      final resolved = padding.resolve(Directionality.of(context));
      final maxW = cons.maxWidth.isFinite ? cons.maxWidth : kPluginWorkspaceMaxWidth;
      final extraSide = math.max(0.0, (maxW - kPluginWorkspaceMaxWidth) / 2);
      final left = math.max(resolved.left, extraSide);
      final right = math.max(resolved.right, extraSide);
      return CustomScrollView(
        physics: physics,
        slivers: [
          // Keep bottom padding inside the trailing sliver (not outer
          // SliverPadding) so SliverFillRemaining computes exact viewport height
          // without creating a 24px phantom scroll extent.
          SliverPadding(
            padding: EdgeInsets.fromLTRB(left, resolved.top, right, 0),
            sliver: SliverMainAxisGroup(
              slivers: [
                ...headerSlivers,
                buildSliver(resolved.bottom),
              ],
            ),
          ),
        ],
      );
    },
  );
}

double _clampReactiveSpacing(double? raw, {required double fallback}) =>
    raw != null && raw.isFinite ? raw.clamp(0.0, 64.0) : fallback;

Widget _sliverWithBottomGap(Widget sliver, double gap) =>
    gap.isFinite && gap > 0
        ? SliverPadding(padding: EdgeInsets.only(bottom: gap), sliver: sliver)
        : sliver;

/// Sliver-aware dispatcher for top-level scrollable plugin pages.
///
/// Turns `Column`, `Cond`, `ItemList`, and `DataTable` into native slivers so
/// long lists (hundreds of services or processes) virtualize smoothly inside
/// the page's single [CustomScrollView] with no fixed-height nested scroll box.
final class _ReactiveSliverNode extends StatelessWidget {
  final String sessionId;
  final PluginUiNode node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;
  final double bottomSpacing;
  final bool isTrailing;

  const _ReactiveSliverNode({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
    this.bottomSpacing = 0,
    this.isTrailing = true,
  });

  @override
  Widget build(BuildContext context) => switch (node) {
    PluginUiColumn(:final spacing, :final children) => children.isEmpty
        ? const SliverToBoxAdapter(child: SizedBox.shrink())
        : _BoundSliverSequence(
            sessionId: sessionId,
            nodes: children,
            gap: _clampReactiveSpacing(spacing, fallback: 10),
            userBusy: userBusy,
            dispatch: dispatch,
            bottomSpacing: bottomSpacing,
            isTrailing: isTrailing,
          ),
    PluginUiCond() => _BoundSliverSequence(
      sessionId: sessionId,
      nodes: [node],
      gap: 10,
      userBusy: userBusy,
      dispatch: dispatch,
      bottomSpacing: bottomSpacing,
      isTrailing: isTrailing,
    ),
    PluginUiItemList() => _BoundItemList(
      sessionId: sessionId,
      node: node as PluginUiItemList,
      userBusy: userBusy,
      dispatch: dispatch,
      asSliver: true,
      bottomSpacing: bottomSpacing,
      isTrailing: isTrailing,
    ),
    PluginUiDataTable() => _BoundDataTable(
      sessionId: sessionId,
      node: node as PluginUiDataTable,
      dispatch: dispatch,
      asSliver: true,
      bottomSpacing: bottomSpacing,
    ),
    PluginUiEmpty() => _BoundEmpty(
      sessionId: sessionId,
      node: node as PluginUiEmpty,
      userBusy: userBusy,
      dispatch: dispatch,
      asSliver: true,
      fillRemaining: isTrailing,
      bottomSpacing: bottomSpacing,
    ),
    PluginUiHidden() => const SliverToBoxAdapter(child: SizedBox.shrink()),
    _ => _sliverWithBottomGap(
      SliverToBoxAdapter(
        child: _ReactiveNode(
          sessionId: sessionId,
          node: node,
          userBusy: userBusy,
          dispatch: dispatch,
        ),
      ),
      bottomSpacing,
    ),
  };
}

/// Dynamically flattens `Cond`/`Hidden`/empty-`ItemList` siblings so `isTrailing`
/// accurately tracks the last *visible* sliver at runtime (allowing centered
/// `SliverFillRemaining` empty placeholders inside multi-tab/multi-cond pages).
final class _BoundSliverSequence extends ConsumerWidget {
  final String sessionId;
  final List<PluginUiNode> nodes;
  final double gap;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;
  final double bottomSpacing;
  final bool isTrailing;

  const _BoundSliverSequence({
    required this.sessionId,
    required this.nodes,
    required this.gap,
    required this.userBusy,
    required this.dispatch,
    required this.bottomSpacing,
    required this.isTrailing,
  });

  static bool _matchesCond(PluginUiCond n, Object? val) => n.hasEquals
      ? val == n.equals
      : (n.truthy != null
            ? _isTruthyValue(val) == n.truthy
            : _isTruthyValue(val));

  static bool _hasRowMaps(Object? raw) {
    if (raw is! List<Object?>) return false;
    for (final e in raw) {
      if (e is Map<String, Object?>) return true;
    }
    return false;
  }

  List<PluginUiNode> _flattenVisible(WidgetRef ref, List<PluginUiNode> input) {
    final out = <PluginUiNode>[];
    for (final n in input) {
      if (n is PluginUiHidden) continue;
      if (n is PluginUiCond) {
        final matches = ref.watch(
          pluginValueProvider(
            (sessionId, n.key),
          ).select((slot) => _matchesCond(n, slot.value)),
        );
        final branch = matches ? n.then : n.otherwise;
        if (branch.isEmpty) continue;
        out.addAll(_flattenVisible(ref, branch));
        continue;
      }
      if (n is PluginUiItemList &&
          (n.emptyText == null || n.emptyText!.isEmpty)) {
        final hasRows = ref.watch(
          pluginValueProvider(
            (sessionId, n.itemsKey),
          ).select((slot) => _hasRowMaps(slot.value)),
        );
        if (!hasRows) continue;
      }
      out.add(n);
    }
    return out;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = _flattenVisible(ref, nodes);
    if (visible.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    if (visible.length == 1) {
      return _ReactiveSliverNode(
        sessionId: sessionId,
        node: visible.first,
        userBusy: userBusy,
        dispatch: dispatch,
        bottomSpacing: bottomSpacing,
        isTrailing: isTrailing,
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        for (var i = 0; i < visible.length; i++)
          _ReactiveSliverNode(
            sessionId: sessionId,
            node: visible[i],
            userBusy: userBusy,
            dispatch: dispatch,
            bottomSpacing: i == visible.length - 1 ? bottomSpacing : gap,
            isTrailing: isTrailing && i == visible.length - 1,
          ),
      ],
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

/// Signals that descendant form controls (`Input`, `InputDropdown`) already sit
/// inside a [CardX] so they use `noWrap: true` instead of nesting a
/// second `CardX`.
final class _PluginCardScope extends InheritedWidget {
  const _PluginCardScope({required super.child});

  static bool isInsideCard(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PluginCardScope>() != null;

  @override
  bool updateShouldNotify(_PluginCardScope oldWidget) => false;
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
      spacing: _clampReactiveSpacing(spacing, fallback: 10),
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
              spacing: _clampReactiveSpacing(spacing, fallback: 8),
              runSpacing: _clampReactiveSpacing(spacing, fallback: 8),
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
              spacing: _clampReactiveSpacing(spacing, fallback: 8),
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
                      (c is PluginUiButton ||
                          c is PluginUiBadge ||
                          c is PluginUiSort))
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
          final gap = _clampReactiveSpacing(spacing, fallback: 8);
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 360.0;
          final hasFormControls = children.any(
            (c) => c is PluginUiInput || c is PluginUiSelect,
          );
          final cols = hasFormControls && maxW < 420
              ? 1
              : columns.clamp(1, 6);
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
        radius: kSurfaceCardRadius,
        child: _PluginCardScope(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (title != null && title.isNotEmpty)
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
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
      ),
    PluginUiSettingsGroup(:final title, :final children) => () {
      final hairline = Hairline.color(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: title != null && title.isNotEmpty ? 6 : 0,
        children: [
          if (title != null && title.isNotEmpty)
            SectionHeader(label: title),
          CardX(
            radius: kSurfaceCardRadius,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: Hairline.thickness,
                      thickness: Hairline.thickness,
                      color: hairline,
                    ),
                  _ReactiveNode(
                    sessionId: sessionId,
                    node: children[i],
                    userBusy: userBusy,
                    dispatch: dispatch,
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }(),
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
    PluginUiTable(:final columns, :final rows) => columns.isEmpty
        ? const SizedBox.shrink()
        : CardX(
            radius: kSurfaceCardRadius,
            child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 34,
          dataRowMinHeight: 36,
          dataRowMaxHeight: 46,
          horizontalMargin: 15,
          columnSpacing: 18,
          dividerThickness: 0.7,
          columns: [
            for (final col in columns)
              DataColumn(
                label: Text(
                  col.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ),
          ],
          rows: [
            for (final row in rows)
              DataRow(
                cells: [
                  for (var i = 0; i < columns.length; i++)
                    DataCell(
                      Text(
                        i < row.length ? row[i] : '',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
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
    final PluginUiSort n => _BoundSort(
      sessionId: sessionId,
      node: n,
      dispatch: dispatch,
    ),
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
    final PluginUiEmpty n => _BoundEmpty(
      sessionId: sessionId,
      node: n,
      userBusy: userBusy,
      dispatch: dispatch,
    ),
  };
}

final class _BoundEmpty extends ConsumerWidget {
  final String sessionId;
  final PluginUiEmpty node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;
  final bool asSliver;
  final bool fillRemaining;
  final double bottomSpacing;

  const _BoundEmpty({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
    this.asSliver = false,
    this.fillRemaining = false,
    this.bottomSpacing = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rawSub = node.subtitleKey != null
        ? (ref.watch(pluginValueProvider((sessionId, node.subtitleKey!))).value
                  ?.toString() ??
              node.subtitle)
        : node.subtitle;
    final sub = rawSub != null && rawSub.trim().isNotEmpty
        ? rawSub.trim()
        : null;
    final hasAction =
        node.action != null &&
        node.actionLabel != null &&
        node.actionLabel!.isNotEmpty;
    final isRemoteAction = node.action is PluginUiActionRemote;
    final actionWidget = !hasAction
        ? null
        : isRemoteAction
        ? userBusy.listenVal(
            (busy) => FilledButton.tonal(
              onPressed: busy ? null : () => unawaited(dispatch(node.action!)),
              child: Text(node.actionLabel!),
            ),
          )
        : FilledButton.tonal(
            onPressed: () => unawaited(dispatch(node.action!)),
            child: Text(node.actionLabel!),
          );
    final padBottom = fillRemaining && bottomSpacing.isFinite && bottomSpacing > 0
        ? 32.0 + bottomSpacing
        : 32.0;
    final mark = Padding(
      padding: EdgeInsets.fromLTRB(16, 32, 16, padBottom),
      child: EmptyMark(
        icon: resolvePluginUiIcon(node.icon ?? 'extension'),
        title: sub != null ? node.title : null,
        label: sub ?? node.title,
        action: actionWidget,
      ),
    );
    if (!asSliver) return mark;
    if (fillRemaining) {
      return SliverFillRemaining(hasScrollBody: false, child: mark);
    }
    return _sliverWithBottomGap(SliverToBoxAdapter(child: mark), bottomSpacing);
  }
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
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(node.label, style: UIs.text12Grey),
          Expanded(
            child: Text(
              val,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFamily: node.monospace ? 'monospace' : null,
                color: Theme.of(context).colorScheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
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
    return StatTile(
      label: node.label,
      value: val,
      subtitle: delta,
      valueColor: resolvePluginUiAccent(context, node.tone),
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
    return Align(
      alignment: Alignment.centerLeft,
      widthFactor: 1.0,
      child: StatusChip(
        text: text,
        icon: node.icon == null ? null : resolvePluginUiIcon(node.icon!),
        color: resolvePluginUiAccent(context, node.tone),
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
    return LogBox(
      text: lines.join('\n'),
      maxHeight: 220,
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
    final inCard = _PluginCardScope.isInsideCard(context);
    final input = Input(
      controller: _ctrl,
      node: _focus,
      label: widget.node.label,
      hint: widget.node.placeholder,
      obscureText: widget.node.obscure,
      noWrap: inCard,
      onChanged: (v) => ref
          .read(pluginStoreProvider(widget.sessionId).notifier)
          .setLocal(_key, v),
    );
    if (!inCard) return input;
    return _RecessedFieldFrame(child: input);
  }
}

final class _RecessedFieldFrame extends StatelessWidget {
  final Widget child;

  const _RecessedFieldFrame({required this.child});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.25),
          width: 0.8,
        ),
      ),
      child: child,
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
      _debounce?.cancel();
      _debounce = null;
      final nextText = _readStoreText();
      if (_ctrl.text != nextText) {
        _ctrl.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    }
  }

  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _handleSearchChanged(String v) {
    _debounce?.cancel();
    if (v.isEmpty) {
      ref
          .read(pluginStoreProvider(widget.sessionId).notifier)
          .setLocal(widget.node.bind, v);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 50), () {
      if (!mounted) return;
      ref
          .read(pluginStoreProvider(widget.sessionId).notifier)
          .setLocal(widget.node.bind, v);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PluginKeySlot>(
      pluginKeyProvider((widget.sessionId, widget.node.bind)),
      (_, next) {
        final nextText = next.value?.toString() ?? '';
        if (!_focus.hasFocus && _ctrl.text != nextText) {
          _debounce?.cancel();
          _debounce = null;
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
      onChanged: _handleSearchChanged,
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
    final inCard = _PluginCardScope.isInsideCard(context);
    final dropdown = InputDropdown<String>(
      label: node.label ?? node.id,
      value: current.value,
      items: [for (final o in unique) o.value],
      itemText: (v) => labelByValue[v] ?? v,
      noWrap: inCard,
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
    if (!inCard) return dropdown;
    return _RecessedFieldFrame(child: dropdown);
  }
}

final class _BoundSort extends ConsumerWidget {
  final String sessionId;
  final PluginUiSort node;
  final _ActionDispatcher dispatch;

  const _BoundSort({
    required this.sessionId,
    required this.node,
    required this.dispatch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unique = dedupePluginUiSortOptions(node.options);
    if (unique.isEmpty) return const SizedBox.shrink();
    final key = node.bind ?? node.id;
    final rawField = ref
        .watch(pluginKeyProvider((sessionId, key)))
        .value
        ?.toString();
    final current = unique.firstWhere(
      (o) => o.value == rawField,
      orElse: () => unique.firstWhere(
        (o) => o.value == node.value,
        orElse: () => unique.first,
      ),
    );
    final descKey = node.descBind;
    final rawDesc = descKey != null
        ? ref.watch(pluginKeyProvider((sessionId, descKey))).value
        : null;
    final descending = rawDesc is bool ? rawDesc : node.descending;
    return SortMenuButton<String>(
      value: current.value,
      descending: descending,
      showDirection: descKey != null,
      options: [
        for (final o in unique)
          SortMenuOption<String>(
            value: o.value,
            label: o.label,
            icon: o.icon != null ? resolvePluginUiIcon(o.icon!) : null,
            defaultDescending: o.defaultDesc,
          ),
      ],
      onChanged: (nextField, nextDesc) {
        if (!context.mounted) return;
        final store = ref.read(pluginStoreProvider(sessionId).notifier);
        if (descKey != null) {
          store.applyPatch({key: nextField, descKey: nextDesc});
        } else {
          store.setLocal(key, nextField);
        }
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
    if (!node.multi) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1.0,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedTabs<String?>(
            selected: currentSingle,
            segments: [
              for (final o in unique)
                SegmentedTab<String?>(value: o.value, label: o.label),
            ],
            onSelected: (next) {
              if (next == null || next == currentSingle) return;
              ref
                  .read(pluginStoreProvider(sessionId).notifier)
                  .setLocal(key, next);
              if (node.action case final act?) {
                unawaited(dispatch(act));
              }
            },
          ),
        ),
      );
    }
    return ChoiceWidget<String>(
      multi: true,
      clearable: true,
      items: items,
      selected: selected,
      display: (v) => labelByValue[v] ?? v,
      onChanged: (next) {
        ref.read(pluginStoreProvider(sessionId).notifier).setLocal(key, next);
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
    final matches = ref.watch(
      pluginValueProvider((sessionId, node.key)).select(
        (slot) => _BoundSliverSequence._matchesCond(node, slot.value),
      ),
    );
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
  final bool asSliver;
  final double bottomSpacing;

  const _BoundDataTable({
    required this.sessionId,
    required this.node,
    required this.dispatch,
    this.asSliver = false,
    this.bottomSpacing = 0,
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

    List<PluginUiDataColumn> resolveCols(double maxWidth) {
      final narrow = maxWidth < _narrowBreakpoint;
      var cols = narrow
          ? [
              for (final c in node.columns)
                if (!c.hideOnNarrow) c,
            ]
          : node.columns;
      if (cols.isEmpty && node.columns.isNotEmpty) {
        cols = [node.columns.first];
      }
      return cols;
    }

    Widget buildHeader(
      BuildContext ctx,
      List<PluginUiDataColumn> cols,
      Color hairline,
    ) => Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(width: 0.7, color: hairline)),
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
    );

    Widget buildRow(
      BuildContext ctx,
      int index,
      List<PluginUiDataColumn> cols,
      ColorScheme scheme,
      Color hairline, {
      BorderRadius? borderRadius,
    }) {
      final raw = rows[index];
      final map = raw is Map<String, Object?>
          ? raw
          : <String, Object?>{'value': raw};
      return Material(
        key: ValueKey(rowKeys[index]),
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: node.rowAction == null
              ? null
              : () => unawaited(dispatch(node.rowAction!, row: map)),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: BoxDecoration(
              border: index == rows.length - 1
                  ? null
                  : Border(bottom: BorderSide(width: 0.6, color: hairline)),
            ),
            child: Row(
              spacing: 8,
              children: [
                for (final col in cols)
                  Expanded(
                    flex: col.flex,
                    child: _buildDataCell(ctx, col, map[col.key], scheme),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (asSliver) {
      return _sliverWithBottomGap(
        SliverLayoutBuilder(
          builder: (ctx, constraints) {
            final cols = resolveCols(constraints.crossAxisExtent);
            final hairline = Hairline.color(ctx);
            final innerR = kSurfaceCardRadius.bottomLeft;
            return SliverCard(
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(child: buildHeader(ctx, cols, hairline)),
                  if (rows.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: Text(
                            node.emptyText ?? libL10n.empty,
                            style: UIs.text13Grey,
                          ),
                        ),
                      ),
                    )
                  else
                    SliverFixedExtentList.builder(
                      itemCount: rows.length,
                      itemExtent: rowHeight,
                      itemBuilder: (itemCtx, index) => buildRow(
                        itemCtx,
                        index,
                        cols,
                        Theme.of(itemCtx).colorScheme,
                        Hairline.color(itemCtx),
                        borderRadius: index == rows.length - 1
                            ? BorderRadius.vertical(bottom: innerR)
                            : null,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        bottomSpacing,
      );
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        final cols = resolveCols(constraints.maxWidth);
        final listHeight = rows.isEmpty
            ? 0.0
            : math.min(rows.length * rowHeight, _maxViewportHeight);
        final hairline = Hairline.color(ctx);
        return CardX(
          radius: kSurfaceCardRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              buildHeader(ctx, cols, hairline),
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
                    primary: false,
                    padding: EdgeInsets.zero,
                    itemCount: rows.length,
                    itemExtent: rowHeight,
                    itemBuilder: (itemCtx, index) => buildRow(
                      itemCtx,
                      index,
                      cols,
                      Theme.of(itemCtx).colorScheme,
                      Hairline.color(itemCtx),
                    ),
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
            col.label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
              color: active
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outline,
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
    final padded = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: label,
    );
    if (!canSort) return padded;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        final notifier = ref.read(pluginStoreProvider(sessionId).notifier);
        if (active && node.sortDescBind != null) {
          notifier.toggleLocal(node.sortDescBind!);
        } else if (node.sortDescBind != null) {
          notifier.applyPatch({
            node.sortKeyBind!: col.key,
            node.sortDescBind!: col.numeric,
          });
        } else {
          notifier.setLocal(node.sortKeyBind!, col.key);
        }
      },
      child: padded,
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
          Expanded(child: MiniProgressBar(value: ratio, height: 6)),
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
        child: StatusChip(
          text: text,
          color: resolvePluginUiAccent(context, _inferBadgeTone(text)),
          monospace: col.monospace || col.numeric,
          compact: true,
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
        fontFeatures: const [FontFeature.tabularFigures()],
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
    return SectionHeader(
      label: node.label,
      meta: count?.toString(),
    );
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
    return NoticeBanner(
      icon: node.icon == null ? null : resolvePluginUiIcon(node.icon!),
      label: node.label,
      title: title,
      trailing: trailing,
      monospace: node.monospace,
      accent: resolvePluginUiAccent(context, node.tone ?? PluginUiTone.primary),
      onTap: node.action == null
          ? null
          : () => unawaited(dispatch(node.action!)),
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
      radius: kSurfaceCardRadius,
      child: ExpandTile(
        leading: node.icon != null
            ? Icon(
                resolvePluginUiIcon(node.icon!),
                size: 18,
                color: UIs.textGrey.color,
              )
            : null,
        title: Text(
          node.title,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle != null && subtitle.isNotEmpty
            ? Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: UIs.text12Grey,
              )
            : null,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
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

/// Infers subtle semantic chip tone from common status strings emitted by
/// plugins (matching `ReadoutVerdict` / `ServerDetailPage` visual rhythm).
PluginUiTone? _inferBadgeTone(String text) {
  final lower = text.trim().toLowerCase();
  if (lower.isEmpty) return null;
  if (lower.contains('fail') ||
      lower.contains('error') ||
      lower.contains('crit') ||
      lower.startsWith('deny') ||
      lower.startsWith('reject')) {
    return PluginUiTone.danger;
  }
  if (lower.contains('warn') ||
      lower.contains('degrad') ||
      lower.startsWith('limit') ||
      lower.contains('pending')) {
    return PluginUiTone.warning;
  }
  if (lower == 'running' ||
      lower == 'active' ||
      lower == 'enabled' ||
      lower == 'ok' ||
      lower == 'healthy' ||
      lower == 'completed' ||
      lower.startsWith('smart ok') ||
      lower.startsWith('allow') ||
      lower.startsWith('passed')) {
    return PluginUiTone.success;
  }
  return null;
}

final class _BoundItemList extends ConsumerWidget {
  final String sessionId;
  final PluginUiItemList node;
  final ValueListenable<bool> userBusy;
  final _ActionDispatcher dispatch;
  final bool asSliver;
  final double bottomSpacing;
  final bool isTrailing;

  const _BoundItemList({
    required this.sessionId,
    required this.node,
    required this.userBusy,
    required this.dispatch,
    this.asSliver = false,
    this.bottomSpacing = 0,
    this.isTrailing = false,
  });

  static final _normalizedRowsCache =
      Expando<
        Map<String, (List<Map<String, Object?>>, List<String>)>
      >('pluginItemListNormalized');

  static (List<Map<String, Object?>>, List<String>) _resolveRowsAndKeys(
    Object? raw,
    String itemKey,
  ) {
    if (raw is! List<Object?>) {
      return const (<Map<String, Object?>>[], <String>[]);
    }
    final perKey = _normalizedRowsCache[raw] ??= {};
    return perKey.putIfAbsent(itemKey, () {
      final rows = <Map<String, Object?>>[];
      for (final item in raw) {
        if (item is Map<String, Object?>) rows.add(item);
      }
      if (rows.isEmpty) {
        return const (<Map<String, Object?>>[], <String>[]);
      }
      return (rows, _uniqueRowKeys(rows, itemKey));
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raw = ref.watch(pluginValueProvider((sessionId, node.itemsKey))).value;
    final (rows, rowKeys) = _resolveRowsAndKeys(raw, node.itemKey);
    if (rows.isEmpty) {
      if (node.emptyText == null || node.emptyText!.isEmpty) {
        return asSliver
            ? const SliverToBoxAdapter(child: SizedBox.shrink())
            : const SizedBox.shrink();
      }
      final padBottom =
          asSliver && isTrailing && bottomSpacing.isFinite && bottomSpacing > 0
          ? 32.0 + bottomSpacing
          : 32.0;
      final emptyMark = Padding(
        padding: EdgeInsets.fromLTRB(16, 32, 16, padBottom),
        child: EmptyMark(
          icon: resolvePluginUiIcon(node.emptyIcon ?? 'alarm_off'),
          label: node.emptyText!,
        ),
      );
      if (!asSliver) return emptyMark;
      if (isTrailing) {
        return SliverFillRemaining(hasScrollBody: false, child: emptyMark);
      }
      return _sliverWithBottomGap(
        SliverToBoxAdapter(child: emptyMark),
        bottomSpacing,
      );
    }

    final hairline = Hairline.color(context);
    final bottomDivider = BoxDecoration(
      border: Border(
        bottom: BorderSide(color: hairline, width: Hairline.thickness),
      ),
    );

    if (asSliver) {
      final innerR = kSurfaceCardRadius.topLeft;
      return _sliverWithBottomGap(
        SliverLayoutBuilder(
          builder: (_, cons) {
            final rowMaxW = cons.crossAxisExtent.isFinite
                ? cons.crossAxisExtent
                : 360.0;
            final wide = rowMaxW >= 680;
            return SliverCard(
              sliver: SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (itemCtx, i) {
                  final BorderRadius? radius;
                  if (rows.length == 1) {
                    radius = kSurfaceCardRadius;
                  } else if (i == 0) {
                    radius = BorderRadius.vertical(top: innerR);
                  } else if (i == rows.length - 1) {
                    radius = BorderRadius.vertical(bottom: innerR);
                  } else {
                    radius = null;
                  }
                  return _buildRowTile(
                    itemCtx,
                    rows[i],
                    rowKey: rowKeys[i],
                    wide: wide,
                    rowMaxWidth: rowMaxW,
                    borderRadius: radius,
                    bottomDecoration: i < rows.length - 1 ? bottomDivider : null,
                  );
                },
              ),
            );
          },
        ),
        bottomSpacing,
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final rowMaxW = cons.maxWidth.isFinite ? cons.maxWidth : 360.0;
        final wide = rowMaxW >= 680;
        return CardX(
          radius: kSurfaceCardRadius,
          child: rows.length > 50
              // Bounded fallback only when embedded inside a non-sliver container.
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 560),
                  child: ListView.builder(
                    primary: false,
                    padding: EdgeInsets.zero,
                    itemCount: rows.length,
                    itemBuilder: (itemCtx, i) => _buildRowTile(
                      itemCtx,
                      rows[i],
                      rowKey: rowKeys[i],
                      wide: wide,
                      rowMaxWidth: rowMaxW,
                      bottomDecoration: i < rows.length - 1
                          ? bottomDivider
                          : null,
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      _buildRowTile(
                        context,
                        rows[i],
                        rowKey: rowKeys[i],
                        wide: wide,
                        rowMaxWidth: rowMaxW,
                        bottomDecoration: i < rows.length - 1
                            ? bottomDivider
                            : null,
                      ),
                  ],
                ),
        );
      },
    );
  }

  static List<String> _uniqueRowKeys(
    List<Map<String, Object?>> rows,
    String itemKey,
  ) {
    final counts = <String, int>{};
    final out = List<String>.filled(rows.length, '');
    for (var i = 0; i < rows.length; i++) {
      final base = rows[i][itemKey]?.toString() ?? '$i';
      final n = counts[base] ?? 0;
      counts[base] = n + 1;
      out[i] = n == 0 ? base : '$base#$n';
    }
    return out;
  }

  Widget _buildRowTile(
    BuildContext context,
    Map<String, Object?> row, {
    required String rowKey,
    required bool wide,
    required double rowMaxWidth,
    BorderRadius? borderRadius,
    Decoration? bottomDecoration,
  }) {
    final content = wide
        ? _buildWideRow(context, row, rowMaxWidth: rowMaxWidth)
        : _buildNarrowRow(context, row, rowMaxWidth: rowMaxWidth);
    Widget tile = node.rowAction == null
        ? content
        : Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: borderRadius,
              onTap: () {
                if (userBusy.value) return;
                unawaited(dispatch(node.rowAction!, row: row));
              },
              child: content,
            ),
          );
    if (bottomDecoration != null) {
      tile = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: bottomDecoration,
        child: tile,
      );
    }
    return KeyedSubtree(key: ValueKey<String>(rowKey), child: tile);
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
    required double rowMaxWidth,
  }) {
    final enabled = _isEnabled(row);
    final title = _str(row, node.titleField);
    final subtitle = _str(row, node.subtitleField);
    final badge = _str(row, node.badgeField);
    final tag = _str(row, node.tagField);
    final meta = _str(row, node.metaField);
    final showBadge = badge.isNotEmpty && badge != title;
    final hasSwitch = node.enabledField != null && node.toggleAction != null;
    final showChevron =
        node.rowAction != null && !hasSwitch && node.menuActions.isEmpty;
    final chipMax = math.max(64.0, math.min(150.0, rowMaxWidth * 0.18));
    final metaMax = math.max(72.0, math.min(160.0, rowMaxWidth * 0.22));
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 9, 12, 9),
      child: Row(
        children: [
          if (hasSwitch) ...[
            _buildSwitch(row, enabled: enabled),
            const SizedBox(width: 10),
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
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: enabled ? null : UIs.textGrey.color,
                        ),
                      ),
                    ),
                    if (showBadge) ...[
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: chipMax),
                        child: _buildExprChip(context, badge, enabled),
                      ),
                    ],
                    if (tag.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: chipMax),
                        child: _buildTag(context, tag),
                      ),
                    ],
                  ],
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2.5),
                  _buildSubtitle(context, subtitle, enabled),
                ],
              ],
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: metaMax),
              child: Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 11.5,
                  color: muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (node.menuActions.isNotEmpty) ...[
            const SizedBox(width: 6),
            _buildMenu(row),
          ] else if (showChevron) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: muted.withValues(alpha: 0.7),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNarrowRow(
    BuildContext context,
    Map<String, Object?> row, {
    required double rowMaxWidth,
  }) {
    final enabled = _isEnabled(row);
    final title = _str(row, node.titleField);
    final subtitle = _str(row, node.subtitleField);
    final badge = _str(row, node.badgeField);
    final tag = _str(row, node.tagField);
    final meta = _str(row, node.metaField);
    final showBadge = badge.isNotEmpty && badge != title;
    final hasSwitch = node.enabledField != null && node.toggleAction != null;
    final hasChips = showBadge || tag.isNotEmpty;
    final hasFooter = hasChips || meta.isNotEmpty;
    final hasMenu = node.menuActions.isNotEmpty;
    final showChevron = node.rowAction != null && !hasSwitch && !hasMenu;
    // `_buildMenu` adds 10px touch padding around its 17px icon, so outer end
    // inset is 5px + 10px = 15px visual inset; lower rows add the same 10px
    // trailing inset to stay aligned with the icon above and the 15px left edge.
    final trailingInset = hasMenu ? 10.0 : 0.0;
    final innerW = math.max(0.0, rowMaxWidth - 30.0);
    final metaMax = math.max(0.0, math.min(185.0, innerW * 0.50));
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        15,
        hasSwitch || hasMenu ? 6 : 12,
        hasMenu ? 5 : 15,
        12,
      ),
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
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: enabled ? null : UIs.textGrey.color,
                  ),
                ),
              ),
              if (hasSwitch) ...[
                const SizedBox(width: 8),
                _buildSwitch(row, enabled: enabled),
              ],
              if (hasMenu) ...[
                const SizedBox(width: 2),
                _buildMenu(row),
              ] else if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: muted.withValues(alpha: 0.7),
                ),
              ],
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Padding(
              padding: EdgeInsetsDirectional.only(end: trailingInset),
              child: _buildSubtitle(context, subtitle, enabled),
            ),
          ],
          if (hasFooter) ...[
            const SizedBox(height: 6),
            Padding(
              padding: EdgeInsetsDirectional.only(end: trailingInset),
              child: !hasChips
                  ? Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (showBadge)
                                _buildExprChip(context, badge, enabled),
                              if (tag.isNotEmpty) _buildTag(context, tag),
                            ],
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: metaMax),
                            child: Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSwitch(Map<String, Object?> row, {required bool enabled}) {
    return userBusy.listenVal(
      (busy) => SwitchX(
        value: enabled,
        onChanged: busy
            ? null
            : (next) {
                final act = node.toggleAction;
                if (act == null) return;
                unawaited(dispatch(act, row: {...row, '__value': next}));
              },
      ),
    );
  }

  Widget _buildMenu(Map<String, Object?> row) {
    return Semantics(
      button: true,
      label: libL10n.more,
      child: userBusy.listenVal(
        (busy) => ContextMenuButton(
          enabled: !busy,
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
            padding: EdgeInsets.all(10),
            child: Icon(Icons.more_horiz, size: 17),
          ),
        ),
      ),
    );
  }

  Widget _buildSubtitle(BuildContext context, String text, bool enabled) {
    final scheme = Theme.of(context).colorScheme;
    final color = enabled
        ? scheme.onSurfaceVariant.withValues(alpha: 0.85)
        : UIs.textGrey.color;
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
                fontSize: 11.5,
                color: UIs.textGrey.color,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: node.subtitleMonospace ? 'monospace' : null,
              fontSize: 11.5,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExprChip(BuildContext context, String text, bool enabled) {
    return StatusChip(
      text: text,
      color: enabled
          ? resolvePluginUiAccent(context, _inferBadgeTone(text))
          : null,
      monospace: true,
      compact: true,
    );
  }

  Widget _buildTag(BuildContext context, String text) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(
          color: Theme.of(
            context,
          ).colorScheme.outlineVariant.withValues(alpha: 0.35),
          width: 0.7,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: UIs.text11Grey.copyWith(
          fontSize: 10.5,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
