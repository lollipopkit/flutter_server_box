<script lang="ts">
  /// Native desk window host for declarative & reactive `wasm` apps (`POST /apps/{id}/ui`).
  /// Probes reactive `ui.spec` first (Svelte 5 `$state` + `$derived` store) and
  /// falls back cleanly to legacy `ui.render` + `ui.onEvent` for older plugins.
  /// Reuses `AppSudoDialog` when an interactive user action requires `root`.

  import { onMount } from 'svelte'
  import { LL } from '../../i18n/i18n-svelte'
  import { ApiError } from '../../lib/api'
  import type { SudoAsk } from '../../../../sdk/serverbox-desk/src/protocol'
  import { deskApi } from '../deskApi'
  import { useDesk } from '../deskState.svelte'
  import { app } from '../registry.svelte'
  import Card from '../lk/Card.svelte'
  import IconButton from '../lk/IconButton.svelte'
  import Spinner from '../lk/Spinner.svelte'
  import AppToolbar from '../sys/AppToolbar.svelte'
  import { useWindow } from '../sys/window.svelte'
  import AppSudoDialog from './AppSudoDialog.svelte'
  import type { SudoGiven } from './bridge.svelte'
  import PluginUiView from './PluginUiView.svelte'
  import ReactivePluginView from './ReactivePluginView.svelte'
  import {
    collectInputDefaults,
    type UiActionResult,
    type UiNode,
    type UiSpec,
  } from './uiNode'

  const win = useWindow()
  const desk = useDesk()

  let spec = $state<UiSpec | null>(null)
  let node = $state<UiNode | null>(null)
  let reactiveView = $state<{ refresh: () => Promise<void> } | null>(null)
  let values = $state<Record<string, string>>({})
  let lastPluginValues: Record<string, string> = {}
  let loading = $state(false)
  let error = $state<string | null>(null)
  let revision = $state(0)
  let seq = 0

  let sudoPrompt = $state<{
    ask: SudoAsk
    remembered: boolean
    run: (given: SudoGiven) => Promise<void>
    decline: () => void
  } | null>(null)

  function appTitle(): string {
    return app(win.appId)?.title($LL) ?? win.appId
  }

  function needsRootRetry(e: unknown): boolean {
    if (!(e instanceof ApiError) || e.status !== 403) return false
    const code = e.code ?? (e.body?.error as string | undefined)
    const msg = (e.body?.message as string | undefined) ?? e.message
    return code === 'permissionDenied' && msg.toLowerCase().includes('root')
  }

  async function withSudoRetry<T>(
    label: string,
    exec: (sudo?: SudoGiven) => Promise<T>,
  ): Promise<T> {
    try {
      return await exec(undefined)
    } catch (e) {
      if (!needsRootRetry(e)) throw e
      const remembered = await deskApi
        .sudoRemembered(desk.entry)
        .then((r) => r.remembered)
        .catch(() => false)
      return await new Promise<T>((resolve, reject) => {
        sudoPrompt = {
          ask: { title: appTitle(), body: label },
          remembered,
          run: async (given) => {
            const out = await exec(given)
            sudoPrompt = null
            resolve(out)
          },
          decline: () => {
            sudoPrompt = null
            reject(e)
          },
        }
      })
    }
  }

  function syncValues(nextNode: UiNode, forceReset = false) {
    const defaults = collectInputDefaults(nextNode)
    const next: Record<string, string> = {}
    for (const [k, defVal] of Object.entries(defaults)) {
      const pluginChanged = !(k in lastPluginValues) || lastPluginValues[k] !== defVal
      next[k] = forceReset || pluginChanged || !(k in values) ? defVal : values[k]
    }
    lastPluginValues = defaults
    values = next
  }

  async function load(forceReset = false) {
    if (loading) return
    const reqSeq = ++seq
    loading = true
    error = null
    try {
      try {
        const res = await deskApi.appUiSpec(desk.entry, win.appId, {})
        if (reqSeq !== seq) return
        spec = res.spec as UiSpec
        node = null
        revision += 1
        return
      } catch (e) {
        if (!(e instanceof ApiError && e.status === 404)) throw e
      }
      const res = await deskApi.appUi(desk.entry, win.appId, 'render', {})
      if (reqSeq !== seq) return
      const nextNode = res.node as UiNode
      spec = null
      node = nextNode
      syncValues(nextNode, forceReset)
      revision += 1
    } catch (e) {
      if (reqSeq !== seq) return
      error = e instanceof Error ? e.message : String(e)
      revision += 1
    } finally {
      if (reqSeq === seq) loading = false
    }
  }

  async function handleToolbarRefresh() {
    if (spec && reactiveView) {
      await reactiveView.refresh()
      return
    }
    await load(true)
  }

  async function handleReactiveAction(
    actionId: string,
    payload: Record<string, unknown>,
    isPoll: boolean,
  ): Promise<UiActionResult> {
    const call = (sudo?: SudoGiven) =>
      deskApi
        .appUiAction(
          desk.entry,
          win.appId,
          { actionId, payload: JSON.stringify(payload) },
          sudo,
        )
        .then((res) => res.result as UiActionResult)
    if (isPoll) return call(undefined)
    return withSudoRetry(actionId, call)
  }

  async function handleLegacyAction(actionId: string, extra?: Record<string, unknown>) {
    if (loading) return
    const reqSeq = ++seq
    loading = true
    error = null
    try {
      const payload = JSON.stringify({ values: { ...values }, ...(extra ?? {}) })
      const res = await withSudoRetry(actionId, (sudo) =>
        deskApi.appUi(desk.entry, win.appId, 'onEvent', { actionId, payload }, sudo),
      )
      if (reqSeq !== seq) return
      const nextNode = res.node as UiNode
      node = nextNode
      syncValues(nextNode, false)
      revision += 1
    } catch (e) {
      if (reqSeq !== seq) return
      error = e instanceof Error ? e.message : String(e)
      revision += 1
    } finally {
      if (reqSeq === seq) loading = false
    }
  }

  function handleInput(id: string, value: string) {
    values = { ...values, [id]: value }
  }

  onMount(() => {
    void load(true)
  })
</script>

<AppToolbar title={appTitle()}>
  {#snippet actions()}
    <IconButton icon="refresh" label={$LL.refresh()} disabled={loading} onclick={() => void handleToolbarRefresh()} />
  {/snippet}
</AppToolbar>

<div class="native-app-body">
  {#if loading && !spec && !node}
    <div class="native-app-center"><Spinner size="md" /></div>
  {:else if error}
    <Card>
      <p class="native-app-err">{error}</p>
    </Card>
  {/if}

  {#if spec}
    <ReactivePluginView bind:this={reactiveView} {spec} onaction={handleReactiveAction} />
  {:else if node}
    <PluginUiView {node} {values} busy={loading} {revision} onaction={handleLegacyAction} oninput={handleInput} />
  {/if}
</div>

<AppSudoDialog
  app={appTitle()}
  ask={sudoPrompt?.ask ?? null}
  remembered={sudoPrompt?.remembered ?? false}
  run={(given) => sudoPrompt?.run(given) ?? Promise.resolve()}
  onclose={() => sudoPrompt?.decline()}
/>

<style>
  .native-app-body {
    flex: 1;
    min-height: 0;
    overflow-y: auto;
    padding: 14px 16px;
    box-sizing: border-box;
    display: flex;
    flex-direction: column;
    gap: 10px;
  }

  .native-app-center {
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 48px 0;
  }

  .native-app-err {
    margin: 0;
    color: var(--color-danger);
    font-size: 13px;
  }
</style>
