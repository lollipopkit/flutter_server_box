import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/app/bak/backup2.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/schema.dart';

void main() {
  group('LegacySpiData.fromJson accepts the pre-v3 flat layout', () {
    test('lifts every SSH key under ssh', () {
      final data = LegacySpiData.fromJson({
        'name': 'web',
        'id': 'abc',
        'ip': '10.0.0.1',
        'port': 2222,
        'user': 'deploy',
        'pwd': 'secret',
        'pubKeyId': 'key-1',
        'alterUrl': 'deploy@10.0.0.2:22',
        'jumpId': 'jump-1',
        'jumpIds': ['jump-1', 'jump-2'],
        'proxyCommand': 'nc %h %p',
        'autoConnect': false,
      });

      final ssh = data.ssh;
      expect(ssh, isNotNull);
      expect(ssh!.ip, '10.0.0.1');
      expect(ssh.port, 2222);
      expect(ssh.user, 'deploy');
      expect(ssh.pwd, 'secret');
      expect(ssh.keyId, 'key-1');
      expect(ssh.alterUrl, 'deploy@10.0.0.2:22');
      expect(ssh.resolvedJumpIds.firstOrNull, 'jump-1');
      expect(ssh.jumpIds, ['jump-1', 'jump-2']);
      expect(ssh.proxyCommand, 'nc %h %p');
      // Non-SSH fields stay put
      expect(data.base.name, 'web');
      expect(data.base.id, 'abc');
      expect(data.base.autoConnect, isFalse);
    });

    test('a record without a host yields no credential', () {
      // Monitor-only servers written by the intermediate build carried a host
      // derived from the monitor URL; ones without any host must not be given
      // an empty credential, which would look reachable
      final data = LegacySpiData.fromJson({'name': 'no-ssh', 'id': 'x'});
      expect(data.ssh, isNull);
      expect(
        LegacySpiData.fromJson({'name': 'blank', 'id': 'y', 'ip': ''}).ssh,
        isNull,
      );
    });

    test('the nested layout is passed through untouched', () {
      final data = LegacySpiData.fromJson({
        'name': 'web',
        'id': 'abc',
        'ssh': {'ip': '10.0.0.1', 'port': 22, 'user': 'root'},
      });
      expect(data.ssh?.ip, '10.0.0.1');
    });

    test('round-trips through JSON in the nested layout only', () {
      const original = LegacySpiData(
        base: Spi(name: 'web', id: 'abc'),
        ssh: SshCredential(ip: '10.0.0.1', port: 22, user: 'root'),
      );
      final encoded =
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>;
      expect(encoded.containsKey('ip'), isFalse);
      expect(encoded['ssh'], isA<Map<Object?, Object?>>());
      final decoded = LegacySpiData.fromJson(encoded);
      expect(decoded.base, original.base);
      expect(decoded.ssh, original.ssh);
    });
  });

  group('backup version guard', () {
    test('refuses an envelope from a newer build', () {
      final future = jsonEncode({
        'version': BackupV2.formatVer + 1,
        'date': 0,
        'spis': <String, Object?>{},
        'snippets': <String, Object?>{},
        'keys': <String, Object?>{},
        'container': <String, Object?>{},
        'history': <String, Object?>{},
        'settings': <String, Object?>{},
      });
      expect(
        () => BackupV2.fromJsonString(future),
        throwsA(isA<SchemaTooNewException>()),
      );
    });

    test('accepts its own and older envelopes', () {
      for (final v in [1, BackupV2.formatVer]) {
        final bak = BackupV2.fromJsonString(
          jsonEncode({
            'version': v,
            'date': 0,
            'spis': <String, Object?>{},
            'snippets': <String, Object?>{},
            'keys': <String, Object?>{},
            'container': <String, Object?>{},
            'history': <String, Object?>{},
            'settings': <String, Object?>{},
          }),
        );
        expect(bak.version, v);
      }
    });
  });

  group('SchemaVersion', () {
    test('the backup envelope and the store schema share one number', () {
      expect(BackupV2.formatVer, SchemaVersion.current);
    });
  });

  group('an unknown preferred transport', () {
    test('reads as null rather than taking the record with it', () {
      // Stored by name, and a build that grows a third transport writes a word
      // this one has never seen. Without falling back to null, decoding throws
      // and loses the *whole server* — through a backup restore, a sync, or a
      // shared QR code.
      final data = LegacySpiData.fromJson({
        'name': 'box',
        'id': 's-1',
        'ssh': {'ip': '10.0.0.1', 'port': 22, 'user': 'root'},
        'monitorHttp': {'addr': 'https://h:3770'},
        'preferredTransport': 'quicOverCarrierPigeon',
      });

      expect(data.base.name, 'box');
      expect(data.preferredTransport, isNull);
      // And falls back to the resolution an absent preference already gets.
      final lifted = LegacySpi.liftData(data);
      final nodes = {for (final n in lifted.nodes) n.id: n};
      expect(
        SpiRouteQuery.primaryTransportOf(lifted.spi, nodesById: nodes),
        ServerTransport.ssh,
      );
    });

    test('a known one still decodes', () {
      final data = LegacySpiData.fromJson({
        'name': 'box',
        'id': 's-1',
        'ssh': {'ip': '10.0.0.1', 'port': 22, 'user': 'root'},
        'monitorHttp': {'addr': 'https://h:3770'},
        'preferredTransport': 'monitorHttp',
      });

      expect(data.preferredTransport, ServerTransport.monitorHttp);
      final lifted = LegacySpi.liftData(data);
      final nodes = {for (final n in lifted.nodes) n.id: n};
      expect(
        SpiRouteQuery.primaryTransportOf(lifted.spi, nodesById: nodes),
        ServerTransport.monitorHttp,
      );
    });
  });
}
