import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:fl_lib/fl_lib.dart';
import 'package:meta/meta.dart';

/// What a directory listing can say about one entry.
///
/// The union of what `FileSystemEntity` and `SftpName` know, which is not the
/// same set: this device reports no owner and no mode, and a server reports no
/// distinction between a file it cannot stat and one that is not there. What
/// only one side can answer is nullable here and declared in
/// [FileBackendTraits], so a page can leave a column out rather than draw it
/// empty.
@immutable
class FileEntry {
  const FileEntry({
    required this.name,
    required this.kind,
    this.size,
    this.modified,
    this.mode,
    this.linkTarget,
  });

  /// The last component, never a path. Where an entry lives is the business of
  /// whoever asked for the listing.
  final String name;

  final FileKind kind;

  /// Null where the backend did not say — a directory over SFTP often has no
  /// meaningful one, and neither does anything this device refused to stat.
  final int? size;

  final DateTime? modified;

  /// POSIX permission bits — `0x1ED` for `755` — or null on a backend with no
  /// notion of them.
  ///
  /// Permission bits only. SFTP packs the type into the same field and this
  /// does not: [kind] already answers that, and a caller handing this to
  /// `chmod` should not have to know which bits to mask off first.
  final int? mode;

  /// Where a symlink points, when the backend resolved it. Null for anything
  /// that is not one, and for backends that do not follow links.
  final String? linkTarget;

  bool get isDir => kind == FileKind.dir;

  /// `rwxr-xr-x`, or null where the backend reported no mode.
  String? get modeStr {
    final value = mode;
    if (value == null) return null;
    const flags = 'rwx';
    final out = StringBuffer();
    for (var bit = 8; bit >= 0; bit--) {
      out.write(value & (1 << bit) != 0 ? flags[2 - bit % 3] : '-');
    }
    return out.toString();
  }
}

/// An opaque token for [entry]'s contents (`mtime` and `size`), or null when
/// the backend reported no modification time.
String? fileEntryVersion(FileEntry? entry) {
  final modified = entry?.modified;
  if (modified == null) return null;
  final size = entry?.size;
  return size == null
      ? '${modified.millisecondsSinceEpoch}'
      : '${modified.millisecondsSinceEpoch}-$size';
}

/// What a half-written [FileBackend.write], a staged tree or a replaced one
/// moved aside is named, beside where it is going.
///
/// Shared because two parties need to agree on it: the backend that creates
/// one, and the cleanup that removes it when the write never got to finish —
/// a transfer whose isolate was killed runs no `catch` of its own.
const kStagingPrefix = '.sb-part-';

/// Where to park a write to [destination] until it can be renamed into place:
/// a sibling of it, so the rename stays within one filesystem.
///
/// Its own short name rather than the destination's with a suffix: a name
/// near the filesystem's limit (255 bytes) would otherwise have no room left
/// for one. Hidden, as nothing anybody made.
///
/// Every transfer runs in a fresh isolate whose counter starts at zero, so the
/// counter alone would make two transfers to the same directory pick the same
/// name, write into each other's bytes, and clean up each other's file.
/// [_stagingToken] disagrees between isolates; the counter separates writes
/// within one.
String stagingNameFor(String destination) {
  // Either separator: a local destination may be in this platform's form.
  final cut = max(destination.lastIndexOf('/'), destination.lastIndexOf(r'\'));
  return '${destination.substring(0, cut + 1)}'
      '$kStagingPrefix$_stagingToken-${_staging++}';
}

var _staging = 0;

/// Not `Random()`: its default seed is derived from the clock, and two
/// isolates spawned in the same millisecond would draw the same token — the
/// collision this exists to prevent.
final _stagingToken = Random.secure()
    .nextInt(1 << 32)
    .toRadixString(36)
    .padLeft(7, '0');

/// Thrown by [stageStreamToLocalFile] or an escalated read when a file grows
/// past `maxBytes` while being downloaded.
final class FileTooLargeException implements Exception {
  const FileTooLargeException(this.size);

  final int size;
}

/// Thrown by [stageStreamToLocalFile] when the caller cancels an in-flight read.
final class FileStageCancelled implements Exception {
  const FileStageCancelled();
}

/// Streams [source] into a staging file beside [localPath] and renames it over
/// [localPath] only once complete, leaving any prior copy untouched on failure.
///
/// When [maxBytes] is set, stops reading as soon as cumulative bytes exceed
/// [maxBytes] (cancelling the source stream), discards the staging file, and
/// throws [FileTooLargeException]. When [cancelled] returns true or
/// [cancelSignal] completes (even while waiting for a stalled stream), stops
/// immediately, discards the staging file, and throws [FileStageCancelled].
Future<void> stageStreamToLocalFile(
  Stream<List<int>> source,
  String localPath, {
  int? maxBytes,
  void Function(int bytes)? onProgress,
  bool Function()? cancelled,
  Future<void>? cancelSignal,
  void Function()? onBeforeCommit,
}) async {
  var signalFired = false;
  if (cancelSignal != null) {
    unawaited(cancelSignal.then((_) => signalFired = true));
  }
  bool isCancelled() => signalFired || (cancelled?.call() ?? false);

  if (isCancelled()) throw const FileStageCancelled();
  final target = File(localPath);
  await target.parent.create(recursive: true);
  final staging = File(stagingNameFor(localPath));
  try {
    final sink = staging.openWrite();
    try {
      await _pipeToSink(
        source,
        sink,
        maxBytes: maxBytes,
        onProgress: onProgress,
        isCancelled: isCancelled,
        cancelSignal: cancelSignal,
      );
      if (isCancelled()) throw const FileStageCancelled();
      await sink.close();
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      rethrow;
    }
    // Re-check both cancellation mechanisms right before committing so a
    // cancellation arriving while `sink.close()` was pending never promotes
    // the staged file over `localPath`. Once the rename starts, notify the
    // caller so UI cancellation waits for the commit outcome instead of
    // reporting cancellation on a file that already landed.
    if (isCancelled()) throw const FileStageCancelled();
    onBeforeCommit?.call();
    await staging.rename(localPath);
  } catch (_) {
    if (await staging.exists()) {
      try {
        await staging.delete();
      } catch (_) {}
    }
    rethrow;
  }
}

Future<void> _pipeToSink(
  Stream<List<int>> source,
  IOSink sink, {
  int? maxBytes,
  void Function(int bytes)? onProgress,
  required bool Function() isCancelled,
  Future<void>? cancelSignal,
}) async {
  var total = 0;
  var closed = false;
  StreamSubscription<List<int>>? sub;
  late final StreamController<List<int>> controller;

  void fail(Object error, [StackTrace? stack]) {
    if (closed) return;
    closed = true;
    sub?.cancel().ignore();
    if (!controller.isClosed) {
      controller.addError(error, stack ?? StackTrace.current);
      controller.close().ignore();
    }
  }

  controller = StreamController<List<int>>(
    onListen: () {
      sub = source.listen(
        (chunk) {
          if (closed) return;
          try {
            if (isCancelled()) {
              fail(const FileStageCancelled());
              return;
            }
            total += chunk.length;
            if (maxBytes != null && total > maxBytes) {
              fail(FileTooLargeException(total));
              return;
            }
            onProgress?.call(total);
            controller.add(chunk);
          } catch (e, s) {
            fail(e, s);
          }
        },
        onError: (Object e, StackTrace s) => fail(e, s),
        onDone: () {
          if (closed) return;
          closed = true;
          if (!controller.isClosed) controller.close().ignore();
        },
        cancelOnError: true,
      );
    },
    onPause: () => sub?.pause(),
    onResume: () => sub?.resume(),
    onCancel: () {
      closed = true;
      return sub?.cancel();
    },
  );

  // Observe asynchronous destination write errors immediately so a full disk
  // or broken pipe aborts a stalled source rather than hanging until EOF.
  unawaited(sink.done.then<void>((_) {}, onError: (Object e, StackTrace s) => fail(e, s)));

  if (cancelSignal != null) {
    unawaited(
      cancelSignal.then((_) {
        if (!closed) fail(const FileStageCancelled());
      }),
    );
  }

  // `sink.addStream` preserves native Dart stream backpressure by pausing
  // `controller` (and thus `source`) whenever the underlying file writer
  // cannot keep up.
  await sink.addStream(controller.stream);
  await sink.flush();
}

/// Best-effort unescalated `stat` on an exclusive [staging] file right before
/// it is renamed into place: what a [FileBackend.write] reports to
/// `onWrittenEntry`, so an edit session baselines on its own upload rather than
/// on a post-rename `stat` another writer may already have changed. Null when
/// it cannot tell, which callers treat as an unknown baseline.
Future<FileEntry?> statStagedFile(FileBackend backend, String staging) async {
  try {
    return await backend.withoutEscalation().stat(staging);
  } catch (e, s) {
    Loggers.app.warning('Stat staged file $staging', e, s);
    return null;
  }
}

/// Gives [staging] the permission bits [destination] already has, before a
/// [FileBackend.write] renames the one onto the other.
///
/// A staged copy is created with whatever the far side's umask says, and the
/// rename carries *that* mode onto the destination — so saving an edit to a
/// 0755 script would leave it 0644 and unrunnable, and replacing a 0600 file
/// would make it world-readable. Whatever was there keeps its permissions
/// instead.
///
/// Best effort, and logged rather than fatal: the bytes are already across by
/// the time this runs, and a server that will not report or set a mode is one
/// where failing here would throw the new contents away every time. The
/// `monitor` agent's own write settled on the same answer
/// (`monitor/src/api/fs.rs`).
///
/// A no-op where the backend has no notion of permissions, which is what
/// [FileBackendTraits.permissions] answering false means.
Future<void> carryModeToStaging(
  FileBackend backend,
  String staging,
  String destination,
) async {
  if (!backend.traits.permissions) return;
  try {
    final existing = await backend.stat(destination);
    // Nothing there is the ordinary case: a file being created for the first
    // time has no mode to keep. A directory is one the rename is about to fail
    // on anyway. A symlink is replaced *as a link* by the rename, so what the
    // new file inherits would be the link's own bits — `0777` on most systems,
    // which is not permissions being kept but a world-writable file being
    // created.
    if (existing == null || existing.isDir || existing.kind == FileKind.link) {
      return;
    }
    final mode = existing.mode;
    if (mode == null) return;
    await backend.chmod(staging, mode);
  } catch (e, s) {
    Loggers.app.warning("Could not carry $destination's mode over", e, s);
  }
}

/// Raised by [FileBackend.write] or [FileBackend.rename] without `replace`
/// when something is already at [path].
final class DestinationExistsException implements Exception {
  const DestinationExistsException(this.path);

  final String path;

  @override
  String toString() => 'Destination exists: $path';
}

/// Raised when what was at [target], moved to [aside] for its replacement,
/// could not be put back after the replacement failed, or where it is could
/// not be told: it is at [aside] or still at [target].
final class ReplacedAsideException implements Exception {
  const ReplacedAsideException(this.target, this.aside, this.cause);

  final String target;
  final String aside;
  final Object cause;

  @override
  String toString() =>
      'Replacing $target failed ($cause); the old one is at $aside or $target';
}

/// [commit] for a backend whose refusal of an occupied name is not typed (a
/// shell's exit status, an SFTP status): when it fails and [path] is
/// occupied, that is the reason given. Asked without escalating: a check that
/// raises a sudo prompt is not a check.
Future<void> refuseOccupied(
  FileBackend backend,
  String path,
  Future<void> Function() commit,
) async {
  try {
    await commit();
  } catch (e, s) {
    FileEntry? there;
    try {
      there = await backend.withoutEscalation().stat(path);
    } catch (_) {}
    if (there != null) throw DestinationExistsException(path);
    Error.throwWithStackTrace(e, s);
  }
}

/// [path] itself, a link described rather than followed: `stat` where the
/// backend can do that, else its parent's listing.
///
/// The parent rather than always: listing a large directory to learn about one
/// entry is slow, and a parent may be searchable without being readable.
Future<FileEntry?> entryWithoutFollowing(
  FileBackend backend,
  String path,
) async {
  if (!backend.traits.statFollowsLinks) return backend.stat(path);
  final (parent, name) = splitFilePath(path);
  for (final entry in await backend.list(parent)) {
    if (entry.name == name) return entry;
  }
  return null;
}

/// The parent directory and last component of an absolute POSIX-shaped
/// [path], keeping a Windows drive's root (`C:/`) a directory.
(String, String) splitFilePath(String path) {
  final trimmed = path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  final slash = trimmed.lastIndexOf('/');
  final name = trimmed.substring(slash + 1);
  if (slash <= 0) return ('/', name);
  final parent = trimmed.substring(0, slash);
  return (parent.endsWith(':') ? '$parent/' : parent, name);
}

/// A rename that changes only letter case: on a case-insensitive filesystem
/// the destination already "exists" as the source itself.
bool isCaseOnlyRename(String from, String to) =>
    from != to && from.toLowerCase() == to.toLowerCase();

/// [isCaseOnlyRename] without replacing anything: through a name of its own,
/// so a case-insensitive filesystem sees the destination free, and a
/// case-sensitive one holding both spellings still refuses. The source is put
/// back when the second step fails.
Future<void> renameCaseOnly(
  FileBackend backend,
  String from,
  String to,
) async {
  final aside = stagingNameFor(from);
  await backend.rename(from, aside, replace: false);
  try {
    await backend.rename(aside, to, replace: false);
  } catch (_) {
    try {
      await backend.rename(aside, from, replace: false);
    } catch (e, s) {
      Loggers.app.warning('Failed to put $from back from $aside', e, s);
    }
    rethrow;
  }
}

/// The bits [FileEntry.mode] keeps: `rwxrwxrwx` plus setuid, setgid and
/// sticky, and nothing above them.
const kFilePermMask = 0xFFF;

enum FileKind { file, dir, link, other }

/// What a backend can and cannot do.
///
/// Asked rather than inferred from the runtime type: "does this have
/// permissions" is a question about the filesystem behind it, and the page that
/// draws a permission row should not be reading a class name to decide.
@immutable
class FileBackendTraits {
  const FileBackendTraits({
    this.permissions = false,
    this.symlinks = false,
    this.sudoFallback = false,
    this.statFollowsLinks = false,
    this.randomAccess = true,
  });

  /// [FileBackend.stat] resolves links whatever `followLinks` says, so a link
  /// is seen as its target and a dangling one as absent; only a listing of the
  /// parent describes the link itself. See [entryWithoutFollowing].
  final bool statFollowsLinks;

  /// Entries carry [FileEntry.mode], and it can be changed.
  final bool permissions;

  /// Entries can be links, and [FileEntry.linkTarget] may be set.
  final bool symlinks;

  /// A refused operation can be retried through a shell with sudo. Only a
  /// backend that has a shell behind it can offer this; see `sftp_sudo.dart`.
  final bool sudoFallback;

  /// Whether [FileBackend.read] with a non-zero `offset` seeks efficiently
  /// rather than retransmitting and discarding the prefix (e.g. `false` for SCP).
  final bool randomAccess;
}

/// Somewhere files live.
///
/// The third of this app's "where do the bytes come from" seams, beside
/// `ShellBackend` and `CommandExec`. Everything above it — the browser, the
/// transfer engine — is written against this interface, so that a second
/// kind of storage is a class rather than a branch in every page.
///
/// Paths are POSIX-shaped and absolute at this boundary, including on Windows,
/// where [LocalFileBackend] converts at its own edge. A backend is free to be
/// case-insensitive; nothing above assumes either way.
abstract interface class FileBackend {
  FileBackendTraits get traits;

  /// The only directories this backend will serve, or empty where it serves
  /// whatever it can see.
  ///
  /// Asked rather than declared in [FileBackendTraits], because the answer is
  /// the far side's and arrives over the wire: a `monitor` agent serves the
  /// directories its operator named and nothing else, and it is the only thing
  /// that knows which those are.
  ///
  /// Empty is "no such limit", not "nothing reachable" — the two backends with
  /// a whole filesystem behind them answer that, and a caller reading this to
  /// offer somewhere to go should show nothing rather than an empty list.
  Future<List<String>> reachableRoots();

  Future<List<FileEntry>> list(String path);

  /// Null when there is nothing there. Anything else — no permission, a broken
  /// link — throws, because "absent" and "unreadable" are different answers and
  /// a caller that conflates them deletes the wrong thing.
  ///
  /// When [followLinks] is true, a symlink answers with its target's kind,
  /// size, mode and modification time, and a dangling link answers null.
  Future<FileEntry?> stat(String path, {bool followLinks = false});

  /// Resolves symlinks along [path] to the canonical target path, so an edit
  /// opened through a symlink stages and replaces the target rather than
  /// overwriting the link itself.
  Future<String> resolvePath(String path);

  /// A view over the same underlying connection without interactive privilege
  /// escalation, for callers that coordinate `sudo` prompts themselves.
  FileBackend withoutEscalation();

  Future<void> mkdir(String path);

  /// [recursive] is required for a directory with anything in it. Backends that
  /// cannot do it in one call do it themselves rather than making every caller
  /// walk the tree — SFTP's `rmdir` is the reason this parameter exists.
  Future<void> remove(String path, {bool recursive = false});

  /// Without [replace], an occupied [to] is refused rather than replaced, at
  /// the rename itself: a name that appears after the caller looked must not
  /// be overwritten. A directory may still replace an empty directory, which
  /// holds nothing to lose. A backend that cannot refuse atomically checks
  /// first and says so where it is implemented.
  Future<void> rename(String from, String to, {bool replace = true});

  /// Sets the POSIX permission bits, as an octal value — `0x1ED` for `755`.
  ///
  /// Only meaningful where [FileBackendTraits.permissions] is set; anywhere
  /// else it throws [UnsupportedError], and the page should not have offered
  /// it.
  Future<void> chmod(String path, int mode);

  /// The bytes, from [offset].
  ///
  /// Every backend honours the offset, and there is no trait for it: a backend
  /// that cannot seek has no business implementing this interface, and a
  /// transfer engine that has to check first is one that cannot resume
  /// anything.
  Stream<List<int>> read(String path, {int offset = 0});

  /// Writes the bytes from [open] to [path], replacing whatever was there.
  ///
  /// Atomic from a reader's point of view: the implementation writes elsewhere
  /// and renames, so a transfer that dies halfway leaves no half-file under the
  /// name something else is about to open. [size] is a hint for progress and
  /// pre-allocation, not a contract.
  ///
  /// Replacing a file that is already there keeps its permission bits — see
  /// [carryModeToStaging], which every implementation that has any calls. A
  /// backend answering false to [FileBackendTraits.permissions] cannot, and
  /// does not claim to.
  ///
  /// [onStaging] is called with the path being staged onto, before anything is
  /// written there, for the caller that has to clean up after a process this
  /// side kills: `write` removes its own leftovers when it fails, and being
  /// killed is not a failure it gets to handle. A backend that stages
  /// somewhere this side cannot reach — the agent does its own — never calls
  /// it, and there is correspondingly nothing here to remove.
  ///
  /// [open] gives the bytes, as a fresh stream each call. Most backends make
  /// one attempt and call it once; the monitor backend calls it again only to
  /// resend after an HTTP 401. SFTP must not retry a timed-out rename: its
  /// outcome is unknown, so another write could replace a destination that
  /// the first attempt already committed.
  ///
  /// Without [replace], an occupied [path] fails the write at its commit, with
  /// whatever is there left alone: as [rename].
  ///
  /// [onWrittenEntry] gets the staged file's metadata, measured just before the
  /// rename (which keeps `mtime` and `size`), once the replacement succeeded:
  /// an edit session's baseline is its own upload, never a post-rename `stat`
  /// another writer may have changed. Not called when that `stat` failed or the
  /// backend stages out of sight (the monitor): the baseline is then unknown.
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  });

  /// Releases whatever this holds. A backend may be used again afterwards only
  /// if its own documentation says so.
  Future<void> close();
}
