import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/config.dart';
import 'package:server_box/core/ssh/control_master.dart';
import 'package:server_box/data/model/route/node.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  test('%h and %C take the host lowercased, as OpenSSH does', () {
    String? expand(String host) => SSHConfig.expandControlPath(
      '/tmp/cm-%C-%h',
      hostname: host,
      remoteUser: 'u',
      port: 22,
      localHost: 'mac.local',
    );

    expect(expand('MyBox.Example.COM'), expand('mybox.example.com'));
    expect(expand('MyBox.Example.COM'), endsWith('-mybox.example.com'));
  });

  group('the master\'s connection is the one with the token',
      skip: !controlMasterSupported, () {
    late Directory dir;
    late ServerSocket listener;
    late String path;
    final token = Uint8List.fromList(List.generate(16, (i) => i + 1));

    setUp(() async {
      dir = await Directory('/tmp').createTemp('sbmuxt');
      path = '${dir.path}/s';
      listener = await ServerSocket.bind(
        InternetAddress(path, type: InternetAddressType.unix),
        0,
      );
    });

    tearDown(() async {
      await listener.close();
      await dir.delete(recursive: true);
    });

    Future<Socket> dial() =>
        Socket.connect(InternetAddress(path, type: InternetAddressType.unix), 0);

    test('one that connects first without it is turned away', () async {
      final accept = StdioAccept(listener, token);

      final impostor = await dial();
      impostor.add(Uint8List(16));
      final turnedAway = impostor.drain<void>().then((_) => true);

      final real = await dial();
      // The token in two pieces, the stream right behind it.
      real.add(token.sublist(0, 5));
      await real.flush();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      real.add([...token.sublist(5), ...utf8.encode('SSH-2.0-x')]);
      await real.flush();

      final ours = await accept.socket.timeout(const Duration(seconds: 2));
      final first = await ours.stream.first.timeout(const Duration(seconds: 2));
      expect(utf8.decode(first), 'SSH-2.0-x');
      expect(await turnedAway.timeout(const Duration(seconds: 2)), isTrue);

      accept.cancel();
      ours.destroy();
      real.destroy();
    });

    test('cancelled, a connection still being read is closed', () async {
      final accept = StdioAccept(listener, token);
      final pending = await dial();
      pending.add(token.sublist(0, 3));
      await pending.flush();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      accept.cancel();

      await pending.drain<void>().timeout(const Duration(seconds: 2));
    });

    test(
      'openThroughMasterNode skips master reuse when jump has a via hop or empty host',
      () async {
        await initRustLibForTest();
        var connections = 0;
        final sub = listener.listen((socket) {
          connections++;
          socket.destroy();
        });
        addTearDown(sub.cancel);

        final withVia = SshNode(
          id: 'j1',
          ownerServerId: 's1',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c1',
          via: 'proxy-1',
          controlPath: path,
        );
        expect(
          await openThroughMasterNode(
            withVia,
            user: 'root',
            originalHost: 'jump-via',
            host: '10.0.0.2',
            port: 22,
            timeout: const Duration(seconds: 2),
          ),
          isNull,
        );
        expect(connections, 0);

        final emptyHost = SshNode(
          id: 'j-empty',
          ownerServerId: 's2',
          host: '',
          port: 22,
          credentialId: 'c1',
          controlPath: path,
        );
        expect(
          await openThroughMasterNode(
            emptyHost,
            user: 'root',
            originalHost: 'jump-empty',
            host: '10.0.0.2',
            port: 22,
            timeout: const Duration(seconds: 2),
          ),
          isNull,
        );
        expect(connections, 0);

        // Control group: direct SshNode (via == null) dials the ControlMaster
        // Unix socket at `path`.
        final directJump = SshNode(
          id: 'j3',
          ownerServerId: 's3',
          host: '10.0.0.1',
          port: 22,
          credentialId: 'c1',
          controlPath: path,
        );
        await openThroughMasterNode(
          directJump,
          user: 'root',
          originalHost: 'jump-direct',
          host: '10.0.0.2',
          port: 22,
          timeout: const Duration(seconds: 2),
        ).catchError((_) => null);
        expect(connections, greaterThan(0));
      },
    );

    test(
      'openThroughMasterNode expands %n from jump.alias rather than display originalHost (#2145)',
      () async {
        await initRustLibForTest();
        final aliasPath = '${dir.path}/cm-bastion';
        final aliasListener = await ServerSocket.bind(
          InternetAddress(aliasPath, type: InternetAddressType.unix),
          0,
        );
        addTearDown(aliasListener.close);
        var aliasConnections = 0;
        final sub = aliasListener.listen((socket) {
          aliasConnections++;
          socket.destroy();
        });
        addTearDown(sub.cancel);

        final template = '${dir.path}/cm-%n';

        // Without alias, %n expands to display name `bastion (ops@2200)`,
        // which has no socket, so master reuse returns null without dialing.
        final withoutAlias = SshNode(
          id: 'j-no-alias',
          ownerServerId: 's-copy',
          host: '10.0.0.1',
          port: 2200,
          credentialId: 'c1',
          controlPath: template,
        );
        expect(
          await openThroughMasterNode(
            withoutAlias,
            user: 'ops',
            originalHost: 'bastion (ops@2200)',
            host: '10.0.0.2',
            port: 22,
            timeout: const Duration(seconds: 2),
          ),
          isNull,
        );
        expect(aliasConnections, 0);

        // With alias `'bastion'`, %n resolves to `cm-bastion` and dials it.
        final withAlias = withoutAlias.copyWith(alias: () => 'bastion');
        await openThroughMasterNode(
          withAlias,
          user: 'ops',
          originalHost: 'bastion (ops@2200)',
          host: '10.0.0.2',
          port: 22,
          timeout: const Duration(seconds: 2),
        ).catchError((_) => null);
        expect(aliasConnections, greaterThan(0));
      },
    );
  });
}
