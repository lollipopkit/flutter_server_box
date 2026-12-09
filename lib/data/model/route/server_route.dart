import 'package:server_box/data/model/server/ssh_credential.dart'
    show MoshPrediction, SshFileTransport;

/// How a server's routes are dialed when multiple routes are enabled.
enum DialMode {
  sequential,
  race;

  static DialMode? tryFromName(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return null;
  }
}

/// One destination entry in [Spi.routes], ordered by fallback priority.
final class ServerRoute {
  const ServerRoute({
    required this.nodeId,
    this.enabled = true,
  });

  final String nodeId;
  final bool enabled;

  ServerRoute copyWith({
    String? nodeId,
    bool? enabled,
  }) => ServerRoute(
    nodeId: nodeId ?? this.nodeId,
    enabled: enabled ?? this.enabled,
  );

  factory ServerRoute.fromJson(Map<String, dynamic> json) => ServerRoute(
    nodeId: json['nodeId'] as String,
    enabled: (json['enabled'] as bool?) ?? true,
  );

  Map<String, dynamic> toJson() => {
    'nodeId': nodeId,
    if (!enabled) 'enabled': enabled,
  };

  @override
  bool operator ==(Object other) =>
      other is ServerRoute &&
      other.nodeId == nodeId &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(nodeId, enabled);

  @override
  String toString() => 'ServerRoute($nodeId, enabled=$enabled)';
}

/// Per-server SSH session preferences independent of how the connection is
/// routed (file transfer subsystem and Mosh configuration).
final class SshUsage {
  const SshUsage({
    this.fileTransport = SshFileTransport.sftp,
    this.moshEnabled = false,
    this.moshPort,
    this.moshServerPath,
    this.moshPrediction = MoshPrediction.adaptive,
  });

  final SshFileTransport fileTransport;
  final bool moshEnabled;
  final String? moshPort;
  final String? moshServerPath;
  final MoshPrediction moshPrediction;

  /// Whether every field equals its default value (represented as null on
  /// [Spi.sshUsage] so backups stay compact).
  bool get isDefault =>
      fileTransport == SshFileTransport.sftp &&
      !moshEnabled &&
      (moshPort == null || moshPort!.isEmpty) &&
      (moshServerPath == null || moshServerPath!.isEmpty) &&
      moshPrediction == MoshPrediction.adaptive;

  SshUsage copyWith({
    SshFileTransport? fileTransport,
    bool? moshEnabled,
    String? Function()? moshPort,
    String? Function()? moshServerPath,
    MoshPrediction? moshPrediction,
  }) => SshUsage(
    fileTransport: fileTransport ?? this.fileTransport,
    moshEnabled: moshEnabled ?? this.moshEnabled,
    moshPort: moshPort != null ? moshPort() : this.moshPort,
    moshServerPath: moshServerPath != null
        ? moshServerPath()
        : this.moshServerPath,
    moshPrediction: moshPrediction ?? this.moshPrediction,
  );

  factory SshUsage.fromJson(Map<String, dynamic> json) => SshUsage(
    fileTransport: SshFileTransport.values.firstWhere(
      (e) => e.name == json['fileTransport'],
      orElse: () => SshFileTransport.sftp,
    ),
    moshEnabled: (json['moshEnabled'] as bool?) ?? false,
    moshPort: json['moshPort'] as String?,
    moshServerPath: json['moshServerPath'] as String?,
    moshPrediction: MoshPrediction.values.firstWhere(
      (e) => e.name == json['moshPrediction'],
      orElse: () => MoshPrediction.adaptive,
    ),
  );

  Map<String, dynamic> toJson() => {
    if (fileTransport != SshFileTransport.sftp)
      'fileTransport': fileTransport.name,
    if (moshEnabled) 'moshEnabled': moshEnabled,
    if (moshPort != null) 'moshPort': moshPort,
    if (moshServerPath != null) 'moshServerPath': moshServerPath,
    if (moshPrediction != MoshPrediction.adaptive)
      'moshPrediction': moshPrediction.name,
  };

  @override
  bool operator ==(Object other) =>
      other is SshUsage &&
      other.fileTransport == fileTransport &&
      other.moshEnabled == moshEnabled &&
      other.moshPort == moshPort &&
      other.moshServerPath == moshServerPath &&
      other.moshPrediction == moshPrediction;

  @override
  int get hashCode => Object.hash(
    fileTransport,
    moshEnabled,
    moshPort,
    moshServerPath,
    moshPrediction,
  );

  @override
  String toString() =>
      'SshUsage(fileTransport=${fileTransport.name}, mosh=$moshEnabled)';
}
