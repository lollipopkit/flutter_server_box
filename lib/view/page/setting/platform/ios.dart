import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plain_notification_token/plain_notification_token.dart';
import 'package:server_box/core/chan.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/watch_sync.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/widget/server_picker.dart';

/// Builds the iOS platform settings groups. Shared by [IosSettingsPage] and
/// global settings search in [AppSettingsPage].
List<SettingsGroup> buildIosSettingsGroups() {
  return [
    SettingsGroup(libL10n.system, [
      SettingsRow(
        l10n.pushToken,
        () => const _PushTokenTile(),
        keywords: 'apns push notification token',
      ),
      SettingsRow(
        l10n.liveActivity,
        () => const _LiveActivityTile(),
        keywords: '${l10n.liveActivityTip} dynamic island lock screen',
      ),
      SettingsRow(
        l10n.autoUpdateHomeWidget,
        () => const _AutoUpdateHomeWidgetTile(),
        keywords: '${l10n.whenOpenApp} widget home',
      ),
    ]),
    SettingsGroup('Apple Watch', [
      SettingsRow(
        l10n.appleWatchApp,
        () => const _WatchAppTile(),
        keywords: '${l10n.watchServers} watch apple watch',
      ),
    ]),
  ];
}

class IosSettingsPage extends StatelessWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  final bool embedded;

  const IosSettingsPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: IosSettingsPage.new,
    path: '/settings/ios',
  );

  @override
  Widget build(BuildContext context) {
    final groups = buildIosSettingsGroups();
    final body = PageColumns(
      padding: kSettingsGridPadding,
      spacing: kSettingsGridSpacing,
      bottomInset: MediaQuery.paddingOf(context).bottom,
      children: [for (final group in groups) SettingsGroupView(group)],
    );
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: const Text('iOS')),
      body: body,
    );
  }
}

class _PushTokenTile extends StatefulWidget {
  const _PushTokenTile();

  @override
  State<_PushTokenTile> createState() => _PushTokenTileState();
}

class _PushTokenTileState extends State<_PushTokenTile> {
  final _pushToken = ValueNotifier<String?>(null);
  late final _pushTokenFuture = _requestPushToken();

  @override
  void dispose() {
    _pushToken.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.notifications_outlined),
      title: Text(l10n.pushToken),
      trailing: IconButton(
        tooltip: libL10n.copy,
        icon: const Icon(Icons.copy),
        alignment: Alignment.centerRight,
        padding: EdgeInsets.zero,
        onPressed: () {
          final val = _pushToken.value;
          if (val != null) {
            Pfs.copy(val);
            Toast.success(libL10n.success);
          } else {
            Toast.error(libL10n.fail);
          }
        },
      ),
      subtitle: FutureWidget<String?>(
        future: _pushTokenFuture,
        loading: const Text('...'),
        error: (error, trace) => Text('${libL10n.error}: $error'),
        success: (text) {
          _pushToken.value = text;
          return Text(
            text ?? 'null',
            style: UIs.textGrey,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          );
        },
      ),
    );
  }
}

class _LiveActivityTile extends StatefulWidget {
  const _LiveActivityTile();

  @override
  State<_LiveActivityTile> createState() => _LiveActivityTileState();
}

class _LiveActivityTileState extends State<_LiveActivityTile> {
  late final _availableFuture = MethodChans.liveActivityAvailable();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _availableFuture,
      builder: (context, snapshot) {
        final String? statusSubtitle;
        if (snapshot.hasError) {
          statusSubtitle = '${libL10n.error}: ${snapshot.error}';
        } else if (snapshot.hasData && snapshot.data == false) {
          statusSubtitle = l10n.liveActivitySystemDisabled;
        } else {
          statusSubtitle = null;
        }
        return ListTile(
          leading: const Icon(Icons.dynamic_feed_outlined),
          title: TipText(l10n.liveActivity, l10n.liveActivityTip),
          subtitle: statusSubtitle == null
              ? null
              : Text(statusSubtitle, style: UIs.textGrey),
          trailing: StoreSwitch(prop: Stores.setting.liveActivity),
        );
      },
    );
  }
}

class _AutoUpdateHomeWidgetTile extends StatelessWidget {
  const _AutoUpdateHomeWidgetTile();

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.widgets_outlined),
      title: TipText(l10n.autoUpdateHomeWidget, l10n.whenOpenApp),
      trailing: StoreSwitch(prop: Stores.setting.autoUpdateHomeWidget),
    );
  }
}

final _watchPairedProvider = FutureProvider.autoDispose<bool>(
  (_) => WatchSync.instance.isWatchPaired,
  retry: (_, _) => null,
);

final _watchSyncRevisionProvider =
    NotifierProvider.autoDispose<_WatchSyncRevisionNotifier, int>(
      _WatchSyncRevisionNotifier.new,
    );

final class _WatchSyncRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

class _WatchAppTile extends ConsumerWidget {
  const _WatchAppTile();

  static bool _watchable(Spi spi) =>
      SpiRouteQuery.directMonitorEndpointsOf(spi).isNotEmpty;

  List<Spi> get _monitorServers =>
      Stores.server.fetch().where(_watchable).toList();

  Future<void> _onTapWatchApp(BuildContext context, WidgetRef ref) async {
    final servers = _monitorServers;
    if (servers.isEmpty) {
      Toast.show(l10n.watchNoMonitorServer);
      return;
    }

    final excluded = Stores.setting.watchExcludedServerIds.fetch().toSet();
    final picked = await pickServers(
      context,
      title: l10n.watchServers,
      where: (_, spi) => _watchable(spi),
      initial: [
        for (final e in servers)
          if (!excluded.contains(e.id)) e.id,
      ],
      actions: [
        TextButton(
          onPressed: () => context.showSheet(
            title: l10n.watchServers,
            child: Text(l10n.watchServersTip),
          ),
          child: Text(libL10n.note),
        ),
      ],
    );
    if (picked == null) return;

    final offered = servers.map((e) => e.id).toSet();
    final shown = picked.map((e) => e.id).toSet();
    final kept = Stores.setting.watchExcludedServerIds
        .fetch()
        .where((id) => !offered.contains(id));
    final next = [
      ...kept,
      ...offered.where((id) => !shown.contains(id)),
    ];
    WatchSync.instance.updateExclusions(next);
    if (context.mounted) {
      ref.read(_watchSyncRevisionProvider.notifier).bump();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(_watchSyncRevisionProvider);
    final pairedAsync = ref.watch(_watchPairedProvider);
    final count = WatchSync.syncedServerIds().length;
    return ListTile(
      leading: const Icon(Icons.watch_outlined),
      title: Text(l10n.appleWatchApp),
      subtitle: pairedAsync.when(
        loading: () => Text(l10n.watchServers, style: UIs.textGrey),
        error: (e, _) => Text('${libL10n.error}: $e', style: UIs.textGrey),
        data: (paired) => Text(
          paired ? l10n.watchServers : l10n.watchNotPaired,
          style: UIs.textGrey,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$count / ${_monitorServers.length}', style: UIs.textGrey),
          UIs.width7,
          const Icon(Icons.keyboard_arrow_right),
        ],
      ),
      onTap: () => _onTapWatchApp(context, ref),
    );
  }
}

/// The APNs token, asking for notification permission first: showing it is
/// what this page is for, and iOS issues none without.
Future<String?> _requestPushToken() async {
  if (!isIOS) return null;
  final instance = ApnsToken();
  // Listened to first: the answer can come before the request's own does.
  final registered = instance.onIosSettingsRegistered.first;
  await instance.requestPermission();
  await registered;
  return await instance.getToken();
}
