import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/connect_credential.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/store/server.dart' show ServerChangedConcurrently;

/// Architectural guardrails ensuring new features reuse the unified
/// dual-transport failover primitives instead of hand-rolling single-transport
/// branches or bypassing `ServerConnectCredential.orderedOf` / `tryTransports`
/// / `ServerState.effectiveTransport`.
void main() {
  List<({String relPath, String code})> scanLibDartSources() {
    final libDir = Directory('lib');
    expect(
      libDir.existsSync(),
      isTrue,
      reason: 'Run tests from the repository root',
    );
    final out = <({String relPath, String code})>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final rel = entity.path.replaceAll(r'\', '/');
      if (!rel.endsWith('.dart')) continue;
      if (rel.endsWith('.g.dart') ||
          rel.endsWith('.freezed.dart') ||
          rel.endsWith('.pb.dart') ||
          rel.endsWith('.pbenum.dart') ||
          rel.endsWith('.pbjson.dart')) {
        continue;
      }
      if (rel.startsWith('lib/generated/') ||
          rel.startsWith('lib/src/rust/')) {
        continue;
      }
      final raw = entity.readAsStringSync();
      out.add((relPath: rel, code: _stripComments(raw)));
    }
    out.sort((a, b) => a.relPath.compareTo(b.relPath));
    return out;
  }

  group('transport failover architectural guardrails', () {
    test('direct genClient calls stay confined to core transport layers', () {
      const allowed = <String>{
        'lib/core/ssh/client.dart',
        'lib/data/file/transfer_worker.dart',
        'lib/data/provider/ai/global_agent_server.dart',
      };
      final pattern = RegExp(r'\bgenClient\s*\(');
      final matched = <String>{};
      final violations = <String>[];
      for (final file in scanLibDartSources()) {
        if (!pattern.hasMatch(file.code)) continue;
        matched.add(file.relPath);
        if (!allowed.contains(file.relPath)) violations.add(file.relPath);
      }
      expect(
        violations,
        isEmpty,
        reason:
            'New call sites must not call genClient() directly. Reuse '
            'ServerNotifier.ensureExec(), TerminalSession, or ServerTcpDialer '
            'with ServerConnectCredential.orderedOf() + tryTransports().',
      );
      expect(
        allowed.difference(matched),
        isEmpty,
        reason: 'Remove stale entries from genClient allowlist after refactors.',
      );
    });

    test('direct ensureShellClient calls stay confined to approved layers', () {
      const allowed = <String>{
        'lib/data/provider/server/single.dart',
        'lib/data/provider/server/tcp_dialer.dart',
        'lib/data/provider/port_forward.dart',
        'lib/view/page/file/sftp.dart',
        'lib/view/page/file/send_to.dart',
        'lib/view/page/server/widget/server_func_btns.dart',
        'lib/view/page/virt/console_connect.dart',
        'lib/data/provider/virt/libvirt_backend.dart',
      };
      final pattern = RegExp(r'\bensureShellClient\s*\(');
      final matched = <String>{};
      final violations = <String>[];
      for (final file in scanLibDartSources()) {
        if (!pattern.hasMatch(file.code)) continue;
        matched.add(file.relPath);
        if (!allowed.contains(file.relPath)) violations.add(file.relPath);
      }
      expect(
        violations,
        isEmpty,
        reason:
            'New call sites must not bypass dual-transport failover via '
            'ensureShellClient(). Use ensureExec(), ServerTcpDialer, or wrap '
            'with tryTransports() and add dual-transport failover tests.',
      );
      expect(
        allowed.difference(matched),
        isEmpty,
        reason:
            'Remove stale entries from ensureShellClient allowlist after refactors.',
      );
    });

    test('direct MonitorHttpClient construction stays confined to route/lease/sync layers', () {
      const allowed = <String>{
        'lib/core/monitor/http.dart',
        'lib/core/route/node_dialers.dart',
        'lib/view/page/monitor/update_agent.dart',
        'lib/core/service/watch_sync.dart',
        'lib/core/service/widget_sync.dart',
      };
      final pattern = RegExp(r'\bMonitorHttpClient\s*\(');
      final matched = <String>{};
      final violations = <String>[];
      for (final file in scanLibDartSources()) {
        if (!pattern.hasMatch(file.code)) continue;
        matched.add(file.relPath);
        if (!allowed.contains(file.relPath)) violations.add(file.relPath);
      }
      expect(
        violations,
        isEmpty,
        reason:
            'New code must share Monitor connections via MonitorClientLease '
            '(not raw MonitorHttpClient(...)) and participate in dual-transport '
            'failover via ServerConnectCredential.orderedOf() + tryTransports().',
      );
      expect(
        allowed.difference(matched),
        isEmpty,
        reason:
            'Remove stale entries from MonitorHttpClient allowlist after refactors.',
      );
    });

    test('UI and features read effectiveTransport rather than static spi.transport', () {
      const allowedCore = <String>{
        'lib/data/model/server/connect_credential.dart',
        'lib/data/model/server/capabilities.dart',
        'lib/data/provider/server/single.dart',
        'lib/data/terminal/terminal_session.dart',
        'lib/view/page/file/server_file.dart',
      };
      const allowedWithRuntimeOverride = <String>{
        'lib/view/page/monitor/update_agent.dart',
        'lib/view/page/ssh/tab_add.dart',
        'lib/view/page/remote_desktop/hub.dart',
        'lib/view/page/virt/console.dart',
      };

      final staticTransportPattern = RegExp(
        r'\b(?:spi|server)\s*[?!]?\s*\.\s*transport\b',
      );
      final runtimeTransportPattern = RegExp(
        r'\b(?:effectiveTransport|activeTransport|transportBadge|transportLabel|watchPresentTransportLabel)\b',
      );

      final matched = <String>{};
      final unexpected = <String>[];
      final missingRuntime = <String>[];

      for (final file in scanLibDartSources()) {
        if (!staticTransportPattern.hasMatch(file.code)) continue;
        matched.add(file.relPath);
        if (allowedCore.contains(file.relPath)) continue;
        if (allowedWithRuntimeOverride.contains(file.relPath)) {
          if (!runtimeTransportPattern.hasMatch(file.code)) {
            missingRuntime.add(file.relPath);
          }
          continue;
        }
        unexpected.add(file.relPath);
      }

      expect(
        unexpected,
        isEmpty,
        reason:
            'Do not branch on static spi.transport / server.transport in new '
            'features or UI. Use ServerConnectCredential.orderedOf() for '
            'failover ordering and ServerState.effectiveTransport / '
            'transportBadge / transportLabel for display.',
      );
      expect(
        missingRuntime,
        isEmpty,
        reason:
            'Approved UI fallback sites must prioritize runtime '
            'effectiveTransport / activeTransport over static spi.transport.',
      );
      expect(
        {...allowedCore, ...allowedWithRuntimeOverride}.difference(matched),
        isEmpty,
        reason:
            'Remove stale entries from static transport allowlist once refactored.',
      );
    });
  });

  group('unified failover primitive invariants', () {
    const ssh = SshCredential(ip: '10.0.0.10', port: 22, user: 'root');
    const monitor = MonitorHttpCredential(addr: 'https://10.0.0.10:3770');

    test('orderedOf honors prefer, deduplicates, and filters disabled transports', () {
      final dual = Spi(
        name: 'dual',
        id: 'dual-order',
        ssh: ssh,
        monitorHttp: monitor,
        preferredTransport: ServerTransport.ssh,
      );

      expect(
        ServerConnectCredential.orderedOf(dual)
            .map((c) => c.transport)
            .toList(),
        [ServerTransport.ssh, ServerTransport.monitorHttp],
      );
      expect(
        ServerConnectCredential.orderedOf(
          dual,
          prefer: ServerTransport.monitorHttp,
        ).map((c) => c.transport).toList(),
        [ServerTransport.monitorHttp, ServerTransport.ssh],
      );
      expect(
        ServerConnectCredential.orderedOf(
          dual.copyWith(sshEnabled: false),
          prefer: ServerTransport.ssh,
        ).map((c) => c.transport).toList(),
        [ServerTransport.monitorHttp],
      );
      expect(
        ServerConnectCredential.orderedOf(
          dual.copyWith(monitorEnabled: false),
          prefer: ServerTransport.monitorHttp,
        ).map((c) => c.transport).toList(),
        [ServerTransport.ssh],
      );
    });

    test('tryTransports falls over in both directions and respects security blocks', () async {
      for (final lead in [ServerTransport.ssh, ServerTransport.monitorHttp]) {
        final dual = Spi(
          name: 'dual',
          id: 'dual-${lead.name}',
          ssh: ssh,
          monitorHttp: monitor,
          preferredTransport: lead,
        );
        final candidates = ServerConnectCredential.orderedOf(dual);
        final visited = <ServerTransport>[];

        final result = await tryTransports<String>(
          candidates,
          run: (cred, {required hasNext}) async {
            visited.add(cred.transport);
            if (hasNext) throw const SocketException('primary unreachable');
            return 'ok:${cred.transport.name}';
          },
        );

        expect(visited, [candidates[0].transport, candidates[1].transport]);
        expect(result.credential.transport, candidates[1].transport);
        expect(result.value, 'ok:${candidates[1].transport.name}');
      }

      final dual = Spi(
        name: 'dual-blocked',
        id: 'dual-blocked',
        ssh: ssh,
        monitorHttp: monitor,
        preferredTransport: ServerTransport.ssh,
      );
      for (final blocked in <Object>[
        const ServerChangedConcurrently(),
        SSHHostkeyMismatch(
          SSHHostkeyType.ed25519,
          Uint8List.fromList([1, 2, 3]),
        ),
        SSHHostkeyRejected('user declined'),
        SSHHostkeyError('untyped hostkey error'),
        SSHAuthAbortError('hostkey', SSHHostkeyRejected('user declined')),
        const SSHErr(type: SSHErrType.passwordChangeRequired),
        const MonitorHttpErr(type: MonitorHttpErrType.certChanged),
        const MonitorHttpErr(type: MonitorHttpErrType.certUnconfirmed),
        const MonitorHttpErr(type: MonitorHttpErrType.cancelled),
      ]) {
        var calls = 0;
        await expectLater(
          tryTransports<String>(
            ServerConnectCredential.orderedOf(dual),
            run: (cred, {required hasNext}) async {
              calls++;
              throw blocked;
            },
          ),
          throwsA(same(blocked)),
        );
        expect(calls, 1, reason: 'must not fail over on $blocked');
      }

      // Per #2107 Failures: inside the multi-route dialer (`classifyDialFailure`),
      // BOTH SSHHostkeyMismatch and MonitorHttpErrType.certChanged map
      // symmetrically to `verificationMismatch` (excluding only the mismatched
      // node without sending credentials).
      expect(
        classifyDialFailure(
          SSHHostkeyMismatch(
            SSHHostkeyType.ed25519,
            Uint8List.fromList([1, 2, 3]),
          ),
        ),
        DialFailureClass.verificationMismatch,
      );
      expect(
        classifyDialFailure(
          const MonitorHttpErr(type: MonitorHttpErrType.certChanged),
        ),
        DialFailureClass.verificationMismatch,
      );
    });
  });
}

/// Single-pass Dart lexer that strips `//` line comments and nested
/// `/* ... */` block comments while preserving string literals (single,
/// double, triple-quoted, and raw `r'...'`/`r"..."`) and newlines.
String _stripComments(String source) {
  final out = StringBuffer();
  final len = source.length;
  var i = 0;

  bool startsWithAt(String s) =>
      i + s.length <= len && source.startsWith(s, i);

  while (i < len) {
    // Line comment
    if (startsWithAt('//')) {
      i += 2;
      while (i < len && source[i] != '\n') {
        i++;
      }
      continue;
    }

    // Nested block comment
    if (startsWithAt('/*')) {
      var depth = 1;
      i += 2;
      while (i < len && depth > 0) {
        if (startsWithAt('/*')) {
          depth++;
          i += 2;
        } else if (startsWithAt('*/')) {
          depth--;
          i += 2;
        } else {
          if (source[i] == '\n') out.write('\n');
          i++;
        }
      }
      continue;
    }

    // Raw string literals: r'...', r"...", r'''...''', r"""..."""
    final isRaw =
        source[i] == 'r' &&
        i + 1 < len &&
        (source[i + 1] == "'" || source[i + 1] == '"') &&
        (i == 0 || !RegExp(r'[A-Za-z0-9_$]').hasMatch(source[i - 1]));
    if (isRaw || source[i] == "'" || source[i] == '"') {
      if (isRaw) {
        out.write('r');
        i++;
      }
      final quote = source[i];
      final triple = startsWithAt(quote * 3);
      final delim = triple ? quote * 3 : quote;
      out.write(delim);
      i += delim.length;
      while (i < len) {
        if (!isRaw && source[i] == r'\' && i + 1 < len) {
          out.write(source.substring(i, i + 2));
          i += 2;
          continue;
        }
        if (startsWithAt(delim)) {
          out.write(delim);
          i += delim.length;
          break;
        }
        out.write(source[i]);
        i++;
      }
      continue;
    }

    out.write(source[i]);
    i++;
  }

  return out.toString();
}
