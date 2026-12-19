import { describe, expect, it } from 'vitest'
import {
  badgeToneOf,
  computeUniqueRowKeys,
  evalDerivedMap,
  interpolateTemplate,
  safeRatio,
  toneColor,
  type UiActionResult,
  type UiActionSpec,
  type UiNode,
  type UiSpec,
} from '../desk/webapps/uiNode'

function collect(node: UiNode, nodeTypes: Set<string>, actionKinds: Set<string>) {
  nodeTypes.add(node.type)
  const recordAction = (a: UiActionSpec | null | undefined) => {
    if (a) actionKinds.add(a.kind)
  }
  switch (node.type) {
    case 'column':
    case 'row':
    case 'grid':
    case 'card':
    case 'settingsGroup':
    case 'expand':
      for (const c of node.children ?? []) collect(c, nodeTypes, actionKinds)
      break
    case 'cond':
      for (const c of node.then ?? []) collect(c, nodeTypes, actionKinds)
      for (const c of node.otherwise ?? []) collect(c, nodeTypes, actionKinds)
      break
    case 'listTile':
    case 'button':
    case 'switch':
    case 'tabs':
    case 'select':
    case 'chipGroup':
    case 'sort':
    case 'banner':
    case 'empty':
      recordAction(node.action)
      break
    case 'dataTable':
      recordAction(node.rowAction)
      break
    case 'itemList':
      recordAction(node.toggleAction)
      recordAction(node.rowAction)
      for (const m of node.menuActions ?? []) recordAction(m.action)
      break
  }
}

describe('shared UiNode golden JSON contract', () => {
  it('covers all UiNode, UiActionSpec, UiDerivedOp, and UiEffect variants', async () => {
    const raw = (
      await import('../../../../crates/sbm_app_runtime/tests/fixtures/ui_node_golden.json')
    ).default as unknown as {
      spec: UiSpec
      actionResult: UiActionResult
    }

    const nodeTypes = new Set<string>()
    const actionKinds = new Set<string>()
    collect(raw.spec.root, nodeTypes, actionKinds)
    for (const s of Object.values(raw.spec.sheets ?? {})) {
      collect(s.body, nodeTypes, actionKinds)
      if (s.submitAction) actionKinds.add(s.submitAction.kind)
    }
    for (const p of Object.values(raw.spec.pages ?? {})) {
      collect(p.body, nodeTypes, actionKinds)
    }
    for (const h of raw.spec.headerActions ?? []) actionKinds.add(h.action.kind)
    if (raw.spec.fab) actionKinds.add(raw.spec.fab.action.kind)

    for (const t of [
      'column', 'row', 'grid', 'card', 'settingsGroup', 'listTile', 'kvRow', 'stat',
      'badge', 'text', 'markdown', 'logView', 'progress', 'button', 'input', 'switch',
      'table', 'tabs', 'select', 'chipGroup', 'searchBar', 'sort', 'dataTable', 'cond',
      'sectionHeader', 'banner', 'expand', 'itemList', 'sparkline', 'timeSeriesChart',
      'heatGrid', 'divider', 'hidden', 'empty',
    ]) {
      expect(nodeTypes.has(t), `missing node type: ${t}`).toBe(true)
    }

    for (const k of ['set', 'toggle', 'openSheet', 'closeSheet', 'pushPage', 'popPage', 'copy', 'remote']) {
      expect(actionKinds.has(k), `missing action kind: ${k}`).toBe(true)
    }

    const derivedOps = new Set<string>((raw.spec.derived ?? []).flatMap((d) => d.ops.map((o) => o.op)))
    for (const op of ['search', 'filterEq', 'sort', 'count', 'sum', 'findBy']) {
      expect(derivedOps.has(op), `missing derived op: ${op}`).toBe(true)
    }

    const effectTypes = new Set<string>((raw.actionResult.effects ?? []).map((e) => e.type))
    for (const et of ['toast', 'openSheet', 'closeSheet', 'pushPage', 'popPage', 'copy', 'trigger', 'runJob']) {
      expect(effectTypes.has(et), `missing effect type: ${et}`).toBe(true)
    }

    const computed = evalDerivedMap(raw.spec.derived, raw.spec.initialState)
    expect(computed.itemCount).toBe(2)
    expect(computed.totalMem).toBe(320)
    expect((computed.filteredItems as Array<{ id: string }>)[0].id).toBe('row-2')
    expect((computed.selectedItem as { name: string }).name).toBe('nginx')
    expect(interpolateTemplate(raw.spec.pages!.detail.title, raw.spec.initialState, computed)).toBe('Item row-1')
    expect(computeUniqueRowKeys([{ id: 'a' }, { id: 'a' }], 'id')).toEqual(['k_a', 'k_a#1'])
    expect(safeRatio('1.5')).toBe(1)
    expect(safeRatio('-0.2')).toBe(0)
    expect(toneColor('danger')).toBe('var(--color-danger)')
    expect(badgeToneOf('info')).toBe('accent')
  })
})
