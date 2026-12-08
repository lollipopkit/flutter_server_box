import 'package:json_annotation/json_annotation.dart';

part 'tailscale_account.g.dart';

/// How a userspace Tailscale account authenticates this device to its tailnet.
enum TailscaleAuthMode {
  /// Interactive browser sign-in (OAuth URL returned by the control server).
  interactive,

  /// Pre-authenticated key (`tskey-auth-...`) entered by the user.
  authKey;

  static TailscaleAuthMode fromName(Object? raw) => values.firstWhere(
    (e) => e.name == raw,
    orElse: () => interactive,
  );
}

/// A reusable userspace Tailscale (or Headscale) account referenced by servers
/// via `ssh.tailscaleAccountId` or `monitorHttp.tailscaleAccountId`.
///
/// Only the account configuration lives in SQLite and syncs across devices.
/// Each device keeps its own `tsnet` node identity (WireGuard private key and
/// control session) in a device-local state directory keyed by [id], so syncing
/// accounts never creates colliding Tailscale nodes.
@JsonSerializable(includeIfNull: false)
class TailscaleAccount {
  /// Generated opaque primary key; never the user-editable [name].
  final String id;

  /// Unique display name shown in Credentials and server pickers.
  final String name;

  /// Optional custom control server URL (e.g. a Headscale instance). Null or
  /// empty uses the official Tailscale control plane.
  final String? controlUrl;

  /// Optional node hostname advertised to the tailnet. Null or empty uses a
  /// default derived from this device.
  final String? hostname;

  @JsonKey(
    defaultValue: TailscaleAuthMode.interactive,
    unknownEnumValue: TailscaleAuthMode.interactive,
  )
  final TailscaleAuthMode authMode;

  /// Optional pre-auth key used when [authMode] is [TailscaleAuthMode.authKey].
  final String? authKey;

  /// Whether this device registers as an ephemeral Tailscale node.
  @JsonKey(defaultValue: false)
  final bool ephemeral;

  const TailscaleAccount({
    required this.id,
    required this.name,
    this.controlUrl,
    this.hostname,
    this.authMode = TailscaleAuthMode.interactive,
    this.authKey,
    this.ephemeral = false,
  });

  factory TailscaleAccount.fromJson(Map<String, dynamic> json) =>
      _$TailscaleAccountFromJson(json);

  Map<String, dynamic> toJson() => _$TailscaleAccountToJson(this);

  static final _validHostname = RegExp(r'^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$');

  /// Whether [raw] is empty (official Tailscale) or a valid `http(s)://` URL.
  static bool isValidControlUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return true;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    final scheme = uri.scheme.toLowerCase();
    return scheme == 'https' || scheme == 'http';
  }

  /// Whether [raw] is a safe interactive sign-in URL for launching in a browser
  /// or copying to the clipboard. Allows `https://`, and `http://` only when
  /// [controlUrl] is explicitly configured as `http://`.
  static bool isSafeAuthUrl(String? raw, {String? controlUrl}) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'https') return true;
    if (scheme == 'http') {
      final ctrl = controlUrl?.trim() ?? '';
      if (ctrl.isEmpty) return false;
      final ctrlUri = Uri.tryParse(ctrl);
      return ctrlUri != null && ctrlUri.scheme.toLowerCase() == 'http';
    }
    return false;
  }

  /// Whether [raw] is empty (default hostname) or a valid RFC 1123 DNS label.
  static bool isValidHostname(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return true;
    return _validHostname.hasMatch(trimmed);
  }

  bool get isComplete {
    if (name.trim().isEmpty) return false;
    if (!isValidControlUrl(controlUrl)) return false;
    if (!isValidHostname(hostname)) return false;
    if (authMode == TailscaleAuthMode.authKey &&
        (authKey?.trim().isEmpty ?? true)) {
      return false;
    }
    return true;
  }

  bool get isCustomControlServer =>
      controlUrl != null && controlUrl!.trim().isNotEmpty;

  bool get hasAuthKey => authKey != null && authKey!.trim().isNotEmpty;

  /// Hostname of the control server without credentials, for subtitles/logs.
  String get controlHostLabel {
    final raw = controlUrl?.trim() ?? '';
    if (raw.isEmpty) return 'tailscale.com';
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) return raw;
    return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  }

  /// Safe summary without secrets, suitable for list subtitles and logs.
  String get label {
    final host = hostname?.trim();
    if (host != null && host.isNotEmpty) {
      return '$controlHostLabel · $host';
    }
    return controlHostLabel;
  }

  /// Whether [other] uses the same control plane URL. Switching control planes
  /// requires resetting the local `tsnet` state directory.
  bool sameControlServerAs(TailscaleAccount other) =>
      (controlUrl?.trim() ?? '') == (other.controlUrl?.trim() ?? '');

  /// Whether [other] has identical runtime connection parameters. Editing only
  /// [name] does not require restarting the running node.
  bool sameConnectionConfigAs(TailscaleAccount other) =>
      sameControlServerAs(other) &&
      (hostname?.trim() ?? '') == (other.hostname?.trim() ?? '') &&
      authMode == other.authMode &&
      (authKey?.trim() ?? '') == (other.authKey?.trim() ?? '') &&
      ephemeral == other.ephemeral;

  TailscaleAccount copyWith({
    String? id,
    String? name,
    String? Function()? controlUrl,
    String? Function()? hostname,
    TailscaleAuthMode? authMode,
    String? Function()? authKey,
    bool? ephemeral,
  }) => TailscaleAccount(
    id: id ?? this.id,
    name: name ?? this.name,
    controlUrl: controlUrl != null ? controlUrl() : this.controlUrl,
    hostname: hostname != null ? hostname() : this.hostname,
    authMode: authMode ?? this.authMode,
    authKey: authKey != null ? authKey() : this.authKey,
    ephemeral: ephemeral ?? this.ephemeral,
  );

  @override
  bool operator ==(Object other) =>
      other is TailscaleAccount &&
      id == other.id &&
      name == other.name &&
      controlUrl == other.controlUrl &&
      hostname == other.hostname &&
      authMode == other.authMode &&
      authKey == other.authKey &&
      ephemeral == other.ephemeral;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    controlUrl,
    hostname,
    authMode,
    authKey,
    ephemeral,
  );

  @override
  String toString() => 'TailscaleAccount($name, $label)';
}
