import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/plugin/ui_node.dart';

void _collectTypes(
  PluginUiNode node,
  Set<Type> nodeTypes,
  Set<Type> actionTypes,
) {
  nodeTypes.add(node.runtimeType);
  void recordAction(PluginUiActionSpec? a) {
    if (a != null) actionTypes.add(a.runtimeType);
  }

  switch (node) {
    case PluginUiColumn(:final children) ||
        PluginUiRow(:final children) ||
        PluginUiGrid(:final children) ||
        PluginUiCard(:final children) ||
        PluginUiSettingsGroup(:final children) ||
        PluginUiExpand(:final children):
      for (final c in children) {
        _collectTypes(c, nodeTypes, actionTypes);
      }
    case PluginUiCond(:final then, :final otherwise):
      for (final c in then) {
        _collectTypes(c, nodeTypes, actionTypes);
      }
      for (final c in otherwise) {
        _collectTypes(c, nodeTypes, actionTypes);
      }
    case PluginUiListTile(:final action) ||
        PluginUiButton(:final action) ||
        PluginUiSwitch(:final action) ||
        PluginUiTabs(:final action) ||
        PluginUiSelect(:final action) ||
        PluginUiChipGroup(:final action) ||
        PluginUiSort(:final action) ||
        PluginUiBanner(:final action):
      recordAction(action);
    case PluginUiDataTable(:final rowAction):
      recordAction(rowAction);
    case PluginUiEmpty(:final action):
      recordAction(action);
    case PluginUiItemList(
      :final toggleAction,
      :final rowAction,
      :final menuActions,
    ):
      recordAction(toggleAction);
      recordAction(rowAction);
      for (final m in menuActions) {
        recordAction(m.action);
      }
    default:
      break;
  }
}

void main() {
  test('shared golden JSON fixture parses every UiNode, Action, Derived, and Effect variant', () {
    final file = File(
      'crates/sbm_app_runtime/tests/fixtures/ui_node_golden.json',
    );
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

    final spec = PluginUiSpec.fromMap(raw['spec']! as Map<String, Object?>);
    final result = PluginUiActionResult.fromMap(
      raw['actionResult']! as Map<String, Object?>,
    );

    final nodeTypes = <Type>{};
    final actionTypes = <Type>{};
    _collectTypes(spec.root, nodeTypes, actionTypes);
    for (final s in spec.sheets.values) {
      _collectTypes(s.body, nodeTypes, actionTypes);
      if (s.submitAction != null) actionTypes.add(s.submitAction.runtimeType);
    }
    for (final p in spec.pages.values) {
      _collectTypes(p.body, nodeTypes, actionTypes);
    }
    for (final h in spec.headerActions) {
      actionTypes.add(h.action.runtimeType);
    }
    if (spec.fab != null) actionTypes.add(spec.fab!.action.runtimeType);

    expect(nodeTypes, containsAll(<Type>[
      PluginUiColumn,
      PluginUiRow,
      PluginUiGrid,
      PluginUiCard,
      PluginUiSettingsGroup,
      PluginUiListTile,
      PluginUiKvRow,
      PluginUiStat,
      PluginUiBadge,
      PluginUiText,
      PluginUiMarkdown,
      PluginUiLogView,
      PluginUiProgress,
      PluginUiButton,
      PluginUiInput,
      PluginUiSwitch,
      PluginUiTable,
      PluginUiTabs,
      PluginUiSelect,
      PluginUiChipGroup,
      PluginUiSearchBar,
      PluginUiSort,
      PluginUiDataTable,
      PluginUiCond,
      PluginUiSectionHeader,
      PluginUiBanner,
      PluginUiExpand,
      PluginUiItemList,
      PluginUiSparkline,
      PluginUiTimeSeriesChart,
      PluginUiHeatGrid,
      PluginUiDivider,
      PluginUiHidden,
      PluginUiEmpty,
    ]));

    expect(actionTypes, containsAll(<Type>[
      PluginUiActionSet,
      PluginUiActionToggle,
      PluginUiActionOpenSheet,
      PluginUiActionCloseSheet,
      PluginUiActionPushPage,
      PluginUiActionPopPage,
      PluginUiActionCopy,
      PluginUiActionRemote,
    ]));

    final derivedOpTypes = <Type>{
      for (final d in spec.derived)
        for (final op in d.ops) op.runtimeType,
    };
    expect(derivedOpTypes, containsAll(<Type>[
      PluginUiDerivedSearch,
      PluginUiDerivedFilterEq,
      PluginUiDerivedSort,
      PluginUiDerivedCount,
      PluginUiDerivedSum,
      PluginUiDerivedFindBy,
    ]));

    final effectTypes = <Type>{for (final e in result.effects) e.runtimeType};
    expect(effectTypes, containsAll(<Type>[
      PluginUiEffectToast,
      PluginUiEffectOpenSheet,
      PluginUiEffectCloseSheet,
      PluginUiEffectPushPage,
      PluginUiEffectPopPage,
      PluginUiEffectCopy,
      PluginUiEffectTrigger,
      PluginUiEffectRunJob,
    ]));

    expect(spec.initAction, 'init');
    expect(spec.poll?.intervalMs, 5000);
    expect(spec.refreshAction, 'refresh');
    expect(result.patch['enabled'], isFalse);
    expect(result.patch['selectedId'], 'row-2');
  });
}
