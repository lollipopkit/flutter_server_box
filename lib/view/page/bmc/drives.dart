import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/provider/bmc/bmc.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/common.dart';

const _unset = Object();

typedef _BmcDrivesKey = ({String targetId, String addr});

final class _BmcDrivesState {
  final StorageReport? report;
  final String? err;
  final bool loading;

  const _BmcDrivesState({this.report, this.err, this.loading = false});

  _BmcDrivesState copyWith({
    Object? report = _unset,
    Object? err = _unset,
    bool? loading,
  }) => _BmcDrivesState(
    report: identical(report, _unset) ? this.report : report as StorageReport?,
    err: identical(err, _unset) ? this.err : err as String?,
    loading: loading ?? this.loading,
  );
}

final _bmcDrivesProvider = NotifierProvider.autoDispose
    .family<_BmcDrivesNotifier, _BmcDrivesState, _BmcDrivesKey>(
      _BmcDrivesNotifier.new,
    );

final class _BmcDrivesNotifier extends Notifier<_BmcDrivesState> {
  _BmcDrivesNotifier(this._key);
  final _BmcDrivesKey _key;

  var _read = 0;

  @override
  _BmcDrivesState build() {
    Future.microtask(load);
    return const _BmcDrivesState(loading: true);
  }

  Future<void> load() async {
    if (!ref.mounted) return;
    final read = ++_read;
    state = state.copyWith(loading: true, err: null);
    try {
      final report = await ref.read(bmcProvider(_key.targetId).notifier).storage();
      if (!ref.mounted || read != _read) return;
      final currentAddr =
          (ref.read(bmcTargetsProvider).targets[_key.targetId]?.addr ?? _key.addr)
              .trim();
      if (currentAddr != _key.addr) return;
      state = state.copyWith(report: report, loading: false);
    } catch (e) {
      if (!ref.mounted || read != _read) return;
      final currentAddr =
          (ref.read(bmcTargetsProvider).targets[_key.targetId]?.addr ?? _key.addr)
              .trim();
      if (currentAddr != _key.addr) return;
      state = state.copyWith(err: bmcErrorText(e), loading: false);
    }
  }
}

/// The drives the BMC sees, whatever the host OS is doing: the ones to look
/// at first.
final class BmcDrivesPage extends ConsumerWidget {
  final BmcTargetRequiredArgs args;

  const BmcDrivesPage({super.key, required this.args});

  static const route = AppRouteArg<void, BmcTargetRequiredArgs>(
    page: BmcDrivesPage.new,
    path: '/server/bmc/drives',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final targetId = args.target.id;
    final target = ref.watch(
      bmcTargetsProvider.select((s) => s.targets[targetId] ?? args.target),
    );
    final currentAddr = target.addr.trim();
    // Watched so the session lives while this page does.
    ref.watch(bmcProvider(targetId).select((s) => s.hasData));
    final key = (targetId: targetId, addr: currentAddr);
    final s = ref.watch(_bmcDrivesProvider(key));
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: l10n.bmcDrives, down: target.name),
        actions: [
          Btn.icon(
            text: libL10n.refresh,
            icon: const Icon(Icons.refresh),
            onTap: s.loading
                ? null
                : () => ref.read(_bmcDrivesProvider(key).notifier).load(),
          ),
        ],
      ),
      body: _buildBody(s),
    );
  }

  Widget _buildBody(_BmcDrivesState s) {
    final report = s.report;
    if (report == null) {
      return Center(
        child: s.err == null
            ? SizedLoading.medium
            : Padding(
                padding: const EdgeInsets.all(17),
                child: Text(s.err!, textAlign: TextAlign.center),
              ),
      );
    }
    if (report.unsupported) return Center(child: Text(l10n.bmcNoStorage));
    if (report.drives.isEmpty && s.err == null) {
      return Center(child: Text(libL10n.empty));
    }
    // Failing first: what anyone opens this for.
    final drives = [
      ...report.drives.where((d) => d.needsAttention),
      ...report.drives.where((d) => !d.needsAttention),
    ];
    return ListView(
      padding: const EdgeInsets.only(bottom: 17),
      children: [
        // The last answer, and why it may be old.
        if (s.err != null) _buildNotice(s.err!, bad: true),
        for (final d in drives) _buildDrive(d),
        if (report.truncated) _buildNotice(l10n.bmcDrivesTruncated),
      ],
    );
  }

  Widget _buildNotice(String text, {bool bad = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
    child: Text(
      text,
      style: bad ? const TextStyle(color: Colors.red) : UIs.text12Grey,
      textAlign: TextAlign.center,
    ),
  );

  Widget _buildDrive(Drive d) {
    final color = d.needsAttention
        ? bmcHealthColor(d.health) ?? Colors.red
        : null;
    final life = d.lifeLeftPercent;
    final sub = [
      d.capacityBytes?.bytes2Str,
      d.mediaType,
      d.protocol,
      if (life != null) '${life.toStringAsFixed(0)}%',
      d.controller,
      d.serial,
    ].nonNulls.where((s) => s.isNotEmpty).join(' · ');
    return ListTile(
      leading: Icon(
        d.mediaType == 'SSD' ? Icons.sd_storage : Icons.storage,
        color: color,
      ),
      title: Text(d.model ?? d.name ?? libL10n.unknown),
      subtitle: sub.isEmpty ? null : Text(sub, style: UIs.text12Grey),
      trailing: switch ((d.failurePredicted, d.health, d.state)) {
        (true, _, _) => Icon(Icons.warning, color: color),
        (_, final health?, _) => Text(health, style: TextStyle(color: color)),
        (_, _, final state?) => Text(state, style: UIs.text12Grey),
        _ => null,
      },
    );
  }
}
