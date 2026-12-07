import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:server_box/data/file/backend/sftp_escalation.dart';
import 'package:server_box/data/file/backend/sftp_sudo.dart';
import 'package:server_box/data/model/admin/sudo_error.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/model/file/file_issue.dart';

/// What opening a remote file for editing produced.
sealed class SshFileEditOpenResult {
  const SshFileEditOpenResult();
}

final class SshFileEditOpened extends SshFileEditOpenResult {
  const SshFileEditOpened(this.session, {this.size});

  final SshFileEditSession session;
  final int? size;
}

final class SshFileEditCancelled extends SshFileEditOpenResult {
  const SshFileEditCancelled();
}

final class SshFileEditMissing extends SshFileEditOpenResult {
  const SshFileEditMissing();
}

final class SshFileEditUnsupported extends SshFileEditOpenResult {
  const SshFileEditUnsupported();
}

final class SshFileEditTooLarge extends SshFileEditOpenResult {
  const SshFileEditTooLarge(this.size, {this.requiresSudo = false});

  final int size;
  final bool requiresSudo;
}

/// Opens a server file over SFTP/SCP (with optional `sudo` escalation) and
/// creates an [SshFileEditSession] that checks for concurrent remote changes
/// before each save and writes through symlinks without breaking them or
/// resetting permissions.
final class SshFileEdit {
  SshFileEdit({
    required FileBackend backend,
    required this.sudoHelper,
    required this.sudoMode,
    required this.confirmSudoRetry,
    this.fallbackSize,
  }) : rawBackend = backend.withoutEscalation();

  /// Unescalated backend view so this coordinator is the single owner of `sudo`
  /// confirmation and password lifetime across multi-step open and save flows.
  final FileBackend rawBackend;
  final SftpSudoHelper sudoHelper;
  final ValueNotifier<bool> sudoMode;
  final Future<bool> Function() confirmSudoRetry;
  final Future<int?> Function(String remotePath)? fallbackSize;

  Future<SshFileEditOpenResult> open({
    required String remotePath,
    required String localPath,
    required int maxBytes,
    void Function(int received, int? total)? onProgress,
    bool Function()? cancelled,
    Future<void>? cancelSignal,
    void Function()? onBeforeCommit,
  }) async {
    var useSudo = sudoMode.value && sudoHelper.enabled;
    String? sudoPassword;
    int? resolvedSize;

    Future<FileEntry?> statTarget() async {
      if (cancelled?.call() ?? false) throw const SudoCancelled();
      if (useSudo) {
        sudoPassword ??= await sudoHelper.ensurePassword();
        if (sudoPassword == null || (cancelled?.call() ?? false)) {
          throw const SudoCancelled();
        }
        return sudoHelper.statFile(
          remotePath,
          followLinks: true,
          password: sudoPassword,
          onPasswordAccepted: (pwd) => sudoPassword = pwd,
        );
      }
      try {
        return await rawBackend.stat(remotePath, followLinks: true);
      } catch (e) {
        if (cancelled?.call() ?? false) throw const SudoCancelled();
        if (!sudoHelper.enabled || !isPermissionDenied(e)) rethrow;
        if (!await confirmSudoRetry()) throw const SudoCancelled();
        if (cancelled?.call() ?? false) throw const SudoCancelled();
        sudoPassword = await sudoHelper.ensurePassword();
        if (sudoPassword == null || (cancelled?.call() ?? false)) {
          throw const SudoCancelled();
        }
        final entry = await sudoHelper.statFile(
          remotePath,
          followLinks: true,
          password: sudoPassword,
          onPasswordAccepted: (pwd) => sudoPassword = pwd,
        );
        if (cancelled?.call() ?? false) throw const SudoCancelled();
        sudoMode.value = true;
        useSudo = true;
        return entry;
      }
    }

    FileEntry? resolved;
    try {
      resolved = await statTarget();
    } on SudoCancelled {
      return const SshFileEditCancelled();
    }

    Future<SshFileEditOpenResult?> validateResolved(FileEntry? entry) async {
      if (entry == null) return const SshFileEditMissing();
      if (entry.kind != FileKind.file) return const SshFileEditUnsupported();

      final int? size;
      if (entry.size case final known?) {
        size = known;
      } else if (useSudo) {
        size = await sudoHelper.getFileSize(
          remotePath,
          password: sudoPassword,
          onPasswordAccepted: (pwd) => sudoPassword = pwd,
        );
      } else {
        size = await fallbackSize?.call(remotePath);
      }
      if (size == null) return const SshFileEditMissing();
      resolvedSize = size;
      if (size > maxBytes) {
        return SshFileEditTooLarge(size, requiresSudo: useSudo);
      }
      return null;
    }

    try {
      if (await validateResolved(resolved) case final problem?) {
        return problem;
      }
    } on SudoCancelled {
      return const SshFileEditCancelled();
    }

    // Recorded before the bytes are read so any concurrent write during or
    // after the download is detected at save rather than silently overwritten.
    var initialVersion = fileEntryVersion(resolved);

    try {
      if (cancelled?.call() ?? false) return const SshFileEditCancelled();
      if (useSudo) {
        await sudoHelper.downloadFile(
          remotePath,
          localPath,
          maxBytes: maxBytes,
          password: sudoPassword,
          onPasswordAccepted: (pwd) => sudoPassword = pwd,
          onProgress: onProgress == null
              ? null
              : (bytes) => onProgress(bytes, resolvedSize),
          cancelled: cancelled,
          cancelSignal: cancelSignal,
          onBeforeCommit: onBeforeCommit,
        );
      } else {
        try {
          await stageStreamToLocalFile(
            rawBackend.read(remotePath),
            localPath,
            maxBytes: maxBytes,
            onProgress: onProgress == null
                ? null
                : (bytes) => onProgress(bytes, resolvedSize),
            cancelled: cancelled,
            cancelSignal: cancelSignal,
            onBeforeCommit: onBeforeCommit,
          );
        } catch (e) {
          if (e is FileStageCancelled || (cancelled?.call() ?? false)) {
            return const SshFileEditCancelled();
          }
          if (!sudoHelper.enabled || !isPermissionDenied(e)) rethrow;
          if (!await confirmSudoRetry()) return const SshFileEditCancelled();
          if (cancelled?.call() ?? false) return const SshFileEditCancelled();
          sudoPassword = await sudoHelper.ensurePassword();
          if (sudoPassword == null || (cancelled?.call() ?? false)) {
            return const SshFileEditCancelled();
          }
          useSudo = true;
          // Refresh baseline right before the escalated read in case the file
          // changed while the user was confirming sudo and entering a password.
          resolved = await sudoHelper.statFile(
            remotePath,
            followLinks: true,
            password: sudoPassword,
            onPasswordAccepted: (pwd) => sudoPassword = pwd,
          );
          if (cancelled?.call() ?? false) return const SshFileEditCancelled();
          if (await validateResolved(resolved) case final problem?) {
            return problem;
          }
          initialVersion = fileEntryVersion(resolved);
          if (cancelled?.call() ?? false) return const SshFileEditCancelled();
          await sudoHelper.downloadFile(
            remotePath,
            localPath,
            maxBytes: maxBytes,
            password: sudoPassword,
            onPasswordAccepted: (pwd) => sudoPassword = pwd,
            onProgress: onProgress == null
                ? null
                : (bytes) => onProgress(bytes, resolvedSize),
            cancelled: cancelled,
            cancelSignal: cancelSignal,
            onBeforeCommit: onBeforeCommit,
          );
          if (cancelled?.call() ?? false) return const SshFileEditCancelled();
          sudoMode.value = true;
        }
      }
    } on FileTooLargeException catch (e) {
      int? freshSize;
      try {
        final fresh = useSudo
            ? await sudoHelper.statFile(
                remotePath,
                followLinks: true,
                password: sudoPassword,
                onPasswordAccepted: (pwd) => sudoPassword = pwd,
              )
            : await rawBackend.stat(remotePath, followLinks: true);
        if (fresh?.size != null && fresh!.size! >= e.size) {
          freshSize = fresh.size!;
        }
      } catch (_) {}
      // Do not pass a partial capped read count as the complete file size when
      // a reliable size cannot be refreshed; propagate a retryable error instead.
      if (freshSize == null) rethrow;
      return SshFileEditTooLarge(freshSize, requiresSudo: useSudo);
    } on FileStageCancelled {
      return const SshFileEditCancelled();
    } on SudoCancelled {
      return const SshFileEditCancelled();
    }

    return SshFileEditOpened(
      SshFileEditSession._(
        remotePath: remotePath,
        rawBackend: rawBackend,
        sudoHelper: sudoHelper,
        sudoMode: sudoMode,
        confirmSudoRetry: confirmSudoRetry,
        initialVersion: initialVersion,
      ),
      size: resolvedSize,
    );
  }
}

/// Tracks the last-seen remote version of one open file and serializes saves.
final class SshFileEditSession {
  SshFileEditSession._({
    required this.remotePath,
    required this.rawBackend,
    required this.sudoHelper,
    required this.sudoMode,
    required this.confirmSudoRetry,
    required String? initialVersion,
  }) : _version = initialVersion;

  final String remotePath;
  final FileBackend rawBackend;
  final SftpSudoHelper sudoHelper;
  final ValueNotifier<bool> sudoMode;
  final Future<bool> Function() confirmSudoRetry;

  String? _version;
  bool _versionUnverified = false;
  Future<void> _serial = Future<void>.value();

  @visibleForTesting
  String? get version => _version;

  @visibleForTesting
  bool get versionUnverified => _versionUnverified;

  /// Writes [localPath] back to [remotePath]; answers false when the user
  /// declined to overwrite or cancelled privilege escalation.
  Future<bool> save(
    String localPath, {
    required Future<bool> Function() confirmOverwrite,
  }) {
    final completer = Completer<bool>();
    _serial = _serial.then((_) async {
      try {
        completer.complete(
          await _saveOnce(localPath, confirmOverwrite: confirmOverwrite),
        );
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  Future<bool> _saveOnce(
    String localPath, {
    required Future<bool> Function() confirmOverwrite,
  }) async {
    var useSudo = sudoMode.value && sudoHelper.enabled;
    String? sudoPassword;
    if (useSudo) {
      sudoPassword = await sudoHelper.ensurePassword();
      if (sudoPassword == null) return false;
    }

    Future<bool> escalateForSave() async {
      if (!sudoHelper.enabled) return false;
      if (!await confirmSudoRetry()) return false;
      sudoPassword = await sudoHelper.ensurePassword();
      if (sudoPassword == null) return false;
      useSudo = true;
      sudoMode.value = true;
      return true;
    }

    ({bool absent, String? version})? confirmedState;
    final expected = _version;
    if (_versionUnverified || expected != null) {
      FileEntry? current;
      var statSucceeded = false;
      try {
        if (useSudo) {
          current = await sudoHelper.statFile(
            remotePath,
            followLinks: true,
            password: sudoPassword,
            onPasswordAccepted: (pwd) => sudoPassword = pwd,
          );
          statSucceeded = true;
        } else {
          try {
            current = await rawBackend.stat(remotePath, followLinks: true);
            statSucceeded = true;
          } catch (e) {
            if (!sudoHelper.enabled || !isPermissionDenied(e)) rethrow;
            if (!await escalateForSave()) return false;
            current = await sudoHelper.statFile(
              remotePath,
              followLinks: true,
              password: sudoPassword,
              onPasswordAccepted: (pwd) => sudoPassword = pwd,
            );
            statSucceeded = true;
          }
        }
      } on SudoCancelled {
        return false;
      } on SudoRejected {
        rethrow;
      } catch (e, s) {
        Loggers.app.warning('Stat before saving $remotePath', e, s);
      }

      if (_needsOverwriteConfirmation(
        statSucceeded: statSucceeded,
        current: current,
        expected: expected,
        unverified: _versionUnverified,
      )) {
        if (!await confirmOverwrite()) return false;
        if (statSucceeded) {
          confirmedState = (
            absent: current == null,
            version: fileEntryVersion(current),
          );
        }
      }
    }

    FileEntry? written;
    try {
      if (useSudo) {
        written = await sudoHelper.uploadFile(
          localPath,
          remotePath,
          password: sudoPassword,
          onPasswordAccepted: (pwd) => sudoPassword = pwd,
        );
      } else {
        final bytes = await File(localPath).readAsBytes();
        try {
          // Resolve symlinks first so staging and rename replace the target
          // file in its own directory, keeping the symlink and the target's
          // permission bits (`0600`/`0755`) intact.
          var writeTarget = remotePath;
          try {
            final entry = await rawBackend.stat(remotePath, followLinks: false);
            if (entry != null && entry.kind == FileKind.link) {
              writeTarget = await rawBackend.resolvePath(remotePath);
            }
          } catch (e) {
            if (classifyFileError(e) != FileIssue.notFound) rethrow;
          }
          await rawBackend.write(
            writeTarget,
            () => Stream<List<int>>.value(bytes),
            size: bytes.length,
            onWrittenEntry: (entry) => written = entry,
          );
        } on SudoCancelled {
          return false;
        } catch (e) {
          if (!sudoHelper.enabled || !isPermissionDenied(e)) rethrow;
          if (!await escalateForSave()) return false;
          if (_versionUnverified || expected != null) {
            FileEntry? current;
            var statSucceeded = false;
            try {
              current = await sudoHelper.statFile(
                remotePath,
                followLinks: true,
                password: sudoPassword,
                onPasswordAccepted: (pwd) => sudoPassword = pwd,
              );
              statSucceeded = true;
            } on SudoCancelled {
              return false;
            } on SudoRejected {
              rethrow;
            } catch (err, st) {
              Loggers.app.warning(
                'Sudo stat before saving $remotePath',
                err,
                st,
              );
            }
            if (_needsOverwriteConfirmation(
              statSucceeded: statSucceeded,
              current: current,
              expected: expected,
              unverified: _versionUnverified,
              confirmedState: confirmedState,
            )) {
              if (!await confirmOverwrite()) return false;
            }
          }
          written = await sudoHelper.uploadFile(
            localPath,
            remotePath,
            password: sudoPassword,
            onPasswordAccepted: (pwd) => sudoPassword = pwd,
          );
        }
      }
    } on SudoCancelled {
      return false;
    }

    // Baseline strictly from the exclusive staged file measured before rename;
    // a post-rename `stat(remotePath)` could adopt another writer's concurrent
    // change as our own baseline and silently overwrite it on the next save.
    if (written == null) {
      _version = null;
      _versionUnverified = true;
    } else {
      _version = fileEntryVersion(written);
      _versionUnverified = false;
    }
    return true;
  }

  static bool _needsOverwriteConfirmation({
    required bool statSucceeded,
    required FileEntry? current,
    required String? expected,
    required bool unverified,
    ({bool absent, String? version})? confirmedState,
  }) {
    if (!statSucceeded) return true;
    final now = fileEntryVersion(current);
    if (confirmedState != null &&
        (current == null) == confirmedState.absent &&
        now == confirmedState.version) {
      return false;
    }
    if (unverified) return true;
    if (expected == null) return false;
    return _hasRemoteChanged(expected, current);
  }

  static bool _hasRemoteChanged(String expected, FileEntry? current) {
    if (current == null) return true;
    final now = fileEntryVersion(current);
    return now != null && now != expected;
  }
}
