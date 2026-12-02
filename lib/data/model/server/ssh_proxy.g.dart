// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ssh_proxy.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SshProxy _$SshProxyFromJson(Map<String, dynamic> json) => SshProxy(
  id: json['id'] as String,
  name: json['name'] as String,
  type:
      $enumDecodeNullable(
        _$SshProxyTypeEnumMap,
        json['type'],
        unknownValue: SshProxyType.socks5,
      ) ??
      SshProxyType.socks5,
  host: json['host'] as String,
  port: (json['port'] as num).toInt(),
  user: json['user'] as String?,
  pwd: json['pwd'] as String?,
);

Map<String, dynamic> _$SshProxyToJson(SshProxy instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'type': _$SshProxyTypeEnumMap[instance.type]!,
  'host': instance.host,
  'port': instance.port,
  'user': instance.user,
  'pwd': instance.pwd,
};

const _$SshProxyTypeEnumMap = {
  SshProxyType.socks5: 'socks5',
  SshProxyType.http: 'http',
};
