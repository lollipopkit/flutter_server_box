import 'package:fl_lib/fl_lib.dart' show Err, libL10n;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_trace.dart';
import 'package:server_box/core/route/failures.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/connection_stat.dart';
import 'package:server_box/data/res/chart_palette.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/view/widget/connection_trace_sheet.dart';

import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

void main() {
  setUp(() async {
    await openTestDb();
    seedSshServer(
      id: 'srv-1',
      name: 'prod-db',
      host: 'h',
      user: 'u',
      autoConnect: false,
    );
  });

  tearDown(() async {
    await closeTestDb();
  });

  DialTraceBuffer newBuffer() {
    final buffer = DialTraceBuffer();
    addTearDown(buffer.dispose);
    return buffer;
  }

  DialTrace buildTrace({
    String serverId = 'srv-1',
    DialMode mode = DialMode.sequential,
    bool succeeded = false,
    int totalDurationMs = 1500,
    DateTime? timestamp,
    List<DialAttemptTrace>? attempts,
  }) {
    return DialTrace(
      serverId: serverId,
      timestamp: timestamp ?? DateTime(2026, 12, 19, 16, 30, 0),
      mode: mode,
      totalDurationMs: totalDurationMs,
      succeeded: succeeded,
      networks: const [DialNetworkKind.wifi, DialNetworkKind.vpn],
      appVersion: '1.0.2129',
      platform: 'macos',
      osVersion: '15.7',
      attempts: attempts ??
          const [
            DialAttemptTrace(
              routeIndex: 0,
              durationMs: 300,
              succeeded: false,
              failingHopPosition: 0,
              failingStage: DialStage.transport,
              failureClass: DialFailureClass.unreachable,
              error: 'No route to host',
              hops: [
                DialHopTrace(
                  position: 0,
                  nodeId: 'n0',
                  kind: NodeKind.ssh,
                  outcome: DialHopOutcome.failed,
                  transportMs: 300,
                  failedStage: DialStage.transport,
                  failureClass: DialFailureClass.unreachable,
                  error: 'No route to host <ip-1>',
                ),
              ],
            ),
            DialAttemptTrace(
              routeIndex: 1,
              durationMs: 1200,
              succeeded: false,
              failingHopPosition: 1,
              failingStage: DialStage.auth,
              failureClass: DialFailureClass.authentication,
              error: 'Auth failed',
              hops: [
                DialHopTrace(
                  position: 0,
                  nodeId: 'p0',
                  kind: NodeKind.proxy,
                  outcome: DialHopOutcome.ok,
                  transportMs: 200,
                ),
                DialHopTrace(
                  position: 1,
                  nodeId: 'n1',
                  kind: NodeKind.ssh,
                  outcome: DialHopOutcome.failed,
                  transportMs: 500,
                  verifyMs: 100,
                  authMs: 400,
                  failedStage: DialStage.auth,
                  failureClass: DialFailureClass.authentication,
                  error: 'Auth rejected on <host-1>',
                ),
                DialHopTrace(
                  position: 2,
                  nodeId: 'n2',
                  kind: NodeKind.ssh,
                  outcome: DialHopOutcome.notReached,
                ),
              ],
            ),
          ],
    );
  }

  group('buildTraceTimelineRows', () {
    test('sequential attempts accumulate start offsets', () {
      final trace = buildTrace(mode: DialMode.sequential);
      final data = buildTraceTimelineRows(trace);

      expect(data.rows, hasLength(4));
      expect(data.rows[0].startMs, 0);
      expect(data.rows[1].startMs, 300);
      expect(data.rows[2].startMs, 500);
      expect(data.rows[3].startMs, 1500);
      expect(data.maxEndMs, 1500);
    });

    test('race attempts respect startOffsetMs and attempt durationMs', () {
      final trace = buildTrace(
        mode: DialMode.race,
        totalDurationMs: 600,
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            startOffsetMs: 0,
            durationMs: 500,
            succeeded: false,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                transportMs: 200,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 1,
            startOffsetMs: 250,
            durationMs: 1100,
            succeeded: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n1',
                kind: NodeKind.tailscale,
                outcome: DialHopOutcome.ok,
                transportMs: 100,
              ),
            ],
          ),
        ],
      );
      final data = buildTraceTimelineRows(trace);

      expect(data.rows[0].startMs, 0);
      expect(data.rows[1].startMs, 250);
      expect(data.maxEndMs, 1350);
    });

    test('guards zero total duration against division by zero', () {
      final trace = buildTrace(totalDurationMs: 0, attempts: const []);
      final data = buildTraceTimelineRows(trace);
      expect(data.maxEndMs, 1);
      expect(data.rows, isEmpty);
    });
  });

  group('matchTraceForConnectionStat', () {
    test('aligns trace start time with ConnectionStat startedAt semantics', () {
      final startedAt = DateTime.utc(2026, 12, 19, 12, 0, 10);
      final okTrace = buildTrace(
        succeeded: true,
        timestamp: startedAt.add(const Duration(milliseconds: 250)),
        totalDurationMs: 1500,
      );
      final priorOkTrace = buildTrace(
        succeeded: true,
        timestamp: startedAt.subtract(const Duration(seconds: 2)),
        totalDurationMs: 2000,
      );
      final oldFail = buildTrace(
        succeeded: false,
        timestamp: startedAt.subtract(const Duration(hours: 2)),
        totalDurationMs: 1500,
      );
      final delayedOkTrace = buildTrace(
        succeeded: true,
        timestamp: startedAt.add(const Duration(seconds: 7)),
        totalDurationMs: 1000,
      );
      final statOk = ConnectionStat(
        serverId: 'srv-1',
        serverName: 'prod-db',
        timestamp: startedAt,
        result: ConnectionResult.success,
        durationMs: 2000,
      );
      final delayedStatOk = ConnectionStat(
        serverId: 'srv-1',
        serverName: 'prod-db',
        timestamp: startedAt,
        result: ConnectionResult.success,
        durationMs: 8000,
      );
      final statFail = ConnectionStat(
        serverId: 'srv-1',
        serverName: 'prod-db',
        timestamp: startedAt,
        result: ConnectionResult.timeout,
        errorMessage: 'timeout',
        durationMs: 2000,
      );

      // Picks the trace whose start time is closest to startedAt, not end time.
      expect(
        matchTraceForConnectionStat(statOk, [priorOkTrace, okTrace, oldFail]),
        same(okTrace),
      );
      // Allows pre-dial delays exceeding 5s when still inside stat.durationMs.
      expect(
        matchTraceForConnectionStat(delayedStatOk, [delayedOkTrace]),
        same(delayedOkTrace),
      );
      expect(matchTraceForConnectionStat(statFail, [okTrace, oldFail]), isNull);
    });
  });

  group('defaultSelectedTraceTarget', () {
    test('selects failing hop when trace failed', () {
      final trace = buildTrace();
      final target = defaultSelectedTraceTarget(trace);
      expect(target, (attemptIndex: 0, hopPosition: 0));
    });

    test('selects winning attempt last hop when trace succeeded', () {
      final trace = buildTrace(
        succeeded: true,
        mode: DialMode.race,
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 200,
            succeeded: false,
            failingHopPosition: 0,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                transportMs: 200,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 1,
            durationMs: 500,
            succeeded: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 't0',
                kind: NodeKind.tailscale,
                outcome: DialHopOutcome.ok,
                transportMs: 300,
              ),
              DialHopTrace(
                position: 1,
                nodeId: 'n1',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.ok,
                transportMs: 100,
                authMs: 100,
              ),
            ],
          ),
        ],
      );
      expect(defaultSelectedTraceTarget(trace), (
        attemptIndex: 1,
        hopPosition: 1,
      ));
    });

    test('skips verifiedOnly attempt when selecting failure target', () {
      final trace = buildTrace(
        succeeded: false,
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 120,
            succeeded: false,
            verifiedOnly: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.ok,
                transportMs: 120,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 1,
            durationMs: 300,
            succeeded: false,
            failingHopPosition: 0,
            failingStage: DialStage.auth,
            failureClass: DialFailureClass.authentication,
            error: 'Auth failed',
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                authMs: 300,
                failedStage: DialStage.auth,
                failureClass: DialFailureClass.authentication,
                error: 'Auth failed',
              ),
            ],
          ),
        ],
      );
      expect(defaultSelectedTraceTarget(trace), (
        attemptIndex: 1,
        hopPosition: 0,
      ));
    });
  });

  Future<void> pumpHost(
    WidgetTester tester, {
    required DialTraceBuffer buffer,
    ConnectionStat? fallbackStat,
    Err? fallbackError,
    DialTrace? preferredTrace,
    VoidCallback? onOpenServer,
    Size size = const Size(900, 760),
    ThemeMode themeMode = ThemeMode.light,
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          themeMode: themeMode,
          theme: ThemeData.light(useMaterial3: true),
          darkTheme: ThemeData.dark(useMaterial3: true),
          localizationsDelegates: const [...appLocalizationsDelegates],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showConnectionTraceSheet(
                    context,
                    serverId: 'srv-1',
                    serverName: 'prod-db',
                    fallbackStat: fallbackStat,
                    fallbackError: fallbackError,
                    preferredTrace: preferredTrace,
                    buffer: buffer,
                    onOpenServer: onOpenServer,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('renders 1-based topology, waterfall, and localized details', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(buildTrace());

    await pumpHost(tester, buffer: buffer);

    expect(find.text('prod-db'), findsAtLeastNWidgets(1));
    expect(find.text(l10n.traceTopology), findsOneWidget);
    expect(find.text(l10n.traceTimeline), findsOneWidget);
    expect(find.textContaining('No route to host <ip-1>'), findsOneWidget);
    // Converged destination card renders once for both SSH attempts.
    expect(find.text('prod-db'), findsNWidgets(2));
    expect(find.text('#1 · 300ms'), findsOneWidget);

    await tester.tap(find.text('#2.2 SSH'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Auth rejected on <host-1>'), findsOneWidget);
    expect(find.text(l10n.traceFailAuth), findsOneWidget);
    expect(find.text('#2 · 2 SSH'), findsOneWidget);
  });

  testWidgets(
    'selecting ok hop in failed attempt does not show attempt error',
    (tester) async {
      final buffer = newBuffer();
      buffer.record(buildTrace());

      await pumpHost(tester, buffer: buffer);

      await tester.tap(find.text('#2.1 ${l10n.sshProxy}'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Auth failed'), findsNothing);
      expect(find.text(l10n.traceFailAuth), findsNothing);
      expect(find.text(l10n.traceOutcomeOk), findsWidgets);
    },
  );

  testWidgets('formats UTC trace timestamps in local time', (tester) async {
    final utc = DateTime.utc(2026, 12, 19, 12, 34, 56);
    final local = utc.toLocal();
    final expectedClock =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}:'
        '${local.second.toString().padLeft(2, '0')}';

    final buffer = newBuffer();
    buffer.record(buildTrace(timestamp: utc));

    await pumpHost(tester, buffer: buffer);

    expect(find.text(expectedClock), findsOneWidget);
  });

  testWidgets(
    'preserves selected historical trace and follows newest when on latest',
    (tester) async {
      final buffer = newBuffer();
      buffer.record(
        buildTrace(
          timestamp: DateTime(2026, 12, 19, 16, 10, 0),
          totalDurationMs: 2100,
        ),
      );
      buffer.record(
        buildTrace(
          timestamp: DateTime(2026, 12, 19, 16, 20, 0),
          totalDurationMs: 1500,
        ),
      );

      await pumpHost(tester, buffer: buffer);

      // Select older trace.
      await tester.tap(find.textContaining('16:10:00 · 2.10s'));
      await tester.pumpAndSettle();
      expect(find.text('16:10:00'), findsOneWidget);

      // New trace arrives while viewing history: selection remains on 16:10:00.
      buffer.record(
        buildTrace(
          succeeded: true,
          timestamp: DateTime(2026, 12, 19, 16, 30, 0),
          totalDurationMs: 420,
          attempts: const [
            DialAttemptTrace(
              routeIndex: 0,
              durationMs: 420,
              succeeded: true,
              hops: [
                DialHopTrace(
                  position: 0,
                  nodeId: 'n0',
                  kind: NodeKind.ssh,
                  outcome: DialHopOutcome.ok,
                  transportMs: 420,
                ),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('16:30:00 · 420ms'), findsOneWidget);
      expect(find.text('16:10:00'), findsOneWidget);
      expect(find.text('16:30:00'), findsNothing);

      // Switch to newest, then record another trace: auto-follows newest.
      await tester.tap(find.textContaining('16:30:00 · 420ms'));
      await tester.pumpAndSettle();
      expect(find.text('16:30:00'), findsOneWidget);

      buffer.record(
        buildTrace(
          succeeded: true,
          timestamp: DateTime(2026, 12, 19, 16, 40, 0),
          totalDurationMs: 310,
          attempts: const [
            DialAttemptTrace(
              routeIndex: 0,
              durationMs: 310,
              succeeded: true,
              hops: [
                DialHopTrace(
                  position: 0,
                  nodeId: 'n0',
                  kind: NodeKind.ssh,
                  outcome: DialHopOutcome.ok,
                  transportMs: 310,
                ),
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('16:40:00'), findsOneWidget);
    },
  );

  testWidgets('falls back cleanly when removeServer or clear is called', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(buildTrace());

    await pumpHost(tester, buffer: buffer);
    expect(find.text(l10n.traceTopology), findsOneWidget);

    buffer.removeServer('srv-1');
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceEmpty), findsOneWidget);

    buffer.record(buildTrace());
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceTopology), findsOneWidget);

    buffer.clear();
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceEmpty), findsOneWidget);
  });

  testWidgets('handles empty attempts and hop-less config failures', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(buildTrace(attempts: const []));

    await pumpHost(tester, buffer: buffer);
    expect(find.text(l10n.traceEmpty), findsOneWidget);
    expect(find.text(l10n.traceTopology), findsNothing);

    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 0,
            succeeded: false,
            failingStage: DialStage.config,
            failureClass: DialFailureClass.configuration,
            error: 'No enabled routes',
            hops: [],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceTopology), findsNothing);
    expect(find.text(l10n.traceTimeline), findsNothing);
    expect(find.text(l10n.traceStageConfig), findsOneWidget);
    expect(find.text(l10n.traceFailConfig), findsOneWidget);
    expect(find.text('No enabled routes'), findsOneWidget);
  });

  testWidgets('shows cancelled label for zero-duration cancelled hop', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 0,
            succeeded: false,
            cancelled: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.cancelled,
              ),
              DialHopTrace(
                position: 1,
                nodeId: 'n1',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                transportMs: 0,
                failedStage: DialStage.transport,
                error: 'Immediate fail',
              ),
            ],
          ),
        ],
      ),
    );

    await pumpHost(tester, buffer: buffer);
    expect(find.text(l10n.traceCancelled), findsWidgets);
    expect(find.text('0ms'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'redacts secrets in fallback display and copies fallbackStat message',
    (tester) async {
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      Stores.keyPassphrase.set('k1', 'super-secret-pass');
      final buffer = newBuffer();
      final stat = ConnectionStat(
        serverId: 'srv-1',
        serverName: 'prod-db',
        timestamp: DateTime(2026, 12, 19, 12, 0, 0),
        result: ConnectionResult.networkError,
        errorMessage: 'Failed at 10.2.3.4 with super-secret-pass',
        durationMs: 910,
      );

      await pumpHost(tester, buffer: buffer, fallbackStat: stat);

      expect(find.text(l10n.traceEmpty), findsOneWidget);
      expect(find.textContaining('10.2.3.4'), findsNothing);
      expect(find.textContaining('super-secret-pass'), findsNothing);
      expect(find.textContaining('<ip>'), findsOneWidget);

      await tester.tap(find.text(l10n.copyConnectionTrace));
      await tester.pumpAndSettle();

      expect(copied, isNotNull);
      expect(copied, contains('Error: Failed at <ip> with <secret>'));
      expect(copied, isNot(contains('super-secret-pass')));
      expect(copied, isNot(contains('10.2.3.4')));
    },
  );

  testWidgets('keeps preferredTrace even when older than 5th buffered trace and includes it on copy', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final buffer = newBuffer();
    final preferred = buildTrace(
      timestamp: DateTime(2026, 12, 19, 15, 0, 0),
      totalDurationMs: 777,
    );
    buffer.record(preferred);
    for (var i = 1; i <= 7; i++) {
      buffer.record(
        buildTrace(
          succeeded: true,
          timestamp: DateTime(2026, 12, 19, 15, i, 0),
          totalDurationMs: 100 + i,
        ),
      );
    }

    await pumpHost(tester, buffer: buffer, preferredTrace: preferred);
    expect(find.text('15:00:00'), findsOneWidget);
    expect(find.text('777ms'), findsOneWidget);

    await tester.tap(find.text(l10n.copyConnectionTrace));
    await tester.pumpAndSettle();
    expect(copied, contains('total=777ms'));
  });

  testWidgets('shows config-blocked attempt diagnostics when all hops are notReached', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 0,
            succeeded: false,
            failingStage: DialStage.config,
            failureClass: DialFailureClass.configuration,
            error: 'Missing credential on route',
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'p0',
                kind: NodeKind.proxy,
                outcome: DialHopOutcome.notReached,
              ),
              DialHopTrace(
                position: 1,
                nodeId: 'n1',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.notReached,
              ),
            ],
          ),
        ],
      ),
    );

    await pumpHost(tester, buffer: buffer);
    expect(find.text(l10n.traceStageConfig), findsOneWidget);
    expect(find.text(l10n.traceFailConfig), findsOneWidget);
    expect(find.text('Missing credential on route'), findsOneWidget);
  });

  testWidgets('keeps fallback summary for unmatched fallbackStat while allowing history switch and copies fallback', (
    tester,
  ) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 16, 45, 0),
        totalDurationMs: 250,
      ),
    );
    final oldStat = ConnectionStat(
      serverId: 'srv-1',
      serverName: 'prod-db',
      timestamp: DateTime(2026, 12, 19, 11, 0, 0),
      result: ConnectionResult.timeout,
      errorMessage: 'Historical timeout at 10.1.2.3',
      durationMs: 3000,
    );

    await pumpHost(tester, buffer: buffer, fallbackStat: oldStat);
    expect(find.text(l10n.traceEmpty), findsOneWidget);
    expect(find.text('Historical timeout at <ip>'), findsOneWidget);
    expect(find.textContaining('16:45:00 · 250ms'), findsOneWidget);

    await tester.tap(find.text(l10n.copyConnectionTrace));
    await tester.pumpAndSettle();
    expect(copied, contains('Displayed error: Historical timeout at <ip>'));
    expect(copied, contains('total=250ms'));
    expect(copied, isNot(contains('10.1.2.3')));

    await tester.tap(find.textContaining('16:45:00 · 250ms'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceTopology), findsOneWidget);
    expect(find.text('16:45:00'), findsOneWidget);
  });

  testWidgets('shows fallbackError summary instead of older buffered success', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 16, 45, 0),
        totalDurationMs: 250,
      ),
    );
    await pumpHost(
      tester,
      buffer: buffer,
      fallbackError: const SSHErr(
        type: SSHErrType.connect,
        message: 'Fresh connect error on 10.2.3.4',
      ),
    );

    expect(find.text(l10n.traceEmpty), findsOneWidget);
    expect(find.text('Fresh connect error on <ip>'), findsOneWidget);
    expect(find.text(l10n.traceTopology), findsNothing);
  });

  testWidgets('keeps evicted preferredTrace selected across open and buffer updates', (
    tester,
  ) async {
    final buffer = DialTraceBuffer(maxPerServer: 2);
    addTearDown(buffer.dispose);
    final evicted = buildTrace(
      timestamp: DateTime(2026, 12, 19, 14, 0, 0),
      totalDurationMs: 888,
    );
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 14, 5, 0),
        totalDurationMs: 200,
      ),
    );

    await pumpHost(tester, buffer: buffer, preferredTrace: evicted);
    expect(find.text('14:00:00'), findsOneWidget);
    expect(find.text('888ms'), findsOneWidget);
    // Single buffered trace differs from evicted preferredTrace, so history strip stays visible.
    expect(find.textContaining('14:05:00 · 200ms'), findsOneWidget);

    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 14, 6, 0),
        totalDurationMs: 210,
      ),
    );
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 14, 7, 0),
        totalDurationMs: 220,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('14:00:00'), findsOneWidget);
    expect(find.text('888ms'), findsOneWidget);
    expect(find.text('14:07:00'), findsNothing);
  });

  testWidgets('keeps buffered preferredTrace after eviction while open', (
    tester,
  ) async {
    final buffer = DialTraceBuffer(maxPerServer: 2);
    addTearDown(buffer.dispose);
    final preferred = buildTrace(
      timestamp: DateTime(2026, 12, 19, 14, 10, 0),
      totalDurationMs: 765,
    );
    buffer.record(preferred);

    await pumpHost(tester, buffer: buffer, preferredTrace: preferred);
    expect(find.text('14:10:00'), findsOneWidget);
    expect(find.text('765ms'), findsOneWidget);

    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 14, 11, 0),
        totalDurationMs: 210,
      ),
    );
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 14, 12, 0),
        totalDurationMs: 220,
      ),
    );
    await tester.pumpAndSettle();

    expect(buffer.forServer('srv-1').any((t) => identical(t, preferred)), isFalse);
    expect(find.text('14:10:00'), findsOneWidget);
    expect(find.text('765ms'), findsOneWidget);
    expect(find.text('14:12:00'), findsNothing);
  });

  testWidgets('falls back to fresh error when preferredTrace belongs to another server', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        succeeded: true,
        timestamp: DateTime(2026, 12, 19, 16, 45, 0),
        totalDurationMs: 250,
      ),
    );
    final otherServerTrace = buildTrace(
      serverId: 'srv-other',
      timestamp: DateTime(2026, 12, 19, 16, 46, 0),
      totalDurationMs: 999,
    );

    await pumpHost(
      tester,
      buffer: buffer,
      preferredTrace: otherServerTrace,
      fallbackError: const SSHErr(
        type: SSHErrType.connect,
        message: 'Fresh error for srv-1',
      ),
    );

    expect(find.text(l10n.traceEmpty), findsOneWidget);
    expect(find.text('Fresh error for <server-id-1>'), findsOneWidget);
    expect(find.text('Fresh error for srv-1'), findsNothing);
    expect(find.text('999ms'), findsNothing);
    expect(find.text(l10n.traceTopology), findsNothing);
  });

  testWidgets('selects initial preferredTrace even when buffer is empty', (
    tester,
  ) async {
    final buffer = newBuffer();
    final preferred = buildTrace(
      timestamp: DateTime(2026, 12, 19, 13, 30, 0),
      totalDurationMs: 654,
    );

    await pumpHost(tester, buffer: buffer, preferredTrace: preferred);
    expect(find.text('13:30:00'), findsOneWidget);
    expect(find.text('654ms'), findsOneWidget);
    expect(find.text(l10n.traceEmpty), findsNothing);

    // Recording a trace for another server must not clear srv-1's preferredTrace.
    buffer.record(
      buildTrace(
        serverId: 'srv-other',
        timestamp: DateTime(2026, 12, 19, 13, 31, 0),
        totalDurationMs: 111,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('13:30:00'), findsOneWidget);
    expect(find.text('654ms'), findsOneWidget);

    // Clearing or removing srv-1 resets back to fallback.
    buffer.removeServer('srv-1');
    await tester.pumpAndSettle();
    expect(find.text(l10n.traceEmpty), findsOneWidget);
  });

  testWidgets('tapping failed route badge opens the failing intermediate hop', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(buildTrace());

    await pumpHost(tester, buffer: buffer);
    final badgeText = tester.widget<Text>(find.text('#2'));
    expect(badgeText.style?.color, StatePalette.failed);

    await tester.tap(find.text('#2'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Auth rejected on <host-1>'), findsOneWidget);
    expect(find.text(l10n.traceFailAuth), findsOneWidget);
  });

  testWidgets('renders localized generic node labels', (tester) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 120,
            succeeded: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'p0',
                kind: NodeKind.proxy,
                outcome: DialHopOutcome.ok,
                transportMs: 40,
              ),
              DialHopTrace(
                position: 1,
                nodeId: 'c0',
                kind: NodeKind.command,
                outcome: DialHopOutcome.ok,
                transportMs: 40,
              ),
              DialHopTrace(
                position: 2,
                nodeId: 'l0',
                kind: NodeKind.local,
                outcome: DialHopOutcome.ok,
                transportMs: 40,
              ),
            ],
          ),
        ],
      ),
    );

    await pumpHost(tester, buffer: buffer);
    expect(find.text(l10n.sshProxy), findsWidgets);
    expect(find.text(l10n.sshRouteCommand), findsWidgets);
    expect(find.text(l10n.traceNodeLocal), findsWidgets);
  });

  testWidgets('keeps interleaved destination kinds non-overlapping', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 100,
            succeeded: false,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 's0',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                transportMs: 100,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 1,
            durationMs: 120,
            succeeded: true,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'm0',
                kind: NodeKind.monitor,
                outcome: DialHopOutcome.ok,
                transportMs: 120,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 2,
            durationMs: 90,
            succeeded: false,
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 's1',
                kind: NodeKind.ssh,
                outcome: DialHopOutcome.failed,
                transportMs: 90,
              ),
            ],
          ),
          DialAttemptTrace(
            routeIndex: 3,
            durationMs: 10,
            succeeded: false,
            failingStage: DialStage.config,
            error: 'Unknown dest',
            hops: [],
          ),
        ],
      ),
    );

    await pumpHost(tester, buffer: buffer);
    final sshRect = tester.getRect(find.byKey(const ValueKey('trace-dest-ssh')));
    final monitorRect = tester.getRect(
      find.byKey(const ValueKey('trace-dest-monitor')),
    );
    final unknownRect = tester.getRect(
      find.byKey(const ValueKey('trace-dest-unknown')),
    );
    expect(sshRect.overlaps(monitorRect), isFalse);
    expect(monitorRect.overlaps(unknownRect), isFalse);
    expect(sshRect.overlaps(unknownRect), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onOpenServer runs after sheet pops', (tester) async {
    var opened = 0;
    final buffer = newBuffer();
    buffer.record(buildTrace());

    await pumpHost(
      tester,
      buffer: buffer,
      onOpenServer: () => opened++,
    );

    await tester.tap(find.text(libL10n.open));
    await tester.pumpAndSettle();

    expect(opened, 1);
    expect(find.text(l10n.traceTopology), findsNothing);
  });

  testWidgets('renders without overflow on narrow phone, dark theme, scaled text', (
    tester,
  ) async {
    final buffer = newBuffer();
    buffer.record(
      buildTrace(
        attempts: const [
          DialAttemptTrace(
            routeIndex: 0,
            durationMs: 800,
            succeeded: false,
            failingHopPosition: 0,
            failingStage: DialStage.transport,
            failureClass: DialFailureClass.verificationMismatch,
            error: 'Host key changed for prod.internal',
            hops: [
              DialHopTrace(
                position: 0,
                nodeId: 'n0',
                kind: NodeKind.cloudflare,
                outcome: DialHopOutcome.failed,
                transportMs: 800,
                failedStage: DialStage.verify,
                failureClass: DialFailureClass.verificationMismatch,
                error: 'Host key changed',
              ),
            ],
          ),
        ],
      ),
    );

    await pumpHost(
      tester,
      buffer: buffer,
      size: const Size(390, 760),
      themeMode: ThemeMode.dark,
      textScaler: const TextScaler.linear(1.4),
    );
    expect(tester.takeException(), isNull);
  });
}
