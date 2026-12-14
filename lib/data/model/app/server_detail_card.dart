import 'package:fl_lib/fl_lib.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/feature.dart';

/// The cards the server detail page can draw.
///
/// `cpu`, `mem`, `swap`, `disk`, `net`, `smart`, `gpu`, and `battery` are no
/// longer native detail cards (`smart` moved to `lk.storage`, `gpu` to
/// `lk.gpu`, `battery` to `lk.battery`). The enum names stay because
/// `detailCardDisabled` may still carry them from an older install.
// TODO: Remove retired enum values (`smart`, `gpu`, `battery`, etc.) once legacy `detailCardDisabled` migration is complete.
enum ServerDetailCards {
  about(Icons.info),
  cpu(Icons.memory),
  mem(Bootstrap.memory),
  swap(Icons.swap_horiz),
  gpu(Bootstrap.gpu_card),
  disk(Bootstrap.device_hdd_fill),
  smart(Icons.health_and_safety),
  net(ZondIcons.network),
  sensor(MingCute.dashboard_4_line),
  temp(FontAwesome.temperature_empty_solid),
  battery(Icons.battery_full),
  pve(BoxIcons.bxs_dashboard),
  bmc(Icons.developer_board),
  webApps(Icons.apps),
  custom(Icons.code);

  final IconData icon;

  const ServerDetailCards(this.icon);

  String get toStr => switch (this) {
    about => libL10n.about,
    cpu => 'CPU',
    mem => 'RAM',
    swap => 'Swap',
    gpu => 'GPU',
    disk => libL10n.disk,
    smart => l10n.diskHealth,
    net => libL10n.net,
    sensor => libL10n.sensors,
    temp => libL10n.temperature,
    battery => libL10n.battery,
    pve => 'PVE',
    bmc => 'BMC',
    webApps => l10n.webApps,
    custom => libL10n.cmd,
  };

  /// The mark that this card's feature is still in beta, where the card is
  /// *listed* rather than drawn.
  ///
  /// Not on the card itself: that one is drawn beside a name the server page
  /// reads in the same breath as the reading, and carries its own mark. This
  /// is for the row that switches the card on and off.
  Widget? get mark => switch (this) {
    bmc => Feature.bmc.mark(),
    webApps => Feature.monitor.mark(),
    _ => null,
  };

  /// [toStr] with [mark], for a row that lists the card rather than drawing it.
  Widget get listTitle {
    final mark_ = mark;
    if (mark_ == null) return Text(toStr);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(toStr, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 7),
        mark_,
      ],
    );
  }
}
