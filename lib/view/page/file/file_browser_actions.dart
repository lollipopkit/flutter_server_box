part of 'file_browser.dart';

/// What the browser does to entries: rename, delete, chmod, create, open, send.
extension _Actions on _FileBrowserPageState {
  Future<void> _rename(FileEntry entry) async {
    final name = await _askName(
      title: libL10n.rename,
      icon: Icons.abc,
      initial: entry.name,
    );
    if (name == null || name == entry.name) return;
    await _run(
      () => backend.rename(
        _fullPath(entry),
        BrowsePath.join(_path.path, name),
        replace: false,
      ),
    );
  }

  Future<void> _chmod(FileEntry entry) async {
    final original = entry.mode ?? 0;
    final perm = UnixPerm.fromValue(original);
    var next = perm;
    final ok = await context.showSheet<bool>(
      child: UnixPermEditor(perm: perm, onChanged: (value) => next = value),
      actions: Btnx.okReds,
    );
    if (ok != true || next.value == perm.value) return;
    // The bits above the nine this editor shows are carried over, not zeroed:
    // it cannot show setuid, setgid or sticky, so it must not clear them.
    await _run(() => backend.chmod(_fullPath(entry), next.valueWith(original)));
  }

  Future<void> _mkdir() async {
    final name = await _askName(title: libL10n.folder, icon: Icons.folder);
    if (name == null) return;
    await _run(() => backend.mkdir(BrowsePath.join(_path.path, name)));
  }

  Future<void> _newFile() async {
    final name = await _askName(
      title: libL10n.file,
      icon: Icons.insert_drive_file,
    );
    if (name == null) return;
    // An empty write, rather than a `touch` that only a backend with a shell
    // behind it could run.
    //
    // TODO: this is the one operation sudo no longer rescues. Escalating a
    // write means getting the bytes to the far side first, and the backend has
    // nowhere to put them — which is why an upload does that dance at the page
    // level. Creating an *empty* file has no bytes and could escalate, but only
    // through a method of its own.
    await _run(
      () => backend.write(
        BrowsePath.join(_path.path, name),
        () => const Stream<List<int>>.empty(),
        size: 0,
        replace: false,
      ),
    );
  }

  /// One name, trimmed, or null for "nothing to do".
  Future<String?> _askName({
    required String title,
    required IconData icon,
    String? initial,
  }) async {
    final name = await context.showSheet<String>(
      title: title,
      child: _NameField(icon: icon, initial: initial),
    );
    if (name == null || name.isEmpty || !mounted) return null;
    // A name, not a path. Every caller joins this onto the directory being
    // shown and hands the result to the backend, so a separator or a dot
    // segment here renames or creates somewhere else — `../outside` in a
    // browser rooted at `/home/me` resolves to `/home/outside`. `BrowsePath`
    // guards where the browser *goes*, and never sees these.
    if (name.contains('/') || name.contains(r'\') || name == '.' || name == '..') {
      Toast.error(libL10n.invalid);
      return null;
    }
    return name;
  }

  /// Runs something that changes the listing, and says so when it fails.
  ///
  /// Every mutating action ends the same way — do it, show what went wrong,
  /// look again — and writing that out five times is how one of them ends up
  /// silently swallowing its error.
  ///
  /// Deliberately not a modal loading dialog, which is what the SFTP page used
  /// to put here: an operation may now stop halfway to ask for a sudo
  /// password, and a barrier of its own would be sitting over that question.
  Future<void> _run(Future<void> Function() action) async {
    _busy.value = true;
    try {
      await action();
    } on DestinationExistsException catch (e) {
      if (mounted) Toast.error(l10n.nameAlreadyExistsFmt(e.path.split('/').last));
      return;
    } catch (e) {
      if (mounted) Toast.error(libL10n.fail, body: '$e');
      return;
    } finally {
      _busy.value = false;
    }
    await refresh();
  }

  List<FileDragEntry> _dragEntriesFor(FileEntry entry) {
    if (!_selected.contains(entry.name) || _selected.length <= 1) {
      return [
        FileDragEntry(
          name: entry.name,
          fullPath: _fullPath(entry),
          isDir: entry.isDir,
        ),
      ];
    }
    final selected = _selectedEntries;
    final list = selected.length > 1 ? selected : [entry];
    return [
      for (final e in list)
        FileDragEntry(name: e.name, fullPath: _fullPath(e), isDir: e.isDir),
    ];
  }

  Future<void> _transferToPeer(
    List<FileDragEntry> entries,
    FileRef Function(String path) sourceRefOf,
    FileWorkspacePeer peer, {
    required bool move,
  }) async {
    await transferEntriesToDirectory(
      context,
      ref,
      entries: entries,
      sourceRefOf: sourceRefOf,
      sourceBackend: backend,
      refreshSource: () {
        if (mounted) unawaited(refresh());
      },
      targetBackend: peer.backend,
      targetRefOf: peer.refOf,
      targetDir: peer.currentPath,
      refreshTarget: peer.refresh,
      move: move,
    );
    if (mounted && _selecting) _clearSelection();
  }

  Future<void> _acceptDrop(
    FileDragPayload payload, {
    required String targetDir,
    required bool move,
  }) async {
    final targetRefOf = widget.args.refOf;
    if (targetRefOf == null || payload.entries.isEmpty) return;
    final samePane =
        payload.sourcePaneId == FileWorkspaceScope.readOf(context)?.paneId;
    await transferEntriesToDirectory(
      context,
      ref,
      entries: payload.entries,
      sourceRefOf: payload.sourceRefOf,
      sourceBackend: payload.sourceBackend,
      refreshSource: payload.refreshSource,
      targetBackend: backend,
      targetRefOf: targetRefOf,
      targetDir: targetDir,
      refreshTarget: () {
        if (mounted) unawaited(refresh());
      },
      move: move,
      samePane: samePane,
    );
  }

  /// What this entry offers, as descriptions rather than widgets.
  ///
  /// Descriptions because the same menu is drawn two ways — a centred dialog
  /// for a finger, a popup at the pointer for a mouse — and because closing
  /// the menu becomes the menu's job. Every one of these used to begin with a
  /// `popSheet` the author had to remember.
  List<ContextMenuAction> _entryActions(FileEntry entry, String full) {
    final workspace = FileWorkspaceScope.readOf(context);
    final refOf = widget.args.refOf;
    final dragEntries = refOf == null ? const <FileDragEntry>[] : _dragEntriesFor(entry);
    final peers = workspace?.peers ?? const <FileWorkspacePeer>[];

    return [
      if (entry.isDir && workspace?.onOpenFolderInNewPane != null)
        ContextMenuAction(
          icon: Icons.vertical_split_outlined,
          text: l10n.workspaceNewPane,
          onTap: () => workspace!.onOpenFolderInNewPane!(full),
        ),
      if (refOf != null && peers.isNotEmpty)
        for (final peer in peers) ...[
          ContextMenuAction(
            icon: Icons.copy_all_outlined,
            text: dragEntries.length > 1
                ? '${libL10n.copy} (${dragEntries.length}) → #${peer.slot} ${peer.label}'
                : '${libL10n.copy} → #${peer.slot} ${peer.label}',
            note: peer.currentPath,
            onTap: () => unawaited(
              _transferToPeer(dragEntries, refOf, peer, move: false),
            ),
          ),
          ContextMenuAction(
            icon: Icons.drive_file_move_outline,
            text: dragEntries.length > 1
                ? '${l10n.move} (${dragEntries.length}) → #${peer.slot} ${peer.label}'
                : '${l10n.move} → #${peer.slot} ${peer.label}',
            note: peer.currentPath,
            onTap: () => unawaited(
              _transferToPeer(dragEntries, refOf, peer, move: true),
            ),
          ),
        ],
      ContextMenuAction(
        icon: Icons.checklist,
        text: libL10n.select,
        onTap: () => _toggle(entry),
      ),
      ContextMenuAction(
        icon: Icons.abc,
        text: libL10n.rename,
        onTap: () => _rename(entry),
      ),
      ContextMenuAction(
        icon: Icons.delete,
        text: libL10n.delete,
        destructive: true,
        onTap: () => _delete(entry),
      ),
      ContextMenuAction(
        icon: MingCute.copy_line,
        text: l10n.copyPath,
        onTap: () {
          Pfs.copy(full);
          Toast.success(libL10n.success);
        },
      ),
      if (backend.traits.permissions)
        ContextMenuAction(
          icon: Icons.security,
          text: libL10n.permission,
          onTap: () => _chmod(entry),
        ),
      // Moving something is the same act wherever it is, so it is offered
      // wherever it can be done rather than as "upload" on one page and
      // "download" on the other.
      if (refOf != null)
        ContextMenuAction(
          icon: Icons.send_outlined,
          text: l10n.sendTo,
          onTap: () => sendTo(
            context,
            ref,
            source: refOf(full),
            isDir: entry.isDir,
          ),
        ),
      ...?widget.args.entryActions?.call(this, entry, full),
    ];
  }

  /// [at] is where the pointer was, for a right-click. Null for a long press.
  Future<void> _showEntryMenu(FileEntry entry, {Offset? at}) {
    // Picking: the caller asked for a path back, not a file manager. Every
    // action on this menu either changes the entry or downloads it — none of
    // them is what the browser was opened to do, and on SFTP that put delete
    // one long press away from a dialog that only wanted a folder.
    if (_isPicking) return Future.value();
    final full = _fullPath(entry);
    return showContextMenu(
      context,
      _entryActions(entry, full),
      title: entry.name,
      at: at,
    );
  }

  Future<void> _pick(FileEntry entry) async {
    final picked = await context.showSheet<bool>(
      title: libL10n.file,
      child: Text(entry.name),
      actions: Btn.ok(onTap: () => context.popSheet(true)).toList,
    );
    if (picked != true || !mounted) return;
    context.pop(_fullPath(entry));
  }

  /// Sends several to one destination, asking once where.
  Future<void> _sendAll(
    List<FileEntry> entries,
    FileRef Function(String) refOf,
  ) async {
    for (final entry in entries) {
      if (!mounted) return;
      await sendTo(
        context,
        ref,
        source: refOf(_fullPath(entry)),
        isDir: entry.isDir,
        // Asked for the first, reused for the rest: picking a destination ten
        // times to move ten files is not a batch action.
        reuseDestination: entry != entries.first,
      );
    }
    _clearSelection();
  }

  Future<void> _onDropped(List<XFile> files) async {
    _dropping.value = false;
    DropZones.leave(this);
    final refOf = widget.args.refOf;
    if (refOf == null || files.isEmpty) return;

    final queue = ref.read(fileTransferProvider.notifier);
    final dropped = <({FileRef source, FileRef destination, bool isDir})>[];
    for (final file in files) {
      final source = LocalFileRef(file.path.replaceAll(r'\', '/'));
      final destination = refOf(BrowsePath.join(_path.path, source.name));
      final isDir = await FileSystemEntity.isDirectory(file.path);
      if (!canTransferEntry(source, destination, isDir: isDir)) continue;
      dropped.add((source: source, destination: destination, isDir: isDir));
    }
    // Not returned from when gone: the Android copies below still go.
    final settledResult = mounted
        ? await settleTakenNamesPinned(context, backend, [
            for (final d in dropped)
              (name: d.source.name, isDir: d.isDir, path: d.destination.path),
          ])
        : null;
    final settled = settledResult?.settled;
    final pinnedNodeId = settledResult?.pinnedNodeId;
    final queued = <int>[];
    final ends = <Future<bool>>[];
    for (final (:source, :destination, :isDir) in dropped) {
      if (settled == null || !settled.go.contains(destination.path)) continue;
      final effectiveDest =
          destination is MonitorFileRef && pinnedNodeId != null
          ? MonitorFileRef.forServer(
              destination.spi,
              destination.path,
              pinnedNodeId: pinnedNodeId,
            )
          : destination;
      final end = Completer<bool>();
      ends.add(end.future);
      queued.add(
        queue.add(
          FileTransfer(
            from: source,
            to: effectiveDest,
            isDir: isDir,
            replace: settled.replacing.containsKey(destination.path),
            approved: settled.replacing[destination.path],
          ),
          completer: end,
        ),
      );
    }
    // On Android a drop arrives as copies the app made (`DropListener`),
    // which are its to remove once sent.
    if (isAndroid) {
      unawaited(discardIncomingAfter([for (final f in files) f.path], ends));
    }
    if (!mounted) return;
    await announceQueued(context, ref, queued);
  }
}
