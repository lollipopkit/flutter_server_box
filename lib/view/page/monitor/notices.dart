import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/monitor_overview.dart';
import 'package:server_box/view/page/monitor/common.dart';
import 'package:server_box/view/page/monitor/notice_text.dart';

/// The agents' notifications, a group per server, newest first: a rule that
/// started firing, an app that went down or has an update, a disk or array in
/// trouble. Read state is the agent's, shared with the panel.
class MonitorNoticesView extends ConsumerWidget {
  const MonitorNoticesView({super.key, required this.servers, required this.bar});

  final List<Spi> servers;
  final MonitorBar bar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    // Watch only the narrow summary needed for page-level empty/loading/action
    // state so unrelated overview status polls do not rebuild every server's
    // notices group.
    final summaries = <({Spi spi, bool hasUnread, bool hasBody, bool loading})>[
      for (final spi in servers)
        if (ref.watch(
          monitorOverviewProvider(spi.id).select(
            (s) => (
              offers: s.offers(MonitorFeature.desk),
              hasUnread: (s.notices?.unread ?? 0) > 0,
              hasBody: s.notices?.notices.isNotEmpty ?? s.error != null,
              loading: s.notices == null && s.error == null,
            ),
          ),
        )
            case final summary when summary.offers)
          (
            spi: spi,
            hasUnread: summary.hasUnread,
            hasBody: summary.hasBody,
            loading: summary.loading,
          ),
    ];
    final unread = summaries.any((g) => g.hasUnread);

    Future<void> refresh() => Future.wait([
      for (final g in summaries)
        ref.read(monitorOverviewProvider(g.spi.id).notifier).refresh(),
    ]);

    final Widget body;
    if (summaries.isEmpty) {
      body = EmptyPane(icon: Icons.notifications_none, label: l10n.monitorNotOffered);
    } else if (summaries.every((g) => g.loading)) {
      body = UIs.centerLoading;
    } else if (summaries.every((g) => !g.hasBody)) {
      body = EmptyPane(icon: Icons.notifications_none, label: l10n.monitorNoticesEmpty);
    } else {
      body = MonitorList(
        onRefresh: refresh,
        children: [
          for (final g in summaries)
            if (g.hasBody)
              _ServerNoticesGroup(
                key: ValueKey(g.spi.id),
                spi: g.spi,
                locale: locale,
                onMarkRead: (ids) => _markRead(ref, g.spi.id, ids: ids),
              ),
        ],
      );
    }

    return Scaffold(
      appBar: bar([
        BarAction(
          icon: Icons.done_all,
          label: l10n.monitorMarkAllRead,
          onTap: unread
              ? () {
                  for (final g in summaries) {
                    if (g.hasUnread) unawaited(_markRead(ref, g.spi.id, all: true));
                  }
                }
              : null,
        ),
        BarAction(icon: Icons.refresh, label: libL10n.refresh, onTap: () => unawaited(refresh())),
      ]),
      body: body,
    );
  }

  Future<void> _markRead(WidgetRef ref, String serverId, {List<int> ids = const [], bool all = false}) async {
    try {
      await ref.read(monitorOverviewProvider(serverId).notifier).markRead(ids: ids, all: all);
    } catch (e) {
      Toast.show(libL10n.fail, body: '$e');
    }
  }
}

class _ServerNoticesGroup extends ConsumerWidget {
  const _ServerNoticesGroup({
    super.key,
    required this.spi,
    required this.locale,
    required this.onMarkRead,
  });

  final Spi spi;
  final String locale;
  final void Function(List<int> ids) onMarkRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (notices, error) = ref.watch(
      monitorOverviewProvider(spi.id).select((s) => (s.notices, s.error)),
    );
    if (!(notices?.notices.isNotEmpty ?? error != null)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return MonitorGroup(
      title: spi.name,
      right: switch (notices?.unread) {
        final n? when n > 0 => l10n.monitorUnread(n),
        _ => null,
      },
      children: [
        if (notices == null)
          MonitorRow(
            leading: Icon(Icons.error_outline, color: scheme.error),
            title: libL10n.fail,
            subtitle: error,
          )
        else
          for (final notice in notices.notices)
            _NoticeRow(
              key: ValueKey('${spi.id}/${notice.id}'),
              notice: notice,
              locale: locale,
              onRead: () => onMarkRead([notice.id]),
            ),
      ],
    );
  }
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({super.key, required this.notice, required this.locale, required this.onRead});

  final MonitorNotice notice;
  final String locale;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (subject, body) = noticeText(notice, locale);
    final (icon, color) = switch (notice.level) {
      'error' => (Icons.error_outline, scheme.error),
      'warning' => (Icons.warning_amber_rounded, Colors.orange),
      _ => (Icons.info_outline, scheme.primary),
    };
    return MonitorRow(
      leading: Icon(icon, color: color, size: 21),
      title: subject,
      subtitle: body,
      bold: !notice.read,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (notice.createdAt case final at?) Text(at.toAgoStr(), style: UIs.text11Grey),
          if (!notice.read) ...[const SizedBox(height: 5), MonitorDot(scheme.primary, size: 8)],
        ],
      ),
      onTap: notice.read ? null : onRead,
    );
  }
}
