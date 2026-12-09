part of 'tab.dart';

/// Full screen: entered by turning a phone to landscape (the `fullScreen`
/// setting) or from the bar's button, where it takes the window as well.
extension _FullScreen on _ServerPageState {
  Widget _buildFullScreen({required bool manual}) {
    _publishImmersive(true);
    final burnIn = Stores.setting.fullScreenJitter.fetch();
    // Every wrapper is there whether it acts or not, so switching burn-in or
    // entering by the button keeps the pager and the cards as they are.
    return Material(
      type: MaterialType.transparency,
      child: PopScope(
        canPop: !(manual && BackScope.of(context)),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && manual) _fullScreen.exit();
        },
        child: CallbackShortcuts(
          bindings: {
            if (manual)
              const SingleActivator(LogicalKeyboardKey.escape):
                  _fullScreen.exit,
          },
          child: Focus(
            focusNode: _fullScreen.focusNode,
            child: ServerFullScreenTheme.burnIn(
              context,
              on: burnIn,
              // Never split: there is no list here for a detail to sit
              // beside.
              child: _ServerOpenRequest(
                split: false,
                onOpen: _openRequestedServer,
                child: ListenableBuilder(
                  listenable: Listenable.merge([_fullScreen.barVisible, _tag]),
                  builder: (context, _) {
                    final order = _fullScreenOrder();
                    return GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () => _fullScreen.barVisible.value =
                          !_fullScreen.barVisible.value,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ValueListenableBuilder<Offset>(
                            valueListenable: _fullScreen.offset,
                            builder: (context, offset, child) => Padding(
                              padding: const EdgeInsets.all(
                                FullScreenController.burnInShift,
                              ),
                              child: Transform.translate(
                                offset: offset,
                                child: child,
                              ),
                            ),
                            // Clear of the bar while it is showing, so it
                            // covers nothing.
                            child: AnimatedPadding(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              padding: EdgeInsets.only(
                                top: _fullScreen.barVisible.value
                                    ? ServerFullScreenBar.height
                                    : 0,
                              ),
                              child: SafeArea(child: _buildFullScreenBody(order)),
                            ),
                          ),
                          if (_fullScreen.barVisible.value)
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: _buildFullScreenBar(order, manual: manual),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The servers in the tag picked, in the order of the settings.
  List<String> _fullScreenOrder() {
    final state = ref.watch(serversProvider);
    final tag = _tag.value;
    if (isAllTagFilter(tag)) return state.serverOrder;
    return [
      for (final id in state.serverOrder)
        if (matchesTagFilter(tag, state.servers[id]?.tags)) id,
    ];
  }

  Widget _buildFullScreenBody(List<String> order) {
    if (order.isEmpty) {
      _fullScreen.clearPager();
      return Center(child: Text(libL10n.empty, textAlign: TextAlign.center));
    }
    if (_fullScreen.showsAllFor(context)) return _buildFullScreenAll(order);
    return _buildFullScreenOne(order);
  }

  Widget _buildFullScreenOne(List<String> order) {
    _fullScreen.syncSelection(order);
    final controller = _fullScreen.pageControllerFor(order);
    return PageView.builder(
      controller: controller,
      key: ValueKey(order.join(',')),
      itemCount: order.length,
      onPageChanged: (idx) => _fullScreen.onPageChanged(idx, order),
      itemBuilder: (_, idx) {
        final id = order[idx];
        return KeyedSubtree(
          key: ValueKey(id),
          child: RepaintBoundary(
            child: Consumer(
              builder: (context, ref, _) {
                final srv = ref.watch(serverProvider(id));
                if (!serverCardHasBody(srv)) {
                  return Center(
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: 495,
                        child: _fullScreenCard(context, srv, toOne: false),
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.all(11),
                  child: GestureDetector(
                    onLongPress: () => _onLongPressCard(context, srv),
                    onSecondaryTapUp: (d) =>
                        _onLongPressCard(context, srv, at: d.globalPosition),
                    child: ServerFullScreenOne(
                      srv: srv,
                      promoted: _promotedOf(id),
                      onPromote: (kind) => _promote(id, kind),
                      onOpen: () => _onTapCard(context, srv, inPlace: false),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildFullScreenAll(List<String> order) {
    return LayoutBuilder(
      builder: (context, cons) {
        final n = serverFullScreenColumns(cons.maxWidth - 34);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var c = 0; c < n; c++)
                Expanded(
                  child: Column(
                    children: [
                      for (var i = c; i < order.length; i += n)
                        RepaintBoundary(
                          child: Consumer(
                            builder: (context, ref, _) => _fullScreenCard(
                              context,
                              ref.watch(serverProvider(order[i])),
                              toOne: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// A server's card; [toOne] makes a tap show it alone rather than open it.
  Widget _fullScreenCard(
    BuildContext context,
    ServerState srv, {
    required bool toOne,
  }) {
    final id = srv.spi.id;
    return ServerCard(
      key: ValueKey(id),
      srv: srv,
      promoted: _promotedOf(id),
      onPromote: (kind) => _promote(id, kind),
      expanded: ServerCardExpanded.reader(id),
      onToggleExpanded: () => _toggleExpanded(id),
      onTap: () => toOne && serverCardHasBody(srv)
          ? _fullScreen.showOne(id)
          : _onTapCard(context, srv, inPlace: false),
      onLongPress: () => _onLongPressCard(context, srv),
      highlighted: 'srv:$id' == _menuId,
    ).onSecondary((at) => _onLongPressCard(context, srv, at: at));
  }

  Widget _buildFullScreenBar(List<String> order, {required bool manual}) {
    final all = _fullScreen.showsAllFor(context);
    final Widget leading;
    if (all) {
      leading = Row(
        children: [
          Flexible(
            child: Text(
              isAllTagFilter(_tag.value)
                  ? l10n.fullScreenAllServers
                  : isUngroupedTagFilter(_tag.value)
                  ? l10n.ungrouped
                  : '#${_tag.value}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ),
          UIs.width13,
          Consumer(
            builder: (_, ref, _) {
              var connected = 0;
              for (final id in order) {
                if (ref.watch(
                  serverProvider(
                    id,
                  ).select((s) => s.conn == ServerConn.finished),
                )) {
                  connected++;
                }
              }
              return Text(
                l10n.fullScreenConnectedFmt(connected, order.length),
                style: UIs.text13Grey.copyWith(fontFeatures: kTabularFigures),
              );
            },
          ),
        ],
      );
    } else {
      final seen = _fullScreen.seenId;
      final at = seen == null ? -1 : order.indexOf(seen);
      leading = at < 0
          ? UIs.placeholder
          : SessionSwitcherLabel(
              name: ref.read(serversProvider).servers[seen]?.name ?? seen!,
              position: at + 1,
              total: order.length,
              icon: BoxIcons.bx_server,
              onTap: () => _pickFullScreenServer(order, seen!),
            );
    }
    return ServerFullScreenBar(
      leading: leading,
      actions: [
        if (all) ...[
          ServerFullScreenAction(
            icon: MingCute.hashtag_line,
            label: libL10n.tag,
            onTap: () => _showTagSheet(includeKinds: false),
          ),
          ServerFullScreenAction(
            icon: Icons.crop_landscape,
            label: l10n.fullScreenOneServer,
            onTap: () => _fullScreen.showOne(null),
          ),
        ] else
          ServerFullScreenAction(
            icon: Icons.grid_view,
            label: l10n.fullScreenAllServers,
            onTap: _fullScreen.showAllServers,
          ),
        ServerFullScreenAction(
          icon: Icons.settings,
          label: libL10n.setting,
          onTap: () => ref.read(settingsRequestProvider.notifier).go(),
        ),
        if (manual)
          ServerFullScreenAction(
            icon: Icons.fullscreen_exit,
            label: l10n.fullScreenExit,
            onTap: _fullScreen.exit,
          ),
      ],
    );
  }

  Future<void> _pickFullScreenServer(List<String> order, String current) async {
    final picked = await showServerSwitcher(
      context,
      ids: order,
      current: current,
    );
    if (picked == null || !mounted) return;
    _fullScreen.jumpToId(order, picked);
  }
}
