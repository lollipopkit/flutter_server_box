part of 'file_browser.dart';

/// The browser's bars, list and drop target.
extension _Widgets on _FileBrowserPageState {
  /// The address bar, and the whole of the bottom.
  ///
  /// It used to be a path with a row of buttons under it — back, home, add,
  /// go-to, upload — most of which said what the toolbar already said: `add`
  /// is the `+` in the app bar and the right-click menu, and the only `upload`
  /// any backend put here is in that same menu. Go-to was a button for typing
  /// a path, next to the path, which is where a browser puts the same thing
  /// without needing a button at all.
  ///
  /// So the path became the control. Back and home stay beside it because they
  /// are what an address bar carries — they name where to go, which is what
  /// the bar is about — and neither has anywhere else to be: the app bar is
  /// full on a phone, and a history that can only be walked with the backspace
  /// key is no history on a touchscreen.
  Widget _buildBottom() {
    if (_selecting) return _buildSelectionBar();

    final scheme = Theme.of(context).colorScheme;
    final canBack = _path.canGoBack;

    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              color: Hairline.color(context),
            ),
            SizedBox(
              height: CustomAppBar.appBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    if (!widget.args.isPickDir) ...[
                      Btn.icon(
                        text: l10n.back,
                        icon: Icon(
                          Icons.arrow_back,
                          size: 18,
                          color: canBack
                              ? null
                              : scheme.onSurface.withValues(alpha: 0.38),
                        ),
                        onTap: canBack
                            ? () {
                                if (_path.goBack()) refresh();
                              }
                            : null,
                      ),
                      if (widget.args.homePath case final home?)
                        Btn.icon(
                          text: l10n.homeDir,
                          icon: const Icon(Icons.home_outlined, size: 18),
                          onTap: () => goTo(home),
                        ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(child: _buildPathBar()),
                    // Picking ends here and nowhere else: the caller asked for
                    // a path back, and this is the only thing that returns one.
                    if (widget.args.isPickDir) ...[
                      const SizedBox(width: 4),
                      Btn.icon(
                        text: libL10n.ok,
                        icon: const Icon(Icons.done, size: 18),
                        onTap: () => context.pop(_path.path),
                      ),
                    ] else
                      const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Editable path pill styled by [ComponentStyles.search] to match
  /// [SearchPill] and the rest of the app's bar fields.
  Widget _buildPathBar() {
    return ListenableBuilder(
      listenable: _pathFocus,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final style = ComponentStyles.of(context).search;
        final focused = _pathFocus.hasFocus;
        final focusSide = BorderSide(
          color: scheme.primary.withValues(alpha: 0.55),
          width: 1.2,
        );
        final shape = focused
            ? (style.radius == null
                  ? StadiumBorder(side: focusSide)
                  : RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(style.radius!),
                      side: focusSide,
                    ))
            : style.shape(const StadiumBorder());
        final textStyle = TextStyle(
          fontSize: 12.5,
          height: 1,
          color: style.textColor,
        );

        return Container(
          height: style.height ?? 30,
          padding:
              style.padding ??
              const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 0),
          alignment: Alignment.centerLeft,
          decoration: ShapeDecoration(
            shape: shape,
            color: style.backgroundColor ?? scheme.surfaceContainer,
          ),
          child: RawAutocomplete<String>(
            textEditingController: _pathCtrl,
            focusNode: _pathFocus,
            optionsBuilder: _pathOptions,
            // Upwards, because this bar is the foot of the page.
            optionsViewOpenDirection: OptionsViewOpenDirection.up,
            onSelected: _gotoTyped,
            fieldViewBuilder: (context, controller, node, onSubmit) => Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: MergeSemantics(
                    child: Semantics(
                      label: libL10n.path,
                      child: TextField(
                        key: FileBrowserPage.pathFieldKey,
                        controller: controller,
                        focusNode: node,
                        maxLines: 1,
                        textInputAction: TextInputAction.go,
                        onSubmitted: _gotoTyped,
                        style: textStyle,
                        strutStyle: StrutStyle.disabled,
                        decoration: bareInputDecoration(isCollapsed: true),
                      ),
                    ),
                  ),
                ),
                if (widget.args.pathTrailing case final trailing?) ...[
                  const SizedBox(width: 6),
                  trailing,
                ],
              ],
            ),
            optionsViewBuilder: (context, onSelected, options) =>
                _buildPathOptions(context, onSelected, options),
          ),
        );
      },
    );
  }

  /// The completions, above the bar and over whatever is behind it.
  ///
  /// Where it goes is settled outside this: the field is the anchor, and the
  /// framework hands this builder a box as wide as the field and as tall as
  /// the space in the chosen direction, with the keyboard already taken off.
  /// So this only has to say what a row looks like, and how much of that space
  /// to take — a list that could grow to the top of the window would cover the
  /// directory it is completing against.
  ///
  /// Its own rather than the Material default, which is a flat rectangle: this
  /// sits over a rounded card, and a corner is the cheapest way to say the two
  /// belong together.
  Widget _buildPathOptions(
    BuildContext context,
    void Function(String) onSelected,
    Iterable<String> options,
  ) {
    final shown = options.toList();
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(11),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ListView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          itemCount: shown.length,
          itemBuilder: (_, index) {
            final option = shown[index];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.folder_outlined, size: 18),
              title: Text(option, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onSelected(option),
              // The other half of picking one: put it in the field and stay
              // there. Tapping the row goes to that directory, which is what
              // is wanted when it is the destination — and is not, when it is
              // one level of a path still being typed.
              trailing: IconButton(
                tooltip: libL10n.edit,
                // Points back at the field, which is where the text goes.
                icon: const Icon(Icons.north_west, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: () => _fillPath(option),
              ),
            );
          },
        ),
      ),
    );
  }

  /// What replaces the bottom row while entries are picked out.
  ///
  /// In place of it rather than beside it: nothing in the ordinary row acts on
  /// a selection, and leaving them both on screen would put "new folder" next
  /// to "delete 9 files".
  Widget _buildSelectionBar() {
    final entries = _selectedEntries;
    final workspace = FileWorkspaceScope.of(context);
    final peers = workspace?.peers ?? const <FileWorkspacePeer>[];
    final refOf = widget.args.refOf;
    final dragEntries = refOf == null
        ? const <FileDragEntry>[]
        : [
            for (final e in entries)
              FileDragEntry(
                name: e.name,
                fullPath: _fullPath(e),
                isDir: e.isDir,
              ),
          ];

    final scheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Divider(
              height: Hairline.thickness,
              thickness: Hairline.thickness,
              color: Hairline.color(context),
            ),
            SizedBox(
              height: CustomAppBar.appBarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Btn.icon(
                      text: libL10n.cancel,
                      icon: const Icon(Icons.close, size: 18),
                      onTap: _clearSelection,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: scheme.primaryContainer,
                          ),
                          child: Text(
                            l10n.selected(entries.length),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (refOf != null && peers.isNotEmpty)
                      ContextMenuButton(
                        tooltip: l10n.sendTo,
                        actions: () => [
                          for (final peer in peers) ...[
                            ContextMenuAction(
                              icon: Icons.copy_all_outlined,
                              text:
                                  '${libL10n.copy} → #${peer.slot} ${peer.label}',
                              note: peer.currentPath,
                              onTap: () => unawaited(
                                _transferToPeer(
                                  dragEntries,
                                  refOf,
                                  peer,
                                  move: false,
                                ),
                              ),
                            ),
                            ContextMenuAction(
                              icon: Icons.drive_file_move_outline,
                              text:
                                  '${l10n.move} → #${peer.slot} ${peer.label}',
                              note: peer.currentPath,
                              onTap: () => unawaited(
                                _transferToPeer(
                                  dragEntries,
                                  refOf,
                                  peer,
                                  move: true,
                                ),
                              ),
                            ),
                          ],
                        ],
                        child: Padding(
                          padding: const EdgeInsets.all(7),
                          child: Icon(
                            Icons.copy_all_outlined,
                            size: 18,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    if (refOf != null)
                      Btn.icon(
                        text: l10n.sendTo,
                        icon: const Icon(
                          Icons.drive_file_move_outline,
                          size: 18,
                        ),
                        onTap: () => _sendAll(entries, refOf),
                      ),
                    Btn.icon(
                      text: libL10n.delete,
                      icon: Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: UIs.textRed.color,
                      ),
                      onTap: () => _deleteAll(entries),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Dropping files from the system onto the listing.
  ///
  /// The gesture a desktop file manager is for. It arrives as native paths, so
  /// the source is always this device — which is exactly a `LocalFileRef`, and
  /// so an ordinary transfer rather than a second kind of copy.
  ///
  /// Only where the browser can say what a path here is called: without
  /// [FileBrowserArgs.refOf] there is no destination to name.
  Widget _wrapDropTarget(Widget child) {
    final targetRefOf = widget.args.refOf;
    if (targetRefOf == null || _isPicking) return child;
    final workspace = FileWorkspaceScope.of(context);
    final allowExternalDrop =
        (workspace?.allowExternalDrop ?? true) &&
        TickerMode.valuesOf(context).enabled;

    bool canAcceptInto(FileDragPayload payload, String dir) =>
        payload.entries.any(
          (e) => canTransferEntry(
            payload.sourceRefOf(e.fullPath),
            targetRefOf(BrowsePath.join(dir, e.name)),
            isDir: e.isDir,
          ),
        );

    final withInAppDrop = workspace == null
        ? child
        : DragTarget<FileDragPayload>(
            onWillAcceptWithDetails: (details) =>
                details.data.sourcePaneId != workspace.paneId &&
                canAcceptInto(details.data, _path.path),
            onAcceptWithDetails: (details) {
              final move = HardwareKeyboard.instance.isAltPressed;
              unawaited(
                _acceptDrop(details.data, targetDir: _path.path, move: move),
              );
            },
            builder: (context, candidates, _) => Stack(
              fit: StackFit.expand,
              children: [
                child,
                if (candidates.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _PaneDropOverlay(
                        targetLabel:
                            '${workspace.paneLabel} · ${_displayPath(_path.path)}',
                      ),
                    ),
                  ),
              ],
            ),
          );

    return DropTarget(
      enable: allowExternalDrop,
      onDragDone: (details) => _onDropped(details.files),
      onDragEntered: (_) {
        _dropping.value = true;
        DropZones.enter(this);
      },
      onDragExited: (_) {
        _dropping.value = false;
        DropZones.leave(this);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          withInAppDrop,
          Positioned.fill(
            child: IgnorePointer(
              child: _dropping.listenVal((active) {
                if (!active) return UIs.placeholder;
                return _DropOverlayView(
                  pillText: '${libL10n.add} → ${_displayPath(_path.path)}',
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    final staleEntries = _loadedPath == _path.path ? _loadedEntries : null;
    return FutureWidget(
      future: _entries,
      // Keep the current directory rendered during in-place refreshes (e.g.
      // after dropping a file or mutating an entry) so the list never blinks
      // blank; new directories still use `DelayedLoading`.
      loading: staleEntries != null
          ? _buildEntriesView(staleEntries)
          : const DelayedLoading(),
      error: (e, _) => _buildError(e),
      success: (entries) => _buildEntriesView(entries ?? const []),
    );
  }

  Widget _buildEntriesView(List<FileEntry> entries) {
    return ListenBuilder(
      listenable: Listenable.merge([_sort, _search]),
      builder: () {
        final sorted = _sorted(entries, _sort.value);
        final needle = _search.needle;
        if (needle.isEmpty) return _buildListView(sorted);

        // The same visibility rule the listing uses. Searching the raw
        // listing meant a query could surface — and open — the dotfiles the
        // user had asked not to see, which is a filter that only holds until
        // someone types.
        final hidden = Stores.setting.showHiddenFiles.fetch();
        final found = [
          for (final entry in sorted)
            if (hidden || !entry.name.startsWith('.'))
              if (entry.name.toLowerCase().contains(needle)) entry,
        ];
        if (found.isEmpty) {
          return EmptyMark(icon: Icons.search_off, label: needle);
        }
        return _buildListView(found);
      },
    );
  }

  /// What a directory that would not open says.
  ///
  /// The same shape the container page uses for a runtime it could not reach:
  /// a heading someone can act on, the machine's own words underneath, and a
  /// way to try again. A raw exception centred on the page told the user the
  /// path they were already looking at.
  ///
  /// No second button for the folder that is gone: the bottom bar is still on
  /// screen, and back, home and goto are all there.
  Widget _buildError(Object? error) {
    final issue = classifyFileError(error);
    return PageIssueView(
      title: switch (issue) {
        FileIssue.notFound => l10n.fileDirGone,
        FileIssue.denied => libL10n.permissionDenied,
        FileIssue.timeout => libL10n.timeout,
        FileIssue.unknown => libL10n.fail,
      },
      explain: switch (issue) {
        FileIssue.notFound => l10n.fileDirGoneTip,
        // Where there is a way past a refusal, name the button that offers it.
        FileIssue.denied when backend.traits.sudoFallback => l10n.trySudo,
        _ => null,
      },
      detail: '$error',
      icon: switch (issue) {
        FileIssue.notFound => Icons.folder_off_outlined,
        FileIssue.denied => Icons.lock_outline,
        FileIssue.timeout => Icons.timer_off_outlined,
        FileIssue.unknown => Icons.error_outline,
      },
      // A refusal is the one failure that going somewhere else can fix, and
      // where a path is out of bounds rather than unreadable, retrying is a
      // button that can only produce the same refusal again.
      suggestion: issue == FileIssue.denied ? _reachableRoots : null,
      onRetry: refresh,
    );
  }

  Widget _buildListView(List<FileEntry> items) {
    // The order the keyboard walks and shift-click extends along. Assigned
    // here because this is the only place that knows it.
    _shown = items;
    final up = _path.canGoUp ? 1 : 0;
    final workspace = FileWorkspaceScope.of(context);
    final useTable = workspace != null || isDesktop;

    Widget upTile({required bool tableMode}) {
      if (!tableMode) {
        return ListTile(
          leading: const Icon(Icons.arrow_upward),
          title: const Text('..'),
          onTap: () => _go(_path.goUp),
        ).cardx;
      }
      final scheme = Theme.of(context).colorScheme;
      final hairline = Hairline.color(context);
      return InkWell(
        onTap: () => _go(_path.goUp),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: hairline, width: Hairline.thickness),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.arrow_upward,
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                const Text(
                  '..',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (items.isEmpty) {
      final quickActions =
          _isPicking ? const <ContextMenuAction>[] : _createActions;
      return FadeIn(
        key: ValueKey(_path.path),
        child: CustomScrollView(
          slivers: [
            if (up == 1)
              SliverPadding(
                padding: useTable
                    ? EdgeInsets.zero
                    : const EdgeInsets.fromLTRB(13, 10, 13, 0),
                sliver: SliverToBoxAdapter(
                  child: upTile(tableMode: useTable),
                ),
              ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: _EmptyDirView(actions: quickActions),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (_, cons) {
        final narrow = cons.maxWidth < 380;
        final showTimeCol = cons.maxWidth >= 420;
        final showPermCol =
            cons.maxWidth >= 540 && backend.traits.permissions;
        if (useTable) {
          final hairline = Hairline.color(context);
          final headStyle = UIs.text11Grey.copyWith(
            fontWeight: FontWeight.w600,
          );
          return FadeIn(
            key: ValueKey(_path.path),
            child: Column(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: hairline,
                        width: Hairline.thickness,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 28),
                        Expanded(
                          child: Text(
                            libL10n.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: headStyle,
                          ),
                        ),
                        SizedBox(
                          width: 72,
                          child: Text(
                            libL10n.size,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: headStyle,
                          ),
                        ),
                        if (showTimeCol) ...[
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 128,
                            child: Text(
                              libL10n.time,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: headStyle,
                            ),
                          ),
                        ],
                        if (showPermCol) ...[
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 78,
                            child: Text(
                              libL10n.permission,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: headStyle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: items.length + up,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemBuilder: (context, index) {
                      if (up == 1 && index == 0) {
                        return upTile(tableMode: true);
                      }
                      return _buildEntry(
                        items[index - up],
                        narrow: narrow,
                        tableMode: true,
                        showTimeCol: showTimeCol,
                        showPermCol: showPermCol,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        }

        const padding = EdgeInsets.symmetric(vertical: 10, horizontal: 13);
        return FadeIn(
          key: ValueKey(_path.path),
          child: ListView.builder(
            itemCount: items.length + up,
            padding: padding,
            itemBuilder: (context, index) {
              if (up == 1 && index == 0) return upTile(tableMode: false);
              return _buildEntry(items[index - up], narrow: narrow);
            },
          ),
        );
      },
    );
  }

  Widget _buildEntry(
    FileEntry entry, {
    VoidCallback? beforeTap,
    bool? narrow,
    bool tableMode = false,
    bool showTimeCol = false,
    bool showPermCol = false,
  }) {
    final full = _fullPath(entry);
    final label = widget.args.labelOf?.call(entry, full);
    final icon = _iconOf(entry);

    /// A click that carries a modifier, or lands while a selection is open,
    /// picks rather than opens.
    ///
    /// Single click still *opens*, on both kinds of pointer. Reversing that —
    /// click selects, double-click opens, as a desktop file manager does —
    /// would make entering a folder take two clicks on a touch screen, and
    /// this browser has to be the same browser on both.
    ///
    /// And so there is no double-click handler. Declaring one puts a
    /// double-tap recogniser in the arena, which delays *every* single click
    /// by the double-tap timeout — paid on every open, to gain a gesture that
    /// would do what the first click already did.
    void onTap() {
      beforeTap?.call();
      final keys = HardwareKeyboard.instance;
      if (keys.isShiftPressed) {
        _extendTo(entry);
        return;
      }
      // Not while picking: a selection is the beginning of acting on several
      // entries, and a picker returns exactly one thing.
      if (!_isPicking &&
          (keys.isControlPressed || keys.isMetaPressed || _selecting)) {
        _toggle(entry);
        return;
      }
      _open(entry, full);
    }

    void onLongPress() {
      beforeTap?.call();
      _showEntryMenu(entry);
    }

    void onSecondaryTap(Offset at) {
      beforeTap?.call();
      _showEntryMenu(entry, at: at);
    }

    // Under this, a name and a right-hand column do not both fit, so
    // everything the entry knows goes below the name instead. The search
    // results build one at a time and have no listing to have asked for.
    final isNarrow = narrow ?? MediaQuery.sizeOf(context).width < 350;
    final details = [
      // The real name, where the title is showing something friendlier.
      if (label != null) entry.name,
      if (entry.size case final size? when !entry.isDir) size.bytes2Str,
      if (isNarrow) ...[
        if (entry.modified case final at?) at.ymdhms(),
        ?entry.modeStr,
      ],
    ];

    final workspace = FileWorkspaceScope.readOf(context);
    final refOf = widget.args.refOf;

    Widget buildTile({bool dropHighlight = false}) {
      final selected = _selected.contains(entry.name);
      final isCursor = _cursorEntry?.name == entry.name;
      if (tableMode) {
        final scheme = Theme.of(context).colorScheme;
        final hairline = Hairline.color(context);
        final sizeText = (!entry.isDir && entry.size != null)
            ? entry.size!.bytes2Str
            : '—';
        final timeText = entry.modified?.ymdhms() ?? '';
        final permText = entry.modeStr ?? '';
        final bg = dropHighlight
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : selected
            ? scheme.secondaryContainer.withValues(alpha: 0.55)
            : Colors.transparent;

        final row = Material(
          color: bg,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: hairline, width: Hairline.thickness),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7.5,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: Center(
                        child: IconTheme.merge(
                          data: const IconThemeData(size: 18),
                          child: icon,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label ?? entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (label != null)
                            Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: UIs.text11Grey.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 72,
                      child: Text(
                        sizeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: UIs.text11Grey.copyWith(
                          fontFamily: 'monospace',
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (showTimeCol) ...[
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 128,
                        child: Text(
                          timeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: UIs.text11Grey.copyWith(
                            fontFamily: 'monospace',
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                    if (showPermCol) ...[
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 78,
                        child: Text(
                          permText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UIs.text11Grey.copyWith(
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ).onSecondary(onSecondaryTap),
        );

        if (!dropHighlight && !isCursor) return row;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: UIs.primaryColor, width: 1.5),
          ),
          child: row,
        );
      }

      return CardX(
        child: ListTile(
          leading: icon,
          title: Text(label ?? entry.name),
          subtitle: details.isEmpty
              ? null
              : Text(details.join('\n'), style: UIs.textGrey),
          trailing: isNarrow ? null : _buildEntryTrailing(entry),
          onTap: onTap,
          onLongPress: onLongPress,
          selected: selected,
          selectedTileColor: Theme.of(
            context,
          ).colorScheme.secondaryContainer.withValues(alpha: 0.55),
          // Where the keyboard is, which is not the same as what is picked out.
          shape: dropHighlight
              ? RoundedRectangleBorder(
                  side: BorderSide(color: UIs.primaryColor, width: 2),
                  borderRadius: BorderRadius.circular(13),
                )
              : isCursor
              ? RoundedRectangleBorder(
                  side: BorderSide(color: UIs.primaryColor, width: 1.5),
                  borderRadius: BorderRadius.circular(13),
                )
              : null,
        ).onSecondary(onSecondaryTap),
      );
    }

    Widget wrapped =
        entry.isDir && workspace != null && refOf != null && !_isPicking
        ? DragTarget<FileDragPayload>(
            onWillAcceptWithDetails: (details) => details.data.entries.any(
              (e) => canTransferEntry(
                details.data.sourceRefOf(e.fullPath),
                refOf(BrowsePath.join(full, e.name)),
                isDir: e.isDir,
              ),
            ),
            onAcceptWithDetails: (details) {
              final samePane = details.data.sourcePaneId == workspace.paneId;
              final alt = HardwareKeyboard.instance.isAltPressed;
              // Cross-pane defaults to Copy (Alt = Move); dragging onto a
              // subfolder in the same pane defaults to Move (Alt = Copy).
              final move = samePane ? !alt : alt;
              unawaited(_acceptDrop(details.data, targetDir: full, move: move));
            },
            builder: (_, candidates, _) =>
                buildTile(dropHighlight: candidates.isNotEmpty),
          )
        : buildTile();

    if (isDesktop && workspace != null && refOf != null && !_isPicking) {
      final dragEntries = _dragEntriesFor(entry);
      final payload = FileDragPayload(
        sourcePaneId: workspace.paneId,
        entries: dragEntries,
        sourceRefOf: refOf,
        sourceBackend: backend,
        refreshSource: () {
          if (mounted) unawaited(refresh());
        },
      );
      final badgeLabel = dragEntries.length > 1
          ? l10n.selected(dragEntries.length)
          : (label ?? entry.name);
      wrapped = _DesktopDraggable<FileDragPayload>(
        data: payload,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        maxSimultaneousDrags: 1,
        feedback: Material(
          color: Theme.of(context).colorScheme.primaryContainer,
          elevation: 6,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  entry.isDir ? Icons.folder_outlined : Icons.description_outlined,
                  size: 15,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
                const SizedBox(width: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(
                    badgeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.42, child: wrapped),
        child: wrapped,
      );
    }

    return wrapped;
  }

  Widget? _buildEntryTrailing(FileEntry entry) {
    final lines = [
      if (entry.modified case final at?) at.ymdhms(),
      ?entry.modeStr,
    ];
    if (lines.isEmpty) return null;
    return Text(
      lines.join('\n'),
      style: UIs.textGrey,
      textAlign: TextAlign.right,
    );
  }

  /// The icon pack's or theme's `file.<ext>` glyph when either has one, else
  /// an alias such as `file.css` for `.scss`, else `file.default`, else the
  /// built-in glyph.
  Widget _iconOf(FileEntry entry) {
    final key = ThemeFileIcon.keyOf(
      name: entry.name,
      isDir: entry.isDir,
      isLink: entry.kind == FileKind.link,
    );
    final built = ThemeFileIcon.builtIn(key);
    final isGeneric =
        key == ThemeFileIcon.dir ||
        key == ThemeFileIcon.link ||
        built.$1 == Icons.insert_drive_file;
    final Widget material = isGeneric
        ? Icon(built.$1, color: built.$2)
        : _ScaledFileTypeIcon(
            scale: built.$1.fontFamily == Icons.insert_drive_file.fontFamily
                ? 0.85
                : 0.75,
            child: Icon(built.$1, color: built.$2),
          );
    if (key == ThemeFileIcon.dir || key == ThemeFileIcon.link) {
      return ThemeIconAsset(keyName: key, fallback: material);
    }
    final generic = ThemeIconAsset(
      keyName: ThemeFileIcon.fallback,
      fallback: material,
    );
    if (key == ThemeFileIcon.fallback) return generic;
    final aliased = ThemeFileIcon.aliasOf(key);
    final next = aliased == null
        ? generic
        : ThemeIconAsset(keyName: aliased, fallback: generic);
    return ThemeIconAsset(keyName: key, fallback: next);
  }
}

/// Optically scales built-in file-type glyphs (such as full-bleed FontAwesome
/// icons) relative to the ambient [IconTheme] without affecting generic dir,
/// link, or fallback file icons.
final class _ScaledFileTypeIcon extends StatelessWidget {
  const _ScaledFileTypeIcon({required this.scale, required this.child});

  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = IconTheme.of(context).size ?? 24;
    return IconTheme.merge(
      data: IconThemeData(size: base * scale),
      child: child,
    );
  }
}

/// Mouse/trackpad-only draggable that starts once the pointer has moved
/// [_mouseDragSlop], so a click with minor jitter stays a click and desktop
/// touchscreens keep scrolling.
final class _DesktopDraggable<T extends Object> extends Draggable<T> {
  const _DesktopDraggable({
    required super.data,
    required super.feedback,
    required super.child,
    super.childWhenDragging,
    super.dragAnchorStrategy,
    super.maxSimultaneousDrags,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) {
    return _SlopMultiDragGestureRecognizer(
      supportedDevices: const {
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      },
      allowedButtonsFilter: (buttons) => buttons == kPrimaryMouseButton,
    )..onStart = onStart;
  }
}

/// Flutter's immediate recognizer accepts a mouse after 1 px
/// (`kPrecisePointerHitSlop`), which turns a jittery click into a drag.
const _mouseDragSlop = 6.0;

final class _SlopMultiDragGestureRecognizer extends MultiDragGestureRecognizer {
  _SlopMultiDragGestureRecognizer({
    super.debugOwner,
    super.supportedDevices,
    super.allowedButtonsFilter,
  });

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _SlopPointerState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'slop multidrag';
}

final class _SlopPointerState extends MultiDragPointerState {
  _SlopPointerState(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > _mouseDragSlop) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    starter(initialPosition);
  }
}

final _paneDropAltProvider = NotifierProvider.autoDispose<
    _PaneDropAltNotifier, bool>(_PaneDropAltNotifier.new);

final class _PaneDropAltNotifier extends Notifier<bool> {
  @override
  bool build() {
    bool onKey(KeyEvent _) {
      final next = HardwareKeyboard.instance.isAltPressed;
      if (ref.mounted && next != state) state = next;
      return false;
    }

    HardwareKeyboard.instance.addHandler(onKey);
    ref.onDispose(() => HardwareKeyboard.instance.removeHandler(onKey));
    return HardwareKeyboard.instance.isAltPressed;
  }
}

/// Drop target highlight overlay that reacts live to Alt/Option key presses so
/// the Copy/Move indicator matches what releasing the mouse will actually do.
final class _PaneDropOverlay extends ConsumerWidget {
  const _PaneDropOverlay({required this.targetLabel});

  final String targetLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final move = ref.watch(_paneDropAltProvider);
    final verb = move ? l10n.move : libL10n.copy;
    return _DropOverlayView(pillText: '$verb → $targetLabel');
  }
}

/// Non-interactive drop highlight drawn as a sibling above the listing so
/// showing or hiding it never reparents or remounts the file list subtree.
final class _DropOverlayView extends StatelessWidget {
  const _DropOverlayView({required this.pillText});

  final String pillText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.06),
        border: Border.all(color: scheme.primary, width: 2),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Material(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(999),
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                pillText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Restrained empty-directory canvas with subtle dashed drop-zone framing and
/// cohesive hover action chips matching ServerBox's hairline design language.
final class _EmptyDirView extends StatelessWidget {
  const _EmptyDirView({required this.actions});

  final List<ContextMenuAction> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);

    if (actions.isEmpty) {
      return const EmptyMark(icon: Icons.folder_open);
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: CustomPaint(
          painter: _DashedRRectPainter(
            color: hairline,
            radius: 16,
            strokeWidth: 1,
            dash: 5,
            gap: 4,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: libL10n.empty,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.folder_open_outlined,
                      size: 22,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final action in actions) _EmptyActionChip(action),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _EmptyActionChip extends StatelessWidget {
  const _EmptyActionChip(this.action);

  final ContextMenuAction action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    return Hover(
      builder: (hovered) => Material(
        color: hovered
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: hovered ? scheme.primary.withValues(alpha: 0.45) : hairline,
            width: Hairline.thickness,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: action.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (action.icon case final icon?) ...[
                  Icon(
                    icon,
                    size: 15,
                    color: hovered ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  action.text,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: hovered ? scheme.onSurface : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(strokeWidth / 2),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.dash != dash ||
      old.gap != gap;
}
