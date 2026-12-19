import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_trace_exporter.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/store/stores.dart';

final class _ConnectionStatsState {
  const _ConnectionStatsState({
    this.serverStats = const [],
    this.isLoading = true,
  });

  final List<ServerConnectionStats> serverStats;
  final bool isLoading;

  _ConnectionStatsState copyWith({
    List<ServerConnectionStats>? serverStats,
    bool? isLoading,
  }) => _ConnectionStatsState(
    serverStats: serverStats ?? this.serverStats,
    isLoading: isLoading ?? this.isLoading,
  );
}

final _connectionStatsProvider =
    NotifierProvider.autoDispose<_ConnectionStatsNotifier, _ConnectionStatsState>(
      _ConnectionStatsNotifier.new,
    );

final class _ConnectionStatsNotifier extends Notifier<_ConnectionStatsState> {
  @override
  _ConnectionStatsState build() {
    Future.microtask(load);
    return const _ConnectionStatsState();
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    state = state.copyWith(isLoading: true);
    await Future<void>.delayed(Duration.zero);
    if (!ref.mounted) return;
    final stats = Stores.connectionStats.getAllServerStats();
    if (!ref.mounted) return;
    state = _ConnectionStatsState(serverStats: stats, isLoading: false);
  }
}

class ConnectionStatsPage extends ConsumerWidget {
  const ConnectionStatsPage({super.key});

  static const route = AppRouteNoArg(
    page: ConnectionStatsPage.new,
    path: '/server/conn_stats',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(_connectionStatsProvider);
    return Scaffold(
      appBar: CustomAppBar(
        title: Text(l10n.connectionStats),
        actions: [
          Btn.icon(
            onTap: () => unawaited(
              ref.read(_connectionStatsProvider.notifier).load(),
            ),
            icon: const Icon(Icons.refresh),
            text: libL10n.refresh,
          ),
          Btn.icon(
            onTap: () => _showClearAllDialog(context, ref),
            icon: const Icon(Icons.clear_all, color: Colors.red),
            text: libL10n.clear,
          ),
        ],
      ),
      body: _buildBody(context, ref, s),
    );
  }
}

extension _Builds on ConnectionStatsPage {
  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    _ConnectionStatsState s,
  ) {
    if (s.isLoading) {
      return const Center(child: SizedLoading.large);
    }
    if (s.serverStats.isEmpty) {
      return Center(child: Text(l10n.noConnectionStatsData));
    }

    return ListView.builder(
      scrollCacheExtent: const ScrollCacheExtent.pixels(200),
      itemCount: s.serverStats.length,
      itemBuilder: (_, index) {
        final stats = s.serverStats[index];
        return RepaintBoundary(
          child: _buildServerStatsCard(context, ref, stats),
        );
      },
    );
  }

  Widget _buildServerStatsCard(
    BuildContext context,
    WidgetRef ref,
    ServerConnectionStats stats,
  ) {
    final successRate = stats.totalAttempts == 0
        ? libL10n.notAvailable
        : '${(stats.successRate * 100).toStringAsFixed(1)}%';
    final lastSuccessTime = stats.lastSuccessTime;
    final lastFailureTime = stats.lastFailureTime;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  stats.serverName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${libL10n.success}: $successRate',
                style: TextStyle(
                  fontSize: 16,
                  color: stats.successRate >= 0.8
                      ? Colors.green
                      : stats.successRate >= 0.5
                      ? Colors.orange
                      : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                libL10n.totalAttempts,
                stats.totalAttempts.toString(),
                Icons.all_inclusive,
              ),
              _buildStatItem(
                libL10n.success,
                stats.successCount.toString(),
                Icons.check_circle,
                Colors.green,
              ),
              _buildStatItem(
                libL10n.fail,
                stats.failureCount.toString(),
                Icons.error,
                Colors.red,
              ),
            ],
          ),
          if (lastSuccessTime != null || lastFailureTime != null) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            if (lastSuccessTime != null)
              _buildTimeItem(
                l10n.lastSuccess,
                lastSuccessTime,
                Icons.check_circle,
                Colors.green,
              ),
            if (lastFailureTime != null)
              _buildTimeItem(
                l10n.lastFailure,
                lastFailureTime,
                Icons.error,
                Colors.red,
              ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.recentConnections,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Btn.text(
                onTap: () => _showServerDetailsDialog(context, ref, stats),
                text: l10n.viewDetails,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...stats.recentConnections.take(3).map(_buildConnectionItem),
        ],
      ),
    ).cardx;
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon, [
    Color? color,
  ]) {
    return Column(
      children: [
        Icon(icon, size: 24, color: color ?? Colors.grey),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildTimeItem(
    String label,
    DateTime time,
    IconData icon,
    Color color,
  ) {
    final timeStr = time.simple();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          UIs.width7,
          Text(
            '$label: ',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          Text(timeStr, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildConnectionItem(ConnectionStat stat) {
    final timeStr = stat.timestamp.simple();
    final isSuccess = stat.result.isSuccess;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            isSuccess ? Icons.check_circle : Icons.error,
            size: 16,
            color: isSuccess ? Colors.green : Colors.red,
          ),
          UIs.width7,
          Text(timeStr, style: const TextStyle(fontSize: 12)),
          UIs.width7,
          Expanded(
            child: Text(
              isSuccess
                  ? '${libL10n.success} (${stat.durationMs}ms)'
                  : stat.result.displayName,
              style: TextStyle(
                fontSize: 12,
                color: isSuccess ? Colors.green : Colors.red,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

extension _Actions on ConnectionStatsPage {
  void _showServerDetailsDialog(
    BuildContext context,
    WidgetRef ref,
    ServerConnectionStats stats,
  ) {
    final redact = stats.recentConnections.any(
      (s) => !s.result.isSuccess && s.errorMessage.isNotEmpty,
    )
        ? DialTraceExporter.storedTextRedactor()
        : null;
    context.showSheet(
      title: '${stats.serverName} - ${l10n.connectionDetails}',
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: ListView.separated(
          itemCount: stats.recentConnections.length,
          separatorBuilder: (context, index) => const Divider(),
          itemBuilder: (context, index) {
            final stat = stats.recentConnections[index];
            final timeStr = stat.timestamp.simple();
            final isSuccess = stat.result.isSuccess;

            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                isSuccess ? Icons.check_circle : Icons.error,
                color: isSuccess ? Colors.green : Colors.red,
              ),
              title: Text(timeStr),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isSuccess
                        ? '${libL10n.success} (${stat.durationMs}ms)'
                        : '${libL10n.fail}: ${stat.result.displayName}',
                    style: TextStyle(
                      color: isSuccess ? Colors.green : Colors.red,
                    ),
                  ),
                  if (!isSuccess && stat.errorMessage.isNotEmpty)
                    Text(
                      redact?.call(stat.errorMessage) ?? stat.errorMessage,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        Btn.text(onTap: context.popSheet, text: libL10n.close),
        Btn.text(
          onTap: () {
            context.popSheet();
            _showClearServerStatsDialog(context, ref, stats);
          },
          text: l10n.clearThisServerStats,
          textStyle: const TextStyle(color: Colors.red),
        ),
      ],
    );
  }

  void _showClearAllDialog(BuildContext context, WidgetRef ref) {
    _showClearStatsDialog(
      context,
      ref,
      title: l10n.clearAllStatsTitle,
      content: l10n.clearAllStatsContent,
      onConfirm: Stores.connectionStats.clearAll,
    );
  }

  void _showClearServerStatsDialog(
    BuildContext context,
    WidgetRef ref,
    ServerConnectionStats stats,
  ) {
    _showClearStatsDialog(
      context,
      ref,
      title: l10n.clearServerStatsTitle(stats.serverName),
      content: l10n.clearServerStatsContent(stats.serverName),
      onConfirm: () => Stores.connectionStats.clearServerStats(stats.serverId),
    );
  }

  void _showClearStatsDialog(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String content,
    required VoidCallback onConfirm,
  }) {
    context.showSheet(
      title: title,
      child: Text(content),
      actions: [
        Btn.cancel(onTap: context.popSheet),
        CountDownBtn(
          onTap: () async {
            try {
              onConfirm();
              await ref.read(_connectionStatsProvider.notifier).load();
              if (context.mounted) {
                context.popSheet();
              }
            } catch (e, s) {
              if (!context.mounted) return;
              context.showErrSheet(e, s);
            }
          },
          text: libL10n.ok,
          afterColor: Colors.red,
        ),
      ],
    );
  }
}
