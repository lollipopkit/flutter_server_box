import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/view/page/agent/agent.dart';
import 'package:server_box/view/page/benchmark/tab.dart';
import 'package:server_box/view/page/file/tab.dart';
import 'package:server_box/view/page/home_tab_page.dart';
import 'package:server_box/view/page/monitor/tab.dart';
import 'package:server_box/view/page/remote_desktop/tab.dart';
import 'package:server_box/view/page/server/tab/tab.dart';
import 'package:server_box/view/page/snippet/list.dart';
import 'package:server_box/view/page/ssh/tab.dart';
import 'package:server_box/view/page/virt/tab.dart';
import 'package:server_box/view/page/workspace/tab.dart';

void main() {
  test('maps every AppTab to its dedicated page widget', () {
    expect(AppTab.server.page, isA<ServerPage>());
    expect(AppTab.ssh.page, isA<SSHTabPage>());
    expect(AppTab.file.page, isA<FileTabPage>());
    expect(AppTab.snippet.page, isA<SnippetListPage>());
    expect(AppTab.agent.page, isA<AgentPage>());
    expect(AppTab.benchmark.page, isA<BenchmarkTabPage>());
    expect(AppTab.remoteDesktop.page, isA<RemoteDesktopTabPage>());
    expect(AppTab.virt.page, isA<VirtTabPage>());
    expect(AppTab.workspace.page, isA<WorkspaceTabPage>());
    expect(AppTab.monitor.page, isA<MonitorTabPage>());
  });

  test('every AppTab maps to a unique page runtimeType', () {
    final types = AppTab.values.map((tab) => tab.page.runtimeType).toSet();
    expect(types.length, AppTab.values.length);
  });
}
