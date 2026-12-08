// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tailscale_account.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

TailscaleAccount _$TailscaleAccountFromJson(Map<String, dynamic> json) =>
    TailscaleAccount(
      id: json['id'] as String,
      name: json['name'] as String,
      controlUrl: json['controlUrl'] as String?,
      hostname: json['hostname'] as String?,
      authMode:
          $enumDecodeNullable(
            _$TailscaleAuthModeEnumMap,
            json['authMode'],
            unknownValue: TailscaleAuthMode.interactive,
          ) ??
          TailscaleAuthMode.interactive,
      authKey: json['authKey'] as String?,
      ephemeral: json['ephemeral'] as bool? ?? false,
    );

Map<String, dynamic> _$TailscaleAccountToJson(TailscaleAccount instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'controlUrl': ?instance.controlUrl,
      'hostname': ?instance.hostname,
      'authMode': _$TailscaleAuthModeEnumMap[instance.authMode]!,
      'authKey': ?instance.authKey,
      'ephemeral': instance.ephemeral,
    };

const _$TailscaleAuthModeEnumMap = {
  TailscaleAuthMode.interactive: 'interactive',
  TailscaleAuthMode.authKey: 'authKey',
};
