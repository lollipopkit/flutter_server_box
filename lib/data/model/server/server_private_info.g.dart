// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_private_info.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Spi _$SpiFromJson(Map<String, dynamic> json) => _Spi(
  name: json['name'] as String,
  ssh: json['ssh'] == null
      ? null
      : SshCredential.fromJson(json['ssh'] as Map<String, dynamic>),
  monitorHttp: json['monitorHttp'] == null
      ? null
      : MonitorHttpCredential.fromJson(
          json['monitorHttp'] as Map<String, dynamic>,
        ),
  sshEnabled: json['sshEnabled'] as bool? ?? true,
  monitorEnabled: json['monitorEnabled'] as bool? ?? true,
  local: json['local'] as bool? ?? false,
  preferredTransport: $enumDecodeNullable(
    _$ServerTransportEnumMap,
    json['preferredTransport'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  tags: (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList(),
  autoConnect: json['autoConnect'] as bool? ?? true,
  custom: json['custom'] == null
      ? null
      : ServerCustom.fromJson(json['custom'] as Map<String, dynamic>),
  wolCfg: json['wolCfg'] == null
      ? null
      : WakeOnLanCfg.fromJson(json['wolCfg'] as Map<String, dynamic>),
  envs: (json['envs'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(k, e as String),
  ),
  id: json['id'] == null ? '' : Spi.parseId(json['id']),
  customSystemType: $enumDecodeNullable(
    _$SystemTypeEnumMap,
    json['customSystemType'],
  ),
  disabledCmdTypes: (json['disabledCmdTypes'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
  routes:
      (json['routes'] as List<dynamic>?)
          ?.map((e) => ServerRoute.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <ServerRoute>[],
  dialMode: $enumDecodeNullable(
    _$DialModeEnumMap,
    json['dialMode'],
    unknownValue: JsonKey.nullForUndefinedEnumValue,
  ),
  sshUsage: json['sshUsage'] == null
      ? null
      : SshUsage.fromJson(json['sshUsage'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SpiToJson(_Spi instance) => <String, dynamic>{
  'name': instance.name,
  'ssh': ?instance.ssh?.toJson(),
  'monitorHttp': ?instance.monitorHttp?.toJson(),
  'sshEnabled': instance.sshEnabled,
  'monitorEnabled': instance.monitorEnabled,
  'local': instance.local,
  'preferredTransport': ?_$ServerTransportEnumMap[instance.preferredTransport],
  'tags': ?instance.tags,
  'autoConnect': instance.autoConnect,
  'custom': ?instance.custom?.toJson(),
  'wolCfg': ?instance.wolCfg?.toJson(),
  'envs': ?instance.envs,
  'id': instance.id,
  'customSystemType': ?_$SystemTypeEnumMap[instance.customSystemType],
  'disabledCmdTypes': ?instance.disabledCmdTypes,
  'routes': instance.routes.map((e) => e.toJson()).toList(),
  'dialMode': ?_$DialModeEnumMap[instance.dialMode],
  'sshUsage': ?instance.sshUsage?.toJson(),
};

const _$ServerTransportEnumMap = {
  ServerTransport.ssh: 'ssh',
  ServerTransport.monitorHttp: 'monitorHttp',
  ServerTransport.local: 'local',
};

const _$SystemTypeEnumMap = {
  SystemType.linux: 'linux',
  SystemType.bsd: 'bsd',
  SystemType.windows: 'windows',
};

const _$DialModeEnumMap = {
  DialMode.sequential: 'sequential',
  DialMode.race: 'race',
};
