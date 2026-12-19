---
name: serverbox-plugin
description: Build, validate, hot-reload, and package a ServerBox WebAssembly plugin (`.fsba`) using `sbm:app@0.1.0` / `sbm:monitor@0.1.0` WIT interfaces, `sbm_plugin_sdk` declarative native UI, and `scripts/plugin-dev.py`. Use whenever someone wants to create, port, debug, hot-reload, test, or bundle a ServerBox plugin — including requests that never mention `.fsba` or WIT, such as "write a plugin to monitor nginx/ZFS/WireGuard", "add a card to the server detail page", "expose a new server tool", "package my plugin", or "why did my plugin fail permission/UI validation".
---

# ServerBox plugins

A ServerBox plugin is a WebAssembly Component Model package (`.fsba`, gzipped tar) compiled for `wasm32-wasip2` that runs in both the **Flutter App** (macOS, Linux, Windows, Android via Cranelift; iOS via Wasmtime Pulley64 bytecode — zero JIT) and **ServerBox Monitor**.

```
my-plugin/
  manifest.json      required — metadata, permissions, os, cardSlot
  Cargo.toml         standalone crate (`crate-type = ["cdylib", "rlib"]`)
  wit/my_plugin.wit  imports `sbm:app/imports@0.1.0`, exports `sbm:app/ui@0.1.0` (+ optional `probes`/`hooks`/`api`/`jobs`)
  src/lib.rs         plugin logic + `sbm_plugin_sdk` declarative UI
  backend.wasm       built artifact packaged into `.fsba`
```

Worked first-party examples live in `plugins/` (`sensors`, `services`, `process`, `storage`, `firewall`, `cron`, `shares`, `users`, `iperf`, `gpu`, `battery`, `benchmark`). Read `plugins/sensors/` for a clean probe + chart + card-blending example, or `plugins/services/` for a reactive filterable list + actions + centered empty-state example.

## Workflow

### 1. Decide capabilities and target hosts

- **Cross-platform plugins (App + Monitor, including SSH-only servers)**: import only `sbm:app/imports@0.1.0` (`host`, `shell`, `root`, `http`, `job`, `metrics`, `store`).
- **Monitor-only daemon plugins**: also import from `sbm:monitor@0.1.0` (`agent`, `http` streaming/download, `series`, `notify`, `schedule`, or export `sbm:monitor/background@0.1.0`). On direct SSH servers, `sbm:monitor/*` calls return `unimplemented` (except `schedule`, which the App forwards when connected to a `MonitorNode`).
- **Principle of least privilege**: only request permissions you actually use. Install-time import validation rejects any component that imports a privileged WIT interface without declaring its permission in `manifest.json` (see `references/manifest-and-wit.md`).

### 2. Write `manifest.json` and WIT

- `publisher`: 2–24 chars `[a-z][a-z0-9_]*` (`serverbox` is reserved for Ed25519-signed first-party packages).
- `name`: 1–24 chars `[a-z][a-z0-9_]*`. Stable plugin ID is `<publisher>.<name>`.
- `api`: `2`, `kind`: `"wasm"`.
- `title` / `description`: string or locale map (`{"en": "...", "zh": "..."}`).
- `glyph` / `tone`: Material icon key and semantic palette tone (`teal`, `sky`, `amber`, `green`, `purple`, `red`, etc.).
- `os`: optional list (`linux`, `macos`/`darwin`, `windows`, `freebsd`, `bsd`, `other`); empty = all OSes (WIT `sbm:app/types.os` uses `darwin`).
- `hosts`: optional list (`"app"`, `"monitor"`). Built-in `plugins/*` declare `["app", "monitor"]`; Monitor desk apps under `monitor/apps/*` declare `["monitor"]`. Empty or omitted keeps backward compatibility.
- `cardSlot`: optional host card slot where `ui.card` blends inline on `ServerDetailPage`:
  - `"compute"`, `"storage"`, `"network"`, `"hardware"`, `"system"` — embeds inline inside that native server detail card (users can still override per plugin to `inline`, `card`, or `hidden`).
  - `"card"` or omitted — renders as a standalone card on `ServerDetailPage`.

Export `sbm:app/ui@0.1.0` in `wit/<name>.wit` and import only the host interfaces your plugin needs (matching `manifest.json` `permissions`):

```wit
package acme:demo@0.1.0;

world demo {
  import sbm:app/host@0.1.0;
  import sbm:app/shell@0.1.0;
  import sbm:app/metrics@0.1.0;
  import sbm:app/store@0.1.0;
  export sbm:app/ui@0.1.0;
  // Optional:
  // export sbm:app/probes@0.1.0;
  // export sbm:app/hooks@0.1.0;
}
```

Do not duplicate `app.wit` by hand; pass both the shared WIT directory and your plugin's own `wit` directory to `wit_bindgen::generate!`, e.g. `path: ["../../crates/sbm_app_runtime/wit", "wit"]` (and include `../../crates/sbm_app_runtime/wit-monitor` when using `sbm:monitor/*`).

### 3. Build native declarative UI with `sbm_plugin_sdk`

Depend on `sbm_plugin_sdk` (zero host crate dependencies) so the plugin renders natively with Flutter (`fl_lib` / Bento cards / full-page slivers) and Monitor's `desk/lk` UI:

- **`ui.spec()` -> `UiSpec` JSON**: declares `initial_state`, `derived` (0 ms client-side `Search`/`FilterEq`/`Sort`/`Count`/`Sum`/`FindBy` DAG), `root` (`UiNode` tree), named `sheets`, `pages`, `header_actions`, `fab`, `init_action`, `refresh_action`, and optional `poll` (`UiPollSpec { interval_ms, action }`).
- **`ui.action(action_id, payload)` -> `UiActionResult` JSON**: executes remote server/store mutations and returns a sparse `patch` + optional `effects` (`Toast`, `OpenSheet`, `CloseSheet`, `PushPage`, `PopPage`, `Copy`, `Trigger`, `RunJob`).
- **`ui.card()` -> `UiNode` JSON**: compact summary shown on `ServerDetailPage` (return `UiNode::Hidden` when the server lacks the relevant hardware/tool so no empty card flashes).

Critical UI rules enforced by the runtime (`crates/sbm_app_runtime/src/ui.rs`):

- **Never duplicate derived IDs in `initial_state`**: any key produced by `UiSpec.derived` must NOT also appear in `initial_state` (the validator rejects collisions).
- **Respect the 64-key state cap** (`MAX_STORE_KEYS = 64`): encode related tri-state flags (e.g. `"loading" | "ready" | "readonly" | "missing"`) in one state key instead of multiple booleans.
- **Blocking states use centered `UiNode::Empty`**: for missing tools, unsupported platforms, or `Root required` unlock prompts, render a trailing `UiNode::Empty` with `subtitle` + `action_label` + `action` (renders vertically centered via `SliverFillRemaining`), not a top `UiNode::Banner`.
- **Use `UiNode::ItemList` / `UiNode::DataTable` for long lists**: the App automatically virtualizes them into full-page slivers (`SliverCard` + `SliverList`/`SliverFixedExtentList`) with zero nested scroll caps.
- **Single-select filter bars**: use `UiNode::ChipGroup` (`multi: false`), which maps to `fl_lib` `SegmentedTabs`.
- **Keep `spec()` fast and non-blocking**: return a lightweight initial shell immediately and load remote shell/tool data via `.init_action("refresh")` (and `.refresh_action("refresh")` for pull-to-refresh) so opening the sub-page never stalls navigation.
- **Persistent state**: use `sbm_plugin_sdk::define_store!` over `sbm:app/store` (bucketed persistent KV isolated per plugin/server — SQLite on Monitor, per-plugin/server JSON files on App, isolated from host secrets). Never cache secrets in store or UI state.
- **Zero-fork shell scripts**: prefer `sbm:app/probes` (`read-files`) or pure POSIX `sh` (`PATH="$PATH:/usr/sbin:/sbin"`) over assuming optional binaries exist; always check exit status and handle missing tools gracefully.

### 4. Build, test, and hot-reload

Check the crate compiles cleanly for Wasm and passes host unit tests (put pure parsers in `src/model.rs` so `cargo test` runs natively on host):

```sh
cargo test --manifest-path ./my-plugin/Cargo.toml
cargo clippy --manifest-path ./my-plugin/Cargo.toml --target wasm32-wasip2 -- -D warnings
```

Package into `.fsba`:

```sh
python3 scripts/plugin-dev.py pack --build ./my-plugin -o my-plugin.fsba
```

Live hot reload to a running mobile or desktop ServerBox app (enable the dev server via **Plugins → Reload** to get `--url` and `--token`):

```sh
python3 scripts/plugin-dev.py watch --url http://<host>:<port> --token <hex> --build ./my-plugin
```

For first-party bundled plugins inside `plugins/`:
1. Register `(id, version, assetPath)` in `lib/core/plugin/plugin_bundled.dart` (`kBundledPlugins`).
2. Whenever modifying an already-shipped bundled plugin, bump its semver in `manifest.json`, `Cargo.toml`, `Cargo.lock`, and `lib/core/plugin/plugin_bundled.dart` (the seeder compares `def.version > installedVersion`).
3. Rebuild all bundled `.fsba` assets into `assets/plugins/`:

```sh
python3 scripts/plugin-dev.py build-bundled
```

## Reference

Read `references/manifest-and-wit.md` for the complete `manifest.json` schema, permission table, WIT interface summary, `UiNode` / `UiActionSpec` catalog, and package limits.
