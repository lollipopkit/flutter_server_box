import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/data/model/app/geo_manifest.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/view/page/setting/group.dart';
import 'package:server_box/view/page/setting/helpers.dart';
import 'package:server_box/view/widget/geo_data_install.dart';

/// The globe's settings: whether it exists, and whether its data is installed.
///
/// Two questions rather than one switch. [SettingStore.globeEnabled] is
/// whether the feature is offered at all — off removes the button from the
/// server tab and stops every lookup. Whether a server can be *placed* is a
/// separate matter: it needs about 25 MB downloaded, and until that has
/// happened the globe draws servers only where a coordinate was typed by hand.
///
/// **There is no "may it download" switch any more, because the download is
/// the whole feature.** It used to fetch one shard per lookup, which is why
/// there was a switch to consent to those requests. Now it is one download,
/// nothing after it leaves the device, and having the data *is* the consent —
/// F-Droid's Tracking anti-feature wants opt-in and off by default, and a
/// feature that does nothing until someone accepts a 25 MB download is both.
extension GlobeSettingEntries on AppSettingsHost {
  SettingsGroup buildGlobeSettings() {
    return SettingsGroup(l10n.globe, [
      _buildGlobeEnabled(),
      SettingsRow(
        l10n.geoData,
        () => ValBuilder(
          listenable: setting.globeEnabled.listenable(),
          builder: (enabled) => SettingsDisabledScope(
            enabled: enabled,
            child: const _GeoDataTile(),
          ),
        ),
        keywords: l10n.geoDataTip,
      ),
    ]);
  }

  SettingsRow _buildGlobeEnabled() {
    return SettingsRow(
      l10n.globe,
      _buildGlobeEnabledTile,
      keywords: l10n.globeEnabledTip,
    );
  }

  Widget _buildGlobeEnabledTile() {
    return ListTile(
      leading: const Icon(Icons.public),
      title: TipText(l10n.globe, l10n.globeEnabledTip),
      trailing: StoreSwitch(
        prop: setting.globeEnabled,
        callback: (on) async {
          Diag.crumb(SbDiag.globe, on ? 'enabled' : 'disabled');
          // Turning it on with nothing installed leaves a feature that draws
          // only hand-typed coordinates, so the download is offered here rather
          // than left to be found in the row below.
          //
          // Reaches few people on purpose: the switch is on by default, so this
          // is the path of somebody who turned it off and changed their mind.
          // What covers the rest is the globe itself — see [GeoDataInstall].
          if (!on || GeoData.shared.installed() != null) return;
          if (!mounted) return;
          await GeoDataInstall.run(context);
        },
      ),
    );
  }

  // There is no third row emptying what was worked out rather than downloaded.
  // It counted two stores, and one of them no longer exists: where each host
  // was is looked up fresh every time now, so there is nothing held that could
  // be wrong. What is still remembered is the address each server reported for
  // itself — see [SelfAddrStore]. Once it is seven days old, a later extended
  // status poll can refresh it without a separate settings action.
}

const _unset = Object();

final class _GeoDataState {
  const _GeoDataState({
    this.installed,
    this.onDisk = 0,
    this.loading = true,
    this.progress,
  });

  final GeoManifest? installed;
  final int onDisk;
  final bool loading;

  /// Bytes received and expected while a download is running, or null.
  final (int, int)? progress;

  _GeoDataState copyWith({
    Object? installed = _unset,
    int? onDisk,
    bool? loading,
    Object? progress = _unset,
  }) => _GeoDataState(
    installed: identical(installed, _unset)
        ? this.installed
        : installed as GeoManifest?,
    onDisk: onDisk ?? this.onDisk,
    loading: loading ?? this.loading,
    progress: identical(progress, _unset)
        ? this.progress
        : progress as (int, int)?,
  );
}

final _geoDataProvider =
    NotifierProvider.autoDispose<_GeoDataNotifier, _GeoDataState>(
      _GeoDataNotifier.new,
    );

final class _GeoDataNotifier extends Notifier<_GeoDataState> {
  @override
  _GeoDataState build() {
    // The switch above can install too, and the globe can install while this
    // page is not even built. Without this the row went on saying "Not
    // downloaded" over 52 MB of data.
    void onRevision() => unawaited(refresh());
    GeoData.shared.revision.addListener(onRevision);
    ref.onDispose(() => GeoData.shared.revision.removeListener(onRevision));
    Future.microtask(refresh);
    return const _GeoDataState();
  }

  Future<void> refresh() async {
    final installed = GeoData.shared.installed();
    final onDisk = await GeoData.shared.sizeOnDisk();
    if (!ref.mounted) return;
    state = state.copyWith(
      installed: installed,
      onDisk: onDisk,
      loading: false,
    );
  }

  void setProgress((int, int)? progress) {
    if (!ref.mounted) return;
    state = state.copyWith(progress: progress);
  }
}

/// The city data: whether it is here, how big it is, and how to change that.
class _GeoDataTile extends ConsumerWidget {
  const _GeoDataTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final geo = ref.watch(_geoDataProvider);
    final progress = geo.progress;
    if (progress != null) {
      final (got, total) = progress;
      return ListTile(
        title: Text(l10n.geoData),
        subtitle: Text(
          '${got.bytes2Str} / ${total.bytes2Str}',
          style: UIs.textGrey,
        ),
        trailing: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            // Determinate, because the manifest gives a denominator before the
            // first byte arrives. A spinner for a 25 MB download says nothing
            // about whether it is nearly done.
            value: total == 0 ? null : got / total,
          ),
        ),
      );
    }

    final installed = geo.installed;
    return ListTile(
      title: TipText(l10n.geoData, l10n.geoDataTip),
      subtitle: Text(
        geo.loading
            ? libL10n.loadingEllipsis
            : installed == null
            ? l10n.geoDataMissing
            : '${installed.generated} · ${geo.onDisk.bytes2Str}',
        style: UIs.textGrey,
      ),
      // Named actions rather than a row that does something when tapped.
      // Checking for a newer month used to be the row's own `onTap`, which is
      // an affordance nothing announces — the visible button said "Delete", so
      // the way to update the data was to guess.
      //
      // Not checked on build: that is a request, and a settings page reaching
      // the network every time it opened would be asking a question nobody
      // asked.
      trailing: geo.loading
          ? null
          : installed == null
          ? Btn.text(
              text: libL10n.download,
              onTap: () => _install(context, ref),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Btn.text(
                  text: libL10n.update,
                  onTap: () => _install(context, ref),
                ),
                Btn.text(
                  text: libL10n.delete,
                  onTap: () => _remove(context, ref),
                ),
              ],
            ),
    );
  }

  /// Downloads, drawing the progress in this row rather than over the page.
  ///
  /// The flow itself is [GeoDataInstall], shared with the switch above and with
  /// the globe. What is local to the tile is only *where* the progress goes: a
  /// settings row has space for it, and a modal dialog over a page the user is
  /// already looking at would be the app taking the screen to say something the
  /// row could say quietly.
  Future<void> _install(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(_geoDataProvider.notifier);
    notifier.setProgress((0, 0));
    await GeoDataInstall.run(
      context,
      onProgress: (got, total) {
        if (context.mounted) notifier.setProgress((got, total));
      },
    );
    if (!context.mounted) return;
    notifier.setProgress(null);
    // Not conditional on the install having succeeded: a failure removes what
    // was there, so the row is wrong either way until it re-reads.
    await notifier.refresh();
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final ok = await context.showSheet<bool>(
      title: l10n.geoData,
      child: Text(libL10n.askContinue(libL10n.delete)),
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !context.mounted) return;
    final removed = await GeoData.shared.remove();
    Diag.crumb(SbDiag.globe, removed ? 'data removed' : 'data remove failed');
    if (context.mounted) {
      await ref.read(_geoDataProvider.notifier).refresh();
    }
    if (!removed && context.mounted) {
      await context.showSheet(
        title: libL10n.fail,
        child: Text(l10n.geoDataRemoveFailed),
        actions: Btnx.oks,
      );
    }
  }
}
