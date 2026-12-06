import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/transfer.dart';
import 'package:server_box/data/model/file/browse_path.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_ref.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/file_transfer.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/page/file/args.dart';
import 'package:server_box/view/page/file/file_workspace_scope.dart';
import 'package:server_box/view/page/file/transfer_announce.dart';
import 'package:server_box/view/page/routes.dart';
import 'package:server_box/view/widget/server_picker.dart';

/// Ask where [source] should go, and queue the transfer.
///
/// [isDir] because a directory is a whole tree, and the two fast single-file
/// paths cannot carry one — the browser knows which it is, having listed it.
///
/// One flow for every pair. It used to be two half-flows that between them
/// could only express a server and this device: the local page's "upload"
/// picked a server, and the SFTP page's "download" picked nothing at all
/// because there was only one place a download could land. Neither could name
/// two servers, and neither could name this device twice.
Future<void> sendTo(
  BuildContext context,
  WidgetRef ref, {
  required FileRef source,
  required bool isDir,
  bool reuseDestination = false,
}) async {
  final chosen = await _askDestination(context, ref, reuse: reuseDestination);
  if (chosen == null || !context.mounted) return;
  final destination = _destinationOf(ref, chosen, source);
  if (!_canSend(source, destination, isDir: isDir)) return;

  final id = ref
      .read(fileTransferProvider.notifier)
      .add(FileTransfer(from: source, to: destination, isDir: isDir));
  await announceQueued(context, ref, [id]);
}

/// [_last] when [reuse] and there is one; otherwise asked, and remembered.
Future<_Destination?> _askDestination(
  BuildContext context,
  WidgetRef ref, {
  bool reuse = false,
}) async {
  if (reuse && _last != null) return _last;
  final place = await _pickPlace(context);
  if (place == null || !context.mounted) return null;
  final dir = await _pickDir(context, place);
  if (dir == null || !context.mounted) return null;
  return _last = _Destination(place, dir);
}

FileRef _destinationOf(WidgetRef ref, _Destination chosen, FileRef source) =>
    switch (chosen.place) {
      _Device() => LocalFileRef(chosen.dir).child(source.name),
      // The same order `ServerFilePage` browses in, so what a file is sent over
      // is what the browser showed it over.
      _Server(:final spi) =>
        serverFileRef(ref, spi, chosen.dir).child(source.name),
    };

/// Pure validation of whether [source] can be copied or moved to [destination]
/// without clobbering itself or nesting a directory inside its own descendant.
bool canTransferEntry(
  FileRef source,
  FileRef destination, {
  required bool isDir,
}) {
  if (destination == source) return false;
  if (isDir && _isInside(destination, source)) return false;
  return true;
}

/// Refuses, with a toast, what would destroy or nest [source].
bool _canSend(FileRef source, FileRef destination, {required bool isDir}) {
  // Copying a file onto itself truncates it to nothing: the write opens the
  // destination before the read has finished with it.
  //
  // And a directory into its own descendant copies the tree inside itself.
  // `planCopy` walks before it copies, so this does not run away — it just
  // leaves a nested duplicate of everything under a folder the user was
  // putting something *into*, which nobody means to ask for.
  if (!canTransferEntry(source, destination, isDir: isDir)) {
    Toast.error(libL10n.fail);
    return false;
  }
  return true;
}

/// Whether [a] and [b] live on the same underlying filesystem (local device or
/// the same endpoint and credential snapshot over the same transport).
bool sameFileSystem(FileRef a, FileRef b) => switch ((a, b)) {
  (LocalFileRef(), LocalFileRef()) => true,
  (SshFileRef(spi: final x), SshFileRef(spi: final y)) => x == y,
  (
    MonitorFileRef(spi: final x, monitor: final mx),
    MonitorFileRef(spi: final y, monitor: final my),
  ) =>
    x == y && mx == my,
  _ => false,
};

/// Whether [error] is a cross-device rename error (POSIX EXDEV = 18,
/// Windows ERROR_NOT_SAME_DEVICE = 17), where copy-then-delete is the right
/// fallback. All other rename errors (existing target, permission denied,
/// cancelled sudo, network failure) must surface rather than silently
/// downloading, overwriting, and deleting.
bool _isCrossDeviceError(Object error) {
  if (error is! FileSystemException) return false;
  final code = error.osError?.errorCode;
  return code == 18 || code == 17;
}

/// Copies or moves [entries] from [sourceBackend]/[sourceRefOf] into
/// [targetDir] on [targetRefOf].
///
/// For same-filesystem moves, attempts an atomic [FileBackend.rename] first
/// and falls back to a native [FileTransfer] move only on cross-device link
/// errors. Cross-host moves run natively inside [FileTransfer] so source
/// deletion does not depend on the originating pane staying mounted.
Future<void> transferEntriesToDirectory(
  BuildContext context,
  WidgetRef ref, {
  required List<FileDragEntry> entries,
  required FileRef Function(String path) sourceRefOf,
  required FileBackend sourceBackend,
  required VoidCallback refreshSource,
  required FileRef Function(String path) targetRefOf,
  required String targetDir,
  required VoidCallback refreshTarget,
  required bool move,
  bool samePane = false,
}) async {
  if (entries.isEmpty) return;

  final queue = ref.read(fileTransferProvider.notifier);
  final queuedIds = <int>[];
  var renamedAny = false;

  for (final entry in entries) {
    final source = sourceRefOf(entry.fullPath);
    final destPath = BrowsePath.join(targetDir, entry.name);
    final destination = targetRefOf(destPath);
    if (!_canSend(source, destination, isDir: entry.isDir)) continue;

    if (move && sameFileSystem(source, destination)) {
      try {
        final existing = await sourceBackend.stat(destPath);
        if (existing != null) {
          Toast.error(l10n.nameAlreadyExistsFmt(entry.name));
          continue;
        }
        await sourceBackend.rename(entry.fullPath, destPath);
        renamedAny = true;
        continue;
      } catch (e) {
        if (!_isCrossDeviceError(e)) {
          Toast.error(libL10n.fail, body: '$e');
          continue;
        }
      }
    }

    queuedIds.add(
      queue.add(
        FileTransfer(
          from: source,
          to: destination,
          isDir: entry.isDir,
          move: move,
        ),
      ),
    );
  }

  if (renamedAny) {
    refreshSource();
    if (!samePane) refreshTarget();
    if (queuedIds.isEmpty) Toast.success(libL10n.success);
  }
  if (queuedIds.isNotEmpty && context.mounted) {
    await announceQueued(context, ref, queuedIds);
  }
}

/// Whether [inner] names somewhere at or under [outer], on the same filesystem.
///
/// Two refs on different ends are never inside one another however their paths
/// compare: `/etc` on this device and `/etc` on a server are two directories
/// that happen to be spelled the same.
bool _isInside(FileRef inner, FileRef outer) {
  if (!sameFileSystem(inner, outer)) return false;

  String normalize(String path) {
    final slashed = path.replaceAll(r'\', '/');
    return slashed.endsWith('/') && slashed.length > 1
        ? slashed.substring(0, slashed.length - 1)
        : slashed;
  }

  final parent = normalize(outer.path);
  final child = normalize(inner.path);
  if (child == parent) return true;
  // The separator matters: `/data2` is not inside `/data`.
  return child.startsWith(parent == '/' ? '/' : '$parent/');
}

/// Ask once where every one of [sources] (files, not directories) should go,
/// and queue them all.
///
/// Answers each transfer's end — whether it finished — or null when nothing
/// was queued because the user backed out of a question.
Future<List<Future<bool>>?> sendFilesTo(
  BuildContext context,
  WidgetRef ref, {
  required List<FileRef> sources,
}) async {
  if (sources.isEmpty) return const [];
  final chosen = await _askDestination(context, ref);
  if (chosen == null || !context.mounted) return null;

  final queue = ref.read(fileTransferProvider.notifier);
  final ids = <int>[];
  final ends = <Future<bool>>[];
  for (final source in sources) {
    final destination = _destinationOf(ref, chosen, source);
    if (!_canSend(source, destination, isDir: false)) continue;
    final end = Completer<bool>();
    ids.add(queue.add(FileTransfer(from: source, to: destination), completer: end));
    ends.add(end.future);
  }
  if (context.mounted) await announceQueued(context, ref, ids);
  return ends;
}

/// Where the last send went, so a batch asks once rather than once per file.
///
/// Deliberately not remembered across a batch's end: "the same place as last
/// time" is a guess, and a guess about where a file lands is the wrong thing
/// to be confident about.
_Destination? _last;

class _Destination {
  const _Destination(this.place, this.dir);
  final _Place place;
  final String dir;
}

/// Somewhere files can be put.
sealed class _Place {
  const _Place();
}

final class _Device extends _Place {
  const _Device();
}

final class _Server extends _Place {
  const _Server(this.spi);
  final Spi spi;
}

/// This device, or one of the servers that can carry files.
///
/// A picker rather than the file tab's own list, because this is a question
/// about one file and answering it should not disturb what is open.
Future<_Place?> _pickPlace(BuildContext context) async {
  final pick = await pickServerOr<_Place>(
    context,
    title: libL10n.select,
    where: canTransferTo,
    extras: [
      ServerPickerExtra(
        icon: Icons.smartphone,
        title: libL10n.device,
        value: const _Device(),
      ),
    ],
  );
  return switch (pick) {
    null => null,
    PickedServer(:final spi) => _Server(spi),
    PickedExtra(:final value) => value,
  };
}

/// Which directory there, in that place's own browser.
Future<String?> _pickDir(BuildContext context, _Place place) => switch (place) {
  _Device() => AppRoutes.openLocalFiles(
    context,
    const LocalFilePageArgs(isPickDir: true),
  ),
  // The resolving page, not the SFTP one: a destination reached through its
  // agent's file API is still a place a file can be sent to.
  _Server(:final spi) => AppRoutes.openServerFiles(
    context,
    ServerFilePageArgs(spi: spi, isSelect: true),
  ),
};

/// How to name a path on [spi], by whichever way its files are reached.
///
/// One place, so the browser and the transfer engine cannot disagree about
/// what a server's files are — a file browsed over SFTP and then sent over the
/// agent's API would be two different filesystems on hosts where the roots do
/// not line up.
FileRef serverFileRef(WidgetRef ref, Spi spi, String path) {
  final caps = ref.read(serverProvider(spi.id)).capabilities;
  return caps.byteStream
      ? SshFileRef.forServer(spi, path)
      : MonitorFileRef.forServer(spi, path);
}

/// Whether a server's files can be reached at all.
///
/// The same question the file tab asks before listing a server, asked here so
/// a destination that could never be written to is not offered.
///
/// Takes a [ref] because the answer is partly the agent's: a monitor server's
/// file API is a grant it reports on `/capabilities`, and building the
/// capabilities without it defaults every agent to "grants nothing" — which
/// silently hid every monitor-backed server from the picker, the rail and this
/// list, and made the file API unreachable from the app entirely.
bool canTransferTo(WidgetRef ref, Spi spi) => ref.watch(
  serverProvider(spi.id).select((state) => state.capabilities.files),
);
