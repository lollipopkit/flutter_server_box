import 'dart:async';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:server_box/data/file/backend/sftp_escalation.dart';
import 'package:server_box/data/file/backend/sftp_timeout.dart';
import 'package:server_box/data/file/backend/shell_file_ops.dart';
import 'package:server_box/data/file/backend/transfer_timeout.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/src/rust/api/files.dart' as files;

/// [FileBackend] over SFTP.
///
/// Wraps a client somebody else opened — the terminal's, the transfer
/// isolate's — because who owns the SSH connection is not a question this
/// answers. [close] therefore closes the SFTP channel and leaves the client
/// alone.
class SftpFileBackend implements FileBackend {
  SftpFileBackend(this._sftp, {this.escalation, this.timeout});

  /// Opens one on [client]. The caller owns [client]; this owns the channel.
  ///
  /// [timeout] bounds opening as well as every later operation: a server that
  /// accepts the TCP connection and then says nothing used to leave the browser
  /// spinning with no way back.
  static Future<SftpFileBackend> connect(
    SSHClient client, {
    SftpEscalation? escalation,
    Duration? timeout,
  }) async {
    final sftp = timeout == null
        ? await client.sftp()
        : await withSftpSessionOpenTimeout(
            'open browser session',
            client.sftp(),
            timeout,
          );
    return SftpFileBackend(sftp, escalation: escalation, timeout: timeout);
  }

  final SftpClient _sftp;

  /// What to do when the server refuses. Null means take no for an answer,
  /// which is right for a transfer running in an isolate with nobody to ask.
  final SftpEscalation? escalation;

  /// How long any one operation may take. Null waits forever, which is right
  /// inside a transfer that has its own progress to show.
  final Duration? timeout;

  /// What bounds a step of a *transfer*, as opposed to an operation.
  ///
  /// Floored at 60s via [transferStreamTimeout] — same as SCP — so a slow link
  /// is not mistaken for a stall. See [SftpIdleWatchdog].
  Duration? get _streamTimeout => transferStreamTimeout(timeout);

  /// Whatever the SSH account can reach, which sshd decides per path rather
  /// than by a list anything here could enumerate.
  @override
  Future<List<String>> reachableRoots() async => const [];

  @override
  FileBackendTraits get traits => FileBackendTraits(
    permissions: true,
    symlinks: true,
    // Not a property of SFTP but of this connection: escalating means running
    // a shell command, and a session already root has nowhere to escalate to.
    sudoFallback: escalation?.available ?? false,
  );

  @override
  Future<List<FileEntry>> list(String path) => escalate(
    escalation: escalation,
    normal: () async {
      final names = await _bounded('list directory', _sftp.listdir(path));
      return [
        for (final name in names)
          // `.` and `..` are a wire-level detail of the protocol, not entries
          // anybody browses to. Every caller filtered them out, one of them
          // incorrectly.
          if (name.filename != '.' && name.filename != '..') _entryOf(name),
      ];
    },
    // A directory this user may not list is the case sudo exists for, so
    // reading escalates like writing does. The command is `shell_file_ops`',
    // shared with the SCP backend, which has no protocol for a listing at all.
    sudoCommand: () => shellListCommand(path),
    fromOutput: parseShellFileRecords,
  );

  @override
  Future<FileEntry?> stat(String path, {bool followLinks = false}) => escalate(
    escalation: escalation,
    normal: () async {
      // Without following by default: a symlink is a link, and a link to
      // nowhere is still an entry rather than free space. With [followLinks],
      // the target's attributes (or absence, for a dangling link) are what the
      // caller asked for.
      final SftpFileAttrs attrs;
      try {
        attrs = await _bounded(
          'stat',
          _sftp.stat(path, followLink: followLinks),
        );
      } on SftpStatusError catch (e) {
        // Only "no such file" is absence. A refusal is a refusal, and turning
        // it into null would tell a caller it is free to create something there.
        if (e.code == _sftpStatusNoSuchFile) return null;
        rethrow;
      }
      if (!followLinks && attrs.isSymbolicLink) {
        return FileEntry(name: _basename(path), kind: FileKind.link);
      }
      return FileEntry(
        name: _basename(path),
        kind: _kindOf(attrs),
        size: attrs.size,
        modified: _timeOf(attrs.modifyTime),
        mode: _permOf(attrs),
      );
    },
    sudoCommand: () =>
        files.filesSudoStatCommand(path: path, followLinks: followLinks),
    fromOutput: parseShellSudoStat,
  );

  @override
  Future<String> resolvePath(String path) => escalate(
    escalation: escalation,
    normal: () => _bounded('realpath', _sftp.absolute(path)),
    sudoCommand: () => files.filesResolvePathCommand(path: path),
    fromOutput: parseShellResolvedPath,
  );

  @override
  FileBackend withoutEscalation() =>
      escalation == null ? this : SftpFileBackend(_sftp, timeout: timeout);

  @override
  Future<void> mkdir(String path) => runWithEscalation(
    escalation: escalation,
    normal: () => _bounded('mkdir', _sftp.mkdir(path)),
    sudoCommand: () => files.filesMkdirCommand(path: path, parents: true),
  );

  @override
  Future<void> remove(String path, {bool recursive = false}) async {
    // `lstat`, not `stat`: a symlink to a directory is a link, and following
    // it here meant running `rmdir` on the link, which every server refuses.
    //
    // Inside the try, because a path under a directory this user cannot
    // traverse fails here rather than at the delete — and outside the
    // escalation it never reached the sudo retry the class advertises.
    bool? isDir;
    try {
      isDir = (await _bounded(
        'stat',
        _sftp.stat(path, followLink: false),
      )).isDirectory;
    } catch (e) {
      if (!isPermissionDenied(e)) rethrow;
      // Unknown, and about to be escalated: `rm -r` covers both shapes and is
      // only reached when the user asked for a recursive delete anyway.
    }

    await runWithEscalation(
      escalation: escalation,
      normal: () async {
        if (isDir != true) {
          await _bounded('remove', _sftp.remove(path));
          return;
        }
        if (recursive) await _removeChildren(path);
        // SFTP has no recursive delete; `rmdir` on a directory with anything
        // left in it fails, which is what the app's "SFTP can't delete a
        // non-empty directory" dialog was explaining to users.
        await _bounded('rmdir', _sftp.rmdir(path));
      },
      // One command instead of walking the tree over a channel that is
      // refusing every step of it.
      //
      // Where the stat was refused, the shell decides what the path is while
      // keeping the caller's choice of recursion: a stat this account was
      // refused is not consent for `rm -r`.
      sudoCommand: () => files.filesRemoveCommand(
        path: path,
        isDir: isDir,
        recursive: recursive,
        force: true,
      ),
    );
  }

  Future<void> _removeChildren(String path) async {
    for (final entry in await list(path)) {
      final child = _join(path, entry.name);
      if (entry.isDir) {
        await _removeChildren(child);
        await _bounded('rmdir', _sftp.rmdir(child));
      } else {
        await _bounded('remove', _sftp.remove(child));
      }
    }
  }

  @override
  Future<void> rename(String from, String to, {bool replace = true}) =>
      !replace && isCaseOnlyRename(from, to)
      ? renameCaseOnly(this, from, to)
      : runWithEscalation(
        escalation: escalation,
        normal: () async {
          if (replace) return _bounded('rename', _sftp.rename(from, to));
          final source = await _bounded(
            'stat',
            _sftp.stat(from, followLink: false),
          );
          if (source.isDirectory) {
            // `rename(2)` refuses a file or a non-empty directory in the way,
            // and an empty one holds nothing to lose.
            if (await withoutEscalation().stat(to) != null) {
              throw DestinationExistsException(to);
            }
            return _bounded('rename', _sftp.rename(from, to));
          }
          await _ontoReserved(to, () => _replace(from, to));
        },
        // The same guard the SCP backend needs, for the same reason and only on
        // this path: `SSH_FXP_RENAME` refuses a destination that is a
        // directory, and `mv` files the source away inside it instead.
        // Escalating a rename must not quietly change what the rename does.
        sudoCommand: () => shellRenameCommand(from, to, replace: replace),
      );

  /// [commit] onto [path], created first with `SSH_FXF_EXCL`: a file that
  /// appears there after any check makes this fail rather than be replaced.
  /// [commit] replaces the reservation, which [_replace] does on servers
  /// without `posix-rename` too.
  Future<void> _ontoReserved(
    String path,
    Future<void> Function() commit,
  ) async {
    final SftpFile reserved;
    try {
      reserved = await _openFile(
        'reserve',
        _sftp.open(
          path,
          mode:
              SftpFileOpenMode.create |
              SftpFileOpenMode.exclusive |
              SftpFileOpenMode.write,
        ),
        lateCleanup: (file) async {
          await file.close();
          try {
            await _sftp.remove(path);
          } catch (_) {}
        },
      );
    } on TimeoutException {
      rethrow;
    } catch (e, s) {
      FileEntry? there;
      try {
        there = await withoutEscalation().stat(path);
      } catch (_) {}
      if (there != null) throw DestinationExistsException(path);
      Error.throwWithStackTrace(e, s);
    }
    try {
      await _bounded('close file', reserved.close());
      await commit();
    } on TimeoutException {
      // The channel is closed by now (`_bounded`), and whether the rename
      // landed on the reservation is unknown: nothing more can be asked.
      rethrow;
    } catch (_) {
      try {
        await _bounded('remove', _sftp.remove(path));
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> chmod(String path, int mode) => runWithEscalation(
    escalation: escalation,
    normal: () => _bounded(
      'chmod',
      // `SSH_FXP_SETSTAT` rather than a shell `chmod`, which is what this used
      // to run: a server that serves SFTP need not give out shells, and
      // changing a mode is something the protocol itself does.
      _sftp.setStat(path, SftpFileAttrs(mode: SftpFileMode.value(mode))),
    ),
    sudoCommand: () => files.filesChmodCommand(path: path, mode: mode),
  );

  @override
  Stream<List<int>> read(String path, {int offset = 0}) async* {
    final file = await _openFile(
      'open for read',
      _sftp.open(path, mode: SftpFileOpenMode.read),
      lateCleanup: (file) => file.close(),
    );
    try {
      // Bounded by the gap between chunks, not by the length of the read: a
      // slow transfer is not a stalled one, and the same five seconds that is
      // generous for a `stat` would abort every large file over a bad link.
      // Unbounded is what it was, and a server that accepted the channel and
      // then said nothing left this stream — and the isolate around it — alive
      // for as long as the process was.
      final idle = _streamTimeout;
      final bytes = file.read(offset: offset);
      yield* idle == null ? bytes : bytes.timeout(idle);
    } finally {
      await _bounded('close file', file.close());
    }
  }

  @override
  Future<void> write(
    String path,
    Stream<List<int>> Function() open, {
    int? size,
    void Function(String staging)? onStaging,
    void Function(FileEntry entry)? onWrittenEntry,
    bool replace = true,
  }) async {
    // Opened once: a timed-out rename has an unknown outcome, so an SFTP write
    // is never replayed.
    final data = open();
    // Intentionally unused: a timed-out rename has an unknown outcome, so an
    // SFTP write is never replayed.
    // Beside the destination for the same reason as the local backend: a
    // rename on the far side is cheap and atomic only within one filesystem.
    final staging = stagingNameFor(path);
    onStaging?.call(staging);
    var wrote = false;
    var replacementOutcomeUnknown = false;
    try {
      final file = await _openFile(
        'open for write',
        _sftp.open(
          staging,
          mode:
              SftpFileOpenMode.create |
              SftpFileOpenMode.write |
              SftpFileOpenMode.truncate,
        ),
        lateCleanup: (file) async {
          await file.close();
          try {
            await _sftp.remove(staging);
          } catch (_) {}
        },
      );
      wrote = true;
      try {
        // Bounded the same way [read] is, and for the same reason: `done`
        // resolves when the server has taken everything, and a server that
        // stops acknowledging never resolves it. `onProgress` is the only
        // sign of life there is, so it is what restarts the clock.
        final idle = _streamTimeout;
        final watchdog = idle == null ? null : SftpIdleWatchdog('write', idle);
        try {
          final writer = file.write(
            data.map(Uint8List.fromList),
            onProgress: watchdog == null ? null : (_) => watchdog.beat(),
          );
          await (watchdog == null ? writer.done : watchdog.guard(writer.done));
        } finally {
          watchdog?.cancel();
        }
        await _bounded('close file', file.close());
      } catch (e) {
        // As in the local backend: a close that complains about a handle the
        // failure already invalidated must not replace the failure.
        if (e is! TimeoutException) {
          try {
            await _bounded('close file', file.close());
          } catch (_) {}
        }
        rethrow;
      }
      // Before the rename, which is what carries a mode onto the destination:
      // the staged copy was created with the far side's umask, so replacing a
      // 0755 script left it 0644 and a 0600 file world-readable.
      await carryModeToStaging(this, staging, path);
      final stagedEntry = onWrittenEntry == null
          ? null
          : await statStagedFile(this, staging);
      try {
        if (replace) {
          await _replace(staging, path);
        } else {
          await _ontoReserved(path, () => _replace(staging, path));
        }
      } on TimeoutException {
        replacementOutcomeUnknown = true;
        rethrow;
      }
      if (stagedEntry != null) onWrittenEntry?.call(stagedEntry);
    } catch (_) {
      if (wrote && !replacementOutcomeUnknown) {
        try {
          await _sftp.remove(staging);
        } catch (_) {
          // Best effort. The write's own error is the one worth reporting.
        }
      }
      rethrow;
    }
  }

  /// Renames [staging] over [path], whether or not something is there.
  ///
  /// `SSH_FXP_RENAME` is specified to *fail* when the destination exists, and
  /// only servers carrying `posix-rename@openssh.com` replace it — which the
  /// client prefers when offered. Everywhere else, overwriting means deleting
  /// first. That is a moment where neither file is in place, and it is still
  /// better than truncating the destination before the bytes have arrived.
  Future<void> _replace(String staging, String path) async {
    await replaceSftpPath(
      staging: staging,
      destination: path,
      aside: stagingNameFor(path),
      rename: (from, to) => _bounded('rename', _sftp.rename(from, to)),
      remove: (target) => _bounded('remove', _sftp.remove(target)),
    );
  }

  @override
  Future<void> close() => _sftp.close();

  Future<T> _bounded<T>(String what, Future<T> future) async {
    final limit = timeout;
    if (limit == null) return future;
    try {
      return await withSftpOpTimeout(what, future, limit);
    } on TimeoutException {
      // Future.timeout cannot cancel a request already on the wire. Closing
      // the SFTP channel fences its late reply before callers retry anything.
      unawaited(_sftp.close().catchError((_) {}));
      rethrow;
    }
  }

  Future<SftpFile> _openFile(
    String what,
    Future<SftpFile> future, {
    required FutureOr<void> Function(SftpFile file) lateCleanup,
  }) async {
    final limit = timeout;
    if (limit == null) return future;
    try {
      return await withSftpLateCleanupTimeout(
        what,
        future,
        limit,
        cleanup: lateCleanup,
      );
    } on TimeoutException {
      unawaited(_sftp.close().catchError((_) {}));
      rethrow;
    }
  }

  /// `SSH_FX_NO_SUCH_FILE`, from the SFTP protocol.
  static const _sftpStatusNoSuchFile = 2;

  static FileEntry _entryOf(SftpName name) => FileEntry(
    name: name.filename,
    kind: _kindOf(name.attr),
    size: name.attr.size,
    modified: _timeOf(name.attr.modifyTime),
    mode: _permOf(name.attr),
  );

  /// SFTP's mode is the type and the permissions in one number; [FileEntry]
  /// keeps only the half that `chmod` takes.
  static int? _permOf(SftpFileAttrs attrs) {
    final value = attrs.mode?.value;
    return value == null ? null : value & kFilePermMask;
  }

  static FileKind _kindOf(SftpFileAttrs attrs) {
    if (attrs.isDirectory) return FileKind.dir;
    if (attrs.isSymbolicLink) return FileKind.link;
    if (attrs.isFile) return FileKind.file;
    return FileKind.other;
  }

  /// SFTP counts seconds; the rest of the app counts milliseconds.
  static DateTime? _timeOf(int? seconds) => seconds == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

  static String _basename(String path) {
    final trimmed = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final slash = trimmed.lastIndexOf('/');
    return slash < 0 ? trimmed : trimmed.substring(slash + 1);
  }

  static String _join(String dir, String name) =>
      dir.endsWith('/') ? '$dir$name' : '$dir/$name';
}
