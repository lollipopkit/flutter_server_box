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

part 'tab_pane.dart';
part 'tab_rail.dart';
part 'tab_transfers.dart';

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
          backend: reg!.backend,
          refOf: refOf,
          refresh: reg.refresh,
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
        final prev = session.registration;
        session.registration = reg;
        // Re-notify peers once a pane reports or loses its `refOf`, or opens
        // another backend: a peer holding the old one would act on a closed
        // connection.
        if ((prev?.refOf != null) != (reg?.refOf != null) ||
            !identical(prev?.backend, reg?.backend)) {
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
