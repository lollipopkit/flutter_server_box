import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';

/// fl_pi_llm_ui's [PermissionsPage], for this app's Agent
/// ([LocalPermissionsSource]) and a monitor's Agent mode
/// ([MonitorPermissionsSource]).
abstract final class AgentPermissions {
  static const route = AppRouteArg<void, PermissionsSource>(
    page: PermissionsPage.new,
    path: '/agent/permissions',
  );
}

/// A monitor agent's (`/api/v1/agent/permissions`), over the server's shared
/// [MonitorClientLease].
final class MonitorPermissionsSource extends PermissionsSource {
  MonitorPermissionsSource(MonitorHttpCredential cred) : _lease = MonitorClientLease(cred);

  final MonitorClientLease _lease;

  @override
  Future<LlmPermissionsView> load() => _lease.client.agentPermissions();

  @override
  Future<LlmPermissionsView> save(LlmPermissions p) => _lease.client.saveAgentPermissions(p);

  @override
  void dispose() => _lease.release();
}
