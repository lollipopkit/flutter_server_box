<script lang="ts">
  /// Fine-grained Svelte 5 reactive renderer for a single `UiNode` bound to a
  /// host `$state` store + `$derived` computed map, built on `desk/lk`.
  import { LL } from '../../i18n/i18n-svelte'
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
  import ReactivePluginNode from './ReactivePluginNode.svelte'
  import {
    badgeToneOf,
    computeUniqueRowKeys,
    safeRatio,
    toneColor,
    type UiActionSpec,
    type UiDataColumn,
    type UiHeatCell,
    type UiNode,
    type UiOption,
  } from './uiNode'

  interface Props {
    node: UiNode
    store: Record<string, unknown>
    computed: Record<string, unknown>
    userBusy?: boolean
    onset: (key: string, value: unknown) => void
    ondispatch: (action: UiActionSpec, row?: Record<string, unknown>) => void | Promise<void>
  }

  let { node, store, computed, userBusy = false, onset, ondispatch }: Props = $props()
  let switchRev = $state<Record<string, number>>({})

  function readVal(key: string | null | undefined): unknown {
    if (!key) return undefined
    return key in computed ? computed[key] : store[key]
  }

  function isTruthy(v: unknown): boolean {
    if (v == null) return false
    if (typeof v === 'boolean') return v
    if (typeof v === 'number') return v !== 0 && Number.isFinite(v)
    if (typeof v === 'string') return v.length > 0
    if (Array.isArray(v)) return v.length > 0
    if (typeof v === 'object') return Object.keys(v as Record<string, unknown>).length > 0
    return true
  }

  function asRecord(v: unknown): Record<string, unknown> {
    return v && typeof v === 'object' ? (v as Record<string, unknown>) : { value: v }
  }

  function resolveOptionValue(
    options: UiOption[],
    bound: unknown,
    fallback: string | undefined,
  ): string {
    if (options.length === 0) return ''
    const boundStr = bound == null ? '' : String(bound)
    if (options.some((o) => o.value === boundStr)) return boundStr
    const fbStr = fallback ?? ''
    if (options.some((o) => o.value === fbStr)) return fbStr
    return options[0].value
  }

  function readNumericList(key: string | null | undefined): number[] | undefined {
    const raw = readVal(key)
    if (!Array.isArray(raw)) return undefined
    const finite = raw.filter((v): v is number => typeof v === 'number' && Number.isFinite(v))
    return finite.length > 300 ? finite.slice(finite.length - 300) : finite
  }

  function readHeatCells(key: string | null | undefined): UiHeatCell[] | undefined {
    const raw = readVal(key)
    if (!Array.isArray(raw)) return undefined
    return raw
      .filter((item): item is Record<string, unknown> => Boolean(item && typeof item === 'object'))
      .slice(0, 256)
      .map((item) => {
        const num = typeof item.value === 'number' ? item.value : Number(item.value)
        return {
          label: String(item.label ?? ''),
          value: Number.isFinite(num) ? Math.min(Math.max(num, 0), 1) : 0,
          display: item.display == null ? null : String(item.display),
          tone: (item.tone as UiHeatCell['tone']) ?? null,
        }
      })
  }

  function toggleSort(tbl: Extract<UiNode, { type: 'dataTable' }>, col: UiDataColumn) {
    if (!col.sortable || !tbl.sortKeyBind) return
    const curKey = String(readVal(tbl.sortKeyBind) ?? '')
    if (curKey === col.key && tbl.sortDescBind) {
      onset(tbl.sortDescBind, !readVal(tbl.sortDescBind))
    } else {
      onset(tbl.sortKeyBind, col.key)
      if (tbl.sortDescBind) onset(tbl.sortDescBind, Boolean(col.numeric))
    }
  }
</script>

{#if node.type === 'column'}
  <div class="r-col" style:gap="{node.spacing ?? 10}px">
    {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
      <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
    {/each}
  </div>
{:else if node.type === 'row'}
  <div
    class="r-row"
    style:gap="{node.spacing ?? 8}px"
    style:justify-content={node.justify === 'between' ? 'space-between' : node.justify === 'end' ? 'flex-end' : 'flex-start'}
  >
    {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
      <div class:r-grow={child.type === 'stat' || child.type === 'input' || child.type === 'searchBar' || child.type === 'select' || child.type === 'progress' || child.type === 'sparkline'}>
        <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
      </div>
    {/each}
  </div>
{:else if node.type === 'grid'}
  <div
    class="r-grid"
    style:grid-template-columns="repeat({Math.max(1, Math.min(6, node.columns || 2))}, minmax(0, 1fr))"
    style:gap="{node.spacing ?? 8}px"
  >
    {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
      <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
    {/each}
  </div>
{:else if node.type === 'card'}
  <Card>
    <div class="r-col" style:gap="8px">
      {#if node.title}<h3 class="r-card-title">{node.title}</h3>{/if}
      {#if node.subtitle}<p class="r-muted">{node.subtitle}</p>{/if}
      {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
        <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
      {/each}
    </div>
  </Card>
{:else if node.type === 'settingsGroup'}
  <Group title={node.title ?? undefined}>
    {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
      <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
    {/each}
  </Group>
{:else if node.type === 'listTile'}
  {@const tapAction = node.action ?? (node.actionId ? { kind: 'remote' as const, action: node.actionId } : null)}
  <Row
    label={node.title}
    sub={node.subtitle ?? undefined}
    value={node.trailingText ?? undefined}
    onclick={tapAction ? () => ondispatch(tapAction) : undefined}
  >
    {#snippet leading()}
      {#if node.leadingIcon}<Icon name={node.leadingIcon} size={16} />{/if}
    {/snippet}
  </Row>
{:else if node.type === 'kvRow'}
  {@const val = node.valueKey ? String(readVal(node.valueKey) ?? node.value ?? '') : (node.value ?? '')}
  <Row label={node.label} value={val} mono={node.monospace ?? false} />
{:else if node.type === 'stat'}
  {@const val = node.valueKey ? String(readVal(node.valueKey) ?? node.value ?? '') : (node.value ?? '')}
  {@const delta = node.deltaKey ? String(readVal(node.deltaKey) ?? node.delta ?? '') : (node.delta ?? '')}
  <StatTile
    label={node.label}
    value={val}
    sub={delta || undefined}
    color={toneColor(node.tone)}
  />
{:else if node.type === 'badge'}
  {@const text = node.textKey ? String(readVal(node.textKey) ?? node.text ?? '') : (node.text ?? '')}
  <Badge tone={badgeToneOf(node.tone)}>
    <span class="r-badge-inner">
      {#if node.icon}<Icon name={node.icon} size={13} />{/if}
      <span>{text}</span>
    </span>
  </Badge>
{:else if node.type === 'text'}
  {@const text = node.textKey ? String(readVal(node.textKey) ?? node.text ?? '') : (node.text ?? '')}
  <p
    class="r-text"
    class:r-mono={node.monospace}
    class:r-title={node.style === 'title' || node.style === 'headline'}
    class:r-caption={node.style === 'caption'}
    style:color={node.tone ? toneColor(node.tone) : undefined}
  >{text}</p>
{:else if node.type === 'markdown'}
  <pre class="r-md">{node.data}</pre>
{:else if node.type === 'logView'}
  {@const linesVal = node.linesKey ? readVal(node.linesKey) : node.lines}
  {@const lines = Array.isArray(linesVal) ? linesVal.map((x) => String(x ?? '')) : (node.lines ?? [])}
  <pre class="r-log">{lines.join('\n')}</pre>
{:else if node.type === 'progress'}
  {@const rawVal = node.valueKey ? readVal(node.valueKey) : node.value}
  {@const ratio = safeRatio(rawVal)}
  <div class="r-col" style:gap="4px">
    {#if node.label}<span class="r-muted">{node.label}</span>{/if}
    <div class="r-prog-track">
      <div
        class="r-prog-bar"
        class:r-prog-indet={ratio === null}
        style:width={ratio === null ? '35%' : `${ratio * 100}%`}
      ></div>
    </div>
  </div>
{:else if node.type === 'button'}
  {@const btnAction = node.action ?? { kind: 'remote' as const, action: node.id }}
  {@const isRemote = btnAction.kind === 'remote'}
  {@const isDisabled = Boolean(node.disabled) || (node.disabledKey ? isTruthy(readVal(node.disabledKey)) : false)}
  <Button
    variant={node.destructive ? 'destructive' : node.primary ? 'primary' : 'secondary'}
    icon={node.icon ?? undefined}
    disabled={isDisabled || (isRemote && userBusy)}
    onclick={() => ondispatch(btnAction)}
  >{node.label}</Button>
{:else if node.type === 'input'}
  {@const key = node.bind ?? node.id}
  <Input
    label={node.label ?? undefined}
    type={node.obscure ? 'password' : 'text'}
    value={String(readVal(key) ?? node.value ?? '')}
    placeholder={node.placeholder ?? undefined}
    oninput={(e) => onset(key, (e.currentTarget as HTMLInputElement).value)}
  />
{:else if node.type === 'searchBar'}
  <Input
    type="search"
    value={String(readVal(node.bind) ?? '')}
    placeholder={node.placeholder ?? 'Search...'}
    oninput={(e) => onset(node.bind, (e.currentTarget as HTMLInputElement).value)}
  />
{:else if node.type === 'sort'}
  {#if node.options.length > 0}
    {@const key = node.bind ?? node.id}
    {@const current = resolveOptionValue(node.options, readVal(key), node.value ?? undefined)}
    {@const descKey = node.descBind}
    {@const rawDesc = descKey ? readVal(descKey) : undefined}
    {@const desc = typeof rawDesc === 'boolean' ? rawDesc : Boolean(node.descending)}
    <div class="r-sort">
      <Select
        aria-label={$LL.deskUiSort()}
        value={current}
        options={node.options.map((o) => ({ value: o.value, label: o.label }))}
        onchange={(e) => {
          const next = (e.currentTarget as HTMLSelectElement).value
          const opt = node.options.find((o) => o.value === next)
          onset(key, next)
          if (descKey) onset(descKey, opt?.defaultDesc ?? desc)
          if (node.action) ondispatch(node.action)
        }}
      />
      {#if descKey}
        <button
          type="button"
          class="r-chip"
          title={desc ? $LL.deskUiDescending() : $LL.deskUiAscending()}
          aria-label={desc ? $LL.deskUiSortDescending() : $LL.deskUiSortAscending()}
          onclick={() => {
            onset(descKey, !desc)
            if (node.action) ondispatch(node.action)
          }}
        >{desc ? '↓' : '↑'}</button>
      {/if}
    </div>
  {/if}
{:else if node.type === 'switch'}
  {@const key = node.bind ?? node.id}
  <Row label={node.label} sub={node.subtitle ?? undefined}>
    <Switch
      checked={Boolean(readVal(key) ?? node.value ?? false)}
      label={node.label}
      onchange={(checked) => {
        onset(key, checked)
        if (node.action) ondispatch(node.action)
      }}
    />
  </Row>
{:else if node.type === 'tabs'}
  {#if node.options.length > 0}
    {@const key = node.bind ?? node.id}
    {@const current = resolveOptionValue(node.options, readVal(key), node.selected)}
    <SegmentedControl
      options={node.options.map((o) => ({ value: o.value, label: o.label }))}
      value={current}
      onchange={(next) => {
        onset(key, next)
        if (node.action) ondispatch(node.action)
      }}
    />
  {/if}
{:else if node.type === 'select'}
  {#if node.options.length > 0}
    {@const key = node.bind ?? node.id}
    {@const current = resolveOptionValue(node.options, readVal(key), node.value)}
    <Select
      label={node.label ?? undefined}
      value={current}
      options={node.options.map((o) => ({ value: o.value, label: o.label }))}
      onchange={(e) => {
        const next = (e.currentTarget as HTMLSelectElement).value
        onset(key, next)
        if (node.action) ondispatch(node.action)
      }}
    />
  {/if}
{:else if node.type === 'chipGroup'}
  {@const key = node.bind ?? node.id}
  {@const rawSel = readVal(key)}
  {@const selSet = new Set<string>(Array.isArray(rawSel) ? rawSel.map(String) : typeof rawSel === 'string' && rawSel ? [rawSel] : (node.selected ?? []))}
  <div class="r-chips">
    {#each node.options as opt (opt.value)}
      <button
        type="button"
        class="r-chip"
        class:r-chip-on={selSet.has(opt.value)}
        onclick={() => {
          if (node.multi) {
            const next = new Set(selSet)
            if (next.has(opt.value)) next.delete(opt.value)
            else next.add(opt.value)
            onset(key, [...next])
          } else {
            onset(key, opt.value)
          }
          if (node.action) ondispatch(node.action)
        }}
      >{opt.label}</button>
    {/each}
  </div>
{:else if node.type === 'table'}
  <Card>
    <div class="r-table-wrap">
      <table class="r-table">
        <thead>
          <tr>{#each node.columns as col, i (`${col}:${i}`)}<th>{col}</th>{/each}</tr>
        </thead>
        <tbody>
          {#each node.rows ?? [] as row, rIdx (rIdx)}
            <tr>{#each node.columns as _, cIdx (cIdx)}<td>{row[cIdx] ?? ''}</td>{/each}</tr>
          {/each}
        </tbody>
      </table>
    </div>
  </Card>
{:else if node.type === 'dataTable'}
  {@const rawItems = readVal(node.itemsKey)}
  {@const rows = Array.isArray(rawItems) ? rawItems : []}
  {@const rowKeys = computeUniqueRowKeys(rows, node.itemKey)}
  {@const totalFlex = node.columns.reduce((sum, c) => sum + Math.max(1, c.flex ?? 1), 0)}
  {@const sortKey = node.sortKeyBind ? String(readVal(node.sortKeyBind) ?? '') : ''}
  {@const sortDesc = node.sortDescBind ? Boolean(readVal(node.sortDescBind)) : false}
  <Card>
    <div class="r-table-wrap">
      <table class="r-table" class:r-dense={node.dense}>
        <thead>
          <tr>
            {#each node.columns as col (col.key)}
              <th
                style:width="{((Math.max(1, col.flex ?? 1) / totalFlex) * 100).toFixed(1)}%"
                class:r-num={col.numeric}
                class:r-hide-narrow={col.hideOnNarrow}
                class:r-sortable={col.sortable && Boolean(node.sortKeyBind)}
                onclick={() => toggleSort(node, col)}
              >
                {col.label}
                {#if sortKey === col.key}
                  <span class="r-sort-ind">{sortDesc ? '↓' : '↑'}</span>
                {/if}
              </th>
            {/each}
          </tr>
        </thead>
        <tbody>
          {#if rows.length === 0}
            <tr>
              <td colspan={node.columns.length} class="r-empty-cell">{node.emptyText ?? 'Empty'}</td>
            </tr>
          {:else}
            {#each rows as rawRow, idx (rowKeys[idx])}
              {@const rec = asRecord(rawRow)}
              <tr
                class:r-row-click={Boolean(node.rowAction)}
                onclick={node.rowAction ? () => ondispatch(node.rowAction!, rec) : undefined}
              >
                {#each node.columns as col (col.key)}
                  {@const cellVal = rec[col.key]}
                  <td
                    class:r-num={col.numeric}
                    class:r-mono={col.monospace}
                    class:r-hide-narrow={col.hideOnNarrow}
                  >
                    {#if col.progress}
                      {@const pct = (safeRatio(cellVal) ?? 0) * 100}
                      <div class="r-prog-cell">
                        <div class="r-prog-track"><div class="r-prog-bar" style:width="{pct}%"></div></div>
                        <span class="r-mono">{Math.round(pct)}%</span>
                      </div>
                    {:else if col.badge && cellVal != null && String(cellVal)}
                      <Badge tone="neutral">{String(cellVal)}</Badge>
                    {:else}
                      {cellVal == null ? '' : String(cellVal)}
                    {/if}
                  </td>
                {/each}
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>
  </Card>
{:else if node.type === 'cond'}
  {@const val = readVal(node.key)}
  {@const hasEq = Object.prototype.hasOwnProperty.call(node, 'equals') && node.equals !== undefined}
  {@const matched = hasEq ? val === node.equals : (node.truthy != null ? isTruthy(val) === node.truthy : isTruthy(val))}
  {@const branch = matched ? (node.then ?? []) : (node.otherwise ?? [])}
  {#if branch.length > 0}
    <div class="r-col" style:gap="10px">
      {#each branch as child, i (`${child.type}:${i}`)}
        <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
      {/each}
    </div>
  {/if}
{:else if node.type === 'sectionHeader'}
  {@const cnt = node.countKey ? readVal(node.countKey) : null}
  <div class="r-sec-hdr">
    <span class="r-sec-label">{node.label.toUpperCase()}{cnt != null ? ` · ${cnt}` : ''}</span>
    <span class="r-sec-line"></span>
  </div>
{:else if node.type === 'banner'}
  {@const title = node.titleKey ? String(readVal(node.titleKey) ?? node.title ?? '') : (node.title ?? '')}
  {@const trailing = node.trailingKey ? String(readVal(node.trailingKey) ?? node.trailing ?? '') : (node.trailing ?? '')}
  <Card>
    {#if node.action}
      <button type="button" class="r-banner r-banner-btn" onclick={() => ondispatch(node.action!)}>
        {#if node.icon}<Icon name={node.icon} size={18} />{/if}
        <div class="r-banner-main">
          <span class="r-muted">{node.label}</span>
          {#if title}<span class:r-mono={node.monospace} class="r-banner-title">{title}</span>{/if}
        </div>
        {#if trailing}
          <span class="r-banner-trailing" style:color={toneColor(node.tone ?? 'primary')}>{trailing}</span>
        {/if}
      </button>
    {:else}
      <div class="r-banner">
        {#if node.icon}<Icon name={node.icon} size={18} />{/if}
        <div class="r-banner-main">
          <span class="r-muted">{node.label}</span>
          {#if title}<span class:r-mono={node.monospace} class="r-banner-title">{title}</span>{/if}
        </div>
        {#if trailing}
          <span class="r-banner-trailing" style:color={toneColor(node.tone ?? 'primary')}>{trailing}</span>
        {/if}
      </div>
    {/if}
  </Card>
{:else if node.type === 'expand'}
  {@const sub = node.subtitleKey ? String(readVal(node.subtitleKey) ?? node.subtitle ?? '') : (node.subtitle ?? '')}
  <Card>
    <details class="r-expand">
      <summary class="r-expand-summary">
        {#if node.icon}<Icon name={node.icon} size={16} />{/if}
        <div class="r-expand-titles">
          <span class="r-card-title">{node.title}</span>
          {#if sub}<span class="r-muted">{sub}</span>{/if}
        </div>
      </summary>
      <div class="r-expand-body">
        {#each node.children ?? [] as child, i (`${child.type}:${i}`)}
          <ReactivePluginNode node={child} {store} {computed} {userBusy} {onset} {ondispatch} />
        {/each}
      </div>
    </details>
  </Card>
{:else if node.type === 'itemList'}
  {@const rawItems = readVal(node.itemsKey)}
  {@const rows = Array.isArray(rawItems) ? rawItems : []}
  {@const rowKeys = computeUniqueRowKeys(rows, node.itemKey)}
  {#if rows.length === 0}
    {#if node.emptyText}
      <div class="r-empty-box">
        {#if node.emptyIcon}<Icon name={node.emptyIcon} size={28} />{/if}
        <span>{node.emptyText}</span>
      </div>
    {/if}
  {:else}
    <div class="r-col" style:gap="8px">
      {#each rows as rawRow, idx (rowKeys[idx])}
        {@const rec = asRecord(rawRow)}
        {@const enabled = node.enabledField ? Boolean(rec[node.enabledField]) : true}
        {@const title = String(rec[node.titleField] ?? '')}
        {@const subtitle = node.subtitleField ? String(rec[node.subtitleField] ?? '') : ''}
        {@const badge = node.badgeField ? String(rec[node.badgeField] ?? '') : ''}
        {@const tag = node.tagField ? String(rec[node.tagField] ?? '') : ''}
        {@const meta = node.metaField ? String(rec[node.metaField] ?? '') : ''}
        <Card>
          <div class="r-item-card" class:r-item-disabled={!enabled}>
            <div class="r-item-top">
              {#if node.enabledField && node.toggleAction}
                {@const rowKey = rowKeys[idx]}
                {#key `${rowKey}:${enabled}:${switchRev[rowKey] ?? 0}`}
                  <Switch
                    checked={enabled}
                    disabled={userBusy}
                    label={title}
                    onchange={async (checked) => {
                      await ondispatch(node.toggleAction!, { ...rec, __value: checked })
                      switchRev = { ...switchRev, [rowKey]: (switchRev[rowKey] ?? 0) + 1 }
                    }}
                  />
                {/key}
              {/if}
              <button
                type="button"
                class="r-item-main"
                disabled={userBusy || !node.rowAction}
                onclick={() => { if (node.rowAction) ondispatch(node.rowAction, rec) }}
              >
                <div class="r-item-title-row">
                  <span class="r-item-title">{title}</span>
                  {#if badge && badge !== title}
                    <span class="r-expr-chip r-mono">{badge}</span>
                  {/if}
                  {#if tag}
                    <span class="r-tag-chip">{tag}</span>
                  {/if}
                </div>
                {#if subtitle}
                  <div class="r-item-sub" class:r-mono={node.subtitleMonospace}>
                    {#if node.subtitlePrefix}<span class="r-muted">{node.subtitlePrefix}</span>{/if}
                    <span>{subtitle}</span>
                  </div>
                {/if}
              </button>
              {#if meta}
                <span class="r-item-meta">{meta}</span>
              {/if}
              {#if (node.menuActions?.length ?? 0) > 0}
                <div class="r-item-actions">
                  {#each node.menuActions ?? [] as act, i (`${act.label}:${i}`)}
                    <Button
                      variant={act.destructive ? 'destructive' : 'ghost'}
                      icon={act.icon ?? undefined}
                      disabled={userBusy}
                      onclick={() => ondispatch(act.action, rec)}
                    >{act.label}</Button>
                  {/each}
                </div>
              {/if}
            </div>
          </div>
        </Card>
      {/each}
    </div>
  {/if}
{:else if node.type === 'sparkline'}
  <PluginChartNode {node} storeValues={readNumericList(node.valuesKey)} />
{:else if node.type === 'timeSeriesChart'}
  <PluginChartNode
    {node}
    storeSeriesValues={node.series.map((s) => readNumericList(s.valuesKey))}
  />
{:else if node.type === 'heatGrid'}
  <PluginChartNode {node} storeCells={readHeatCells(node.cellsKey)} />
{:else if node.type === 'divider'}
  <hr class="r-div" />
{:else if node.type === 'hidden'}
  <!-- intentionally empty -->
{:else if node.type === 'empty'}
  {@const sub = node.subtitleKey ? String(readVal(node.subtitleKey) ?? node.subtitle ?? '') : (node.subtitle ?? '')}
  <div class="r-empty-box">
    {#if node.icon}<Icon name={node.icon} size={28} />{/if}
    <span>{node.title}</span>
    {#if sub}<span class="r-muted">{sub}</span>{/if}
    {#if node.actionLabel && node.action}
      {@const emptyAction = node.action}
      <Button variant="secondary" disabled={userBusy} onclick={() => void ondispatch(emptyAction)}>{node.actionLabel}</Button>
    {/if}
  </div>
{/if}

<style>
  .r-col { display: flex; flex-direction: column; }
  .r-row { display: flex; align-items: center; flex-wrap: wrap; }
  .r-grow { flex: 1 1 0; min-width: 120px; }
  .r-grid { display: grid; }
  .r-card-title { margin: 0; font-size: 14px; font-weight: 600; color: var(--text-primary); }
  .r-muted { margin: 0; font-size: 12px; color: var(--text-secondary); }
  .r-mono { font-family: var(--font-mono, monospace); }
  .r-text { margin: 0; font-size: 13px; color: var(--text-primary); white-space: pre-wrap; }
  .r-title { font-size: 15px; font-weight: 600; }
  .r-caption { font-size: 12px; color: var(--text-secondary); }
  .r-md { margin: 0; font-family: inherit; font-size: 13px; line-height: 1.5; white-space: pre-wrap; color: var(--text-primary); }
  .r-log {
    margin: 0; max-height: 220px; overflow: auto; padding: 10px;
    border-radius: 8px; background: var(--surface-sunken, rgba(0, 0, 0, 0.2));
    font-family: var(--font-mono, monospace); font-size: 12px; color: var(--text-primary);
  }
  .r-prog-track {
    flex: 1; height: 6px; border-radius: 999px; overflow: hidden;
    background: var(--border-subtle, rgba(255, 255, 255, 0.12));
  }
  .r-prog-bar { height: 100%; background: var(--color-accent); border-radius: 999px; }
  .r-prog-indet { animation: r-indet 1.2s ease-in-out infinite alternate; }
  @keyframes r-indet {
    from { transform: translateX(0%); }
    to { transform: translateX(185%); }
  }
  .r-chips { display: flex; flex-wrap: wrap; gap: 6px; }
  .r-sort { display: inline-flex; align-items: center; gap: 6px; }
  .r-chip {
    border: 1px solid var(--border-subtle, rgba(255, 255, 255, 0.12));
    background: transparent; color: var(--text-primary);
    border-radius: 999px; padding: 4px 10px; font-size: 12px; cursor: pointer;
  }
  .r-chip-on { background: var(--color-accent); color: #fff; border-color: var(--color-accent); }
  .r-div { border: 0; border-top: 1px solid var(--border-subtle, rgba(255, 255, 255, 0.08)); margin: 4px 0; }
  .r-empty-box {
    display: flex; flex-direction: column; align-items: center; gap: 8px;
    padding: 28px 16px; text-align: center; font-size: 13px; color: var(--text-secondary);
  }
  .r-table-wrap { width: 100%; overflow-x: auto; max-height: 460px; overflow-y: auto; }
  .r-table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
  .r-table th, .r-table td {
    padding: 8px 10px; text-align: left;
    border-bottom: 1px solid var(--border-subtle, rgba(255, 255, 255, 0.08));
  }
  .r-dense th, .r-dense td { padding: 5px 8px; }
  .r-table th { font-weight: 600; color: var(--text-secondary); position: sticky; top: 0; background: var(--surface-card, #18181b); }
  .r-sortable { cursor: pointer; user-select: none; }
  .r-sort-ind { margin-left: 4px; color: var(--color-accent); }
  .r-num { text-align: right !important; }
  .r-row-click { cursor: pointer; }
  .r-row-click:hover { background: var(--surface-hover, rgba(255, 255, 255, 0.04)); }
  .r-empty-cell { text-align: center !important; color: var(--text-secondary); padding: 20px !important; }
  .r-prog-cell { display: flex; align-items: center; gap: 6px; min-width: 90px; }
  .r-badge-inner { display: inline-flex; align-items: center; gap: 5px; }
  .r-sec-hdr { display: flex; align-items: center; gap: 9px; padding: 8px 4px 2px; }
  .r-sec-label { font-size: 11px; font-weight: 700; letter-spacing: 0.08em; color: var(--text-secondary); font-variant-numeric: tabular-nums; white-space: nowrap; }
  .r-sec-line { flex: 1; height: 1px; background: var(--border-subtle, rgba(255, 255, 255, 0.08)); }
  .r-banner { display: flex; align-items: center; gap: 10px; width: 100%; text-align: left; }
  .r-banner-btn { background: none; border: 0; padding: 0; color: inherit; cursor: pointer; }
  .r-banner-main { display: flex; flex-direction: column; flex: 1; min-width: 0; gap: 2px; }
  .r-banner-title { font-size: 13px; color: var(--text-primary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .r-banner-trailing { font-size: 13px; font-weight: 500; font-variant-numeric: tabular-nums; white-space: nowrap; }
  .r-expand-summary { display: flex; align-items: center; gap: 10px; cursor: pointer; list-style: none; }
  .r-expand-titles { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
  .r-expand-body { padding-top: 10px; }
  .r-item-card { display: flex; flex-direction: column; gap: 6px; }
  .r-item-disabled .r-item-title, .r-item-disabled .r-item-sub { color: var(--text-secondary); }
  .r-item-top { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
  .r-item-main { flex: 1; min-width: 180px; background: none; border: 0; padding: 0; text-align: left; color: inherit; cursor: pointer; display: flex; flex-direction: column; gap: 3px; }
  .r-item-main:disabled { cursor: default; }
  .r-item-title-row { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
  .r-item-title { font-size: 14px; font-weight: 500; color: var(--text-primary); }
  .r-item-sub { display: flex; align-items: center; gap: 6px; font-size: 12.5px; color: var(--text-secondary); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .r-expr-chip { font-size: 11.5px; padding: 1px 7px; border-radius: 6px; background: var(--surface-sunken, rgba(255, 255, 255, 0.08)); color: var(--text-secondary); }
  .r-tag-chip { font-size: 11px; padding: 1px 6px; border-radius: 6px; border: 1px solid var(--border-subtle, rgba(255, 255, 255, 0.14)); color: var(--text-secondary); }
  .r-item-meta { font-size: 12px; color: var(--text-secondary); font-variant-numeric: tabular-nums; white-space: nowrap; }
  .r-item-actions { display: flex; align-items: center; gap: 4px; }
  @media (max-width: 600px) {
    .r-hide-narrow { display: none; }
  }
</style>
