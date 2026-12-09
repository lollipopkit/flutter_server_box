import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/view/page/monitor/common.dart';

const _unset = Object();

final class _MonitorLiveState {
  final MonitorLive? live;
  final Object? error;
  final bool loading;

  const _MonitorLiveState({this.live, this.error, this.loading = false});

  _MonitorLiveState copyWith({
    Object? live = _unset,
    Object? error = _unset,
    bool? loading,
  }) => _MonitorLiveState(
    live: identical(live, _unset) ? this.live : live as MonitorLive?,
    error: identical(error, _unset) ? this.error : error,
    loading: loading ?? this.loading,
  );
}

final _monitorLiveProvider = NotifierProvider.autoDispose
    .family<_MonitorLiveNotifier, _MonitorLiveState, String>(
      _MonitorLiveNotifier.new,
    );

final class _MonitorLiveNotifier extends Notifier<_MonitorLiveState> {
  _MonitorLiveNotifier(this.spiId);
  final String spiId;

  @override
  _MonitorLiveState build() {
    Future.microtask(load);
    return const _MonitorLiveState(loading: true);
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    state = state.copyWith(loading: true);
    try {
      final live = await ref.read(monitorOverviewProvider(spiId).notifier).live();
      if (!ref.mounted) return;
      state = state.copyWith(live: live, error: null, loading: false);
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(error: e, loading: false);
    }
  }
}

/// What is signed in to one agent and open on it: terminal sessions,
/// connections and ports relayed through it, the watches' and widgets'
/// tokens, and the devices that signed in with the password. Each can be
/// ended, revoked or forgotten here.
class MonitorLiveView extends ConsumerWidget {
  const MonitorLiveView({super.key, required this.spi, required this.bar});

  final Spi spi;
  final MonitorBar bar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched so the agent's client lives while this does without rebuilding on
    // every overview status poll.
    ref.watch(monitorOverviewProvider(spi.id).select((_) => null));
    final liveState = ref.watch(_monitorLiveProvider(spi.id));
    final notifier = ref.read(_monitorLiveProvider(spi.id).notifier);
    return Scaffold(
      appBar: bar([
        BarAction(
          icon: Icons.refresh,
          label: libL10n.refresh,
          loading: liveState.loading,
          onTap: () => unawaited(notifier.load()),
        ),
      ]),
      body: _buildBody(context, ref, liveState, notifier),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    _MonitorLiveState liveState,
    _MonitorLiveNotifier notifier,
  ) {
    final live = liveState.live;
    if (live == null) {
      if (liveState.error case final error?) {
        return EmptyPane(icon: Icons.error_outline, label: '${libL10n.fail}: $error');
      }
      return UIs.centerLoading;
    }
    MonitorOverviewNotifier agent() => ref.read(monitorOverviewProvider(spi.id).notifier);
    String ago(DateTime? at) => at?.toAgoStr() ?? '';
    String line(Iterable<String?> parts) => parts.whereType<String>().where((p) => p.isNotEmpty).join(' · ');
    Widget? liveSubtitle(List<String?> staticParts, DateTime? at) {
      if (at == null) {
        final text = line(staticParts);
        return text.isEmpty
            ? null
            : Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: UIs.text12Grey);
      }
      return MonitorRelativeTime(
        builder: (_) {
          final text = line([...staticParts, ago(at)]);
          return Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: UIs.text12Grey);
        },
      );
    }
    return MonitorList(
      onRefresh: notifier.load,
      children: [
        MonitorGroup(
          title: l10n.monitorLiveSessions,
          right: '${live.sessions.length}',
          empty: l10n.monitorLiveNoSessions,
          children: [
            for (final s in live.sessions)
              MonitorRow(
                key: ValueKey('session/${s.id}'),
                leading: Icon(Icons.terminal, size: 20, color: s.attached ? Colors.green : UIs.textGrey.color),
                title: s.what,
                subtitleWidget: liveSubtitle(
                  [
                    s.attached ? l10n.monitorLiveAttached : l10n.monitorLiveDetached,
                    s.user,
                    s.remoteIp,
                  ],
                  s.openedAt,
                ),
                trailing: MonitorRowAction(
                  icon: Icons.close,
                  tooltip: l10n.monitorLiveEnd,
                  onPressed: () => unawaited(
                    _act(context, ref, l10n.monitorLiveEndSessionConfirm(s.what), () => agent().endSession(s.id)),
                  ),
                ),
              ),
          ],
        ),
        MonitorGroup(
          title: l10n.monitorLiveConnections,
          right: '${live.connections.length}',
          empty: l10n.monitorLiveNoConnections,
          children: [
            for (final c in live.connections)
              MonitorRow(
                key: ValueKey('connection/${c.id}'),
                leading: Icon(_connectionIcon(c.kind), size: 20),
                title: c.target,
                subtitleWidget: liveSubtitle([_connectionLabel(c.kind), c.remoteIp], c.openedAt),
                trailing: MonitorRowAction(
                  icon: Icons.close,
                  tooltip: l10n.monitorLiveEnd,
                  onPressed: () => unawaited(
                    _act(context, ref, l10n.monitorLiveEndConnectionConfirm(c.target), () => agent().endConnection(c.id)),
                  ),
                ),
              ),
          ],
        ),
        MonitorGroup(
          title: l10n.monitorLiveWatchTokens,
          right: '${live.watchTokens.length}',
          empty: l10n.monitorLiveNoTokens,
          children: [
            for (final t in live.watchTokens)
              MonitorRow(
                key: ValueKey('watch/${t.clientId}'),
                leading: Icon(t.clientId.startsWith('widget') ? Icons.widgets_outlined : Icons.watch_outlined, size: 20),
                title: t.clientId,
                subtitle: line([if (t.expiresAt case final at?) l10n.monitorLiveExpires(at.ymd())]),
                trailing: MonitorRowAction(
                  icon: Icons.link_off,
                  tooltip: l10n.monitorLiveRevoke,
                  onPressed: () => unawaited(
                    _act(
                      context,
                      ref,
                      l10n.monitorLiveRevokeConfirm(t.clientId),
                      () => agent().revokeWatchToken(t.clientId),
                    ),
                  ),
                ),
              ),
          ],
        ),
        MonitorGroup(
          title: l10n.monitorLiveDevices,
          right: '${live.devices.length}',
          empty: l10n.monitorLiveNoDevices,
          footer: l10n.monitorLiveDevicesTip,
          children: [
            for (final d in live.devices)
              MonitorRow(
                key: ValueKey('device/${d.id}'),
                leading: Icon(_deviceIcon(d.label), size: 20),
                title: d.label.isEmpty ? libL10n.unknown : d.label,
                subtitleWidget: liveSubtitle([d.lastIp], d.lastUsed),
                trailing: MonitorRowAction(
                  icon: Icons.delete_outline,
                  tooltip: l10n.monitorLiveForget,
                  onPressed: () => unawaited(
                    _act(
                      context,
                      ref,
                      l10n.monitorLiveForgetConfirm(d.label.isEmpty ? libL10n.unknown : d.label),
                      () => agent().forgetDevice(d.id),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    String confirm,
    Future<void> Function() run,
  ) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(confirm),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    try {
      await run();
    } on MonitorHttpErr catch (e) {
      // Gone already is what was asked for: the list says so once re-read.
      if (e.type != MonitorHttpErrType.notFound) Toast.show(libL10n.fail, body: '$e');
    } catch (e) {
      Toast.show(libL10n.fail, body: '$e');
    }
    if (!context.mounted) return;
    await ref.read(_monitorLiveProvider(spi.id).notifier).load();
  }

  /// A device by what it called itself: a phone, a computer, a browser.
  static IconData _deviceIcon(String label) {
    final l = label.toLowerCase();
    if (l.contains('ios') || l.contains('android') || l.contains('iphone')) return Icons.smartphone;
    if (l.contains('mozilla') || l.contains('chrome') || l.contains('safari')) return Icons.language;
    return Icons.computer;
  }

  static IconData _connectionIcon(String kind) => switch (kind) {
    'listen' => Icons.input,
    'virt_console' => Icons.view_in_ar_outlined,
    'rdp' => Icons.desktop_windows_outlined,
    _ => Icons.swap_horiz,
  };

  static String _connectionLabel(String kind) => switch (kind) {
    'stream' => l10n.monitorLiveStream,
    'accepted' => l10n.monitorLiveAccepted,
    'listen' => l10n.monitorAuditListen,
    'virt_console' => l10n.monitorLiveConsole,
    'rdp' => l10n.remoteDesktop,
    _ => kind,
  };
}
