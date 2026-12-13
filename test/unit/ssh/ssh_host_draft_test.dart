import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh_discovery/ssh_host_draft.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/route_ids.dart';

import '../../helpers/rust_lib_helper.dart';

void main() {
  setUpAll(initRustLibForTest);

  List<String> noJumps(String _) => const [];
  String? noAccount(String _) => null;

  test('a direct host is one route to its own node, signed in as its user', () {
    final draft = SshHostDraft(name: 'nas', host: '10.0.0.5', port: 2222, user: 'me')
        .withId('s');
    final server = draft.toServer(
      jumpNodeIds: noJumps,
      tailscaleAccountName: noAccount,
    );
    final node = server.nodes.single as SshNode;
    expect(server.spi.routes.single.nodeId, node.id);
    expect((node.id, node.host, node.port, node.ownerServerId, node.via), (
      RouteIds.sshNode('s'),
      '10.0.0.5',
      2222,
      's',
      null,
    ));
    final cred = server.credentials.single;
    expect((cred.id, cred.ownerServerId), (RouteIds.sshCredential('s'), 's'));
    expect(node.credentialId, cred.id);
  });

  test('each node of a jump is a route, the alternate after it', () {
    final draft = SshHostDraft(
      name: 'db',
      host: '10.0.0.2',
      jumpServerIds: const ['j'],
    ).withId('s').withAlternate((host: 'db.example.com', port: 22));
    final server = draft.toServer(
      jumpNodeIds: (id) => id == 'j' ? const ['j1', 'j2'] : const [],
      tailscaleAccountName: noAccount,
    );
    expect(
      [for (final n in server.nodes.cast<SshNode>()) (n.host, n.via)],
      [
        ('10.0.0.2', 'j1'),
        ('db.example.com', 'j1'),
        ('10.0.0.2', 'j2'),
        ('db.example.com', 'j2'),
      ],
    );
    expect(server.spi.routes.every((r) => r.enabled), isTrue);
  });

  test('a jump no node reaches is refused, not dialed around', () {
    final draft = SshHostDraft(
      name: 'db',
      host: '10.0.0.2',
      jumpServerIds: const ['gone'],
    );
    expect(
      () => draft.toServer(jumpNodeIds: noJumps, tailscaleAccountName: noAccount),
      throwsStateError,
    );
  });

  test('one jump no node reaches is refused, though another resolves', () {
    final draft = SshHostDraft(
      name: 'db',
      host: '10.0.0.2',
      jumpServerIds: const ['j', 'gone'],
    );
    expect(
      () => draft.toServer(
        jumpNodeIds: (id) => id == 'j' ? const ['j1'] : const [],
        tailscaleAccountName: noAccount,
      ),
      throwsStateError,
    );
  });

  test('a Tailscale hop is the shared node of its account, for both addresses', () {
    final draft = SshHostDraft(
      name: 'nas',
      host: 'nas.example.ts.net',
      tailscaleAccountId: 'acct',
    ).withId('s').withAlternate((host: '100.64.0.5', port: 22));
    final server = draft.toServer(
      jumpNodeIds: noJumps,
      tailscaleAccountName: (id) => id == 'acct' ? 'home' : null,
    );
    final shared = server.sharedTailscaleNodes.single;
    expect((shared.id, shared.name, shared.accountId), (
      RouteIds.tailscaleNode('acct'),
      'home',
      'acct',
    ));
    expect(server.nodes.cast<SshNode>().map((n) => n.via), [shared.id, shared.id]);
    expect(
      () => draft.toServer(jumpNodeIds: noJumps, tailscaleAccountName: noAccount),
      throwsStateError,
    );
  });

  test('a ProxyCommand reaches the host only; its alternate is direct and off', () {
    final draft = SshHostDraft(
      name: 'edge',
      host: 'edge.example.com',
      proxyCommand: 'cloudflared access ssh --hostname %h',
    ).withId('s').withAlternate((host: '10.0.0.9', port: 22));
    final server = draft.toServer(
      jumpNodeIds: noJumps,
      tailscaleAccountName: noAccount,
    );
    final command = server.nodes.whereType<CommandNode>().single;
    expect((command.ownerServerId, command.command), (
      's',
      'cloudflared access ssh --hostname %h',
    ));
    final ssh = server.nodes.whereType<SshNode>().toList();
    expect([for (final n in ssh) n.via], [command.id, null]);
    expect([for (final r in server.spi.routes) r.enabled], [true, false]);
  });
}
