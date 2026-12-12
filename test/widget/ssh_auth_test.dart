import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:dartssh2/dartssh2.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_lib/generated/l10n/lib_l10n.dart';
import 'package:fl_lib/generated/l10n/lib_l10n_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart' as app_locale;
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/dial_cancel.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/host_keys.dart';
import 'package:server_box/core/utils/transport_failover.dart';
import 'package:server_box/data/file/transfer_worker.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';

import '../helpers/idle_ssh_socket.dart';
import '../helpers/route_fixture.dart';
import '../helpers/test_db.dart';

late Spi _spi;
late Spi _spiWithPassword;

void main() {
  final en = AppLocalizationsEn();
  final libEn = LibLocalizationsEn();

  setUp(() async {
    app_locale.l10n = en;
    await openTestDb();
    _spi = seedSshServer(
      name: 'Jump host',
      host: '192.0.2.1',
      port: 22,
      user: 'tester',
      id: 'jump-host',
    );
    _spiWithPassword = seedSshServer(
      name: 'Jump host',
      host: '192.0.2.1',
      port: 22,
      user: 'tester',
      pwd: 'stored-password',
      id: 'jump-host-with-password',
    );
  });

  tearDown(closeTestDb);

  test('unattended auth uses a saved password but declines a second factor', () {
    var requested = false;
    final password = KeyboardInteractiveAuth.handle(
      _spiWithPassword, SSHUserInfoRequest('Login', '', [SSHUserInfoPrompt('Password:', false)]),
      onInteractionRequired: () => requested = true,
    );
    expect(password, ['stored-password']);
    expect(requested, false);
    final secondFactor = KeyboardInteractiveAuth.handle(
      _spiWithPassword, SSHUserInfoRequest('Login', '', [SSHUserInfoPrompt('Verification code:', false)]),
      onInteractionRequired: () => requested = true,
    );
    expect(secondFactor, isNull);
    expect(requested, true);
  });

  test('empty keyboard-interactive request needs no dialog', () {
    final result = KeyboardInteractiveAuth.handle(
      _spi,
      SSHUserInfoRequest('', '', const []),
    );

    expect(result, isEmpty);
  });

  test('uses the stored password for an explicit password prompt', () {
    final result = KeyboardInteractiveAuth.handle(
      _spiWithPassword,
      SSHUserInfoRequest('Login', '', [SSHUserInfoPrompt('Password:', false)]),
    );

    expect(result, ['stored-password']);
  });

  test('SFTP authentication messages can cross isolate boundaries', () async {
    final spi = _spi;
    final events = await Isolate.run(
      () => <Object>[
        TransferKeyboardInteractivePrompt(
          id: 1,
          spi: spi,
          expiresAt: DateTime.now().add(KeyboardInteractiveAuth.promptTimeout),
          request: SSHUserInfoRequest('OTP', 'Enter a code', [
            SSHUserInfoPrompt('Code:', false),
          ]),
        ),
        TransferHostKeyPrompt(
          id: 2,
          info: HostKeyPromptInfo(
            spi: spi,
            keyType: 'ssh-ed25519',
            fingerprint: 'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
            isMismatch: false,
          ),
        ),
      ],
    );

    expect(events, hasLength(2));
    expect(events.first, isA<TransferKeyboardInteractivePrompt>());
    expect(events.last, isA<TransferHostKeyPrompt>());
  });

  testWidgets('collects every keyboard-interactive prompt response', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest(
                'Multi-factor authentication',
                'Enter all requested values.',
                [
                  SSHUserInfoPrompt('Password:', false),
                  SSHUserInfoPrompt('Verification code:', false),
                  SSHUserInfoPrompt('Comment:', true),
                ],
              ),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();

    expect(find.text('Multi-factor authentication'), findsOneWidget);
    expect(find.text('Enter all requested values.'), findsOneWidget);
    expect(find.text('${libEn.server}: Jump host'), findsOneWidget);

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(3));
    expect(tester.widget<TextField>(fields.at(0)).obscureText, isTrue);
    expect(tester.widget<TextField>(fields.at(1)).obscureText, isTrue);
    expect(tester.widget<TextField>(fields.at(2)).obscureText, isFalse);

    await tester.enterText(fields.at(0), 'secret');
    await tester.enterText(fields.at(1), '123456');
    await tester.enterText(fields.at(2), 'trusted device');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await resultFuture, ['secret', '123456', 'trusted device']);
  });

  testWidgets('hides a stored password prompt and asks only for OTP', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spiWithPassword,
              SSHUserInfoRequest('Multi-factor authentication', '', [
                SSHUserInfoPrompt('Password:', false),
                SSHUserInfoPrompt('Verification code:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();

    expect(find.text('Password:'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.labelText,
      en.sshVerificationCode,
    );
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await resultFuture, ['stored-password', '123456']);
  });

  testWidgets('preserves prompt order when stored password is last', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spiWithPassword,
              SSHUserInfoRequest('Multi-factor authentication', '', [
                SSHUserInfoPrompt('Verification code:', false),
                SSHUserInfoPrompt('Password:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await resultFuture, ['123456', 'stored-password']);
  });

  testWidgets('keeps the original prompt as a standardized field hint', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest('Multi-factor authentication', '', [
                SSHUserInfoPrompt('Enter backup code from list 3:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.labelText, en.sshVerificationCode);
    expect(field.decoration?.hintText, 'Enter backup code from list 3:');
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();

    expect(await resultFuture, isNull);
  });

  testWidgets('expires an unanswered authentication dialog', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    var cancelled = false;
    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest('OTP', '', [
                SSHUserInfoPrompt('Verification code:', false),
              ]),
              context: context,
              timeout: const Duration(seconds: 1),
              onCancelled: () => cancelled = true,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();
    expect(find.text('OTP'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(await resultFuture, isNull);
    expect(find.text('OTP'), findsNothing);
    expect(cancelled, isFalse);
  });

  testWidgets('a dial cancelled while it asks closes the dialog, refusing nothing', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    var cancelled = false;
    final dial = DialCancel();
    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest('OTP', '', [
                SSHUserInfoPrompt('Verification code:', false),
              ]),
              context: context,
              onCancelled: () => cancelled = true,
              cancel: dial,
            )
            as Future<List<String>?>;

    // `pumpAndSettle` never returns with a text field on screen.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('OTP'), findsOneWidget);
    dial.cancel();
    await tester.pump(const Duration(milliseconds: 500));

    expect(await resultFuture, isNull);
    expect(find.text('OTP'), findsNothing);
    expect(cancelled, isFalse);
  });

  testWidgets('a Cancel the timeout overtakes is still a cancellation', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    var cancelled = false;
    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest('OTP', '', [SSHUserInfoPrompt('Code:', false)]),
              context: context,
              timeout: const Duration(seconds: 2),
              onCancelled: () => cancelled = true,
            )
            as Future<List<String>?>;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    // Tapped just before the timeout: cancellation must be observable
    // immediately (even before the sheet's exit animation finishes or the
    // timeout window elapses).
    await tester.pump(const Duration(milliseconds: 990));
    await tester.tap(find.byType(TextButton).first);
    expect(cancelled, isTrue);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pumpAndSettle();

    expect(await resultFuture, isNull);
    expect(cancelled, isTrue);
  });

  testWidgets('keeps a one-time password user-editable', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spiWithPassword,
              SSHUserInfoRequest('Multi-factor authentication', '', [
                SSHUserInfoPrompt('One-time password:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.labelText,
      en.sshVerificationCode,
    );
    await tester.enterText(find.byType(TextField), '654321');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await resultFuture, ['654321']);
  });

  testWidgets('localizes a verification-code prompt', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            app_locale.l10n = AppLocalizations.of(ctx)!;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final resultFuture =
        KeyboardInteractiveAuth.handle(
              _spiWithPassword,
              SSHUserInfoRequest('Multi-factor authentication', '', [
                SSHUserInfoPrompt('Verification code:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.labelText,
      app_locale.l10n.sshVerificationCode,
    );
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await resultFuture, ['123456']);
  });

  testWidgets('cancelled response is not remembered', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    final request = SSHUserInfoRequest('OTP', '', [
      SSHUserInfoPrompt('Code:', false),
    ]);
    var cancelled = false;
    final firstFuture =
        KeyboardInteractiveAuth.handle(
              _spi,
              request,
              context: context,
              onCancelled: () => cancelled = true,
            )
            as Future<List<String>?>;
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '654321');
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();
    expect(await firstFuture, isNull);
    expect(cancelled, isTrue);

    final secondFuture =
        KeyboardInteractiveAuth.handle(_spi, request, context: context)
            as Future<List<String>?>;
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '',
    );
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();
    expect(await secondFuture, isNull);
  });

  testWidgets('serializes concurrent authentication dialogs', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [LibLocalizations.delegate],
        supportedLocales: LibLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) {
            context = ctx;
            ctx.setLibL10n();
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );

    Future<List<String>?> request(String title) =>
        KeyboardInteractiveAuth.handle(
              _spi,
              SSHUserInfoRequest(title, '', [
                SSHUserInfoPrompt('Code:', false),
              ]),
              context: context,
            )
            as Future<List<String>?>;

    final first = request('First challenge');
    final second = request('Second challenge');
    await tester.pumpAndSettle();

    expect(find.text('First challenge'), findsOneWidget);
    expect(find.text('Second challenge'), findsNothing);
    await tester.enterText(find.byType(TextField), '111111');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(find.text('First challenge'), findsNothing);
    expect(find.text('Second challenge'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '222222');
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();

    expect(await first, ['111111']);
    expect(await second, ['222222']);
  });

  group('terminal session keyboard-interactive dismissal', () {
    Future<BuildContext> pumpHost(WidgetTester tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [LibLocalizations.delegate],
          supportedLocales: LibLocalizations.supportedLocales,
          home: Builder(
            builder: (ctx) {
              context = ctx;
              ctx.setLibL10n();
              return const Scaffold(body: SizedBox());
            },
          ),
        ),
      );
      return context;
    }

    Future<Object?> connectAndCancel(
      WidgetTester tester,
      TerminalSession session,
    ) async {
      final context = await pumpHost(tester);
      Object? error;
      unawaited(session.connect(context: context).then((_) {}, onError: (Object e) => error = e));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();
      return error;
    }

    final request = SSHUserInfoRequest('OTP', '', [SSHUserInfoPrompt('Code:', false)]);

    testWidgets('a dismissed prompt ends the connect as cancelled', (tester) async {
      final session = TerminalSession(
        source: ServerSource(_spi),
        sshDialer: (spi, {onKeyboardInteractive}) async {
          await onKeyboardInteractive?.call(spi, request, DialCancel());
          throw SSHAuthFailError('All authentication methods failed');
        },
      );
      addTearDown(session.close);

      expect(await connectAndCancel(tester, session), isA<SshAuthCancelled>());
      expect(session.backend, isNull);
    });

    testWidgets('another method getting in does not override the dismissal', (tester) async {
      final client = SSHClient(IdleSshSocket(), username: 'tester');
      addTearDown(client.close);
      final session = TerminalSession(
        source: ServerSource(_spi),
        sshDialer: (spi, {onKeyboardInteractive}) async {
          await onKeyboardInteractive?.call(spi, request, DialCancel());
          return client;
        },
      );
      addTearDown(session.close);

      expect(await connectAndCancel(tester, session), isA<SshAuthCancelled>());
      expect(session.backend, isNull);
      expect(client.isClosed, isTrue);
    });

    testWidgets('a dismissed prompt still yields SshAuthCancelled on non-SSHAuthError transport failures', (tester) async {
      final session = TerminalSession(
        source: ServerSource(_spi),
        sshDialer: (spi, {onKeyboardInteractive}) async {
          await onKeyboardInteractive?.call(spi, request, DialCancel());
          throw const SocketException('peer closed after cancel');
        },
      );
      addTearDown(session.close);

      expect(await connectAndCancel(tester, session), isA<SshAuthCancelled>());
      expect(session.backend, isNull);
    });
  });
}
