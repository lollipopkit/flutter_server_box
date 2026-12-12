import 'dart:io';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/store/server.dart' show ServerChangedConcurrently;

/// Architectural guardrails ensuring new features reuse the unified
/// route-level failover primitives instead of hand-rolling single-transport
/// branches or bypassing `SpiRouteQuery.orderedTransportsOf` /
/// `tryServerTransports` / `ServerState.effectiveTransport`.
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
    test('direct route dials stay confined to approved layers', () {
      const allowed = <String>{
        'lib/data/file/transfer_worker.dart',
        'lib/data/provider/ai/global_agent_server.dart',
        'lib/data/provider/server/single.dart',
        'lib/data/terminal/terminal_session.dart',
      };
      final pattern = RegExp(
        r'\bRouteDialService\.(dialSsh|dialSpi|dialGraph)\s*\(',
      );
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
            'New call sites must not dial a route directly. Reuse '
            'ServerNotifier.ensureExec(), TerminalSession, or ServerTcpDialer '
            'with SpiRouteQuery.orderedTransportsOf() + tryServerTransports().',
      );
      expect(
        allowed.difference(matched),
        isEmpty,
        reason: 'Remove stale entries from the route dial allowlist after refactors.',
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
            'New call sites must not bypass route failover via '
            'ensureShellClient(). Use ensureExec(), ServerTcpDialer, or wrap '
            'with tryServerTransports() and add dual-transport failover tests.',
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
            'New code must share Monitor connections via '
            'RouteDialService.acquireMonitor (not raw MonitorHttpClient(...)) and participate '
            'in failover via SpiRouteQuery.orderedTransportsOf() + tryServerTransports().',
      );
      expect(
        allowed.difference(matched),
        isEmpty,
        reason:
            'Remove stale entries from MonitorHttpClient allowlist after refactors.',
      );
    });

    test('UI and features read effectiveTransport rather than static spi.transport', () {
      const allowedCore = <String>{};
      const allowedWithRuntimeOverride = <String>{};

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
            'features or UI. Use SpiRouteQuery.orderedTransportsOf() for '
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
    const sshNode = SshNode(
      id: 'n-ssh',
      ownerServerId: 'dual-order',
      host: '10.0.0.10',
      port: 22,
      credentialId: 'c-ssh',
    );
    final monNode = MonitorNode(
      id: 'n-mon',
      ownerServerId: 'dual-order',
      url: Uri.parse('https://10.0.0.10:3770'),
      credentialId: 'c-mon',
    );
    final nodes = <String, Node>{sshNode.id: sshNode, monNode.id: monNode};

    test('orderedTransportsOf honors prefer, deduplicates, and filters disabled routes', () {
      const dual = Spi(
        name: 'dual',
        id: 'dual-order',
        routes: [
          ServerRoute(nodeId: 'n-ssh'),
          ServerRoute(nodeId: 'n-mon'),
        ],
      );

      expect(
        SpiRouteQuery.orderedTransportsOf(dual, nodesById: nodes),
        [ServerTransport.ssh, ServerTransport.monitorHttp],
      );
      expect(
        SpiRouteQuery.orderedTransportsOf(
          dual,
          prefer: ServerTransport.monitorHttp,
          nodesById: nodes,
        ),
        [ServerTransport.monitorHttp, ServerTransport.ssh],
      );
      expect(
        SpiRouteQuery.orderedTransportsOf(
          dual.copyWith(
            routes: const [
              ServerRoute(nodeId: 'n-ssh', enabled: false),
              ServerRoute(nodeId: 'n-mon'),
            ],
          ),
          prefer: ServerTransport.ssh,
          nodesById: nodes,
        ),
        [ServerTransport.monitorHttp],
      );
      expect(
        SpiRouteQuery.orderedTransportsOf(
          dual.copyWith(
            routes: const [
              ServerRoute(nodeId: 'n-ssh'),
              ServerRoute(nodeId: 'n-mon', enabled: false),
            ],
          ),
          prefer: ServerTransport.monitorHttp,
          nodesById: nodes,
        ),
        [ServerTransport.ssh],
      );
    });

    test('tryServerTransports falls over in both directions and respects security blocks', () async {
      for (final routes in [
        const [ServerRoute(nodeId: 'n-ssh'), ServerRoute(nodeId: 'n-mon')],
        const [ServerRoute(nodeId: 'n-mon'), ServerRoute(nodeId: 'n-ssh')],
      ]) {
        final dual = Spi(name: 'dual', id: 'dual-order', routes: routes);
        final candidates = SpiRouteQuery.orderedTransportsOf(
          dual,
          nodesById: nodes,
        );
        final visited = <ServerTransport>[];

        final result = await tryServerTransports<String>(
          candidates,
          run: (transport, {required hasNext}) async {
            visited.add(transport);
            if (hasNext) throw const SocketException('primary unreachable');
            return 'ok:${transport.name}';
          },
        );

        expect(visited, [candidates[0], candidates[1]]);
        expect(result.transport, candidates[1]);
        expect(result.value, 'ok:${candidates[1].name}');
      }

      const dual = Spi(
        name: 'dual-blocked',
        id: 'dual-order',
        routes: [
          ServerRoute(nodeId: 'n-ssh'),
          ServerRoute(nodeId: 'n-mon'),
        ],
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
          tryServerTransports<String>(
            SpiRouteQuery.orderedTransportsOf(dual, nodesById: nodes),
            run: (transport, {required hasNext}) async {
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
