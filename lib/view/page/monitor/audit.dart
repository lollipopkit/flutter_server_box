import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/view/page/monitor/common.dart';

const _unset = Object();

final class _MonitorAuditState {
  final String? kind;
  final String? result;
  final List<MonitorAuditEntry> entries;
  final int? next;
  final bool loading;
  final Object? error;

  const _MonitorAuditState({
    this.kind,
    this.result,
    this.entries = const [],
    this.next,
    this.loading = false,
    this.error,
  });

  _MonitorAuditState copyWith({
    Object? kind = _unset,
    Object? result = _unset,
    List<MonitorAuditEntry>? entries,
    Object? next = _unset,
    bool? loading,
    Object? error = _unset,
  }) => _MonitorAuditState(
    kind: identical(kind, _unset) ? this.kind : kind as String?,
    result: identical(result, _unset) ? this.result : result as String?,
    entries: entries ?? this.entries,
    next: identical(next, _unset) ? this.next : next as int?,
    loading: loading ?? this.loading,
    error: identical(error, _unset) ? this.error : error,
  );
}

final _monitorAuditProvider = NotifierProvider.autoDispose
    .family<_MonitorAuditNotifier, _MonitorAuditState, String>(
      _MonitorAuditNotifier.new,
    );

final class _MonitorAuditNotifier extends Notifier<_MonitorAuditState> {
  _MonitorAuditNotifier(this.spiId);
  final String spiId;

  /// Rises with every fresh read, so a page for an older filter is dropped.
  var _generation = 0;

  @override
  _MonitorAuditState build() {
    Future.microtask(reload);
    return const _MonitorAuditState(loading: true);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    _generation++;
    state = state.copyWith(entries: const [], next: null, error: null);
    await load();
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final generation = _generation;
    state = state.copyWith(loading: true);
    try {
      final page = await ref
          .read(monitorOverviewProvider(spiId).notifier)
          .audit(before: state.next, kind: state.kind, result: state.result);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(
        entries: [...state.entries, ...page.entries],
        next: page.next,
        loading: false,
      );
    } catch (e) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(error: e, loading: false);
    }
  }

  void filter({String? kind, String? result}) {
    state = state.copyWith(kind: kind, result: result);
    unawaited(reload());
  }
}

/// One agent's audit log, newest first: sign-ins, terminals, commands, file
/// writes, deployments and the rest, each with where it came from. Read a
/// page at a time, narrowed by the chips over it.
class MonitorAuditView extends ConsumerWidget {
  const MonitorAuditView({super.key, required this.spi, required this.bar});

  final Spi spi;
  final MonitorBar bar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched so the agent's client lives while this does without rebuilding on
    // every overview status poll.
    ref.watch(monitorOverviewProvider(spi.id).select((_) => null));
    final auditState = ref.watch(_monitorAuditProvider(spi.id));
    final notifier = ref.read(_monitorAuditProvider(spi.id).notifier);
    return Scaffold(
      appBar: bar([
        BarAction(
          icon: Icons.refresh,
          label: libL10n.refresh,
          loading: auditState.loading,
          onTap: () => unawaited(notifier.reload()),
        ),
      ]),
      body: MonitorList(
        onRefresh: notifier.reload,
        children: [
          UIs.height7,
          _Chips(
            label: libL10n.type,
            options: [
              (null, libL10n.all),
              for (final kind in MonitorAuditKind.all) (kind, auditKindLabel(kind)),
            ],
            selected: auditState.kind,
            onSelected: (kind) => notifier.filter(kind: kind, result: auditState.result),
          ),
          UIs.height7,
          _Chips(
            label: libL10n.result,
            options: [
              (null, libL10n.all),
              for (final result in const ['ok', 'denied', 'error']) (result, auditResultLabel(result)),
            ],
            selected: auditState.result,
            onSelected: (result) => notifier.filter(kind: auditState.kind, result: result),
          ),
          ..._buildEntries(context, auditState, notifier),
        ],
      ),
    );
  }

  List<Widget> _buildEntries(
    BuildContext context,
    _MonitorAuditState auditState,
    _MonitorAuditNotifier notifier,
  ) {
    if (auditState.entries.isEmpty) {
      if (auditState.loading) return const [SizedBox(height: 120, child: UIs.centerLoading)];
      if (auditState.error case final error?) {
        return [
          MonitorGroup(
            title: spi.name,
            children: [
              MonitorRow(
                leading: Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
                title: libL10n.fail,
                subtitle: '$error',
              ),
            ],
          ),
        ];
      }
      return [MonitorGroup(title: spi.name, empty: l10n.monitorAuditEmpty, children: const [])];
    }
    return [
      MonitorGroup(
        title: spi.name,
        children: [
          for (final (entry, times) in _collapseAuditRunsCached(auditState.entries))
            _AuditRow(key: ValueKey(entry.id), entry: entry, times: times),
        ],
      ),
      if (auditState.next != null)
        Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Center(
            child: auditState.loading
                ? UIs.smallLinearLoading
                : Btn.row(
                    mainAxisSize: MainAxisSize.min,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    icon: Icon(
                      Icons.expand_more,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    onTap: () => unawaited(notifier.load()),
                    text: l10n.monitorLoadMore,
                    textStyle: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
          ),
        ),
    ];
  }
}

/// One row of choices, scrolling sideways where it does not fit.
class _Chips extends StatelessWidget {
  const _Chips({required this.label, required this.options, required this.selected, required this.onSelected});

  final String label;
  final List<(String?, String)> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 56, child: Text(label, style: UIs.text12Grey)),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (value, text) in options) ...[
                  ChoiceChip(
                    label: Text(text),
                    selected: selected == value,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onSelected(value),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

final _collapsedAuditCache = Expando<List<(MonitorAuditEntry, int)>>();

List<(MonitorAuditEntry, int)> _collapseAuditRunsCached(
  List<MonitorAuditEntry> entries,
) {
  final cached = _collapsedAuditCache[entries];
  if (cached != null) return cached;
  return _collapsedAuditCache[entries] = List.unmodifiable(
    collapseAuditRuns(entries),
  );
}

/// [entries] with each run of rows saying the same thing — a client signing
/// in again and again, a poll — as its newest row and how many there were.
List<(MonitorAuditEntry, int)> collapseAuditRuns(List<MonitorAuditEntry> entries) {
  final out = <(MonitorAuditEntry, int)>[];
  for (final entry in entries) {
    if (out.lastOrNull case (final last, final times) when _sameEvent(last, entry)) {
      out[out.length - 1] = (last, times + 1);
    } else {
      out.add((entry, 1));
    }
  }
  return out;
}

bool _sameEvent(MonitorAuditEntry a, MonitorAuditEntry b) =>
    a.kind == b.kind &&
    a.action == b.action &&
    a.result == b.result &&
    a.subject == b.subject &&
    a.detail == b.detail &&
    a.remoteIp == b.remoteIp &&
    a.systemUser == b.systemUser;

/// [kind] (`login`, `exec`, …) in words; itself for one this app does not know.
String auditKindLabel(String kind) => switch (kind) {
  'login' => libL10n.login,
  'terminal' => libL10n.terminal,
  'exec' => l10n.monitorAuditExec,
  'fs' => libL10n.file,
  'machine' => l10n.monitorAuditMachine,
  'agent' => 'Agent',
  'stack' => l10n.webApps,
  'stream' => l10n.connection,
  'listen' => l10n.monitorAuditListen,
  'ticket' => l10n.monitorAuditTicket,
  'custom_cmd' => l10n.customCmd,
  'push' => l10n.monitorAuditPush,
  'admin' => l10n.monitorAuditAdmin,
  'backup' => libL10n.backup,
  'mcp' => 'MCP',
  _ => kind,
};

String auditResultLabel(String result) => switch (result) {
  'ok' => libL10n.success,
  'denied' => l10n.monitorAuditDenied,
  'error' => libL10n.error,
  _ => result,
};

class _AuditRow extends StatelessWidget {
  const _AuditRow({super.key, required this.entry, this.times = 1});

  final MonitorAuditEntry entry;

  /// How many rows in a row said this; [entry] is the newest.
  final int times;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (entry.result) {
      'ok' => (Icons.check_circle_outline, Colors.green),
      'denied' => (Icons.block, scheme.error),
      _ => (Icons.error_outline, Colors.orange),
    };
    return MonitorRow(
      leading: Tooltip(message: auditResultLabel(entry.result), child: Icon(icon, color: color, size: 20)),
      // A sign-in's action only repeats its result.
      title: entry.kind == 'login' ? auditKindLabel(entry.kind) : '${auditKindLabel(entry.kind)} · ${entry.action}',
      subtitle: [?entry.subject, ?entry.detail, ?entry.systemUser].join(' · '),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (entry.at case final at?)
            Tooltip(
              message: at.ymdhms(),
              child: MonitorRelativeTime(
                builder: (_) => Text(
                  times > 1 ? '×$times · ${at.toAgoStr()}' : at.toAgoStr(),
                  style: UIs.text11Grey,
                ),
              ),
            ),
          if (entry.remoteIp case final ip?) Text(ip, style: UIs.text11Grey),
        ],
      ),
    );
  }
}
