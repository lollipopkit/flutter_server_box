import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/motion.dart';
import 'package:server_box/data/res/build_data.dart';
import 'package:server_box/data/res/setting_range.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';

/// Rows shared by Settings and the intro. Each picks from a list (a sheet on a
/// phone) and shows the value it holds.

final class LocaleTile extends StatelessWidget {
  const LocaleTile({super.key});

  @override
  Widget build(BuildContext context) {
    final label = libL10n.language;
    final prop = Stores.setting.locale;
    return ListTile(
      leading: const Icon(IonIcons.language),
      title: Text(label),
      onTap: () async {
        final selected = await context.showPickSingleSheet(
          title: label,
          items: AppLocalizations.supportedLocales,
          display: (p0) => p0.nativeName,
          initial: prop.fetch().toLocale,
        );
        if (selected == null) return;
        prop.put(selected.code);
        // The picker has closed already; `notify` applies the language.
        unawaited(RNodes.app.notify());
      },
      trailing: ListenBuilder(
        listenable: prop.listenable(),
        builder: () => Text(context.localeNativeName, style: UIs.text15),
      ),
    );
  }
}

/// The installed version against the newest, a tap to check now, and the
/// switch for checking at launch.
final class CheckUpdateTile extends StatelessWidget {
  const CheckUpdateTile({super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.update),
      title: Text(libL10n.checkUpdate),
      subtitle: ValBuilder(
        listenable: AppUpdateIface.newestBuild,
        builder: (val) {
          final display = switch (val) {
            null => libL10n.versionUnknownUpdate(BuildData.build),
            _ when val > BuildData.build => libL10n.versionHasUpdate(val),
            _ => libL10n.versionUpdated(BuildData.build),
          };
          return Text(display, style: UIs.textGrey);
        },
      ),
      onTap: () => Fns.throttle(
        () => AppUpdateIface.doUpdate(
          context: context,
          build: BuildData.build,
          githubReleasesUrl: Urls.githubReleasesApi,
          storeUrl: Urls.appStore,
          force: BuildMode.isDebug,
        ),
      ),
      trailing: StoreSwitch(prop: Stores.setting.autoCheckAppUpdate),
    );
  }
}

/// How often a server's status is fetched; 0 is by hand.
final class UpdateIntervalTile extends StatelessWidget {
  const UpdateIntervalTile({super.key});

  static String _display(int val) =>
      val == 0 ? libL10n.manual : '$val ${l10n.second}';

  @override
  Widget build(BuildContext context) {
    final label = l10n.updateServerStatusInterval;
    final prop = Stores.setting.serverStatusUpdateInterval;
    return ListTile(
      leading: const Icon(Icons.timer_outlined),
      title: Text(label),
      onTap: () async {
        final val = await context.showPickSingleSheet(
          title: label,
          items: [0, for (var i = 2; i <= 10; i++) i],
          initial: prop.fetch(),
          display: _display,
        );
        if (val != null) prop.put(val);
      },
      trailing: ValBuilder(
        listenable: prop.listenable(),
        builder: (val) => Text(_display(val), style: UIs.text15),
      ),
    );
  }
}

/// Over the device's own "reduce motion", in either direction — see
/// `AppMotion`.
final class MotionPrefTile extends StatelessWidget {
  const MotionPrefTile({super.key});

  static String _name(MotionPref pref) => switch (pref) {
    MotionPref.system => libL10n.followSystem,
    MotionPref.reduce => libL10n.enabled,
    MotionPref.full => libL10n.disabled,
  };

  @override
  Widget build(BuildContext context) {
    final label = l10n.reduceMotion;
    final prop = Stores.setting.motionPref;
    return ListTile(
      leading: const Icon(Icons.animation),
      title: Text(label),
      onTap: () async {
        final selected = await context.showPickSingleSheet(
          title: label,
          items: MotionPref.values,
          display: _name,
          initial: prop.fetch(),
        );
        if (selected != null) prop.put(selected);
      },
      trailing: ValBuilder(
        listenable: prop.listenable(),
        builder: (pref) => Text(_name(pref), style: UIs.text15),
      ),
    );
  }
}

/// Inline slider setting with live formatted value, optional quick presets,
/// and tap-to-type exact value fallback.
final class SettingsSliderTile extends StatefulWidget {
  const SettingsSliderTile({
    super.key,
    required this.icon,
    required this.label,
    required this.prop,
    required this.min,
    required this.max,
    required this.format,
    this.tip,
    this.step,
    this.presets = const [],
    this.exactRange,
    this.onCommitted,
  });

  final IconData icon;
  final String label;
  final String? tip;
  final SqlitePropDefault<double> prop;
  final double min;
  final double max;
  final double? step;
  final String Function(double value) format;
  final List<double> presets;
  final ({num min, num max})? exactRange;
  final ValueChanged<double>? onCommitted;

  @override
  State<SettingsSliderTile> createState() => _SettingsSliderTileState();
}

final class _SettingsSliderTileState extends State<SettingsSliderTile> {
  double? _dragging;

  double _snap(double value) {
    final clamped = value.clamp(widget.min, widget.max);
    final step = widget.step;
    if (step == null || step <= 0) return clamped;
    final steps = ((clamped - widget.min) / step).round();
    final snapped = widget.min + steps * step;
    return double.parse(snapped.toStringAsFixed(4)).clamp(widget.min, widget.max);
  }

  void _commit(double value) {
    widget.prop.put(value);
    widget.onCommitted?.call(value);
  }

  Future<void> _openExactDialog(double current) async {
    final range = widget.exactRange ?? (min: widget.min, max: widget.max);
    final ctrl = TextEditingController(text: current.toString());
    void onSave() {
      if (!mounted) return;
      final parsed = double.tryParse(ctrl.text.trim());
      if (parsed == null || !SettingRange.contains(range, parsed)) {
        Toast.error('${libL10n.invalid}: ${ctrl.text.trim()}');
        return;
      }
      _commit(parsed);
      context.popSheet();
    }

    await context.showSheet<void>(
      title: widget.label,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          autoFocus: true,
          type: const TextInputType.numberWithOptions(decimal: true),
          hint: '${range.min} – ${range.max}',
          icon: widget.icon,
          suggestion: false,
          onSubmitted: (_) => onSave(),
        ),
      ),
      actions: Btn.ok(onTap: onSave).toList,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawDivisions = widget.step == null || widget.step! <= 0
        ? null
        : ((widget.max - widget.min) / widget.step!).round();
    final divisions = rawDivisions != null && rawDivisions > 0
        ? rawDivisions
        : null;

    return ValBuilder(
      listenable: widget.prop.listenable(),
      builder: (stored) {
        final shown = _dragging ?? stored;
        final sliderVal = shown.clamp(widget.min, widget.max);
        return Padding(
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(widget.icon, size: 22),
                  const SizedBox(width: 11),
                  Expanded(
                    child: widget.tip == null
                        ? Text(widget.label, style: UIs.text15)
                        : TipText(widget.label, widget.tip!),
                  ),
                  Semantics(
                    button: true,
                    label: '${widget.label}: ${widget.format(shown)}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => _openExactDialog(stored),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          widget.format(shown),
                          style: UIs.text15.copyWith(
                            color: scheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 26),
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 15,
                    ),
                  ),
                  child: Slider(
                    value: sliderVal,
                    min: widget.min,
                    max: widget.max,
                    divisions: divisions,
                    onChanged: (v) => setState(() => _dragging = _snap(v)),
                    onChangeEnd: (v) {
                      final next = _snap(v);
                      setState(() => _dragging = null);
                      _commit(next);
                    },
                  ),
                ),
              ),
              if (widget.presets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 33, top: 2),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final preset in widget.presets)
                        _PresetChip(
                          label: widget.format(preset),
                          selected: (shown - preset).abs() < 0.001,
                          onTap: () {
                            setState(() => _dragging = null);
                            _commit(preset);
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: selected ? scheme.secondaryContainer : Colors.transparent,
            border: Border.all(
              color: selected
                  ? Colors.transparent
                  : scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
              color: selected
                  ? scheme.onSecondaryContainer
                  : scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
