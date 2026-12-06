import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/src/rust/api/file.dart' as native_file;

/// [FileBackend] on the device the app is running on.
///
/// No connection, no authentication, and no failure worth retrying: what this
/// cannot do, it cannot do because the OS said so.
class LocalFileBackend implements FileBackend {
  const LocalFileBackend();

  /// This device's whole filesystem, so nothing to narrow to.
  @override
  Future<List<String>> reachableRoots() async => const [];

  @override
  FileBackendTraits get traits => const FileBackendTraits(
    // `FileStat.mode` is there on POSIX and meaningless on Windows, and this
    // one class serves both. Reported as absent rather than as a number that
    // means nothing on half the platforms it runs on.
    permissions: false,
    symlinks: true,
    // Nothing to escalate to. A local shell runs as whoever runs the app, so
    // "try again with sudo" would be the same user asking twice.
    sudoFallback: false,
  );

  @override
  Future<List<FileEntry>> list(String path) async {
    final dir = Directory(_native(path));
    final entries = <FileEntry>[];
    await for (final entity in dir.list(followLinks: false)) {
      entries.add(await _entryOf(entity));
    }
    return entries;
  }

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) async {
    final native = _native(path);
    if (!followLinks) {
      // Asked without following. `FileStat.stat` follows a link and so answered
      // for whatever it points at — reporting a symlink as its target's kind,
      // and a link to nowhere as *absent*, which is what a caller reads as "free
      // to create something here". [list] has always reported links as links;
      // this is the same question and gives the same answer.
      final type = await FileSystemEntity.type(native, followLinks: false);
      if (type == FileSystemEntityType.notFound) {
        return _absentAt(native, followLinks: false);
      }
      // A link is reported as a link and nothing more. Its own size and time
      // describe the link, the target's describe the target, and neither is an
      // answer about this entry. The SFTP backend says the same.
      if (type == FileSystemEntityType.link) {
        return FileEntry(
          name: p.basename(native),
          kind: FileKind.link,
          linkTarget: await _targetOf(Link(native)),
        );
      }
    }
    final stat = await FileStat.stat(native);
    if (stat.type == FileSystemEntityType.notFound) {
      return _absentAt(native, followLinks: followLinks);
    }
    return FileEntry(
      name: p.basename(native),
      kind: _kindOf(stat.type),
      size: stat.size < 0 ? null : stat.size,
      modified: stat.modified,
    );
  }

  /// Null if nothing is at [native], else throws.
  ///
  /// `dart:io` answers `notFound` for any failed lstat, so a path whose parent
  /// cannot be traversed reads as absent. `readlink` fails with the errno that
  /// says which. Windows reports different codes; there it stays null.
  Future<FileEntry?> _absentAt(
    String native, {
    required bool followLinks,
  }) async {
    if (Platform.isWindows) return null;
    if (followLinks) {
      try {
        await File(native).resolveSymbolicLinks();
        return null;
      } on FileSystemException catch (e) {
        const enoent = 2, enotdir = 20;
        if (e.osError?.errorCode case enoent || enotdir) return null;
        rethrow;
      }
    }
    try {
      final target = await Link(native).target();
      // A link appeared in between.
      return FileEntry(
        name: p.basename(native),
        kind: FileKind.link,
        linkTarget: target,
      );
    } on FileSystemException catch (e) {
      const enoent = 2, enotdir = 20;
      if (e.osError?.errorCode case enoent || enotdir) return null;
      rethrow;
    }
  }

  @override
  Future<String> resolvePath(String path) async {
    final resolved = await File(_native(path)).resolveSymbolicLinks();
    return Platform.isWindows ? resolved.replaceAll(r'\', '/') : resolved;
  }

  @override
  FileBackend withoutEscalation() => this;

  @override
  Future<void> mkdir(String path) =>
      Directory(_native(path)).create(recursive: false);

  @override
  Future<void> remove(String path, {bool recursive = false}) async {
    final native = _native(path);
    final type = await FileSystemEntity.type(native, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(native).delete(recursive: recursive);
      return;
    }
    // A link is deleted, never followed: removing what it points at is not
    // what anyone means by deleting a shortcut.
    await Link(native).exists()
        ? await Link(native).delete()
        : await File(native).delete();
  }

  @override
  Future<void> rename(String from, String to, {bool replace = true}) async {
    if (!replace) {
      return isCaseOnlyRename(from, to)
          ? renameCaseOnly(this, from, to)
          : _renameNoReplace(from, to);
    }
    final native = _native(from);
    final target = _native(to);
    final type = await FileSystemEntity.type(native, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await Directory(native).rename(target);
      return;
    }
    await (type == FileSystemEntityType.link
        ? Link(native).rename(target)
        : File(native).rename(target));
  }

  /// [from] to [to] unless anything is at [to], decided by the filesystem in
  /// the same step (`sbm_fs::rename_no_replace`): nothing is created at [to]
  /// first, so there is nothing of anyone else's to clean up after a failure.
  static Future<void> _renameNoReplace(String from, String to) async {
    try {
      await native_file.renameNoReplace(from: _native(from), to: _native(to));
    } on native_file.RenameNoReplaceError catch (e) {
      if (e.refusal == native_file.RenameRefusal.exists) {
        throw DestinationExistsException(to);
      }
      // The types `dart:io` raises for the same codes, so callers classify
      // this as they would any other rename.
      final os = OSError(e.message, e.code ?? OSError.noErrorCode);
      final (missing, denied) = Platform.isWindows
          ? (const {2, 3}, const {5})
          : (const {2, 20}, const {1, 13});
      if (missing.contains(e.code)) {
        throw PathNotFoundException(from, os, 'Cannot rename');
      }
      if (denied.contains(e.code)) {
        throw PathAccessException(from, os, 'Cannot rename');
      }
      throw FileSystemException('Cannot rename', from, os);
    }
  }

  @override
  Future<void> chmod(String path, int mode) async {
    // `traits.permissions` says so, and `dart:io` has no chmod anyway.
    throw UnsupportedError('This device does not expose file permissions');
  }

  @override
  Stream<List<int>> read(String path, {int offset = 0}) =>
      File(_native(path)).openRead(offset);

  /// The one part of the contract this cannot keep: replacing a file does not
  /// carry its permission bits over.
  ///
  /// Not an oversight but the same fact [traits] already states. `dart:io` can
  /// read a mode and has no way to set one, so there is nothing to do here
  /// short of running `chmod` as a subprocess — on platforms where half of them
  /// have no such binary, for a value the other half calls meaningless. A
  /// backend answering false to [FileBackendTraits.permissions] promises
  /// nothing about them in either direction.
  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {
    final data = open();
    final native = _native(path);
    // Beside the destination, not in a temp directory: a rename across
    // filesystems is a copy, and this one has to be the cheap kind for the
    // atomicity to be worth anything.
    final stagingPosix = stagingNameFor(path);
    final staging = File(_native(stagingPosix));
    onStaging?.call(staging.path);
    try {
      final sink = staging.openWrite();
      try {
        await sink.addStream(data);
        await sink.close();
      } catch (_) {
        // Closing a sink whose stream failed throws "File closed", which would
        // replace the error worth reporting with one about the cleanup.
        try {
          await sink.close();
        } catch (_) {}
        rethrow;
      }
      final stagedEntry = onWrittenEntry == null
          ? null
          : await statStagedFile(this, stagingPosix);
      if (replace) {
        await staging.rename(native);
      } else {
        await _renameNoReplace(stagingPosix, path);
      }
      if (stagedEntry != null) onWrittenEntry?.call(stagedEntry);
    } catch (_) {
      // A failed write leaves nothing behind, including its own leftovers.
      if (await staging.exists()) {
        try {
          await staging.delete();
        } catch (_) {
          // Best effort; the original error is the one worth reporting.
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> close() async {}

  /// POSIX in, whatever this platform uses out.
  ///
  /// The interface is POSIX-shaped so that a path can be handed from one
  /// backend to another without asking which; Windows is converted here, at
  /// the one place that knows it is Windows.
  ///
  /// Public because the things only this device can do — handing a path to the
  /// editor, to the share sheet — take a native one, and they should not each
  /// re-derive the rule.
  static String nativePath(String path) =>
      Platform.isWindows ? path.replaceAll('/', r'\') : path;

  static String _native(String path) => nativePath(path);

  static Future<FileEntry> _entryOf(FileSystemEntity entity) async {
    final stat = await entity.stat();
    final kind = entity is Link ? FileKind.link : _kindOf(stat.type);
    return FileEntry(
      name: p.basename(entity.path),
      kind: kind,
      size: kind == FileKind.file && stat.size >= 0 ? stat.size : null,
      modified: stat.modified,
      linkTarget: entity is Link ? await _targetOf(entity) : null,
    );
  }

  static Future<String?> _targetOf(Link link) async {
    try {
      return (await link.target()).replaceAll(r'\', '/');
    } on FileSystemException {
      // A link to nowhere is still a link, and still worth listing.
      return null;
    }
  }

  static FileKind _kindOf(FileSystemEntityType type) => switch (type) {
    FileSystemEntityType.directory => FileKind.dir,
    FileSystemEntityType.file => FileKind.file,
    FileSystemEntityType.link => FileKind.link,
    _ => FileKind.other,
  };
}
