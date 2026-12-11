import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/service/geo_data.dart';
import 'package:server_box/core/utils/private_address.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/connect_credential.dart';
import 'package:server_box/data/model/server/geo.dart';
import 'package:server_box/data/model/server/geo_source.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/node.dart';
import 'package:server_box/data/store/stores.dart';

/// Where each server is, resolved in one place and in one order.
///
/// **Two gates, then the chain**: a gate decides whether to ask at all, a
/// link answers.
///
/// Gate one: [SettingStore.globeEnabled]. Nothing here runs with the globe
/// off — no file is opened, no name is resolved. Checked first and separately
/// from whether the data is installed, so off is a real off.
///
/// Gate two: a private address. No lookup is attempted, and none could answer
/// one — see `isPrivateHost`. [locate] then tries the public address the server
/// reported for itself ([SelfAddr]) and otherwise returns [GeoMiss.private],
/// which is the ordinary state of an install whose servers are all on a LAN.
/// A machine that has only private addresses of its own stays here, because
/// nothing local can say where such a machine is.
///
/// The chain, highest first. Each link is asked only if every link above it
/// had no answer, so a manual coordinate is never second-guessed and an
/// address the machine reported for itself is never overruled by the one this
/// app happens to connect at:
///
/// 1. what the user typed, on the server itself — [GeoSource.manual]
/// 2. an address the server reported for itself — [GeoSource.selfReported]
/// 3. the city-level data, once it has been downloaded — [GeoSource.city]
///
/// That order is [GeoSource]'s own case order, which is what `beats` compares.
final class IpGeo {
  IpGeo(this.data, this._lookup);
  static final shared = IpGeo(GeoData.shared, InternetAddress.lookup);
  final GeoData data;
  final Future<List<InternetAddress>> Function(String) _lookup;

  /// The coordinate for [spi], or the reason there is none.
  ///
  /// Not cached: a lookup is about fourteen reads of eight bytes from a file
  /// this device already holds open (`GeoBundle`), cheaper than a cache read
  /// in front of it, and never stale after a name moves or the data updates.
  ///
  /// Both halves in one pass because the reason is only knowable from inside
  /// the chain: by the time a caller has a null it can no longer tell a
  /// private address from an address no database covers, and asking again from
  /// outside would repeat the name lookup to reach an answer this already had.
  ///
  /// [GeoMiss] is null when the globe is switched off, which is neither an
  /// answer nor a failure — nothing was asked.
  Future<({ResolvedGeo? geo, GeoMiss? miss})> locate(Spi spi) async {
    // Ahead of the switch, because it is not a lookup. A coordinate the user
    // typed is theirs, stored on the record, and showing it involves nothing
    // outside this device.
    final manual = spi.custom?.geo;
    if (manual != null) {
      return (
        geo: ResolvedGeo(coord: manual, source: GeoSource.manual),
        miss: null,
      );
    }

    if (!Stores.setting.globeEnabled.fetch()) return (geo: null, miss: null);

    final hosts = geoHostsOf(spi);
    // A server with no host to take an address from — a monitor address that
    // is not a URL. Nothing to look up, which is [GeoMiss.noData]'s third case.
    if (hosts.isEmpty) return (geo: null, miss: GeoMiss.noData);

    ({ResolvedGeo? geo, GeoMiss? miss})? firstMiss;
    var sawPrivate = false;
    for (final host in hosts) {
      final found = await locateHost(host);
      if (found.geo != null) return found;
      firstMiss ??= found;
      if (found.miss == GeoMiss.private) sawPrivate = true;
    }
    // None of the configured transport hosts resolved to a public location.
    // When at least one was a private LAN address, check what the machine
    // reported about itself ([SelfAddr]) before giving up.
    if (sawPrivate) {
      return _fromSelfAddr(spi.id) ?? (geo: null, miss: GeoMiss.private);
    }
    return firstMiss ?? (geo: null, miss: GeoMiss.noData);
  }

  /// Where the machine put itself, if it has been asked and had an answer.
  ///
  /// Null when there is nothing recorded or nothing places it, so the caller
  /// keeps the [GeoMiss.private] it already had.
  ///
  /// [SelfAddrStore] holds the *address*, not the coordinate, and that split is
  /// the point: the address is a fact about the server that only the server
  /// knows, so it is worth keeping across launches; the coordinate is a lookup
  /// this can redo for nothing. Keeping the coordinate would also have to key
  /// it somewhere, and neither key works — under the server it duplicates the
  /// address, and under the public address it would label that host
  /// `selfReported` for every other server reached at it.
  ({ResolvedGeo? geo, GeoMiss? miss})? _fromSelfAddr(String id) {
    final addr = Stores.selfAddr.addrOf(id);
    if (addr == null) return null;
    // The same lookup [locateHost] makes, but the source names how the address
    // was found rather than which file answered — so this cannot share that
    // code without also sharing the label.
    final coord = _cityOf(addr);
    if (coord == null) return null;
    return (
      geo: ResolvedGeo(coord: coord, source: GeoSource.selfReported),
      miss: null,
    );
  }

  /// [locate] for a bare host.
  Future<({ResolvedGeo? geo, GeoMiss? miss})> locateHost(String host) async {
    if (!Stores.setting.globeEnabled.fetch()) return (geo: null, miss: null);

    if (isPrivateHost(host)) return (geo: null, miss: GeoMiss.private);

    // A name that will not resolve reads as [GeoMiss.noData]: offline, a
    // name-addressed server leaves the globe, as it is unreachable anyway.
    final addr = await _addressOf(host);
    if (addr == null) return (geo: null, miss: GeoMiss.noData);

    // The resolved address gets the same test as the name did. A name is not
    // evidence about what it points at: `nas.example.com` is a public name for
    // a machine on the LAN, and split-horizon DNS makes the same name answer
    // differently depending on which network is asking.
    if (isPrivateAddress(addr)) return (geo: null, miss: GeoMiss.private);

    final city = _cityOf(addr);
    if (city == null) return (geo: null, miss: GeoMiss.noData);
    return (geo: ResolvedGeo(coord: city, source: GeoSource.city), miss: null);
  }

  /// The city-level answer for [addr], from whichever family covers it.
  ///
  /// Null when the data is not installed, which is the ordinary state until
  /// someone accepts the download — there is no longer a bundled fallback
  /// underneath it, so a globe with the feature on and nothing fetched places
  /// nothing and says so.
  GeoCoord? _cityOf(InternetAddress addr) {
    // Unwrapped first. `::ffff:8.8.8.8` has `type` IPv6, so without this the
    // v6 file is asked for a key whose leading 48 bits are zero — bucket 0,
    // no record, and a placeable server reported as having no data.
    final bare = unwrapV4Mapped(addr);
    final family = bare.type == InternetAddressType.IPv6 ? 6 : 4;
    return data.bundle(family)?.lookup(bare);
  }

  /// All enabled transport hosts for [spi], in route priority order
  /// (skipping disabled routes and deduplicating identical hosts).
  List<String> geoHostsOf(Spi spi) {
    // This device has no address to place it by, and the one parked in its
    // SSH settings is a different machine.
    if (SpiRouteQuery.isLocalServer(spi)) return const [];
    final out = <String>[];
    void addHost(String? raw) {
      final trimmed = raw?.trim();
      if (trimmed != null && trimmed.isNotEmpty && !out.contains(trimmed)) {
        out.add(trimmed);
      }
    }

    final destinations = SpiRouteQuery.enabledDestinationsOf(spi);
    if (destinations.isNotEmpty) {
      final hasNodeStore = getIt.isRegistered<NodeStore>();
      for (final node in destinations) {
        switch (node) {
          case SshNode():
            final viaNode = node.via != null && hasNodeStore
                ? Stores.node.fetchOne(node.via!)
                : null;
            if (viaNode is TailcatNode) continue;
            addHost(node.host);
          case MonitorNode():
            addHost(node.url.host);
          case LocalNode() ||
              ProxyNode() ||
              TailscaleNode() ||
              TailcatNode() ||
              CommandNode():
            break;
        }
      }
      return out;
    }

    // Fallback for unmigrated in-memory Spi fixtures without routes.
    // TODO(#2107): remove fallback in PR 7.
    for (final cred in ServerConnectCredential.orderedOf(spi)) {
      final raw = switch (cred) {
        ServerConnectCredentialSsh() =>
          spi.sshOn?.hasTailcat == true ? null : spi.sshOn?.ip,
        ServerConnectCredentialMonitorHttp(:final monitor) =>
          Uri.tryParse(monitor.addr)?.host,
        ServerConnectCredentialLocal() => null,
      };
      addHost(raw);
    }
    return out;
  }

  /// Which of a server's addresses to place it by first, or null when none of
  /// its enabled transports carries a usable host.
  String? geoHostOf(Spi spi) => geoHostsOf(spi).firstOrNull;

  /// The address for [host], resolving a name if it is one.
  ///
  /// Only reached for a host that already passed [isPrivateHost], so the
  /// query goes to a public name — the same one the app resolves whenever it
  /// connects to this server.
  Future<InternetAddress?> _addressOf(String host) async {
    final literal = InternetAddress.tryParse(host);
    if (literal != null) return literal;
    try {
      // IPv4 first as a stable tie-break across dual-stack resolver ordering.
      return preferV4(await _lookup(host));
    } catch (e) {
      // A name that will not resolve is not an error anyone needs told about:
      // the server is either off, or behind something this device is not on.
      Loggers.app.fine('Geo lookup could not resolve a host: $e');
      return null;
    }
  }
}
