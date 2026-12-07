import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/file/chunked_file_reader.dart';
import 'package:server_box/data/file/file_preview.dart';
import 'package:server_box/view/page/file/preview/system_open.dart';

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
class LargeFileViewerPage extends StatefulWidget {
  const LargeFileViewerPage({super.key, required this.args});

  final LargeFileViewerArgs args;

  static const route = AppRouteArg<void, LargeFileViewerArgs>(
    page: LargeFileViewerPage.new,
    path: '/files/large_viewer',
  );

  @override
  State<LargeFileViewerPage> createState() => _LargeFileViewerPageState();
}

class _LargeFileViewerPageState extends State<LargeFileViewerPage> {
  final _scrollCtrl = ScrollController();
  final _hScrollCtrl = ScrollController();
  final _searchCtrl = TextEditingController();

  late bool _hexMode = widget.args.initialHex;
  var _offset = 0;
  var _loading = true;
  var _searching = false;
  var _showSearch = false;
  var _requestSeq = 0;
  var _searchSeq = 0;
  var _leadingTrimmed = 0;
  var _trailingTrimmed = 0;
  String? _lastSearchQuery;
  int? _searchCursor;
  int? _searchOrigin;
  var _searchWrapped = false;
  int? _searchScannedTo;

  Uint8List _bytes = Uint8List(0);
  List<String> _lines = const [];
  String? _error;

  ChunkedFileSource get _source => widget.args.source;
  int get _chunkSize => _hexMode
      ? FilePreviewLimits.hexChunkBytes
      : FilePreviewLimits.textChunkBytes;

  @override
  void initState() {
    super.initState();
    _loadAt(0);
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
    final total = _source.totalSize;
    final clamped = total <= 0 ? 0 : targetOffset.clamp(0, total - 1);
    final seq = ++_requestSeq;
    if (invalidateSearch) {
      _searchSeq++;
      _searchCursor = null;
      _searchOrigin = null;
      _searchWrapped = false;
      _searchScannedTo = null;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final slice = await _source.readSlice(clamped, _chunkSize);
      if (!mounted || seq != _requestSeq) return;
      final List<String> lines;
      var leadingTrimmed = 0;
      var trailingTrimmed = 0;
      if (_hexMode) {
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
      setState(() {
        _offset = clamped;
        _bytes = slice;
        _lines = lines;
        _leadingTrimmed = leadingTrimmed;
        _trailingTrimmed = trailingTrimmed;
        _loading = false;
      });
      if (scrollToEnd) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollCtrl.hasClients) return;
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
        });
      } else if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0);
      }
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _toggleMode() {
    setState(() => _hexMode = !_hexMode);
    _loadAt(_offset);
  }

  void _jumpHead() {
    if (!_source.supportsRandomAccess) return;
    _loadAt(0);
  }

  void _jumpTail() {
    if (!_source.supportsRandomAccess) return;
    final total = _source.totalSize;
    final tailOffset = total > _chunkSize ? total - _chunkSize : 0;
    _loadAt(tailOffset, scrollToEnd: true);
  }

  void _prevChunk() {
    if (!_source.supportsRandomAccess || _offset <= 0) return;
    // Align backward paging so any character whose continuation bytes were
    // trimmed at the start of the current page fits whole on the previous page.
    var prev = _offset + _leadingTrimmed - _chunkSize;
    if (prev >= _offset) prev = _offset - _chunkSize;
    _loadAt(prev < 0 ? 0 : prev);
  }

  void _nextChunk() {
    if (!_source.supportsRandomAccess) return;
    // Start the next page before any incomplete trailing UTF-8 character so
    // the following page decodes and displays it whole.
    final step = _bytes.length - _trailingTrimmed;
    final next = _offset + (step > 0 ? step : _bytes.length);
    if (next < _source.totalSize) {
      _loadAt(next);
    }
  }

  Future<void> _promptJump() async {
    final total = _source.totalSize;
    if (total <= 0) return;
    final ctrl = TextEditingController(
      text: '${((_offset / total) * 100).round()}%',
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
    int? target;
    var scrollToEnd = false;
    if (trimmed.endsWith('%')) {
      final pct = double.tryParse(trimmed.substring(0, trimmed.length - 1));
      if (pct != null) {
        final clampedPct = pct.clamp(0.0, 100.0);
        if (clampedPct >= 100.0) {
          target = total > _chunkSize ? total - _chunkSize : 0;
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
    final query = _searchCtrl.text;
    if (query.isEmpty || _loading || _searching || !_source.supportsRandomAccess) {
      return;
    }
    final total = _source.totalSize;
    if (total <= 0) return;

    final mySearchSeq = ++_searchSeq;
    final queryBytesLen = utf8.encode(query).length;
    setState(() => _searching = true);
    try {
      // Fresh query starts at `_offset` so matches at byte 0 are not skipped.
      if (_lastSearchQuery != query || _searchCursor == null) {
        _lastSearchQuery = query;
        _searchOrigin = _offset;
        _searchWrapped = false;
        _searchCursor = _offset;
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
        _source,
        query,
        startOffset: start,
        endOffset: endBound,
        maxMatchStart: maxMatchStart,
      );
      if (!mounted || mySearchSeq != _searchSeq) return;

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
          _source,
          query,
          startOffset: start,
          endOffset: endBound,
          maxMatchStart: maxMatchStart,
        );
        if (!mounted || mySearchSeq != _searchSeq) return;
      }

      if (res.matchOffset != null) {
        final match = res.matchOffset!;
        _searchScannedTo = null;
        _searchCursor = match + 1 < total ? match + 1 : 0;
        if (match + 1 >= total) _searchWrapped = true;
        await _loadAt(match, invalidateSearch: false);
      } else if (res.reachedLimit) {
        // Bounded scan paused before covering the whole file: advance cursor so
        // pressing Next/Enter resumes from `res.nextOffset` instead of falsely
        // claiming the query was not found.
        _searchCursor = res.nextOffset;
        setState(() => _searchScannedTo = res.nextOffset);
        Toast.show('${res.nextOffset.bytes2Str} / ${total.bytes2Str}');
      } else {
        _searchCursor = null;
        _searchOrigin = null;
        _searchWrapped = false;
        setState(() => _searchScannedTo = null);
        Toast.show(l10n.filePreviewNotFound);
      }
    } catch (e) {
      if (mounted && mySearchSeq == _searchSeq) {
        Toast.error(libL10n.fail, body: '$e');
      }
    } finally {
      if (mounted && mySearchSeq == _searchSeq) {
        setState(() => _searching = false);
      } else if (mounted && _searching) {
        setState(() => _searching = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = _source.totalSize;
    final effectiveLen =
        _bytes.length > _trailingTrimmed ? _bytes.length - _trailingTrimmed : _bytes.length;
    final endByte = _offset + effectiveLen;
    final rangeSubtitle = total == 0
        ? '0 B'
        : '${_offset.bytes2Str}–${endByte.bytes2Str} / ${total.bytes2Str}';

    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: widget.args.title, down: rangeSubtitle),
        actions: [
          Btn.icon(
            icon: Icon(
              _hexMode ? Icons.notes_outlined : Icons.data_object,
              size: 20,
            ),
            text: _hexMode ? l10n.filePreviewText : l10n.filePreviewHex,
            onTap: _toggleMode,
          ),
          if (!_hexMode && _source.supportsRandomAccess)
            Btn.icon(
              icon: const Icon(Icons.search, size: 20),
              text: libL10n.search,
              onTap: () => setState(() => _showSearch = !_showSearch),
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
          if (_showSearch && !_hexMode && _source.supportsRandomAccess)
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
                  if (_searchScannedTo != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text(
                        '${_searchScannedTo!.bytes2Str}/${total.bytes2Str}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  Btn.icon(
                    icon: _searching
                        ? SizedLoading.small
                        : const Icon(Icons.arrow_forward, size: 20),
                    text: libL10n.next,
                    onTap: _searching ? null : _runSearch,
                  ),
                ],
              ),
            ),
          if (widget.args.mimeType != null && _hexMode)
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
          Expanded(child: _buildBody(context)),
          if (total > _chunkSize) _buildPager(context, total, endByte),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const Center(child: SizedLoading.medium);
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    if (_lines.isEmpty) {
      return Center(child: Text(libL10n.empty));
    }

    final list = ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      itemCount: _lines.length,
      itemBuilder: (context, i) => Text(
        _lines[i],
        softWrap: !_hexMode,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: _hexMode ? 12.5 : 13,
          height: 1.45,
        ),
      ),
    );

    if (_hexMode) {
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

  Widget _buildPager(BuildContext context, int total, int endByte) {
    final canPrev = _offset > 0 && _source.supportsRandomAccess;
    final canNext = endByte < total && _source.supportsRandomAccess;
    final pct = total > 0 ? ((_offset / total) * 100).round() : 0;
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
                    child: Text('$pct% · 0x${_offset.toRadixString(16)}'),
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
