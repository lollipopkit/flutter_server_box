// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backup2.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BackupV2 _$BackupV2FromJson(Map<String, dynamic> json) => _BackupV2(
  version: (json['version'] as num).toInt(),
  date: (json['date'] as num).toInt(),
  spis: json['spis'] as Map<String, dynamic>,
  snippets: json['snippets'] as Map<String, dynamic>,
  keys: json['keys'] as Map<String, dynamic>,
  container: json['container'] as Map<String, dynamic>,
  history: json['history'] as Map<String, dynamic>,
  settings: json['settings'] as Map<String, dynamic>,
  portForwards:
      json['portForwards'] as Map<String, dynamic>? ??
      const <String, Object?>{},
  remoteDesktopProfiles:
      json['remoteDesktopProfiles'] as Map<String, dynamic>? ??
      const <String, Object?>{},
  sshProxies:
      json['sshProxies'] as Map<String, dynamic>? ?? const <String, Object?>{},
  credentials:
      json['credentials'] as Map<String, dynamic>? ?? const <String, Object?>{},
  nodes: json['nodes'] as Map<String, dynamic>? ?? const <String, Object?>{},
  tailscaleAccounts:
      json['tailscaleAccounts'] as Map<String, dynamic>? ??
      const <String, Object?>{},
  bmcCredentials:
      json['bmcCredentials'] as Map<String, dynamic>? ??
      const <String, Object?>{},
  bmcTargets:
      json['bmcTargets'] as Map<String, dynamic>? ?? const <String, Object?>{},
  pve: json['pve'] as Map<String, dynamic>? ?? const <String, Object?>{},
  themes: json['themes'] as Map<String, dynamic>? ?? const <String, Object?>{},
  stores: json['stores'] as Map<String, dynamic>? ?? const <String, Object?>{},
  plugins:
      json['plugins'] as Map<String, dynamic>? ?? const <String, Object?>{},
);

Map<String, dynamic> _$BackupV2ToJson(_BackupV2 instance) => <String, dynamic>{
  'version': instance.version,
  'date': instance.date,
  'spis': instance.spis,
  'snippets': instance.snippets,
  'keys': instance.keys,
  'container': instance.container,
  'history': instance.history,
  'settings': instance.settings,
  'portForwards': instance.portForwards,
  'remoteDesktopProfiles': instance.remoteDesktopProfiles,
  'sshProxies': instance.sshProxies,
  'credentials': instance.credentials,
  'nodes': instance.nodes,
  'tailscaleAccounts': instance.tailscaleAccounts,
  'bmcCredentials': instance.bmcCredentials,
  'bmcTargets': instance.bmcTargets,
  'pve': instance.pve,
  'themes': instance.themes,
  'stores': instance.stores,
  'plugins': instance.plugins,
};
