import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/view/page/ssh/agent_panel_layout.dart';

void main() {
  group('agentPanelPlacementForWidth', () {
    test('uses bottom sheet on phone and narrow tablet widths', () {
      expect(agentPanelPlacementForWidth(390), AgentPanelPlacement.bottomSheet);
      expect(agentPanelPlacementForWidth(799), AgentPanelPlacement.bottomSheet);
    });

    test('uses side panel on desktop and wide tablet widths', () {
      expect(agentPanelPlacementForWidth(800), AgentPanelPlacement.sidePanel);
      expect(agentPanelPlacementForWidth(1440), AgentPanelPlacement.sidePanel);
    });
  });
}
