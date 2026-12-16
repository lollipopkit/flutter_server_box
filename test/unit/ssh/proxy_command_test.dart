import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/ssh/proxy_command_socket.dart';

void main() {
  group('what a placeholder may expand to', () {
    test('all supported OpenSSH placeholders are expanded', () {
      expect(
        ProxyCommandSocket.resolveCommand(
          command: 'proxy %% %h %n %p %r %j',
          host: '10.0.0.1',
          originalHost: 'prod',
          port: 2222,
          user: 'deploy',
          jump: 'bastion',
        ),
        'proxy % 10.0.0.1 prod 2222 deploy bastion',
      );
    });

    test('a display name with spaces is checked only when substituted', () {
      String resolve(String command) => ProxyCommandSocket.resolveCommand(
        command: command, host: 'localhost', port: 22, originalHost: 'Proxy target', user: 'fixture', jump: '',
      );
      expect(resolve('nc %h %p'), 'nc localhost 22');
      expect(resolve('echo %%n'), 'echo %n');
      expect(() => resolve('nc %n %p'), throwsA(isA<Object>()));
    });

    test('the shapes a real host or user comes in are all allowed', () {
      for (final value in [
        'example.com',
        '192.168.1.10',
        '[2001:db8::1]',
        'fe80::1',
        'my-host_01.internal',
        'root',
        'user@realm',
      ]) {
        expect(
          ProxyCommandSocket.checkSubstitutable('host', value),
          value,
          reason: '$value names a host or a user and has to go through',
        );
      }
    });

    test('anything a shell would read as syntax is refused', () {
      // The expansion is textual and the result runs under `sh -c`, so each of
      // these is a local command executing before authentication. The address
      // is not necessarily this device's own: it arrives from an imported
      // `~/.ssh/config`, a restored backup or a synced peer.
      for (final value in [
        'h; touch /tmp/pwned',
        r'h$(id)',
        'h`id`',
        'h | sh',
        'h && id',
        r'h$IFS',
        'h\nid',
        "h'",
        'h"',
        'h%p',
        r'ad\user',
      ]) {
        expect(
          () => ProxyCommandSocket.checkSubstitutable('host', value),
          throwsA(isA<Object>()),
          reason: '$value must not reach /bin/sh',
        );
      }
    });
  });

  group('ProxyCommandSocket teardown', () {
    test(
      'destroy completes done even when stream was never listened',
      () async {
        final socket = await ProxyCommandSocket.connect(
          command: 'sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
        );
        socket.destroy();
        await socket.done.timeout(const Duration(seconds: 2));
      },
      skip: Platform.isWindows,
    );

    test(
      'destroy completes done even when a grandchild holds stdout open',
      () async {
        final ready = Completer<void>();
        final buffer = StringBuffer();
        final socket = await ProxyCommandSocket.connect(
          command: '(sleep 30) & printf ready; sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
        );
        addTearDown(socket.destroy);
        final sub = socket.stream.listen((chunk) {
          buffer.write(utf8.decode(chunk, allowMalformed: true));
          if (!ready.isCompleted && buffer.toString().contains('ready')) {
            ready.complete();
          }
        });
        addTearDown(sub.cancel);
        await ready.future.timeout(const Duration(seconds: 2));
        socket.destroy();
        await socket.done.timeout(const Duration(seconds: 2));
      },
      skip: Platform.isWindows,
    );

    test(
      'closing stdout while process keeps running does not release guest early',
      () async {
        var releases = 0;
        final released = Completer<void>();
        final socket = await ProxyCommandSocket.connect(
          command: 'exec >&-; sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
        );
        addTearDown(socket.destroy);
        final sub = socket.stream.listen((_) {});
        addTearDown(sub.cancel);
        await socket.done.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(releases, 0);
        socket.destroy();
        await released.future.timeout(const Duration(seconds: 5));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );

    test(
      'cancelling stream subscription does not release guest while process runs',
      () async {
        var releases = 0;
        final released = Completer<void>();
        final ready = Completer<void>();
        final buffer = StringBuffer();
        final socket = await ProxyCommandSocket.connect(
          command: 'printf ready; sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
        );
        addTearDown(socket.destroy);
        final sub = socket.stream.listen((chunk) {
          buffer.write(utf8.decode(chunk, allowMalformed: true));
          if (!ready.isCompleted && buffer.toString().contains('ready')) {
            ready.complete();
          }
        });
        await ready.future.timeout(const Duration(seconds: 2));
        await sub.cancel();
        await socket.done.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(releases, 0);
        socket.destroy();
        await released.future.timeout(const Duration(seconds: 5));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );

    test(
      'self-exiting proxy releases guest after process exits',
      () async {
        var releases = 0;
        final released = Completer<void>();
        final socket = await ProxyCommandSocket.connect(
          command: 'printf hi',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
        );
        final sub = socket.stream.listen((_) {});
        addTearDown(sub.cancel);
        await socket.done.timeout(const Duration(seconds: 2));
        await released.future.timeout(const Duration(seconds: 3));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );

    test(
      'leader exiting while background descendant runs keeps guest held until destroy',
      () async {
        final dir = await Directory.systemTemp.createTemp('sbm_proxy_pgid_');
        int? descendantPid;
        addTearDown(() async {
          if (descendantPid case final pid?) {
            try {
              Process.killPid(pid, ProcessSignal.sigkill);
            } catch (_) {}
          }
          if (await dir.exists()) {
            await dir.delete(recursive: true);
          }
        });
        final pidFile = File('${dir.path}/descendant.pid');
        final escaped = pidFile.path.replaceAll("'", "'\\''");
        var releases = 0;
        final released = Completer<void>();
        final ready = Completer<void>();
        final buffer = StringBuffer();
        final socket = await ProxyCommandSocket.connect(
          command:
              "sh -c 'exec <&- >&- 2>&-; printf \"%s\\n\" \"\$\$\" > \"\$1.tmp\" && mv \"\$1.tmp\" \"\$1\"; exec sleep 30' _ '$escaped' & printf ready; read _; exec >&-",
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
        );
        addTearDown(socket.destroy);
        final sub = socket.stream.listen((chunk) {
          buffer.write(utf8.decode(chunk, allowMalformed: true));
          if (!ready.isCompleted && buffer.toString().contains('ready')) {
            ready.complete();
          }
        });
        addTearDown(sub.cancel);
        await ready.future.timeout(const Duration(seconds: 2));

        // Wait until the background descendant publishes its PID before
        // letting the leader exit via stdin EOF.
        final pidDeadline = DateTime.now().add(const Duration(seconds: 2));
        while (!await pidFile.exists()) {
          if (DateTime.now().isAfter(pidDeadline)) {
            fail('background descendant did not record its PID');
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        descendantPid = int.parse((await pidFile.readAsString()).trim());

        await (socket as ProxyCommandSocket).closeWrite();
        await socket.done.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 250));
        expect(releases, 0);

        socket.destroy();
        await released.future.timeout(const Duration(seconds: 5));
        expect(releases, 1);

        // Verify the background descendant itself was terminated.
        final exitDeadline = DateTime.now().add(const Duration(seconds: 3));
        while (true) {
          final ps = await Process.run('ps', ['-o', 'stat=', '-p', '$descendantPid']);
          final stat = '${ps.stdout}'.trim();
          if (ps.exitCode != 0 || stat.isEmpty || stat.startsWith('Z')) {
            descendantPid = null;
            break;
          }
          if (DateTime.now().isAfter(exitDeadline)) {
            fail('background descendant $descendantPid survived destroy()');
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      },
      skip: Platform.isWindows,
    );

    test(
      'destroy waits for controllable exit confirmation before releasing guest',
      () async {
        var releases = 0;
        final released = Completer<void>();
        final exitCheckStarted = Completer<void>();
        final exitCheckResult = Completer<bool>();
        final socket = await ProxyCommandSocket.connect(
          command: 'sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
          isProcessAlive: () {
            if (!exitCheckStarted.isCompleted) exitCheckStarted.complete();
            return exitCheckResult.future;
          },
        );
        addTearDown(() {
          if (!exitCheckResult.isCompleted) exitCheckResult.complete(false);
          socket.destroy();
        });
        socket.destroy();
        await socket.done.timeout(const Duration(seconds: 2));
        await exitCheckStarted.future.timeout(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(releases, 0);

        exitCheckResult.complete(false);
        await released.future.timeout(const Duration(seconds: 2));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );

    test(
      'close retains guest lease while process remains alive and releases once exit is confirmed',
      () async {
        var alive = true;
        var releases = 0;
        final released = Completer<void>();
        final socket = await ProxyCommandSocket.connect(
          command: 'sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
          isProcessAlive: () async => alive,
        );
        addTearDown(() {
          alive = false;
        });

        await socket.close();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(releases, 0);

        alive = false;
        await released.future.timeout(const Duration(seconds: 2));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );

    test(
      'closing stderr while stdout stays active does not release guest early',
      () async {
        var releases = 0;
        final released = Completer<void>();
        final ready = Completer<void>();
        final buffer = StringBuffer();
        final socket = await ProxyCommandSocket.connect(
          command: 'exec 2>&-; printf ready; sleep 30',
          host: 'localhost',
          port: 22,
          user: 'fixture',
          originalHost: 'localhost',
          jump: '',
          onRelease: () {
            releases++;
            if (!released.isCompleted) released.complete();
          },
        );
        addTearDown(socket.destroy);
        final sub = socket.stream.listen((chunk) {
          buffer.write(utf8.decode(chunk, allowMalformed: true));
          if (!ready.isCompleted && buffer.toString().contains('ready')) {
            ready.complete();
          }
        });
        addTearDown(sub.cancel);
        await ready.future.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(releases, 0);
        socket.destroy();
        await released.future.timeout(const Duration(seconds: 5));
        expect(releases, 1);
      },
      skip: Platform.isWindows,
    );
  });
}
