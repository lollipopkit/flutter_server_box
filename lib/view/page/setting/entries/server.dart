import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh_discovery/ssh_config.dart';
import 'package:server_box/core/utils/logo_url.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/res/setting_range.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/view/page/server/card/style.dart';
import 'package:server_box/view/page/server/card/style_picker.dart';
import 'package:server_box/view/page/server/connection_stats.dart';
import 'package:server_box/view/page/setting/entries/globe.dart';
import 'package:server_box/view/page/setting/entries/remote_desktop.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';
import 'package:server_box/view/page/setting/tiles.dart';
import 'package:server_box/view/widget/dist_icon.dart';
import 'package:server_box/view/widget/route_delete_confirm.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/ssh_discovery/view.dart';

extension ServerSettingEntries on AppSettingsHost {
  void _showInvalidUrlDialog() {
    context.showSheet(
      title: libL10n.fail,
      child: Text(libL10n.invalidUrl),
      actions: Btnx.oks,
    );
  }

  List<SettingsGroup> buildServerSettings() {
    return [
      SettingsGroup(libL10n.view, [
        _buildStatusLayoutStyle(),
        _buildServerOverview(),
        _buildTextScaler(),
      ]),
      // Four rows about one feature, which is what the tile they were folded
      // into was for. A name over them says the same thing and does not have
      // to be opened.
      SettingsGroup(l10n.distIcon, [
        _buildShowDistMark(),
        _buildServerMarkUrl(),
        _buildServerLogoUrl(),
        _buildDistNameMap(),
      ]),
      SettingsGroup(l10n.behaviour, [
        _buildDialMode(),
        _buildKeepStatusWhenErr(),
        _buildRememberPwdInMem(),
        _buildUpdateInterval(),
        _buildMaxRetry(),
        if (isDesktop) ...[
          _buildSSHConfigAutoImportToggle(),
          _buildSSHConfigImportAction(),
        ],
      ]),
      buildGlobeSettings(),
      buildRemoteDesktopSettings(),
      SettingsGroup(libL10n.servers, [
        _buildConnectionStats(),
        _buildDeleteServers(),
      ]),
    ];
  }

  SettingsRow _buildConnectionStats() {
    final label = l10n.connectionStats;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.analytics),
        title: TipText(label, l10n.connectionStatsDesc),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: () => ConnectionStatsPage.route.go(context),
      ),
      keywords: l10n.connectionStatsDesc,
    );
  }

  SettingsRow _buildDeleteServers() {
    final label = l10n.deleteServers;
    return SettingsRow(
      label,
      () => ListTile(
        title: Text(label),
        leading: Icon(
          Icons.delete_forever,
          color: Theme.of(context).colorScheme.error,
        ),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: _onTapDeleteServers,
      ),
    );
  }

  SettingsRow _buildDialMode() {
    final label = l10n.routeDialMode;
    return SettingsRow(
      label,
      () => setting.dialMode.listenable().listenVal((mode) {
        return ListTile(
          leading: const Icon(Icons.alt_route),
          title: Text(label),
          trailing: SegmentedTabs<DialMode>(
            selected: mode,
            onSelected: (v) => setting.dialMode.put(v),
            segments: [
              SegmentedTab(
                value: DialMode.sequential,
                label: l10n.routeDialModeSequential,
              ),
              SegmentedTab(
                value: DialMode.race,
                label: l10n.routeDialModeRace,
              ),
            ],
          ),
        );
      }),
      keywords: '${l10n.routeDialModeSequential} ${l10n.routeDialModeRace}',
    );
  }

  Future<void> _onTapDeleteServers() async {
    final picked = await pickServers(
      context,
      title: l10n.deleteServers,
      clearable: true,
    );
    if (picked == null || picked.isEmpty || !mounted) return;

    final sure = await confirmDeleteServers(context, picked);
    if (!sure || !mounted) return;
    final notifier = ref.read(serversProvider.notifier);
    for (final spi in picked) {
      await notifier.delServer(spi.id);
    }
    Toast.success(libL10n.success);
  }

  SettingsRow _buildTextScaler() {
    final label = libL10n.textScaler;
    return SettingsRow(
      label,
      () => SettingsSliderTile(
        icon: Icons.format_size,
        label: label,
        tip: l10n.textScalerTip,
        prop: setting.textFactor,
        min: 0.7,
        max: 1.6,
        step: 0.05,
        presets: const [0.85, 1.0, 1.15, 1.3],
        exactRange: SettingRange.textFactor,
        format: (v) => '${v.toStringAsFixed(2)}×',
        onCommitted: (_) => RNodes.app.notify(),
      ),
      keywords: l10n.textScalerTip,
    );
  }

  SettingsRow _buildStatusLayoutStyle() {
    final label = l10n.statusLayoutStyle;
    return SettingsRow(
      label,
      () => ValBuilder(
        listenable: setting.statusLayoutStyle.listenable(),
        builder: (raw) {
          final current = StatusLayoutStyle.fromName(raw);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 4),
                child: Row(
                  children: [
                    Icon(current.icon, size: 22),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        label,
                        style: UIs.text15,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              StatusLayoutStylePicker(
                current: current,
                onSelected: StatusLayoutPref.put,
              ),
            ],
          );
        },
      ),
      keywords: '${l10n.layoutStyleBento} ${l10n.layoutStyleCrisp}',
    );
  }

  SettingsRow _buildServerOverview() {
    final label = l10n.serverOverview;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.space_dashboard_outlined),
        title: TipText(label, l10n.serverOverviewTip),
        trailing: StoreSwitch(prop: setting.serverOverview),
      ),
      keywords: l10n.serverOverviewTip,
    );
  }

  SettingsRow _buildKeepStatusWhenErr() {
    final label = l10n.keepStatusWhenErr;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.history_toggle_off),
        title: TipText(label, l10n.keepStatusWhenErrTip),
        trailing: StoreSwitch(prop: setting.keepStatusWhenErr),
      ),
      keywords: l10n.keepStatusWhenErrTip,
    );
  }

  SettingsRow _buildRememberPwdInMem() {
    final label = l10n.rememberPwdInMem;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.password),
        title: TipText(label, l10n.rememberPwdInMemTip),
        trailing: StoreSwitch(
          prop: setting.rememberPwdInMem,
          callback: (on) {
            if (!on) SudoPassword.forgetAll();
          },
        ),
      ),
      keywords: l10n.rememberPwdInMemTip,
    );
  }

  /// Whether to draw the mark beside each server at all.
  ///
  /// Putting marks on the rows is a decision, so it is made once with the
  /// terms on screen rather than silently — see [_confirmDistIcon]. The tip on
  /// the title is the whole of the terms, plain rather than markdown, because
  /// a tip is a text bubble and a link in one shows as its own syntax with
  /// nothing to tap.
  SettingsRow _buildShowDistMark() {
    // The tip doubles as this row's title: inside a group already called
    // "Distribution marks", repeating the name says nothing, while what the
    // switch does is the thing worth reading.
    final label = l10n.distIconTip;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.dns_outlined),
        title: TipText(label, distLegalPlain(l10n)),
        trailing: StoreSwitch(
          prop: setting.showDistMark,
          validator: _confirmDistIcon,
        ),
      ),
      keywords: l10n.distIcon,
    );
  }

  /// Where the small mark in a list comes from.
  ///
  /// There is no on/off beside it: an empty address is the off position, and
  /// the switch that used to sit here governed nothing once the app stopped
  /// shipping pictures — it was a second gate over an address that was already
  /// blank by default.
  SettingsRow _buildServerMarkUrl() {
    final label = l10n.markUrl;

    void onSave(String raw) {
      final url = resolveLogoUrl(raw);
      // Emptying it is how marks are turned off, so it is the one value that
      // skips both the validation and the terms.
      if (url.isEmpty) {
        setting.serverMarkUrl.put('');
        context.popSheet();
        return;
      }
      if (!isFetchableLogoUrl(url)) {
        _showInvalidUrlDialog();
        return;
      }
      setting.serverMarkUrl.put(url);
      context.popSheet();
    }

    return SettingsRow(
      label,
      () => ValBuilder(
        listenable: setting.showDistMark.listenable(),
        builder: (enabled) => SettingsDisabledScope(
          enabled: enabled,
          child: ListTile(
            leading: const Icon(Icons.label_outline),
            title: TipText(label, l10n.markUrlTip),
            subtitle: ValBuilder(
              listenable: setting.serverMarkUrl.listenable(),
              builder: (url) => Text(
                url.isEmpty ? libL10n.empty : url,
                style: UIs.textGrey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () {
              serverMarkCtrl.text = setting.serverMarkUrl.fetch();
              context.showSheet(
                title: label,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Input(
                      controller: serverMarkCtrl,
                      autoFocus: true,
                      hint: 'https://example.com/{DIST}.svg',
                      icon: Icons.link,
                      maxLines: 1,
                      suggestion: false,
                      onSubmitted: onSave,
                    ),
                    ListTile(
                      title: Text(libL10n.doc),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: Urls.customLogoDoc.launchUrl,
                    ),
                  ],
                ),
                actions: Btn.ok(onTap: () => onSave(serverMarkCtrl.text)).toList,
              );
            },
          ),
        ),
      ),
      keywords: l10n.markUrlTip,
    );
  }

  /// The exceptions to `{DIST}` — see [distFileName].
  ///
  /// A key-value editor rather than a picker over `Dist.values`: the keys are
  /// the app's own case names and the values are whatever the collection the
  /// user chose happens to call those files. Only the disagreements are
  /// written down, so the list is normally empty and is a handful at most.
  SettingsRow _buildDistNameMap() {
    final label = l10n.distNameMap;
    return SettingsRow(
      label,
      () => ValBuilder(
        listenable: setting.showDistMark.listenable(),
        builder: (enabled) => SettingsDisabledScope(
          enabled: enabled,
          child: ValBuilder(
            listenable: setting.distNameMap.listenable(),
            builder: (map) => ListTile(
              leading: const Icon(Icons.swap_horiz),
              title: TipText(label, l10n.distNameMapTip),
              subtitle: Text(
                // The count, not the pairs: a subtitle listing them would be a
                // line of `arch=archlinux, rhel=redhat, …` that elides after two.
                map.isEmpty ? libL10n.empty : '${map.length}',
                style: UIs.textGrey,
              ),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () async {
                final result = await KvEditor.route.go(
                  context,
                  KvEditorArgs(data: Map.of(map)),
                );
                // Null is a back-button, which is not the same as saving an empty
                // map — that is how every override is cleared.
                if (result == null) return;
                setting.distNameMap.put(result);
              },
            ),
          ),
        ),
      ),
      keywords: l10n.distNameMapTip,
    );
  }

  /// Only on the way on. Turning them off is agreement to nothing, and asking
  /// there would turn "stop showing these" into a second decision to get past.
  ///
  /// Returning false leaves the switch where it was — `StoreSwitch` treats the
  /// validator as the gate and writes nothing when it declines.
  Future<bool> _confirmDistIcon(bool enabling) async {
    if (!enabling) return true;
    return confirmDistIconTerms(context);
  }

  SettingsRow _buildServerLogoUrl() {
    final label = l10n.logoUrl;

    void onSave(String raw) {
      // Emptying the field clears it. An empty string is not a fetchable URL,
      // so it was refused as invalid — and unset is the state this starts in
      // and shows as [libL10n.empty], which left no way back to it.
      if (raw.trim().isEmpty) {
        setting.serverLogoUrl.put('');
        context.popSheet();
        return;
      }
      // A GitHub page URL is rewritten to the one that serves the file. It is
      // what the address bar gives you, and left alone it fetches HTML that
      // reaches the decoder as `Invalid image data`.
      final url = resolveLogoUrl(raw);
      if (!isFetchableLogoUrl(url)) {
        _showInvalidUrlDialog();
        return;
      }
      setting.serverLogoUrl.put(url);
      context.popSheet();
    }

    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.image),
        title: TipText(label, l10n.logoUrlTip),
        subtitle: ValBuilder(
          listenable: setting.serverLogoUrl.listenable(),
          builder: (url) => Text(
            url.isEmpty ? libL10n.empty : url,
            style: UIs.textGrey,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: () {
          serverLogoCtrl.text = setting.serverLogoUrl.fetch();
          context.showSheet(
            title: label,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Input(
                  controller: serverLogoCtrl,
                  autoFocus: true,
                  hint: 'https://example.com/logo.png',
                  icon: Icons.link,
                  // One line, so the text sits in the middle of the field. A
                  // URL has nowhere to wrap anyway, and with room for two the
                  // single line it holds was drawn against the top with a
                  // blank line under it.
                  maxLines: 1,
                  suggestion: false,
                  onSubmitted: onSave,
                ),
                ListTile(
                  title: Text(libL10n.doc),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: Urls.customLogoDoc.launchUrl,
                ),
              ],
            ),
            actions: Btn.ok(onTap: () => onSave(serverLogoCtrl.text)).toList,
          );
        },
      ),
      keywords: l10n.logoUrlTip,
    );
  }

  SettingsRow _buildSSHConfigAutoImportToggle() {
    final label = l10n.sshConfigImport;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(MingCute.file_import_line),
        title: TipText(label, l10n.sshConfigImportTip),
        trailing: StoreSwitch(prop: setting.firstTimeReadSSHCfg),
      ),
      keywords: '~/.ssh/config ${l10n.sshConfigImportTip}',
    );
  }

  SettingsRow _buildSSHConfigImportAction() {
    final label = '${libL10n.import} ~/.ssh/config';
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.file_open_outlined),
        title: Text(label),
        trailing: const Icon(Icons.keyboard_arrow_right),
        onTap: () => showSshDiscoverySheet(
          context,
          sources: const [SshConfigDiscovery()],
        ),
      ),
      keywords: l10n.sshConfigImport,
    );
  }

  SettingsRow _buildUpdateInterval() => SettingsRow(
    l10n.updateServerStatusInterval,
    () => const UpdateIntervalTile(),
  );

  SettingsRow _buildMaxRetry() {
    final label = l10n.maxRetryCount;
    return SettingsRow(
      label,
      () => SettingsIntSliderTile(
        icon: Icons.replay,
        label: label,
        prop: setting.maxRetryCount,
        values: const [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
        presets: const [0, 2, 5, 9],
        format: (v) => '$v ${l10n.times}',
      ),
    );
  }
}
