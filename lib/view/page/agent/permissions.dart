import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:server_box/core/route/route_dial_service.dart';
import 'package:server_box/data/model/server/server_private_info.dart';

/// fl_pi_llm_ui's [PermissionsPage], for this app's Agent
/// ([LocalPermissionsSource]) and a monitor's Agent mode
/// ([MonitorPermissionsSource]).
abstract final class AgentPermissions {
  static const route = AppRouteArg<void, PermissionsSource>(
    page: PermissionsPage.new,
    path: '/agent/permissions',
  );
}

/// A monitor agent's (`/api/v1/agent/permissions`), over a pooled route lease.
final class MonitorPermissionsSource extends PermissionsSource {
  MonitorPermissionsSource(Spi spi)
    : _holder = RouteMonitorHolder(
        (cancel) => RouteDialService.acquireMonitor(spi, cancel: cancel),
      );

  final RouteMonitorHolder _holder;

  @override
  Future<LlmPermissionsView> load() => _holder.run((c) => c.agentPermissions());

  @override
  Future<LlmPermissionsView> save(LlmPermissions p) =>
      _holder.run((c) => c.saveAgentPermissions(p));

  @override
  void dispose() => _holder.release();
}
