enum AgentPanelPlacement { bottomSheet, sidePanel }

const agentSidePanelBreakpoint = 800.0;

AgentPanelPlacement agentPanelPlacementForWidth(double width) {
  return width >= agentSidePanelBreakpoint
      ? AgentPanelPlacement.sidePanel
      : AgentPanelPlacement.bottomSheet;
}
