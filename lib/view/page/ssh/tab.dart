import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/feature.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/app/terminal_shell.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/provider/workspace.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/terminal/session_manager.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/terminal_title.dart';
import 'package:server_box/view/agent/screen.dart';
import 'package:server_box/view/page/server/edit/edit.dart';
import 'package:server_box/view/page/setting/app_page.dart';
import 'package:server_box/view/page/ssh/page/page.dart';
import 'package:server_box/view/page/ssh/present_server.dart';
import 'package:server_box/view/page/ssh/widget/session_dock_scope.dart';
import 'package:server_box/view/page/ssh/widget/terminal_header.dart';
import 'package:server_box/view/page/ssh/widget/terminal_status_dot.dart';
import 'package:server_box/view/page/ssh/widget/terminal_title_format_sheet.dart';
import 'package:server_box/view/widget/dist_icon.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/marked_title.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/rootfs_install.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/server_picker_sort.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

part 'tab_add.dart';

ServerPickerSortPref get _sshSortPref => ServerPickerSortPref(
  sortBy: Stores.setting.sshPageSortBy,
  sortAsc: Stores.setting.sshPageSortAsc,
);

/// Every open terminal, one tab each, plus a launchpad at the head of the strip.
class SSHTabPage extends ConsumerStatefulWidget {
  const SSHTabPage({super.key});

  @override
  ConsumerState<SSHTabPage> createState() => _SSHTabPageState();
}

/// A [ValueNotifier] that ignores late writes once closed and disposes as soon
/// as the last listener (such as an exiting bottom sheet) detaches.
final class _SafeValueNotifier<T> extends ValueNotifier<T> {
  _SafeValueNotifier(super.value);

  bool _closed = false;
  bool _disposed = false;

  void updateIfOpen(T next) {
    if (!_closed) value = next;
  }

  void closeWhenIdle() {
    _closed = true;
    if (!_disposed && !hasListeners) {
      _disposed = true;
      dispose();
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (_closed && !_disposed && !hasListeners) {
      _disposed = true;
      dispose();
    }
  }
}

/// What a terminal tab is, beyond the name, focus and visibility that
/// [SessionTabsController] already keeps for it.
///
/// The page is built once and held rather than rebuilt from this record: a
/// terminal's state lives in its element, and handing `PageView` a fresh
/// widget every frame would be leaning on `GlobalKey` to put it back.
class _SshSession {
  const _SshSession({
    required this.page,
    required this.pageKey,
    required this.session,
    required this.lifecycle,
  });

  final SSHPage page;
  final GlobalKey<SSHPageState> pageKey;

  /// The page's terminal session, once the page has been built: a tab is
  /// built when first visited.
  final _SafeValueNotifier<TerminalSession?> session;

  /// Latest live lifecycle status and handoff readiness reported by [page].
  final _SafeValueNotifier<TermSessionLifecycle> lifecycle;

  void disposeNotifiers() {
    session.closeWhenIdle();
    lifecycle.closeWhenIdle();
  }

  /// The page's own first: [session] is filled in after the first frame.
  TerminalSession? get held => pageKey.currentState?.session ?? session.value;

  TerminalSource get source => page.args.source;

  Spi? get spi => page.args.spi;

  /// Whether this tab is currently live (connecting, recovering, or connected).
  bool get isLive => lifecycle.value.status != TermSessionStatus.disconnected;

  /// Whether this tab's initial shell is bound, startup input has finished, and
  /// the session can be safely handed off to a workspace.
  bool get isReadyForHandOff =>
      pageKey.currentState?.isReadyForHandOff ?? false;

  /// Short transport/mode badge for headers, rail rows, and session cards.
  String get protocolLabel =>
      resolveTerminalProtocolLabel(session: held, source: source, spi: spi);

  /// Local shell executable path used as a fallback `{bin}` value for local
  /// non-rootfs terminals when no foreground command is reported.
  String? get fallbackShellPath =>
      resolveTerminalFallbackShellPath(source, session: held);

  /// Configured SSH username fallback for `~` shortening before the session
  /// reports a connected SSH user.
  String? get fallbackUser => resolveTerminalFallbackUser(spi);

  /// Live signals used for formatting the AppBar title and preview sheet.
  TerminalTitleSignals get titleSignals => resolveTerminalTitleSignals(
    held,
    fallbackUser: fallbackUser,
    fallbackShellPath: fallbackShellPath,
  );

  /// Accent color for [protocolLabel], or null for neutral chip styling.
  Color? protocolColor(ColorScheme scheme) =>
      _protocolColor(protocolLabel, scheme);

  String get _localShellPath => switch (held?.backend) {
    final LocalShellBackend local when !local.inRootfs => local.activeShellPath,
    _ => LocalShellBackend.shellPath,
  };

  /// Address or local shell path shown when no program status headline is set.
  String? get addressLabel => switch (source) {
    ServerSource(:final spi) => SpiRouteQuery.displayAddrOf(spi),
    LocalSource(rootfs: true, :final profileId) => () {
      final profile = profileId == null
          ? Rootfs.selected
          : Rootfs.profiles.firstWhereOrNull((e) => e.id == profileId);
      final name = profile?.distro.label ?? Rootfs.nextDistro.label;
      return '$name · rootfs';
    }(),
    LocalSource() => _localShellPath,
    ConsoleSource() => null,
  };

  /// Compact address label for narrow sidebar rows and phone cards.
  String? get shortAddressLabel => switch (source) {
    ServerSource(:final spi) => _shortServerAddr(spi),
    LocalSource(rootfs: false) => _shortShellLabel(_localShellPath),
    _ => addressLabel,
  };

  /// Whether this session's address is a remote server host/IP that should stay
  /// hidden at rest and reveal only on hover.
  bool get isAddressPrivate =>
      source is ServerSource &&
      !(spi != null && SpiRouteQuery.isLocalServer(spi!));

  /// Non-private detail text for sheets: program status, local shell, or Linux
  /// rootfs, omitting remote server IPs.
  String? get publicDetail {
    final headline = held?.status.headline;
    if (headline != null) return headline.describe();
    return isAddressPrivate ? null : addressLabel;
  }

  /// Live program status headline when reported, otherwise [addressLabel] (or
  /// [shortAddressLabel] when [compact] is true).
  ///
  /// [isPrivate] is true only for remote server addresses without an active
  /// status headline so callers can hide them at rest and reveal them on hover.
  ({String text, Color? color, bool mono, bool isPrivate})? subtitleOf(
    ColorScheme scheme, {
    bool compact = false,
  }) {
    final headline = held?.status.headline;
    if (headline != null) {
      return (
        text: headline.describe(),
        color: headline.colorIn(scheme),
        mono: false,
        isPrivate: false,
      );
    }
    final addr = compact ? shortAddressLabel : addressLabel;
    if (addr == null || addr.isEmpty) return null;
    return (text: addr, color: null, mono: true, isPrivate: isAddressPrivate);
  }
}

extension on SessionTabsController<_SshSession> {
  /// What the programs in the session at [index] report about themselves, for
  /// the strip's sheet: on the server's mark where it has one.
  Widget? statusOf(int index) {
    final tab = tabs.elementAtOrNull(index - 1);
    if (tab == null) return null;
    final serverId = tab.data.spi?.id;
    return sideMark(
      mark: serverId == null ? null : distIcon(serverId, size: kSideMarkSize),
      badge: TerminalStatusDot(tab.data.session, ringed: serverId != null),
    );
  }

  /// Live session counts grouped by server ID in a single pass.
  Map<String, int> liveCountsByServer() {
    final counts = <String, int>{};
    for (final tab in tabs) {
      final serverId = tab.data.spi?.id;
      if (serverId != null && tab.data.isLive) {
        counts[serverId] = (counts[serverId] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// 1-based tab index of the first live session on [serverId], or null.
  int? firstIndexForServer(String serverId) {
    for (var i = 0; i < tabs.length; i++) {
      final data = tabs[i].data;
      if (data.spi?.id == serverId && data.isLive) return i + 1;
    }
    return null;
  }

  /// Rebuilds [builder] whenever the tab list or any tab's session or
  /// lifecycle changes. A row showing a tab's program status or tmux state
  /// listens to that tab alone ([listenTab]): one tab's progress bar does not
  /// rebuild the list.
  Widget listenSessions(Widget Function() builder) => ListenBuilder(
    listenable: this,
    builder: () => ListenBuilder(
      listenable: Listenable.merge([
        for (final tab in tabs) ...[tab.data.session, tab.data.lifecycle],
      ]),
      builder: builder,
    ),
  );
}

/// Rebuilds [builder] when [tab]'s program status or tmux state changes.
Widget _listenTab(
  SessionTab<_SshSession> tab,
  Widget Function() builder, {
  Key? key,
}) {
  final session = tab.data.session.value;
  return ListenBuilder(
    key: key,
    listenable: Listenable.merge([?session?.status, ?session?.tmux]),
    builder: builder,
  );
}

class _SSHTabPageState extends ConsumerState<SSHTabPage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  // Named for what the page is, a list to pick from: "Add" with a plus read
  // as a button that did nothing (#1808).
  late final _sessions = SessionTabsController<_SshSession>(
    leadingName: libL10n.select,
  );

  late final VoidCallback _hideFromAgent;

  /// Notified when the picker's sort order changes. That order lives in the
  /// settings store rather than a provider, so nothing else would tell the
  /// picker — or the icon on the bar — to rebuild.
  final _sortVersion = RNode();

  /// The bar's search: what is typed, and whether the bar is a field at all.
  final _search = InlineSearchController();

  /// Cached listenable for the server pickers so rebuilds do not churn
  /// listener subscriptions in `didUpdateWidget`.
  late final _pickerVersion = Listenable.merge([_sortVersion, _search]);

  /// Cached listenable for the narrow launchpad [SessionTabBar].
  late final _tabBarVersion = Listenable.merge([_sessions, _sortVersion]);

  /// Whether the platform software keyboard is currently open, tracked via
  /// [WidgetsBindingObserver.didChangeMetrics] so it stays reactive even when
  /// an ancestor [Scaffold] consumes `MediaQuery.viewInsets.bottom`.
  final _platformKeyboardOpen = ValueNotifier<bool>(false);
  FlutterView? _view;

  double _headerDragDelta = 0;

  /// Horizontal scroll offset shared across active narrow session docks so
  /// hiding/showing a page or switching tabs preserves the dock viewport.
  double _dockScrollOffset = 0;

  /// Active server tag filter shared between the wide rail and the launchpad.
  final _tag = ValueNotifier<String>(TagSwitcher.kDefaultTag);

  /// The session floating over the tabs, mirrored out of the provider for the
  /// bar's float button, which is drawn from a listenable.
  late final ValueNotifier<TerminalSession?> _floating;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _hideFromAgent = AgentScreen.terminal(
      () => switch (_sessions.current) {
        final tab? => tab.data.source,
        null => null,
      },
    );
    // Here and not lazily: [dispose] touches it, and `ref` is gone by then.
    _floating = ValueNotifier(ref.read(terminalShellProvider)?.session);
    WidgetsBinding.instance.addObserver(this);
    Rootfs.removed.addListener(_onRootfsRemoved);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _drainCloseAll();
      _drainRequests();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.maybeOf(context);
    _syncPlatformKeyboardInset();
  }

  @override
  void didChangeMetrics() {
    _syncPlatformKeyboardInset();
  }

  void _syncPlatformKeyboardInset() {
    final bottom = _view?.viewInsets.bottom ?? 0;
    _platformKeyboardOpen.value = bottom > 0;
  }

  @override
  void dispose() {
    // The tabs' holder is going: their shells end with it, after the frame
    // that takes their pages down.
    final held = [for (final tab in _sessions.tabs) ?tab.data.held];
    final sessions = [for (final tab in _sessions.tabs) tab.data];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final session in held) {
        session.close();
      }
      for (final s in sessions) {
        s.disposeNotifiers();
      }
    });
    WidgetsBinding.instance.removeObserver(this);
    Rootfs.removed.removeListener(_onRootfsRemoved);
    _hideFromAgent();
    _sessions.dispose();
    _sortVersion.dispose();
    _search.dispose();
    _tag.dispose();
    _floating.dispose();
    _platformKeyboardOpen.dispose();
    super.dispose();
  }

  /// Closes the terminals that were running in a system that has been deleted.
  void _onRootfsRemoved() {
    final id = Rootfs.removed.value;
    if (id == null || !mounted) return;
    for (final tab in [..._sessions.tabs]) {
      final source = tab.data.source;
      if (source is! LocalSource || !source.rootfs) continue;
      if (source.profileId == id) _closeTab(tab.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(terminalRequestsProvider, (_, _) => _drainRequests());
    ref.listen(terminalCloseAllRequestProvider, (_, _) => _drainCloseAll());
    ref.listen(
      terminalShellProvider.select((shell) => shell?.session),
      (_, session) => _floating.value = session,
    );
    ref.listen(tagRegistryProvider(TagScope.server), (prev, next) {
      final rename = next.lastRename;
      if (rename != null &&
          rename != prev?.lastRename &&
          _tag.value == rename.from) {
        _tag.value = next.isEnabled(rename.to)
            ? rename.to
            : TagSwitcher.kDefaultTag;
      }
    });
    return ListenBuilder(
      listenable: _sessions,
      builder: () => SbPaneList(
        hasContent: _sessions.tabs.isNotEmpty,
        sideBuilder: (_) => _SideBar(
          sessions: _sessions,
          sortVersion: _pickerVersion,
          search: _search,
          tag: _tag,
          sortAction: _sortAction,
          onOpen: _openServer,
          onLocal: () => _open(const LocalSource()),
          onRootfsOpen: _openRootfs,
          onRootfsAdd: _addRootfs,
          onRootfsRemove: _removeRootfs,
          onEdit: (spi) =>
              ServerEditPage.route.go(context, args: ServerEditArgs(spi)),
          onSelect: _sessions.select,
          onCloseId: _confirmCloseById,
          onDuplicate: (spi) => _openServer(spi, skipAutoTmux: true),
          isFloating: _isTabFloating,
          onFloatTab: _toggleFloatTab,
          onMoveTab: _moveTabToWorkspace,
        ),
        builder: (_, split) => _buildTerminals(split),
      ),
    );
  }

  Widget _buildTerminals(bool split) {
    final landOn = _firstTabToStart();
    if (split && _sessions.index == 0 && landOn != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _sessions.index == 0) _sessions.select(landOn);
      });
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final wide = cons.maxWidth >= AdaptivePanes.kSplitWidth;
        final launchpad = _Launchpad(
          compact: !wide,
          sessions: _sessions,
          sortVersion: _pickerVersion,
          search: _search,
          tag: _tag,
          onOpen: _openServer,
          onLocal: () => _open(const LocalSource()),
          onRootfsOpen: _openRootfs,
          onRootfsAdd: _addRootfs,
          onRootfsRemove: _removeRootfs,
          onEdit: (spi) =>
              ServerEditPage.route.go(context, args: ServerEditArgs(spi)),
          onSelectSession: _sessions.select,
          onCloseSessionId: _confirmCloseById,
        );

        final tabsView = SessionTabsView<_SshSession>(
          controller: _sessions,
          mayFocus: () => ref.read(currentHomeTabProvider) == AppTab.ssh,
          leading: launchpad,
          builder: (_, tab) => tab.data.page,
        );

        final showSessionBar = split || _sessions.index > 0;
        final showDock = !split && _sessions.tabs.isNotEmpty;
        // Read viewInsets above the inner Scaffold (which consumes them for
        // `body`), combined with [_platformKeyboardOpen] for ancestor Scaffolds.
        final mediaKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
        return Scaffold(
          appBar: showSessionBar
              ? _buildSessionAppBar(wide: split)
              : wide
              ? _launchpadBar
              : _tabBar,
          // Keep the same wrapper tree across split/narrow transitions so
          // SessionTabsView (and its PageView keep-alive shells) is never
          // unmounted when resizing across the breakpoint.
          body: ValueListenableBuilder<bool>(
            valueListenable: _platformKeyboardOpen,
            builder: (_, platformOpen, child) => TerminalSessionDockScope(
              dockBuilder: showDock ? _buildSessionDock : null,
              visible: !(mediaKeyboardOpen || platformOpen),
              child: child!,
            ),
            child: tabsView,
          ),
        );
      },
    );
  }

  Widget _buildSessionDock(
    BuildContext context, {
    required bool safeBottom,
    required bool active,
  }) => _BottomSessionDock(
    sessions: _sessions,
    safeBottom: safeBottom,
    active: active,
    initialScrollOffset: _dockScrollOffset,
    onScrollOffsetChanged: (offset) => _dockScrollOffset = offset,
    onSelect: _sessions.select,
    onCloseId: _confirmCloseById,
    onOpenLaunchpad: () => _sessions.select(0),
  );

  PreferredSizeWidget get _tabBar {
    return PreferredSizeListenBuilder(
      listenable: _tabBarVersion,
      preferSize: const Size.fromHeight(SessionTabBar.height),
      builder: () => SessionTabBar(
        names: _sessions.names,
        index: _sessions.index,
        leadingIcon: null,
        onTap: _sessions.select,
        onClose: _confirmClose,
        detailOf: _sessionAddr,
        leadingOf: _sessions.statusOf,
        sessionActions: const [],
        leadingActions: [_sortAction, _searchAction, _settingsAction],
        search: _search,
      ),
    );
  }

  String? _sessionAddr(int index) {
    final tab = _sessions.tabs.elementAtOrNull(index - 1);
    return tab?.data.publicDetail;
  }

  PreferredSizeWidget get _launchpadBar {
    return PreferredSizeListenBuilder(
      listenable: _sortVersion,
      preferSize: const Size.fromHeight(
        CustomAppBar.appBarHeight + Hairline.thickness,
      ),
      builder: () => CustomAppBar(
        title: Text(
          libL10n.terminal,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          SizedBox(
            width: 220,
            child: SearchPill(
              controller: _search.text,
              hint: libL10n.search,
              compact: true,
              onChanged: (v) => _search.value = v.isEmpty ? null : v,
            ),
          ),
          const SizedBox(width: 6),
          _sortAction.button(),
          _settingsAction.button(),
          const SizedBox(width: 7),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(Hairline.thickness),
          child: Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildSessionAppBar({required bool wide}) {
    final reader = MediaQuery.accessibleNavigationOf(context);
    return PreferredSizeListenBuilder(
      listenable: _sessions,
      preferSize: const Size.fromHeight(
        CustomAppBar.appBarHeight + TerminalHeaderProgressHairline.height,
      ),
      builder: () {
        final current = _sessions.current;
        if (current == null) {
          final hairline = Hairline.color(context);
          return CustomAppBar(
            title: Text(
              libL10n.terminal,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            actions: [_settingsAction.button(), const SizedBox(width: 7)],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(
                TerminalHeaderProgressHairline.height,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  color: hairline,
                ),
              ),
            ),
          );
        }

        final primary = _sessionBarActions(
          current,
          wide: wide,
          textView: reader,
        );
        final bar = CustomAppBar(
          title: TerminalHeaderTitle(
            session: current.data.session,
            lifecycle: current.data.lifecycle,
            serverName: current.name,
            protocolLabel: () => current.data.protocolLabel,
            fallbackUser: () => current.data.fallbackUser,
            fallbackShellPath: current.data.fallbackShellPath,
            trailingBadge: wide
                ? (scheme) => _ProtoPill(
                    label: current.data.protocolLabel,
                    color: current.data.protocolColor(scheme),
                  )
                : null,
            onTapTitle: wide ? null : _showSessionSwitcherSheet,
            paneLabel: (pane) =>
                current.data.pageKey.currentState?.tmuxPaneLabel(pane),
          ),
          actions: [
            for (final action in primary) action.button(),
            ContextMenuButton(
              tooltip: libL10n.more,
              actions: () => _sessionOverflowMenu(
                current,
                wide: wide,
                includeTextView: !reader,
              ),
            ),
            const SizedBox(width: 7),
          ],
          bottom: TerminalHeaderProgressHairline(session: current.data.session),
        );
        if (wide) return bar;
        // Narrow uses CustomAppBar (46+2px) instead of SwitcherBar (40px) to
        // accommodate the two-line OSC 7501 status row and progress hairline;
        // explicitly wrap in WindowControlsInset to clear iPadOS window chrome.
        return WindowControlsInset(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _headerDragDelta = 0,
            onHorizontalDragUpdate: (d) => _headerDragDelta += d.delta.dx,
            onHorizontalDragEnd: _onSessionHeaderSwipe,
            onHorizontalDragCancel: () => _headerDragDelta = 0,
            child: bar,
          ),
        );
      },
    );
  }

  void _onSessionHeaderSwipe(DragEndDetails details) {
    final delta = _headerDragDelta;
    _headerDragDelta = 0;
    if (_sessions.tabs.length <= 1) return;
    final velocity = details.primaryVelocity ?? 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dir = rtl ? -1 : 1;
    final signedVelocity = velocity * dir;
    final signedDelta = delta * dir;
    final goNext = signedVelocity < -250 || signedDelta <= -48;
    final goPrev = signedVelocity > 250 || signedDelta >= 48;
    final idx = _sessions.index;
    if (goNext && idx < _sessions.tabs.length) {
      _sessions.select(idx + 1);
    } else if (goPrev && idx > 1) {
      _sessions.select(idx - 1);
    }
  }

  Future<void> _showSessionSwitcherSheet() async {
    final tabs = List<SessionTab<_SshSession>>.of(_sessions.tabs);
    if (tabs.isEmpty) return;
    final result = await showRowsSheet<({String? id, bool close})>(
      context,
      title: libL10n.terminal,
      rows: (ctx) => [
        for (var i = 0; i < tabs.length; i++)
          () {
            final tab = tabs[i];
            final selected = _sessions.current?.id == tab.id;
            final signals = tab.data.titleSignals;
            final formatted = TerminalTitleFormat.format(
              template: Stores.setting.termTitleFormat.fetch(),
              serverName: tab.name,
              protocol: tab.data.protocolLabel,
              workingDir: signals.workingDir,
              userName: signals.userName,
              binaryName: signals.binaryName,
              oscTitle: signals.oscTitle,
            );
            final sub =
                tab.data.publicDetail ??
                (formatted != tab.name ? formatted : null);
            return SheetChoiceTile(
              leading: _sessions.statusOf(i + 1),
              title: tab.name,
              subtitle: sub,
              selected: selected,
              action: IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: libL10n.close,
                onPressed: () =>
                    Navigator.of(ctx).pop((id: tab.id, close: true)),
              ),
              onTap: () => Navigator.of(ctx).pop((id: tab.id, close: false)),
            );
          }(),
        SheetChoiceTile(
          icon: Icons.add,
          title: libL10n.select,
          selected: false,
          onTap: () => Navigator.of(ctx).pop((id: null, close: false)),
        ),
      ],
    );
    if (result == null || !mounted) return;
    if (result.id == null) {
      _sessions.select(0);
    } else if (result.close) {
      await _confirmCloseById(result.id!);
    } else {
      _reveal(result.id!);
    }
  }
}

/// Thumb-zone horizontal session switcher anchored directly above virtual keys
/// (or at the bottom edge when virtual keys are hidden) in the narrow terminal
/// view, collapsing while the software keyboard is open.
final class _BottomSessionDock extends StatefulWidget {
  const _BottomSessionDock({
    required this.sessions,
    required this.safeBottom,
    required this.active,
    required this.initialScrollOffset,
    required this.onScrollOffsetChanged,
    required this.onSelect,
    required this.onCloseId,
    required this.onOpenLaunchpad,
  });

  final SessionTabsController<_SshSession> sessions;
  final bool safeBottom;
  final bool active;
  final double initialScrollOffset;
  final ValueChanged<double> onScrollOffsetChanged;
  final ValueChanged<int> onSelect;
  final ValueChanged<String> onCloseId;
  final VoidCallback onOpenLaunchpad;

  @override
  State<_BottomSessionDock> createState() => _BottomSessionDockState();
}

final class _BottomSessionDockState extends State<_BottomSessionDock> {
  static const _listPadH = 10.0;
  static const _listPadV = 5.0;

  ScrollController? _scrollCtrl;
  final _pillKeys = <String, GlobalKey>{};
  String? _lastRevealedId;
  bool _revealScheduled = false;
  bool _revealAnimate = false;
  double? _lastViewportWidth;
  double? _lastTextScale;

  @override
  void initState() {
    super.initState();
    widget.sessions.addListener(_onSessionsChanged);
    if (widget.active) {
      _attachScrollController();
      _scheduleReveal(animate: false);
    }
  }

  @override
  void didUpdateWidget(covariant _BottomSessionDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessions != widget.sessions) {
      oldWidget.sessions.removeListener(_onSessionsChanged);
      widget.sessions.addListener(_onSessionsChanged);
    }
    if (!oldWidget.active && widget.active) {
      _attachScrollController();
      _scheduleReveal(animate: false);
    } else if (oldWidget.active && !widget.active) {
      _detachScrollController();
    }
  }

  @override
  void dispose() {
    widget.sessions.removeListener(_onSessionsChanged);
    _detachScrollController();
    super.dispose();
  }

  void _attachScrollController() {
    _detachScrollController();
    final ctrl = ScrollController(
      initialScrollOffset: widget.initialScrollOffset,
    );
    ctrl.addListener(_onScroll);
    _scrollCtrl = ctrl;
  }

  void _detachScrollController() {
    final ctrl = _scrollCtrl;
    if (ctrl == null) return;
    if (ctrl.hasClients) {
      widget.onScrollOffsetChanged(ctrl.offset);
    }
    ctrl
      ..removeListener(_onScroll)
      ..dispose();
    _scrollCtrl = null;
    _lastRevealedId = null;
    _lastViewportWidth = null;
    _lastTextScale = null;
  }

  void _onScroll() {
    final ctrl = _scrollCtrl;
    if (ctrl != null && ctrl.hasClients) {
      widget.onScrollOffsetChanged(ctrl.offset);
    }
  }

  void _onSessionsChanged() {
    final liveIds = {for (final t in widget.sessions.tabs) t.id};
    _pillKeys.removeWhere((id, _) => !liveIds.contains(id));
    if (!widget.active) return;
    final currentId = widget.sessions.current?.id;
    if (currentId != null && currentId != _lastRevealedId) {
      _scheduleReveal(animate: true);
    }
  }

  void _scheduleReveal({required bool animate}) {
    if (_revealScheduled) {
      if (!animate) _revealAnimate = false;
      return;
    }
    _revealScheduled = true;
    _revealAnimate = animate;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      final shouldAnimate = _revealAnimate;
      if (!mounted || !widget.active) return;
      _revealSelected(animate: shouldAnimate);
    });
  }

  void _revealSelected({required bool animate}) {
    final ctrl = _scrollCtrl;
    final currentId = widget.sessions.current?.id;
    if (ctrl == null || !ctrl.hasClients || currentId == null) return;
    final ctx = _pillKeys[currentId]?.currentContext;
    if (ctx == null) return;
    final renderObject = ctx.findRenderObject();
    if (renderObject == null || !renderObject.attached) return;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) return;

    _lastRevealedId = currentId;
    final pos = ctrl.position;
    final leading = viewport.getOffsetToReveal(renderObject, 0.0).offset;
    final trailing = viewport.getOffsetToReveal(renderObject, 1.0).offset;
    final double? target;
    if (pos.pixels < trailing) {
      target = (trailing + _listPadH).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
    } else if (trailing <= leading && pos.pixels > leading) {
      target = (leading - _listPadH).clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
    } else {
      target = null;
    }
    if (target == null || (target - pos.pixels).abs() < 0.5) return;
    if (animate) {
      unawaited(
        ctrl.animateTo(
          target,
          duration: Durations.short3,
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      ctrl.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    final clampedScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 2.0);
    final textHeight = clampedScaler.scale(16);
    final barHeight = (textHeight + 20).clamp(36.0, 56.0);
    final pillHeight = barHeight - _listPadV * 2;
    final decoration = BoxDecoration(
      color: scheme.surfaceContainerLow,
      border: Border(
        top: BorderSide(color: hairline, width: Hairline.thickness),
        bottom: widget.safeBottom
            ? BorderSide.none
            : BorderSide(color: hairline, width: Hairline.thickness),
      ),
    );
    if (!widget.active) {
      final placeholder = SizedBox(height: barHeight);
      return DecoratedBox(
        decoration: decoration,
        child: widget.safeBottom
            ? SafeArea(
                top: false,
                left: false,
                right: false,
                child: placeholder,
              )
            : placeholder,
      );
    }
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2.0,
      child: ListenBuilder(
        listenable: widget.sessions,
        builder: () {
          final tabs = widget.sessions.tabs;
          if (tabs.isEmpty) return const SizedBox.shrink();
          final dark = scheme.brightness == Brightness.dark;
          final row = SizedBox(
            height: barHeight,
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final scale = clampedScaler.scale(1.0);
                      final viewportChanged =
                          _lastViewportWidth != null &&
                          (_lastViewportWidth! - width).abs() >= 0.5;
                      final scaleChanged =
                          _lastTextScale != null &&
                          (_lastTextScale! - scale).abs() >= 0.01;
                      _lastViewportWidth = width;
                      _lastTextScale = scale;
                      if (viewportChanged || scaleChanged) {
                        _scheduleReveal(animate: false);
                      }
                      return SingleChildScrollView(
                        controller: _scrollCtrl,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: _listPadH,
                          vertical: _listPadV,
                        ),
                        child: Row(
                          children: [
                            for (var i = 0; i < tabs.length; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              () {
                                final tab = tabs[i];
                                final selected = widget.sessions.index == i + 1;
                                final pillKey = _pillKeys.putIfAbsent(
                                  tab.id,
                                  () => GlobalKey(debugLabel: 'dock-${tab.id}'),
                                );
                                final labelRow = Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ValueListenableBuilder<
                                      TermSessionLifecycle
                                    >(
                                      valueListenable: tab.data.lifecycle,
                                      builder: (_, lifecycle, _) {
                                        final live =
                                            lifecycle.status !=
                                            TermSessionStatus.disconnected;
                                        final liveColor = live
                                            ? (dark
                                                  ? const Color(0xFF34D399)
                                                  : const Color(0xFF15803D))
                                            : scheme.error;
                                        return TerminalStatusDot(
                                          tab.data.session,
                                          idle: SideMarkDot(
                                            color: liveColor,
                                            ringed: false,
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 6),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 132,
                                      ),
                                      child: Text(
                                        tab.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: UIs.text12.copyWith(
                                          color: selected
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurfaceVariant,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                                final pill = SizedBox(
                                  key: pillKey,
                                  height: pillHeight,
                                  child: Material(
                                    key: ValueKey('strip-${tab.id}'),
                                    color: selected
                                        ? scheme.primaryContainer
                                        : Theme.of(context).cardColor,
                                    shape: StadiumBorder(
                                      side: selected
                                          ? BorderSide.none
                                          : BorderSide(
                                              color: hairline,
                                              width: Hairline.thickness,
                                            ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: selected
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Semantics(
                                                selected: true,
                                                container: true,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 10,
                                                        right: 4,
                                                      ),
                                                  child: Center(
                                                    child: labelRow,
                                                  ),
                                                ),
                                              ),
                                              Tooltip(
                                                message:
                                                    '${libL10n.close} ${tab.name}',
                                                child: Semantics(
                                                  button: true,
                                                  container: true,
                                                  child: InkWell(
                                                    key: ValueKey(
                                                      'strip-close-${tab.id}',
                                                    ),
                                                    onTap: () => widget
                                                        .onCloseId(tab.id),
                                                    child: ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                            minWidth: 28,
                                                          ),
                                                      child: Center(
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets.fromLTRB(
                                                                4,
                                                                0,
                                                                8,
                                                                0,
                                                              ),
                                                          child: Icon(
                                                            Icons.close,
                                                            size: 14,
                                                            color: scheme
                                                                .onPrimaryContainer
                                                                .withValues(
                                                                  alpha: 0.78,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        : InkWell(
                                            onTap: () => widget.onSelect(i + 1),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                              child: labelRow,
                                            ),
                                          ),
                                  ),
                                );
                                return selected
                                    ? pill
                                    : Semantics(
                                        button: true,
                                        selected: false,
                                        child: pill,
                                      );
                              }(),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
                VerticalDivider(
                  width: Hairline.thickness,
                  thickness: Hairline.thickness,
                  indent: 7,
                  endIndent: 7,
                  color: hairline,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Tooltip(
                    message: libL10n.select,
                    child: Semantics(
                      button: true,
                      container: true,
                      child: Material(
                        color: Colors.transparent,
                        shape: StadiumBorder(
                          side: BorderSide(
                            color: hairline,
                            width: Hairline.thickness,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.onOpenLaunchpad,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Center(
                              child: Icon(
                                Icons.add,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
          return DecoratedBox(
            key: const ValueKey('bottom-session-dock'),
            decoration: decoration,
            child: widget.safeBottom
                ? SafeArea(top: false, left: false, right: false, child: row)
                : row,
          );
        },
      ),
    );
  }
}

/// Opening and closing terminals.
extension _Sessions on _SSHTabPageState {
  /// Opens a shell on [spi].
  void _openServer(
    Spi spi, {
    Snippet? snippet,
    TerminalSession? session,
    bool skipAutoTmux = false,
  }) => _open(
    ServerSource(spi),
    snippet: snippet,
    session: session,
    skipAutoTmux: skipAutoTmux,
  );

  /// Opens a shell wherever [source] says.
  void _open(
    TerminalSource source, {
    Snippet? snippet,
    TerminalSession? session,
    bool skipAutoTmux = false,
  }) {
    late final String id;
    final tab = _sessions.add(
      preferred: source.label,
      build: (name, focus, visible) {
        final key = GlobalKey<SSHPageState>(debugLabel: name);
        final live = _SafeValueNotifier<TerminalSession?>(session);
        final lifecycle = _SafeValueNotifier<TermSessionLifecycle>((
          status: session != null
              ? TermSessionStatus.connected
              : TermSessionStatus.connecting,
          handOffReady: session?.foreground != null,
        ));
        return _SshSession(
          pageKey: key,
          session: live,
          lifecycle: lifecycle,
          page: SSHPage(
            key: key,
            args: SshPageArgs(
              source: source,
              initSnippet: snippet,
              session: session,
              skipAutoTmux: skipAutoTmux,
              onSession: live.updateIfOpen,
              onLifecycleChanged: lifecycle.updateIfOpen,
              onReveal: () => _reveal(id),
              notFromTab: false,
              onSessionEnd: () => _closeTab(id),
              focusNode: focus,
              visibleListenable: visible,
            ),
          ),
        );
      },
    );
    id = tab.id;
    _reveal(id);
  }

  void _openRootfs(String profileId) =>
      _open(LocalSource(rootfs: true, profileId: profileId));

  void _addRootfs() {
    SettingsSectionPage.route.go(
      context,
      SettingsSection.linux,
      target: NavTarget.root,
    );
  }

  Future<void> _removeRootfs(LinuxProfile target) async {
    await removeRootfs(context, profile: target);
  }

  Future<void> _confirmClose(int index) async {
    final tab = _sessions.tabs.elementAtOrNull(index - 1);
    if (tab == null) return;
    await _confirmCloseById(tab.id);
  }

  Future<void> _confirmCloseById(String id) async {
    final tab = _sessions.byId(id);
    if (tab == null) return;

    final confirm = await contextSafe?.showSheet(
      title: libL10n.attention,
      child: Text('${libL10n.close} ${libL10n.terminal}(${tab.name}) ?'),
      actions: Btnx.okReds,
    );
    if (confirm != true) return;
    if (mounted) FocusScope.of(context).unfocus();
    _closeTab(id);
  }

  void _drainRequests() {
    final pending = ref.read(terminalRequestsProvider);
    if (pending.isEmpty) return;
    ref.read(terminalRequestsProvider.notifier).clear();
    for (final request in pending) {
      _openServer(
        request.spi,
        snippet: request.snippet,
        session: request.session,
      );
    }
  }

  int? _firstTabToStart() {
    final tabs = _sessions.tabs;
    for (var i = 0; i < tabs.length; i++) {
      if (tabs[i].data.source is! LocalSource) return i + 1;
    }
    return null;
  }

  void _reveal(String id) {
    if (!mounted) return;
    final at = _sessions.tabs.indexWhere((tab) => tab.id == id);
    if (at >= 0) _sessions.select(at + 1);
  }

  void _closeTab(String id) {
    final tab = _sessions.byId(id);
    if (tab == null) return;
    final held = tab.data.held;
    _sessions.remove(id);
    // Defer session disposal until after the frame unmounts the tab's page and
    // header listeners so ChangeNotifiers (tmux/status/titleMeta) are never
    // disposed while still observed by departing widgets.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      held?.close();
      tab.data.disposeNotifiers();
    });
  }
}

/// The buttons on the tab bar and overflow menus.
extension _Actions on _SSHTabPageState {
  void _drainCloseAll() {
    if (!ref.read(terminalCloseAllRequestProvider)) return;
    ref.read(terminalCloseAllRequestProvider.notifier).done();

    final ids = [for (final tab in _sessions.tabs) tab.id];
    if (ids.isEmpty) return;
    if (mounted) FocusScope.of(context).unfocus();
    for (final id in ids) {
      _closeTab(id);
    }
  }

  /// Primary actions placed directly on the unified session AppBar.
  List<BarAction> _sessionBarActions(
    SessionTab<_SshSession> current, {
    required bool wide,
    required bool textView,
  }) {
    final onServer = current.data.spi != null;
    return [
      if (onServer) _agentAction,
      if (wide) _snippetAction,
      if (textView) _textViewAction,
      _floatAction,
    ];
  }

  /// Secondary actions grouped behind `⋮` on the unified session AppBar.
  List<ContextMenuAction> _sessionOverflowMenu(
    SessionTab<_SshSession> tab, {
    required bool wide,
    required bool includeTextView,
  }) {
    final args = tab.data.page.args;
    final spi = args.spi;
    final pageState = tab.data.pageKey.currentState;
    final canMove = tab.data.isReadyForHandOff;
    final canTmux = pageState?.canTmux ?? false;
    return [
      if (args.canReconnect)
        ContextMenuAction(
          icon: Icons.refresh,
          text: l10n.reconnect,
          onTap: () => tab.data.pageKey.currentState?.reconnect(),
        ),
      if (canTmux)
        ContextMenuAction(
          icon: Icons.window,
          text: 'tmux',
          onTap: () => tab.data.pageKey.currentState?.showTmuxSwitcher(),
        ),
      if (!wide)
        ContextMenuAction(
          icon: Icons.code,
          text: libL10n.snippet,
          onTap: () => tab.data.pageKey.currentState?.pickSnippet(),
        ),
      if (spi != null)
        ContextMenuAction(
          icon: Icons.add,
          text: l10n.termNewShellHere,
          onTap: () => _openServer(spi, skipAutoTmux: true),
        ),
      if (includeTextView) _textViewMenuItemFor(tab),
      ContextMenuAction(
        icon: Icons.title,
        text: l10n.termTitleFormat,
        onTap: () {
          final signals = tab.data.titleSignals;
          showTerminalTitleFormatSheet(
            context,
            sampleServer: tab.name,
            sampleProto: tab.data.protocolLabel,
            sampleDir: signals.workingDir,
            sampleUser: signals.userName,
            sampleBin: signals.binaryName,
            sampleOscTitle: signals.oscTitle,
          );
        },
      ),
      if (spi != null)
        ContextMenuAction(
          icon: Icons.space_dashboard_outlined,
          text: l10n.workspaceMoveTo,
          enabled: canMove,
          onTap: () => _moveTabToWorkspace(tab),
        ),
      ContextMenuAction(
        icon: Icons.settings_outlined,
        text: libL10n.setting,
        onTap: () => SettingsSectionPage.route.go(
          context,
          SettingsSection.ssh,
          target: NavTarget.root,
        ),
      ),
      ContextMenuAction(
        icon: Icons.close,
        text: libL10n.close,
        destructive: true,
        onTap: () => _confirmCloseById(tab.id),
      ),
    ];
  }

  bool _isTabFloating(SessionTab<_SshSession> tab) {
    final session = tab.data.held;
    return session != null && identical(_floating.value, session);
  }

  BarAction get _floatAction => BarAction.listen(
    listenable: _floating,
    build: (_) {
      final session = _sessions.current?.data.pageKey.currentState?.session;
      final floating = session != null && identical(_floating.value, session);
      return BarAction(
        icon: floating
            ? Icons.picture_in_picture_alt
            : Icons.picture_in_picture_alt_outlined,
        label: floating ? l10n.floatReturnToTab : l10n.floatOverTabs,
        onTap: _toggleFloat,
      );
    },
  );

  void _toggleFloat() {
    final tab = _sessions.current;
    if (tab != null) _toggleFloatTab(tab);
  }

  void _toggleFloatTab(SessionTab<_SshSession> tab) {
    final state = tab.data.pageKey.currentState;
    if (state == null) return;

    final shell = ref.read(terminalShellProvider.notifier);
    if (shell.isFloating(state.session)) {
      shell.hide();
      _reveal(tab.id);
      return;
    }
    shell.float(state.session, title: tab.name);
  }

  BarAction get _agentAction => BarAction(
    icon: Icons.auto_awesome,
    label: l10n.askAi,
    onTap: () => _sessions.current?.data.pageKey.currentState?.openAgent(),
  );

  Future<void> _moveTabToWorkspace(SessionTab<_SshSession> tab) async {
    final state = tab.data.pageKey.currentState;
    final spi = tab.data.spi;
    if (state == null || spi == null || !state.isReadyForHandOff) return;
    final workspaces = ref.read(workspacesProvider).all;
    final target = await showRowsSheet<String>(
      context,
      title: l10n.workspaceMoveTo,
      rows: (ctx) => [
        for (final ws in workspaces)
          SheetChoiceTile(
            icon: Icons.space_dashboard_outlined,
            title: ws.name,
            subtitle: l10n.workspaceIntoFocused,
            selected: false,
            onTap: () => Navigator.of(ctx).pop(ws.id),
          ),
        SheetChoiceTile(
          icon: Icons.add,
          title: l10n.workspaceNew,
          selected: false,
          onTap: () => Navigator.of(ctx).pop(''),
        ),
      ],
    );
    if (target == null || !mounted) return;
    final liveState = tab.data.pageKey.currentState;
    if (_sessions.byId(tab.id) == null ||
        liveState == null ||
        !liveState.mounted ||
        !liveState.isReadyForHandOff) {
      return;
    }
    final session = liveState.handOff();
    final notifier = ref.read(workspacesProvider.notifier);
    notifier.adoptSession(target.isEmpty ? null : target, spi.id, session);
    _sessions.remove(tab.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tab.data.disposeNotifiers();
    });
    ref.read(homeTabRequestProvider.notifier).go(AppTab.workspace);
    Toast.show(
      l10n.workspaceMoved(spi.name, ref.read(workspacesProvider).current.name),
    );
  }

  BarAction get _snippetAction => BarAction(
    icon: Icons.code,
    label: libL10n.snippet,
    onTap: () => _sessions.current?.data.pageKey.currentState?.pickSnippet(),
  );

  BarAction get _textViewAction => BarAction(
    icon: Icons.article_outlined,
    label: l10n.termTextView,
    onTap: _openTextView,
  );

  ContextMenuAction _textViewMenuItemFor(SessionTab<_SshSession> tab) {
    final id = tab.id;
    return ContextMenuAction(
      icon: Icons.article_outlined,
      text: l10n.termTextView,
      onTap: () =>
          _sessions.byId(id)?.data.pageKey.currentState?.openTextView(),
    );
  }

  void _openTextView() =>
      _sessions.current?.data.pageKey.currentState?.openTextView();

  BarAction get _sortAction => BarAction.listen(
    listenable: _sortVersion,
    build: (_) => BarAction(
      icon: _sshSortPref.read().icon,
      label: libL10n.sort,
      onTap: _showSortMenu,
    ),
  );

  BarAction get _searchAction => BarAction(
    icon: Icons.search,
    label: libL10n.search,
    onTap: _search.start,
  );

  BarAction get _settingsAction => BarAction(
    key: const ValueKey('terminal-settings'),
    icon: Icons.settings_outlined,
    label: libL10n.setting,
    onTap: () => SettingsSectionPage.route.go(
      context,
      SettingsSection.ssh,
      target: NavTarget.root,
    ),
  );

  Future<void> _showSortMenu() async {
    final current = _sshSortPref.read();
    await showRowsSheet<void>(
      context,
      rows: (ctx) => [
        for (final order in ServerPickerSortOrder.all)
          SheetChoiceTile(
            icon: order.icon,
            title: order.label,
            selected: order == current,
            onTap: () {
              _sshSortPref.write(order);
              Navigator.of(ctx).pop();
              _sortVersion.notify();
            },
          ),
      ],
    );
  }
}
