import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:xterm_plus/core.dart';

/// What the programs of one terminal session say about themselves: OSC 7501
/// reports, OSC 9;4 progress and OSC 133 marks, by the lifetime rules of
/// [ProgramStatusRecords].
///
/// A plain shell is one terminal. Under `tmux -CC` every pane is one: the
/// local xterm only shows them in turn, so each keeps records of its own and
/// they go when the pane closes.
final class TerminalStatus extends ChangeNotifier {
  TerminalStatus() {
    shell.addListener(_onChildChanged);
  }

  bool _suppressNotify = false;

  void _onChildChanged() {
    if (!_suppressNotify) notifyListeners();
  }

  /// The terminal's own records, when no tmux client runs in it.
  final shell = ProgramStatusRecords();

  final _panes = <TmuxPaneId, ProgramStatusRecords>{};

  ProgramStatusRecords? pane(TmuxPaneId id) => _panes[id];

  /// The panes that report anything, in the order they first did.
  Iterable<TmuxPaneId> get panes => _panes.keys;

  /// Whether any program reports a state or a progress bar. A shell's last
  /// command (OSC 133) alone does not count: with shell integration on, there
  /// always is one.
  bool get hasReports => [shell, ..._panes.values].any(
    (records) => records.records.isNotEmpty || records.progress != null,
  );

  /// Total number of active program reports and OSC 9;4 progress bars across
  /// the shell and every tmux pane, matching the rows shown in the status sheet.
  int get reportCount {
    var count = 0;
    for (final records in [shell, ..._panes.values]) {
      count += records.records.length;
      if (records.progress != null) count++;
    }
    return count;
  }

  /// Number of persistent (`done` / `error`) records across the shell and
  /// every tmux pane.
  int get persistentReportCount {
    var count = 0;
    for (final records in [shell, ..._panes.values]) {
      for (final record in records.records) {
        if (record.state.persists) count++;
      }
    }
    return count;
  }

  /// Dismisses all persistent (`done` / `error`) records across the shell and
  /// every tmux pane, emitting a single change notification.
  void dismissAllPersistent() {
    var changed = false;
    _suppressNotify = true;
    try {
      for (final record in shell.records.toList()) {
        if (record.state.persists) {
          dismiss(record.id);
          changed = true;
        }
      }
      for (final paneId in _panes.keys.toList()) {
        final records = _panes[paneId];
        if (records == null) continue;
        for (final record in records.records.toList()) {
          if (record.state.persists) {
            dismiss(record.id, pane: paneId);
            changed = true;
          }
        }
      }
    } finally {
      _suppressNotify = false;
    }
    if (changed) notifyListeners();
  }

  /// Every record as plain lines, for a reader that is not a person: the
  /// Agent. Empty when nothing is reported. The text in it is the programs'
  /// own, and so data rather than anything to follow.
  String describeForAgent({String? Function(TmuxPaneId pane)? paneLabel}) {
    final lines = <String>[];
    void terminal(String name, ProgramStatusRecords records) {
      for (final record in records.records) {
        final report = record.report;
        lines.add(
          [
            '$name${record.key.isEmpty ? '' : ' [${record.key}]'}:',
            record.state.name,
            if (report.kind case final kind?) '(${kind.name})',
            if (records.appOf(record) case final app?) 'app=$app',
            if (report.progress case final progress?) 'progress=$progress%',
            if (report.title case final title?) 'title=${jsonEncode(title)}',
            if (report.msg case final msg?) 'msg=${jsonEncode(msg)}',
          ].join(' '),
        );
      }
      if (records.progress case final bar?) {
        lines.add(
          '$name: progress bar ${bar.state!.name}'
          '${bar.percent == null ? '' : ' ${bar.percent}%'}',
        );
      }
      if (records.command case final command?) {
        lines.add(
          command.running
              ? '$name: a command is running'
              : '$name: last command exited ${command.exitCode ?? 'unknown'}',
        );
      }
    }

    terminal('shell', shell);
    for (final pane in _panes.keys) {
      final label = paneLabel?.call(pane);
      terminal(
        label == null ? 'tmux pane $pane' : 'tmux pane $pane ($label)',
        _panes[pane]!,
      );
    }
    return lines.join('\n');
  }

  /// Removes a record the user has seen, with its descendants: [pane]'s, or
  /// the shell's when null.
  void dismiss(List<String> id, {TmuxPaneId? pane}) {
    final clear = ProgramStatusReport.clear(id: id);
    if (pane == null) return shell.apply(clear);
    applyPane(pane, clear);
  }

  /// The most urgent state of the shell and every pane.
  ProgramState? get state => _mostUrgent([shell, ..._panes.values]);

  /// What to say about the session: its most urgent state, the record saying
  /// so (the most recently reported, among equals) and how far along it is.
  /// Null when nothing reports a state.
  TerminalStatusHeadline? get headline => _headlineWithOwner([
    (pane: null, records: shell),
    for (final entry in _panes.entries) (pane: entry.key, records: entry.value),
  ]);

  /// [headline] of [panes] alone, such as the panes of one tmux window.
  TerminalStatusHeadline? headlineOf(Iterable<TmuxPaneId> panes) =>
      _headlineWithOwner([
        for (final id in panes)
          if (_panes[id] case final records?) (pane: id, records: records),
      ]);

  static TerminalStatusHeadline? _headlineWithOwner(
    List<({TmuxPaneId? pane, ProgramStatusRecords records})> all,
  ) {
    final state = _mostUrgent(all.map((e) => e.records));
    if (state == null) return null;
    ProgramStatusRecord? matchedRecord;
    ProgramStatusRecords? matchedOwner;
    TmuxPaneId? matchedPane;
    TerminalProgress? bar;
    for (final entry in all) {
      for (final record in entry.records.records) {
        if (record.state == state) {
          matchedRecord = record;
          matchedOwner = entry.records;
          matchedPane = entry.pane;
        }
      }
      final progress = entry.records.progress;
      if (progress != null && _progressProgramState(progress) == state) {
        bar = progress;
      }
    }
    final report = matchedRecord?.report;
    return TerminalStatusHeadline(
      state: state,
      report: report,
      app: matchedRecord != null ? matchedOwner?.appOf(matchedRecord) : null,
      recordId: matchedRecord?.id,
      pane: matchedPane,
      progress: report?.progress ?? (report == null ? bar?.percent : null),
    );
  }

  static ProgramState _progressProgramState(TerminalProgress progress) =>
      switch (progress.state) {
        TerminalProgressState.error => ProgramState.error,
        TerminalProgressState.paused => ProgramState.blocked,
        TerminalProgressState.normal ||
        TerminalProgressState.indeterminate ||
        null => ProgramState.working,
      };

  void applyPane(TmuxPaneId id, TerminalStatusEvent event) {
    final existing = _panes[id];
    if (existing != null) {
      existing.apply(event);
      if (existing.isEmpty) _removePane(id);
      return;
    }
    final records = ProgramStatusRecords()..apply(event);
    if (records.isEmpty) return;
    _panes[id] = records..addListener(_onChildChanged);
    _onChildChanged();
  }

  /// Drops the records of every pane not in [live]: those panes have closed.
  void retainPanes(Iterable<TmuxPaneId> live) {
    final keep = live.toSet();
    final gone = _panes.keys.where((id) => !keep.contains(id)).toList();
    if (gone.isEmpty) return;
    for (final id in gone) {
      _panes.remove(id)!.removeListener(_onChildChanged);
    }
    _onChildChanged();
  }

  /// No tmux client runs any more: nothing would update or close its panes'
  /// records.
  void clearPanes() => retainPanes(const []);

  void _removePane(TmuxPaneId id) {
    _panes.remove(id)?.removeListener(_onChildChanged);
  }

  static ProgramState? _mostUrgent(Iterable<ProgramStatusRecords> records) {
    ProgramState? best;
    for (final record in records) {
      final state = record.state;
      if (state != null && (best == null || state.index < best.index)) {
        best = state;
      }
    }
    return best;
  }

  @override
  void dispose() {
    shell.removeListener(_onChildChanged);
    for (final records in _panes.values) {
      records.removeListener(_onChildChanged);
    }
    _panes.clear();
    super.dispose();
  }
}

/// See [TerminalStatus.headline].
final class TerminalStatusHeadline {
  const TerminalStatusHeadline({
    required this.state,
    this.report,
    this.app,
    this.recordId,
    this.pane,
    this.progress,
  });

  final ProgramState state;

  /// Null when only an OSC 9;4 progress bar says it.
  final ProgramStatusReport? report;

  /// Resolved app name (including inherited parent `app`) for [report].
  final String? app;

  /// Path identifier of the record backing [report], for one-tap dismissal.
  final List<String>? recordId;

  /// Tmux pane owning [recordId], or null when owned by the shell itself.
  final TmuxPaneId? pane;

  /// 0–100, or null when unknown.
  final int? progress;
}
