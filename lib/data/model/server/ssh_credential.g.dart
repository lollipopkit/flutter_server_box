// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ssh_credential.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SshCredential _$SshCredentialFromJson(Map<String, dynamic> json) =>
    SshCredential(
      ip: json['ip'] as String,
      port: (json['port'] as num?)?.toInt() ?? 22,
      user: json['user'] as String? ?? 'root',
      pwd: json['pwd'] as String?,
      keyId: json['pubKeyId'] as String?,
      keyIds: (json['keyIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      identityFiles: (json['identityFiles'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      identityAgent: json['identityAgent'] as String?,
      forwardAgent: json['forwardAgent'] as bool? ?? false,
      controlPath: json['controlPath'] as String?,
      alterUrl: json['alterUrl'] as String?,
      jumpIds: (json['jumpIds'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      proxyId: json['proxyId'] as String?,
      tailscaleAccountId: json['tailscaleAccountId'] as String?,
      proxyCommand: json['proxyCommand'] as String?,
      tailcatAddress: json['tailcatAddress'] as String?,
      tailcatDerpMapUrl: json['tailcatDerpMapUrl'] as String?,
      fileTransport:
          $enumDecodeNullable(
            _$SshFileTransportEnumMap,
            json['fileTransport'],
            unknownValue: SshFileTransport.sftp,
          ) ??
          SshFileTransport.sftp,
      allowLegacyAlgorithms: json['allowLegacyAlgorithms'] as bool? ?? false,
      moshEnabled: json['moshEnabled'] as bool? ?? false,
      moshPort: json['moshPort'] as String?,
      moshServerPath: json['moshServerPath'] as String?,
      moshPrediction:
          $enumDecodeNullable(
            _$MoshPredictionEnumMap,
            json['moshPrediction'],
            unknownValue: MoshPrediction.adaptive,
          ) ??
          MoshPrediction.adaptive,
    );

Map<String, dynamic> _$SshCredentialToJson(SshCredential instance) =>
    <String, dynamic>{
      'ip': instance.ip,
      'port': instance.port,
      'user': instance.user,
      'pwd': ?instance.pwd,
      'keyIds': ?instance.keyIds,
      'identityFiles': ?instance.identityFiles,
      'identityAgent': ?instance.identityAgent,
      'forwardAgent': instance.forwardAgent,
      'controlPath': ?instance.controlPath,
      'alterUrl': ?instance.alterUrl,
      'jumpIds': ?instance.jumpIds,
      'proxyId': ?instance.proxyId,
      'tailscaleAccountId': ?instance.tailscaleAccountId,
      'proxyCommand': ?instance.proxyCommand,
      'tailcatAddress': ?instance.tailcatAddress,
      'tailcatDerpMapUrl': ?instance.tailcatDerpMapUrl,
      'fileTransport': _$SshFileTransportEnumMap[instance.fileTransport]!,
      'allowLegacyAlgorithms': instance.allowLegacyAlgorithms,
      'moshEnabled': instance.moshEnabled,
      'moshPort': ?instance.moshPort,
      'moshServerPath': ?instance.moshServerPath,
      'moshPrediction': _$MoshPredictionEnumMap[instance.moshPrediction]!,
    };

const _$SshFileTransportEnumMap = {
  SshFileTransport.sftp: 'sftp',
  SshFileTransport.scp: 'scp',
};

const _$MoshPredictionEnumMap = {
  MoshPrediction.adaptive: 'adaptive',
  MoshPrediction.always: 'always',
  MoshPrediction.never: 'never',
};
