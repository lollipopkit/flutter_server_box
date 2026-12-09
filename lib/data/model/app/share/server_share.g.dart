// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_share.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ServerShare _$ServerShareFromJson(Map<String, dynamic> json) => _ServerShare(
  version: (json['version'] as num).toInt(),
  spi: Spi.fromJson(json['spi'] as Map<String, dynamic>),
  keys:
      (json['keys'] as List<dynamic>?)
          ?.map((e) => PrivateKeyInfo.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <PrivateKeyInfo>[],
  pve: json['pve'] == null
      ? null
      : PveConfig.fromJson(json['pve'] as Map<String, dynamic>),
  bmc: json['bmc'] == null
      ? null
      : BmcCfg.fromJson(json['bmc'] as Map<String, dynamic>),
  proxy: json['proxy'] == null
      ? null
      : SshProxy.fromJson(json['proxy'] as Map<String, dynamic>),
  credentials:
      (json['credentials'] as List<dynamic>?)
          ?.map((e) => e as Map<String, dynamic>)
          .toList() ??
      const <Map<String, dynamic>>[],
  nodes:
      (json['nodes'] as List<dynamic>?)
          ?.map((e) => e as Map<String, dynamic>)
          .toList() ??
      const <Map<String, dynamic>>[],
  expiresAt: (json['expiresAt'] as num?)?.toInt(),
);

Map<String, dynamic> _$ServerShareToJson(_ServerShare instance) =>
    <String, dynamic>{
      'version': instance.version,
      'spi': instance.spi,
      'keys': instance.keys,
      'pve': instance.pve,
      'bmc': instance.bmc,
      'proxy': instance.proxy,
      'credentials': instance.credentials,
      'nodes': instance.nodes,
      'expiresAt': instance.expiresAt,
    };
