// ignore_for_file: invalid_use_of_protected_member

import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/src/rust/api/bench.dart' as ffi;
import 'package:server_box/view/page/benchmark/estimate.dart';

/// What a run will do, chosen before it starts.
///
/// Every phase yabs can run is a switch here, because each costs something only
/// the person paying for the server can weigh: gigabytes written to a disk,
/// tens of gigabytes of egress, or a public page on someone else's website
/// describing their machine. Defaults keep third-party disclosure off; turning
/// a sensitive option on surfaces an inline warning badge on the row itself.
class BenchmarkConfig extends StatefulWidget {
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
  State<BenchmarkConfig> createState() => _BenchmarkConfigState();
}

class _BenchmarkConfigState extends State<BenchmarkConfig> {
  late var _options = widget.initial ?? const YabsOptions();
  late final _workDirCtrl = TextEditingController(text: _options.workDir);
  late var _advancedExpanded = _hasCustomAdvanced(_options);

  static bool _hasCustomAdvanced(YabsOptions o) =>
      o.ipInfo || o.preferPrecompiledBinaries || o.workDir.trim().isNotEmpty;

  /// One left edge for the icons, one for everything written.
  ///
  /// Pinned here rather than left to `ListTile`'s defaults because this column
  /// mixes switches, a segmented selector and a text field.
  static const _rowLeft = 17.0;
  static const _iconSize = 24.0;
  static const _iconGap = 16.0;

  /// The icon column, left empty for sub-options so their text lands on the
  /// exact same left edge as parent titles.
  static const _noIcon = SizedBox(width: _iconSize);

  @override
  void didUpdateWidget(BenchmarkConfig oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) {
      _options = widget.initial ?? const YabsOptions();
      _workDirCtrl.text = _options.workDir;
      _advancedExpanded = _hasCustomAdvanced(_options);
    }
  }

  @override
  void dispose() {
    _workDirCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final estimate = BenchmarkEstimate(_options);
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
                        child: Column(children: _buildPhaseRows(estimate)),
                      ),
                      UIs.height13,
                      CardX(
                        child: Column(children: _buildAdvancedCard(scheme)),
                      ),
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
        _buildFooter(scheme, estimate),
      ],
    );
  }
}

// --- Widgets ---

extension _Widgets on _BenchmarkConfigState {
  List<Widget> _buildPhaseRows(BenchmarkEstimate estimate) {
    return [
      _switch(
        title: libL10n.disk,
        subtitle: l10n.benchmarkDiskTip,
        value: _options.disk,
        icon: Icons.storage,
        onChanged: (v) => setState(() => _options = _options.copyWith(disk: v)),
      ),
      _divider(),
      _switch(
        title: libL10n.network,
        subtitle: l10n.benchmarkNetworkTip,
        value: _options.network,
        icon: Icons.speed,
        onChanged: (v) =>
            setState(() => _options = _options.copyWith(network: v)),
      ),
      if (_options.network) ...[
        _divider(),
        _switch(
          title: l10n.benchmarkReducedNetwork,
          subtitle: l10n.benchmarkReducedNetworkTip(
            estimate.trafficBytesWith(reduced: false).bytes2Str,
            estimate.trafficBytesWith(reduced: true).bytes2Str,
          ),
          value: _options.reducedNetwork,
          onChanged: (v) =>
              setState(() => _options = _options.copyWith(reducedNetwork: v)),
        ),
      ],
      _divider(),
      _switch(
        title: 'CPU',
        subtitle: l10n.benchmarkCpuTip,
        value: _options.cpu,
        icon: Icons.memory,
        warnBadge: _options.cpu ? l10n.benchmarkPublicBadge : null,
        onChanged: (v) => setState(() => _options = _options.copyWith(cpu: v)),
      ),
      if (_options.cpu) ...[
        _divider(),
        _buildGeekbenchVersionRow(),
      ],
    ];
  }

  Widget _buildGeekbenchVersionRow() {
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
          _BenchmarkConfigState._noIcon,
          const SizedBox(width: _BenchmarkConfigState._iconGap),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 9,
              runSpacing: 7,
              children: [
                Text(_options.geekbenchVersion.label, style: UIs.text13),
                SegmentedTabs<GeekbenchVersion>(
                  trackColor: scheme.surfaceContainerHigh,
                  selected: _options.geekbenchVersion,
                  segments: [
                    for (final v in GeekbenchVersion.values)
                      SegmentedTab(value: v, label: 'v${v.flagDigit}'),
                  ],
                  onSelected: (v) => setState(
                    () => _options = _options.copyWith(geekbenchVersion: v),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildAdvancedCard(ColorScheme scheme) {
    final activeSummary = [
      if (_options.ipInfo) l10n.benchmarkIpInfo,
      if (_options.preferPrecompiledBinaries) l10n.benchmarkPreferBin,
      if (_options.workDir.trim().isNotEmpty) _options.workDir.trim(),
    ].join(' · ');

    return [
      InkWell(
        key: const ValueKey('benchmark-advanced-toggle'),
        onTap: () => setState(() => _advancedExpanded = !_advancedExpanded),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _BenchmarkConfigState._rowLeft,
            vertical: 13,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.benchmarkAdvanced,
                  style: UIs.text13.copyWith(
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (activeSummary.isNotEmpty && !_advancedExpanded)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: Text(
                      activeSummary,
                      style: UIs.text12Grey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              Icon(
                _advancedExpanded
                    ? Icons.keyboard_arrow_down
                    : Icons.keyboard_arrow_right,
                size: 19,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
      if (_advancedExpanded) ...[
        _divider(),
        _switch(
          title: l10n.benchmarkIpInfo,
          subtitle: l10n.benchmarkIpInfoTip,
          value: _options.ipInfo,
          icon: Icons.public,
          warnBadge: _options.ipInfo ? l10n.benchmarkPlainHttpBadge : null,
          onChanged: (v) =>
              setState(() => _options = _options.copyWith(ipInfo: v)),
        ),
        _divider(),
        _switch(
          title: l10n.benchmarkPreferBin,
          subtitle: l10n.benchmarkPreferBinTip,
          value: _options.preferPrecompiledBinaries,
          icon: Icons.download_outlined,
          onChanged: (v) => setState(
            () => _options = _options.copyWith(preferPrecompiledBinaries: v),
          ),
        ),
        _divider(),
        _textField(
          controller: _workDirCtrl,
          label: l10n.benchmarkWorkDir,
          hint: l10n.benchmarkWorkDirTip,
          icon: Icons.folder_outlined,
          onChanged: (v) =>
              setState(() => _options = _options.copyWith(workDir: v)),
        ),
      ],
    ];
  }

  /// Sticky cost estimate and primary Start action.
  Widget _buildFooter(ColorScheme scheme, BenchmarkEstimate estimate) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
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
                  Expanded(child: _buildEstimateSummary(estimate)),
                  UIs.width13,
                  FilledButton.icon(
                    onPressed: widget.busy ? null : _onStart,
                    icon: widget.busy
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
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

  Widget _buildEstimateSummary(BenchmarkEstimate estimate) {
    if (_options.isSystemInfoOnly) {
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

  Widget _divider() {
    final scheme = Theme.of(context).colorScheme;
    return Divider(
      height: 1,
      thickness: 1,
      color: scheme.outlineVariant.withValues(alpha: 0.35),
    );
  }

  Widget _switch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    IconData? icon,
    String? warnBadge,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = warnBadge != null
        ? StatePalette.warn
        : (value ? scheme.primary : scheme.onSurfaceVariant);

    return SwitchListTile(
      contentPadding: const EdgeInsets.only(
        left: _BenchmarkConfigState._rowLeft,
        right: 13,
      ),
      minLeadingWidth: _BenchmarkConfigState._iconSize,
      horizontalTitleGap: _BenchmarkConfigState._iconGap,
      secondary: icon == null
          ? _BenchmarkConfigState._noIcon
          : Icon(icon, size: _BenchmarkConfigState._iconSize, color: iconColor),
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
      value: value,
      onChanged: onChanged,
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

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required ValueChanged<String> onChanged,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(
        left: _BenchmarkConfigState._rowLeft,
        right: 13,
        top: 7,
        bottom: 13,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: SizedBox(
              width: _BenchmarkConfigState._iconSize,
              child: icon == null
                  ? null
                  : Icon(icon, size: _BenchmarkConfigState._iconSize),
            ),
          ),
          const SizedBox(width: _BenchmarkConfigState._iconGap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: UIs.text15),
                const SizedBox(height: 5),
                TextField(
                  key: const ValueKey('benchmark-work-dir-input'),
                  controller: controller,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: onChanged,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: UIs.text12Grey,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 10,
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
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
    // Read from the controllers rather than from `_options`: `onChanged` fires
    // per keystroke, and a field left focused has still been typed into.
    final options = _options.copyWith(workDir: _workDirCtrl.text.trim());
    setState(() => _options = options);
    widget.onStart(options);
  }
}
