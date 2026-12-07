import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/archive_inspector.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/data/file/structured_formatter.dart';
import 'package:server_box/view/page/file/preview/archive_preview.dart';
import 'package:server_box/view/page/file/preview/image_preview.dart';
import 'package:server_box/view/page/file/preview/large_file_viewer.dart';
import 'package:server_box/view/page/file/preview/structured_preview.dart';
import 'package:server_box/view/page/file/preview/svg_preview.dart';
import 'package:server_box/view/page/file/preview/system_open.dart';

/// Arguments for [FilePreviewPage].
final class FilePreviewArgs {
  const FilePreviewArgs({
    required this.title,
    required this.nativePath,
    required this.kind,
    required this.fileSize,
    this.mimeType,
    this.modified,
    this.onOpenEditor,
    @visibleForTesting this.structuredLoader,
    @visibleForTesting this.archiveLoader,
  });

  final String title;
  final String nativePath;
  final FilePreviewKind kind;
  final int fileSize;
  final String? mimeType;
  final DateTime? modified;

  /// Optional callback that opens the same file in [EditorPage] (with remote
  /// save-back wired when applicable).
  final Future<void> Function(BuildContext context)? onOpenEditor;

  @visibleForTesting
  final Future<StructuredParseResult> Function(StructuredParseRequest)?
  structuredLoader;

  @visibleForTesting
  final Future<ArchiveInspectResult> Function(ArchiveInspectRequest)?
  archiveLoader;
}

/// Unified built-in file preview page for images, SVGs, structured data
/// (JSON/YAML/XML/CSV/HTML), archives, and PDF/audio/video quick-open cards.
class FilePreviewPage extends StatefulWidget {
  const FilePreviewPage({super.key, required this.args});

  final FilePreviewArgs args;

  static const route = AppRouteArg<void, FilePreviewArgs>(
    page: FilePreviewPage.new,
    path: '/files/preview',
  );

  @override
  State<FilePreviewPage> createState() => _FilePreviewPageState();
}

class _FilePreviewPageState extends State<FilePreviewPage> {
  var _rev = 0;
  late int _fileSize = widget.args.fileSize;
  late DateTime? _modified = widget.args.modified;

  Future<void> _openEditor() async {
    final openEditor = widget.args.onOpenEditor;
    if (openEditor == null) return;
    await openEditor(context);
    if (!mounted) return;
    // Evict cached raster image before bumping `_rev` on both the stat-success
    // and stat-failure paths so edits at the same native path are visible.
    if (widget.args.kind == FilePreviewKind.image) {
      await ImagePreviewView.evictCache(
        widget.args.nativePath,
      ).catchError((_) => false);
      if (!mounted) return;
    }
    // Refresh preview content and metadata in case the file was edited & saved.
    try {
      final stat = await File(widget.args.nativePath).stat();
      if (!mounted) return;
      setState(() {
        _rev++;
        if (stat.type != FileSystemEntityType.notFound) {
          _fileSize = stat.size;
          _modified = stat.modified;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _rev++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(
          up: args.title,
          down: _fileSize.bytes2Str,
        ),
        actions: [
          if (args.onOpenEditor != null &&
              _fileSize <= FilePreviewLimits.editorMaxBytes())
            Btn.icon(
              icon: const Icon(Icons.edit_outlined, size: 20),
              text: libL10n.edit,
              onTap: _openEditor,
            ),
          Btn.icon(
            icon: const Icon(Icons.data_object, size: 20),
            text: l10n.filePreviewHex,
            onTap: () => _openHex(context),
          ),
          Btn.icon(
            icon: const Icon(Icons.open_in_new, size: 20),
            text: l10n.filePreviewOpenExternal,
            onTap: () => openFileWithSystemApp(
              args.nativePath,
              title: args.title,
            ),
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final args = widget.args;
    return switch (args.kind) {
      FilePreviewKind.image when _fileSize <= FilePreviewLimits.imageMaxBytes =>
        ImagePreviewView(
          key: ValueKey(_rev),
          nativePath: args.nativePath,
          fileSize: _fileSize,
        ),
      FilePreviewKind.svg when _fileSize <= FilePreviewLimits.svgMaxBytes =>
        SvgPreviewView(
          key: ValueKey(_rev),
          nativePath: args.nativePath,
          fileSize: _fileSize,
        ),
      FilePreviewKind.structured
          when _fileSize <= FilePreviewLimits.structuredMaxBytes =>
        StructuredPreviewView(
          key: ValueKey(_rev),
          nativePath: args.nativePath,
          format: structuredFormatForName(args.title) ?? StructuredFormat.json,
          onOpenEditor: args.onOpenEditor == null ? null : _openEditor,
          loader: args.structuredLoader,
        ),
      FilePreviewKind.archive
          when _fileSize <= FilePreviewLimits.archiveMaxBytes() =>
        ArchivePreviewView(
          key: ValueKey(_rev),
          nativePath: args.nativePath,
          fileName: args.title,
          loader: args.archiveLoader,
        ),
      FilePreviewKind.structured || FilePreviewKind.svg =>
        _OversizedTextFallbackCard(
          args: args,
          fileSize: _fileSize,
          modified: _modified,
          canEdit:
              args.onOpenEditor != null &&
              _fileSize <= FilePreviewLimits.editorMaxBytes(),
          onOpenEditor: _openEditor,
          onOpenChunkedText: () => _openChunked(context, initialHex: false),
          onInspectHex: () => _openChunked(context, initialHex: true),
        ),
      _ => _MediaDocumentCard(
        args: args,
        fileSize: _fileSize,
        modified: _modified,
        onInspectHex: () => _openChunked(context, initialHex: true),
      ),
    };
  }

  void _openHex(BuildContext context) => _openChunked(context, initialHex: true);

  Future<void> _openChunked(
    BuildContext context, {
    required bool initialHex,
  }) async {
    final args = widget.args;
    final FileStat stat;
    try {
      stat = await File(args.nativePath).stat();
    } catch (e) {
      if (context.mounted) Toast.error('${libL10n.fail}: ${args.title}', body: '$e');
      return;
    }
    if (!context.mounted) return;
    if (stat.type == FileSystemEntityType.notFound) {
      Toast.error('${libL10n.fail}: ${args.title}');
      return;
    }
    if (mounted && stat.size != _fileSize) {
      setState(() {
        _fileSize = stat.size;
        _modified = stat.modified;
      });
    }
    await LargeFileViewerPage.route.go(
      context,
      LargeFileViewerArgs(
        title: args.title,
        source: LocalChunkedFileSource(args.nativePath, stat.size),
        nativePath: args.nativePath,
        mimeType: args.mimeType,
        initialHex: initialHex,
      ),
    );
  }
}

class _OversizedTextFallbackCard extends StatelessWidget {
  const _OversizedTextFallbackCard({
    required this.args,
    required this.fileSize,
    required this.modified,
    required this.canEdit,
    required this.onOpenEditor,
    required this.onOpenChunkedText,
    required this.onInspectHex,
  });

  final FilePreviewArgs args;
  final int fileSize;
  final DateTime? modified;
  final bool canEdit;
  final VoidCallback onOpenEditor;
  final VoidCallback onOpenChunkedText;
  final VoidCallback onInspectHex;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mime = args.mimeType ?? mimeTypeForPreview(args.title);
    final modifiedStr = modified?.toLocal().toString().split('.').first;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CardX(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.description_outlined, size: 48, color: cs.primary),
                  UIs.height13,
                  Text(
                    args.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [mime, fileSize.bytes2Str, ?modifiedStr].join(' · '),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      if (canEdit)
                        FilledButton.icon(
                          onPressed: onOpenEditor,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: Text(libL10n.edit),
                        ),
                      if (canEdit)
                        FilledButton.tonalIcon(
                          onPressed: onOpenChunkedText,
                          icon: const Icon(Icons.notes_outlined, size: 18),
                          label: Text(l10n.filePreviewText),
                        )
                      else
                        FilledButton.icon(
                          onPressed: onOpenChunkedText,
                          icon: const Icon(Icons.notes_outlined, size: 18),
                          label: Text(l10n.filePreviewText),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: onInspectHex,
                        icon: const Icon(Icons.data_object, size: 18),
                        label: Text(l10n.filePreviewHex),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MediaDocumentCard extends StatelessWidget {
  const _MediaDocumentCard({
    required this.args,
    required this.fileSize,
    required this.modified,
    required this.onInspectHex,
  });

  final FilePreviewArgs args;
  final int fileSize;
  final DateTime? modified;
  final VoidCallback onInspectHex;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final icon = switch (args.kind) {
      FilePreviewKind.pdf => Icons.picture_as_pdf_outlined,
      FilePreviewKind.audio => Icons.audiotrack_outlined,
      FilePreviewKind.video => Icons.movie_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
    final mime = args.mimeType ?? mimeTypeForPreview(args.title);
    final modifiedStr = modified?.toLocal().toString().split('.').first;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: CardX(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 48, color: cs.primary),
                  UIs.height13,
                  Text(
                    args.title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      mime,
                      fileSize.bytes2Str,
                      ?modifiedStr,
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => openFileWithSystemApp(
                          args.nativePath,
                          title: args.title,
                        ),
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: Text(l10n.filePreviewOpenExternal),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: onInspectHex,
                        icon: const Icon(Icons.data_object, size: 18),
                        label: Text(l10n.filePreviewHex),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
