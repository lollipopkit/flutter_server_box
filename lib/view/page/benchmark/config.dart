import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bench.dart' as ffi;
import 'package:server_box/view/page/benchmark/estimate.dart';

typedef _ConfigKey = ({Object token, YabsOptions initial});

final _benchmarkConfigProvider = NotifierProvider.autoDispose
    .family<_BenchmarkConfigNotifier, _BenchmarkConfigStateData, _ConfigKey>(
      _BenchmarkConfigNotifier.new,
    );

final class _BenchmarkConfigStateData {
  const _BenchmarkConfigStateData({
    required this.options,
    this.advancedSeed = 0,
  });

  final YabsOptions options;
  final int advancedSeed;

  _BenchmarkConfigStateData copyWith({
    YabsOptions? options,
    int? advancedSeed,
  }) => _BenchmarkConfigStateData(
    options: options ?? this.options,
    advancedSeed: advancedSeed ?? this.advancedSeed,
  );
}

final class _BenchmarkConfigNotifier
    extends Notifier<_BenchmarkConfigStateData> {
  _BenchmarkConfigNotifier(this.key);

  final _ConfigKey key;

  @override
  _BenchmarkConfigStateData build() =>
      _BenchmarkConfigStateData(options: key.initial);

  void setOptions(YabsOptions options) {
    state = state.copyWith(options: options);
  }

  void update(YabsOptions Function(YabsOptions current) transform) {
    state = state.copyWith(options: transform(state.options));
  }

  void reset(YabsOptions options) {
    state = _BenchmarkConfigStateData(
      options: options,
      advancedSeed: state.advancedSeed + 1,
    );
  }
}

/// What a run will do, chosen before it starts.
///
/// Every phase yabs can run is a switch here, because each costs something only
/// the person paying for the server can weigh: gigabytes written to a disk,
/// tens of gigabytes of egress, or a public page on someone else's website
/// describing their machine. Defaults keep third-party disclosure off; turning
/// a sensitive option on surfaces an inline warning badge on the row itself.
class BenchmarkConfig extends ConsumerStatefulWidget {
  const BenchmarkConfig({
    super.key,
    required this.onStart,
    this.initial,
    this.busy = false,
  });

  /// The last run's options, which are the best guess at the next run's:
  /// somebody who turned Geekbench on once meant it.
  final YabsOptions? initial;

  final bool busy;
  final ValueChanged<YabsOptions> onStart;

  @override
  ConsumerState<BenchmarkConfig> createState() => _BenchmarkConfigState();
}

class _BenchmarkConfigState extends ConsumerState<BenchmarkConfig> {
  late final _ConfigKey _stateKey = (
    token: Object(),
    initial: widget.initial ?? const YabsOptions(),
  );
  late final _workDirCtrl = TextEditingController(
    text: (widget.initial ?? const YabsOptions()).workDir,
  );

  _BenchmarkConfigNotifier get _notifier =>
      ref.read(_benchmarkConfigProvider(_stateKey).notifier);

  static bool _hasCustomAdvanced(YabsOptions o) =>
      o.ipInfo || o.preferPrecompiledBinaries || o.workDir.trim().isNotEmpty;

  /// Matches `fl_lib`'s `Input` card geometry (`horizontal: 13`, icon 24 + gap 13)
  /// so every switch row, segmented selector, and input field shares one left edge.
  static const _rowLeft = 13.0;
  static const _iconSize = 24.0;
  static const _iconGap = 13.0;

  @override
  void didUpdateWidget(BenchmarkConfig oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) {
      final next = widget.initial ?? const YabsOptions();
      _workDirCtrl.text = next.workDir;
      Future.microtask(() {
        if (mounted) _notifier.reset(next);
      });
    }
  }

  @override
  void dispose() {
    _workDirCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_benchmarkConfigProvider(_stateKey));
    final estimate = BenchmarkEstimate(st.options);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CardX(
                        child: Column(
                          children: _buildPhaseRows(st.options, estimate),
                        ),
                      ),
                      UIs.height13,
                      _buildAdvancedGroup(st),
                      UIs.height13,
                      Center(
                        child: Text(
                          l10n.benchmarkUpstream(ffi.benchUpstreamVersion()),
                          style: UIs.text12Grey,
                        ),
                      ),
                      UIs.height13,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildFooter(scheme, st.options, estimate),
      ],
    );
  }
}

// --- Widgets ---

extension _Widgets on _BenchmarkConfigState {
  List<Widget> _buildPhaseRows(YabsOptions options, BenchmarkEstimate estimate) {
    return [
      _switchRow(
        title: libL10n.disk,
        subtitle: l10n.benchmarkDiskTip,
        value: options.disk,
        icon: Icons.storage,
        onChanged: (v) => _notifier.update((o) => o.copyWith(disk: v)),
      ),
      _divider(),
      _switchRow(
        title: libL10n.network,
        subtitle: l10n.benchmarkNetworkTip,
        value: options.network,
        icon: Icons.speed,
        onChanged: (v) => _notifier.update((o) => o.copyWith(network: v)),
      ),
      if (options.network) ...[
        _divider(),
        _switchRow(
          title: l10n.benchmarkReducedNetwork,
          subtitle: l10n.benchmarkReducedNetworkTip(
            estimate.trafficBytesWith(reduced: false).bytes2Str,
            estimate.trafficBytesWith(reduced: true).bytes2Str,
          ),
          value: options.reducedNetwork,
          icon: Icons.location_on_outlined,
          onChanged: (v) =>
              _notifier.update((o) => o.copyWith(reducedNetwork: v)),
        ),
      ],
      _divider(),
      _switchRow(
        title: 'CPU',
        subtitle: l10n.benchmarkCpuTip,
        value: options.cpu,
        icon: Icons.memory,
        warnBadge: options.cpu ? l10n.benchmarkPublicBadge : null,
        onChanged: (v) => _notifier.update((o) => o.copyWith(cpu: v)),
      ),
      if (options.cpu) ...[
        _divider(),
        _buildGeekbenchVersionRow(options),
      ],
    ];
  }

  Widget _buildGeekbenchVersionRow(YabsOptions options) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(
        left: _BenchmarkConfigState._rowLeft,
        right: 13,
        top: 9,
        bottom: 9,
      ),
      child: Row(
        children: [
          Icon(
            Icons.layers_outlined,
            size: _BenchmarkConfigState._iconSize,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: _BenchmarkConfigState._iconGap),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 9,
              runSpacing: 7,
              children: [
                Text(options.geekbenchVersion.label, style: UIs.text13),
                SegmentedTabs<GeekbenchVersion>(
                  trackColor: scheme.surfaceContainerHigh,
                  selected: options.geekbenchVersion,
                  segments: [
                    for (final v in GeekbenchVersion.values)
                      SegmentedTab(value: v, label: 'v${v.flagDigit}'),
                  ],
                  onSelected: (v) =>
                      _notifier.update((o) => o.copyWith(geekbenchVersion: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvancedGroup(_BenchmarkConfigStateData st) {
    final options = st.options;
    final activeSummary = [
      if (options.ipInfo) l10n.benchmarkIpInfo,
      if (options.preferPrecompiledBinaries) l10n.benchmarkPreferBin,
      if (options.workDir.trim().isNotEmpty) options.workDir.trim(),
    ].join(' · ');

    return ExpandableTile(
      key: ValueKey(('benchmark-advanced', st.advancedSeed)),
      leading: const Icon(Icons.tune),
      title: Text(l10n.benchmarkAdvanced),
      summary: activeSummary.isEmpty ? null : Text(activeSummary),
      initiallyExpanded: _BenchmarkConfigState._hasCustomAdvanced(options),
      children: [
        CardX(
          child: Column(
            children: [
              _switchRow(
                title: l10n.benchmarkIpInfo,
                subtitle: l10n.benchmarkIpInfoTip,
                value: options.ipInfo,
                icon: Icons.public,
                warnBadge: options.ipInfo ? l10n.benchmarkPlainHttpBadge : null,
                onChanged: (v) =>
                    _notifier.update((o) => o.copyWith(ipInfo: v)),
              ),
              _divider(),
              _switchRow(
                title: l10n.benchmarkPreferBin,
                subtitle: l10n.benchmarkPreferBinTip,
                value: options.preferPrecompiledBinaries,
                icon: Icons.download_outlined,
                onChanged: (v) => _notifier.update(
                  (o) => o.copyWith(preferPrecompiledBinaries: v),
                ),
              ),
            ],
          ),
        ),
        Input(
          key: const ValueKey('benchmark-work-dir-input'),
          controller: _workDirCtrl,
          icon: Icons.folder_outlined,
          label: l10n.benchmarkWorkDir,
          hint: l10n.benchmarkWorkDirTip,
          autoCorrect: false,
          suggestion: false,
          onChanged: (v) => _notifier.update((o) => o.copyWith(workDir: v)),
        ),
      ],
    );
  }

  /// Sticky cost estimate and primary Start action.
  Widget _buildFooter(
    ColorScheme scheme,
    YabsOptions options,
    BenchmarkEstimate estimate,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: Hairline.color(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Row(
                children: [
                  Expanded(child: _buildEstimateSummary(options, estimate)),
                  UIs.width13,
                  FilledButton.icon(
                    onPressed: widget.busy ? null : _onStart,
                    icon: widget.busy
                        ? const SizedLoading(
                            15,
                            padding: 0,
                            builder: SizedLoading.circularBuilder,
                          )
                        : const Icon(Icons.play_arrow, size: 18),
                    label: Text(libL10n.start),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEstimateSummary(
    YabsOptions options,
    BenchmarkEstimate estimate,
  ) {
    if (options.isSystemInfoOnly) {
      return Text(l10n.benchmarkNothingSelected, style: UIs.text12Grey);
    }
    return Wrap(
      spacing: 13,
      runSpacing: 5,
      children: [
        _chip(Icons.schedule, l10n.benchmarkEstimatedTime(estimate.minutes)),
        if (estimate.trafficBytes > 0)
          _chip(
            Icons.swap_vert,
            l10n.benchmarkEstimatedTraffic(estimate.trafficBytes.bytes2Str),
          ),
        if (estimate.requiredFreeBytes case final free?)
          _chip(
            Icons.sd_storage_outlined,
            '${libL10n.disk} ${free.bytes2Str}',
          ),
      ],
    );
  }

  Widget _chip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: UIs.textGrey.color),
        UIs.width7,
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: UIs.text12Grey.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _divider() => Divider(
    height: Hairline.thickness,
    thickness: Hairline.thickness,
    color: Hairline.color(context),
  );

  Widget _switchRow({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required IconData icon,
    String? warnBadge,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = warnBadge != null
        ? StatePalette.warn
        : (value ? scheme.primary : scheme.onSurfaceVariant);

    return ListTile(
      contentPadding: const EdgeInsets.only(
        left: _BenchmarkConfigState._rowLeft,
        right: 13,
      ),
      minLeadingWidth: _BenchmarkConfigState._iconSize,
      horizontalTitleGap: _BenchmarkConfigState._iconGap,
      leading: Icon(
        icon,
        size: _BenchmarkConfigState._iconSize,
        color: iconColor,
      ),
      title: Wrap(
        spacing: 7,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: UIs.text15),
          if (warnBadge != null) _warnPill(warnBadge),
        ],
      ),
      subtitle: Text(subtitle, style: UIs.text12Grey),
      trailing: SwitchX(value: value, onChanged: onChanged),
      onTap: () => onChanged(!value),
    );
  }

  Widget _warnPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: StatePalette.warn.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 12,
            color: StatePalette.warn,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: StatePalette.warn,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Actions ---

extension _Actions on _BenchmarkConfigState {
  void _onStart() {
    // Read from the controllers rather than from `options`: `onChanged` fires
    // per keystroke, and a field left focused has still been typed into.
    final current = ref.read(_benchmarkConfigProvider(_stateKey)).options;
    final options = current.copyWith(workDir: _workDirCtrl.text.trim());
    _notifier.setOptions(options);
    widget.onStart(options);
  }
}
