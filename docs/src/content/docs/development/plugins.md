---
title: Developing Plugins
description: Build, hot-reload, and package cross-platform WebAssembly (.fsba) plugins for ServerBox App and Monitor
---

ServerBox plugins are **WebAssembly Component Model** packages (`.fsba`, gzipped tar) compiled for `wasm32-wasip2`. One package runs in both the Flutter App (macOS, Linux, Windows, Android via Cranelift; iOS via Wasmtime Pulley64 bytecode) and [ServerBox Monitor](/docs/advanced/monitor-agent/).

For custom web-only iframe apps on Monitor's desktop panel, see [Developing Desk Apps](/docs/development/desk-apps/).

## Project structure

Every first-party plugin under [`plugins/`](https://github.com/lollipopkit/ServerBox/tree/main/plugins) follows the same standalone layout:

```text
my-plugin/
  manifest.json      metadata, permissions, os, cardSlot
  Cargo.toml         standalone crate (`crate-type = ["cdylib", "rlib"]`)
  wit/my_plugin.wit  WIT world importing `sbm:app/imports@0.1.0`
  src/lib.rs         Wasm exports (`ui`, optional `probes` / `hooks` / `api` / `jobs`)
  src/model.rs       pure parsers tested natively with `cargo test`
```

## Manifest (`manifest.json`)

```json
{
  "publisher": "acme",
  "name": "sensors",
  "version": "0.1.0",
  "api": 2,
  "kind": "wasm",
  "title": { "en": "Sensors", "zh": "传感器" },
  "description": { "en": "Hardware temperatures and fan speeds." },
  "glyph": "thermostat",
  "tone": "amber",
  "permissions": ["process", "metrics"],
  "os": ["linux", "windows"],
  "hosts": ["app", "monitor"],
  "cardSlot": "hardware"
}
```

| Field | Rules |
|---|---|
| `publisher`, `name` | Lowercase `[a-z][a-z0-9_]*` (publisher 2–24 chars, name 1–24 chars). ID is `<publisher>.<name>`. `"serverbox"` is reserved for signed first-party packages. |
| `version` | Semver string (1–64 chars). |
| `api`, `kind` | Must be `2` and `"wasm"`. |
| `title`, `description` | Plain string or locale map (`{"en": "...", "zh": "..."}`). |
| `glyph`, `tone` | Material icon key and semantic tone (`teal`, `sky`, `amber`, `green`, `purple`, `red`, etc.). |
| `permissions` | Allowlisted capabilities: `status`, `metrics`, `process`, `root`, `network`, `notifications`, `background`, `providers`. |
| `os` | Optional target OS filter (`linux`, `macos`, `darwin`, `windows`, `freebsd`, `bsd`, `other`); empty = all OSes. |
| `hosts` | Optional target host runtimes (`"app"`, `"monitor"`). Empty or omitted keeps backward compatibility (inferred as `["monitor"]` for `"web"`, or both for `"wasm"`). |
| `cardSlot` | Optional server-detail placement: `"compute"`, `"storage"`, `"network"`, `"hardware"`, `"system"`, or `"card"` (standalone). |

## WIT contracts (`sbm:app@0.1.0` & `sbm:monitor@0.1.0`)

The shared contracts live in `crates/sbm_app_runtime/wit/app.wit` and `crates/sbm_app_runtime/wit-monitor/monitor.wit`:

- **Cross-client (`sbm:app@0.1.0`)** — supported in both App (including SSH-only servers) and Monitor:
  - Shared types (`use sbm:app/types@0.1.0.{...}`): `error`, `os`, `output`.
  - Imports (`include sbm:app/imports@0.1.0`): `host` (`log`), `shell` (`exec`), `root` (`exec`), `http` (`fetch`), `job` (`line`, `run`, `run-root`), `metrics` (`publish`, `query-latest`, `query-series`), and `store` (isolated bucketed persistent KV with TTL and quotas — SQLite on Monitor, per-plugin/server files on App).
  - Exports: `sbm:app/ui@0.1.0` (`spec`, `action`, `card`), `sbm:app/probes@0.1.0` (`spec`, `parse`), `sbm:app/hooks@0.1.0` (`subscribed`, `on-event`), plus optional plugin-named `api` / `jobs`.
- **Monitor-only (`sbm:monitor@0.1.0`)**: `agent`, streaming/download `http`, persistent `series`, `notify`, `schedule`, and `background` export.

Install-time import checking enforces that components importing `sbm:app/shell`, `sbm:app/root`, `sbm:app/http`, `sbm:monitor/http`, `sbm:monitor/notify`, `sbm:monitor/schedule`, or exporting `sbm:monitor/background` declare the matching permission in `manifest.json`.

```wit
package acme:sensors@0.1.0;

world sensors {
  import sbm:app/host@0.1.0;
  import sbm:app/shell@0.1.0;
  import sbm:app/metrics@0.1.0;
  import sbm:app/store@0.1.0;
  export sbm:app/ui@0.1.0;
  export sbm:app/probes@0.1.0;
}
```

## Declarative native UI (`sbm_plugin_sdk`)

Depend on `crates/sbm_plugin_sdk` (zero host dependencies) to return typed `UiSpec`, `UiActionResult`, and `UiNode` JSON:

- **`ui.spec()`** returns a `UiSpec` with `initial_state` (`MAX_STORE_KEYS = 64`), `derived` (0 ms client-side `Search`/`FilterEq`/`Sort`/`Count`/`Sum`/`FindBy` DAG — derived IDs must not collide with `initial_state` keys), `root`, `sheets`, `pages`, `header_actions`, `fab`, `init_action`, `refresh_action`, and optional `poll` (`UiPollSpec { interval_ms, action }`).
- **`ui.action(action_id, payload)`** executes remote work and returns a sparse state `patch` plus `effects` (`Toast`, `OpenSheet`, `CloseSheet`, `PushPage`, `PopPage`, `Copy`, `Trigger`, `RunJob`).
- **`ui.card()`** returns a compact `UiNode` summary for `ServerDetailPage` (return `UiNode::Hidden` when unsupported or empty).
- Use `UiNode::ItemList` or `UiNode::DataTable` for long lists — the Flutter App virtualizes them directly into full-page slivers without nested scroll caps.
- Use trailing `UiNode::Empty` (with `subtitle`, `action_label`, and `action`) for blocking states such as missing tools or `Root required` prompts so the host centers them cleanly.
- Use `sbm_plugin_sdk::define_store!` for typed default-bucket and named-bucket access over `sbm:app/store`.

## Build, test, package, and hot reload

Ensure the `wasm32-wasip2` target is installed (`rustup target add wasm32-wasip2`), then:

```sh
# Unit tests on host + Wasm clippy
cargo test --manifest-path ./my-plugin/Cargo.toml
cargo clippy --manifest-path ./my-plugin/Cargo.toml --target wasm32-wasip2 -- -D warnings

# Build and package .fsba
python3 scripts/plugin-dev.py pack --build ./my-plugin -o my-plugin.fsba

# Watch source files, rebuild, push live hot reload, and stream logs to a running App
python3 scripts/plugin-dev.py watch --url http://<host>:<port> --token <hex> --build ./my-plugin
```

To rebuild and verify first-party plugins (`assets/plugins/`) and Monitor desk apps (`store/desk/`) inside the pinned containers against their committed `SIGNATURE` files:

```sh
python3 scripts/plugin-dev.py build-bundled --docker
python3 scripts/plugin-dev.py build-desk --docker
```

First-party signatures are computed offline via `--emit-listings` and `sign-listings` so the signing key never enters build containers or CI.

AI coding agents can install the built-in `serverbox-plugin` skill directly from this repository (`npx skills add lollipopkit/ServerBox`) for a complete authoring checklist.
