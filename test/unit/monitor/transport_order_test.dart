import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/noninteractive.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/capabilities.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/terminal/virtual_key.dart';
import 'package:server_box/data/store/server.dart' show ServerChangedConcurrently;
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/virtual_key_support.dart';
import 'package:server_box/view/page/file/server_file.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/test_db.dart';

/// What the order in the server editor actually decides.
///
/// A server carrying both transports can be reached either way, so for every
/// feature both of them can serve, the one the user put first is the one that
/// serves it. That used to be true of status and commands only: the terminal
/// and the file browser each had a rule of their own that came down to "SSH
/// wins wherever it exists", so a server dragged agent-first kept both of them
/// on sshd and nothing said why.
void main() {
  setUp(openTestDb);
  tearDown(closeTestDb);

  const full = MonitorAccess.granted;

  Spi server({
    bool withSsh = true,
    bool withMonitor = true,
    ServerTransport? prefer,
  }) {
    if (withSsh && withMonitor) {
      return seedDualServer(
        name: 'test',
        host: 'host',
        port: 22,
        user: 'root',
        sshPwd: 'p',
        monitorUrl: 'https://agent:3770',
        monitorFirst: prefer == ServerTransport.monitorHttp,
      );
    }
    if (withSsh) {
      return seedSshServer(
        name: 'test',
        host: 'host',
        port: 22,
        user: 'root',
        pwd: 'p',
      );
    }
    return seedMonitorServer(
      name: 'test',
      url: 'https://agent:3770',
    );
  }

  group('the shell', () {
    test('goes to the agent when the agent leads and grants one', () {
      final spi = server(prefer: ServerTransport.monitorHttp);
      expect(serverShellUsesAgent(spi, full), isTrue);
    });

    test('goes to SSH when SSH leads, however the agent is configured', () {
      final spi = server(prefer: ServerTransport.ssh);
      expect(serverShellUsesAgent(spi, full), isFalse);
    });

    test('goes to SSH when nothing is preferred', () {
      // The default this field has always had: a server that gains an agent
      // does not quietly lose the terminal it was using.
      expect(serverShellUsesAgent(server(), full), isFalse);
    });

    test('falls back to SSH when the agent leads but refuses', () {
      // A preference the agent will not honour is not honoured into a dead
      // end. The alternative is a terminal that refuses to open on a server
      // whose sshd is right there.
      final spi = server(prefer: ServerTransport.monitorHttp);
      expect(serverShellUsesAgent(spi, MonitorAccess.none), isFalse);
      expect(serverShellUsesAgent(spi, null), isFalse);
    });

    test('uses the agent when SSH leads but activeTransport has failed over to Monitor', () {
      final spi = server(prefer: ServerTransport.ssh);
      expect(
        serverShellUsesAgent(
          spi,
          full,
          activeTransport: ServerTransport.monitorHttp,
        ),
        isTrue,
      );
      expect(
        serverShellUsesAgent(
          spi,
          MonitorAccess.none,
          activeTransport: ServerTransport.monitorHttp,
        ),
        isFalse,
      );
      // Monitor-preferred server currently active on SSH stays on SSH.
      final monitorFirst = server(prefer: ServerTransport.monitorHttp);
      expect(
        serverShellUsesAgent(
          monitorFirst,
          full,
          activeTransport: ServerTransport.ssh,
        ),
        isFalse,
      );
    });

    test('is the agent for a server that has no SSH at all', () {
      final spi = server(withSsh: false);
      expect(serverShellUsesAgent(spi, full), isTrue);
    });
  });

  group('the tmux key', () {
    // An agent's PTY has no exec channel, so the switcher cannot list
    // anything — and a key drawn on a strip that does nothing when tapped is
    // the failure `worksOn` exists to prevent.
    bool tmuxOn(Spi spi, MonitorAccess? granted) => VirtualKey.tmux.worksOn(
      ServerSource(spi),
      shellUsesAgent: serverShellUsesAgent(spi, granted),
    );

    test('is gone when the shell is the agent PTY', () {
      expect(tmuxOn(server(prefer: ServerTransport.monitorHttp), full), isFalse);
    });

    test('is there when the shell is SSH', () {
      expect(tmuxOn(server(prefer: ServerTransport.ssh), full), isTrue);
      expect(tmuxOn(server(), full), isTrue);
    });

    // What the old predicate got wrong. It read `Spi.transport`, which says
    // the agent leads; the grant says the agent will not serve a shell, so
    // SSH carries the session and tmux works on it perfectly well. The key
    // was hidden on the one server that is configured both ways.
    test('is there when the agent leads but will not serve a shell', () {
      final spi = server(prefer: ServerTransport.monitorHttp);
      expect(tmuxOn(spi, MonitorAccess.none), isTrue);
      expect(tmuxOn(spi, null), isTrue);
    });

    test('is gone on a server with no SSH to fall back to', () {
      expect(tmuxOn(server(withSsh: false), full), isFalse);
    });
  });

  group('the file browser', () {
    test('uses the agent when the agent leads and has its file API', () {
      final spi = server(prefer: ServerTransport.monitorHttp);
      expect(serverFilesUseAgent(spi, full), isTrue);
    });

    test('uses SFTP when SSH leads', () {
      final spi = server(prefer: ServerTransport.ssh);
      expect(serverFilesUseAgent(spi, full), isFalse);
    });

    test('uses SFTP when the agent leads but refuses', () {
      final spi = server(prefer: ServerTransport.monitorHttp);
      expect(serverFilesUseAgent(spi, MonitorAccess.none), isFalse);
      expect(serverFilesUseAgent(spi, null), isFalse);
      // Not `ServerCapabilities.files`, which is the union and so answers true
      // for every server with an SSH credential however the agent is
      // configured — asking it here put the agent's page in front of a server
      // whose agent serves no files.
      expect(
        ServerCapabilities.ofSpi(spi, granted: MonitorAccess.none)
            .files,
        isTrue,
      );
    });

    test('uses the agent for a server with no byte stream to run SFTP on', () {
      // The case the file API exists for: an agent on a host whose sshd this
      // app cannot reach. No order to resolve, so the grant decides alone.
      final spi = server(withSsh: false);
      expect(serverFilesUseAgent(spi, full), isTrue);
    });

    test('uses the agent when SSH leads but activeTransport has failed over to Monitor', () {
      final spi = server(prefer: ServerTransport.ssh);
      expect(
        serverFilesUseAgent(
          spi,
          full,
          activeTransport: ServerTransport.monitorHttp,
        ),
        isTrue,
      );
      expect(
        serverFilesUseAgent(
          spi,
          MonitorAccess.none,
          activeTransport: ServerTransport.monitorHttp,
        ),
        isFalse,
      );
      // Monitor-preferred server currently active on SSH uses SSH for Send To.
      final monitorFirst = server(prefer: ServerTransport.monitorHttp);
      expect(
        serverFilesUseAgent(
          monitorFirst,
          full,
          activeTransport: ServerTransport.ssh,
        ),
        isFalse,
      );
    });

    test('never uses the agent on a server that has none', () {
      final spi = server(withMonitor: false);
      expect(serverFilesUseAgent(spi, full), isFalse);
      expect(
        ServerCapabilities.ofSpi(spi).byteStream,
        isTrue,
        reason: 'SFTP is the remaining answer',
      );
    });
  });

  group('a command', () {
    // `ensureExec` already followed the order; this is the assertion that the
    // three now agree, which is the whole point of the change.
    test('goes the same way the shell and the files do', () {
      for (final prefer in ServerTransport.values) {
        final spi = server(prefer: prefer);
        final leads = SpiRouteQuery.primaryTransportOf(spi);
        final agentLeads = leads == ServerTransport.monitorHttp;
        expect(
          agentLeads,
          prefer == ServerTransport.monitorHttp,
          reason: 'exec follows $prefer',
        );
        expect(serverShellUsesAgent(spi, full), agentLeads);
        expect(serverFilesUseAgent(spi, full), agentLeads);
      }
    });
  });

  group('isTransportFailoverBlocked', () {
    test('blocks security rejections, cancellations, interaction gates, and concurrent edits', () {
      expect(
        isTransportFailoverBlocked(const ServerChangedConcurrently()),
        isTrue,
      );
      expect(isTransportFailoverBlocked(SSHHostkeyError('mismatch')), isTrue);
      expect(isTransportFailoverBlocked(SshInteractionRequired()), isTrue);
      expect(
        isTransportFailoverBlocked(
          SSHAuthAbortError('hostkey', SSHHostkeyError('mismatch')),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          SSHSocketError(SSHHostkeyError('mismatch')),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          const SSHErr(type: SSHErrType.passwordChangeRequired),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          SSHErr(
            type: SSHErrType.connect,
            cause: SSHHostkeyError('mismatch'),
          ),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          const MonitorHttpErr(type: MonitorHttpErrType.certChanged),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          const MonitorHttpErr(type: MonitorHttpErrType.certUnconfirmed),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(
          const MonitorHttpErr(type: MonitorHttpErrType.cancelled),
        ),
        isTrue,
      );
      expect(
        isTransportFailoverBlocked(const SshAuthCancelled()),
        isTrue,
      );
    });

    test('allows failover on network drops, timeouts, and ordinary transport errors', () {
      expect(
        isTransportFailoverBlocked(const SocketException('unreachable')),
        isFalse,
      );
      expect(isTransportFailoverBlocked(TimeoutException('timed out')), isFalse);
      expect(
        isTransportFailoverBlocked(SSHAuthAbortError('Authentication timed out')),
        isFalse,
      );
      expect(
        isTransportFailoverBlocked(
          SSHAuthAbortError(
            'Connection closed',
            SSHSocketError(const SocketException('rst')),
          ),
        ),
        isFalse,
      );
      expect(
        isTransportFailoverBlocked(
          SSHAuthAbortError('Handshake failed', SSHHandshakeError('eof')),
        ),
        isFalse,
      );
      expect(isTransportFailoverBlocked(SSHAuthFailError('denied')), isFalse);
      expect(
        isTransportFailoverBlocked(
          const MonitorHttpErr(type: MonitorHttpErrType.net),
        ),
        isFalse,
      );
      expect(
        isTransportFailoverBlocked(
          const MonitorHttpErr(type: MonitorHttpErrType.notGranted),
        ),
        isFalse,
      );
    });
  });

  group('isSftpTransportFailure', () {
    test('returns true for dropped connections and aborted SFTP channels', () {
      expect(
        isSftpTransportFailure(
          SftpStatusError(SftpStatusCode.noConnection, 'no connection'),
        ),
        isTrue,
      );
      expect(
        isSftpTransportFailure(
          SftpStatusError(SftpStatusCode.connectionLost, 'connection lost'),
        ),
        isTrue,
      );
      expect(
        isSftpTransportFailure(SftpAbortError('channel closed')),
        isTrue,
      );
    });

    test('returns false for path-level SFTP errors and non-SFTP exceptions', () {
      expect(
        isSftpTransportFailure(
          SftpStatusError(SftpStatusCode.noSuchFile, 'missing'),
        ),
        isFalse,
      );
      expect(
        isSftpTransportFailure(
          SftpStatusError(SftpStatusCode.permissionDenied, 'denied'),
        ),
        isFalse,
      );
      expect(
        isSftpTransportFailure(_FakeSftpExtensionError()),
        isFalse,
      );
      expect(
        isSftpTransportFailure(const SocketException('raw socket')),
        isFalse,
      );
    });
  });
}

final class _FakeSftpExtensionError implements SftpExtensionError {
  @override
  String get message => 'unsupported';
}
