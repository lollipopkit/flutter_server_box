import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';

/// Reads and writes backup content through a user-selected destination.
sealed class BackupSource {
  const BackupSource();

  /// Stable telemetry label (never localized or subject to obfuscation).
  String get diagKind;

  /// Whether saving to this destination should show a success toast.
  bool get toastsOnSave;

  /// Whether an empty read should show an empty toast.
  bool get toastsOnEmpty;

  /// Reads backup content for a restore: as bytes, since an age file from
  /// the `age` CLI is binary unless armored.
  Future<Uint8List?> getContent();

  /// Writes the backup at [filePath] to this destination.
  Future<void> saveContent(String filePath);
}

/// Shares backup files and reads files selected by the user.
final class FileBackupSource extends BackupSource {
  const FileBackupSource();

  @override
  String get diagKind => 'file';

  @override
  bool get toastsOnSave => false;

  @override
  bool get toastsOnEmpty => false;

  @override
  Future<Uint8List?> getContent() => Pfs.pickFileBytes();

  @override
  Future<void> saveContent(String filePath) async {
    await Pfs.sharePaths(paths: [filePath]);
  }
}

/// Copies backups to and restores backups from the clipboard.
final class ClipboardBackupSource extends BackupSource {
  const ClipboardBackupSource();

  @override
  String get diagKind => 'clipboard';

  @override
  bool get toastsOnSave => true;

  @override
  bool get toastsOnEmpty => true;

  @override
  Future<Uint8List?> getContent() async {
    final text = await Pfs.paste();
    if (text == null || text.isEmpty) {
      return null;
    }
    return utf8.encode(text.trim());
  }

  @override
  Future<void> saveContent(String filePath) async {
    final content = await File(filePath).readAsString();
    Pfs.copy(content);
  }
}
