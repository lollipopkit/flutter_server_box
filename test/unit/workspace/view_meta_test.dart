import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/menu/server_func.dart';
import 'package:server_box/data/model/server/monitor/monitor_access.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/ssh_credential.dart';
import 'package:server_box/data/model/workspace/workspace.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/workspace/view_meta.dart';

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('WorkspaceViewX', () {
    test('maps each WorkspaceView to its expected ServerFuncBtn, icon, and label', () {
      expect(WorkspaceView.term.func, ServerFuncBtn.terminal);
      expect(WorkspaceView.files.func, ServerFuncBtn.files);
      expect(WorkspaceView.docker.func, ServerFuncBtn.container);
      expect(WorkspaceView.proc.func, ServerFuncBtn.process);
      expect(WorkspaceView.systemd.func, ServerFuncBtn.systemd);
      expect(WorkspaceView.snippet.func, ServerFuncBtn.snippet);
      expect(WorkspaceView.status.func, isNull);
      expect(WorkspaceView.agent.func, isNull);

      expect(WorkspaceView.status.icon, Icons.monitor_heart_outlined);
      expect(WorkspaceView.agent.icon, Icons.auto_awesome);
      expect(WorkspaceView.docker.icon, Icons.view_in_ar_outlined);
      expect(WorkspaceView.systemd.icon, Icons.settings_applications_outlined);
      expect(WorkspaceView.term.icon, ServerFuncBtn.terminal.icon);

      expect(WorkspaceView.status.label, l10n.status);
      expect(WorkspaceView.agent.label, 'Agent');
      expect(WorkspaceView.term.label, ServerFuncBtn.terminal.toStr);
    });

    test('unavailableOn returns null for SSH server and status/agent views', () {
      final sshSpi = Spi(
        id: 's1',
        name: 'web-01',
        ssh: const SshCredential(ip: '10.0.0.1'),
      );
      for (final view in WorkspaceView.values) {
        expect(view.unavailableOn(sshSpi, null), isNull);
      }
    });

    test('unavailableOn reports reason for monitor-only server without exec/terminal grant', () {
      final monSpi = Spi(
        id: 'm1',
        name: 'mon-01',
        monitorHttp: const MonitorHttpCredential(
          addr: 'http://10.0.0.2:3770',
          pwd: 'pw',
        ),
      );
      const restricted = MonitorAccess(ok: false);

      expect(WorkspaceView.status.unavailableOn(monSpi, restricted), isNull);
      expect(WorkspaceView.agent.unavailableOn(monSpi, restricted), isNull);
      expect(WorkspaceView.term.unavailableOn(monSpi, restricted), isNotNull);
    });
  });

  group('wsTabTitle', () {
    test('formats view label with server name or localized unknown', () {
      final spi = Spi(
        id: 's2',
        name: 'web-02',
        ssh: const SshCredential(ip: '10.0.0.2'),
      );
      const tab = WsTab(id: 't1', view: WorkspaceView.term, serverId: 's2');

      expect(wsTabTitle(tab, spi), '${ServerFuncBtn.terminal.toStr} · web-02');
      expect(wsTabTitle(tab, null), '${ServerFuncBtn.terminal.toStr} · ${libL10n.unknown}');
    });
  });
}
