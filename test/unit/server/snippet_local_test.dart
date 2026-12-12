import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:xterm_plus/xterm_plus.dart';

import '../../helpers/route_fixture.dart';
import '../../helpers/rust_lib_helper.dart';
import '../../helpers/test_db.dart';

/// The macros themselves are `sbm_parser::snippet`'s, tested there
/// (`snippet_compat.rs` holds the cases this file used to); what is left is
/// what the app adds: the context a [Spi] answers and the typing.
void main() {
  setUpAll(initRustLibForTest);

  group('typing', _stopsWhenReplaced);

  late Spi spi;
  setUp(() async {
    await openTestDb();
    spi = seedSshServer(
      name: 'box',
      id: 'box-1',
      host: '10.0.0.1',
      user: 'lk',
      port: 2222,
    );
  });
  tearDown(closeTestDb);

  group('which snippets a terminal on this device can run', () {
  });

  group('formatting', () {
    test('a server answers its own placeholders', () {
      const snippet = Snippet(id: 'n', name: 'n', script: r'ssh ${user}@${host} -p ${port}');
      expect(snippet.fmtWithSpi(spi), 'ssh lk@10.0.0.1 -p 2222');
    });

    test('a value the server does not have is refused, not emptied', () {
      // No password: the server signs in with a key.
      const snippet = Snippet(id: 'n', name: 'n', script: r'sshpass -p ${pwd} true');
      expect(() => snippet.fmtWithSpi(spi), throwsA(isA<SnippetException>()));
      expect(
        () => snippet.runInTerm(Terminal(), spi),
        throwsA(isA<SnippetException>()),
      );
    });
  });

  test('the terminal macros are typed as keys', () {
    final typed = StringBuffer();
    final terminal = Terminal()..onOutput = typed.write;
    fakeAsync((async) {
      unawaited(
        const Snippet(
          id: 's',
          name: 's',
          script: r'echo ${name}${enter}${ctrl+c}',
        ).runInTerm(terminal, spi),
      );
      async.flushMicrotasks();
    });
    expect(typed.toString(), 'echo box\r\x03');
  });
}

/// A snippet that waits stops typing once the shell it began in has gone.
void _stopsWhenReplaced() {
  test('after a wait, nothing more once the shell is not the one', () {
    fakeAsync((async) {
      final typed = StringBuffer();
      final terminal = Terminal()..onOutput = typed.write;
      var alive = true;
      unawaited(
        const Snippet(
          id: 's',
          name: 's',
          script: r'first ${sleep 1} second',
        ).runInTerm(terminal, null, alive: () => alive),
      );
      async.flushMicrotasks();
      expect(typed.toString(), contains('first'));
      alive = false;
      async.elapse(const Duration(seconds: 2));
      expect(typed.toString(), isNot(contains('second')));
    });
  });

  test('and all of it while it is', () {
    fakeAsync((async) {
      final typed = StringBuffer();
      final terminal = Terminal()..onOutput = typed.write;
      unawaited(
        const Snippet(
          id: 's',
          name: 's',
          script: r'first ${sleep 1} second',
        ).runInTerm(terminal, null, alive: () => true),
      );
      async.elapse(const Duration(seconds: 2));
      expect(typed.toString(), contains('second'));
    });
  });
}
