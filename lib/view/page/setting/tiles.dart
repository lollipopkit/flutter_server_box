import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  static const _values = [0, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  static String _display(int val) =>
      val == 0 ? libL10n.manual : '$val ${l10n.second}';

  @override
  Widget build(BuildContext context) {
    return SettingsIntSliderTile(
      icon: Icons.timer_outlined,
      label: l10n.updateServerStatusInterval,
      prop: Stores.setting.serverStatusUpdateInterval,
      values: _values,
      presets: const [0, 3, 5, 10],
      format: _display,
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

final _sliderDragProvider = NotifierProvider.autoDispose
    .family<_SliderDragNotifier, double?, String>(_SliderDragNotifier.new);

final class _SliderDragNotifier extends Notifier<double?> {
  _SliderDragNotifier(this.propKey);

  final String propKey;

  @override
  double? build() => null;

  void setDragging(double? value) => state = value;
}

final _intSliderDragProvider = NotifierProvider.autoDispose
    .family<_IntSliderDragNotifier, int?, String>(_IntSliderDragNotifier.new);

final class _IntSliderDragNotifier extends Notifier<int?> {
  _IntSliderDragNotifier(this.propKey);

  final String propKey;

  @override
  int? build() => null;

  void setDragging(int? value) => state = value;
}

/// Inline slider setting with live formatted value, optional quick presets,
/// and tap-to-type exact value fallback.
final class SettingsSliderTile extends ConsumerWidget {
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

  double _snap(double value) {
    final clamped = value.clamp(min, max);
    final s = step;
    if (s == null || s <= 0) return clamped;
    final steps = ((clamped - min) / s).round();
    final snapped = min + steps * s;
    return double.parse(snapped.toStringAsFixed(4)).clamp(min, max);
  }

  void _commit(double value) {
    prop.put(value);
    onCommitted?.call(value);
  }

  Future<void> _openExactDialog(BuildContext context, double current) async {
    final range = exactRange ?? (min: min, max: max);
    final ctrl = TextEditingController(text: current.toString());
    void onSave() {
      if (!context.mounted) return;
      final parsed = double.tryParse(ctrl.text.trim());
      if (parsed == null || !SettingRange.contains(range, parsed)) {
        Toast.error('${libL10n.invalid}: ${ctrl.text.trim()}');
        return;
      }
      _commit(parsed);
      context.popSheet();
    }

    await context.showSheet<void>(
      title: label,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          autoFocus: true,
          type: const TextInputType.numberWithOptions(decimal: true),
          hint: '${range.min} – ${range.max}',
          icon: icon,
          suggestion: false,
          onSubmitted: (_) => onSave(),
        ),
      ),
      actions: Btn.ok(onTap: onSave).toList,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dragging = ref.watch(_sliderDragProvider(prop.key));
    final notifier = ref.read(_sliderDragProvider(prop.key).notifier);
    final rawDivisions = step == null || step! <= 0
        ? null
        : ((max - min) / step!).round();
    final divisions = rawDivisions != null && rawDivisions > 0
        ? rawDivisions
        : null;

    return ValBuilder(
      listenable: prop.listenable(),
      builder: (stored) {
        final shown = dragging ?? stored;
        final sliderVal = shown.clamp(min, max);
        return _SliderTileChrome(
          icon: icon,
          label: label,
          tip: tip,
          valueText: format(shown),
          onTapValue: () => _openExactDialog(context, stored),
          sliderValue: sliderVal,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: (v) => notifier.setDragging(_snap(v)),
          onChangeEnd: (v) {
            final next = _snap(v);
            notifier.setDragging(null);
            _commit(next);
          },
          presets: [
            for (final preset in presets)
              (
                label: format(preset),
                selected: (shown - preset).abs() < 0.001,
                onTap: () {
                  notifier.setDragging(null);
                  _commit(preset);
                },
              ),
          ],
        );
      },
    );
  }
}

/// Inline discrete integer slider with live formatted value, quick presets,
/// and tap-to-pick sheet fallback (e.g. update interval, max retries).
final class SettingsIntSliderTile extends ConsumerWidget {
  const SettingsIntSliderTile({
    super.key,
    required this.icon,
    required this.label,
    required this.prop,
    required this.values,
    required this.format,
    this.tip,
    this.presets = const [],
    this.onCommitted,
  }) : assert(values.length >= 2);

  final IconData icon;
  final String label;
  final String? tip;
  final SqlitePropDefault<int> prop;
  final List<int> values;
  final String Function(int value) format;
  final List<int> presets;
  final ValueChanged<int>? onCommitted;

  int _indexFor(int value) {
    final exact = values.indexOf(value);
    if (exact != -1) return exact;
    var bestIdx = 0;
    var bestDist = (values.first - value).abs();
    for (var i = 1; i < values.length; i++) {
      final dist = (values[i] - value).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  int _valueAt(double sliderPos) {
    final idx = sliderPos.round().clamp(0, values.length - 1);
    return values[idx];
  }

  void _commit(int value) {
    prop.put(value);
    onCommitted?.call(value);
  }

  Future<void> _openPicker(BuildContext context, int current) async {
    final selected = await context.showPickSingleSheet(
      title: label,
      items: values,
      initial: current,
      display: format,
    );
    if (selected != null) _commit(selected);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dragging = ref.watch(_intSliderDragProvider(prop.key));
    final notifier = ref.read(_intSliderDragProvider(prop.key).notifier);
    final maxIdx = (values.length - 1).toDouble();
    return ValBuilder(
      listenable: prop.listenable(),
      builder: (stored) {
        final shown = dragging ?? stored;
        final sliderIdx = _indexFor(shown).toDouble();
        return _SliderTileChrome(
          icon: icon,
          label: label,
          tip: tip,
          valueText: format(shown),
          onTapValue: () => _openPicker(context, stored),
          sliderValue: sliderIdx,
          min: 0,
          max: maxIdx,
          divisions: values.length - 1,
          onChanged: (v) => notifier.setDragging(_valueAt(v)),
          onChangeEnd: (v) {
            final next = _valueAt(v);
            notifier.setDragging(null);
            _commit(next);
          },
          presets: [
            for (final preset in presets)
              (
                label: format(preset),
                selected: shown == preset,
                onTap: () {
                  notifier.setDragging(null);
                  _commit(preset);
                },
              ),
          ],
        );
      },
    );
  }
}

final class _SliderTileChrome extends StatelessWidget {
  const _SliderTileChrome({
    required this.icon,
    required this.label,
    required this.tip,
    required this.valueText,
    required this.onTapValue,
    required this.sliderValue,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
    required this.onChangeEnd,
    required this.presets,
  });

  final IconData icon;
  final String label;
  final String? tip;
  final String valueText;
  final VoidCallback onTapValue;
  final double sliderValue;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final List<({String label, bool selected, VoidCallback onTap})> presets;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 22),
              const SizedBox(width: 11),
              Expanded(
                child: tip == null
                    ? Text(label, style: UIs.text15)
                    : TipText(label, tip!),
              ),
              Semantics(
                button: true,
                label: '$label: $valueText',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onTapValue,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      valueText,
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
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 15),
              ),
              child: Slider(
                value: sliderValue,
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ),
          if (presets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 33, top: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final preset in presets)
                    _PresetChip(
                      label: preset.label,
                      selected: preset.selected,
                      onTap: preset.onTap,
                    ),
                ],
              ),
            ),
        ],
      ),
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
