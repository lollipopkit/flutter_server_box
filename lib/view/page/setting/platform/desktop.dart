import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/service/desktop_startup.dart';
import 'package:server_box/data/model/app/tray.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/tray.dart';

final _trayReadingsPickProvider = NotifierProvider.autoDispose
    .family<_TrayReadingsPickNotifier, Set<String>, Object>(
      _TrayReadingsPickNotifier.new,
    );

final class _TrayReadingsPickNotifier extends Notifier<Set<String>> {
  _TrayReadingsPickNotifier(this.key);

  final Object key;

  @override
  Set<String> build() => Stores.setting.trayMetrics.fetch().toSet();

  void toggle(String name, bool selected) {
    final next = Set<String>.from(state);
    if (selected) {
      next.add(name);
    } else {
      next.remove(name);
    }
    state = next;
  }
}

/// Builds the desktop platform settings groups. Shared by [DesktopSettingsPage]
/// and global settings search in [AppSettingsPage].
List<SettingsGroup> buildDesktopSettingsGroups(
  BuildContext context,
  WidgetRef ref,
) {
  final setting = Stores.setting;

  Future<void> pickReadings() async {
    final stateKey = Object();
    final picked = await context.showSheet<Set<String>>(
      title: l10n.trayReadings,
      child: Consumer(
        builder: (_, sheetRef, _) {
          final selected = sheetRef.watch(_trayReadingsPickProvider(stateKey));
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final metric in TrayMetric.values)
                CheckboxListTile(
                  dense: true,
                  title: Text(metric.label),
                  value: selected.contains(metric.name),
                  onChanged: (on) => sheetRef
                      .read(_trayReadingsPickProvider(stateKey).notifier)
                      .toggle(metric.name, on == true),
                ),
            ],
          );
        },
      ),
      actions: [
        Btn.cancel(),
        Consumer(
          builder: (sheetCtx, sheetRef, _) => Btn.ok(
            onTap: () => sheetCtx.popSheet(
              sheetRef.read(_trayReadingsPickProvider(stateKey)),
            ),
          ),
        ),
      ],
    );
    if (picked == null || !context.mounted) return;
    await setting.trayMetrics.set([
      for (final m in TrayMetric.values)
        if (picked.contains(m.name)) m.name,
    ]);
    if (!context.mounted) return;
    ref.read(trayServiceProvider).applySetting();
  }

  Future<void> pickChart(TrayMetric? current) async {
    final options = <String?>[
      null,
      for (final m in TrayMetric.values)
        if (m.chartable) m.name,
    ];
    final picked = await context.showSheet<String>(
      title: l10n.trayChart,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final name in options)
            ListTile(
              dense: true,
              title: Text(
                name == null
                    ? l10n.trayChartNone
                    : TrayMetric.byName(name)!.label,
              ),
              trailing: (current?.name ?? '') == (name ?? '')
                  ? const Icon(Icons.check, size: 18)
                  : null,
              onTap: () => context.popSheet(name ?? ''),
            ),
        ],
      ),
      actions: [Btn.cancel()],
    );
    if (picked == null || !context.mounted) return;
    await setting.trayChart.set(picked);
    if (!context.mounted) return;
    ref.read(trayServiceProvider).applySetting();
  }

  return [
    SettingsGroup(l10n.desktopStartup, [
      SettingsRow(
        l10n.launchAtLogin,
        () => ListTile(
          leading: const Icon(Icons.power_settings_new),
          title: Text(l10n.launchAtLogin),
          trailing: StoreSwitch(
            prop: setting.launchAtLogin,
            validator: (v) async {
              final ok = await DesktopStartup.setLaunchAtLogin(
                enabled: v,
                minimized: setting.startMinimized.fetch(),
              );
              if (!ok) Toast.show(libL10n.fail);
              return ok;
            },
          ),
        ),
        keywords:
            '${l10n.desktopStartup} ${l10n.launchAtLogin} autostart login startup boot',
      ),
      SettingsRow(
        l10n.startMinimized,
        () => ListTile(
          leading: const Icon(Icons.minimize),
          title: Text(l10n.startMinimized),
          trailing: StoreSwitch(
            prop: setting.startMinimized,
            validator: (v) async {
              if (!setting.launchAtLogin.fetch()) return true;
              final ok = await DesktopStartup.setLaunchAtLogin(
                enabled: true,
                minimized: v,
              );
              if (!ok) Toast.show(libL10n.fail);
              return ok;
            },
          ),
        ),
        keywords:
            '${l10n.desktopStartup} ${l10n.startMinimized} minimized tray hidden silent',
      ),
    ]),
    SettingsGroup(l10n.tray, [
      SettingsRow(
        l10n.trayKeepRunning,
        () => ListTile(
          leading: const Icon(Icons.dock_outlined),
          title: TipText(l10n.trayKeepRunning, l10n.trayKeepRunningTip),
          trailing: StoreSwitch(
            prop: setting.trayKeepRunning,
            callback: (_) => ref.read(trayServiceProvider).applySetting(),
          ),
        ),
        keywords: '${l10n.tray} ${l10n.trayKeepRunningTip} tray menu bar',
      ),
    ]),
    SettingsGroup(libL10n.view, [
      SettingsRow(
        l10n.trayReadings,
        () => ValBuilder(
          listenable: setting.trayMetrics.listenable(),
          builder: (chosen) {
            final names = [
              for (final m in TrayMetric.values)
                if (chosen.contains(m.name)) m.label,
            ];
            return ListTile(
              leading: const Icon(Icons.tune),
              title: Text(l10n.trayReadings),
              subtitle: Text(
                names.isEmpty ? libL10n.empty : names.join(' · '),
                style: UIs.textGrey,
              ),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: pickReadings,
            );
          },
        ),
        keywords: '${l10n.tray} tray metrics cpu mem net',
      ),
      SettingsRow(
        l10n.trayChart,
        () => ValBuilder(
          listenable: setting.trayChart.listenable(),
          builder: (raw) {
            final current = TrayMetric.byName(raw);
            return ListTile(
              leading: const Icon(Icons.show_chart),
              title: Text(l10n.trayChart),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    current?.label ?? l10n.trayChartNone,
                    style: UIs.text15,
                  ),
                  UIs.width7,
                  const Icon(Icons.keyboard_arrow_right),
                ],
              ),
              onTap: () => pickChart(current),
            );
          },
        ),
        keywords: '${l10n.tray} tray chart sparkline',
      ),
      SettingsRow(
        l10n.trayCompact,
        () => ListTile(
          leading: const Icon(Icons.view_agenda_outlined),
          title: TipText(l10n.trayCompact, l10n.trayCompactTip),
          trailing: StoreSwitch(
            prop: setting.trayCompact,
            callback: (_) => ref.read(trayServiceProvider).applySetting(),
          ),
        ),
        keywords: '${l10n.tray} ${l10n.trayCompactTip} tray compact',
      ),
    ]),
  ];
}

/// What only a desktop has, which for now is the status icon.
///
/// Its own page and not a group under **More**, for the reason the iOS page is
/// one: these settings are about the platform rather than about the app.
class DesktopSettingsPage extends ConsumerWidget {
  /// Whether it is being shown inside the settings pane rather than pushed.
  final bool embedded;

  const DesktopSettingsPage({super.key, this.embedded = false});

  static const route = AppRouteNoArg(
    page: DesktopSettingsPage.new,
    path: '/settings/desktop',
  );

  /// The name of the platform this is running on, which is the page's title.
  static String get platformName {
    if (isMacOS) return 'macOS';
    if (isWindows) return 'Windows';
    return 'Linux';
  }

  static IconData get platformIcon {
    if (isMacOS) return MingCute.apple_fill;
    if (isWindows) return MingCute.windows_fill;
    return MingCute.linux_fill;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = buildDesktopSettingsGroups(context, ref);
    final body = PageColumns(
      padding: kSettingsGridPadding,
      spacing: kSettingsGridSpacing,
      bottomInset: MediaQuery.paddingOf(context).bottom,
      children: [for (final group in groups) SettingsGroupView(group)],
    );
    if (embedded) return body;
    return Scaffold(
      appBar: CustomAppBar(title: Text(platformName)),
      body: body,
    );
  }
}
