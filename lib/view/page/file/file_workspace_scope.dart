import 'package:flutter/widgets.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';

/// One entry being dragged or transferred from a file browser pane.
final class FileDragEntry {
  const FileDragEntry({
    required this.name,
    required this.fullPath,
    required this.isDir,
  });

  final String name;
  final String fullPath;
  final bool isDir;
}

/// Payload carried by an in-app drag gesture between file browser panes
/// (or into a subfolder within the same pane).
final class FileDragPayload {
  const FileDragPayload({
    required this.sourcePaneId,
    required this.entries,
    required this.sourceRefOf,
    required this.sourceBackend,
    required this.refreshSource,
  });

  final String sourcePaneId;
  final List<FileDragEntry> entries;
  final FileRef Function(String path) sourceRefOf;
  final FileBackend sourceBackend;
  final VoidCallback refreshSource;
}

/// Live capabilities reported by a mounted [FileBrowserPage] to its host pane.
final class FileWorkspacePaneRegistration {
  const FileWorkspacePaneRegistration({
    required this.backend,
    required this.refOf,
    required this.refresh,
    required this.pathOf,
  });

  final FileBackend backend;
  final FileRef Function(String path)? refOf;
  final VoidCallback refresh;
  final String Function() pathOf;
}

/// Summary of another open pane in the file workspace, used to populate
/// cross-pane copy/move actions in context menus and selection bars.
final class FileWorkspacePeer {
  const FileWorkspacePeer({
    required this.paneId,
    required this.slot,
    required this.label,
    required this.currentPath,
    required this.backend,
    required this.refOf,
    required this.refresh,
  });

  final String paneId;
  final int slot;
  final String label;
  final String currentPath;
  final FileBackend backend;
  final FileRef Function(String path) refOf;
  final VoidCallback refresh;
}

/// Ambient multi-pane context provided by `FileTabPage` to each mounted pane.
///
/// Null when a file browser is opened as a standalone pushed route or picker,
/// so standalone browsers render with zero multi-pane chrome.
class FileWorkspaceScope extends InheritedWidget {
  const FileWorkspaceScope({
    super.key,
    required this.paneId,
    required this.paneLabel,
    required this.isActive,
    required this.peers,
    required this.onActivate,
    required this.onRegister,
    this.allowExternalDrop = true,
    this.onOpenFolderInNewPane,
    super.child = const SizedBox.shrink(),
  });

  final String paneId;
  final String paneLabel;
  final bool isActive;

  /// False when the pane is covered by an overlay (such as the transfer list)
  /// or hidden offstage, disabling native `desktop_drop` hit-testing.
  final bool allowExternalDrop;

  /// Other open panes that currently have a valid path and [FileRef] factory.
  final List<FileWorkspacePeer> peers;

  /// Marks this pane as the focused pane on user interaction.
  final VoidCallback onActivate;

  /// Publishes or clears this pane's live [FileBrowserPage] hooks.
  final void Function(FileWorkspacePaneRegistration? registration) onRegister;

  /// Opens [dirPath] on the same host in a new split pane, or null when split
  /// panes are unavailable (e.g. narrow screen or pane cap reached).
  final void Function(String dirPath)? onOpenFolderInNewPane;

  static FileWorkspaceScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FileWorkspaceScope>();

  static FileWorkspaceScope? readOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FileWorkspaceScope>();

  @override
  bool updateShouldNotify(FileWorkspaceScope oldWidget) =>
      paneId != oldWidget.paneId ||
      paneLabel != oldWidget.paneLabel ||
      isActive != oldWidget.isActive ||
      allowExternalDrop != oldWidget.allowExternalDrop ||
      (onOpenFolderInNewPane == null) !=
          (oldWidget.onOpenFolderInNewPane == null) ||
      !_samePeers(peers, oldWidget.peers);

  static bool _samePeers(
    List<FileWorkspacePeer> a,
    List<FileWorkspacePeer> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].paneId != b[i].paneId ||
          a[i].slot != b[i].slot ||
          a[i].label != b[i].label ||
          a[i].currentPath != b[i].currentPath) {
        return false;
      }
    }
    return true;
  }
}
