<script lang="ts">
  /// Shared zero-copy chart & visualization renderer (`sparkline`,
  /// `timeSeriesChart`, `heatGrid`) for reactive (`ReactivePluginView`) plugin UIs.
  /// reactive (`ReactivePluginNode`) native plugin windows. Reuses Monitor's
  /// native `LineChart.svelte` and `/api/v1/apps/metrics*`.
  import { untrack } from 'svelte'
  import LineChart, { type ChartSeries } from '../../components/LineChart.svelte'
  import { LL } from '../../i18n/i18n-svelte'
  import { fmtBytes, fmtBytesPerSec, fmtPercent } from '../../lib/format'
  import { deskApi, type PluginMetricSample, type PluginSeriesPoint } from '../deskApi'
  import { useDesk } from '../deskState.svelte'
  import SegmentedControl from '../lk/SegmentedControl.svelte'
  import { toneColor, type UiHeatCell, type UiNode, type UiTone } from './uiNode'

  type ChartNode = Extract<UiNode, { type: 'sparkline' | 'timeSeriesChart' | 'heatGrid' }>

  interface Props {
    node: ChartNode
    storeValues?: number[]
    storeSeriesValues?: (number[] | undefined)[]
    storeCells?: UiHeatCell[]
    revision?: number
  }

  const {
    node,
    storeValues,
    storeSeriesValues,
    storeCells,
    revision = 0,
  }: Props = $props()

  const MAX_POINTS = 300
  const MAX_CELLS = 256
  const MAX_WINDOW_SECS = 86400 * 30
  const STAGGER_INTERP_MS = 30_000

  const desk = useDesk()
  const PALETTE = [
    'var(--color-accent)',
    'var(--color-info, #38bdf8)',
    'var(--color-ok, #22c55e)',
    'var(--color-warn, #f59e0b)',
    '#a855f7',
    '#ec4899',
  ]

  function safeWindowSecs(raw: number | null | undefined): number {
    if (typeof raw !== 'number' || !Number.isFinite(raw)) return 300
    return Math.min(Math.max(0, Math.trunc(raw)), MAX_WINDOW_SECS)
  }

  function tailFinite(values: number[] | undefined): number[] {
    if (!values || values.length === 0) return []
    const finite = values.filter((v) => Number.isFinite(v) && Math.abs(v) <= 1e15)
    return finite.length > MAX_POINTS ? finite.slice(finite.length - MAX_POINTS) : finite
  }

  function colorFor(tone: UiTone | null | undefined, idx: number): string {
    if (tone) return toneColor(tone) ?? PALETTE[idx % PALETTE.length]
    return PALETTE[idx % PALETTE.length]
  }

  function formatPlain(v: number): string {
    if (!Number.isFinite(v)) return '--'
    return Number.isInteger(v) && Math.abs(v) < 1e15 ? String(v) : v.toFixed(1)
  }

  function formatterFor(unit: string | null | undefined): (v: number) => string {
    switch (unit) {
      case '%':
        return fmtPercent
      case 'B/s':
        return fmtBytesPerSec
      case 'B':
        return fmtBytes
      case 'C':
      case '°C':
        return (v) => `${formatPlain(v)}°C`
      case null:
      case undefined:
      case '':
        return formatPlain
      default:
        return (v) => `${formatPlain(v)} ${unit}`
    }
  }

  const WINDOW_PRESETS = $derived([
    { label: $LL.deskLiveShort(), secs: 300 },
    { label: '1h', secs: 3600 },
    { label: '24h', secs: 86400 },
    { label: '7d', secs: 86400 * 7 },
  ])

  let fetchedSpark = $state<PluginSeriesPoint[]>([])
  let fetchedSeries = $state<PluginSeriesPoint[][]>([])
  let fetchedSamples = $state<PluginMetricSample[]>([])
  let selectedWindowSecs = $state<number | null>(null)
  let lastBindingKey = ''
  let lastServerId = ''

  function effectiveWindowSecs(): number {
    if (node.type === 'timeSeriesChart' && selectedWindowSecs !== null) {
      return selectedWindowSecs
    }
    if (node.type === 'sparkline' || node.type === 'timeSeriesChart') {
      return safeWindowSecs(node.windowSecs)
    }
    return 300
  }

  function hasPluginSeriesBinding(): boolean {
    return (
      node.type === 'timeSeriesChart' &&
      node.series.some((s) => Boolean(s.metricKey?.startsWith('plugin.')))
    )
  }

  function bindingSignature(): string {
    const serverId = desk.entry?.id ?? ''
    if (node.type === 'sparkline') {
      return `${serverId}|spark|${node.metricKey ?? ''}|${JSON.stringify(node.labels ?? [])}|${safeWindowSecs(node.windowSecs)}`
    }
    if (node.type === 'timeSeriesChart') {
      const sKey = node.series
        .map((s) => `${s.metricKey ?? ''}:${JSON.stringify(s.labels ?? [])}`)
        .join(';')
      return `${serverId}|ts|${effectiveWindowSecs()}|${sKey}`
    }
    return `${serverId}|heat|${node.metricPrefix ?? ''}`
  }

  $effect(() => {
    const server = desk.entry
    const serverId = server?.id ?? ''
    if (serverId !== lastServerId) {
      lastServerId = serverId
      selectedWindowSecs = null
    }
    const sig = bindingSignature()
    void revision
    const needsFetch =
      (node.type === 'sparkline' && Boolean(node.metricKey)) ||
      (node.type === 'timeSeriesChart' && node.series.some((s) => Boolean(s.metricKey))) ||
      (node.type === 'heatGrid' && Boolean(node.metricPrefix))

    if (sig !== lastBindingKey || !server || !needsFetch) {
      lastBindingKey = sig
      fetchedSpark = []
      fetchedSeries = []
      fetchedSamples = []
    }
    if (!server || !needsFetch) return

    let active = true
    let controller: AbortController | null = null
    let timer: ReturnType<typeof setTimeout> | null = null

    async function load() {
      const ac = new AbortController()
      controller = ac
      const win = effectiveWindowSecs()
      try {
        if (typeof document !== 'undefined' && document.hidden) return
        if (node.type === 'sparkline' && node.metricKey) {
          const res = await deskApi.appMetricsSeries(
            server!,
            node.metricKey,
            node.labels ?? [],
            safeWindowSecs(node.windowSecs),
            ac.signal,
          )
          if (active && !ac.signal.aborted) {
            fetchedSpark = res.points.slice(-MAX_POINTS)
          }
        } else if (node.type === 'timeSeriesChart') {
          const prev = untrack(() => fetchedSeries)
          const settled = await Promise.allSettled(
            node.series.map((s) =>
              s.metricKey
                ? deskApi
                    .appMetricsSeries(server!, s.metricKey, s.labels ?? [], win, ac.signal)
                    .then((r) => r.points.slice(-MAX_POINTS))
                : Promise.resolve([] as PluginSeriesPoint[]),
            ),
          )
          if (active && !ac.signal.aborted) {
            const anyOk = settled.some((r) => r.status === 'fulfilled')
            if (anyOk) {
              fetchedSeries = settled.map((r, i) =>
                r.status === 'fulfilled' ? r.value : (prev[i] ?? []),
              )
            }
          }
        } else if (node.type === 'heatGrid' && node.metricPrefix) {
          const res = await deskApi.appMetricsLatest(server!, node.metricPrefix, ac.signal)
          if (active && !ac.signal.aborted) {
            fetchedSamples = res.samples.slice(0, MAX_CELLS)
          }
        }
      } catch {
        // Keep last good samples or inline fallback when offline/aborted.
      } finally {
        if (active) {
          const delayMs = node.type === 'timeSeriesChart' && win > 900 ? 30_000 : 5_000
          timer = setTimeout(() => {
            if (active) void load()
          }, delayMs)
        }
      }
    }

    untrack(() => {
      void load()
    })
    return () => {
      active = false
      if (timer !== null) clearTimeout(timer)
      controller?.abort()
    }
  })

  function sparkValues(): number[] {
    if (node.type !== 'sparkline') return []
    if (fetchedSpark.length > 0) return tailFinite(fetchedSpark.map((p) => p.value))
    if (storeValues && storeValues.length > 0) return tailFinite(storeValues)
    return tailFinite(node.values)
  }

  function sparkPath(values: number[], w: number, h: number): string {
    if (values.length === 0) return ''
    if (values.length === 1) {
      const y = h / 2
      return `0,${y.toFixed(1)} ${w.toFixed(1)},${y.toFixed(1)}`
    }
    const maxV = Math.max(...values, 1e-6)
    const minV = Math.min(...values, 0)
    const span = Math.max(maxV - minV, 1e-6)
    const padY = 2
    const innerH = Math.max(h - padY * 2, 2)
    return values
      .map((v, i) => {
        const px = (i / (values.length - 1)) * w
        const py = padY + innerH - ((v - minV) / span) * innerH
        return `${px.toFixed(1)},${py.toFixed(1)}`
      })
      .join(' ')
  }

  /// Aligns one series' timestamped points onto a shared sorted timestamp axis,
  /// linearly interpolating interior gaps up to `STAGGER_INTERP_MS` so staggered
  /// multi-series charts stay continuous instead of breaking into 1-point dots.
  function alignSeriesToAxis(pts: PluginSeriesPoint[], axis: number[]): (number | null)[] {
    if (pts.length === 0) return axis.map(() => null)
    const sorted = pts
      .filter((p) => Number.isFinite(p.value))
      .slice()
      .sort((a, b) => a.tsMs - b.tsMs)
    if (sorted.length === 0) return axis.map(() => null)
    let j = 0
    return axis.map((ts) => {
      while (j + 1 < sorted.length && sorted[j + 1].tsMs <= ts) j++
      const cur = sorted[j]
      if (cur.tsMs === ts) return cur.value
      if (cur.tsMs > ts) return null
      const next = sorted[j + 1]
      if (!next) return null
      const dt = next.tsMs - cur.tsMs
      const maxGap = Math.max(STAGGER_INTERP_MS, (effectiveWindowSecs() * 1000 / MAX_POINTS) * 2.5)
      if (dt <= 0 || dt > maxGap) return null
      const frac = (ts - cur.tsMs) / dt
      return cur.value + (next.value - cur.value) * frac
    })
  }

  function buildLineChartData(): { labels: string[]; series: ChartSeries[] } {
    if (node.type !== 'timeSeriesChart') return { labels: [], series: [] }
    const rawTs: number[] = []
    for (const pts of fetchedSeries) {
      for (const p of pts) rawTs.push(p.tsMs)
    }
    if (rawTs.length > 0) {
      rawTs.sort((a, b) => a - b)
      const sorted = rawTs.filter((ts, i) => i === 0 || ts !== rawTs[i - 1])
      const labels = sorted.map((ms) => new Date(ms).toISOString())
      const series: ChartSeries[] = node.series.map((s, idx) => {
        const pts = fetchedSeries[idx] ?? []
        if (pts.length > 0) {
          return {
            label: s.label,
            color: colorFor(s.tone, idx),
            values: alignSeriesToAxis(pts, sorted),
          }
        }
        // Right-align fallback/store series onto the shared axis so mixed charts
        // never silently drop non-MetricStore series.
        const sv = storeSeriesValues?.[idx]
        const src = tailFinite(sv && sv.length > 0 ? sv : s.values)
        const pad = sorted.length - src.length
        const values: (number | null)[] =
          src.length === 0
            ? sorted.map(() => null)
            : pad >= 0
              ? [...Array<null>(pad).fill(null), ...src]
              : src.slice(src.length - sorted.length)
        return {
          label: s.label,
          color: colorFor(s.tone, idx),
          values,
        }
      })
      return { labels, series }
    }

    const rawLists = node.series.map((s, idx) => {
      const sv = storeSeriesValues?.[idx]
      return tailFinite(sv && sv.length > 0 ? sv : s.values)
    })
    const maxLen = Math.max(0, ...rawLists.map((a) => a.length))
    if (maxLen === 0) return { labels: [], series: [] }
    const now = Date.now()
    const labels = Array.from({ length: maxLen }, (_, i) =>
      new Date(now - (maxLen - 1 - i) * 5000).toISOString(),
    )
    const series: ChartSeries[] = node.series.map((s, idx) => {
      const vals = rawLists[idx]
      const pad = maxLen - vals.length
      return {
        label: s.label,
        color: colorFor(s.tone, idx),
        values: [...Array<null>(pad).fill(null), ...vals],
      }
    })
    return { labels, series }
  }

  function heatCells(): UiHeatCell[] {
    if (node.type !== 'heatGrid') return []
    if (fetchedSamples.length > 0) {
      const maxVal =
        typeof node.maxValue === 'number' && Number.isFinite(node.maxValue) && node.maxValue > 0
          ? node.maxValue
          : 100
      return fetchedSamples.slice(0, MAX_CELLS).map((s) => {
        const label = s.labels?.[0]?.[1] ?? s.key.split('.').pop() ?? s.key
        const mv = s.value
        if (mv.kind === 'ratio' && typeof mv.value === 'number' && Number.isFinite(mv.value)) {
          const clamped = Math.min(Math.max(mv.value, 0), 1)
          return { label, value: clamped, display: fmtPercent(clamped * 100) }
        }
        if (mv.kind === 'gauge' && typeof mv.value === 'number' && Number.isFinite(mv.value)) {
          const norm = Math.min(Math.max(mv.value / maxVal, 0), 1)
          const disp =
            s.unit === '%'
              ? fmtPercent(mv.value)
              : s.unit === 'C' || s.unit === '°C'
                ? `${formatPlain(mv.value)}°C`
                : `${formatPlain(mv.value)}${s.unit ? ` ${s.unit}` : ''}`
          return { label, value: norm, display: disp }
        }
        if (mv.kind === 'counter' && typeof mv.value === 'number' && Number.isFinite(mv.value)) {
          const norm = Math.min(Math.max(mv.value / maxVal, 0), 1)
          return { label, value: norm, display: String(mv.value) }
        }
        if (mv.kind === 'state') {
          const ok = mv.value === 'ok'
          return { label, value: ok ? 0.25 : 0.95, display: String(mv.value), tone: ok ? 'success' : 'danger' }
        }
        return { label, value: 0.2, display: String(mv.value) }
      })
    }
    if (storeCells && storeCells.length > 0) return storeCells.slice(0, MAX_CELLS)
    return (node.cells ?? []).slice(0, MAX_CELLS)
  }

  function heatAccent(cell: UiHeatCell): string {
    if (cell.tone) return toneColor(cell.tone) ?? 'var(--color-accent)'
    if (cell.value >= 0.85) return 'var(--color-danger, #ef4444)'
    if (cell.value >= 0.65) return 'var(--color-warn, #f59e0b)'
    return 'var(--color-accent)'
  }
</script>

{#if node.type === 'sparkline'}
  {@const vals = sparkValues()}
  {@const h = Math.min(Math.max(node.height ?? 28, 12), 120)}
  {@const stroke = colorFor(node.tone, 0)}
  <div class="pc-spark-row">
    {#if node.label}
      <span class="pc-spark-label" title={node.label}>{node.label}</span>
    {/if}
    <div class="pc-spark-box" style:height="{h}px">
      {#if vals.length > 0}
        <svg viewBox="0 0 160 {h}" preserveAspectRatio="none" class="pc-spark-svg">
          <polyline
            fill="none"
            stroke={stroke}
            stroke-width="1.8"
            stroke-linecap="round"
            stroke-linejoin="round"
            vector-effect="non-scaling-stroke"
            points={sparkPath(vals, 160, h)}
          />
        </svg>
      {:else}
        <span class="pc-empty">--</span>
      {/if}
    </div>
    {#if node.label && vals.length > 0}
      {@const last = vals[vals.length - 1]}
      <span class="pc-spark-val" style:color={stroke}>{formatPlain(last)}</span>
    {/if}
  </div>
{:else if node.type === 'timeSeriesChart'}
  {@const data = buildLineChartData()}
  {@const yMax =
    typeof node.yMax === 'number' && Number.isFinite(node.yMax) && node.yMax > 0
      ? node.yMax
      : undefined}
  {@const showRange = hasPluginSeriesBinding()}
  {@const activeWin = effectiveWindowSecs()}
  {#if showRange}
    <div class="pc-range-bar">
      <SegmentedControl
        size="sm"
        label={$LL.history()}
        options={WINDOW_PRESETS.map((p) => ({ value: String(p.secs), label: p.label }))}
        value={String(activeWin)}
        onchange={(value) => (selectedWindowSecs = Number(value))}
      />
    </div>
  {/if}
  {#if data.labels.length > 0}
    <LineChart
      title={node.title ?? undefined}
      labels={data.labels}
      series={data.series}
      {yMax}
      format={formatterFor(node.unit)}
    />
  {:else}
    <div class="pc-chart-empty" style:height="{Math.min(Math.max(node.height ?? 160, 80), 360)}px">
      {#if node.title}<span class="pc-heat-title">{node.title}</span>{/if}
      <span class="pc-empty">--</span>
    </div>
  {/if}
{:else if node.type === 'heatGrid'}
  {@const cells = heatCells()}
  {@const cols = Math.min(Math.max(node.columns ?? 4, 1), 8)}
  <div class="pc-heat-wrap">
    {#if node.title}
      <div class="pc-heat-title">{node.title}</div>
    {/if}
    {#if cells.length > 0}
      <div class="pc-heat-grid" style:grid-template-columns="repeat({cols}, minmax(0, 1fr))">
        {#each cells as cell, idx (`${cell.label}:${idx}`)}
          {@const accent = heatAccent(cell)}
          <div class="pc-heat-tile" style:--pc-accent={accent}>
            <span class="pc-heat-label">{cell.label}</span>
            <span class="pc-heat-val">{cell.display ?? fmtPercent(cell.value * 100)}</span>
          </div>
        {/each}
      </div>
    {:else}
      <div class="pc-empty">--</div>
    {/if}
  </div>
{/if}

<style>
  .pc-range-bar {
    display: flex;
    justify-content: flex-end;
    margin-bottom: 4px;
  }

  .pc-spark-row {
    display: flex;
    align-items: center;
    gap: 10px;
    min-width: 0;
  }
  .pc-spark-label {
    font-size: 12px;
    color: var(--text-secondary);
    white-space: nowrap;
    max-width: 120px;
    overflow: hidden;
    text-overflow: ellipsis;
    flex-shrink: 0;
  }
  .pc-spark-box {
    flex: 1;
    min-width: 48px;
    display: flex;
    align-items: center;
  }
  .pc-spark-svg {
    width: 100%;
    height: 100%;
    display: block;
  }
  .pc-spark-val {
    font-size: 12.5px;
    font-weight: 600;
    font-variant-numeric: tabular-nums;
    white-space: nowrap;
  }
  .pc-chart-empty {
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 4px;
    border: 1px solid var(--border-hairline);
    border-radius: 10px;
  }
  .pc-empty {
    font-size: 12px;
    color: var(--text-secondary);
  }
  .pc-heat-wrap {
    display: flex;
    flex-direction: column;
    gap: 6px;
  }
  .pc-heat-title {
    font-size: 13px;
    font-weight: 600;
    color: var(--text-primary);
  }
  .pc-heat-grid {
    display: grid;
    gap: 6px;
  }
  .pc-heat-tile {
    display: flex;
    flex-direction: column;
    gap: 2px;
    padding: 6px 8px;
    border-radius: 8px;
    background: color-mix(in srgb, var(--pc-accent) 16%, transparent);
    border: 1px solid color-mix(in srgb, var(--pc-accent) 35%, transparent);
    min-width: 0;
  }
  .pc-heat-label {
    font-size: 11px;
    color: var(--text-secondary);
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
  .pc-heat-val {
    font-size: 12.5px;
    font-weight: 700;
    color: var(--pc-accent);
    font-variant-numeric: tabular-nums;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
</style>
