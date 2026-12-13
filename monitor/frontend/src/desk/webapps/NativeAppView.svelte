<script lang="ts">
  /// Native desk window host for declarative & reactive `wasm` apps (`POST /apps/{id}/ui`).
  /// Probes reactive `ui.spec` first (Svelte 5 `$state` + `$derived` store) and
  /// falls back cleanly to legacy `ui.render` + `ui.onEvent` for older plugins.
  /// Reuses `AppSudoDialog` when an interactive user action requires `root`.

  import { onDestroy, onMount } from 'svelte'
  import { LL } from '../../i18n/i18n-svelte'
  import { ApiError } from '../../lib/api'
  import type { SudoAsk } from '../../../../sdk/serverbox-desk/src/protocol'
  import { deskApi } from '../deskApi'
  import { useDesk } from '../deskState.svelte'
  import { app } from '../registry.svelte'
  import Button from '../lk/Button.svelte'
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
  let reactiveView = $state<{
    refresh: () => Promise<void>
    applyState: (patch: Record<string, unknown>) => void
  } | null>(null)
  let values = $state<Record<string, string>>({})
  let lastPluginValues: Record<string, string> = {}
  let loading = $state(false)
  let error = $state<string | null>(null)
  let revision = $state(0)
  let seq = 0
  let destroyed = false
  let activeJob = $state<{
    title: string
    lines: string[]
    running: boolean
    error?: string
  } | null>(null)
  let jobTimer: ReturnType<typeof setInterval> | null = null

  let sudoPrompt = $state<{
    ask: SudoAsk
    remembered: boolean
    run: (given: SudoGiven) => Promise<void>
    decline: () => void
  } | null>(null)

  function appTitle(): string {
    return app(win.appId)?.title($LL) ?? win.appId
  }

  function needsSudoRetry(e: unknown): boolean {
    if (!(e instanceof ApiError) || e.status !== 403) return false
    const code = e.code ?? (e.body?.error as string | undefined)
    const msg = ((e.body?.message as string | undefined) ?? e.message ?? '').trim().toLowerCase()
    // Monitor returns `permissionDenied` with `message: "sudo"` when the app
    // holds the `root` permission but needs a verified sudo password; missing
    // manifest permission returns `message: "root"` and must not prompt.
    return code === 'permissionDenied' && msg === 'sudo'
  }

  function isJobSudoError(err?: { error: string; message?: string }): boolean {
    if (!err) return false
    return err.error === 'permissionDenied' && (err.message ?? '').trim().toLowerCase() === 'sudo'
  }

  function clearSudoPrompt() {
    const prev = sudoPrompt
    sudoPrompt = null
    prev?.decline()
  }

  async function askSudoOnce(label: string): Promise<SudoGiven | null> {
    if (destroyed) return null
    const remembered = await deskApi
      .sudoRemembered(desk.entry)
      .then((r) => r.remembered)
      .catch(() => false)
    if (destroyed) return null
    clearSudoPrompt()
    return await new Promise<SudoGiven | null>((resolve) => {
      let settled = false
      const settle = (val: SudoGiven | null) => {
        if (settled) return
        settled = true
        resolve(val)
      }
      const entry = {
        ask: { title: appTitle(), body: label },
        remembered,
        run: async (given: SudoGiven) => {
          if (sudoPrompt === entry) sudoPrompt = null
          settle(given)
        },
        decline: () => {
          if (sudoPrompt === entry) sudoPrompt = null
          settle(null)
        },
      }
      sudoPrompt = entry
    })
  }

  async function withSudoRetry<T>(
    label: string,
    exec: (sudo?: SudoGiven) => Promise<T>,
  ): Promise<T> {
    try {
      return await exec(undefined)
    } catch (e) {
      if (!needsSudoRetry(e) || destroyed) throw e
      const remembered = await deskApi
        .sudoRemembered(desk.entry)
        .then((r) => r.remembered)
        .catch(() => false)
      if (destroyed) throw e
      clearSudoPrompt()
      return await new Promise<T>((resolve, reject) => {
        let settled = false
        const entry = {
          ask: { title: appTitle(), body: label },
          remembered,
          run: async (given: SudoGiven) => {
            try {
              const out = await exec(given)
              if (sudoPrompt === entry) sudoPrompt = null
              if (!settled) {
                settled = true
                resolve(out)
              }
            } catch (err) {
              // Keep dialog open on wrong sudo password so AppSudoDialog displays the error.
              throw err
            }
          },
          decline: () => {
            if (sudoPrompt === entry) sudoPrompt = null
            if (!settled) {
              settled = true
              reject(e)
            }
          },
        }
        sudoPrompt = entry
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

  function stopJobPoll() {
    if (jobTimer) {
      clearTimeout(jobTimer)
      jobTimer = null
    }
  }

  let jobRunSeq = 0

  async function handleRunJob(
    method: string,
    args: Record<string, unknown>,
    title?: string,
    sudo?: SudoGiven,
    canPromptSudo = true,
  ) {
    stopJobPoll()
    const myRun = ++jobRunSeq
    activeJob = { title: title ?? method, lines: [], running: true }
    try {
      const started = await deskApi.startAppJob(desk.entry, win.appId, method, args, sudo)
      if (destroyed || myRun !== jobRunSeq) return
      let since = started.next
      // Retry with sudo only when the job failed before emitting any step output,
      // so partially completed multi-step jobs are never re-run automatically.
      const hadNoSideEffectOutput = started.lines.length === 0
      if (
        started.state === 'failed' &&
        canPromptSudo &&
        hadNoSideEffectOutput &&
        isJobSudoError(started.error)
      ) {
        const given = await askSudoOnce(title ?? method)
        if (destroyed || myRun !== jobRunSeq) return
        if (given) {
          await handleRunJob(method, args, title, given, false)
          return
        }
      }
      activeJob = {
        title: title ?? method,
        lines: started.lines.map((l) => l.text).slice(-2000),
        running: started.state === 'running',
        error: started.error?.message || started.error?.error,
      }
      if (started.state !== 'running') return

      let backoffMs = 600
      const schedulePoll = (delayMs: number) => {
        stopJobPoll()
        jobTimer = setTimeout(async () => {
          jobTimer = null
          if (destroyed || myRun !== jobRunSeq || !activeJob?.running) return
          try {
            const view = await deskApi.appJob(desk.entry, win.appId, since)
            if (destroyed || myRun !== jobRunSeq || !activeJob) return
            if (!view) {
              activeJob = { ...activeJob, running: false, error: 'Job ended or agent restarted' }
              return
            }
            backoffMs = 600
            since = view.next
            const merged = [...activeJob.lines, ...view.lines.map((l) => l.text)].slice(-2000)
            const stillRunning = view.state === 'running'
            if (
              view.state === 'failed' &&
              canPromptSudo &&
              merged.length === 0 &&
              isJobSudoError(view.error)
            ) {
              const given = await askSudoOnce(title ?? method)
              if (destroyed || myRun !== jobRunSeq) return
              if (given) {
                await handleRunJob(method, args, title, given, false)
                return
              }
            }
            activeJob = {
              ...activeJob,
              lines: merged,
              running: stillRunning,
              error: view.error?.message || view.error?.error,
            }
            if (stillRunning) schedulePoll(backoffMs)
          } catch (e) {
            if (destroyed || myRun !== jobRunSeq || !activeJob) return
            // Keep job running/cancellable on transient poll errors and retry with backoff.
            backoffMs = Math.min(5000, Math.round(backoffMs * 1.6))
            activeJob = {
              ...activeJob,
              error: `Connection interrupted, retrying... (${e instanceof Error ? e.message : String(e)})`,
            }
            schedulePoll(backoffMs)
          }
        }, delayMs)
      }
      schedulePoll(backoffMs)
    } catch (e) {
      if (destroyed || myRun !== jobRunSeq) return
      activeJob = {
        title: title ?? method,
        lines: [],
        running: false,
        error: e instanceof Error ? e.message : String(e),
      }
    }
  }

  async function handleCancelJob() {
    try {
      await deskApi.cancelAppJob(desk.entry, win.appId)
    } catch {}
  }

  $effect(() => {
    const view = reactiveView
    const currentSpec = spec
    const st = win.appState as Record<string, unknown> | null
    if (!view || !currentSpec || !st) return
    const patch: Record<string, unknown> = {}
    for (const [k, v] of Object.entries(st)) {
      if (k in currentSpec.initialState) {
        patch[k] = v
      }
    }
    const q = typeof st.search === 'string' ? st.search : typeof st.query === 'string' ? st.query : null
    if (q !== null && 'search' in currentSpec.initialState && typeof patch.search !== 'string') {
      patch.search = q
    }
    if (Object.keys(patch).length > 0) {
      view.applyState(patch)
    }
  })

  onMount(() => {
    void load(true)
  })

  onDestroy(() => {
    destroyed = true
    stopJobPoll()
    clearSudoPrompt()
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
    <ReactivePluginView bind:this={reactiveView} {spec} onaction={handleReactiveAction} onrunjob={handleRunJob} />
  {:else if node}
    <PluginUiView {node} {values} busy={loading} {revision} onaction={handleLegacyAction} oninput={handleInput} />
  {/if}

  {#if activeJob}
    <div class="native-job-backdrop" role="dialog" aria-modal="true">
      <div class="native-job-modal">
        <div class="native-job-head">
          <strong>{activeJob.title}</strong>
          {#if activeJob.running}
            <Spinner size="sm" />
          {/if}
        </div>
        <pre class="native-job-log">{activeJob.lines.join('\n') || (activeJob.running ? '...' : '—')}</pre>
        {#if activeJob.error}
          <p class="native-app-err">{activeJob.error}</p>
        {/if}
        <div class="native-job-actions">
          {#if activeJob.running}
            <Button variant="ghost" onclick={() => void handleCancelJob()}>{$LL.cancel()}</Button>
          {:else}
            <Button variant="primary" onclick={() => (activeJob = null)}>OK</Button>
          {/if}
        </div>
      </div>
    </div>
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

  .native-job-backdrop {
    position: fixed;
    inset: 0;
    background: rgba(0, 0, 0, 0.42);
    display: flex;
    align-items: center;
    justify-content: center;
    z-index: 40;
    padding: 16px;
  }

  .native-job-modal {
    width: min(560px, 100%);
    max-height: 75vh;
    background: var(--color-surface);
    border: 1px solid var(--color-border);
    border-radius: 12px;
    padding: 14px;
    display: flex;
    flex-direction: column;
    gap: 10px;
  }

  .native-job-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
    font-size: 14px;
  }

  .native-job-log {
    margin: 0;
    padding: 10px;
    border-radius: 8px;
    background: var(--color-surface-2, rgba(0, 0, 0, 0.06));
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 11.5px;
    line-height: 1.4;
    overflow: auto;
    min-height: 140px;
    max-height: 45vh;
    white-space: pre-wrap;
    word-break: break-word;
  }

  .native-job-actions {
    display: flex;
    justify-content: flex-end;
    gap: 8px;
  }
</style>
