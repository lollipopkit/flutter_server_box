/// Declarative and reactive native UI contract mirrored from `crates/sbm_plugin_sdk/src/lib.rs`
/// and `lib/data/model/plugin/ui_node.dart`.

export const MAX_STORE_KEYS = 64

export type UiTone = 'neutral' | 'primary' | 'success' | 'warning' | 'danger' | 'info'

export interface UiOption {
  value: string
  label: string
}

export interface UiSortOption {
  value: string
  label: string
  icon?: string | null
  defaultDesc?: boolean | null
}

export interface UiConfirmSpec {
  title: string
  message: string
  confirmLabel?: string | null
  destructive?: boolean
}

export type UiActionSpec =
  | { kind: 'set'; key: string; value: unknown }
  | { kind: 'toggle'; key: string }
  | {
      kind: 'openSheet'
      sheet: string
      set?: Record<string, unknown>
      fromRow?: Record<string, string>
    }
  | { kind: 'closeSheet' }
  | {
      kind: 'pushPage'
      page: string
      set?: Record<string, unknown>
      fromRow?: Record<string, string>
    }
  | { kind: 'popPage' }
  | { kind: 'copy'; text: string }
  | {
      kind: 'remote'
      action: string
      sendKeys?: string[]
      args?: Record<string, unknown>
      fromRow?: Record<string, string>
      confirm?: UiConfirmSpec | null
    }

export interface UiItemMenuAction {
  label: string
  icon?: string | null
  destructive?: boolean
  action: UiActionSpec
}

export interface UiHeaderAction {
  id: string
  label: string
  icon: string
  action: UiActionSpec
}

export interface UiFabSpec {
  label: string
  icon: string
  action: UiActionSpec
}

export interface UiChartSeries {
  label: string
  metricKey?: string | null
  labels?: [string, string][]
  values?: number[]
  valuesKey?: string | null
  tone?: UiTone | null
}

export interface UiHeatCell {
  label: string
  value: number
  display?: string | null
  tone?: UiTone | null
}

export interface UiDataColumn {
  key: string
  label: string
  flex?: number | null
  numeric?: boolean
  monospace?: boolean
  badge?: boolean
  progress?: boolean
  sortable?: boolean
  hideOnNarrow?: boolean
}

export type UiNode =
  | { type: 'column'; spacing?: number | null; children?: UiNode[] }
  | { type: 'row'; spacing?: number | null; justify?: 'start' | 'between' | 'end' | null; children?: UiNode[] }
  | { type: 'grid'; columns: number; spacing?: number | null; children?: UiNode[] }
  | { type: 'card'; title?: string | null; subtitle?: string | null; children?: UiNode[] }
  | { type: 'settingsGroup'; title?: string | null; children?: UiNode[] }
  | {
      type: 'listTile'
      title: string
      subtitle?: string | null
      leadingIcon?: string | null
      trailingText?: string | null
      actionId?: string | null
      action?: UiActionSpec | null
    }
  | { type: 'kvRow'; label: string; value?: string; valueKey?: string | null; monospace?: boolean }
  | {
      type: 'stat'
      label: string
      value?: string
      valueKey?: string | null
      delta?: string | null
      deltaKey?: string | null
      tone?: UiTone | null
    }
  | { type: 'badge'; text?: string; textKey?: string | null; icon?: string | null; tone?: UiTone | null }
  | {
      type: 'text'
      text?: string
      textKey?: string | null
      style?: string | null
      monospace?: boolean
      tone?: UiTone | null
    }
  | { type: 'markdown'; data: string }
  | { type: 'logView'; lines?: string[]; linesKey?: string | null }
  | { type: 'progress'; value?: number | null; valueKey?: string | null; label?: string | null }
  | {
      type: 'button'
      id: string
      label: string
      icon?: string | null
      primary?: boolean
      destructive?: boolean
      disabled?: boolean
      disabledKey?: string | null
      action?: UiActionSpec | null
    }
  | {
      type: 'input'
      id: string
      label?: string | null
      placeholder?: string | null
      value?: string
      bind?: string | null
      obscure?: boolean
    }
  | {
      type: 'switch'
      id: string
      label: string
      subtitle?: string | null
      value?: boolean
      bind?: string | null
      action?: UiActionSpec | null
    }
  | { type: 'table'; columns: string[]; rows?: string[][] }
  | {
      type: 'tabs'
      id: string
      selected?: string
      bind?: string | null
      options: UiOption[]
      action?: UiActionSpec | null
    }
  | {
      type: 'select'
      id: string
      label?: string | null
      value?: string
      bind?: string | null
      options: UiOption[]
      action?: UiActionSpec | null
    }
  | {
      type: 'chipGroup'
      id: string
      selected?: string[]
      bind?: string | null
      multi?: boolean
      options: UiOption[]
      action?: UiActionSpec | null
    }
  | { type: 'searchBar'; id: string; bind: string; placeholder?: string | null }
  | {
      type: 'sort'
      id: string
      bind?: string | null
      descBind?: string | null
      value?: string | null
      descending?: boolean
      options: UiSortOption[]
      action?: UiActionSpec | null
    }
  | {
      type: 'dataTable'
      id: string
      itemsKey: string
      itemKey: string
      columns: UiDataColumn[]
      sortKeyBind?: string | null
      sortDescBind?: string | null
      rowAction?: UiActionSpec | null
      emptyText?: string | null
      dense?: boolean
    }
  | {
      type: 'cond'
      key: string
      equals?: unknown
      truthy?: boolean | null
      then?: UiNode[]
      otherwise?: UiNode[]
    }
  | { type: 'sectionHeader'; label: string; countKey?: string | null }
  | {
      type: 'banner'
      icon?: string | null
      label: string
      title?: string
      titleKey?: string | null
      trailing?: string | null
      trailingKey?: string | null
      monospace?: boolean
      tone?: UiTone | null
      action?: UiActionSpec | null
    }
  | {
      type: 'expand'
      title: string
      subtitle?: string | null
      subtitleKey?: string | null
      icon?: string | null
      children?: UiNode[]
    }
  | {
      type: 'itemList'
      id: string
      itemsKey: string
      itemKey: string
      titleField: string
      subtitleField?: string | null
      subtitlePrefix?: string | null
      subtitleMonospace?: boolean
      badgeField?: string | null
      tagField?: string | null
      metaField?: string | null
      enabledField?: string | null
      toggleAction?: UiActionSpec | null
      rowAction?: UiActionSpec | null
      menuActions?: UiItemMenuAction[]
      emptyText?: string | null
      emptyIcon?: string | null
    }
  | {
      type: 'sparkline'
      metricKey?: string | null
      labels?: [string, string][]
      windowSecs?: number | null
      values?: number[]
      valuesKey?: string | null
      tone?: UiTone | null
      height?: number | null
      label?: string | null
    }
  | {
      type: 'timeSeriesChart'
      title?: string | null
      series: UiChartSeries[]
      windowSecs?: number | null
      unit?: string | null
      yMax?: number | null
      height?: number | null
      areaFill?: boolean
    }
  | {
      type: 'heatGrid'
      title?: string | null
      cells?: UiHeatCell[]
      cellsKey?: string | null
      metricPrefix?: string | null
      maxValue?: number | null
      columns?: number | null
    }
  | { type: 'divider' }
  | { type: 'hidden' }
  | {
      type: 'empty'
      title: string
      subtitle?: string | null
      subtitleKey?: string | null
      icon?: string | null
      actionLabel?: string | null
      action?: UiActionSpec | null
    }

export type UiDerivedOp =
  | { op: 'search'; queryKey: string; fields: string[] }
  | { op: 'filterEq'; field: string; value?: string | null; valueKey?: string | null; ignoreValues?: string[] }
  | { op: 'sort'; field?: string | null; fieldKey?: string | null; desc?: boolean | null; descKey?: string | null; numeric?: boolean }
  | { op: 'count' }
  | { op: 'sum'; field: string }
  | { op: 'findBy'; field: string; valueKey: string }

export interface UiDerived {
  id: string
  source: string
  ops: UiDerivedOp[]
}

export interface UiSheetSpec {
  title: string
  body: UiNode
  submitLabel?: string | null
  submitAction?: UiActionSpec | null
  destructive?: boolean
}

export interface UiPageSpec {
  title: string
  body: UiNode
}

export interface UiPollSpec {
  intervalMs: number
  action: string
}

export interface UiSpec {
  version: number
  initialState: Record<string, unknown>
  derived?: UiDerived[]
  root: UiNode
  sheets?: Record<string, UiSheetSpec>
  pages?: Record<string, UiPageSpec>
  initAction?: string | null
  poll?: UiPollSpec | null
  refreshAction?: string | null
  headerActions?: UiHeaderAction[]
  fab?: UiFabSpec | null
}

export type UiEffect =
  | { type: 'toast'; message: string; tone?: UiTone }
  | { type: 'openSheet'; sheet: string }
  | { type: 'closeSheet' }
  | { type: 'pushPage'; page: string }
  | { type: 'popPage' }
  | { type: 'copy'; text: string }
  | { type: 'trigger'; action: string }
  | { type: 'runJob'; method: string; args?: Record<string, unknown>; title?: string }

export interface UiActionResult {
  patch: Record<string, unknown>
  effects?: UiEffect[]
}

function parseFiniteNumber(v: unknown): number | null {
  if (typeof v === 'number') return Number.isFinite(v) ? v : null
  if (typeof v === 'string') {
    const trimmed = v.trim()
    if (!trimmed) return null
    const n = Number(trimmed)
    return Number.isFinite(n) ? n : null
  }
  return null
}

function compareValues(a: unknown, b: unknown, numeric: boolean): number {
  if (a == null && b == null) return 0
  if (a == null) return -1
  if (b == null) return 1
  if (numeric || (typeof a === 'number' && typeof b === 'number')) {
    const an = parseFiniteNumber(a)
    const bn = parseFiniteNumber(b)
    if (an !== null && bn !== null) return an - bn
  }
  return String(a).toLowerCase().localeCompare(String(b).toLowerCase())
}

/// Evaluates all reactive `UiDerived` nodes against a Svelte 5 `$state` store.
export function evalDerivedMap(
  derivedList: UiDerived[] | undefined,
  store: Record<string, unknown>,
): Record<string, unknown> {
  const out: Record<string, unknown> = {}
  if (!derivedList || derivedList.length === 0) return out

  const byId = new Map<string, UiDerived>()
  for (const d of derivedList) byId.set(d.id, d)

  const visiting = new Set<string>()
  const resolve = (key: string): unknown => {
    if (key in out) return out[key]
    const def = byId.get(key)
    if (!def) return store[key]
    if (visiting.has(key)) return undefined
    visiting.add(key)

    let cur = resolve(def.source)
    for (const op of def.ops ?? []) {
      switch (op.op) {
        case 'search': {
          const q = String(resolve(op.queryKey) ?? '').trim().toLowerCase()
          if (q && Array.isArray(cur)) {
            cur = cur.filter((row) => {
              if (row && typeof row === 'object') {
                const rec = row as Record<string, unknown>
                return op.fields.some((f) => String(rec[f] ?? '').toLowerCase().includes(q))
              }
              return String(row ?? '').toLowerCase().includes(q)
            })
          }
          break
        }
        case 'filterEq': {
          const rawTarget = op.valueKey ? resolve(op.valueKey) : op.value
          const target = rawTarget == null ? '' : String(rawTarget)
          if (target && !(op.ignoreValues ?? []).includes(target) && Array.isArray(cur)) {
            cur = cur.filter((row) => {
              if (!row || typeof row !== 'object') return false
              return String((row as Record<string, unknown>)[op.field] ?? '') === target
            })
          }
          break
        }
        case 'sort': {
          let field = op.field ?? ''
          if (op.fieldKey) {
            const dyn = resolve(op.fieldKey)
            if (dyn != null && String(dyn)) field = String(dyn)
          }
          let desc = Boolean(op.desc)
          if (op.descKey) {
            const dynDesc = resolve(op.descKey)
            if (typeof dynDesc === 'boolean') desc = dynDesc
          }
          if (field && Array.isArray(cur) && cur.length > 1) {
            cur = [...cur].sort((a, b) => {
              const av = a && typeof a === 'object' ? (a as Record<string, unknown>)[field] : a
              const bv = b && typeof b === 'object' ? (b as Record<string, unknown>)[field] : b
              const cmp = compareValues(av, bv, Boolean(op.numeric))
              return desc ? -cmp : cmp
            })
          }
          break
        }
        case 'count':
          cur = Array.isArray(cur) ? cur.length : 0
          break
        case 'sum': {
          let total = 0
          if (Array.isArray(cur)) {
            for (const row of cur) {
              const v = row && typeof row === 'object' ? (row as Record<string, unknown>)[op.field] : row
              const n = parseFiniteNumber(v)
              if (n !== null) total += n
            }
          }
          cur = total
          break
        }
        case 'findBy': {
          const rawTarget = resolve(op.valueKey)
          if (rawTarget == null) {
            cur = undefined
          } else {
            const target = String(rawTarget)
            cur = Array.isArray(cur)
              ? cur.find(
                  (row) =>
                    row &&
                    typeof row === 'object' &&
                    String((row as Record<string, unknown>)[op.field] ?? '') === target,
                )
              : undefined
          }
          break
        }
      }
    }

    visiting.delete(key)
    out[key] = cur
    return cur
  }

  for (const d of derivedList) resolve(d.id)
  return out
}

/// Computes collision-safe keys for Svelte keyed `{#each}` blocks so duplicate
/// plugin `itemKey` values never throw `each_key_duplicate`.
export function computeUniqueRowKeys(rows: unknown[], itemKey: string): string[] {
  const seen = new Map<string, number>()
  return rows.map((raw, idx) => {
    const baseVal =
      raw && typeof raw === 'object' ? (raw as Record<string, unknown>)[itemKey] : undefined
    const base = baseVal == null ? `__idx_${idx}` : `k_${String(baseVal)}`
    const count = seen.get(base) ?? 0
    seen.set(base, count + 1)
    return count === 0 ? base : `${base}#${count}`
  })
}

export function interpolateTemplate(
  template: string,
  store: Record<string, unknown>,
  computed: Record<string, unknown> = {},
  row?: Record<string, unknown>,
): string {
  if (!template.includes('{{')) return template
  return template.replace(/\{\{([a-zA-Z0-9_.-]+)\}\}/g, (_, key: string) => {
    const val =
      row && key in row
        ? row[key]
        : key in computed
          ? computed[key]
          : store[key]
    return val == null ? '' : String(val)
  })
}

export function safeRatio(raw: unknown): number | null {
  const n = parseFiniteNumber(raw)
  if (n === null) return null
  return Math.max(0, Math.min(1, n))
}

export function toneColor(tone: UiTone | null | undefined): string {
  switch (tone) {
    case 'primary':
      return 'var(--color-accent)'
    case 'success':
      return 'var(--color-success)'
    case 'warning':
      return 'var(--color-warning)'
    case 'danger':
      return 'var(--color-danger)'
    case 'info':
      return 'var(--color-info)'
    default:
      return 'var(--text-primary)'
  }
}

export function badgeToneOf(tone: UiTone | null | undefined): 'neutral' | 'accent' | 'success' | 'warning' | 'danger' {
  switch (tone) {
    case 'primary':
    case 'info':
      return 'accent'
    case 'success':
      return 'success'
    case 'warning':
      return 'warning'
    case 'danger':
      return 'danger'
    default:
      return 'neutral'
  }
}
