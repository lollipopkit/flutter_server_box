# ServerBox Plugin Manifest, WIT & SDK Reference

Authoritative sources inside the repository:
- Manifest & archive validation: `crates/sbm_app_runtime/src/package.rs`
- Runtime import/permission checks: `crates/sbm_app_runtime/src/runtime.rs`
- UI tree validator & limits: `crates/sbm_app_runtime/src/ui.rs`
- Cross-client WIT: `crates/sbm_app_runtime/wit/app.wit` (`sbm:app@0.1.0`)
- Monitor-only WIT: `crates/sbm_app_runtime/wit-monitor/monitor.wit` (`sbm:monitor@0.1.0`)
- Rust guest SDK: `crates/sbm_plugin_sdk/src/lib.rs`

## 1. `manifest.json`

| Field | Required | Rules |
|---|---|---|
| `publisher` | Yes | 2–24 chars `[a-z][a-z0-9_]*`. `"serverbox"` requires a first-party Ed25519 signature. |
| `name` | Yes | 1–24 chars `[a-z][a-z0-9_]*`. Plugin ID is `<publisher>.<name>`. |
| `version` | Yes | Semver string, 1–64 chars. Bundled plugins upgrade on device only when `version` increases. |
| `api` | Yes | Must be `2`. |
| `kind` | Yes | Must be `"wasm"`. |
| `title` | Yes | String (1–64 chars) or locale map (`{"en": "...", "zh": "..."}`, max 32 locales). |
| `description` | No | String (1–600 chars) or locale map. |
| `glyph` | No | Lowercase snake_case Material icon key (max 64 chars, e.g. `"thermostat"`, `"shield"`, `"storage"`). |
| `tone` | No | Semantic color tone (`"sky"`, `"teal"`, `"cyan"`, `"blue"`, `"amber"`, `"orange"`, `"green"`, `"leaf"`, `"purple"`, `"violet"`, `"red"`, `"info"`, `"ok"`, `"warn"`, `"danger"`). |
| `permissions` | No | Deduplicated array from the allowlist below. |
| `keywords` | No | Max 16 short strings (1–32 chars each). |
| `os` | No | Target OS filter (`"linux"`, `"macos"`, `"darwin"`, `"windows"`, `"freebsd"`, `"bsd"`, `"other"`), max 16 entries. Empty = all OSes. |
| `cardSlot` | No | One of `"card"`, `"compute"`, `"storage"`, `"network"`, `"hardware"`, `"system"`. Controls default `ServerDetailPage` placement (`"card"` or omitted = standalone card; named slots = inline inside that native card). |

Package limits (`package.rs`):
- Max `.fsba` archive: 20 MiB (8 MiB for store/bundled packages built by `plugin-dev.py`).
- Max unpacked size: 20 MiB, max 2,000 files, max `manifest.json`: 64 KiB.

## 2. Permissions & Install-Time Import Enforcement

| Permission | Grants | Required automatically when importing / exporting |
|---|---|---|
| `status` | Read `core.*` and other plugins' namespaces via `sbm:app/metrics` | — (checked at runtime; own `plugin.<self-id>.*` always readable) |
| `metrics` | Publish `plugin.<self-id>.*` samples via `sbm:app/metrics.publish` | — (checked at runtime) |
| `process` | Unprivileged `sh -c` execution (`sbm:app/shell`, `sbm:app/job.run`, `exec-cmd` probes) | `import sbm:app/shell` |
| `root` | Privileged `sh -c` execution with user-confirmed sudo (`sbm:app/root`, `sbm:app/job.run-root`) | `import sbm:app/root` |
| `network` | Outbound HTTP(S) (`sbm:app/http.fetch`, `sbm:monitor/http`) | `import sbm:app/http`, `import sbm:monitor/http` |
| `notifications` | Structured Desk + push notices (`sbm:monitor/notify`) | `import sbm:monitor/notify` |
| `background` | Monitor background watches & calendar schedules (`sbm:monitor/schedule`, `background`) | `import sbm:monitor/schedule`, `export sbm:monitor/background` |
| `providers` | Access Monitor AI Agent providers & endpoints (`sbm:monitor/agent.providers/endpoint`) | — (checked at runtime) |

Security guarantees:
- Plugins never receive raw SSH private keys, SSH passwords, sudo passwords, or LK Cloud credentials.
- `sbm:app/store` is isolated persistent bucketed KV with byte quotas (`resource-exhausted` when full): per-plugin SQLite on Monitor (default 16 MiB) and per-`(pluginId, serverId)` JSON files on the Flutter App (default 4 MiB).
- Root actions prompt the user through the host sudo dialog; the plugin never sees the password.

## 3. WIT Interfaces

### Cross-client (`sbm:app@0.1.0`)

- **Shared types (`sbm:app/types@0.1.0`, referenced via `use`)**: `error` (gRPC canonical codes: `invalid-argument`, `not-found`, `already-exists`, `permission-denied`, `failed-precondition`, `resource-exhausted`, `unimplemented`, `unavailable`, `deadline-exceeded`, `cancelled`, `internal`), `os` enum (`linux`, `darwin`, `windows`, `freebsd`, `other`), `output` record.
- **Imports (`world imports`)**:
  - `host`: `log(level, message)`.
  - `shell`: `exec(script, stdin) -> result<output, error>` (`process`).
  - `root`: `exec(script) -> result<output, error>` (`root`).
  - `http`: `fetch(request) -> result<response, error>` (`network`, 8 MiB response cap).
  - `job`: `line(text)`, `run(script)`, `run-root(script)` (only inside exported `jobs`).
  - `metrics`: `publish(samples)`, `query-latest(prefix)`, `query-series(key, label-filter, window-secs)`.
  - `store`: `get(bucket, key)`, `set(bucket, key, value, ttl-secs)`, `delete(bucket, key)`, `clear-bucket(bucket)`, `list-entries(bucket, prefix, limit)`, `usage()`.
- **Exports**:
  - `sbm:app/ui@0.1.0`: `spec()`, `action(action-id, payload)`, `card()`.
  - `sbm:app/probes@0.1.0`: `spec() -> list<probe-def>`, `parse(results)` (tiers: `fast`, `medium`, `slow`, `on-demand`; sources: `read-files` zero-fork allowlist or `exec-cmd`).
  - `sbm:app/hooks@0.1.0`: `subscribed() -> list<hook-kind>`, `on-event(hook-event)` (`server-connected`, `server-status`).
  - Plugin-named `api` and `jobs` interfaces for custom RPCs and streaming jobs.

### Monitor-only (`sbm:monitor@0.1.0`)

- `agent`: `home`, `data-dir`, `private-file`, `holds-state`, `stack-leftovers`, `web-apps`, `shared-dir`, `stacks`, `models-changed`, `providers`, `endpoint`.
- `http`: `fetch-lines` (streaming), `download(url, sha256, name)` (max 64 MiB into `data-dir`).
- `series`: persistent per-plugin numeric time-series (`append`, `query`, `delete`).
- `notify`: `send(notice)` (Desk feed + optional external push).
- `schedule`: `list-tasks`, `set(task-id, option<cadence>)` (`weekly` / `monthly`), `run-now(task-id)`.
- `background` (export): `spec()` (`watches` + `tasks`), `run-watch(id)`, `run-task(id)`.

## 4. `sbm_plugin_sdk` Declarative UI Highlights

- **`UiSpec`**: `initial_state` (`MAX_STORE_KEYS = 64`), `derived` (`UiDerivedOp`: `Search`, `FilterEq`, `Sort`, `Count`, `Sum`, `FindBy` — IDs must not collide with `initial_state`), `root`, `sheets`, `pages`, `header_actions`, `fab`, `init_action`, `refresh_action`, `poll` (`UiPollSpec { interval_ms, action }`, `1_000..=3_600_000` ms).
- **Key `UiNode` primitives**:
  - Layout: `Column`, `Row`, `Grid`, `Card`, `SettingsGroup`, `Tabs`, `Expand`, `Cond`, `Divider`, `SectionHeader`, `Hidden`.
  - Display: `Text`, `Badge`, `Stat`, `KvRow`, `ListTile`, `ItemList` (sliver-virtualized), `DataTable` (sliver-virtualized), `Table`, `Sparkline`, `TimeSeriesChart`, `HeatGrid`, `Progress`, `Markdown`, `LogView`, `Banner`, `Empty` (supports `subtitle`, `subtitle_key`, `action_label`, `action`; auto-centers when trailing).
  - Input: `Button`, `Input`, `Switch`, `Select`, `ChipGroup` (`multi: false` renders `SegmentedTabs`), `SearchBar`.
- **`UiActionSpec`**: local 0 ms (`Set`, `Toggle`, `OpenSheet`, `CloseSheet`, `PushPage`, `PopPage`, `Copy`) and remote (`Remote` with `send_keys`, `args`, `from_row`, `confirm`).
- **`UiEffect`** (returned in `UiActionResult.effects`): `Toast`, `OpenSheet`, `CloseSheet`, `PushPage`, `PopPage`, `Copy`, `Trigger`, `RunJob`.
- **`define_store!`**: macro in `sbm_plugin_sdk::store` providing typed default-bucket `get`/`set`/`delete` + bucketed helpers over `sbm:app/store`.

## 5. `scripts/plugin-dev.py` Commands

| Command | Purpose |
|---|---|
| `pack [--build] <dir> -o <out.fsba>` | Compile `wasm32-wasip2` (with `--build`) and package `.fsba` |
| `push [--build] --url <url> --token <hex> <dir>` | Push one live hot reload to the App dev server |
| `watch [--build] --url <url> --token <hex> <dir>` | Watch source files, rebuild, push hot reload, and stream WS logs |
| `build-bundled` | Reproducibly build all first-party plugins in `plugins/` into `assets/plugins/*.fsba` |
| `build-store` | Build signed/reproducible catalog packages + `index.json` + `SHA256SUMS` |
