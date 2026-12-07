import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/diag.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/core/service/ip_geo.dart';
import 'package:server_box/core/service/self_addr.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/geo_source.dart';
import 'package:server_box/data/model/server/server.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/view/widget/geo_data_install.dart';
import 'package:server_box/view/widget/globe/view.dart';

/// The server list, as a globe.
///
/// This is the part that knows about servers: it asks [IpGeo] where each one
/// is, decides what a card says, and hands the rest to [GlobeView], which
/// knows only about points and rectangles.
///
/// Resolution happens here rather than in a provider because it is only wanted
/// while this is on screen. A provider would resolve every server — a name
/// lookup each — the first time anything read it, whether or not the globe had
/// ever been opened.
class ServerGlobe extends ConsumerStatefulWidget {
  const ServerGlobe({
    super.key,
    required this.ids,
    required this.onTapServer,
    required this.onEditServer,
    this.action,
  });

  /// In the order the list is showing them, which decides which one the globe
  /// opens facing.
  final List<String> ids;

  final void Function(Spi spi) onTapServer;

  /// For a server nothing could place: the editor is where a coordinate is
  /// given by hand, and that is the only thing to do about it.
  final void Function(Spi spi) onEditServer;

  /// Passed straight to [GlobeView.action] — a control in the top right corner,
  /// for when the globe is the whole page and nothing else on screen leaves it.
  final Widget? action;

  @override
  ConsumerState<ServerGlobe> createState() => _ServerGlobeState();
}

/// Fixed, because the layout has to know it before the cards are built.
///
/// Wide enough for a name that is not a hostname and two readings under it,
/// and no wider: every extra pixel is one the de-overlap has to push the next
/// card by.
const _kCardSize = Size(136, 46);

final class _ServerGlobeData {
  const _ServerGlobeData({
    this.located = const {},
    this.unplaceable = const {},
  });

  final Map<String, ResolvedGeo> located;

  /// Servers nothing could place and why, remembered so the chain is not
  /// walked again on every rebuild — for a name that does not resolve that is
  /// a DNS query per frame.
  final Map<String, GeoMiss> unplaceable;
}

final _serverGlobeProvider = NotifierProvider.autoDispose
    .family<_ServerGlobeNotifier, _ServerGlobeData, Object>(
      _ServerGlobeNotifier.new,
    );

final class _ServerGlobeNotifier extends Notifier<_ServerGlobeData> {
  _ServerGlobeNotifier(this.key);

  final Object key;

  List<String> _ids = const [];

  /// What each id was resolved *from*, so an edited address is looked up again.
  final _resolvedFrom = <String, ({String? host, GeoCoord? manual})>{};

  /// One at a time, not `Future.wait`. Fifty servers behind fifty names is
  /// fifty simultaneous DNS queries, which is a burst a router notices — and
  /// `_resolvedFrom` means a pass that changes nothing asks nothing, so the
  /// serial loop costs nothing in the case that actually repeats.
  bool _resolving = false;

  /// Set when something asks to resolve while a pass is already running.
  bool _resolveAgain = false;

  /// Bumped by [_onGeoData], so a pass that ran against the previous data
  /// does not commit its answers as settled.
  int _geoGen = 0;

  /// What [_reportPlacements] last said, so an unchanged answer is not repeated.
  String? _reported;

  @override
  _ServerGlobeData build() {
    GeoData.shared.revision.addListener(_onGeoData);
    ref.onDispose(() => GeoData.shared.revision.removeListener(_onGeoData));
    ref.listen(serversProvider.select((s) => s.servers), (_, _) {
      unawaited(resolve());
    });
    return const _ServerGlobeData();
  }

  void syncIds(List<String> ids) {
    _ids = List.of(ids);
    unawaited(resolve());
  }

  void _onGeoData() {
    if (!ref.mounted) return;
    _geoGen++;
    _resolvedFrom.clear();
    state = const _ServerGlobeData();
    unawaited(resolve());
  }

  Future<void> resolve() async {
    if (_resolving) {
      _resolveAgain = true;
      return;
    }
    _resolving = true;
    try {
      do {
        _resolveAgain = false;
        await _resolvePass();
      } while (_resolveAgain && ref.mounted);
    } finally {
      _resolving = false;
    }
    if (ref.mounted) _reportPlacements();
  }

  /// How the servers on screen were placed, as counts.
  void _reportPlacements() {
    if (!Diag.enabled) return;
    final counts = <String, int>{
      for (final source in GeoSource.values) source.name: 0,
      for (final miss in GeoMiss.values) miss.name: 0,
    };
    for (final id in _ids) {
      final source = state.located[id]?.source;
      if (source != null) {
        counts[source.name] = counts[source.name]! + 1;
        continue;
      }
      final miss = state.unplaceable[id];
      if (miss != null) counts[miss.name] = counts[miss.name]! + 1;
    }
    final data = {
      'servers': '${_ids.length}',
      for (final entry in counts.entries) entry.key: '${entry.value}',
    };
    final summary = data.toString();
    if (summary == _reported) return;
    _reported = summary;
    Diag.crumb(SbDiag.globe, 'placed', data: data);
  }

  /// One pass, one rebuild: each rebuild re-runs `layoutGlobeCards` (up to
  /// ninety-six positions per card) during the entrance animation, and nothing
  /// reads a partial pass.
  Future<void> _resolvePass() async {
    final gen = _geoGen;
    final located = <String, ResolvedGeo>{};
    final unplaceable = <String, GeoMiss>{};
    final resolvedFrom = <String, ({String? host, GeoCoord? manual})>{};
    final cleared = <String>{};

    for (final id in _ids) {
      if (!ref.mounted) return;
      final servers = ref.read(serversProvider).servers;
      final spi = servers[id];
      if (spi == null) continue;

      final from = (host: IpGeo.shared.geoHostOf(spi), manual: spi.custom?.geo);
      final known = _resolvedFrom[id] == from;
      final canReadWhereItIs = _canReadWhereItIs(id);
      final placed = state.located[id];
      final refreshSelfReported =
          placed?.source == GeoSource.selfReported && canReadWhereItIs;
      final settled =
          (placed != null && !refreshSelfReported) ||
          (state.unplaceable.containsKey(id) && !canReadWhereItIs);
      if (known && settled) continue;

      if (refreshSelfReported) _readWhereItIs(id);
      var found = await IpGeo.shared.locate(spi);
      if (!ref.mounted) return;
      if (found.miss == GeoMiss.private && _readWhereItIs(id)) {
        found = await IpGeo.shared.locate(spi);
        if (!ref.mounted) return;
      }
      resolvedFrom[id] = from;
      final geo = found.geo;
      if (geo != null) {
        located[id] = geo;
      } else {
        final miss = found.miss;
        if (miss == null) {
          cleared.add(id);
        } else {
          unplaceable[id] = miss;
        }
      }
    }

    if (!ref.mounted || resolvedFrom.isEmpty || gen != _geoGen) return;
    _resolvedFrom.addAll(resolvedFrom);
    final nextLocated = {...state.located};
    final nextUnplaceable = {...state.unplaceable};
    for (final id in located.keys) {
      nextUnplaceable.remove(id);
    }
    for (final id in unplaceable.keys) {
      nextLocated.remove(id);
    }
    for (final id in cleared) {
      nextLocated.remove(id);
      nextUnplaceable.remove(id);
    }
    nextLocated.addAll(located);
    nextUnplaceable.addAll(unplaceable);
    state = _ServerGlobeData(
      located: nextLocated,
      unplaceable: nextUnplaceable,
    );
  }

  bool _canReadWhereItIs(String id) {
    if (!Stores.selfAddr.isStale(id)) return false;
    return ref.read(serverProvider(id)).status.ips.isNotEmpty;
  }

  bool _readWhereItIs(String id) {
    if (!_canReadWhereItIs(id)) return false;
    final addr = SelfAddr.pick(ref.read(serverProvider(id)).status.ips);
    Stores.selfAddr.put(id, addr);
    return addr != null;
  }
}

class _ServerGlobeState extends ConsumerState<ServerGlobe> {
  final _stateKey = Object();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(_serverGlobeProvider(_stateKey).notifier).syncIds(widget.ids);
    });
  }

  @override
  void didUpdateWidget(ServerGlobe old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.ids, widget.ids)) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(_serverGlobeProvider(_stateKey).notifier).syncIds(widget.ids);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final globe = ref.watch(_serverGlobeProvider(_stateKey));
    final servers = ref.watch(serversProvider.select((s) => s.servers));

    final items = <GlobeItem>[];
    final unplaced = <Widget>[];
    final misses = <GeoMiss>{};
    for (final id in widget.ids) {
      final spi = servers[id];
      if (spi == null) continue;
      final geo = globe.located[id];
      if (geo == null) {
        // Only once it is known there is no answer. While the lookup is still
        // running the server is neither on the globe nor in the strip, because
        // putting it in the strip and then taking it out again reads as a
        // glitch rather than as a result.
        final miss = globe.unplaceable[id];
        if (miss != null) {
          if (miss == GeoMiss.private) {
            _listenForSelfAddr(id);
          }
          misses.add(miss);
          unplaced.add(_buildUnplaced(spi, miss));
        }
        continue;
      }
      if (geo.source == GeoSource.selfReported) _listenForSelfAddr(id);
      items.add(
        GlobeItem(
          id: id,
          coord: geo.coord,
          // Watched narrowly: the dot's colour changes when a server connects
          // or drops, not when a reading lands. The card below watches the
          // whole state, in its own `Consumer`.
          color: _colorOf(ref.watch(serverProvider(id).select((s) => s.conn))),
          card: _buildCard(id, spi),
        ),
      );
    }

    return GlobeView(
      items: items,
      cardSize: _kCardSize,
      action: widget.action,
      unplaced: unplaced,
      unplacedLabel: misses.isEmpty ? null : _unplacedLabel(misses),
      // The download, offered where somebody has just found out they need it.
      //
      // This is the entry point that reaches anyone. `globeEnabled` is on by
      // default, so the switch in settings is a decision most installs never
      // make — and until the data is here nothing is placed but hand-typed
      // coordinates, so for those installs the strip *is* the globe. Asking
      // here means the 25 MB is proposed next to the servers it would place.
      unplacedAction:
          unplaced.isEmpty ||
              !misses.contains(GeoMiss.noData) ||
              GeoData.shared.installed() != null
          ? null
          : Btn.text(
              text: libL10n.download,
              onTap: () => unawaited(GeoDataInstall.run(context)),
            ),
      // The first server in the list, so the globe opens facing the thing at
      // the top of the page it replaced.
      initialCoord: items.firstOrNull?.coord,
      onTapItem: (id) {
        final spi = servers[id];
        if (spi != null) _openServer(spi, from: 'dot');
      },
    );
  }

  /// Re-runs location resolution when an extended poll has something that can
  /// fill a private miss or replace an expired self-reported address.
  void _listenForSelfAddr(String id) {
    ref.listen(serverProvider(id).select((s) => s.status.ips), (_, ips) {
      if (ips.isNotEmpty && Stores.selfAddr.isStale(id)) {
        unawaited(ref.read(_serverGlobeProvider(_stateKey).notifier).resolve());
      }
    });
  }

  /// Opens a server, saying which of the two things that reach it was pressed.
  ///
  /// The dot is painted and hit-tested by hand while the card is an `InkWell`,
  /// so they are two paths to one place — and whether the dots are ever pressed
  /// decides whether the hit test earns the tolerance it carries. Past
  /// [GlobeView.labelLimit] the dot is the only path there is.
  void _openServer(Spi spi, {required String from}) {
    Diag.crumb(SbDiag.globe, 'open server', data: {'from': from});
    widget.onTapServer(spi);
  }

  Color _colorOf(ServerConn conn) {
    final scheme = Theme.of(context).colorScheme;
    return switch (conn) {
      ServerConn.finished => Colors.green,
      ServerConn.failed => scheme.error,
      ServerConn.connecting ||
      ServerConn.loading ||
      ServerConn.connected => Colors.orange,
      ServerConn.disconnected => scheme.outline,
    };
  }

  /// The compact card: a name, and what it is doing.
  ///
  /// Not `_buildEachServerCard`. That one is charts and needs the width of a
  /// grid column; here there are up to fourteen of them arranged around a
  /// sphere, and the question a card has to answer is which server it is and
  /// whether it is all right.
  Widget _buildCard(String id, Spi spi) {
    return Consumer(
      builder: (context, ref, _) {
        final srv = ref.watch(serverProvider(id));
        final scheme = Theme.of(context).colorScheme;
        // A reading not taken yet is a dash, not 0%: the CPU needs two
        // samples, and memory may not have been read at all.
        String pct(double? v) => v == null ? '--' : '${v.toStringAsFixed(0)}%';
        final mem = srv.status.mem.usedPercent;
        final status = srv.conn == ServerConn.finished
            ? '${pct(srv.status.cpu.usedPercent())} · '
                  '${pct(mem == null ? null : mem * 100)}'
            : srv.conn.name;

        return Material(
          color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
          elevation: 3,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openServer(spi, from: 'card'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Row(
                spacing: 7,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _colorOf(srv.conn),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          spi.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.3,
                            color: scheme.outline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// A server with nowhere to be drawn, as a chip that opens its editor.
  ///
  /// The editor is where a coordinate is typed, and for [GeoMiss.private] it
  /// is not a fallback but the only answer there will ever be — a LAN address
  /// is not in any database and will not become so.
  Widget _buildUnplaced(Spi spi, GeoMiss miss) {
    return ActionChip(
      avatar: Icon(switch (miss) {
        GeoMiss.private => Icons.lan_outlined,
        GeoMiss.noData => Icons.add_location_alt_outlined,
      }, size: 15),
      label: Text(spi.name, style: const TextStyle(fontSize: 12)),
      tooltip: _labelOf(miss),
      visualDensity: VisualDensity.compact,
      onPressed: () {
        // The strip's whole purpose is this press: it is a server the globe
        // cannot draw, offering the one thing that would fix it. The reason is
        // carried because it decides whether the offer makes sense — a manual
        // coordinate is the only answer a private address will ever have, while
        // `noData` may be a name that would resolve on another network.
        Diag.crumb(SbDiag.globe, 'edit unplaced', data: {'miss': miss.name});
        widget.onEditServer(spi);
      },
    );
  }

  String _labelOf(GeoMiss miss) => switch (miss) {
    GeoMiss.private => l10n.geoMissPrivate,
    GeoMiss.noData => l10n.geoMissNoData,
  };

  /// The caption over the strip: why the servers down there are down there.
  ///
  /// **The city data not being installed comes first, and says so in those
  /// words.** Without it every public server misses as [GeoMiss.noData], which
  /// reads as "no location data" — true of the app, and heard as a fact about
  /// the server. Next to the Download button beside it, the caption has to name
  /// the thing that button downloads, or the pair says nothing.
  ///
  /// Otherwise every reason present, in the enum's order; each chip carries the
  /// icon that says which of them it is.
  String _unplacedLabel(Set<GeoMiss> misses) {
    if (misses.contains(GeoMiss.noData) && GeoData.shared.installed() == null) {
      return '${l10n.geoData} · ${l10n.geoDataMissing}';
    }
    return [
      for (final miss in GeoMiss.values)
        if (misses.contains(miss)) _labelOf(miss),
    ].join(' · ');
  }
}
