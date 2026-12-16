import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/terminal/terminal_session.dart';
import 'package:server_box/data/terminal/terminal_source.dart';
import 'package:server_box/data/terminal/terminal_title.dart';
import 'package:server_box/data/terminal/tmux/tmux_ids.dart';
import 'package:xterm_plus/core.dart';

String _b64(String text) => base64.encode(utf8.encode(text));

void main() {
  group('TerminalTitleFormat.shortenDir', () {
    test('shortens user home prefixes to ~', () {
      expect(
        TerminalTitleFormat.shortenDir('/root', userName: 'root'),
        '~',
      );
      expect(
        TerminalTitleFormat.shortenDir('/root/proj/sbm/', userName: 'root'),
        '~/proj/sbm',
      );
      expect(
        TerminalTitleFormat.shortenDir(
          '/root/a/b/c/d',
          userName: 'root',
        ),
        '~/…/c/d',
      );
      expect(
        TerminalTitleFormat.shortenDir('/home/ops/app/api', userName: 'ops'),
        '~/app/api',
      );
      expect(
        TerminalTitleFormat.shortenDir(
          '/Users/lk/proj/server_box/lib',
          userName: 'lk',
        ),
        '~/…/server_box/lib',
      );
      expect(
        TerminalTitleFormat.shortenDir(
          '/custom/home/work/repo',
          homeDir: '/custom/home/',
        ),
        '~/work/repo',
      );
      expect(
        TerminalTitleFormat.shortenDir('/', homeDir: '/'),
        '/',
      );
    });

    test('keeps short absolute paths and truncates deep ones', () {
      expect(TerminalTitleFormat.shortenDir('/'), '/');
      expect(TerminalTitleFormat.shortenDir('/etc/nginx'), '/etc/nginx');
      expect(
        TerminalTitleFormat.shortenDir('/var/log/nginx/access'),
        '…/nginx/access',
      );
    });
  });

  group('TerminalTitleFormat.resolveBinaryName', () {
    test('prefers tmuxCommand > statusApp > oscTitle > fallbackShellPath', () {
      expect(
        TerminalTitleFormat.resolveBinaryName(
          tmuxCommand: '/usr/bin/nvim',
          statusApp: 'cargo',
          oscTitle: 'python3 app.py',
          fallbackShellPath: '/bin/zsh',
        ),
        'nvim',
      );
      expect(
        TerminalTitleFormat.resolveBinaryName(
          statusApp: 'cargo',
          oscTitle: 'python3 app.py',
          fallbackShellPath: '/bin/zsh',
        ),
        'cargo',
      );
      expect(
        TerminalTitleFormat.resolveBinaryName(
          oscTitle: 'cargo build --release',
          fallbackShellPath: '/bin/zsh',
        ),
        'cargo',
      );
      expect(
        TerminalTitleFormat.resolveBinaryName(
          oscTitle: 'root@pve:~/proj',
          fallbackShellPath: '/opt/homebrew/bin/-zsh',
        ),
        'zsh',
      );
      expect(
        TerminalTitleFormat.resolveBinaryName(
          fallbackShellPath: r'C:\Program Files\PowerShell\7\pwsh.exe',
        ),
        'pwsh.exe',
      );
    });

    test('skips path and user@host OSC titles', () {
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle('root@pve:~/proj'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle('/var/log/syslog'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle('~/proj/sbm'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle('proj/server_box'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle(r'proj\server_box'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle(r'\Windows\System32'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractBinaryFromOscTitle('claude — server_box'),
        'claude',
      );
    });
  });

  group('TerminalTitleFormat sanitization', () {
    test('strips control characters, Bidi overrides, and caps length', () {
      expect(
        TerminalTitleFormat.sanitizeText('cargo\r\n\x07\u202Ebuild\u2066\tnow'),
        'cargo build now',
      );
      expect(
        TerminalTitleFormat.sanitizePath('/root/\u202Eproj\x1b/sbm'),
        '/root/proj/sbm',
      );
      final huge = 'a' * 10000;
      expect(TerminalTitleFormat.sanitizeText(huge).length, 256);
      expect(TerminalTitleFormat.sanitizePath('/$huge').length, 512);
    });
  });

  group('TerminalTitleFormat.format', () {
    test('formats default template and collapses empty segments', () {
      expect(
        TerminalTitleFormat.format(
          template: TerminalTitleFormat.defaultTemplate,
          serverName: 'pve',
          protocol: 'SSH',
          workingDir: '/root/proj/sbm',
          userName: 'root',
          binaryName: 'cargo',
        ),
        '~/proj/sbm · cargo',
      );
      expect(
        TerminalTitleFormat.format(
          template: '{server} · {dir} · {bin}',
          serverName: 'pve',
          protocol: 'SSH',
          binaryName: 'zsh',
        ),
        'pve · zsh',
      );
      expect(
        TerminalTitleFormat.format(
          template: '{dir} · {bin}',
          serverName: 'pve',
          protocol: 'SSH',
          oscTitle: 'root@pve: /etc',
        ),
        'root@pve: /etc',
      );
      expect(
        TerminalTitleFormat.format(
          template: '{dir} · {bin}',
          serverName: 'pve',
          protocol: 'SSH',
        ),
        'pve',
      );
    });
  });

  group('TerminalTitleFormat visual parsing', () {
    test('round-trips visual templates and rejects freeform text', () {
      final parsed = TerminalTitleFormat.tryParseVisual('{dir} · {bin}');
      expect(parsed, isNotNull);
      expect(parsed!.tokens, ['dir', 'bin']);
      expect(parsed.separator, ' · ');
      expect(
        TerminalTitleFormat.buildVisualTemplate(
          parsed.tokens,
          parsed.separator,
        ),
        '{dir} · {bin}',
      );

      final single = TerminalTitleFormat.tryParseVisual('{server}');
      expect(single?.tokens, ['server']);

      expect(
        TerminalTitleFormat.tryParseVisual('[{server}] {dir}'),
        isNull,
      );
      expect(
        TerminalTitleFormat.tryParseVisual('{dir} · {bin} · {dir}'),
        isNull,
      );
      expect(
        TerminalTitleFormat.extractFieldKeys(
          '[{server}] {dir} ({unknown}) {server}',
        ),
        ['server', 'dir'],
      );
    });
  });

  group('TerminalSession titleMeta & TerminalStatus extensions', () {
    test('notifies titleMeta on OSC 0/2 title and OSC 7 cwd', () {
      final session = TerminalSession(
        source: const ServerSource(Spi(name: 'pve', id: 'pve')),
      );
      addTearDown(session.close);

      var notifications = 0;
      session.titleMeta.addListener(() => notifications++);

      session.terminal.write('\x1b]2;cargo\r\n\u202Ebuild --release\x07');
      expect(session.terminalTitle, 'cargo build --release');
      expect(notifications, 1);

      // OSC 7 preserves exact decoded path (e.g. trailing space for SFTP),
      // while TerminalTitleFormat.format sanitizes it for header display.
      session.terminal.write('\x1b]7;file://pve/root/proj%20\x07');
      expect(session.workingDirectory, '/root/proj ');
      expect(notifications, 2);
      expect(
        TerminalTitleFormat.format(
          template: '{dir}',
          serverName: 'pve',
          protocol: 'SSH',
          workingDir: '/root/\u202Eproj/sbm',
          userName: 'root',
        ),
        '~/proj/sbm',
      );
    });

    test('tracks reportCount, headline owner, and batched dismissAllPersistent', () {
      final session = TerminalSession(
        source: const ServerSource(Spi(name: 'pve', id: 'pve')),
      );
      addTearDown(session.close);

      final status = session.status;
      status.shell.apply(
        ProgramStatusReport.parse([
          'state=done:id=build:app=cargo:title=${_b64('Build')}',
        ])!,
      );
      status.applyPane(
        TmuxPaneId('%2'),
        ProgramStatusReport.parse([
          'state=error:id=deploy:app=ansible:title=${_b64('Deploy')}:msg=${_b64('Exit 1')}',
        ])!,
      );
      status.applyPane(
        TmuxPaneId('%3'),
        ProgramStatusReport.parse([
          'state=working:id=test:app=flutter:progress=65',
        ])!,
      );

      expect(status.reportCount, 3);
      expect(status.persistentReportCount, 2);

      // error is more urgent than done and working.
      final headline = status.headline;
      expect(headline, isNotNull);
      expect(headline!.state, ProgramState.error);
      expect(headline.app, 'ansible');
      expect(headline.recordId, ['deploy']);
      expect(headline.pane, TmuxPaneId('%2'));

      var batchNotifications = 0;
      status.addListener(() => batchNotifications++);
      status.dismissAllPersistent();
      expect(batchNotifications, 1);
      expect(status.persistentReportCount, 0);
      expect(status.reportCount, 1);
      expect(status.headline?.state, ProgramState.working);
      expect(status.headline?.progress, 65);
    });

    test('matches OSC 9;4 progress bar to winning state across panes', () {
      final session = TerminalSession(
        source: const ServerSource(Spi(name: 'pve', id: 'pve')),
      );
      addTearDown(session.close);

      final status = session.status;
      status.applyPane(
        TmuxPaneId('%1'),
        const TerminalProgress(TerminalProgressState.normal, 50),
      );
      status.applyPane(
        TmuxPaneId('%2'),
        const TerminalProgress(TerminalProgressState.error, 20),
      );

      expect(status.reportCount, 2);
      final headline = status.headline;
      expect(headline?.state, ProgramState.error);
      expect(headline?.progress, 20);
    });
  });
}
