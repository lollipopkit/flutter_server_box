import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/view/agent/screen.dart';
import 'package:server_box/view/page/file/file_pane.dart';
import 'package:server_box/view/page/file/file_workspace_scope.dart';
import 'package:server_box/view/page/file/local.dart';
import 'package:server_box/view/page/file/send_to.dart';
import 'package:server_box/view/page/file/server_file.dart';
import 'package:server_box/view/page/file/show_transfers.dart';
import 'package:server_box/view/widget/dist_icon.dart';
import 'package:server_box/view/widget/group_title.dart';
import 'package:server_box/view/widget/pane_settings.dart';
import 'package:server_box/view/widget/search_pill.dart';
import 'package:server_box/view/widget/status/server_side_tile.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

/// Every open file browser, one session each, shown either as a single-column
/// tab strip on narrow screens or a multi-pane workspace beside a Scheme A
/// server rail on wide screens.
class FileTabPage extends ConsumerStatefulWidget {
  const FileTabPage({super.key});

  @override
  ConsumerState<FileTabPage> createState() => _FileTabPageState();
}

/// One thing being browsed.
///
/// This device and a server differ in what it takes to reach them and in
/// nothing else the tab cares about, which is why they are two shapes of one
/// session rather than two kinds of tab.
sealed class FileSession {
  FileSession({this.initPath});

  /// Optional directory to open at when spawned via "Open in new pane".
  final String? initPath;

  /// Stable subtree key so a session's browser keeps its connection and state
  /// when moving between visible split panes and background slots.
  final pageKey = GlobalKey();

  /// Where the browser is now, reported as it moves. Null until the first
  /// listing lands.
  String? get currentPath => pathNotifier.value;
  set currentPath(String? value) {
    if (pathNotifier.value == value) return;
    pathNotifier.value = value;
  }

  final pathNotifier = ValueNotifier<String?>(null);

  /// Live hooks reported by the mounted `FileBrowserPage` for cross-pane
  /// transfers and peer menu entries.
  FileWorkspacePaneRegistration? registration;

  /// The page's toolbar, which it hands over rather than drawing, so the tab
  /// strip / pane header is the only bar on screen.
  final actions = ValueNotifier<List<BarAction>>(const []);

  void dispose() {
    actions.dispose();
    pathNotifier.dispose();
  }
}

/// This device's own files.
final class LocalFileSession extends FileSession {
  LocalFileSession({super.initPath});
}

/// A server's files, however they are reached.
final class ServerFileSession extends FileSession {
  ServerFileSession({required this.spi, super.initPath});

  final Spi spi;
}

class _FileTabPageState extends ConsumerState<FileTabPage>
    with AutomaticKeepAliveClientMixin {
  static const _kMaxSplitPanes = 3;
  static const _kMinPaneFlex = 0.45;

  // A list to pick from, as the terminal tab's is (#1808).
  late final _sessions = SessionTabsController<FileSession>(
    leadingName: libL10n.select,
  );

  late final VoidCallback _hideFromAgent;

  /// The bar's search: narrows the rail and narrow picker server lists.
  final _search = InlineSearchController();

  /// Active tag filter on the wide server rail.
  final _tag = TagSwitcher.kDefaultTag.vn;

  /// Ordered tab IDs currently shown side-by-side in the wide multi-pane
  /// workspace (1..[_kMaxSplitPanes]).
  final _paneIds = <String>[];

  /// Relative horizontal weights of visible panes keyed by tab ID.
  final _paneFlex = <String, double>{};

  /// Index of the split seam currently hovered or dragged, for highlight tint.
  int? _activeDivider;

  /// What the right column is showing instead of the browsers, if anything
  /// (e.g. `TransferListPage`).
  WidgetBuilder? _paneView;

  /// Whether the last build had a column beside the rail.
  var _split = false;

  late final _picker = _PickPage(
    search: _search,
    onLocal: () => _openLocal(),
    onServer: (spi) => _openRemote(spi),
  );

  @override
  bool get wantKeepAlive => true;

  bool _chosenInitial = false;

  @override
  void initState() {
    super.initState();
    _hideFromAgent = AgentScreen.files(() {
      final at = switch (_sessions.current?.data) {
        final ServerFileSession s =>
          'the files of ${AgentScreen.server(s.spi)}${_at(s.currentPath)}',
        final s? => "this device's files${_at(s.currentPath)}",
        null => null,
      };
      if (!_split || _paneView == null) return at;
      return at == null
          ? 'the transfer list'
          : 'the transfer list, over $at';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _drainRequests();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_chosenInitial) return;
    _chosenInitial = true;

    if (ref.read(fileBrowserRequestsProvider).isNotEmpty) return;
    _openLocal();
  }

  @override
  void dispose() {
    for (final tab in _sessions.tabs) {
      tab.data.dispose();
    }
    _hideFromAgent();
    _sessions.dispose();
    _search.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _onTagRegistryChanged(TagRegistryState? prev, TagRegistryState next) {
    final rename = next.lastRename;
    if (rename != null &&
        rename != prev?.lastRename &&
        _tag.value == rename.from) {
      _tag.value = next.resolveFilter(rename.to);
      return;
    }
    final resolved = next.resolveFilter(_tag.value);
    if (resolved != _tag.value) _tag.value = resolved;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(fileBrowserRequestsProvider, (_, _) => _drainRequests());
    ref.listen(tagRegistryProvider(TagScope.server), _onTagRegistryChanged);

    return ListenBuilder(
      listenable: _sessions,
      builder: () => SbPaneList(
        sideBuilder: (_) => _FileSideRail(
          sessions: _sessions,
          visiblePaneIds: _paneIds,
          search: _search,
          tag: _tag,
          canSplitMore: _paneIds.length < _kMaxSplitPanes,
          transfersOpen: _paneView != null,
          onToggleTransfers: _toggleTransfersOverlay,
          onLocal: (newPane) => _openLocal(newPane: newPane),
          onServer: (spi, newPane) => _openRemote(spi, newPane: newPane),
          onFocusTab: _focusSessionTab,
          onShowInNewPane: _showExistingInNewPane,
          onClose: _close,
        ),
        builder: (_, split) => _buildBrowsers(split),
      ),
    );
  }

  Widget _buildBrowsers(bool split) {
    final enteringSplit = split && !_split;
    _split = split;
    if (split && _sessions.index == 0 && _sessions.tabs.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _sessions.index == 0) _sessions.select(1);
      });
    }
    // Preserve the narrow-screen selection when widening into split mode.
    if (enteringSplit) {
      final cur = _sessions.current;
      if (cur != null && !_paneIds.contains(cur.id)) {
        if (_paneIds.isEmpty) {
          _paneIds.add(cur.id);
        } else {
          _paneIds[0] = cur.id;
        }
        _paneFlex.putIfAbsent(cur.id, () => 1.0);
      }
    }

    if (!split) return _buildNarrowSessions();

    final view = _paneView;
    return FilePaneHost(
      open: (body) {
        FocusScope.of(context).unfocus();
        setStateSafe(() => _paneView = body);
      },
      close: () => setStateSafe(() => _paneView = null),
      child: Stack(
        children: [
          ExcludeFocus(
            excluding: view != null,
            child: IgnorePointer(
              ignoring: view != null,
              child: _buildWideWorkspace(context),
            ),
          ),
          AnimatedSwitcher(
            duration: Durations.short4,
            child: view == null
                ? const SizedBox.shrink(key: ValueKey('none'))
                : FocusScope(
                    key: const ValueKey('pane'),
                    autofocus: true,
                    child: Builder(builder: view),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildWideWorkspace(BuildContext context) {
    final tabs = _sessions.tabs;
    final byId = {for (final t in tabs) t.id: t};
    final visibleTabs = <SessionTab<FileSession>>[
      for (final id in _paneIds) ?byId[id],
    ];
    if (visibleTabs.isEmpty && tabs.isNotEmpty) {
      final fallback = _sessions.current ?? tabs.first;
      visibleTabs.add(fallback);
    }

    final visibleIdSet = {for (final t in visibleTabs) t.id};
    final hiddenTabs = [
      for (final t in tabs)
        if (!visibleIdSet.contains(t.id)) t,
    ];
    final activeId = switch (_sessions.current?.id) {
      final id? when visibleIdSet.contains(id) => id,
      _ => visibleTabs.firstOrNull?.id,
    };
    final multiPane = visibleTabs.length > 1;
    final pathListenables = [for (final t in visibleTabs) t.data.pathNotifier];
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Column(
      children: [
        Expanded(
          child: visibleTabs.isEmpty
              ? Scaffold(
                  appBar: CustomAppBar(
                    title: Text(
                      libL10n.file,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(Hairline.thickness),
                      child: Divider(
                        height: Hairline.thickness,
                        thickness: Hairline.thickness,
                        color: Hairline.color(context),
                      ),
                    ),
                  ),
                  body: const EmptyPane(icon: Icons.folder_open),
                )
              : Stack(
                  children: [
                    // Keep background open sessions mounted offstage so active
                    // SFTP connections survive switching pane contents, while
                    // isolating focus, tickers, and external drop hit-testing.
                    for (final hidden in hiddenTabs)
                      Offstage(
                        key: ValueKey('hidden-${hidden.id}'),
                        offstage: true,
                        child: ExcludeFocus(
                          child: TickerMode(
                            enabled: false,
                            child: _buildSessionPage(hidden),
                          ),
                        ),
                      ),
                    ListenBuilder(
                      listenable: Listenable.merge(pathListenables),
                      builder: () => LayoutBuilder(
                        builder: (context, cons) {
                          final dividerCount = visibleTabs.length - 1;
                          final totalFlex = visibleTabs.fold<double>(
                            0,
                            (sum, t) => sum + (_paneFlex[t.id] ?? 1.0),
                          );
                          final panesWidth =
                              (cons.maxWidth - dividerCount * Hairline.thickness)
                                  .clamp(0.0, double.infinity);
                          final seamOffsets = <double>[];
                          var cursor = 0.0;
                          for (var i = 0; i < dividerCount; i++) {
                            final f = _paneFlex[visibleTabs[i].id] ?? 1.0;
                            cursor += totalFlex > 0
                                ? panesWidth * (f / totalFlex)
                                : 0;
                            seamOffsets.add(cursor);
                            cursor += Hairline.thickness;
                          }
                          final primary = Theme.of(context).colorScheme.primary;
                          final hairline = Hairline.color(context);

                          return Stack(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < visibleTabs.length; i++) ...[
                                    Expanded(
                                      flex: ((_paneFlex[visibleTabs[i].id] ?? 1.0) *
                                              1000)
                                          .round(),
                                      child: _buildPaneColumn(
                                        context,
                                        tab: visibleTabs[i],
                                        slot: i + 1,
                                        multiPane: multiPane,
                                        isRightmost: i == visibleTabs.length - 1,
                                        isActive: visibleTabs[i].id == activeId,
                                        peers: _peersFor(
                                          visibleTabs,
                                          excludeId: visibleTabs[i].id,
                                        ),
                                      ),
                                    ),
                                    if (i < dividerCount)
                                      SizedBox(
                                        width: Hairline.thickness,
                                        child: ColoredBox(
                                          color: _activeDivider == i
                                              ? primary
                                              : hairline,
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                              for (var i = 0; i < dividerCount; i++)
                                PositionedDirectional(
                                  start: seamOffsets[i] - 5.5,
                                  top: 0,
                                  bottom: 0,
                                  width: 11,
                                  child: _PaneSplitOverlayHandle(
                                    key: ValueKey('file-pane-divider-$i'),
                                    onActiveChanged: (active) {
                                      final next = active
                                          ? i
                                          : (_activeDivider == i
                                                ? null
                                                : _activeDivider);
                                      if (next != _activeDivider) {
                                        setStateSafe(
                                          () => _activeDivider = next,
                                        );
                                      }
                                    },
                                    onDragDelta: (dx) => _resizeSplit(
                                      leftId: visibleTabs[i].id,
                                      rightId: visibleTabs[i + 1].id,
                                      deltaPx: isRtl ? -dx : dx,
                                      totalWidth: panesWidth,
                                      totalFlex: totalFlex,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
        const _TransferFooterBar(),
      ],
    );
  }

  List<FileWorkspacePeer> _peersFor(
    List<SessionTab<FileSession>> visibleTabs, {
    required String excludeId,
  }) {
    final peers = <FileWorkspacePeer>[];
    for (var i = 0; i < visibleTabs.length; i++) {
      final tab = visibleTabs[i];
      if (tab.id == excludeId) continue;
      final reg = tab.data.registration;
      final refOf = reg?.refOf;
      final path = tab.data.currentPath ?? reg?.pathOf();
      if (refOf == null || path == null || path.isEmpty) continue;
      peers.add(
        FileWorkspacePeer(
          paneId: tab.id,
          slot: i + 1,
          label: tab.name,
          currentPath: path,
          refOf: refOf,
          refresh: reg!.refresh,
        ),
      );
    }
    return peers;
  }

  Widget _buildPaneColumn(
    BuildContext context, {
    required SessionTab<FileSession> tab,
    required int slot,
    required bool multiPane,
    required bool isRightmost,
    required bool isActive,
    required List<FileWorkspacePeer> peers,
  }) {
    final session = tab.data;
    final canSplitMore = _paneIds.length < _kMaxSplitPanes;
    final scheme = Theme.of(context).colorScheme;

    return FileWorkspaceScope(
      paneId: tab.id,
      paneLabel: tab.name,
      isActive: isActive,
      allowExternalDrop: _paneView == null,
      peers: peers,
      onActivate: () => _activateTabById(tab.id),
      onRegister: (reg) {
        final hadRef = session.registration?.refOf != null;
        final hasRef = reg?.refOf != null;
        session.registration = reg;
        // Re-notify peers once a newly opened pane reports its `refOf`.
        if (hadRef != hasRef) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() {});
          });
        }
      },
      onOpenFolderInNewPane: canSplitMore
          ? (dirPath) => _openFolderInNewPane(session, dirPath)
          : null,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _activateTabById(tab.id),
        child: Column(
          children: [
            _FilePaneHeader(
              tab: tab,
              slot: multiPane ? slot : null,
              isActive: isActive,
              showActiveRule: multiPane,
              canSplit: canSplitMore && isRightmost,
              canClosePane: multiPane,
              onTapHeader: () => _activateTabById(tab.id),
              onSplitDuplicate: () =>
                  _openFolderInNewPane(session, session.currentPath),
              onSplitLocal: () => _openLocal(newPane: true),
              onSplitServer: (spi) => _openRemote(spi, newPane: true),
              onClosePane: () => _closePaneSession(tab.id),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(color: scheme.surface),
                child: _buildSessionPage(tab),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionPage(SessionTab<FileSession> tab) {
    final session = tab.data;
    void onPathChanged(String path) {
      session.currentPath = path;
    }

    return switch (session) {
      LocalFileSession() => LocalFilePage(
        key: session.pageKey,
        args: LocalFilePageArgs(
          initDir: session.initPath,
          actionsSink: session.actions,
          onPathChanged: onPathChanged,
        ),
      ),
      ServerFileSession(:final spi) => ServerFilePage(
        key: session.pageKey,
        args: ServerFilePageArgs(
          spi: spi,
          initPath: session.initPath,
          actionsSink: session.actions,
          onPathChanged: onPathChanged,
        ),
      ),
    };
  }

  Widget _buildNarrowSessions() {
    return Scaffold(
      appBar: _tabBar,
      body: SessionTabsView<FileSession>(
        controller: _sessions,
        mayFocus: () => ref.read(currentHomeTabProvider) == AppTab.file,
        leading: _picker,
        builder: (_, tab) => _buildSessionPage(tab),
      ),
    );
  }

  PreferredSizeWidget get _tabBar => PreferredSizeListenBuilder(
    listenable: _sessions,
    preferSize: const Size.fromHeight(SessionTabBar.height),
    builder: () {
      final actions = _sessions.current?.data.actions ?? _noActions;
      return ListenBuilder(
        listenable: actions,
        builder: () => SessionTabBar(
          names: _sessions.names,
          index: _sessions.index,
          leadingIcon: null,
          onTap: _sessions.select,
          onClose: _close,
          detailOf: _sessionPath,
          leadingOf: _sessions.markOf,
          sessionActions: actions.value,
          leadingActions: [_searchAction],
          search: _search,
        ),
      );
    },
  );

  static String _at(String? path) =>
      path == null || path.isEmpty ? '' : ' at $path';

  String? _sessionPath(int index) =>
      _sessions.tabs.elementAtOrNull(index - 1)?.data.currentPath;
}

extension _Sessions on _FileTabPageState {
  void _toggleTransfersOverlay() {
    setStateSafe(() {
      if (_paneView != null) {
        _paneView = null;
      } else {
        _paneView = (ctx) => buildTransfersPaneView(
          ctx,
          () => setStateSafe(() => _paneView = null),
        );
      }
    });
  }

  void _openLocal({bool newPane = false, String? initDir}) => _add(
    preferred: libL10n.device,
    session: LocalFileSession(initPath: initDir),
    newPane: newPane,
  );

  void _openRemote(Spi spi, {bool newPane = false, String? initPath}) => _add(
    preferred: spi.name,
    session: ServerFileSession(spi: spi, initPath: initPath),
    newPane: newPane,
  );

  void _openFolderInNewPane(FileSession source, String? dirPath) {
    switch (source) {
      case LocalFileSession():
        _openLocal(newPane: true, initDir: dirPath);
      case ServerFileSession(:final spi):
        _openRemote(spi, newPane: true, initPath: dirPath);
    }
  }

  void _add({
    required String preferred,
    required FileSession session,
    bool newPane = false,
  }) {
    if (_paneView != null) setStateSafe(() => _paneView = null);
    final activeId = _sessions.current?.id;
    final tab = _sessions.add(preferred: preferred, build: (_, _, _) => session);

    if (newPane && _paneIds.length < _FileTabPageState._kMaxSplitPanes) {
      _paneIds.add(tab.id);
      _paneFlex[tab.id] = 1.0;
    } else if (_paneIds.isEmpty) {
      _paneIds.add(tab.id);
      _paneFlex[tab.id] = 1.0;
    } else if (_split && activeId != null) {
      final slotIdx = _paneIds.indexOf(activeId);
      if (slotIdx >= 0) {
        final prevFlex = _paneFlex[activeId] ?? 1.0;
        _paneIds[slotIdx] = tab.id;
        _paneFlex[tab.id] = prevFlex;
      } else {
        final prevFlex = _paneFlex[_paneIds[0]] ?? 1.0;
        _paneIds[0] = tab.id;
        _paneFlex[tab.id] = prevFlex;
      }
    } else if (!_paneIds.contains(tab.id)) {
      _paneIds[0] = tab.id;
      _paneFlex[tab.id] = 1.0;
    }

    _sessions.select(_sessions.names.indexOf(tab.name));
  }

  void _activateTabById(String tabId) {
    final idx = _sessions.tabs.indexWhere((t) => t.id == tabId);
    if (idx < 0) return;
    final targetIndex = idx + 1;
    if (_sessions.index != targetIndex) {
      _sessions.select(targetIndex);
    }
  }

  void _focusSessionTab(int sessionIndex) {
    if (_paneView != null) setStateSafe(() => _paneView = null);
    final tab = _sessions.tabs.elementAtOrNull(sessionIndex - 1);
    if (tab == null) return;
    if (_split && !_paneIds.contains(tab.id)) {
      final activeId = _sessions.current?.id;
      final slotIdx = activeId == null ? -1 : _paneIds.indexOf(activeId);
      if (slotIdx >= 0) {
        _paneIds[slotIdx] = tab.id;
      } else if (_paneIds.isEmpty) {
        _paneIds.add(tab.id);
      } else {
        _paneIds[0] = tab.id;
      }
      _paneFlex.putIfAbsent(tab.id, () => 1.0);
    }
    _sessions.select(sessionIndex);
  }

  void _showExistingInNewPane(int sessionIndex) {
    if (_paneView != null) setStateSafe(() => _paneView = null);
    final tab = _sessions.tabs.elementAtOrNull(sessionIndex - 1);
    if (tab == null) return;
    if (_paneIds.contains(tab.id)) {
      _sessions.select(sessionIndex);
      return;
    }
    if (_paneIds.length >= _FileTabPageState._kMaxSplitPanes) return;
    setStateSafe(() {
      _paneIds.add(tab.id);
      _paneFlex[tab.id] = 1.0;
    });
    _sessions.select(sessionIndex);
  }

  void _closePaneSession(String tabId) {
    final tab = _sessions.tabs.firstWhereOrNull((t) => t.id == tabId);
    if (tab == null) return;
    final paneIdx = _paneIds.indexOf(tabId);
    final session = tab.data;
    _paneIds.remove(tabId);
    _paneFlex.remove(tabId);
    _activeDivider = null;
    _sessions.remove(tabId);
    if (_paneIds.isEmpty && _sessions.tabs.isNotEmpty) {
      final fallback = _sessions.current ?? _sessions.tabs.first;
      _paneIds.add(fallback.id);
      _paneFlex[fallback.id] = 1.0;
    }
    if (_paneIds.isNotEmpty) {
      final cur = _sessions.current;
      if (cur == null || !_paneIds.contains(cur.id)) {
        final nextIdx = paneIdx > 0
            ? (paneIdx - 1).clamp(0, _paneIds.length - 1)
            : 0;
        _activateTabById(_paneIds[nextIdx]);
      }
    }
    setStateSafe(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
  }

  void _resizeSplit({
    required String leftId,
    required String rightId,
    required double deltaPx,
    required double totalWidth,
    required double totalFlex,
  }) {
    if (totalWidth <= 0 || totalFlex <= 0) return;
    final left = _paneFlex[leftId] ?? 1.0;
    final right = _paneFlex[rightId] ?? 1.0;
    final pair = left + right;
    final df = (deltaPx / totalWidth) * totalFlex;
    final nextLeft = (left + df).clamp(
      _FileTabPageState._kMinPaneFlex,
      pair - _FileTabPageState._kMinPaneFlex,
    );
    setStateSafe(() {
      _paneFlex[leftId] = nextLeft;
      _paneFlex[rightId] = pair - nextLeft;
    });
  }

  void _drainRequests() {
    final pending = ref.read(fileBrowserRequestsProvider);
    if (pending.isEmpty) return;
    ref.read(fileBrowserRequestsProvider.notifier).clear();
    for (final spi in pending) {
      _openRemote(spi);
    }
  }

  Future<void> _close(int index) async {
    final tab = _sessions.tabs.elementAtOrNull(index - 1);
    if (tab == null) return;

    final confirm = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text('${libL10n.close} ${tab.name} ?'),
      actions: Btnx.okReds,
    );
    if (confirm != true || !mounted) return;
    if (!_sessions.tabs.any((t) => t.id == tab.id)) return;
    final session = tab.data;
    _paneIds.remove(tab.id);
    _paneFlex.remove(tab.id);
    _sessions.remove(tab.id);
    if (_paneIds.isEmpty && _sessions.tabs.isNotEmpty) {
      final fallback = _sessions.current ?? _sessions.tabs.first;
      _paneIds.add(fallback.id);
      _paneFlex[fallback.id] = 1.0;
    } else if (_split && _paneIds.isNotEmpty) {
      final cur = _sessions.current;
      if (cur == null || !_paneIds.contains(cur.id)) {
        _activateTabById(_paneIds.first);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => session.dispose());
  }
}

/// What the bar listens to while no browser is open.
final _noActions = ValueNotifier<List<BarAction>>(const []);

extension _Actions on _FileTabPageState {
  BarAction get _searchAction => BarAction(
    icon: Icons.search,
    label: libL10n.search,
    onTap: _search.start,
  );
}

bool _canBrowse(WidgetRef ref, Spi spi) => canTransferTo(ref, spi);

/// Header for one visible pane in the wide multi-pane workspace.
///
/// Exact [CustomAppBar.appBarHeight] + 1px bottom [Hairline] so the top rule
/// runs continuously from the left rail across all open panes, while preserving
/// every backend action published through [FileSession.actions].
final class _FilePaneHeader extends ConsumerWidget {
  const _FilePaneHeader({
    required this.tab,
    required this.slot,
    required this.isActive,
    required this.showActiveRule,
    required this.canSplit,
    required this.canClosePane,
    required this.onTapHeader,
    required this.onSplitDuplicate,
    required this.onSplitLocal,
    required this.onSplitServer,
    required this.onClosePane,
  });

  final SessionTab<FileSession> tab;
  final int? slot;
  final bool isActive;
  final bool showActiveRule;
  final bool canSplit;
  final bool canClosePane;
  final VoidCallback onTapHeader;
  final VoidCallback onSplitDuplicate;
  final VoidCallback onSplitLocal;
  final void Function(Spi spi) onSplitServer;
  final VoidCallback onClosePane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    final servers = ref.watch(serversProvider);
    final browsable = [
      for (final id in servers.serverOrder)
        if (servers.servers[id] case final spi? when _canBrowse(ref, spi)) spi,
    ];

    final leadingMark = SideRowMark(
      selected: isActive,
      size: 22,
      child: switch (tab.data) {
        LocalFileSession() => const Icon(Icons.smartphone, size: 13),
        ServerFileSession(:final spi) =>
          distIcon(spi.id, size: 14) ?? SideInitialMark(label: spi.name),
      },
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTapHeader,
      child: SafeArea(
        bottom: false,
        child: WindowControlsInset(
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: CustomAppBar.appBarHeight,
                    child: LayoutBuilder(
                      builder: (context, cons) {
                        final maxInline = cons.maxWidth >= 440
                            ? 99
                            : cons.maxWidth >= 300
                            ? 2
                            : 0;
                        return Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            11,
                            0,
                            6,
                            0,
                          ),
                          child: Row(
                            children: [
                              if (slot case final s?) ...[
                                _SlotPill(slot: s, active: isActive),
                                const SizedBox(width: 6),
                              ],
                              leadingMark,
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  tab.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: isActive
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              ListenBuilder(
                                listenable: tab.data.actions,
                                builder: () => _buildActionsRow(
                                  context,
                                  tab.data.actions.value,
                                  maxInline: maxInline,
                                ),
                              ),
                              if (canSplit)
                                ContextMenuButton(
                                  tooltip: l10n.workspaceSplitRight,
                                  actions: () => [
                                    ContextMenuAction(
                                      icon: Icons.vertical_split_outlined,
                                      text:
                                          '${l10n.workspaceNewPane} · ${tab.name}',
                                      note: tab.data.currentPath,
                                      onTap: onSplitDuplicate,
                                    ),
                                    ContextMenuAction(
                                      icon: Icons.smartphone,
                                      text: libL10n.device,
                                      onTap: onSplitLocal,
                                    ),
                                    for (final spi in browsable)
                                      ContextMenuAction(
                                        icon: Icons.dns_outlined,
                                        text: spi.name,
                                        onTap: () => onSplitServer(spi),
                                      ),
                                  ],
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.vertical_split_outlined,
                                      size: 17,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              if (canClosePane)
                                Btn.icon(
                                  text: l10n.workspaceClosePane,
                                  icon: const Icon(Icons.close, size: 17),
                                  onTap: onClosePane,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Divider(
                    height: Hairline.thickness,
                    thickness: Hairline.thickness,
                    color: hairline,
                  ),
                ],
              ),
              if (showActiveRule && isActive)
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: 2,
                  child: ColoredBox(color: scheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsRow(
    BuildContext context,
    List<BarAction> rawActions, {
    required int maxInline,
  }) {
    // The transfer queue is global and sits once in the left rail bar; omit
    // per-pane duplicates so every pane bar carries only actions for itself.
    final actions = [
      for (final a in rawActions)
        if (a.key != kFileTransfersActionKey) a,
    ];
    if (actions.length <= maxInline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (final action in actions) action.button()],
      );
    }

    final inline = actions.take(maxInline);
    final overflow = actions.skip(maxInline);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final action in inline) action.button(),
        ContextMenuButton(
          tooltip: libL10n.more,
          actions: () => [
            for (final action in overflow) ?action.menuItem(context),
          ],
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.more_horiz,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Interactive 11px drag strip laid out in a [Stack] overlay directly over a
/// 1px pane seam so hit-testing works across the full 11px width without
/// adding any gap between panes.
final class _PaneSplitOverlayHandle extends StatefulWidget {
  const _PaneSplitOverlayHandle({
    super.key,
    required this.onActiveChanged,
    required this.onDragDelta,
  });

  final ValueChanged<bool> onActiveChanged;
  final ValueChanged<double> onDragDelta;

  @override
  State<_PaneSplitOverlayHandle> createState() =>
      _PaneSplitOverlayHandleState();
}

class _PaneSplitOverlayHandleState extends State<_PaneSplitOverlayHandle> {
  var _hovered = false;
  var _dragging = false;

  void _sync() => widget.onActiveChanged(_hovered || _dragging);

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) {
        _hovered = true;
        _sync();
      },
      onExit: (_) {
        _hovered = false;
        _sync();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          _dragging = true;
          _sync();
        },
        onHorizontalDragUpdate: (d) => widget.onDragDelta(d.delta.dx),
        onHorizontalDragEnd: (_) {
          _dragging = false;
          _sync();
        },
        onHorizontalDragCancel: () {
          _dragging = false;
          _sync();
        },
      ),
    );
  }
}

/// Compact live transfer status bar at the foot of the wide workspace.
///
/// Animated via [Reveal] so opening and clearing slide smoothly without jumping
/// the pane layout, and unmounts completely once closed.
final class _TransferFooterBar extends ConsumerStatefulWidget {
  const _TransferFooterBar();

  @override
  ConsumerState<_TransferFooterBar> createState() => _TransferFooterBarState();
}

final class _TransferFooterBarState extends ConsumerState<_TransferFooterBar> {
  ({
    bool hasActive,
    bool hasError,
    double avgProgress,
    String fileName,
    String routeLabel,
    String countLabel,
  })? _last;

  static String _endpointName(FileRef ref) => switch (ref) {
    LocalFileRef() => libL10n.device,
    SshFileRef(:final spi) => spi.name,
    MonitorFileRef(:final spi) => spi.name,
  };

  @override
  Widget build(BuildContext context) {
    final transfers = ref.watch(fileTransferProvider).transfers;
    final open = transfers.isNotEmpty;
    if (open) {
      final active = [
        for (final t in transfers)
          if (t.status != FileTransferStage.finished && t.error == null) t,
      ];
      final hasActive = active.isNotEmpty;
      final hasError = transfers.any((t) => t.error != null);
      final avgProgress = hasActive
          ? (active.fold<double>(
                      0,
                      (sum, t) => sum + ((t.progress ?? 0) / 100.0),
                    ) /
                    active.length)
                .clamp(0.0, 1.0)
          : 1.0;
      final featured = hasActive ? active.last : transfers.last;
      _last = (
        hasActive: hasActive,
        hasError: hasError,
        avgProgress: avgProgress,
        fileName: featured.fileName,
        routeLabel:
            '${_endpointName(featured.job.from)} → ${_endpointName(featured.job.to)}',
        countLabel: hasActive
            ? '${active.length}/${transfers.length}'
            : '${transfers.length}',
      );
    }

    final snap = _last;
    final scheme = Theme.of(context).colorScheme;
    final hasActive = snap?.hasActive ?? false;
    final hasError = snap?.hasError ?? false;
    final avgProgress = snap?.avgProgress ?? 1.0;
    final dotColor = hasActive
        ? scheme.primary
        : hasError
        ? scheme.error
        : Colors.green;

    return Reveal(
      open: open,
      duration: Durations.short4,
      children: snap == null
          ? const []
          : [
        Divider(
          height: Hairline.thickness,
          thickness: Hairline.thickness,
          color: Hairline.color(context),
        ),
        Material(
          color: scheme.surface,
          child: InkWell(
            onTap: open ? () => showTransfers(context) : null,
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 8, 0),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      libL10n.mission,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: hasError && !hasActive
                            ? scheme.error
                            : scheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1.5,
                      ),
                      decoration: ShapeDecoration(
                        shape: const StadiumBorder(),
                        color: hasActive
                            ? scheme.primaryContainer
                            : hasError
                            ? scheme.errorContainer
                            : scheme.surfaceContainer,
                      ),
                      child: Text(
                        snap.countLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: hasActive
                              ? scheme.onPrimaryContainer
                              : hasError
                              ? scheme.onErrorContainer
                              : scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              snap.fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              snap.routeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasActive) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 84,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: avgProgress,
                            minHeight: 4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${(avgProgress * 100).round()}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: scheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                    ] else ...[
                      Btn.icon(
                        text: libL10n.clear,
                        padding: const EdgeInsets.all(5),
                        icon: Icon(
                          Icons.close,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        onTap: open
                            ? () => ref
                                  .read(fileTransferProvider.notifier)
                                  .clearFinished()
                            : null,
                      ),
                    ],
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Scheme A left sidebar matching the Terminal and Snippet tabs: compact
/// `SearchPill` bar + 1px hairline, `Browsing` open-pane list with slot badges,
/// horizontal `TagOptionChip` strip, and `StatusSideTile` server list with
/// privacy-preserving hover address and 1-click split button.
final class _FileSideRail extends ConsumerWidget {
  const _FileSideRail({
    required this.sessions,
    required this.visiblePaneIds,
    required this.search,
    required this.tag,
    required this.canSplitMore,
    required this.transfersOpen,
    required this.onToggleTransfers,
    required this.onLocal,
    required this.onServer,
    required this.onFocusTab,
    required this.onShowInNewPane,
    required this.onClose,
  });

  final SessionTabsController<FileSession> sessions;
  final List<String> visiblePaneIds;
  final InlineSearchController search;
  final ValueNotifier<String> tag;
  final bool canSplitMore;
  final bool transfersOpen;
  final VoidCallback onToggleTransfers;
  final void Function(bool newPane) onLocal;
  final void Function(Spi spi, bool newPane) onServer;
  final void Function(int index) onFocusTab;
  final void Function(int index) onShowInNewPane;
  final void Function(int index) onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(serversProvider);
    final tagRegistry = ref.watch(tagRegistryProvider(TagScope.server));
    final transfers = ref.watch(fileTransferProvider).transfers;
    final activeTransferCount = transfers
        .where((t) => t.status != FileTransferStage.finished && t.error == null)
        .length;
    final hasTransferError = transfers.any((t) => t.error != null);
    final browsable = [
      for (final id in state.serverOrder)
        if (state.servers[id] case final spi? when _canBrowse(ref, spi)) spi,
    ];

    return ListenBuilder(
      listenable: Listenable.merge([sessions, search, tag]),
      builder: () {
        final needle = search.needle;
        final activeTag = tagRegistry.resolveFilter(tag.value);

        final tagCounts = <String, int>{};
        var ungroupedCount = 0;
        for (final spi in browsable) {
          final itemTags = spi.tags;
          if (itemTags == null || itemTags.isEmpty) {
            ungroupedCount++;
          } else {
            for (final t in itemTags.toSet()) {
              tagCounts[t] = (tagCounts[t] ?? 0) + 1;
            }
          }
        }
        final visibleTags = <String>[
          ...tagRegistry.enabledNames,
          for (final t in tagCounts.keys)
            if (tagRegistry.isEnabled(t) &&
                !tagRegistry.enabledNames.contains(t))
              t,
          if (!isAllTagFilter(activeTag) &&
              !isUngroupedTagFilter(activeTag) &&
              !tagRegistry.enabledNames.contains(activeTag) &&
              !tagCounts.containsKey(activeTag))
            activeTag,
        ];
        final showUngrouped =
            tagRegistry.hasUngroupedFilter &&
            (isUngroupedTagFilter(activeTag) ||
                (ungroupedCount > 0 &&
                    (visibleTags.isNotEmpty ||
                        ungroupedCount < browsable.length)));
        final showTagStrip =
            visibleTags.isNotEmpty ||
            showUngrouped ||
            tagRegistry.entries.isNotEmpty;

        final filtered = [
          for (final spi in browsable)
            if (matchesTagFilter(activeTag, spi.tags))
              if (needle.isEmpty ||
                  spi.name.toLowerCase().contains(needle) ||
                  spi.displayAddr.toLowerCase().contains(needle))
                spi,
        ];
        final scheme = Theme.of(context).colorScheme;
        final multiPane = visiblePaneIds.length > 1;
        final showDevice = needle.isEmpty && isAllTagFilter(activeTag);

        return Scaffold(
          appBar: CustomAppBar(
            title: SearchPill(
              controller: search.text,
              hint: libL10n.search,
              compact: true,
              onChanged: (v) => search.value = v.isEmpty ? null : v,
            ),
            actions: [
              if (!showTagStrip)
                Btn.icon(
                  text: l10n.tagManage,
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 17,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () => unawaited(
                    showTagManagerSheet(context, scope: TagScope.server),
                  ),
                ),
              _GlobalTransfersButton(
                activeCount: activeTransferCount,
                hasError: hasTransferError,
                selected: transfersOpen,
                onTap: onToggleTransfers,
              ),
              const SizedBox(width: 4),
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
          body: ListView(
            padding: context.padBottom(const EdgeInsets.fromLTRB(8, 8, 8, 16)),
            children: [
              if (sessions.tabs.isNotEmpty) ...[
                GroupTitle(
                  libL10n.browsing,
                  right: '${sessions.tabs.length}',
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                ),
                for (var i = 0; i < sessions.tabs.length; i++)
                  _buildOpenSessionTile(
                    context,
                    tab: sessions.tabs[i],
                    sessionIndex: i + 1,
                    multiPane: multiPane,
                  ),
              ],
              if (showDevice) ...[
                GroupTitle(
                  libL10n.device,
                  padding: EdgeInsets.fromLTRB(
                    8,
                    sessions.tabs.isEmpty ? 2 : 12,
                    8,
                    6,
                  ),
                ),
                StatusSideTile(
                  title: libL10n.device,
                  leadingWidth: 24,
                  leading: const SideRowMark(
                    child: Icon(Icons.smartphone, size: 14),
                  ),
                  trailingAction: canSplitMore
                      ? SideHoverButton(
                          icon: Icons.vertical_split_outlined,
                          tooltip: l10n.workspaceSplitRight,
                          onTap: () => onLocal(true),
                        )
                      : null,
                  showTrailingActionOnHover: true,
                  outerPadding: const EdgeInsets.only(bottom: 2),
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    9,
                    7,
                    6,
                    7,
                  ),
                  useSidebarTheme: true,
                  onTap: () => onLocal(false),
                  onMenu: (pos) => showContextMenu(
                    context,
                    [
                      ContextMenuAction(
                        icon: Icons.folder_open_outlined,
                        text: l10n.workspaceIntoFocused,
                        onTap: () => onLocal(false),
                      ),
                      if (canSplitMore)
                        ContextMenuAction(
                          icon: Icons.vertical_split_outlined,
                          text: l10n.workspaceNewPane,
                          onTap: () => onLocal(true),
                        ),
                    ],
                    title: pos == null ? libL10n.device : null,
                    at: pos,
                  ),
                ),
              ],
              GroupTitle(
                libL10n.servers,
                right: '${filtered.length}',
                padding: EdgeInsets.fromLTRB(
                  8,
                  (sessions.tabs.isEmpty && !showDevice) ? 2 : 12,
                  8,
                  6,
                ),
              ),
              if (showTagStrip)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 6,
                      children: [
                        TagOptionChip(
                          label: libL10n.all,
                          showHashPrefix: false,
                          compact: true,
                          selected: isAllTagFilter(activeTag),
                          onTap: () => tag.value = TagSwitcher.kDefaultTag,
                        ),
                        for (final t in visibleTags)
                          TagOptionChip(
                            label: t,
                            showHashPrefix: false,
                            compact: true,
                            selected: t == activeTag,
                            onTap: () => tag.value = t,
                          ),
                        if (showUngrouped)
                          TagOptionChip(
                            label: l10n.ungrouped,
                            leadingIcon: Icons.label_off_outlined,
                            showHashPrefix: false,
                            compact: true,
                            selected: isUngroupedTagFilter(activeTag),
                            onTap: () => tag.value = kUngroupedTag,
                          ),
                        Btn.icon(
                          text: l10n.tagManage,
                          icon: Icon(
                            Icons.tune_rounded,
                            size: 15,
                            color: scheme.onSurfaceVariant,
                          ),
                          onTap: () => unawaited(
                            showTagManagerSheet(
                              context,
                              scope: TagScope.server,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: EmptyPane(
                    icon: needle.isEmpty ? Icons.dns_outlined : Icons.search_off,
                    label: needle.isEmpty ? null : needle,
                  ),
                )
              else
                for (final spi in filtered) _buildServerRow(context, spi),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOpenSessionTile(
    BuildContext context, {
    required SessionTab<FileSession> tab,
    required int sessionIndex,
    required bool multiPane,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final selected = sessions.index == sessionIndex;
    final slotIdx = visiblePaneIds.indexOf(tab.id);
    final isVisible = slotIdx >= 0;

    final mark = switch (tab.data) {
      LocalFileSession() => const Icon(Icons.smartphone, size: 14),
      ServerFileSession(:final spi) =>
        distIcon(spi.id, size: 15) ?? SideInitialMark(label: spi.name),
    };
    final ok = scheme.brightness == Brightness.dark
        ? const Color(0xFF34D399)
        : const Color(0xFF15803D);

    return ValBuilder(
      listenable: tab.data.pathNotifier,
      builder: (path) => StatusSideTile(
        key: ValueKey('open-${tab.id}'),
        title: tab.name,
        subtitle: path,
        monoSubtitle: true,
        leadingWidth: 24,
        leading: SideRowMark(
          selected: selected,
          badge: SideMarkDot(color: ok, ringed: false),
          child: mark,
        ),
        inlineBadge: multiPane && isVisible
            ? _SlotPill(slot: slotIdx + 1, active: selected)
            : null,
        trailingAction: SideHoverButton(
          icon: Icons.close,
          tooltip: libL10n.close,
          destructive: true,
          onTap: () => onClose(sessionIndex),
        ),
        showTrailingActionOnHover: true,
        showTrailingActionWhenSelected: true,
        liveBarColor: selected ? scheme.primary : null,
        outerPadding: const EdgeInsets.only(bottom: 2),
        contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 7, 6, 7),
        useSidebarTheme: true,
        selected: selected,
        onTap: () => onFocusTab(sessionIndex),
        onMenu: (pos) => showContextMenu(
          context,
          [
            if (!isVisible && canSplitMore)
              ContextMenuAction(
                icon: Icons.vertical_split_outlined,
                text: l10n.workspaceNewPane,
                onTap: () => onShowInNewPane(sessionIndex),
              ),
            ContextMenuAction(
              icon: Icons.close,
              text: libL10n.close,
              destructive: true,
              onTap: () => onClose(sessionIndex),
            ),
          ],
          title: pos == null ? tab.name : null,
          at: pos,
        ),
      ),
    );
  }

  Widget _buildServerRow(BuildContext context, Spi spi) {
    return StatusSideTile(
      key: ValueKey('srv-${spi.id}'),
      title: spi.name,
      subtitle: spi.displayAddr,
      monoSubtitle: true,
      revealSubtitleOnHover: !spi.local,
      leadingWidth: 24,
      leading: SideRowMark(
        child: distIcon(spi.id, size: 15) ?? SideInitialMark(label: spi.name),
      ),
      trailingAction: canSplitMore
          ? SideHoverButton(
              icon: Icons.vertical_split_outlined,
              tooltip: l10n.workspaceSplitRight,
              onTap: () => onServer(spi, true),
            )
          : null,
      showTrailingActionOnHover: true,
      outerPadding: const EdgeInsets.only(bottom: 2),
      contentPadding: const EdgeInsetsDirectional.fromSTEB(9, 7, 6, 7),
      useSidebarTheme: true,
      onTap: () => onServer(spi, false),
      onMenu: (pos) => showContextMenu(
        context,
        [
          ContextMenuAction(
            icon: Icons.folder_open_outlined,
            text: l10n.workspaceIntoFocused,
            onTap: () => onServer(spi, false),
          ),
          if (canSplitMore)
            ContextMenuAction(
              icon: Icons.vertical_split_outlined,
              text: l10n.workspaceNewPane,
              onTap: () => onServer(spi, true),
            ),
        ],
        title: pos == null ? spi.name : null,
        at: pos,
      ),
    );
  }
}

final class _GlobalTransfersButton extends StatelessWidget {
  const _GlobalTransfersButton({
    required this.activeCount,
    required this.hasError,
    required this.selected,
    required this.onTap,
  });

  final int activeCount;
  final bool hasError;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected
        ? scheme.onPrimaryContainer
        : hasError && activeCount == 0
        ? scheme.error
        : activeCount > 0
        ? scheme.primary
        : scheme.onSurfaceVariant;

    return Tooltip(
      message: libL10n.mission,
      child: Hover(
        builder: (hovered) => Material(
          color: selected
              ? scheme.primaryContainer
              : hovered
              ? scheme.surfaceContainerHigh
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: activeCount > 0 ? 7 : 6,
                vertical: 5,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.downloading, size: 17, color: fg),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 4),
                    Text(
                      '$activeCount',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _SlotPill extends StatelessWidget {
  const _SlotPill({required this.slot, required this.active});

  final int slot;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: active ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '#$slot',
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The first tab on narrow viewports: pick somewhere to browse.
class _PickPage extends ConsumerWidget {
  const _PickPage({
    required this.search,
    required this.onLocal,
    required this.onServer,
  });

  final InlineSearchController search;
  final VoidCallback onLocal;
  final void Function(Spi spi) onServer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(serversProvider);

    return ListenBuilder(
      listenable: search,
      builder: () {
        final needle = search.needle;
        final found = [
          for (final id in state.serverOrder)
            if (state.servers[id] case final spi? when _canBrowse(ref, spi))
              if (needle.isEmpty ||
                  spi.name.toLowerCase().contains(needle) ||
                  spi.displayAddr.toLowerCase().contains(needle))
                spi,
        ];

        if (needle.isNotEmpty && found.isEmpty) {
          return EmptyPane(icon: Icons.search_off, label: needle);
        }

        return MasonryList(
          columnWidth: _kColumnWidth,
          children: [
            if (needle.isEmpty)
              CardTile(
                icon: Icons.smartphone,
                title: libL10n.device,
                subtitle: Paths.file,
                onTap: onLocal,
              ),
            for (final spi in found)
              CardTile(
                key: ValueKey(spi.id),
                leading: distIcon(spi.id, size: 24),
                title: spi.name,
                subtitle: spi.displayAddr,
                onTap: () => onServer(spi),
              ),
          ],
        );
      },
    );
  }
}

const _kColumnWidth = 300.0;

extension on SessionTabsController<FileSession> {
  String? _serverIdAt(int index) =>
      switch (tabs.elementAtOrNull(index - 1)?.data) {
        ServerFileSession(:final spi) => spi.id,
        _ => null,
      };

  Widget? markOf(int index) => switch (_serverIdAt(index)) {
    final id? => distIcon(id, size: kSideMarkSize),
    null => null,
  };
}
