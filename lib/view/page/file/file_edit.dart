import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/model/file/file_backend.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/file/file_browser.dart';
import 'package:server_box/view/page/file/preview/file_preview_page.dart';
import 'package:server_box/view/page/file/preview/large_file_viewer.dart';

/// The editor as a file page opens it, with the user's editor settings.
EditorPageArgs fileEditorArgs({
  required String path,
  required FutureOr<bool> Function(EditorPageRet) onSave,
  String? title,
}) {
  final font = Stores.setting.editorFontFamily.fetch();
  return EditorPageArgs(
    path: path,
    title: title,
    onSave: onSave,
    closeAfterSave: Stores.setting.closeAfterSave.fetch(),
    softWrap: Stores.setting.editorSoftWrap.fetch(),
    enableHighlight: Stores.setting.editorHighlight.fetch(),
    lightTheme: HighlightTheme.fromThemeMapKey(
      Stores.setting.editorTheme.fetch(),
    ),
    darkTheme: HighlightTheme.fromThemeMapKey(
      Stores.setting.editorDarkTheme.fetch(),
    ),
    fontFamily: font.isEmpty ? null : font,
  );
}

/// Asks whether to overwrite [name] when the remote copy changed since open.
Future<bool> confirmOverwriteRemoteFile(
  BuildContext context,
  String name,
) async {
  if (!context.mounted) return false;
  final overwrite = await context.showSheet<bool>(
    title: libL10n.attention,
    child: Text(l10n.fileChangedOverwrite(name)),
    actions: Btnx.cancelRedOk,
  );
  return overwrite == true && context.mounted;
}

/// Opens [EditorPage] on a downloaded [localPath], serializing saves through
/// [saveBack] and refreshing [handle] after each write that lands.
Future<void> openRemoteFileEditor(
  BuildContext context, {
  required FileBrowserHandle handle,
  required String remotePath,
  required String localPath,
  required Future<bool> Function() saveBack,
  String? title,
}) async {
  var saving = Future<bool>.value(false);
  await EditorPage.route.go(
    context,
    args: fileEditorArgs(
      path: localPath,
      title: title,
      // Caught inside, so one failed save does not leave the chain failed
      // and skip every save after it.
      onSave: (_) => saving = saving.then((_) async {
        try {
          if (!await saveBack()) return false;
          Toast.show(libL10n.saved);
          await handle.refresh();
          return true;
        } catch (e, s) {
          Loggers.app.warning('Failed to save $remotePath', e, s);
          Toast.error(libL10n.fail, body: '$e');
          return false;
        }
      }),
    ),
  );
}

/// Reads the leading [FilePreviewLimits.sniffBytes] bytes of [nativePath]
/// without loading the whole file into memory.
Future<Uint8List> readFileHead(String nativePath) async {
  final file = File(nativePath);
  if (!await file.exists()) return Uint8List(0);
  final raf = await file.open(mode: FileMode.read);
  try {
    return await raf.read(FilePreviewLimits.sniffBytes);
  } finally {
    await raf.close();
  }
}

/// Routes a local file at [nativePath] to the appropriate built-in previewer,
/// interactive [EditorPage], or chunked [LargeFileViewerPage].
///
/// When [forceEditor] is true, text-capable formats (SVG, structured data)
/// open directly in [EditorPage] when within [FilePreviewLimits.editorMaxBytes].
Future<void> openLocalPreviewOrEditor(
  BuildContext context, {
  required String nativePath,
  required String title,
  DateTime? modified,
  bool forceEditor = false,
  Future<void> Function(BuildContext context)? openEditor,
}) async {
  final stat = await File(nativePath).stat();
  if (!context.mounted) return;
  if (stat.type == FileSystemEntityType.notFound) {
    Toast.error('${libL10n.fail}: $title');
    return;
  }

  final fileSize = stat.size;
  final Uint8List head;
  try {
    head = await readFileHead(nativePath);
  } catch (e, s) {
    Loggers.app.warning('Failed to read head of $nativePath', e, s);
    if (context.mounted) Toast.error('${libL10n.fail}: $title', body: '$e');
    return;
  }
  if (!context.mounted) return;

  final kind = sniffFilePreviewKind(
    title,
    head,
    truncated: fileSize > head.length,
  );
  final mime = mimeTypeForPreview(title, head);
  final editorLimit = FilePreviewLimits.editorMaxBytes();

  Future<void> launchEditor(BuildContext ctx) async {
    final fresh = await File(nativePath).stat();
    if (!ctx.mounted) return;
    if (fresh.type == FileSystemEntityType.notFound) {
      Toast.error('${libL10n.fail}: $title');
      return;
    }
    if (fresh.size > FilePreviewLimits.editorMaxBytes()) {
      await LargeFileViewerPage.route.go(
        ctx,
        LargeFileViewerArgs(
          title: title,
          source: LocalChunkedFileSource(nativePath, fresh.size),
          nativePath: nativePath,
          mimeType: mime,
          initialHex: false,
        ),
      );
      return;
    }
    if (openEditor != null) {
      await openEditor(ctx);
      return;
    }
    await EditorPage.route.go(
      ctx,
      args: fileEditorArgs(
        path: nativePath,
        title: title,
        onSave: (_) {
          Toast.show(libL10n.saved);
          return true;
        },
      ),
    );
  }

  // Explicit Edit action checks whether the leading bytes are valid UTF-8 text
  // (tolerating truncation when the file is larger than `head`) before routing
  // to the binary hex viewer, so text files with generic/binary extensions can
  // still be edited when within safe limits.
  if (forceEditor &&
      isLikelyUtf8Text(head, truncated: fileSize > head.length)) {
    if (fileSize <= editorLimit) {
      await launchEditor(context);
    } else {
      await LargeFileViewerPage.route.go(
        context,
        LargeFileViewerArgs(
          title: title,
          source: LocalChunkedFileSource(nativePath, fileSize),
          nativePath: nativePath,
          mimeType: mime,
          initialHex: false,
        ),
      );
    }
    return;
  }

  // Binary files always open in the chunked hex/metadata inspector rather than
  // failing UTF-8 decoding in the text editor.
  if (kind == FilePreviewKind.binary) {
    await LargeFileViewerPage.route.go(
      context,
      LargeFileViewerArgs(
        title: title,
        source: LocalChunkedFileSource(nativePath, fileSize),
        nativePath: nativePath,
        mimeType: mime,
        initialHex: true,
      ),
    );
    return;
  }

  switch (kind) {
    case FilePreviewKind.image:
      if (fileSize <= FilePreviewLimits.imageMaxBytes) {
        await FilePreviewPage.route.go(
          context,
          FilePreviewArgs(
            title: title,
            nativePath: nativePath,
            kind: kind,
            fileSize: fileSize,
            mimeType: mime,
            modified: modified ?? stat.modified,
          ),
        );
      } else {
        await LargeFileViewerPage.route.go(
          context,
          LargeFileViewerArgs(
            title: title,
            source: LocalChunkedFileSource(nativePath, fileSize),
            nativePath: nativePath,
            mimeType: mime,
            initialHex: true,
          ),
        );
      }
      return;

    case FilePreviewKind.svg:
      if (fileSize <= FilePreviewLimits.svgMaxBytes) {
        await FilePreviewPage.route.go(
          context,
          FilePreviewArgs(
            title: title,
            nativePath: nativePath,
            kind: kind,
            fileSize: fileSize,
            mimeType: mime,
            modified: modified ?? stat.modified,
            onOpenEditor: fileSize <= editorLimit ? launchEditor : null,
          ),
        );
      } else if (fileSize <= editorLimit) {
        await launchEditor(context);
      } else {
        await LargeFileViewerPage.route.go(
          context,
          LargeFileViewerArgs(
            title: title,
            source: LocalChunkedFileSource(nativePath, fileSize),
            nativePath: nativePath,
            mimeType: mime,
            initialHex: false,
          ),
        );
      }
      return;

    case FilePreviewKind.structured:
      if (fileSize <= FilePreviewLimits.structuredMaxBytes) {
        await FilePreviewPage.route.go(
          context,
          FilePreviewArgs(
            title: title,
            nativePath: nativePath,
            kind: kind,
            fileSize: fileSize,
            mimeType: mime,
            modified: modified ?? stat.modified,
            onOpenEditor: launchEditor,
          ),
        );
      } else if (fileSize <= editorLimit) {
        await launchEditor(context);
      } else {
        await LargeFileViewerPage.route.go(
          context,
          LargeFileViewerArgs(
            title: title,
            source: LocalChunkedFileSource(nativePath, fileSize),
            nativePath: nativePath,
            mimeType: mime,
            initialHex: false,
          ),
        );
      }
      return;

    case FilePreviewKind.archive:
      if (fileSize <= FilePreviewLimits.archiveMaxBytes()) {
        await FilePreviewPage.route.go(
          context,
          FilePreviewArgs(
            title: title,
            nativePath: nativePath,
            kind: kind,
            fileSize: fileSize,
            mimeType: mime,
            modified: modified ?? stat.modified,
          ),
        );
      } else {
        await LargeFileViewerPage.route.go(
          context,
          LargeFileViewerArgs(
            title: title,
            source: LocalChunkedFileSource(nativePath, fileSize),
            nativePath: nativePath,
            mimeType: mime,
            initialHex: true,
          ),
        );
      }
      return;

    case FilePreviewKind.pdf:
    case FilePreviewKind.audio:
    case FilePreviewKind.video:
      await FilePreviewPage.route.go(
        context,
        FilePreviewArgs(
          title: title,
          nativePath: nativePath,
          kind: kind,
          fileSize: fileSize,
          mimeType: mime,
          modified: modified ?? stat.modified,
        ),
      );
      return;

    case FilePreviewKind.markdown:
    case FilePreviewKind.text:
      if (fileSize <= editorLimit) {
        await launchEditor(context);
      } else {
        await LargeFileViewerPage.route.go(
          context,
          LargeFileViewerArgs(
            title: title,
            source: LocalChunkedFileSource(nativePath, fileSize),
            nativePath: nativePath,
            mimeType: mime,
            initialHex: false,
          ),
        );
      }
      return;

    case FilePreviewKind.binary:
      return;
  }
}

/// Opens a remote large or binary file directly in [LargeFileViewerPage] via
/// [FileBackend.read] without downloading the full file first.
Future<void> openRemoteChunkedViewer(
  BuildContext context, {
  required FileBackend backend,
  required String remotePath,
  required String title,
  required int totalSize,
  bool supportsRandomAccess = true,
  bool initialHex = false,
  Future<void> Function()? onDownload,
}) async {
  await LargeFileViewerPage.route.go(
    context,
    LargeFileViewerArgs(
      title: title,
      source: BackendChunkedFileSource(
        backend: backend,
        remotePath: remotePath,
        totalSize: totalSize,
        supportsRandomAccess: supportsRandomAccess,
      ),
      mimeType: mimeTypeForPreview(title),
      initialHex: initialHex,
      onDownload: onDownload,
    ),
  );
}

/// Runs an asynchronous download [fn] behind a cancellable progress sheet.
///
/// Returns `(result, error, cancelled)`. If the user taps Cancel before the
/// local file commit begins, [isCancelled] flips to `true`, the sheet closes,
/// and the caller's stream aborts cleanly. Once [beginCommit] is invoked,
/// cancellation is suppressed until the commit finishes so the sheet reports
/// the real outcome.
Future<(T? result, Object? error, bool cancelled)> runCancellableDownload<T>(
  BuildContext context, {
  required String fileName,
  required Future<T> Function(
    void Function(int received, int? total) onProgress,
    bool Function() isCancelled,
    Future<void> cancelSignal,
    void Function() beginCommit,
  ) fn,
}) async {
  if (!context.mounted) return (null, null, true);
  final progress = ValueNotifier<(int received, int? total)>((0, null));
  final cancelCompleter = Completer<void>();
  var cancelled = false;
  var committing = false;
  var completed = false;
  var sheetClosed = false;
  void Function()? closeSheet;
  T? result;
  Object? error;

  void triggerCancel() {
    if (committing) return;
    cancelled = true;
    if (!cancelCompleter.isCompleted) cancelCompleter.complete();
  }

  try {
    await context.showSheet<void>(
      title: l10n.filePreviewDownloading(fileName),
      dismissible: false,
      onShown: (close) async {
        closeSheet = close;
        try {
          result = await fn(
            (received, total) {
              if (!cancelled && !sheetClosed) {
                progress.value = (received, total);
              }
            },
            () => !committing && (cancelled || sheetClosed),
            cancelCompleter.future,
            () => committing = true,
          );
          completed = true;
        } on FileStageCancelled {
          committing = false;
          triggerCancel();
          completed = true;
        } catch (e) {
          if (!cancelled && !sheetClosed) error = e;
          completed = true;
        } finally {
          close();
        }
      },
      child: DisposeWith(
        notifiers: [progress],
        child: progress.listenVal((val) {
          final (received, total) = val;
          final ratio = total != null && total > 0
              ? (received / total).clamp(0.0, 1.0)
              : null;
          final label = total != null && total > 0
              ? '${received.bytes2Str} / ${total.bytes2Str}'
              : received.bytes2Str;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: ratio),
              UIs.height7,
              Text(
                label,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        }),
      ),
      actions: [
        Btn.cancel(
          onTap: () {
            if (committing) return;
            triggerCancel();
            (closeSheet ?? () => context.popSheet())();
          },
        ),
      ],
    );
  } finally {
    // Prevent any late `onProgress` callbacks from touching `progress` after
    // `DisposeWith` tears it down, and cancel in-flight work only if the
    // callback has not completed (so a completed `null` result is not mistaken
    // for cancellation).
    sheetClosed = true;
    if (!completed) triggerCancel();
  }

  if (error != null && !cancelled) {
    Toast.error(libL10n.fail, body: '$error');
  }
  return (result, error, cancelled);
}

/// Resolves symlinks and validates that [entry] at [path] is a regular file,
/// showing the appropriate toast when not.
Future<FileEntry?> resolveRegularFile(
  FileBackend backend,
  FileEntry entry,
  String path, {
  bool catchStatErrors = true,
}) async {
  final FileEntry? resolved;
  try {
    resolved = entry.kind == FileKind.link || entry.size == null
        ? await backend.stat(path, followLinks: true)
        : entry;
  } catch (e, s) {
    if (!catchStatErrors) rethrow;
    Loggers.app.warning('Failed to stat $path', e, s);
    Toast.error('${libL10n.fail}: ${entry.name}', body: '$e');
    return null;
  }
  if (resolved == null) {
    Toast.error('${libL10n.fail}: ${entry.name}');
    return null;
  }
  if (resolved.kind != FileKind.file) {
    Toast.error('${libL10n.unsupported}: ${entry.name}');
    return null;
  }
  return resolved;
}

/// Where a server's file at [remotePath] is kept on this device when explicitly
/// downloaded: under the user-visible files directory (`Paths.file`).
String serverLocalPath(String serverId, String remotePath) {
  final parts = remotePath.split('/').where((part) => part.isNotEmpty);
  return parts.fold(
    Paths.file.joinPath(serverId),
    (path, part) => path.joinPath(_safeLocalPathPart(part)),
  );
}

/// App-owned staging path for automatic remote file previews and in-app editing,
/// kept under `Paths.cache` (excluded from user-visible downloads under
/// [Paths.file] and from iOS iCloud backup) so previewing or editing never
/// clobbers a user's downloaded copy.
String serverStagingPath(String serverId, String remotePath) {
  final parts = remotePath.split('/').where((part) => part.isNotEmpty);
  return parts.fold(
    Paths.cache.joinPath('file_staging').joinPath(serverId),
    (path, part) => path.joinPath(_safeLocalPathPart(part)),
  );
}

/// Removes stale staged preview/edit files older than [maxAge] from
/// `Paths.cache/file_staging`.
Future<void> pruneServerStagingDir({
  Duration maxAge = const Duration(hours: 24),
}) async {
  try {
    final root = Directory(Paths.cache.joinPath('file_staging'));
    if (!await root.exists()) return;
    final cutoff = DateTime.now().subtract(maxAge);
    await for (final entity in root.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      try {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) {
          await entity.delete();
        }
      } catch (_) {}
    }
  } catch (_) {}
}

/// A path component that is safe to write on this device.
///
/// A remote name may be anything the far side allows, and this app files
/// downloads under the path they came from — so a name Windows reserves, or
/// one with a separator in it, has to be flattened before it becomes a local
/// directory.
String _safeLocalPathPart(String part) {
  if (part == '.' || part == '..') return '_';
  var safe = part.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
  safe = safe.replaceAll(RegExp(r'[ .]+$'), '');
  if (safe.isEmpty) return '_';

  final baseName = safe.split('.').first.toUpperCase();
  final isReservedDeviceName = RegExp(
    r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$',
  ).hasMatch(baseName);
  if (isReservedDeviceName) safe = '_$safe';
  return safe == part ? safe : '$safe-${_partTag(part)}';
}

/// A short, stable tag for [part], to tell apart two names that flatten to one.
String _partTag(String part) {
  var hash = 0x811c9dc5;
  for (final unit in part.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(36).padLeft(7, '0');
}
