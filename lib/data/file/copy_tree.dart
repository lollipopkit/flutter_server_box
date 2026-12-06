import 'dart:async';

import 'package:server_box/data/model/file/file_backend.dart';

/// One file, resolved during a walk: where it is and where it goes.
class CopyItem {
  const CopyItem({required this.from, required this.to, this.size});

  final String from;
  final String to;

  /// Null where the backend did not say, which makes the total a lower bound.
  final int? size;
}

/// What a walk found: the files to copy, the directories to create first, and
/// how many bytes it all is.
class CopyPlan {
  const CopyPlan({
    required this.items,
    required this.dirs,
    required this.totalBytes,
  });

  final List<CopyItem> items;

  /// Every directory that has to exist at the destination, parents first.
  final List<String> dirs;

  /// The sum of the sizes that were known. A lower bound, not a promise: a
  /// backend may decline to size something, and progress past 100% is worse
  /// than progress that arrives early.
  final int totalBytes;
}

/// Raised when a moved source changed while its bytes were being copied, so
/// the worker keeps the source intact instead of deleting uncopied changes.
class MoveConflictException implements Exception {
  const MoveConflictException(this.path);

  final String path;

  @override
  String toString() => 'Move conflict: source changed during transfer ($path)';
}

typedef SourceEntrySig = ({
  FileKind kind,
  int? size,
  DateTime? modified,
  int? mode,
});

/// Pre-copy metadata snapshot of a file or directory tree used to verify a
/// moved source did not change before deleting it.
class SourceTreeSnapshot {
  const SourceTreeSnapshot({
    required this.entries,
    required this.dirChildren,
  });

  final Map<String, SourceEntrySig> entries;
  final Map<String, Set<String>> dirChildren;
}

SourceEntrySig _sigOf(FileEntry entry) => (
  kind: entry.kind,
  size: entry.size,
  modified: entry.modified,
  mode: entry.mode,
);

/// Captures the metadata of [root] (and its subtree when [isDir] is true) so
/// [removeMovedSource] deletes only what is still as it was copied.
Future<SourceTreeSnapshot> snapshotSourceTree(
  FileBackend source,
  String root, {
  required bool isDir,
}) async {
  final entries = <String, SourceEntrySig>{};
  final dirChildren = <String, Set<String>>{};
  if (!isDir) {
    final entry = await source.stat(root);
    if (entry != null) entries[root] = _sigOf(entry);
    return SourceTreeSnapshot(entries: entries, dirChildren: dirChildren);
  }

  // Each entry through `stat`, the call [removeMovedSource] re-reads it with:
  // backends answer `list` and `stat` differently for links.
  Future<void> walk(String dir) async {
    final names = <String>{};
    for (final child in await source.list(dir)) {
      names.add(child.name);
      final childPath = _join(dir, child.name);
      final entry = await source.stat(childPath);
      if (entry == null) continue;
      entries[childPath] = _sigOf(entry);
      if (entry.isDir) await walk(childPath);
    }
    dirChildren[dir] = names;
  }

  final rootEntry = await source.stat(root);
  if (rootEntry != null) entries[root] = _sigOf(rootEntry);
  await walk(root);
  return SourceTreeSnapshot(entries: entries, dirChildren: dirChildren);
}

/// Deletes what a move copied, one entry at a time, instead of verifying the
/// tree and then removing it recursively: a file is re-read right before its
/// own removal and kept when it no longer matches [snapshot], and a directory
/// is removed without `recursive`, so one that gained an entry since stays.
///
/// What was removed had been copied as it was. What was kept is reported with
/// [MoveConflictException] after the rest is gone. [cancelled] is asked once,
/// before the first removal: stopping halfway would leave a partial source
/// with nothing to report it.
Future<void> removeMovedSource(
  FileBackend source,
  String root, {
  required bool isDir,
  required SourceTreeSnapshot snapshot,
  bool Function()? cancelled,
}) async {
  if (cancelled?.call() ?? false) throw const CopyCancelled();

  var keptAny = false;

  Future<bool> removeFile(String path, SourceEntrySig? sig) async {
    final now = await source.stat(path);
    if (now == null) return true;
    if (sig == null || _sigOf(now) != sig) {
      keptAny = true;
      return false;
    }
    await source.remove(path);
    return true;
  }

  Future<bool> removeDir(String dir) async {
    var emptied = true;
    for (final name in snapshot.dirChildren[dir] ?? const <String>{}) {
      final path = _join(dir, name);
      final sig = snapshot.entries[path];
      final removed = sig?.kind == FileKind.dir
          ? await removeDir(path)
          : await removeFile(path, sig);
      emptied &= removed;
    }
    if (!emptied || (await source.list(dir)).isNotEmpty) {
      keptAny = true;
      return false;
    }
    await source.remove(dir);
    return true;
  }

  if (isDir) {
    await removeDir(root);
  } else {
    await removeFile(root, snapshot.entries[root]);
  }
  if (keptAny) throw MoveConflictException(root);
}

/// Walks [from] and says what copying it involves.
///
/// A pass of its own rather than copying as it goes, so that progress has a
/// denominator from the first byte. Listing a tree is cheap next to moving it.
Future<CopyPlan> planCopy(
  FileBackend source,
  String from,
  String to, {
  required bool isDir,
}) async {
  if (!isDir) {
    final stat = await source.stat(from);
    return CopyPlan(
      items: [CopyItem(from: from, to: to, size: stat?.size)],
      dirs: const [],
      totalBytes: stat?.size ?? 0,
    );
  }

  final items = <CopyItem>[];
  final dirs = <String>[to];
  var total = 0;

  Future<void> walk(String sourceDir, String destDir) async {
    for (final entry in await source.list(sourceDir)) {
      final childFrom = _join(sourceDir, entry.name);
      final childTo = _join(destDir, entry.name);
      if (entry.isDir) {
        dirs.add(childTo);
        await walk(childFrom, childTo);
        continue;
      }
      // Links are copied as what they point at, which is what every other
      // file-moving tool this app talks to does by default. Recreating one
      // needs a target that means the same thing on the far side, and it
      // usually does not.
      items.add(CopyItem(from: childFrom, to: childTo, size: entry.size));
      total += entry.size ?? 0;
    }
  }

  await walk(from, to);
  return CopyPlan(items: items, dirs: dirs, totalBytes: total);
}

/// Thrown out of [runCopy] when [runCopy]'s `cancelled` says to stop.
///
/// A distinct type so a caller can tell "the user closed this" from "it broke"
/// — one of those deserves an error on screen and the other does not.
class CopyCancelled implements Exception {
  const CopyCancelled();

  @override
  String toString() => 'Transfer cancelled';
}

/// Thrown out of [runCopy] when a target directory path is occupied by a file.
class CopyConflictException implements Exception {
  const CopyConflictException(this.path);

  final String path;

  @override
  String toString() => 'Copy destination exists and is not a directory: $path';
}

/// Copies everything [plan] found, reporting bytes as they land.
///
/// [onProgress] is called with the running total, not with each chunk: the
/// caller decides how often that is worth publishing.
///
/// [cancelled] is asked between files and at every chunk. Throwing from inside
/// the stream rather than checking after each file is what stops a large one
/// partway — and it throws through `write`, whose own cleanup then removes the
/// staged copy.
Future<void> runCopy(
  CopyPlan plan,
  FileBackend source,
  FileBackend dest, {
  required void Function(int transferred) onProgress,
  bool Function()? cancelled,
  void Function(String path)? onStaging,
}) async {
  void checkCancelled() {
    if (cancelled?.call() ?? false) throw const CopyCancelled();
  }

  for (final dir in plan.dirs) {
    checkCancelled();
    final existing = await dest.stat(dir);
    if (existing != null) {
      if (!existing.isDir) {
        throw CopyConflictException(dir);
      }
      continue;
    }
    try {
      await dest.mkdir(dir);
    } catch (e, s) {
      // A concurrent creator is the only mkdir failure that is harmless.
      // Re-stat rather than interpreting backend-specific error strings.
      final raced = await dest.stat(dir);
      if (raced?.isDir == true) continue;
      Error.throwWithStackTrace(e, s);
    }
  }

  var transferred = 0;
  for (final item in plan.items) {
    checkCancelled();
    final beforeItem = transferred;

    Stream<List<int>> counted() {
      var attemptBytes = 0;
      return source.read(item.from).map((chunk) {
        checkCancelled();
        attemptBytes += chunk.length;
        final logicalTransferred = beforeItem + attemptBytes;
        if (logicalTransferred > transferred) {
          transferred = logicalTransferred;
          onProgress(transferred);
        }
        return chunk;
      });
    }

    // `write` stages beside the destination and renames, so a file that dies
    // halfway leaves no half-file under the name something else opens.
    //
    // The staging path comes back from `write`, which is the only place that
    // knows it, and it arrives before any byte is written there — so a caller
    // whose process is about to be killed mid-file knows the one file to
    // remove. `write` removes its own leftovers when it fails; being killed
    // is not a failure it gets to handle.
    await dest.write(
      item.to,
      counted,
      size: item.size,
      onStaging: onStaging,
    );
  }
}

String _join(String dir, String name) =>
    dir.endsWith('/') ? '$dir$name' : '$dir/$name';
