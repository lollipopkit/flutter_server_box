import type { Capabilities } from '../../types'
import { app, registry } from '../registry.svelte'
import { defineApp, type AppManifest } from './manifest'

/// Adds an app to this page's desk at run time; the returned function takes
/// it away again.
export function registerApp(manifest: AppManifest): () => void {
  return registry.register(defineApp(manifest))
}

/// Whether the desk has an app with [id] that is available under [caps].
export function hasApp(id: string, caps: Capabilities | null | undefined): boolean {
  return app(id)?.available(caps ?? undefined) === true
}
