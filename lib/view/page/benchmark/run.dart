import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route.dart';
import 'package:server_box/data/model/server/benchmark/yabs_options.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/benchmark.dart';
import 'package:server_box/view/page/benchmark/config.dart';
import 'package:server_box/view/page/benchmark/running_card.dart';

/// One machine's benchmark: the form to start one, or the run in flight.
///
/// Its own widget rather than something the tab draws inline, because it is
/// shown in two places: beside the history when there is room for two columns,
/// and *as* the single column when there is not. It has no route — nothing
/// pushes it — so the machine it shows changes by rebuilding rather than by
/// stacking a page per machine.
class BenchmarkRunPage extends ConsumerStatefulWidget {
  const BenchmarkRunPage({
    super.key,
    required this.args,
    this.inPane = false,
    this.appBar,
    this.seedOptions,
    this.onStarted,
    this.onPickServer,
  });

  final SpiRequiredArgs args;

  /// Supplied by whoever is showing this, or the plain one below.
  final PreferredSizeWidget? appBar;

  /// Whether this is the root of a detail pane rather than a pushed page.
  final bool inPane;

  /// Explicit options seeded by a "Re-run" action, overriding the newest run.
  final YabsOptions? seedOptions;

  /// Invoked when the user triggers a run so one-shot [seedOptions] can clear.
  final VoidCallback? onStarted;

  /// Invoked when the user taps the server name in the bar to switch servers.
  final VoidCallback? onPickServer;

  @override
  ConsumerState<BenchmarkRunPage> createState() => _BenchmarkRunPageState();
}

class _BenchmarkRunPageState extends ConsumerState<BenchmarkRunPage> {
  /// Read through rather than held so renaming a machine updates the bar.
  Spi get _spi => widget.args.spi;

  /// Redraws the elapsed clock. The record itself only changes when a poll
  /// comes back, which is up to twenty seconds apart.
  Timer? _tick;

  /// Whether a run is going, as of the last build.
  var _running = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _running) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(benchmarkProvider(_spi.id));
    _running = state.active != null;
    ref.listen<String?>(benchmarkProvider(_spi.id).select((s) => s.error), (
      _,
      err,
    ) {
      if (err == null) return;
      Toast.error(l10n.benchmarkStartFailed, body: err);
      ref.read(benchmarkProvider(_spi.id).notifier).clearError();
    });

    final active = state.active;
    return Scaffold(
      appBar:
          widget.appBar ??
          CustomAppBar(
            leading: widget.inPane ? const SizedBox.shrink() : null,
            title: widget.onPickServer == null
                ? Text(_spi.name)
                : SessionSwitcherLabel(
                    name: _spi.name,
                    icon: Icons.dns_outlined,
                    onTap: widget.onPickServer!,
                  ),
          ),
      body: active != null
          ? ListView(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: BenchmarkRunningCard(
                      run: active,
                      busy: state.isBusy,
                      onCancel: _onCancel,
                    ),
                  ),
                ),
                UIs.height13,
              ],
            )
          : BenchmarkConfig(
              initial: widget.seedOptions ?? state.history.firstOrNull?.options,
              busy: state.isBusy,
              onStart: (options) {
                widget.onStarted?.call();
                ref.read(benchmarkProvider(_spi.id).notifier).start(options);
              },
            ),
    );
  }

  Future<void> _onCancel() async {
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.benchmarkCancelConfirm),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    await ref.read(benchmarkProvider(_spi.id).notifier).cancel();
  }
}
