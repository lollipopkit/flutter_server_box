import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/archive_inspector.dart';
import 'package:server_box/data/file/file_preview.dart';

/// Read-only hierarchical archive browser for `.zip`, `.tar`, `.gz`, `.bz2`,
/// `.tar.gz`, `.tar.bz2`, etc.
class ArchivePreviewView extends StatefulWidget {
  const ArchivePreviewView({
    super.key,
    required this.nativePath,
    required this.fileName,
    this.loader,
  });

  final String nativePath;
  final String fileName;
  final Future<ArchiveInspectResult> Function(ArchiveInspectRequest)? loader;

  @override
  State<ArchivePreviewView> createState() => _ArchivePreviewViewState();
}

class _ArchivePreviewViewState extends State<ArchivePreviewView> {
  ArchiveInspectResult? _result;
  var _loading = true;
  var _currentDir = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final req = ArchiveInspectRequest(
      path: widget.nativePath,
      name: widget.fileName,
      maxInputBytes: FilePreviewLimits.archiveMaxBytes(),
    );
    final res = widget.loader != null
        ? await widget.loader!(req)
        : await compute(inspectArchiveFile, req);
    if (!mounted) return;
    setState(() {
      _result = res;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: SizedLoading.medium);
    final res = _result;
    final cs = Theme.of(context).colorScheme;
    if (res == null || res.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            res?.error ?? libL10n.fail,
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.error),
          ),
        ),
      );
    }

    final items = listArchiveDirectory(res.entries, _currentDir);
    final segments = _currentDir.isEmpty ? const <String>[] : _currentDir.split('/');

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Hairline.color(context),
                width: Hairline.thickness,
              ),
            ),
          ),
          child: Row(
            children: [
              Text(
                res.format.toUpperCase(),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${res.totalEntries}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                res.totalUncompressedBytes.bytes2Str,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (res.guardWarning != null || res.truncated)
          Container(
            width: double.infinity,
            color: cs.errorContainer.withValues(alpha: 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              res.guardWarning ?? l10n.filePreviewTruncated(res.entries.length),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onErrorContainer,
              ),
            ),
          ),
        if (segments.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _currentDir = ''),
                  child: const Text('/'),
                ),
                for (var i = 0; i < segments.length; i++) ...[
                  Icon(Icons.chevron_right, size: 16, color: cs.onSurfaceVariant),
                  TextButton(
                    onPressed: i == segments.length - 1
                        ? null
                        : () => setState(
                            () => _currentDir = segments.take(i + 1).join('/'),
                          ),
                    child: Text(segments[i]),
                  ),
                ],
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? Center(child: Text(libL10n.empty))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (context, _) => Divider(
                    height: Hairline.thickness,
                    color: Hairline.color(context),
                  ),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final displayName = item.path.split('/').last;
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        item.isDir
                            ? Icons.folder_outlined
                            : Icons.insert_drive_file_outlined,
                        size: 20,
                        color: item.hasTraversal
                            ? cs.error
                            : (item.isDir ? cs.primary : cs.onSurfaceVariant),
                      ),
                      title: Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: item.isDir
                          ? Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: cs.onSurfaceVariant,
                            )
                          : Text(
                              item.size.bytes2Str,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                      onTap: item.isDir
                          ? () => setState(() => _currentDir = item.path)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
