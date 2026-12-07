import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/terminal/terminal_a11y.dart';
import 'package:xterm_plus/core.dart';

final class _TerminalTextState {
  const _TerminalTextState({this.lines = const [], this.letGo = 0});

  final List<String> lines;
  final int letGo;
}

final class _TerminalTextNotifier extends Notifier<_TerminalTextState> {
  _TerminalTextNotifier(this._terminal);

  final Terminal _terminal;

  /// One per buffer: a full-screen program draws on the alternate one, and
  /// leaving it brings the main one back as it was.
  final _transcripts = <Buffer, TerminalTranscript>{};
  Timer? _throttle;

  TerminalTranscript get _transcript {
    final buffer = _terminal.buffer;
    return _transcripts[buffer] ??= TerminalTranscript(buffer);
  }

  @override
  _TerminalTextState build() {
    _terminal.addListener(_onChange);
    ref.onDispose(() {
      _terminal.removeListener(_onChange);
      _throttle?.cancel();
      _throttle = null;
      for (final transcript in _transcripts.values) {
        transcript.dispose();
      }
      _transcripts.clear();
    });
    return _readCurrent();
  }

  /// At most a few times a second: output arrives in chunks far smaller than
  /// a line, and every one is a rebuild of the list.
  void _onChange() {
    _throttle ??= Timer(const Duration(milliseconds: 250), () {
      _throttle = null;
      if (!ref.mounted) return;
      state = _readCurrent();
    });
  }

  _TerminalTextState _readCurrent() {
    final transcript = _transcript..sync();
    return _TerminalTextState(
      lines: transcript.lines,
      letGo: transcript.letGo,
    );
  }
}

final _terminalTextProvider = NotifierProvider.autoDispose
    .family<_TerminalTextNotifier, _TerminalTextState, Terminal>(
      _TerminalTextNotifier.new,
    );

/// A terminal's output as plain text: one line per row, selectable, and in
/// the semantics tree, which the terminal's own canvas is not.
///
/// Follows the terminal while open, without scrolling: where the reader is
/// stays theirs.
final class TerminalTextPage extends ConsumerWidget {
  const TerminalTextPage({super.key, required this.args});

  final Terminal args;

  static const route = AppRouteArg<void, Terminal>(
    page: TerminalTextPage.new,
    path: '/ssh/text',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textState = ref.watch(_terminalTextProvider(args));
    final lines = textState.lines;
    final letGo = textState.letGo;
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.termTextView)),
      body: SelectionArea(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          itemCount: lines.length + (letGo > 0 ? 1 : 0),
          itemBuilder: (context, i) {
            if (letGo > 0) {
              if (i == 0) {
                return Text(
                  l10n.termTextLetGo(letGo),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                );
              }
              i--;
            }
            return Text(
              lines[i],
              style: const TextStyle(fontFamily: 'monospace'),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: FilledButton(
            onPressed: () => context.pop(),
            child: Text(libL10n.close),
          ),
        ),
      ),
    );
  }
}
