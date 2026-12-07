import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/view/page/file/preview/system_open.dart';

const _unset = Object();

typedef _LargeFileKey = ({Object token, bool initialHex});

final _largeFileProvider = NotifierProvider.autoDispose
    .family<_LargeFileNotifier, _LargeFileState, _LargeFileKey>(
      _LargeFileNotifier.new,
    );

final class _LargeFileState {
  const _LargeFileState({
    required this.hexMode,
    this.offset = 0,
    this.loading = true,
    this.searching = false,
    this.showSearch = false,
    this.leadingTrimmed = 0,
    this.trailingTrimmed = 0,
    this.searchScannedTo,
    this.bytes,
    this.lines = const [],
    this.error,
  });

  final bool hexMode;
  final int offset;
  final bool loading;
  final bool searching;
  final bool showSearch;
  final int leadingTrimmed;
  final int trailingTrimmed;
  final int? searchScannedTo;
  final Uint8List? bytes;
  final List<String> lines;
  final String? error;

  Uint8List get rawBytes => bytes ?? _emptyBytes;

  int get chunkSize => hexMode
      ? FilePreviewLimits.hexChunkBytes
      : FilePreviewLimits.textChunkBytes;

  _LargeFileState copyWith({
    bool? hexMode,
    int? offset,
    bool? loading,
    bool? searching,
    bool? showSearch,
    int? leadingTrimmed,
    int? trailingTrimmed,
    Object? searchScannedTo = _unset,
    Uint8List? bytes,
    List<String>? lines,
    Object? error = _unset,
  }) => _LargeFileState(
    hexMode: hexMode ?? this.hexMode,
    offset: offset ?? this.offset,
    loading: loading ?? this.loading,
    searching: searching ?? this.searching,
    showSearch: showSearch ?? this.showSearch,
    leadingTrimmed: leadingTrimmed ?? this.leadingTrimmed,
    trailingTrimmed: trailingTrimmed ?? this.trailingTrimmed,
    searchScannedTo: identical(searchScannedTo, _unset)
        ? this.searchScannedTo
        : searchScannedTo as int?,
    bytes: bytes ?? this.bytes,
    lines: lines ?? this.lines,
    error: identical(error, _unset) ? this.error : error as String?,
  );

  static final _emptyBytes = Uint8List(0);
}

final class _LargeFileNotifier extends Notifier<_LargeFileState> {
  _LargeFileNotifier(this.key);

  final _LargeFileKey key;

  var _requestSeq = 0;
  var _searchSeq = 0;
  String? _lastSearchQuery;
  int? _searchCursor;
  int? _searchOrigin;
  var _searchWrapped = false;

  @override
  _LargeFileState build() => _LargeFileState(hexMode: key.initialHex);

  void toggleSearch() {
    state = state.copyWith(showSearch: !state.showSearch);
  }

  Future<bool> toggleMode(ChunkedFileSource source) {
    state = state.copyWith(hexMode: !state.hexMode);
    return loadAt(source, state.offset);
  }

  Future<bool> loadAt(
    ChunkedFileSource source,
    int targetOffset, {
    bool invalidateSearch = true,
  }) async {
    final total = source.totalSize;
    final clamped = total <= 0 ? 0 : targetOffset.clamp(0, total - 1);
    final seq = ++_requestSeq;
    if (invalidateSearch) {
      _searchSeq++;
      _searchCursor = null;
      _searchOrigin = null;
      _searchWrapped = false;
    }
    state = state.copyWith(
      loading: true,
      error: null,
      searchScannedTo: invalidateSearch ? null : _unset,
    );
    try {
      final slice = await source.readSlice(clamped, state.chunkSize);
      if (!ref.mounted || seq != _requestSeq) return false;
      final List<String> lines;
      var leadingTrimmed = 0;
      var trailingTrimmed = 0;
      if (state.hexMode) {
        lines = formatHexDumpLines(slice, baseOffset: clamped);
      } else {
        final meta = decodeUtf8SliceWithMeta(
          slice,
          offset: clamped,
          totalSize: total,
        );
        leadingTrimmed = meta.leadingTrimmed;
        trailingTrimmed = meta.trailingTrimmed;
        lines = const LineSplitter().convert(meta.text);
      }
      state = state.copyWith(
        offset: clamped,
        bytes: slice,
        lines: lines,
        leadingTrimmed: leadingTrimmed,
        trailingTrimmed: trailingTrimmed,
        loading: false,
      );
      return true;
    } catch (e) {
      if (!ref.mounted || seq != _requestSeq) return false;
      state = state.copyWith(error: '$e', loading: false);
      return false;
    }
  }

  Future<bool> runSearch(ChunkedFileSource source, String query) async {
    if (query.isEmpty ||
        state.loading ||
        state.searching ||
        !source.supportsRandomAccess) {
      return false;
    }
    final total = source.totalSize;
    if (total <= 0) return false;

    final mySearchSeq = ++_searchSeq;
    final queryBytesLen = utf8.encode(query).length;
    state = state.copyWith(searching: true);
    var loadedMatch = false;
    try {
      // Fresh query starts at `offset` so matches at byte 0 are not skipped.
      if (_lastSearchQuery != query || _searchCursor == null) {
        _lastSearchQuery = query;
        _searchOrigin = state.offset;
        _searchWrapped = false;
        _searchCursor = state.offset;
      }

      var start = _searchCursor!;
      final origin = _searchOrigin ?? total;
      // When wrapped, allow reading slightly past `_searchOrigin` so matches
      // starting before `_searchOrigin` that cross it are still found, while
      // rejecting matches starting at or after `_searchOrigin`.
      var endBound = _searchWrapped
          ? (origin + queryBytesLen + 3).clamp(0, total)
          : total;
      var maxMatchStart = _searchWrapped ? origin : null;
      var res = await searchChunkedSourceBounded(
        source,
        query,
        startOffset: start,
        endOffset: endBound,
        maxMatchStart: maxMatchStart,
      );
      if (!ref.mounted || mySearchSeq != _searchSeq) return false;

      // When the first forward pass hits EOF and started past 0, wrap once to
      // scan matches starting in `[0, origin)`.
      if (res.matchOffset == null &&
          res.reachedEof &&
          !_searchWrapped &&
          origin > 0) {
        _searchWrapped = true;
        start = 0;
        endBound = (origin + queryBytesLen + 3).clamp(0, total);
        maxMatchStart = origin;
        res = await searchChunkedSourceBounded(
          source,
          query,
          startOffset: start,
          endOffset: endBound,
          maxMatchStart: maxMatchStart,
        );
        if (!ref.mounted || mySearchSeq != _searchSeq) return false;
      }

      if (res.matchOffset != null) {
        final match = res.matchOffset!;
        state = state.copyWith(searchScannedTo: null);
        _searchCursor = match + 1 < total ? match + 1 : 0;
        if (match + 1 >= total) _searchWrapped = true;
        loadedMatch = await loadAt(source, match, invalidateSearch: false);
      } else if (res.reachedLimit) {
        // Bounded scan paused before covering the whole file: advance cursor so
        // pressing Next/Enter resumes from `res.nextOffset` instead of falsely
        // claiming the query was not found.
        _searchCursor = res.nextOffset;
        state = state.copyWith(searchScannedTo: res.nextOffset);
        Toast.show('${res.nextOffset.bytes2Str} / ${total.bytes2Str}');
      } else {
        _searchCursor = null;
        _searchOrigin = null;
        _searchWrapped = false;
        state = state.copyWith(searchScannedTo: null);
        Toast.show(l10n.filePreviewNotFound);
      }
      return loadedMatch;
    } catch (e) {
      if (ref.mounted && mySearchSeq == _searchSeq) {
        Toast.error(libL10n.fail, body: '$e');
      }
      return false;
    } finally {
      if (ref.mounted && (mySearchSeq == _searchSeq || state.searching)) {
        state = state.copyWith(searching: false);
      }
    }
  }
}

/// Arguments for [LargeFileViewerPage].
final class LargeFileViewerArgs {
  const LargeFileViewerArgs({
    required this.title,
    required this.source,
    this.nativePath,
    this.mimeType,
    this.initialHex = false,
    this.onDownload,
  });

  final String title;
  final ChunkedFileSource source;

  /// Present when backed by a local file so "Open with System App" is offered.
  final String? nativePath;
  final String? mimeType;
  final bool initialHex;

  /// Optional download callback when inspecting a remote large file.
  final Future<void> Function()? onDownload;
}

/// Chunked read-only text & hex inspector that opens arbitrarily large local
/// or remote files (logs, dumps, binaries) without loading them fully into RAM.
class LargeFileViewerPage extends ConsumerStatefulWidget {
  const LargeFileViewerPage({super.key, required this.args});

  final LargeFileViewerArgs args;

  static const route = AppRouteArg<void, LargeFileViewerArgs>(
    page: LargeFileViewerPage.new,
    path: '/files/large_viewer',
  );

  @override
  ConsumerState<LargeFileViewerPage> createState() =>
      _LargeFileViewerPageState();
}

class _LargeFileViewerPageState extends ConsumerState<LargeFileViewerPage> {
  late final _LargeFileKey _stateKey = (
    token: Object(),
    initialHex: widget.args.initialHex,
  );
  final _scrollCtrl = ScrollController();
  final _hScrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();

  ChunkedFileSource get _source => widget.args.source;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) _loadAt(0);
    });
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _hScrollCtrl.dispose();
    _searchCtrl.dispose();
    unawaited(_source.close());
    super.dispose();
  }

  Future<void> _loadAt(
    int targetOffset, {
    bool scrollToEnd = false,
    bool invalidateSearch = true,
  }) async {
    final loaded = await ref
        .read(_largeFileProvider(_stateKey).notifier)
        .loadAt(_source, targetOffset, invalidateSearch: invalidateSearch);
    if (!loaded || !mounted) return;
    _scrollAfterLoad(scrollToEnd: scrollToEnd);
  }

  void _scrollAfterLoad({bool scrollToEnd = false}) {
    if (scrollToEnd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollCtrl.hasClients) return;
        _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
      });
    } else if (_scrollCtrl.hasClients) {
      _scrollCtrl.jumpTo(0);
    }
  }

  Future<void> _toggleMode() async {
    final loaded = await ref
        .read(_largeFileProvider(_stateKey).notifier)
        .toggleMode(_source);
    if (loaded && mounted) _scrollAfterLoad();
  }

  void _jumpHead() {
    if (!_source.supportsRandomAccess) return;
    _loadAt(0);
  }

  void _jumpTail() {
    if (!_source.supportsRandomAccess) return;
    final total = _source.totalSize;
    final chunkSize = ref.read(_largeFileProvider(_stateKey)).chunkSize;
    final tailOffset = total > chunkSize ? total - chunkSize : 0;
    _loadAt(tailOffset, scrollToEnd: true);
  }

  void _prevChunk() {
    final st = ref.read(_largeFileProvider(_stateKey));
    if (!_source.supportsRandomAccess || st.offset <= 0) return;
    // Align backward paging so any character whose continuation bytes were
    // trimmed at the start of the current page fits whole on the previous page.
    var prev = st.offset + st.leadingTrimmed - st.chunkSize;
    if (prev >= st.offset) prev = st.offset - st.chunkSize;
    _loadAt(prev < 0 ? 0 : prev);
  }

  void _nextChunk() {
    if (!_source.supportsRandomAccess) return;
    final st = ref.read(_largeFileProvider(_stateKey));
    // Start the next page before any incomplete trailing UTF-8 character so
    // the following page decodes and displays it whole.
    final len = st.rawBytes.length;
    final step = len - st.trailingTrimmed;
    final next = st.offset + (step > 0 ? step : len);
    if (next < _source.totalSize) {
      _loadAt(next);
    }
  }

  Future<void> _promptJump() async {
    final total = _source.totalSize;
    if (total <= 0) return;
    final st = ref.read(_largeFileProvider(_stateKey));
    final ctrl = TextEditingController(
      text: '${((st.offset / total) * 100).round()}%',
    );
    final raw = await context.showSheet<String>(
      title: l10n.filePreviewJumpOffset,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          autoFocus: true,
          hint: '0% - 100% / byte offset',
          onSubmitted: (v) => context.popSheet(v),
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.ok(onTap: () => context.popSheet(ctrl.text)),
      ],
    );
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final trimmed = raw.trim();
    final chunkSize = ref.read(_largeFileProvider(_stateKey)).chunkSize;
    int? target;
    var scrollToEnd = false;
    if (trimmed.endsWith('%')) {
      final pct = double.tryParse(trimmed.substring(0, trimmed.length - 1));
      if (pct != null) {
        final clampedPct = pct.clamp(0.0, 100.0);
        if (clampedPct >= 100.0) {
          target = total > chunkSize ? total - chunkSize : 0;
          scrollToEnd = true;
        } else {
          target = ((clampedPct / 100.0) * total).floor();
        }
      }
    } else if (trimmed.startsWith('0x') || trimmed.startsWith('0X')) {
      target = int.tryParse(trimmed.substring(2), radix: 16);
    } else {
      target = int.tryParse(trimmed);
    }
    if (target != null) {
      await _loadAt(target, scrollToEnd: scrollToEnd);
    }
  }

  Future<void> _runSearch() async {
    final loaded = await ref
        .read(_largeFileProvider(_stateKey).notifier)
        .runSearch(_source, _searchCtrl.text);
    if (loaded && mounted) _scrollAfterLoad();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_largeFileProvider(_stateKey));
    final cs = Theme.of(context).colorScheme;
    final total = _source.totalSize;
    final rawLen = st.rawBytes.length;
    final effectiveLen = rawLen > st.trailingTrimmed
        ? rawLen - st.trailingTrimmed
        : rawLen;
    final endByte = st.offset + effectiveLen;
    final rangeSubtitle = total == 0
        ? '0 B'
        : '${st.offset.bytes2Str}–${endByte.bytes2Str} / ${total.bytes2Str}';

    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: widget.args.title, down: rangeSubtitle),
        actions: [
          Btn.icon(
            icon: Icon(
              st.hexMode ? Icons.notes_outlined : Icons.data_object,
              size: 20,
            ),
            text: st.hexMode ? l10n.filePreviewText : l10n.filePreviewHex,
            onTap: _toggleMode,
          ),
          if (!st.hexMode && _source.supportsRandomAccess)
            Btn.icon(
              icon: const Icon(Icons.search, size: 20),
              text: libL10n.search,
              onTap: () =>
                  ref.read(_largeFileProvider(_stateKey).notifier).toggleSearch(),
            ),
          if (widget.args.onDownload != null)
            Btn.icon(
              icon: const Icon(Icons.download_outlined, size: 20),
              text: libL10n.download,
              onTap: () => widget.args.onDownload!(),
            ),
          if (widget.args.nativePath != null)
            Btn.icon(
              icon: const Icon(Icons.open_in_new, size: 20),
              text: l10n.filePreviewOpenExternal,
              onTap: () => openFileWithSystemApp(
                widget.args.nativePath!,
                title: widget.args.title,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (st.showSearch && !st.hexMode && _source.supportsRandomAccess)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Input(
                      controller: _searchCtrl,
                      hint: libL10n.search,
                      onSubmitted: (_) => _runSearch(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (st.searchScannedTo != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        '${st.searchScannedTo!.bytes2Str}/${total.bytes2Str}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  Btn.icon(
                    icon: st.searching
                        ? SizedLoading.small
                        : const Icon(Icons.arrow_forward, size: 20),
                    text: libL10n.next,
                    onTap: st.searching ? null : _runSearch,
                  ),
                ],
              ),
            ),
          if (widget.args.mimeType != null && st.hexMode)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Hairline.color(context),
                    width: Hairline.thickness,
                  ),
                ),
              ),
              child: Text(
                '${widget.args.mimeType} · ${total.bytes2Str}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          Expanded(child: _buildBody(context, st)),
          if (total > st.chunkSize) _buildPager(context, st, total, endByte),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, _LargeFileState st) {
    if (st.loading) return const Center(child: SizedLoading.medium);
    if (st.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            st.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    if (st.lines.isEmpty) {
      return Center(child: Text(libL10n.empty));
    }

    final list = ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      itemCount: st.lines.length,
      itemBuilder: (context, i) => Text(
        st.lines[i],
        softWrap: !st.hexMode,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: st.hexMode ? 12.5 : 13,
          height: 1.45,
        ),
      ),
    );

    if (st.hexMode) {
      return SelectionArea(
        child: Scrollbar(
          controller: _hScrollCtrl,
          child: SingleChildScrollView(
            controller: _hScrollCtrl,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: 720,
              child: Scrollbar(controller: _scrollCtrl, child: list),
            ),
          ),
        ),
      );
    }

    return SelectionArea(
      child: Scrollbar(controller: _scrollCtrl, child: list),
    );
  }

  Widget _buildPager(
    BuildContext context,
    _LargeFileState st,
    int total,
    int endByte,
  ) {
    final canPrev = st.offset > 0 && _source.supportsRandomAccess;
    final canNext = endByte < total && _source.supportsRandomAccess;
    final pct = total > 0 ? ((st.offset / total) * 100).round() : 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Hairline.color(context),
            width: Hairline.thickness,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: _source.supportsRandomAccess
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Btn.icon(
                    icon: const Icon(Icons.first_page, size: 20),
                    text: l10n.filePreviewHead,
                    onTap: canPrev ? _jumpHead : null,
                  ),
                  Btn.icon(
                    icon: const Icon(Icons.chevron_left, size: 20),
                    text: libL10n.previous,
                    onTap: canPrev ? _prevChunk : null,
                  ),
                  TextButton(
                    onPressed: _promptJump,
                    child: Text('$pct% · 0x${st.offset.toRadixString(16)}'),
                  ),
                  Btn.icon(
                    icon: const Icon(Icons.chevron_right, size: 20),
                    text: libL10n.next,
                    onTap: canNext ? _nextChunk : null,
                  ),
                  Btn.icon(
                    icon: const Icon(Icons.last_page, size: 20),
                    text: l10n.filePreviewTail,
                    onTap: canNext ? _jumpTail : null,
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l10n.filePreviewHead} · ${endByte.bytes2Str} / ${total.bytes2Str}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (widget.args.onDownload != null) ...[
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => widget.args.onDownload!(),
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: Text(libL10n.download),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
