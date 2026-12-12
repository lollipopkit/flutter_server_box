import 'dart:async';
import 'dart:io';

import 'package:dartssh2/dartssh2.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/service/crash_report.dart';
import 'package:server_box/core/service/known_identifiers.dart';
import 'package:server_box/core/service/report_filter.dart';
import 'package:server_box/core/tailscale/engine.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/data/file/backend/ssh.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';

import '../../helpers/route_fixture.dart';

/// This text is what a user pastes into an issue, and it is assembled once,
/// after a crash, on a device nobody can reach. Getting the truncation
/// backwards would produce a report that is the right length and the wrong
/// half, which nothing downstream would flag.
void main() {
  String composed({
    String? log,
    int build = 1538,
    String os = 'android 16',
    String locale = 'zh_CN',
    Map<String, String> identifiers = const {},
    Map<String, String>? previousExit,
    String? previousExitTrace,
    int maxLogChars = CrashReport.maxLogChars,
  }) => CrashReport.compose(
    log: log,
    build: build,
    os: os,
    locale: locale,
    identifiers: identifiers,
    previousExit: previousExit,
    previousExitTrace: previousExitTrace,
    maxLogChars: maxLogChars,
  );

  test('leads with the environment, which is what reporters leave out', () {
    final report = composed(log: 'something');

    expect(report, contains('- App: 1538'));
    expect(report, contains('- OS: android 16'));
    expect(report, contains('- Locale: zh_CN'));
    expect(
      report.indexOf('### Environment'),
      lessThan(report.indexOf('### Log')),
    );
  });

  test('carries how the previous run ended, which the log cannot', () {
    // Found on a device, not by a test: the platform's record describes the
    // previous run but is written into *this* run's log, while the report is
    // built from the previous run's file. Without this the one thing a crash
    // report left out was why the app crashed.
    final report = composed(
      log: 'some earlier line',
      previousExit: {'reason': 'crash_native', 'status': '11'},
    );

    expect(report, contains('Previous exit'));
    expect(report, contains('crash_native'));
    expect(report, contains('11'));
    expect(
      report.indexOf('Previous exit'),
      lessThan(report.indexOf('### Log')),
      reason: 'it is environment, not a log line',
    );
  });

  test('the previous exit trace is a block of its own, ahead of the log', () {
    // It describes the failure, while the log only leads up to it — and it is
    // not in the log at all, since the platform hands it over on the launch
    // after the crash.
    final report = composed(
      log: 'earlier',
      previousExitTrace: 'frame #0 libsbm_ffi.so',
    );

    expect(report, contains('### Previous exit trace'));
    expect(report, contains('frame #0 libsbm_ffi.so'));
    expect(
      report.indexOf('Previous exit trace'),
      lessThan(report.indexOf('### Log')),
    );
  });

  test('the trace is redacted like the log is', () {
    final ids = KnownIdentifiers.of([
      const Spi(name: 'prod-box', id: 'a'),
    ]);

    final report = composed(
      log: 'x',
      previousExitTrace: 'crash while talking to prod-box',
      identifiers: ids,
    );

    expect(report, isNot(contains('prod-box')));
    expect(report, contains('<server-1>'));
  });

  test('a run that ended normally says nothing about a previous exit', () {
    expect(composed(log: 'x'), isNot(contains('Previous exit')));
    expect(
      composed(log: 'x', previousExit: const {}),
      isNot(contains('Previous exit')),
    );
  });

  test('says there was no log rather than showing an empty fence', () {
    // An empty log is itself information: it means the run died before
    // anything was written, which points at startup.
    for (final empty in [null, '', '   \n  ']) {
      final report = composed(log: empty);
      expect(report, contains('No log was kept'));
      expect(report, isNot(contains('```')));
    }
  });

  test('keeps the end of the log, which is the end nearest the crash', () {
    final log = [
      for (var i = 0; i < 400; i++) 'line $i ${'-' * 60}',
    ].join('\n');

    final report = composed(log: log, maxLogChars: 1024);

    expect(report, contains('line 399'));
    expect(report, isNot(contains('line 0 ')));
    expect(report, contains('Earlier lines omitted'));
  });

  test('a truncated log starts on a line boundary', () {
    // Cutting by character count lands mid-line, and half a stack frame at the
    // top of a report reads as corruption rather than as truncation.
    final log = [for (var i = 0; i < 200; i++) 'prefix-$i-suffix'].join('\n');

    final report = composed(log: log, maxLogChars: 200);
    final fenced = report.split('```')[1].trim();

    expect(fenced.split('\n').first, startsWith('prefix-'));
  });

  test('a log within the limit is not marked truncated', () {
    final report = composed(log: 'one line', maxLogChars: 1024);

    expect(report, contains('one line'));
    expect(report, isNot(contains('Earlier lines omitted')));
  });

  test('the log is fenced, so a stack trace keeps its line breaks', () {
    final report = composed(log: 'at foo\n  at bar\n  at baz');

    expect(report, contains('```\nat foo\n  at bar\n  at baz\n```'));
  });

  /// The log has two readers wanting opposite things: in the Logs page the
  /// user needs to see which machine, and in an issue nobody may. Substitution
  /// is what separates them, and it is precise rather than pattern-based
  /// because the app holds the actual records.
  group('identifiers', () {
    test('a server name, host and user are all replaced', () {
      final f = sshServerFixture(
        name: 'prod-db',
        id: 'a',
        host: '10.1.2.3',
        user: 'deploy',
      );
      final ids = KnownIdentifiers.of(
        [f.spi],
        nodes: f.nodes,
        credentials: f.credentials,
      );

      final report = composed(
        log: 'Connect to prod-db failed\n'
            'ProxyCommand for deploy@10.1.2.3:22',
        identifiers: ids,
      );

      expect(report, isNot(contains('prod-db')));
      expect(report, isNot(contains('10.1.2.3')));
      expect(report, isNot(contains('deploy')));
      expect(report, contains('<server-1>'));
      expect(report, contains('<host-1>'));
      expect(report, contains('<user-1>'));
    });

    test('the same server reads as the same token throughout', () {
      // A reader following one machine through a log needs to see the token
      // twice. It does not need to mean anything beyond that.
      final a = sshServerFixture(name: 'alpha', id: 'a', host: '10.0.0.1');
      final b = sshServerFixture(name: 'beta', id: 'b', host: '10.0.0.2');
      final ids = KnownIdentifiers.of(
        [a.spi, b.spi],
        nodes: [...a.nodes, ...b.nodes],
        credentials: [...a.credentials, ...b.credentials],
      );

      final report = composed(
        log: 'alpha connect\nbeta connect\nalpha timeout',
        identifiers: ids,
      );

      expect('<server-1>'.allMatches(report).length, 2);
      expect('<server-2>'.allMatches(report).length, 1);
    });

    test('an overlapping name is replaced longest first', () {
      // `db` inside `db-prod`: replacing the short one first would leave
      // `<server-1>-prod`, which still discloses `-prod` and has lost the fact
      // that the two lines named different machines.
      final ids = KnownIdentifiers.of([
        const Spi(name: 'db', id: 'a'),
        const Spi(name: 'db-prod', id: 'b'),
      ]);

      final report = composed(log: 'db-prod failed', identifiers: ids);

      expect(report, contains('<server-2>'));
      expect(report, isNot(contains('prod')));
    });

    test('a replacement is never itself substituted', () {
      // `prod-server` becomes <server-1>; a key-by-key pass would then let
      // `server` match *inside* that placeholder and produce
      // `<<server-2>-1>`, which garbles the report and makes two machines
      // read as one. The same trap exists for anything named host, user or
      // agent.
      final ids = KnownIdentifiers.of([
        const Spi(name: 'prod-server', id: 'a'),
        const Spi(name: 'server', id: 'b'),
      ]);

      final report = composed(log: 'prod-server down', identifiers: ids);

      expect(report, contains('<server-1> down'));
      expect(report, isNot(contains('<<')));
    });

    test('a name colliding with a placeholder word is still safe', () {
      final f = sshServerFixture(name: 'host', id: 'a', user: 'user');
      final ids = KnownIdentifiers.of(
        [f.spi],
        nodes: f.nodes,
        credentials: f.credentials,
      );

      final report = composed(log: 'host reached by user', identifiers: ids);

      expect(report, isNot(contains('<<')));
      expect(report, contains('<server-1>'));
    });

    test('a name too short to substitute safely is left alone', () {
      // Two characters occur inside ordinary words, so replacing them would
      // corrupt the log rather than redact it — and such a name discloses
      // little in any case.
      final ids = KnownIdentifiers.of([const Spi(name: 'a', id: 'x')]);

      expect(ids.values, isNot(contains('<server-1>')));
      expect(
        composed(log: 'a failure happened', identifiers: ids),
        contains('a failure happened'),
      );
    });

    test('KnownIdentifiers redacts Tailscale account name, host, controlUrl, and authKey', () {
      const account = TailscaleAccount(
        id: 'ts-1',
        name: 'corp-tailnet',
        controlUrl: 'https://headscale.secret.example:8443',
        hostname: 'my-secret-phone',
        authMode: TailscaleAuthMode.authKey,
        authKey: 'tskey-auth-supersecret999',
      );
      final ids = KnownIdentifiers.of(
        [const Spi(name: 'app-box', id: 's1')],
        tailscaleAccounts: const [account],
      );
      final report = composed(
        log:
            'dialing corp-tailnet via my-secret-phone '
            'https://headscale.secret.example:8443/key '
            'with headscale.secret.example and tskey-auth-supersecret999',
        identifiers: ids,
      );

      expect(report, isNot(contains('corp-tailnet')));
      expect(report, isNot(contains('my-secret-phone')));
      expect(report, isNot(contains('headscale.secret.example')));
      expect(report, isNot(contains('tskey-auth-supersecret999')));
      expect(report, contains('<tailscale-1>'));
      expect(report, contains('<tailscale-host-1>'));
      expect(report, contains('<tailscale-ctrl-1>'));
      expect(report, contains('<tailscale-key-1>'));
    });

    test('redacts runtime TailscaleNodeState identifiers', () {
      final ids = KnownIdentifiers.of(
        const [],
        tailscaleAccounts: const [
          TailscaleAccount(id: 'ts-rt', name: 'corp-ts'),
        ],
        tailscaleStates: const {
          'ts-rt': TailscaleNodeState(
            state: TailscaleBackendState.running,
            tailnet: 'acme.ts.net',
            selfName: 'my-phone',
            selfDnsName: 'my-phone.acme.ts.net',
            ips: ['100.64.12.34', 'fd7a:115c:a1e0::1'],
            authUrl: 'https://login.tailscale.com/a/secret-token',
          ),
        },
      );
      final report = composed(
        log:
            'tailnet=acme.ts.net dns=my-phone.acme.ts.net ip=100.64.12.34 '
            'auth=https://login.tailscale.com/a/secret-token',
        identifiers: ids,
      );
      expect(report, isNot(contains('acme.ts.net')));
      expect(report, isNot(contains('my-phone')));
      expect(report, isNot(contains('100.64.12.34')));
      expect(report, isNot(contains('secret-token')));
      expect(report, contains('<tailscale-tailnet-1>'));
      expect(report, contains('<tailscale-dns-1>'));
      expect(report, contains('<tailscale-ip-1-1>'));
      expect(report, contains('<tailscale-auth-1>'));
    });

    test('substitution happens before truncation, not after', () {
      // Otherwise the tail kept is measured against unredacted text, and which
      // lines survive depends on the length of names being removed.
      final ids = KnownIdentifiers.of([
        const Spi(name: 'secret-host', id: 'a'),
      ]);
      final log = [for (var i = 0; i < 200; i++) 'secret-host line $i'].join('\n');

      final report = composed(log: log, identifiers: ids, maxLogChars: 400);

      expect(report, isNot(contains('secret-host')));
      expect(report, contains('<server-1>'));
    });
  });

  group('what counts as this app failing', () {
    test('a machine that would not answer does not', () {
      // The one that started this: a server whose login shell prints to the
      // sftp channel. The listing failed, the browser said so, and the next
      // launch then asked the user to file a crash report about it.
      expect(CrashReport.isAppFault(SftpError('Not an SFTP stream')), isFalse);
      expect(
        CrashReport.isAppFault(SSHStateError('Connection closed')),
        isFalse,
      );
      expect(
        CrashReport.isAppFault(const SocketException('Connection refused')),
        isFalse,
      );
      expect(
        CrashReport.isAppFault(TimeoutException('no answer')),
        isFalse,
      );
      expect(
        CrashReport.isAppFault(
          DioException(requestOptions: RequestOptions(path: '/')),
        ),
        isFalse,
      );
    });

    test('and neither does one wrapped on the way up', () {
      // `SftpUnavailable` reads as its cause everywhere else too.
      expect(
        CrashReport.isAppFault(
          const SftpUnavailable(SocketException('Connection refused')),
        ),
        isFalse,
      );
    });

    test('anything else does, since it is this build that went wrong', () {
      expect(CrashReport.isAppFault(StateError('bad state')), isTrue);
      expect(CrashReport.isAppFault(ArgumentError('null')), isTrue);
      expect(CrashReport.isAppFault(Exception('unknown')), isTrue);
    });

    test('classifies external Tailscale failures as non-defects and internal ones as defects', () {
      for (final type in const [
        TailscaleErrType.authRequired,
        TailscaleErrType.authFailed,
        TailscaleErrType.timeout,
        TailscaleErrType.dialFailed,
        TailscaleErrType.eof,
        TailscaleErrType.io,
        TailscaleErrType.accountNotFound,
        TailscaleErrType.unavailable,
      ]) {
        final err = TailscaleErr(type: type, message: 'test');
        expect(ReportFilter.isDefect(err), isFalse, reason: '$type');
        expect(CrashReport.isAppFault(err), isFalse, reason: '$type');
      }
      for (final type in const [
        TailscaleErrType.internal,
        TailscaleErrType.invalidHandle,
      ]) {
        final err = TailscaleErr(type: type, message: 'test');
        expect(ReportFilter.isDefect(err), isTrue, reason: '$type');
      }
    });
  });
}
