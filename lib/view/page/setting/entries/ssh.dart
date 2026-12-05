import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/ssh/key_passphrase.dart';
import 'package:server_box/data/model/server/host_cert_authority.dart';
import 'package:server_box/data/model/terminal/palette.dart';
import 'package:server_box/data/model/terminal/palette_codec.dart';
import 'package:server_box/data/model/terminal/theme_mode.dart';
import 'package:server_box/data/res/setting_range.dart';
import 'package:server_box/data/res/terminal.dart';
import 'package:server_box/data/res/terminal_palettes.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';
import 'package:server_box/view/page/setting/tiles.dart';

bool _paletteIoBusy = false;

extension SshSettingEntries on AppSettingsHost {
  void _refreshApp({bool closeDialog = false}) {
    if (closeDialog && mounted) {
      context.popSheet();
    }
    RNodes.app.notify();
  }

  List<SettingsGroup> buildSshSettings() {
    return [
      SettingsGroup(libL10n.general, [
        _buildLetterCache(),
        _buildSSHWakeLock(),
        _buildSSHVirtualKeyAutoOff(),
        _buildProgramStatusAlerts(),
        _buildTermMetricsBar(),
      ]),
      SettingsGroup(l10n.connection, [
        _buildHostCertAuthorities(),
        _buildRememberKeyPassphrase(),
      ]),
      SettingsGroup(libL10n.theme, [
        _buildTermTheme(),
        ..._buildTermPaletteRows(),
        _buildTermFollowAppBg(),
        _buildFont(),
        _buildTermFontSize(),
        _buildTermLineHeight(),
      ]),
      // Three rows about one picture, which is what the tile they were folded
      // into was for.
      SettingsGroup(libL10n.background, [
        _buildSshBgImage(),
        _buildSshBgOpacity(),
        _buildSshBlurRadius(),
      ]),
      SettingsGroup(l10n.tmuxAutoAttach, [
        _buildTmuxAutoToggle(),
        _buildTmuxShowSelector(),
        _buildTmuxSessionName(),
      ]),
    ];
  }

  SettingsRow _buildSSHVirtualKeyAutoOff() {
    final label = l10n.sshVirtualKeyAutoOff;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(MingCute.hotkey_fill),
        title: TipText(label, 'Ctrl & Alt'),
        trailing: StoreSwitch(prop: setting.sshVirtualKeyAutoOff),
      ),
      keywords: 'Ctrl Alt',
    );
  }

  SettingsRow _buildFont() {
    final label = libL10n.font;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(MingCute.font_fill),
        title: TipText(label, l10n.termFontTip),
        // Which font is in use: the system's when none is chosen, and a chosen
        // one that did not load says so instead of looking as if it applied.
        trailing: ListenableBuilder(
          listenable: Listenable.merge([
            setting.fontPath.listenable(),
            TerminalFont.failed,
          ]),
          builder: (_, _) {
            final fontName = setting.fontPath.fetch().getFileName(
              withoutExtension: true,
            );
            if (fontName == null) {
              return Text(libL10n.system, style: UIs.text15);
            }
            if (TerminalFont.failed.value) {
              return Text(
                '$fontName · ${libL10n.fail}',
                style: UIs.text15.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              );
            }
            return Text(fontName, style: UIs.text15);
          },
        ),
        onTap: () {
          final currentPath = setting.fontPath.fetch();
          final previewStyle = TerminalLook.styleOf(context);
          final scheme = Theme.of(context).colorScheme;
          context.showSheet(
            title: label,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Hairline.color(context)),
              ),
              child: Text(
                'root@server:~\$ uptime\n16:54:07 up 42 days, load: 0.18, 0.24',
                style: TextStyle(
                  fontFamily: previewStyle.fontFamily,
                  fontFamilyFallback: previewStyle.fontFamilyFallback,
                  fontSize: previewStyle.fontSize.clamp(11.0, 18.0),
                  height: previewStyle.height,
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async => await _pickFontFile(),
                child: Text(libL10n.file),
              ),
              if (currentPath.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    await _clearCachedFont();
                    setting.fontPath.delete();
                    await TerminalFont.load('');
                    _refreshApp(closeDialog: true);
                  },
                  child: Text(
                    libL10n.clear,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _clearCachedFont() async {
    final oldFontPath = setting.fontPath.fetch();
    if (oldFontPath.isEmpty || !oldFontPath.startsWith(Paths.font)) return;
    final oldFile = File(oldFontPath);
    if (await oldFile.exists()) {
      await oldFile.delete();
    }
  }

  Future<void> _pickFontFile() async {
    final path = await Pfs.pickFilePath();
    if (path == null) return;

    // The iOS file picker grants access to the selected file in place, so keep
    // its original path instead of copying it into the app directory.
    if (isIOS) {
      setting.fontPath.put(path);
      await TerminalFont.load(path);
    } else {
      final fontName = path.getFileName();
      final fontPath = Paths.font.joinPath(fontName ?? 'font.ttf');
      // Copied beside the target and renamed over it only once whole: a file
      // that cannot be read now leaves the font that was working — even one
      // of the same name — and says why.
      final part = File('$fontPath.part');
      try {
        await File(path).copy(part.path);
        await part.rename(fontPath);
      } catch (e, s) {
        if (await part.exists()) await part.delete();
        if (mounted) context.showErrSheet(e, s, libL10n.font);
        return;
      }
      if (setting.fontPath.fetch() != fontPath) await _clearCachedFont();
      setting.fontPath.put(fontPath);
      await TerminalFont.load(fontPath);
    }

    _refreshApp(closeDialog: true);
  }

  SettingsRow _buildTermFontSize() {
    final label = libL10n.fontSize;
    return SettingsRow(
      label,
      () => SettingsSliderTile(
        icon: MingCute.font_size_line,
        label: label,
        tip: l10n.termFontSizeTip,
        prop: setting.termFontSize,
        min: 9,
        max: 26,
        step: 1,
        presets: const [12, 13, 15, 18],
        exactRange: SettingRange.fontSize,
        format: (v) => '${v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1)} pt',
      ),
      keywords: l10n.termFontSizeTip,
    );
  }

  SettingsRow _buildTermLineHeight() {
    final label = l10n.termLineHeight;
    return SettingsRow(
      label,
      () => SettingsSliderTile(
        icon: Icons.format_line_spacing,
        label: label,
        tip: l10n.termLineHeightTip,
        prop: setting.termLineHeight,
        min: TerminalLook.minLineHeight,
        max: TerminalLook.maxLineHeight,
        step: 0.05,
        presets: const [1.0, 1.2, 1.4],
        exactRange: (
          min: TerminalLook.minLineHeight,
          max: TerminalLook.maxLineHeight,
        ),
        format: (v) => v.toStringAsFixed(2),
      ),
      keywords: l10n.termLineHeightTip,
    );
  }

  Future<void> _pickBgImage() async {
    final path = await Pfs.pickFilePath();
    if (path == null) return;

    final file = File(path);
    final extIndex = path.lastIndexOf('.');
    final ext = extIndex != -1 ? path.substring(extIndex) : '';
    // A new name for each picture: one path for every picture leaves the
    // terminal page and Flutter's image cache drawing the one before.
    final newPath = Paths.img.joinPath('ssh_bg_${DateTime.now().millisecondsSinceEpoch}$ext');
    await file.copy(newPath);
    final old = setting.sshBgImage.fetch();
    setting.sshBgImage.put(newPath);
    await _deleteBgImage(old);

    _refreshApp(closeDialog: true);
  }

  /// The copy [_pickBgImage] made at [path]; never a file of the user's own.
  Future<void> _deleteBgImage(String path) async {
    if (path.isEmpty || !path.startsWith(Paths.img)) return;
    try {
      await File(path).delete();
    } catch (_) {}
  }

  SettingsRow _buildTermTheme() {
    String modeLabel(TerminalThemeMode mode) => switch (mode) {
      TerminalThemeMode.followApp => libL10n.auto,
      TerminalThemeMode.light => libL10n.bright,
      TerminalThemeMode.dark => libL10n.dark,
    };

    return SettingsRow(
      libL10n.theme,
      () => ListTile(
        leading: const Icon(MingCute.moon_stars_fill),
        title: Text(libL10n.theme),
        trailing: ValBuilder(
          listenable: setting.termTheme.listenable(),
          builder: (val) => Text(modeLabel(val), style: UIs.text15),
        ),
        onTap: () async {
          final selected = await context.showPickSingleSheet(
            title: libL10n.theme,
            items: TerminalThemeMode.values,
            display: modeLabel,
            initial: setting.termTheme.fetch(),
          );
          if (selected != null) {
            setting.termTheme.put(selected);
            setStateSafe(() {});
          }
        },
      ),
    );
  }

  SettingsRow _buildTermFollowAppBg() {
    final label = l10n.termFollowAppBg;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.layers_outlined),
        title: TipText(label, l10n.termFollowAppBgTip),
        trailing: StoreSwitch(prop: setting.termFollowAppBg),
      ),
      keywords: l10n.termFollowAppBgTip,
    );
  }

  List<SettingsRow> _buildTermPaletteRows() {
    final lightRow = _buildTermPaletteRow(
      label: l10n.termPaletteLight,
      isDark: false,
      icon: Icons.light_mode_outlined,
    );
    final darkRow = _buildTermPaletteRow(
      label: l10n.termPaletteDark,
      isDark: true,
      icon: Icons.dark_mode_outlined,
    );
    return switch (setting.termTheme.fetch()) {
      TerminalThemeMode.followApp => [lightRow, darkRow],
      TerminalThemeMode.light => [lightRow],
      TerminalThemeMode.dark => [darkRow],
    };
  }

  SettingsRow _buildTermPaletteRow({
    required String label,
    required bool isDark,
    required IconData icon,
  }) {
    final idProp = TerminalPalettes.idPropOf(setting, isDark: isDark);
    return SettingsRow(
      label,
      () => ListTile(
        leading: Icon(icon),
        title: TipText(label, l10n.termPaletteTip),
        trailing: ListenableBuilder(
          listenable: Listenable.merge([
            idProp.listenable(),
            setting.termPaletteCustom.listenable(),
          ]),
          builder: (_, _) {
            final palette = TerminalPalettes.resolve(setting, isDark: isDark);
            return ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Text(
                palette.name,
                style: UIs.text15,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
              ),
            );
          },
        ),
        onTap: () => _openTermPaletteSheet(title: label, isDark: isDark),
      ),
      keywords: '${l10n.termPalette} ${l10n.termPaletteTip}',
    );
  }

  Future<void> _openTermPaletteSheet({
    required String title,
    required bool isDark,
  }) async {
    final idProp = TerminalPalettes.idPropOf(setting, isDark: isDark);
    VoidCallback? closeSheet;
    await context.showSheet(
      title: title,
      onShown: (close) => closeSheet = close,
      child: SizedBox(
        width: double.infinity,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            idProp.listenable(),
            setting.termPaletteCustom.listenable(),
          ]),
          builder: (_, _) {
            final palettes = TerminalPalettes.installedOf(setting);
            final current = TerminalPalettes.resolve(
              setting,
              isDark: isDark,
            ).id;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final palette in palettes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: _termPaletteSwatches(palette, isDark: isDark),
                      title: Text(
                        palette.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (current == palette.id) const Icon(Icons.check),
                          if (!palette.builtin)
                            IconButton(
                              tooltip: libL10n.delete,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteTermPalette(palette),
                            ),
                        ],
                      ),
                      onTap: () {
                        idProp.put(palette.id);
                        closeSheet?.call();
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        Btn.text(
          text: libL10n.import,
          onTap: () => _importTermPalette(
            isDark: isDark,
            closeSheet: () => closeSheet?.call(),
          ),
        ),
        Btn.text(
          text: libL10n.export,
          onTap: () => _exportTermPalette(isDark: isDark),
        ),
      ],
    );
  }

  Widget _termPaletteSwatches(
    TerminalPalette palette, {
    required bool isDark,
  }) {
    final theme = palette.half(isDark: isDark);
    final colors = [
      theme.red,
      theme.green,
      theme.yellow,
      theme.blue,
      theme.magenta,
      theme.cyan,
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Aa',
            style: TextStyle(
              color: theme.foreground,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              height: 1.0,
            ),
          ),
          const SizedBox(width: 5),
          for (final color in colors)
            Container(
              width: 6,
              height: 12,
              margin: const EdgeInsets.only(left: 1.5),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _importTermPalette({
    required bool isDark,
    required VoidCallback closeSheet,
  }) async {
    if (_paletteIoBusy) return;
    _paletteIoBusy = true;
    try {
      final path = await Pfs.pickFilePath();
      if (path == null) return;
      final file = File(path);
      final bytes = await _readBoundedBytes(file, TerminalPalettes.maxImportBytes);
      final candidates = TerminalPaletteCodec.parseCandidatesBytes(
        bytes,
        fileName: path.getFileName(),
      );
      final TerminalPaletteParseResult parsed;
      if (candidates.length == 1) {
        parsed = candidates.first;
      } else {
        if (!mounted) return;
        final selected = await context.showPickSingleSheet(
          title: l10n.termPalette,
          items: candidates,
          display: (it) => it.palette.name,
        );
        if (selected == null) return;
        parsed = selected;
      }
      final installed = TerminalPalettes.installImported(
        setting,
        parsed,
        targetIsDark: isDark,
      );
      final appliedToCurrent =
          TerminalPalettes.idPropOf(setting, isDark: isDark).fetch() ==
          installed.id;
      if (appliedToCurrent) {
        closeSheet();
      } else {
        final targetLabel = (parsed.filledHalfIsDark ?? !isDark)
            ? l10n.termPaletteDark
            : l10n.termPaletteLight;
        Toast.success('${installed.name} · $targetLabel');
      }
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    } finally {
      _paletteIoBusy = false;
    }
  }

  Future<void> _exportTermPalette({required bool isDark}) async {
    if (_paletteIoBusy) return;
    _paletteIoBusy = true;
    final palette = TerminalPalettes.resolve(setting, isDark: isDark);
    try {
      await exportTerminalPaletteFile(
        palette,
        share: (path) => Pfs.sharePaths(paths: [path], title: palette.name),
        cleanup: isMobile,
      );
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    } finally {
      _paletteIoBusy = false;
    }
  }

  Future<void> _deleteTermPalette(TerminalPalette palette) async {
    if (palette.builtin) return;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(libL10n.askContinue('${libL10n.delete} ${palette.name}')),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true) return;
    try {
      TerminalPalettes.removeCustom(setting, palette);
    } catch (e, s) {
      if (mounted) context.showErrSheet(e, s, l10n.termPalette);
    }
  }

  SettingsRow _buildSSHWakeLock() {
    final label = l10n.wakeLock;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(MingCute.lock_fill),
        title: Text(label),
        trailing: StoreSwitch(prop: setting.sshWakeLock),
      ),
    );
  }

  SettingsRow _buildRememberKeyPassphrase() {
    final label = l10n.rememberKeyPassphrase;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.key),
        title: TipText(label, l10n.rememberKeyPassphraseTip),
        trailing: StoreSwitch(
          prop: setting.rememberKeyPassphrase,
          // Off means none kept, not merely none added from now on. Off
          // before clearing, so a sync running now takes none after it.
          callback: (on) {
            if (on) return;
            setting.rememberKeyPassphrase.put(false);
            KeyPassphrases.clear();
          },
        ),
      ),
    );
  }

  SettingsRow _buildProgramStatusAlerts() {
    final label = l10n.programStatusAlerts;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(MingCute.notification_line),
        title: TipText(label, l10n.programStatusAlertsTip),
        trailing: StoreSwitch(prop: setting.programStatusAlerts),
      ),
      keywords: l10n.programStatusAlertsTip,
    );
  }

  SettingsRow _buildTermMetricsBar() {
    final label = l10n.termMetricsBar;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.speed_outlined),
        title: TipText(label, l10n.termMetricsBarTip),
        trailing: StoreSwitch(prop: setting.termMetricsBar),
      ),
      keywords: l10n.termMetricsBarTip,
    );
  }

  SettingsRow _buildLetterCache() {
    final label = l10n.letterCache;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Bootstrap.alphabet),
        title: TipText(label, '${l10n.letterCacheTip}\n${l10n.needRestart}'),
        trailing: StoreSwitch(prop: setting.letterCache),
      ),
      keywords: l10n.letterCacheTip,
    );
  }

  SettingsRow _buildSshBgImage() {
    final label = libL10n.image;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.image),
        title: Text(label),
        trailing: setting.sshBgImage.listenable().listenVal((val) {
          final name = val.getFileName();
          return Text(name ?? libL10n.empty, style: UIs.text15);
        }),
        onTap: () {
          final currentPath = setting.sshBgImage.fetch();
          final file = currentPath.isNotEmpty ? File(currentPath) : null;
          final hasPreview = file != null && file.existsSync();
          final scheme = Theme.of(context).colorScheme;
          context.showSheet(
            title: label,
            child: hasPreview
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      file,
                      height: 112,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  )
                : null,
            actions: [
              TextButton(
                onPressed: () async => await _pickBgImage(),
                child: Text(libL10n.file),
              ),
              if (currentPath.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    final old = setting.sshBgImage.fetch();
                    setting.sshBgImage.delete();
                    await _deleteBgImage(old);
                    _refreshApp(closeDialog: true);
                  },
                  child: Text(
                    libL10n.clear,
                    style: TextStyle(color: scheme.error),
                  ),
                ),
            ],
          );
        },
      ),
      keywords: libL10n.background,
    );
  }

  SettingsRow _buildSshBgOpacity() {
    return SettingsRow(
      libL10n.opacity,
      () => setting.sshBgImage.listenable().listenVal((path) {
        return SettingsDisabledScope(
          enabled: path.isNotEmpty,
          child: SettingsSliderTile(
            icon: Icons.opacity,
            label: libL10n.opacity,
            prop: setting.sshBgOpacity,
            min: 0.0,
            max: 1.0,
            step: 0.05,
            format: (v) => '${(v * 100).round()}%',
          ),
        );
      }),
      keywords: libL10n.background,
    );
  }

  SettingsRow _buildSshBlurRadius() {
    return SettingsRow(
      libL10n.blurRadius,
      () => setting.sshBgImage.listenable().listenVal((path) {
        return SettingsDisabledScope(
          enabled: path.isNotEmpty,
          child: SettingsSliderTile(
            icon: Icons.blur_on,
            label: libL10n.blurRadius,
            prop: setting.sshBlurRadius,
            min: 0.0,
            max: 50.0,
            step: 1.0,
            format: (v) => '${v.round()} px',
          ),
        );
      }),
      keywords: libL10n.background,
    );
  }

  SettingsRow _buildTmuxAutoToggle() {
    final label = l10n.tmuxAuto;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.terminal),
        title: TipText(label, l10n.tmuxAutoTip),
        trailing: StoreSwitch(prop: setting.tmuxAuto),
      ),
      keywords: 'tmux ${l10n.tmuxAutoTip}',
    );
  }

  SettingsRow _buildTmuxShowSelector() {
    final label = l10n.tmuxSessionSelector;
    return SettingsRow(
      label,
      () => setting.tmuxAuto.listenable().listenVal((autoEnabled) {
        return SettingsDisabledScope(
          enabled: autoEnabled,
          child: ListTile(
            leading: const Icon(Icons.list_alt),
            title: TipText(label, l10n.tmuxSessionSelectorTip),
            trailing: StoreSwitch(prop: setting.tmuxShowSelector),
          ),
        );
      }),
      keywords: 'tmux ${l10n.tmuxSessionSelectorTip}',
    );
  }

  SettingsRow _buildTmuxSessionName() {
    final label = l10n.tmuxDefaultSessionName;
    return SettingsRow(
      label,
      () => setting.tmuxAuto.listenable().listenVal((autoEnabled) {
        return setting.tmuxSessionName.listenable().listenVal((name) {
          final displayName = name.isEmpty ? 'server_box' : name;
          return SettingsDisabledScope(
            enabled: autoEnabled,
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(label),
              trailing: Text(displayName, style: UIs.text15),
              onTap: () => _showTmuxSessionNameDialog(name),
            ),
          );
        });
      }),
      keywords: 'tmux',
    );
  }

  Future<void> _showTmuxSessionNameDialog(String current) async {
    withTextFieldController((ctrl) async {
      ctrl.text = current;
      void onSave() {
        setting.tmuxSessionName.put(ctrl.text.trim());
        // `popSheet`: `context` here is the settings page's, and the dialog
        // is on the root navigator.
        context.popSheet();
      }

      await context.showSheet<bool>(
        title: l10n.tmuxSessionName,
        child: Input(
          controller: ctrl,
          autoFocus: true,
          hint: 'server_box',
          suggestion: false,
          onSubmitted: (_) => onSave(),
        ),
        actions: Btn.ok(onTap: onSave).toList,
      );
    });
  }

  SettingsRow _buildHostCertAuthorities() {
    final label = l10n.hostCertAuthorities;
    return SettingsRow(
      label,
      () => ListTile(
        leading: const Icon(Icons.verified_user_outlined),
        title: TipText(label, l10n.hostCertAuthoritiesTip),
        trailing: setting.sshHostCertAuthorities.listenable().listenVal(
          (list) => Text('${list.length}', style: UIs.text15),
        ),
        onTap: _showHostCertAuthorities,
      ),
      keywords: 'ssh certificate ca cert-authority known_hosts',
    );
  }

  Future<void> _showHostCertAuthorities() async {
    final prop = setting.sshHostCertAuthorities;
    await context.showSheet(
      title: l10n.hostCertAuthorities,
      child: SizedBox(
        width: 480,
        child: prop.listenable().listenVal((list) {
          if (list.isEmpty) {
            return Text(libL10n.empty, style: UIs.textGrey);
          }
          return ListView(
            shrinkWrap: true,
            children: [
              for (final (index, ca) in list.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_hostCertAuthorityLabel(ca)),
                  subtitle: Text(ca.hosts, style: UIs.textGrey),
                  trailing: IconButton(
                    tooltip: libL10n.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _removeHostCertAuthority(index, ca),
                  ),
                ),
            ],
          );
        }),
      ),
      actions: [
        Btn.text(text: libL10n.add, onTap: _addHostCertAuthority),
        Btn.ok(),
      ],
    );
  }

  /// The key's type and comment, which is how a person tells two apart.
  String _hostCertAuthorityLabel(HostCertAuthority ca) =>
      [ca.type, if (ca.comment.isNotEmpty) ca.comment].join(' ');

  /// Asked first, as forgetting a host key is: every host it vouches for
  /// goes back to the first-use prompt.
  Future<void> _removeHostCertAuthority(int index, HostCertAuthority ca) async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        libL10n.askContinue('${libL10n.delete} ${_hostCertAuthorityLabel(ca)}'),
      ),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true) return;
    final prop = setting.sshHostCertAuthorities;
    final list = [...prop.get()];
    // By position: the list may have changed while this was asked.
    if (index < list.length && list[index] == ca) {
      list.removeAt(index);
      prop.put(list);
    }
  }

  void _addHostCertAuthority() {
    withTextFieldController((keyCtrl) async {
      // Not a second `withTextFieldController`: it returns nothing to await,
      // so this callback would end at once and [keyCtrl] be disposed under an
      // open dialog.
      final hostsCtrl = TextEditingController(text: '*');
      try {
        // The dialog's own state, so nothing outlives it: a notifier disposed
        // when this returns would still be listened to through its exit
        // animation.
        String? keyError;
        String? hostsError;
        late StateSetter setErrors;
        void onSave() {
          final ca = HostCertAuthority.parse(
            keyCtrl.text,
            hosts: hostsCtrl.text,
          );
          final prop = setting.sshHostCertAuthorities;
          final list = prop.get();
          setErrors(() {
            keyError = ca.key == null
                ? l10n.hostCertAuthorityInvalid
                : list.any(ca.sameAs)
                ? l10n.hostCertAuthorityExists
                : null;
            hostsError = ca.hasHosts ? null : l10n.hostCertAuthorityNoHosts;
          });
          if (keyError != null || hostsError != null) return;
          prop.put([...list, ca]);
          context.popSheet();
        }

        await context.showSheet(
          title: libL10n.add,
          child: StatefulBuilder(
            builder: (context, setState) {
              setErrors = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Input(
                    controller: keyCtrl,
                    autoFocus: true,
                    label: libL10n.key,
                    hint: 'ssh-ed25519 AAAA... ca@example.com',
                    maxLines: 3,
                    suggestion: false,
                    errorText: keyError,
                  ),
                  Input(
                    controller: hostsCtrl,
                    label: libL10n.host,
                    hint: '*.example.com,!bastion.example.com',
                    suggestion: false,
                    errorText: hostsError,
                    onSubmitted: (_) => onSave(),
                  ),
                ],
              );
            },
          ),
          actions: Btn.ok(onTap: onSave).toList,
        );
      } finally {
        disposeAfterExit(hostsCtrl);
      }
    });
  }
}

Future<Uint8List> _readBoundedBytes(File file, int maxBytes) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in file.openRead(0, maxBytes + 1)) {
    builder.add(chunk);
    if (builder.length > maxBytes) {
      throw FormatException(l10n.termPaletteFileTooLarge);
    }
  }
  return builder.takeBytes();
}

/// Writes [palette] to a temporary directory, invokes [share] with the file
/// path, and deletes the temporary directory in `finally` when [cleanup] is
/// true (mobile, where the share sheet is finished by the time `sharePaths`
/// returns; on desktop the file manager reveals the file so it must outlive
/// the call) or when writing/sharing fails.
Future<void> exportTerminalPaletteFile(
  TerminalPalette palette, {
  required Future<void> Function(String path) share,
  required bool cleanup,
  Directory? tempRoot,
}) async {
  Directory? dir;
  var succeeded = false;
  try {
    dir = await (tempRoot ?? Directory.systemTemp).createTemp('sbx-palette-');
    final file = File(dir.path.joinPath('${palette.id}.json'));
    await file.writeAsString(TerminalPaletteCodec.toJsonString(palette));
    await share(file.path);
    succeeded = true;
  } finally {
    if ((cleanup || !succeeded) && dir != null) {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
