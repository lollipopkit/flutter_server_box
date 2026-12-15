/// Which virtual keys a terminal can actually use.
///
/// Some of them act on a *server*, and on a shell that is not on one — this
/// device's, and the Linux systems installed in it — they used to return
/// without a word: the strip drew them, they took a tap, and nothing happened.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/data/model/route/node.dart' show NodeKind;
import 'package:server_box/data/model/server/monitor/monitor_capabilities.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/virtual_key_support.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

Spi _ssh({String user = 'me'}) =>
    seedSshServer(id: 's-1', name: 'box', host: '10.0.0.1', user: user);

Spi _monitor() =>
    seedMonitorServer(id: 's-2', name: 'agent', url: 'https://10.0.0.2');

const _local = LocalSource();

void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);
  group('a shell on this device', () {
    test('is offered nothing that needs a server', () {
      // The report this exists for: on a Linux system installed in the app,
      // the file, sudo and tmux keys were all dead buttons.
      expect(VirtualKey.sftp.worksOn(_local), isFalse);
      expect(VirtualKey.sudo.worksOn(_local), isFalse);
    });

    test('drives tmux, except where a command is cmd', () {
      // The guest and the host shell both run a POSIX `sh` beside the
      // terminal, which is all tmux needs; Windows runs `cmd /C`. iOS is off
      // for now, and this suite does not run there.
      for (final source in [_local, const LocalSource(rootfs: true)]) {
        expect(VirtualKey.tmux.worksOn(source), !Platform.isWindows);
      }
    });

    test('keeps everything the terminal itself does', () {
      // Including snippets: a snippet is a script typed into whatever shell is
      // there, and the ones naming no server run here perfectly well. That key
      // used to bail for want of a server it never needed.
      for (final key in [
        VirtualKey.snippet,
        VirtualKey.ime,
        VirtualKey.ctrl,
        VirtualKey.esc,
        VirtualKey.up,
        VirtualKey.f1,
        VirtualKey.slash,
      ]) {
        expect(
          key.worksOn(_local),
          isTrue,
          reason: "${key.name} is the terminal's own",
        );
      }
    });
  });

  group('a server over SSH', () {
    test('is offered all of them', () {
      for (final key in VirtualKey.values) {
        expect(key.worksOn(ServerSource(_ssh())), isTrue, reason: key.name);
      }
    });

    test('except sudo where the session is already root', () {
      // The same rule the toolbar's own sudo button applies, so the two cannot
      // disagree about the same server.
      expect(VirtualKey.sudo.worksOn(ServerSource(_ssh(user: 'root'))), isFalse);
    });
  });

  group('a server reached through its monitor agent', () {
    test('has files and a shell, but nothing to drive tmux with', () {
      final spi = _monitor();
      // tmux needs a channel that does not echo what is written into it, and
      // the agent carries no exec channel at all.
      expect(VirtualKey.tmux.worksOn(ServerSource(spi)), isFalse);
      // The file key opens `ServerFilePage`, which serves a monitor server
      // from the agent's own file API.
      expect(VirtualKey.sftp.worksOn(ServerSource(spi)), isTrue);
      expect(VirtualKey.snippet.worksOn(ServerSource(spi)), isTrue);
    });

    test('and nothing to insert a sudo password from', () {
      // A monitor-only server carries no SSH route at all, so there is no
      // SSH password to insert for sudo.
      final spi = _monitor();
      expect(SpiRouteQuery.hasEnabledKind(spi, NodeKind.ssh), isFalse);
      expect(VirtualKey.sudo.worksOn(ServerSource(spi)), isFalse);
    });

    test('enables tmux when the agent advertises tmux_control', () {
      final spi = _monitor();
      final supportsTmux = resolveTerminalTmuxSupport(
        backend: null,
        spi: spi,
        shellUsesAgent: true,
        agentCapabilities: const MonitorCapabilities(
          features: {MonitorFeature.tmuxControl},
        ),
      );
      expect(supportsTmux, isTrue);
      expect(
        VirtualKey.tmux.worksOn(
          ServerSource(spi),
          shellUsesAgent: true,
          supportsTmux: supportsTmux,
        ),
        isTrue,
      );
    });

    test('keeps tmux disabled when an older agent lacks tmux_control', () {
      final spi = _monitor();
      final supportsTmux = resolveTerminalTmuxSupport(
        backend: null,
        spi: spi,
        shellUsesAgent: true,
        agentCapabilities: const MonitorCapabilities(features: {'tmux'}),
      );
      expect(supportsTmux, isFalse);
      expect(
        VirtualKey.tmux.worksOn(
          ServerSource(spi),
          shellUsesAgent: true,
          supportsTmux: supportsTmux,
        ),
        isFalse,
      );
    });

    test('hides sudo on a dual-transport server when the shell runs on Monitor', () {
      final spi = seedDualServer(
        id: 's-dual',
        name: 'dual',
        host: '10.0.0.3',
        user: 'me',
        monitorUrl: 'https://10.0.0.3:3770',
      );
      expect(
        VirtualKey.sudo.worksOn(ServerSource(spi), shellUsesAgent: true),
        isFalse,
      );
      expect(
        VirtualKey.sudo.worksOn(ServerSource(spi), shellUsesAgent: false),
        isTrue,
      );
    });
  });

  group('a server with Mosh enabled', () {
    test('disables tmux before connect unless Mosh is bypassed', () {
      final spi = _ssh().copyWith(
        sshUsage: const SshUsage(moshEnabled: true),
      );
      final moshSupport = resolveTerminalTmuxSupport(
        backend: null,
        spi: spi,
        shellUsesAgent: false,
      );
      expect(moshSupport, isFalse);
      expect(
        VirtualKey.tmux.worksOn(ServerSource(spi), supportsTmux: moshSupport),
        isFalse,
      );

      final bypassedSupport = resolveTerminalTmuxSupport(
        backend: null,
        spi: spi,
        shellUsesAgent: false,
        bypassMosh: true,
      );
      expect(bypassedSupport, isNull);
      expect(
        VirtualKey.tmux.worksOn(
          ServerSource(spi),
          supportsTmux: bypassedSupport,
        ),
        isTrue,
      );
    });
  });
}
