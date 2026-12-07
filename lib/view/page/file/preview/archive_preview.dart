import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/archive_inspector.dart';
import 'package:server_box/data/file/file_preview.dart';

final _archivePreviewProvider = NotifierProvider.autoDispose
    .family<_ArchivePreviewNotifier, _ArchivePreviewState, Object>(
      _ArchivePreviewNotifier.new,
    );

final class _ArchivePreviewState {
  const _ArchivePreviewState({
    this.result,
    this.loading = true,
    this.currentDir = '',
  });

  final ArchiveInspectResult? result;
  final bool loading;
  final String currentDir;

  _ArchivePreviewState copyWith({
    ArchiveInspectResult? result,
    bool? loading,
    String? currentDir,
  }) => _ArchivePreviewState(
    result: result ?? this.result,
    loading: loading ?? this.loading,
    currentDir: currentDir ?? this.currentDir,
  );
}

final class _ArchivePreviewNotifier extends Notifier<_ArchivePreviewState> {
  _ArchivePreviewNotifier(this.key);

  final Object key;

  @override
  _ArchivePreviewState build() => const _ArchivePreviewState();

  Future<void> load({
    required String nativePath,
    required String fileName,
    Future<ArchiveInspectResult> Function(ArchiveInspectRequest)? loader,
  }) async {
    final req = ArchiveInspectRequest(
      path: nativePath,
      name: fileName,
      maxInputBytes: FilePreviewLimits.archiveMaxBytes(),
    );
    final res = loader != null
        ? await loader(req)
        : await compute(inspectArchiveFile, req);
    if (!ref.mounted) return;
    state = state.copyWith(result: res, loading: false);
  }

  void setCurrentDir(String dir) => state = state.copyWith(currentDir: dir);
}

/// Read-only hierarchical archive browser for `.zip`, `.tar`, `.gz`, `.bz2`,
/// `.tar.gz`, `.tar.bz2`, etc.
class ArchivePreviewView extends ConsumerStatefulWidget {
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
  ConsumerState<ArchivePreviewView> createState() => _ArchivePreviewViewState();
}

class _ArchivePreviewViewState extends ConsumerState<ArchivePreviewView> {
  final _stateKey = Object();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(_archivePreviewProvider(_stateKey).notifier)
          .load(
            nativePath: widget.nativePath,
            fileName: widget.fileName,
            loader: widget.loader,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_archivePreviewProvider(_stateKey));
    if (st.loading) return const Center(child: SizedLoading.medium);
    final res = st.result;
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

    final notifier = ref.read(_archivePreviewProvider(_stateKey).notifier);
    final items = listArchiveDirectory(res.entries, st.currentDir);
    final segments = st.currentDir.isEmpty
        ? const <String>[]
        : st.currentDir.split('/');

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
                  onPressed: () => notifier.setCurrentDir(''),
                  child: const Text('/'),
                ),
                for (var i = 0; i < segments.length; i++) ...[
                  Icon(Icons.chevron_right, size: 16, color: cs.onSurfaceVariant),
                  TextButton(
                    onPressed: i == segments.length - 1
                        ? null
                        : () => notifier.setCurrentDir(
                            segments.take(i + 1).join('/'),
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
                          ? () => notifier.setCurrentDir(item.path)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
