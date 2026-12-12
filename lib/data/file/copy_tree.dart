import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/file/backend/monitor.dart';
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
    this.staged,
  });

  /// For a tree: [items] and [dirs] land under [StagedTree.staging], which
  /// [runCopy] renames to [StagedTree.target] once all of it is there.
  final StagedTree? staged;

  final List<CopyItem> items;

  /// Every directory that has to exist at the destination, parents first.
  final List<String> dirs;

  /// The sum of the sizes that were known. A lower bound, not a promise: a
  /// backend may decline to size something, and progress past 100% is worse
  /// than progress that arrives early.
  final int totalBytes;
}

/// Where a tree is copied to before it takes its name.
typedef StagedTree = ({String staging, String target});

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
///
/// Read without following links: every backend lists that way, and the root
/// goes through [entryWithoutFollowing], since a Monitor's `stat` resolves
/// them. A link is then recorded as a link, never walked into, and a dangling
/// one is still there.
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

/// Whether [now] is still what [sig] recorded. A directory's own time and size
/// change with its entries, which are compared one by one instead.
bool _unchanged(SourceEntrySig sig, FileEntry now) => sig.kind == FileKind.dir
    ? now.kind == FileKind.dir
    : _sigOf(now) == sig;

/// Captures the metadata of [root] and, when it is a directory (not a link to
/// one), its subtree, so [removeMovedSource] deletes only what is still as it
/// was copied.
Future<SourceTreeSnapshot> snapshotSourceTree(
  FileBackend source,
  String root,
) async {
  final entries = <String, SourceEntrySig>{};
  final dirChildren = <String, Set<String>>{};

  Future<void> walk(String dir) async {
    final names = <String>{};
    for (final child in await source.list(dir)) {
      names.add(child.name);
      final childPath = _join(dir, child.name);
      entries[childPath] = _sigOf(child);
      if (child.kind == FileKind.dir) await walk(childPath);
    }
    dirChildren[dir] = names;
  }

  final rootEntry = await entryWithoutFollowing(source, root);
  if (rootEntry != null) {
    entries[root] = _sigOf(rootEntry);
    if (rootEntry.kind == FileKind.dir) await walk(root);
  }
  return SourceTreeSnapshot(entries: entries, dirChildren: dirChildren);
}

/// Deletes what a move copied.
///
/// First the whole tree is compared with [snapshot]: anything changed or added
/// keeps the entire source and raises [MoveConflictException], so a retry
/// finds every entry where it was. Only an unchanged tree is then removed, one
/// entry at a time, each re-read from a fresh listing of its directory: a file
/// that changed in between is kept (and reported the same way), a directory is
/// descended into only while it is still a directory rather than a link, and
/// removed without `recursive`, so one that gained an entry stays.
///
/// What no backend offers is removal relative to an opened directory, so a
/// directory swapped for a link between its listing and the removals under it
/// is not detectable here; the window is one directory's worth of removals.
///
/// [cancelled] is asked before anything is removed: stopping halfway would
/// leave a partial source with nothing to report it.
Future<void> removeMovedSource(
  FileBackend source,
  String root, {
  required SourceTreeSnapshot snapshot,
  bool Function()? cancelled,
}) async {
  Future<bool> intact(String path, FileEntry? now) async {
    // Gone already: whoever removed it took nothing the copy did not have.
    if (now == null) return true;
    final sig = snapshot.entries[path];
    if (sig == null || !_unchanged(sig, now)) return false;
    if (sig.kind != FileKind.dir) return true;
    for (final child in await source.list(path)) {
      if (!await intact(_join(path, child.name), child)) return false;
    }
    return true;
  }

  if (!await intact(root, await entryWithoutFollowing(source, root))) {
    throw MoveConflictException(root);
  }
  if (cancelled?.call() ?? false) throw const CopyCancelled();

  var keptAny = false;

  Future<void> remove(String path, FileEntry? now) async {
    if (now == null) return;
    final sig = snapshot.entries[path];
    if (sig == null || !_unchanged(sig, now)) {
      keptAny = true;
      return;
    }
    if (sig.kind == FileKind.dir) {
      for (final child in await source.list(path)) {
        await remove(_join(path, child.name), child);
      }
      if ((await source.list(path)).isNotEmpty) {
        keptAny = true;
        return;
      }
    }
    await source.remove(path);
  }

  await remove(root, await entryWithoutFollowing(source, root));
  if (keptAny) throw MoveConflictException(root);
}

/// Walks [from] and says what copying it involves.
///
/// A pass of its own rather than copying as it goes, so that progress has a
/// denominator from the first byte. Listing a tree is cheap next to moving it.
///
/// A tree is planned beside [to] under a staging name, so that whatever is at
/// [to] stays until the whole copy is there to take its place.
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

  final staging = stagingNameFor(to);
  final items = <CopyItem>[];
  final dirs = <String>[staging];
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

  await walk(from, staging);
  return CopyPlan(
    items: items,
    dirs: dirs,
    totalBytes: total,
    staged: (staging: staging, target: to),
  );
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
///
/// Without [replace], whatever occupies the destination when the copy lands
/// fails it, even when it appeared after the caller looked. With it, a file
/// is replaced by `write` and a directory by [commitStagedTree].
///
/// [onStaging] gets the one path a killed process leaves behind: the file
/// `write` stages, or a tree's staging directory (and '' once it has taken its
/// name). [onAside] and [approved] are [commitStagedTree]'s.
Future<void> runCopy(
  CopyPlan plan,
  FileBackend source,
  FileBackend dest, {
  required void Function(int transferred) onProgress,
  bool Function()? cancelled,
  void Function(String path)? onStaging,
  AsideHook? onAside,
  bool replace = false,
  FileEntry? approved,
}) async {
  // Keep Monitor source reads and Monitor destination staging/commit/rollback
  // on pinned leases so a mid-transfer route change never reads from one agent
  // after planning on another, or strands staging on one agent while committing
  // or cleaning up on another.
  Future<void> runWith(FileBackend s, FileBackend d) => _runCopy(
    plan,
    s,
    d,
    onProgress: onProgress,
    cancelled: cancelled,
    onStaging: onStaging,
    onAside: onAside,
    replace: replace,
    approved: approved,
  );

  if (dest is MonitorFileBackend) {
    final sameBackend = identical(source, dest);
    return dest.runPinned((pinnedDest) {
      if (sameBackend) return runWith(pinnedDest, pinnedDest);
      if (source is MonitorFileBackend) {
        return source.runPinned(
          (pinnedSource) => runWith(pinnedSource, pinnedDest),
        );
      }
      return runWith(source, pinnedDest);
    });
  }
  if (source is MonitorFileBackend) {
    return source.runPinned((pinnedSource) => runWith(pinnedSource, dest));
  }
  return runWith(source, dest);
}

Future<void> _runCopy(
  CopyPlan plan,
  FileBackend source,
  FileBackend dest, {
  required void Function(int transferred) onProgress,
  bool Function()? cancelled,
  void Function(String path)? onStaging,
  AsideHook? onAside,
  bool replace = false,
  FileEntry? approved,
}) async {
  final staged = plan.staged;
  if (staged == null) {
    return _copyItems(
      plan,
      source,
      dest,
      onProgress: onProgress,
      cancelled: cancelled,
      onStaging: onStaging,
      replace: replace,
    );
  }
  onStaging?.call(staged.staging);
  try {
    await _copyItems(
      plan,
      source,
      dest,
      onProgress: onProgress,
      cancelled: cancelled,
      // Fresh names under a fresh directory.
      replace: true,
    );
    if (cancelled?.call() ?? false) throw const CopyCancelled();
    await commitStagedTree(
      dest,
      staged,
      replace: replace,
      approved: approved,
      cancelled: cancelled,
      onAside: onAside,
    );
    onStaging?.call('');
  } catch (_) {
    try {
      await dest.remove(staged.staging, recursive: true);
    } catch (e, s) {
      Loggers.app.warning('Failed to remove ${staged.staging}', e, s);
    }
    rethrow;
  }
}

/// Told where a replaced tree is about to be moved, before it moves; answers
/// whether to go ahead, so whoever may cancel or kill the copy records the
/// way back first (and can still refuse). Called again with ('', '') once
/// the tree is back or gone, its answer then unused.
typedef AsideHook = Future<bool> Function(String aside, String target);

/// Renames a copied tree onto its target.
///
/// Without [replace], an occupied target fails it. With it, the directory
/// there is replaced only while it is still [approved] (the entry the user
/// confirmed replacing: its kind, time and mode); anything else there, or an
/// approval that carries no time to compare, is refused as occupied. The old
/// tree is renamed aside first and restored, without replacing anything, when
/// the second rename fails, so a failed replacement leaves it in place; only
/// then is it removed.
///
/// [cancelled] is asked last before anything moves; after that the commit or
/// its rollback runs to the end. [onAside] is told where the old tree goes
/// and must agree first: a caller whose process may be killed between the two
/// renames puts it back from there.
Future<void> commitStagedTree(
  FileBackend dest,
  StagedTree staged, {
  required bool replace,
  FileEntry? approved,
  bool Function()? cancelled,
  AsideHook? onAside,
}) async {
  // Keep aside move, approval recheck, replacement rename, and rollback bound
  // to one Monitor agent so a route change mid-commit never splits them.
  if (dest is MonitorFileBackend) {
    return dest.runPinned(
      (pinned) => _commitStagedTree(
        pinned,
        staged,
        replace: replace,
        approved: approved,
        cancelled: cancelled,
        onAside: onAside,
      ),
    );
  }
  return _commitStagedTree(
    dest,
    staged,
    replace: replace,
    approved: approved,
    cancelled: cancelled,
    onAside: onAside,
  );
}

Future<void> _commitStagedTree(
  FileBackend dest,
  StagedTree staged, {
  required bool replace,
  FileEntry? approved,
  bool Function()? cancelled,
  AsideHook? onAside,
}) async {
  final (:staging, :target) = staged;
  final existing = replace ? await entryWithoutFollowing(dest, target) : null;
  if (cancelled?.call() ?? false) throw const CopyCancelled();
  if (existing == null) {
    await dest.rename(staging, target, replace: false);
    return;
  }
  if (!existing.isDir) throw CopyConflictException(target);
  if (approved != null && !_stillApproved(approved, existing)) {
    throw DestinationExistsException(target);
  }
  final aside = stagingNameFor(target);
  if (!(await onAside?.call(aside, target) ?? true)) {
    throw const CopyCancelled();
  }
  try {
    await dest.rename(target, aside, replace: false);
  } catch (e, s) {
    // Possibly moved all the same (a timeout): put back only what is found
    // there, and say where it may be when that cannot be told.
    await _putBack(dest, target, aside, e, s);
    await onAside?.call('', '');
    rethrow;
  }
  // What moved is what was checked a moment ago only if nothing changed in
  // between: compared again now that it is out of reach of other writers'
  // names, and put back untouched when it is not the tree approved.
  try {
    if (approved != null) {
      final moved = await entryWithoutFollowing(dest, aside);
      if (moved == null || !_stillApproved(approved, moved)) {
        throw DestinationExistsException(target);
      }
    }
    await dest.rename(staging, target, replace: false);
  } catch (e, s) {
    await _putBack(dest, target, aside, e, s);
    await onAside?.call('', '');
    rethrow;
  }
  await onAside?.call('', '');
  try {
    await dest.remove(aside, recursive: true);
  } catch (e, s) {
    // The new tree is in place; what is left is the old one, by a name that
    // says what it is.
    Loggers.app.warning('Failed to remove the replaced $aside', e, s);
  }
}

/// [approved] still describes [now]: a directory's own time changes with its
/// entries, so one that gained or lost an entry since is not the one approved.
bool _stillApproved(FileEntry approved, FileEntry now) =>
    approved.modified != null &&
    now.kind == approved.kind &&
    now.modified == approved.modified &&
    now.mode == approved.mode;

/// Moves the tree at [aside] back to [target] without replacing anything, if
/// it is there; raises [ReplacedAsideException] (for [cause]) when that
/// fails or cannot be told.
Future<void> _putBack(
  FileBackend dest,
  String target,
  String aside,
  Object cause,
  StackTrace stack,
) async {
  try {
    if (await entryWithoutFollowing(dest, aside) == null) return;
    await dest.rename(aside, target, replace: false);
  } catch (e, s) {
    Loggers.app.warning('Failed to restore $target from $aside', e, s);
    Error.throwWithStackTrace(
      ReplacedAsideException(target, aside, cause),
      stack,
    );
  }
}

Future<void> _copyItems(
  CopyPlan plan,
  FileBackend source,
  FileBackend dest, {
  required void Function(int transferred) onProgress,
  required bool replace,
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
      replace: replace,
    );
  }
}

String _join(String dir, String name) =>
    dir.endsWith('/') ? '$dir$name' : '$dir/$name';
