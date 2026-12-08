import 'package:collection/collection.dart';
import 'package:server_box/src/rust/api/tailscale.dart' as ts_ffi;

/// Which peer address representation to display or fill into a server form.
enum TailscalePeerAddressKind { ip, magicDns }

/// Normalized peer metadata extracted from `ipnstate.Status` (`tailscale status --json`).
final class TailscalePeer {
  const TailscalePeer({
    required this.id,
    required this.name,
    this.ipv4,
    this.ipv6,
    this.dnsName,
    this.os,
    required this.online,
  });

  static const _mobileOs = {'ios', 'android'};

  final String id;
  final String name;
  final String? ipv4;
  final String? ipv6;
  final String? dnsName;
  final String? os;
  final bool online;

  String? get primaryIp => ipv4 ?? ipv6;

  bool get isMobile => os != null && _mobileOs.contains(os!.toLowerCase());

  bool get hasMagicDns => dnsName != null && dnsName!.isNotEmpty;

  String? addressFor(TailscalePeerAddressKind kind) => switch (kind) {
    TailscalePeerAddressKind.ip => primaryIp ?? dnsName,
    TailscalePeerAddressKind.magicDns => dnsName ?? primaryIp,
  };

  String? get displayAddress => primaryIp ?? dnsName;

  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    return [
      name,
      ?ipv4,
      ?ipv6,
      ?dnsName,
      ?os,
    ].any((field) => field.toLowerCase().contains(normalized));
  }

  /// Normalizes one FFI peer item, returning `null` if the peer exposes neither
  /// a Tailscale IP nor a MagicDNS name.
  static TailscalePeer? tryFromFfi(ts_ffi.TailscalePeerItem item) {
    final ips = [
      for (final raw in item.ips)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    final ipv4 = ips.firstWhereOrNull((ip) => !ip.contains(':'));
    final ipv6 = ips.firstWhereOrNull((ip) => ip.contains(':'));
    final rawDns = item.dnsName?.trim().replaceFirst(RegExp(r'\.+$'), '') ?? '';
    final dnsName = rawDns.isEmpty ? null : rawDns;
    final rawOs = item.os?.trim() ?? '';
    final os = rawOs.isEmpty ? null : rawOs;
    if (ipv4 == null && ipv6 == null && dnsName == null) return null;

    final rawName = item.name.trim();
    final dnsLabel = dnsName?.split('.').first.trim();
    final fallbackAddress = ipv4 ?? ipv6 ?? dnsName!;
    final name = rawName.isNotEmpty
        ? rawName
        : dnsLabel != null && dnsLabel.isNotEmpty
        ? dnsLabel
        : fallbackAddress;
    final id = item.id.trim().isNotEmpty ? item.id.trim() : fallbackAddress;
    return TailscalePeer(
      id: id,
      name: name,
      ipv4: ipv4,
      ipv6: ipv6,
      dnsName: dnsName,
      os: os,
      online: item.online,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TailscalePeer &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          ipv4 == other.ipv4 &&
          ipv6 == other.ipv6 &&
          dnsName == other.dnsName &&
          os == other.os &&
          online == other.online;

  @override
  int get hashCode =>
      Object.hash(id, name, ipv4, ipv6, dnsName, os, online);
}

/// Parsed tailnet status with online-first, name-sorted peers.
final class TailscaleTailnetStatus {
  const TailscaleTailnetStatus({
    this.state,
    this.tailnet,
    this.magicDnsEnabled = false,
    this.magicDnsSuffix,
    this.peers = const [],
  });

  final String? state;
  final String? tailnet;
  final bool magicDnsEnabled;
  final String? magicDnsSuffix;
  final List<TailscalePeer> peers;

  bool get isRunning => state == 'Running';

  bool get hasIpv4 => peers.any((p) => p.ipv4 != null);

  bool get canToggleMagicDns =>
      magicDnsEnabled && peers.any((p) => p.hasMagicDns);

  int get onlineCount => peers.where((p) => p.online).length;

  String? get displayTailnet => magicDnsSuffix ?? tailnet;

  factory TailscaleTailnetStatus.fromFfi(ts_ffi.TailscaleStatusItem item) {
    final peers = <TailscalePeer>[
      for (final raw in item.peers) ?TailscalePeer.tryFromFfi(raw),
    ];
    peers.sort((a, b) {
      final onlineDiff = (b.online ? 1 : 0) - (a.online ? 1 : 0);
      if (onlineDiff != 0) return onlineDiff;
      final lowerDiff = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (lowerDiff != 0) return lowerDiff;
      final nameDiff = a.name.compareTo(b.name);
      if (nameDiff != 0) return nameDiff;
      return a.id.compareTo(b.id);
    });
    return TailscaleTailnetStatus(
      state: _nonEmpty(item.state),
      tailnet: _nonEmpty(item.tailnet),
      magicDnsEnabled: item.magicDnsEnabled,
      magicDnsSuffix: _nonEmpty(item.magicDnsSuffix),
      peers: List.unmodifiable(peers),
    );
  }

  static String? _nonEmpty(String? v) {
    final trimmed = v?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TailscaleTailnetStatus &&
          runtimeType == other.runtimeType &&
          state == other.state &&
          tailnet == other.tailnet &&
          magicDnsEnabled == other.magicDnsEnabled &&
          magicDnsSuffix == other.magicDnsSuffix &&
          const ListEquality<TailscalePeer>().equals(peers, other.peers);

  @override
  int get hashCode => Object.hash(
    state,
    tailnet,
    magicDnsEnabled,
    magicDnsSuffix,
    Object.hashAll(peers),
  );
}

/// Formats a Monitor HTTP base URL for a selected peer [host], preserving an
/// explicit scheme, port, and non-root path already typed in [existingUrl].
String formatMonitorUrlForPeer(String host, {String? existingUrl}) {
  final trimmedHost = host.trim();
  if (trimmedHost.isEmpty) return existingUrl ?? '';
  final bareHost = trimmedHost.startsWith('[') && trimmedHost.endsWith(']')
      ? trimmedHost.substring(1, trimmedHost.length - 1)
      : trimmedHost;
  final formattedHost = bareHost.contains(':') ? '[$bareHost]' : bareHost;

  var scheme = 'https';
  int? port = 3770;
  var path = '';

  final trimmedExisting = existingUrl?.trim();
  if (trimmedExisting != null && trimmedExisting.isNotEmpty) {
    final uri = Uri.tryParse(trimmedExisting);
    if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) {
      scheme = uri.scheme.toLowerCase();
      if (uri.hasPort && uri.port > 0) {
        port = uri.port;
      } else if (uri.host.isNotEmpty) {
        port = null;
      }
      if (uri.path.isNotEmpty && uri.path != '/') {
        path = uri.path;
      }
    }
  }

  return '$scheme://$formattedHost${port != null ? ':$port' : ''}$path';
}
