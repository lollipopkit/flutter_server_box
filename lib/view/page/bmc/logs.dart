import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/provider/bmc/bmc.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/src/rust/api/bmc.dart';
import 'package:server_box/view/page/bmc/common.dart';

const _unset = Object();

typedef _BmcEndpoint = ({String addr, String? credId, String? certSha256});

typedef _BmcLogsKey = ({
  String targetId,
  String addr,
  String? credId,
  String? certSha256,
  int gen,
});

_BmcEndpoint _endpointOf(BmcTarget t) => (
  addr: t.addr.trim(),
  credId: t.credId,
  certSha256: t.certSha256,
);

final class _BmcLogsState {
  final List<LogService>? services;
  final LogService? picked;
  final LogPage? page;
  final String? err;
  final bool loading;

  const _BmcLogsState({
    this.services,
    this.picked,
    this.page,
    this.err,
    this.loading = false,
  });

  _BmcLogsState copyWith({
    Object? services = _unset,
    Object? picked = _unset,
    Object? page = _unset,
    Object? err = _unset,
    bool? loading,
  }) => _BmcLogsState(
    services: identical(services, _unset)
        ? this.services
        : services as List<LogService>?,
    picked: identical(picked, _unset) ? this.picked : picked as LogService?,
    page: identical(page, _unset) ? this.page : page as LogPage?,
    err: identical(err, _unset) ? this.err : err as String?,
    loading: loading ?? this.loading,
  );
}

final _bmcLogsProvider = NotifierProvider.autoDispose
    .family<_BmcLogsNotifier, _BmcLogsState, _BmcLogsKey>(_BmcLogsNotifier.new);

final class _BmcLogsNotifier extends Notifier<_BmcLogsState> {
  _BmcLogsNotifier(this._key);
  final _BmcLogsKey _key;

  /// Rises on every read, so a slow answer for a previous log is dropped.
  var _read = 0;

  BmcNotifier get _bmc => ref.read(bmcProvider(_key.targetId).notifier);

  bool _isCurrent() {
    if (!ref.mounted) return false;
    final target = ref.read(bmcTargetsProvider).targets[_key.targetId];
    if (target != null) {
      final ep = _endpointOf(target);
      if (ep.addr != _key.addr ||
          ep.credId != _key.credId ||
          ep.certSha256 != _key.certSha256) {
        return false;
      }
    }
    return _bmc.endpointGeneration == _key.gen;
  }

  @override
  _BmcLogsState build() {
    Future.microtask(loadServices);
    return const _BmcLogsState(loading: true);
  }

  Future<void> loadServices() async {
    if (!_isCurrent()) return;
    final read = ++_read;
    state = state.copyWith(loading: true, err: null);
    try {
      final services = await _bmc.logServices();
      if (!_isCurrent() || read != _read) return;
      state = state.copyWith(services: services, loading: false);
      if (services.isNotEmpty) await pick(services.first);
    } catch (e) {
      if (!_isCurrent() || read != _read) return;
      state = state.copyWith(err: bmcErrorText(e), loading: false);
    }
  }

  /// Reads [service]. [keep] leaves what is shown up while it is read again,
  /// so a refresh that fails leaves the entries it has, with the reason.
  Future<void> pick(LogService service, {bool keep = false}) async {
    if (!_isCurrent()) return;
    final read = ++_read;
    state = state.copyWith(
      picked: service,
      page: keep ? state.page : null,
      err: null,
      loading: true,
    );
    try {
      final page = await _bmc.logEntries(service, expectedGeneration: _key.gen);
      if (!_isCurrent() || read != _read) return;
      state = state.copyWith(page: page, loading: false);
    } catch (e) {
      if (!_isCurrent() || read != _read) return;
      state = state.copyWith(err: bmcErrorText(e), loading: false);
    }
  }

  Future<void> reload() async {
    final picked = state.picked;
    if (state.services == null || picked == null || !_isCurrent()) {
      return loadServices();
    }
    await pick(picked, keep: true);
  }
}

/// The logs a BMC keeps — the machine's event log first, then the BMC's own —
/// one at a time, newest entry first.
final class BmcLogsPage extends ConsumerWidget {
  final BmcTargetRequiredArgs args;

  const BmcLogsPage({super.key, required this.args});

  static const route = AppRouteArg<void, BmcTargetRequiredArgs>(
    page: BmcLogsPage.new,
    path: '/server/bmc/logs',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(
      bmcTargetsProvider.select(
        (s) => s.targets[args.target.id] ?? args.target,
      ),
    );
    // Watched so the session lives while this page does and rebuilds whenever
    // the underlying notifier reconnects (e.g. shared credential rotation).
    ref.watch(bmcProvider(target.id));
    final bmc = ref.read(bmcProvider(target.id).notifier);
    final ep = _endpointOf(target);
    final key = (
      targetId: target.id,
      addr: ep.addr,
      credId: ep.credId,
      certSha256: ep.certSha256,
      gen: bmc.endpointGeneration,
    );
    final s = ref.watch(_bmcLogsProvider(key));
    final notifier = ref.read(_bmcLogsProvider(key).notifier);
    final picked = s.picked;
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(up: libL10n.logs, down: target.name),
        actions: [
          if (picked?.clearTarget != null)
            Btn.icon(
              text: libL10n.clear,
              icon: const Icon(Icons.delete_sweep),
              onTap: s.loading
                  ? null
                  : () => _clear(context, ref, target, key, picked!),
            ),
          Btn.icon(
            text: libL10n.refresh,
            icon: const Icon(Icons.refresh),
            onTap: s.loading ? null : notifier.reload,
          ),
        ],
      ),
      body: _buildBody(s, notifier),
    );
  }

  Widget _buildBody(_BmcLogsState s, _BmcLogsNotifier notifier) {
    final services = s.services;
    if (services == null) {
      return s.err != null ? _buildErr(s.err!) : _buildLoading();
    }
    if (services.isEmpty) return Center(child: Text(libL10n.empty));
    return Column(
      children: [
        if (services.length > 1) _buildPicker(services, s.picked, notifier),
        // The last read, and why it may be old.
        if (s.page != null && s.err != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
            child: Text(
              s.err!,
              style: const TextStyle(color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(child: _buildEntries(s)),
      ],
    );
  }

  Widget _buildLoading() => const Center(child: SizedLoading.medium);

  Widget _buildErr(String err) => Center(
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Text(err, textAlign: TextAlign.center),
    ),
  );

  Widget _buildPicker(
    List<LogService> services,
    LogService? picked,
    _BmcLogsNotifier notifier,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Row(
        spacing: 7,
        children: [
          for (final s in services)
            ChoiceChip(
              label: Text(_serviceName(s)),
              selected: s == picked,
              onSelected: (_) => notifier.pick(s),
            ),
        ],
      ),
    );
  }

  Widget _buildEntries(_BmcLogsState s) {
    final page = s.page;
    if (page == null) return s.err != null ? _buildErr(s.err!) : _buildLoading();
    final entries = page.entries;
    if (entries.isEmpty && !page.truncated) {
      return Center(child: Text(libL10n.empty));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 17),
      itemCount: entries.length + (page.truncated ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == entries.length) {
          return Padding(
            padding: const EdgeInsets.all(13),
            child: Text(
              l10n.bmcEntriesTruncated,
              style: UIs.text12Grey,
              textAlign: TextAlign.center,
            ),
          );
        }
        return _buildEntry(entries[i]);
      },
    );
  }

  Widget _buildEntry(LogEntry e) {
    final color = bmcHealthColor(e.severity);
    final created = e.created == null ? null : DateTime.tryParse(e.created!);
    final sub = [
      created?.toLocal().ymdhms() ?? e.created,
      e.messageId,
    ].nonNulls.join('  ');
    return ListTile(
      leading: Icon(switch (e.severity) {
        'Critical' => Icons.error,
        'Warning' => Icons.warning,
        _ => Icons.info_outline,
      }, color: color),
      title: Text(e.message ?? e.messageId ?? e.id ?? '', maxLines: 4),
      subtitle: sub.isEmpty ? null : Text(sub, style: UIs.text12Grey),
    );
  }

  String _serviceName(LogService s) => s.name ?? s.id ?? s.path;

  Future<void> _clear(
    BuildContext context,
    WidgetRef ref,
    BmcTarget target,
    _BmcLogsKey key,
    LogService service,
  ) async {
    final bmc = ref.read(bmcProvider(key.targetId).notifier);
    if (bmc.endpointGeneration != key.gen) return;
    final ok = await context.showSheet<bool>(
      title: libL10n.clear,
      child: Text(l10n.bmcClearLogConfirm(_serviceName(service), target.name)),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    final current =
        ref.read(bmcTargetsProvider).targets[key.targetId] ?? args.target;
    final currentEp = _endpointOf(current);
    if (currentEp.addr != key.addr ||
        currentEp.credId != key.credId ||
        currentEp.certSha256 != key.certSha256 ||
        bmc.endpointGeneration != key.gen) {
      Toast.error(libL10n.fail, body: l10n.bmcStaleWrite);
      return;
    }
    if (await context.bmcRun(
          () => bmc.clearLog(service, expectedGeneration: key.gen),
        ) &&
        context.mounted) {
      final after =
          ref.read(bmcTargetsProvider).targets[key.targetId] ?? args.target;
      final afterEp = _endpointOf(after);
      if (afterEp.addr == key.addr &&
          afterEp.credId == key.credId &&
          afterEp.certSha256 == key.certSha256 &&
          bmc.endpointGeneration == key.gen) {
        await ref.read(_bmcLogsProvider(key).notifier).pick(service, keep: true);
      }
    }
  }
}
