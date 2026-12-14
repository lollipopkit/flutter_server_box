<script lang="ts">
  /// Native Svelte 5 renderer for declarative plugin UI trees (`sbm_app_runtime::ui::UiNode`),
  /// built directly on `desk/lk` components with zero iframe boundary.

  import Badge from '../lk/Badge.svelte'
  import Button from '../lk/Button.svelte'
  import Card from '../lk/Card.svelte'
  import Group from '../lk/Group.svelte'
  import Icon from '../lk/Icon.svelte'
  import Input from '../lk/Input.svelte'
  import Row from '../lk/Row.svelte'
  import SegmentedControl from '../lk/SegmentedControl.svelte'
  import Select from '../lk/Select.svelte'
  import StatTile from '../lk/StatTile.svelte'
  import Switch from '../lk/Switch.svelte'
  import PluginChartNode from './PluginChartNode.svelte'
  import PluginUiView from './PluginUiView.svelte'
  import { badgeToneOf, toneColor, type UiNode, type UiOption } from './uiNode'

  interface Props {
    node: UiNode
    values: Record<string, string>
    busy?: boolean
    revision?: number
    onaction?: (actionId: string, extra?: Record<string, unknown>) => void
    oninput?: (id: string, value: string) => void
  }

  const { node, values, busy = false, revision = 0, onaction, oninput }: Props = $props()

  function fire(id: string, extra?: Record<string, unknown>) {
    if (busy) return
    onaction?.(id, extra)
  }

  function uniqueOptions(options: UiOption[]): UiOption[] {
    const seen = new Set<string>()
    const out: UiOption[] = []
    for (const opt of options) {
      if (seen.has(opt.value)) continue
      seen.add(opt.value)
      out.push(opt)
    }
    return out
  }

  function clampSpacing(v: number | null | undefined, fallback: number): number {
    if (typeof v !== 'number' || !Number.isFinite(v)) return fallback
    return Math.min(Math.max(v, 0), 64)
  }

  function clampGridCols(v: number): number {
    const n = Number.isFinite(v) ? Math.trunc(v) : 1
    return Math.min(Math.max(n, 1), 6)
  }

  function selectOptionsWithValue(options: UiOption[], value: string): UiOption[] {
    const unique = uniqueOptions(options)
    if (unique.length === 0 || unique.some((o) => o.value === value)) return unique
    return [{ value, label: value }, ...unique]
  }
</script>

{#if node.type === 'column'}
  <div class="pui-col" style:gap="{clampSpacing(node.spacing, 10)}px">
    {#each node.children ?? [] as child}
      <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
    {/each}
  </div>
{:else if node.type === 'row'}
  <div
    class="pui-row"
    style:gap="{clampSpacing(node.spacing, 8)}px"
    style:justify-content={node.justify === 'between' ? 'space-between' : node.justify === 'end' ? 'flex-end' : 'flex-start'}
  >
    {#each node.children ?? [] as child}
      <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
    {/each}
  </div>
{:else if node.type === 'grid'}
  {@const cols = clampGridCols(node.columns)}
  <div class="pui-grid-wrap">
    <div
      class="pui-grid"
      style:--pui-cols={cols}
      style:gap="{clampSpacing(node.spacing, 8)}px"
    >
      {#each node.children ?? [] as child}
        <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
      {/each}
    </div>
  </div>
{:else if node.type === 'card'}
  <Card title={node.title ?? undefined}>
    {#if node.subtitle}
      <p class="pui-sub">{node.subtitle}</p>
    {/if}
    <div class="pui-col" style:gap="8px">
      {#each node.children ?? [] as child}
        <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
      {/each}
    </div>
  </Card>
{:else if node.type === 'settingsGroup'}
  <Group title={node.title ?? undefined}>
    {#each node.children ?? [] as child}
      <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
    {/each}
  </Group>
{:else if node.type === 'listTile'}
  <Row
    label={node.title}
    sub={node.subtitle ?? undefined}
    value={node.trailingText ?? undefined}
    onclick={node.actionId && !busy ? () => fire(node.actionId!) : undefined}
  >
    {#snippet leading()}
      {#if node.leadingIcon}
        <Icon name={node.leadingIcon} size={18} />
      {/if}
    {/snippet}
  </Row>
{:else if node.type === 'kvRow'}
  <Row label={node.label} value={node.value} mono={node.monospace ?? false} />
{:else if node.type === 'stat'}
  <StatTile
    label={node.label}
    value={node.value ?? ''}
    sub={node.delta ?? undefined}
    color={toneColor(node.tone)}
  />
{:else if node.type === 'badge'}
  <Badge tone={badgeToneOf(node.tone)}>
    <span class="pui-badge-inner">
      {#if node.icon}<Icon name={node.icon} size={13} />{/if}
      <span>{node.text}</span>
    </span>
  </Badge>
{:else if node.type === 'text'}
  <p
    class="pui-text"
    class:pui-text--title={node.style === 'title'}
    class:pui-text--headline={node.style === 'headline'}
    class:pui-text--caption={node.style === 'caption'}
    class:lk-mono={node.monospace}
    style:color={node.tone ? toneColor(node.tone) : undefined}
  >
    {node.text}
  </p>
{:else if node.type === 'markdown'}
  <pre class="pui-md">{node.data}</pre>
{:else if node.type === 'logView'}
  <pre class="pui-log lk-mono">{(node.lines ?? []).join('\n')}</pre>
{:else if node.type === 'progress'}
  <div class="pui-progress">
    {#if node.label}
      <span class="pui-sub">{node.label}</span>
    {/if}
    <div class="pui-progress__track">
      <div
        class="pui-progress__bar"
        class:pui-progress__bar--indet={node.value == null}
        style:width={node.value == null ? '35%' : `${Math.max(0, Math.min(100, node.value * 100))}%`}
      ></div>
    </div>
  </div>
{:else if node.type === 'button'}
  <Button
    variant={node.destructive ? 'destructive' : node.primary ? 'primary' : 'secondary'}
    icon={node.icon ?? undefined}
    disabled={busy || (node.disabled ?? false)}
    onclick={() => fire(node.id)}
  >
    {node.label}
  </Button>
{:else if node.type === 'input'}
  <Input
    label={node.label ?? undefined}
    placeholder={node.placeholder ?? undefined}
    type={node.obscure ? 'password' : 'text'}
    disabled={busy}
    value={values[node.id] ?? node.value ?? ''}
    oninput={(e) => oninput?.(node.id, (e.currentTarget as HTMLInputElement).value)}
    onkeydown={(e) => {
      if (e.key === 'Enter' && !e.isComposing) fire(node.id, { value: values[node.id] ?? '' })
    }}
  />
{:else if node.type === 'switch'}
  <Row label={node.label} sub={node.subtitle ?? undefined}>
    {#key `${node.id}:${node.value}:${revision}`}
      <Switch
        checked={node.value}
        label={node.label}
        disabled={busy}
        onchange={(checked) => fire(node.id, { value: checked })}
      />
    {/key}
  </Row>
{:else if node.type === 'table'}
  {#if node.columns.length > 0}
    <div class="pui-table-wrap">
      <table class="pui-table">
        <thead>
          <tr>
            {#each node.columns as col}
              <th>{col}</th>
            {/each}
          </tr>
        </thead>
        <tbody>
          {#each node.rows ?? [] as row}
            <tr>
              {#each node.columns as _, i}
                <td>{row[i] ?? ''}</td>
              {/each}
            </tr>
          {/each}
        </tbody>
      </table>
    </div>
  {/if}
{:else if node.type === 'tabs'}
  {@const opts = uniqueOptions(node.options)}
  {#if opts.length > 0}
    {@const sel = node.selected ?? ''}
    {@const effectiveSelected = opts.some((o) => o.value === sel) ? sel : opts[0].value}
    <SegmentedControl
      options={opts}
      value={effectiveSelected}
      disabled={busy}
      onchange={(value) => {
        if (value !== effectiveSelected) fire(node.id, { value })
      }}
    />
  {/if}
{:else if node.type === 'select'}
  {@const curVal = node.value ?? ''}
  {@const opts = selectOptionsWithValue(node.options, curVal)}
  {#if opts.length > 0}
    {#key `${node.id}:${curVal}:${revision}`}
      <Select
        label={node.label ?? undefined}
        options={opts}
        value={curVal}
        disabled={busy}
        onchange={(e) => {
          const next = (e.currentTarget as HTMLSelectElement).value
          if (next !== curVal) fire(node.id, { value: next })
        }}
      />
    {/key}
  {/if}
{:else if node.type === 'chipGroup'}
  {@const opts = uniqueOptions(node.options)}
  {@const validValues = new Set(opts.map((o) => o.value))}
  {@const filtered = (node.selected ?? []).filter((v) => validValues.has(v))}
  {@const selectedSet = new Set(node.multi ? filtered : filtered.slice(0, 1))}
  {#if opts.length > 0}
    <div class="pui-chips">
      {#each opts as opt (opt.value)}
        {@const on = selectedSet.has(opt.value)}
        <button
          type="button"
          class="pui-chip"
          class:pui-chip--on={on}
          aria-pressed={on}
          disabled={busy}
          onclick={() => {
            if (node.multi) {
              const next = opts
                .filter((o) => (o.value === opt.value ? !on : selectedSet.has(o.value)))
                .map((o) => o.value)
              fire(node.id, { selected: next })
            } else if (!on) {
              fire(node.id, { value: opt.value })
            }
          }}
        >
          {opt.label}
        </button>
      {/each}
    </div>
  {/if}
{:else if node.type === 'sectionHeader'}
  <div class="pui-sec-hdr">
    <span class="pui-sec-label">{node.label.toUpperCase()}</span>
    <span class="pui-sec-line"></span>
  </div>
{:else if node.type === 'banner'}
  <Card>
    <div class="pui-banner">
      {#if node.icon}<Icon name={node.icon} size={18} />{/if}
      <div class="pui-banner-main">
        <span class="pui-sub">{node.label}</span>
        {#if node.title}
          <span class:lk-mono={node.monospace} class="pui-banner-title">{node.title}</span>
        {/if}
      </div>
      {#if node.trailing}
        <span class="pui-banner-trailing" style:color={toneColor(node.tone ?? 'primary')}>
          {node.trailing}
        </span>
      {/if}
    </div>
  </Card>
{:else if node.type === 'expand'}
  <Card>
    <details class="pui-expand">
      <summary class="pui-expand-summary">
        {#if node.icon}<Icon name={node.icon} size={16} />{/if}
        <div class="pui-expand-titles">
          <span class="pui-text">{node.title}</span>
          {#if node.subtitle}<span class="pui-sub">{node.subtitle}</span>{/if}
        </div>
      </summary>
      <div class="pui-expand-body">
        {#each node.children ?? [] as child}
          <PluginUiView node={child} {values} {busy} {revision} {onaction} {oninput} />
        {/each}
      </div>
    </details>
  </Card>
{:else if node.type === 'sparkline' || node.type === 'timeSeriesChart' || node.type === 'heatGrid'}
  <PluginChartNode {node} {revision} />
{:else if node.type === 'divider'}
  <hr class="pui-divider" />
{:else if node.type === 'hidden'}
  <!-- intentionally empty -->
{:else if node.type === 'empty'}
  <div class="pui-empty">
    <Icon name={node.icon ?? 'extension'} size={32} />
    <span class="pui-sub">{node.title}</span>
  </div>
{/if}

<style>
  .pui-col {
    display: flex;
    flex-direction: column;
    min-width: 0;
  }

  .pui-row {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
  }
  .pui-badge-inner { display: inline-flex; align-items: center; gap: 5px; }
  .pui-sec-hdr { display: flex; align-items: center; gap: 9px; padding: 8px 4px 2px; }
  .pui-sec-label { font-size: 11px; font-weight: 700; letter-spacing: 0.08em; color: var(--text-secondary); white-space: nowrap; }
  .pui-sec-line { flex: 1; height: 1px; background: var(--border-subtle, rgba(255, 255, 255, 0.08)); }
  .pui-banner { display: flex; align-items: center; gap: 10px; }
  .pui-banner-main { display: flex; flex-direction: column; flex: 1; min-width: 0; gap: 2px; }
  .pui-banner-title { font-size: 13px; color: var(--text-primary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .pui-banner-trailing { font-size: 13px; font-weight: 500; font-variant-numeric: tabular-nums; white-space: nowrap; }
  .pui-expand-summary { display: flex; align-items: center; gap: 10px; cursor: pointer; list-style: none; }
  .pui-expand-titles { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
  .pui-expand-body { padding-top: 10px; }

  .pui-grid-wrap {
    container-type: inline-size;
    min-width: 0;
  }

  .pui-grid {
    display: grid;
    grid-template-columns: repeat(var(--pui-cols, 1), minmax(0, 1fr));
    min-width: 0;
  }

  @container (max-width: 360px) {
    .pui-grid {
      grid-template-columns: repeat(min(var(--pui-cols, 1), 2), minmax(0, 1fr));
    }
  }

  .pui-chips {
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
  }

  .pui-chip {
    appearance: none;
    border: 1px solid var(--border-hairline);
    background: var(--surface-control);
    color: var(--text-primary);
    border-radius: 999px;
    padding: 4px 10px;
    font-size: 12px;
    cursor: pointer;
    transition: background 120ms ease, border-color 120ms ease;
  }

  .pui-chip:hover:not(:disabled) {
    background: var(--fill-hover);
  }

  .pui-chip--on {
    border-color: var(--color-accent);
    color: var(--color-accent);
    background: color-mix(in srgb, var(--color-accent) 12%, transparent);
  }

  .pui-chip:disabled {
    opacity: 0.55;
    cursor: default;
  }

  .pui-sub {
    margin: 0;
    font-size: 12px;
    color: var(--text-secondary);
  }

  .pui-text {
    margin: 0;
    font-size: 13px;
    line-height: 1.5;
    white-space: pre-wrap;
    word-break: break-word;
  }

  .pui-text--title {
    font-size: 15px;
    font-weight: 600;
  }

  .pui-text--headline {
    font-size: 18px;
    font-weight: 650;
  }

  .pui-text--caption {
    font-size: 12px;
    color: var(--text-secondary);
  }

  .pui-md {
    margin: 0;
    font-family: inherit;
    font-size: 13px;
    line-height: 1.55;
    white-space: pre-wrap;
    word-break: break-word;
  }

  .pui-log {
    margin: 0;
    padding: 10px 12px;
    border-radius: var(--radius-md);
    background: var(--surface-control);
    font-size: 12px;
    line-height: 1.45;
    overflow-x: auto;
    white-space: pre-wrap;
    word-break: break-all;
  }

  .pui-progress {
    display: flex;
    flex-direction: column;
    gap: 4px;
  }

  .pui-progress__track {
    height: 6px;
    border-radius: 999px;
    background: var(--fill-hover);
    overflow: hidden;
  }

  .pui-progress__bar {
    height: 100%;
    background: var(--color-accent);
    border-radius: 999px;
    transition: width 160ms ease;
  }

  .pui-progress__bar--indet {
    opacity: 0.7;
  }

  .pui-empty {
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 8px;
    padding: 36px 16px;
    color: var(--text-secondary);
  }

  .pui-table-wrap {
    width: 100%;
    overflow-x: auto;
  }

  .pui-table {
    width: 100%;
    border-collapse: collapse;
    font-size: 13px;
  }

  .pui-table th,
  .pui-table td {
    text-align: left;
    padding: 7px 10px;
    border-bottom: 1px solid var(--border-hairline);
    vertical-align: middle;
  }

  .pui-table th {
    font-size: 11px;
    font-weight: 500;
    color: var(--text-tertiary);
    white-space: nowrap;
  }

  .pui-table tbody tr:hover {
    background: var(--fill-hover);
  }

  .pui-table tbody tr:last-child td {
    border-bottom: 0;
  }

  .pui-divider {
    border: 0;
    border-top: var(--lk-divider-thickness, 1px) solid var(--lk-divider-color, var(--border-hairline));
    margin: 4px 0;
  }
</style>
