# CLAUDE.md

Flutter app for managing servers, in a Rust workspace monorepo. Feature notes live in `CLAUDE.md` files next to the code (listed at the end).

## Commands

`make help` lists everything: `make deps`, `make run`, `make analyze`, `make gen` (build_runner + gen-l10n), `make build PLATFORM=<android|ios|macos|linux|windows>`, `make monitor-dev` (API :3770 + panel :3000).

### Development

- **The app is usually already running from the user's IDE — do not start a second `flutter run`.** Use the dart MCP server: `dtd` → `listDtdUris` → `connect` → `hot_reload` (`hot_restart` for anything before `runApp`).
- `dart run build_runner build` after changing an annotated model (freezed, json_serializable, hive, riverpod). A stale build cache **hangs** silently: `make gen-build-clean`; a killed run leaves `.dart_tool/build/lock/build_runner.lock`.
- `flutter run --release -PallowDebugReleaseSigning=true` — local Android release checks only.

### Testing

- `flutter test --timeout 30s` (`make test-one TEST=...`), `cargo test --workspace`.
- CI runs Rust tests with `cargo nextest run`, a process per test: a `static` lock serializes nothing between tests, so what one guards beyond the process (a port, a fixed path) is a test group in `.config/nextest.toml`.
- Kotlin: from `android/`, `./gradlew :app:testDebugUnitTest -x :app:compileFlutterBuildDebug`.
- `test/unit/` is split by **feature** (`ssh/`, `terminal/`, `file/`, `server/`, `virt/`, `monitor/`, …); `store/` is storage infrastructure, `app/` what belongs to no feature. Helpers: `test/helpers/`.
- Opt-in e2e, skipped when unset: `SBM_E2E_SSH_HOST` in `.env` + `cargo test -p sbm_parser --test ssh_e2e -- --ignored` (libvirt: `-p sbm_virt`); a unit's log read as accounts with and without journal access: `scripts/service-log-e2e.sh` (a privileged systemd container); post-quantum SSH (`mlkem768x25519-sha256` + `ssh-mldsa44-ed25519` + certs) against OpenSSH 10.6p2: `scripts/ssh-pqc-e2e.sh` (builds the Alpine image, sets `SBM_E2E_SSH_PQC=1` and runs `test/e2e/ssh_pqc_openssh106_e2e_test.dart`); a container action with no runtime: `SBM_E2E_NO_RUNTIME=1` and a `PATH` without docker/podman, `cargo test --test containers_api --test mcp_api` in `monitor/`; RDP: `SBM_E2E_RDP_{HOST,PORT,USER,PASSWORD}` + `cargo test -p sbm_ffi --lib rdp_e2e -- --ignored` (an alpine `xrdp xorgxrdp` container serves); `flutter test test/e2e/app_mcp_real_test.dart` (the app's MCP server over real SSH, through `$SSH_AUTH_SOCK`'s agent); `flutter test test/e2e/virt_real_test.dart` (variables in its header; dartssh2 has no ssh-agent, so use `SBM_E2E_SSH_IDENTITY` or `SBM_E2E_SSH_KEY_PASSPHRASE`).
- Backups and chats end to end, each starting what it needs on loopback: `scripts/monitor-backup-e2e.sh` (the agent's, rclone + nginx WebDAV, Go's age), `scripts/app-backup-e2e.sh` (the app's sync to WebDAV, the `age` CLI), `scripts/agent-chat-encryption-e2e.sh OLD NEW` (Agent mode's chats encrypted in place, an older agent binary then this one). A test that sets up `TestWidgetsFlutterBinding` and makes real HTTP requests clears `HttpOverrides.global`: the binding answers every request 400.
- Widget tests whose tree writes a store: `openTestDb()` in `setUp`, `SqliteDb.close` in `tearDown`, the store's `forTest()` — many widgets persist on their own, and a real file write in fake-async hangs.
- **UI text in a test comes from the localization**, never a copied string: the instance the code reads (`l10n`, `libL10n`), else `AppLocalizationsEn()` / `LibLocalizationsEn()` / `LlmLocalizationsEn()`; panel: `get(LL).key()`. A message embedded in a longer text: `startOf` (`test/helpers/l10n.dart`). Server output and fixture data stay literal.
- Breakpoints: size `tester.view.physicalSize` + `devicePixelRatio`. `pumpAndSettle` never returns with a text field; use `pump(duration)`.

### CI

- `iOS Linux engine`, `macOS build`, `Windows build` (`analysis.yml`) are manual: `gh workflow run analysis.yml --ref <branch>`, and wait before marking a PR ready. Otherwise say in the PR they were not needed.
  - iOS: `ios/`, `third_party/`, `crates/sbm_ffi/`, `packages/{fl_tty,fl_pi_llm}`, `plain_notification_token`, `watch_connectivity`.
  - macOS / Windows: `macos/`, `windows/`, `hook/`, `crates/`, `Cargo.{toml,lock}`, `packages/{fl_tty,fl_pi_llm}`.
  - All three: `pubspec.{yaml,lock}`, `.github/actions/`, `analysis.yml`. Not on its own: `lib/`, `test/`, a pure-Dart submodule bump, a `pubspec` change that only names a pure-Dart package already in the lock (the lock's diff is `transitive` → `direct main`, no version or package change).
- A pull request runs only the tests its change reaches (`scripts/ci/plan_tests.py`): Dart test files whose own imports (not `flutter_test_config.dart`'s) reach a changed file, the ones loading `sbm_ffi` for a Rust change, the ones naming a changed fixture path; Rust workspace packages holding a change and their dependents. Main runs all of them, and the Dart shards are split by main's per-file timings. A test that reads a file without naming its path in a string literal may be missed.
- Caches save from main only. A job's own `cargo` uses `Swatinem/rust-cache`; `flutter build`/`test` build `sbm_ffi` through the hook into `.dart_tool/hooks_runner` (env allowlist: no `RUSTC_WRAPPER`/`RUSTUP_TOOLCHAIN`), cached by `.github/actions/build-hook-cache`.

### Rust / FFI

- FFI tests load the `sbm_ffi` that `flutter test`'s build hook puts in `build/native_assets/<os>/` (`test/helpers/rust_lib_helper.dart`; `target/debug` as a fallback). `cargo build -p sbm_ffi` after codegen.
- `flutter_rust_bridge_codegen generate` after changing `crates/sbm_ffi/src/api` (output `lib/src/rust/`, never edit). **Never run `flutter_rust_bridge_codegen integrate`.**
- `flutter_rust_bridge` in `pubspec.yaml` and `crates/sbm_ffi/Cargo.toml` must equal the codegen version, or `RustLib.init` fails. A bump is both manifests + `cargo install flutter_rust_bridge_codegen --version <v>` + regenerate.
- `crates/sbm_ffi/rust-toolchain.toml` lists every shipped target (a missing one silently builds for the host). Rust is built by `hook/build.dart`.

## Architecture

- **Rust owns what is said to a server; each client owns its state and UI.** Every command, its parser and its model live in Rust (`sbm_parser` and the crates split from it); the app calls them over FFI (`sbm_ffi`), the panel through the agent. Dart and Svelte never build a command or parse output. New features start in Rust. Exceptions: HTTP JSON clients (PVE API) and live protocols (tmux control mode). Worked example: system users (`sbm_parser::users`, `sbm_ffi::api::users`, Dart `UserManager`). Large models are FRB mirrors of `sbm_parser` types (`sbm_ffi::api::firewall`).
- `crates/sbm_parser/` — status command manifest, scripts, parsers (pure, raw counters; rates stay with the caller), locked by `tests/dart_compat.rs` / `script_compat.rs`. Porting: move a module's Dart tests to Rust first, delete the Dart side only once the FFI result matches. `ProcKill` checks a PID against the process table's `START_ID`.
- `crates/sbm_virt/` — one virtualization model for libvirt (pure command layer) and the PVE API client (session, TOTP, tickets, pinning, console; over a stream the caller dials: `TcpDial` agent, `LoopbackDial` app).
- `crates/sbm_mcp/` — the one MCP server: protocol (`serve`), transport checks, `sbt_` tokens (BLAKE3), `Scope`/`CommandPolicy` (over `packages/cmd_rules`, the command rules submodule fl_pi_llm also takes, `[patch]`ed to it in `Cargo.toml`), the tool catalog, and `machine` (processes, services, containers, tmux, `run_command`, the actions) over a `Machine` trait. The monitor implements it here (`api::machine::Here`, also behind its own routes); the app through `sbm_ffi::api::app_mcp`, whose `run` callback is `ServerNotifier`'s unattended exec.
- `crates/sbm_redfish/` — the BMC client; app via `sbm_ffi::api::bmc`. Also decides PVE certificate pins (`certPinAccepts`); pins are SHA-256 lowercase hex.
- **LK Cloud** (the lollipopkit account: IdP Rauthy at auth.lolli.tech, client `serverbox`; homebase at api.lolli.tech) is one Rust crate, fl_lib's `fl_lkc` (`packages/fl_lib/rust/lkc`): the app's `LkcClient` (`lib/core/lkc.dart`, `Lkc.enabled`) signs in in the browser and hands the tokens to its `LkcSession` over FFI; the agent signs in with a device code (`monitor/src/lkc.rs`, its own row). **Never refresh before the access token's last 45 s** (`fl_lkc::REFRESH_WINDOW`): Rauthy takes an earlier refresh for a leak and ends every session of the person; a refresh the IdP refuses because the token is gone (Rauthy never says `invalid_grant`: its own words are `fl_lkc::GONE`), or whose answer is lost after it was sent (the token may be spent), signs out; one that never left, a clock off or a user disabled for now keeps the session (the app also on homebase's `perm`; the agent does not trust its clock with that). Backup sync to it is fl_lib's `LkcRemoteStorage` (every write conditional; a lost race merges again) plus `lib/core/sync/lkc.dart` (live while in the foreground; theme packages kept apart as `blob-<random>.age`, removed only when neither the backup nor a version kept of it names them). `cargo run -p fl_lkc --example device_sign_in` / `sync_e2e` (in `packages/fl_lib/rust`) sign in for real.
- Theme packages (`.fsbt`) and the theme store are read and checked in Rust, in fl_lib: `packages/fl_lib/rust/theme` (`fl_theme`, its own Cargo workspace), which the agent depends on by path and the app reaches through fl_lib's build hook. Flutter tests load `build/native_assets/<os>/libfl_lib_ffi.*`, which fl_lib's build hook writes (`test/flutter_test_config.dart`).
- `crates/sbm_ffi/` — FRB bindings. `crates/sbm_native/` — native sampler, monitor only.
- `monitor/` — the agent (Rust + Svelte panel), see `monitor/CLAUDE.md`. `monitor/sdk/`: what installed desk apps use: `serverbox-desk` (the bridge client, on npm; Apache-2.0 for closed third-party apps; it also puts the desk's design system, served by the agent, on the app's page) and a template. Machine pages are listed as `features` in `/capabilities`.
- `lib/core/` utilities, `lib/view/` UI, `lib/data/{model,provider,store}/`, `lib/src/rust/` generated, `lib/hive/` legacy adapters for `HiveImport` only (TODO: remove).
- `packages/` — Dart forks as submodules (dartssh2, xterm, fl_lib, fl_build, …) and the in-repo `webui`. `packages/fl_tty` — the shell on this device, shared with LLMBox: pty, rootfs (`Rootfs`, manifest), proot (Android) and iul (iOS, `packages/fl_tty/third_party/iul`), all built by its hook; ServerBox sets it up in `lib/core/tty.dart` and names the device in `lib/core/local/device.dart`. `third_party/` — `ironrdp`. `website/` — Svelte + bun.
- `third_party/ironrdp` is upstream IronRDP's **main** plus ServerBox's commits (branch `serverbox`, squash-merged; the commits live on the latest `patches/upstream-<sha>` tag); `sbm_ffi` takes every IronRDP crate from it by path, on ring. Following upstream: branch from upstream main, `git cherry-pick $(git rev-list --reverse --first-parent --no-merges <old upstream sha>..<tag>)`, `git merge -s ours origin/serverbox` (so the squash merges without a force push), tag `patches/upstream-<sha>`. Certificate pinning is `sbm_ffi`.s, on upstream.s validation callback; accepted advisories: `.cargo/audit.toml`. A ServerBox commit squash-merged onto `serverbox` between upstream follows: cherry-pick it onto the latest tag and tag that `patches/upstream-<sha>-<n>` (tags are never moved: no force push).
- **The Agent is `packages/fl_pi_llm`** (submodule shared with LLMBox and the monitor, its own Cargo workspace; PR changes there). Memory, skills and MCP tools are its Rust (`rust/src/{memory,skills,mcp}.rs`); `ui` keeps files, fetching and the mcp_dart client. This app hooks in at `lib/view/agent/` (`LlmHost`, `AgentTools`, the screen it opens pages on), with `AgentScope`/`TerminalHosts`/`AgentChats` in `lib/data/provider/ai/agent_scope.dart`. `.claude/skills/serverbox-help` ships as assets: a new file needs its directory in `pubspec.yaml`, and its docs links must exist (`builtin_skill_test.dart`). Tests load `build/native_assets/<os>/libfl_pi_llm.*`.
- Themes are fl_lib's (`package:fl_lib/theme.dart`); this app describes itself in `lib/core/service/theme_host.dart`. `SettingStore` keys are fixed — renaming one loses it. `store/` is the official theme repository (and `store/apps/`, the Monitor's web apps: the `serverbox-webapp` skill) (details: `docs/src/content/docs/development/themes.md`, the `serverbox-theme` skill); no store theme is bundled in the app (a committed `.fsbt` is a binary git cannot diff).
- `lollipopkit/shellbox-rootfs` is not a submodule: fl_tty reads its signed manifest (`packages/fl_tty/assets/rootfs_manifest.json` offline, URL and key `RootfsManifestConfig.shellbox`, verified by `RootfsManifestTrust`).
- `sbm_parser::script::SCRIPT_VERSION` must increase whenever the generated status script changes (filenames `srvboxm_v<N>.{sh,ps1}` derive from it).
- **A breaking change to the agent API raises `sbm_parser::protocol::PROTOCOL`**: the agent keeps answering a client at the previous one; the app reads no agent below `MIN_AGENT_PROTOCOL` and asks for an update instead (`monitor/CLAUDE.md`).

### Connection methods

A server is reached over SSH, the Monitor (HTTP), both, or is this device (`Spi.local`).

- **A feature SSH supports must also work over Monitor HTTP**: build both paths (in the Monitor first when it lacks the endpoint); a gap is a TODO. Open gap: libvirt disk image upload (needs `byteStream`, SSH-only).
- `Spix.transport` picks the lead (SSH when both, unless `preferredTransport`); `Spix.fallbackTransport` is the other. At least one is required (DB `CHECK`).
- **`ServerNotifier.ensureExec()` is the one place a command reaches a server**, falling back to the other transport; a monitor-only server never uses sshd. `ensureShellClient()` is SSH-only.
- **`ServerTcpDialer` is the one place a TCP connection from the server's side is made** (SSH direct-tcpip, the agent's `/stream/ws`, or local).
- A long-lived user of an agent (status poll, Monitor tab, web apps, files, Agent tasks, tunnels, forwards) holds the server's shared client through `MonitorClientLease` (one sign-in per agent); a provider that polls one goes through `AgentPoll` (one read at a time, none in the background).
- Ask `ServerCapabilities`, never the transport (both transports answer the union: `byteStream` for SFTP/forwards, `tcpRelay` for remote desktop/PVE); the agent itself is `Spix.monitor`.
- SSH is direct, jump server or `ProxyCommand` (`genClient`); host keys are always verified.

## Rules

- **Never run code formatters.**
- **Never classify errors by matching error strings** (`e.toString().contains(...)`, regexes on exception text, or `Result<_, String>` across FFI when Dart branches on the failure). Expose typed FRB error enums from `crates/sbm_ffi/src/api/` (`MoshBridgeError`, `RemoteDesktopBridgeError`, `MuxError`, …) and typed Dart `Err<T>` / `Exception` / OS error codes (`osError?.errorCode`, `PathAccessException`), matching exhaustively by type (`lib/data/model/app/error.dart`). Text matching is permitted only for unstructured external CLI stdout/stderr (e.g. remote shell or `ProxyCommand` stderr) when no structured status code exists.
- **No copy that narrates the interface** (the app, the panel, the website): nothing saying what a control does once used, where something loads from, or what a preview leaves out ("the video plays from YouTube once you start it"). The interface shows it.
- Names come in through `use`, never as long paths inline: `use crate::api::json::{Json, Max};` then `Json<T, Max<N>>`, not `crate::api::json::Json<T, crate::api::json::Max<N>>`.
- Git LFS holds images, fonts, `.fsbt` and PDFs under `monitor/`, `docs/`, `website/`, `store/` only: F-Droid clones without LFS, so nothing the app's build or `fastlane/` reads goes there (`.gitattributes`). `scripts/check-lfs.sh` fails a build that finds a pointer.
- Never hand-edit `*.g.dart` / `*.freezed.dart`. `flutter gen-l10n` after ARB edits; check `libL10n` (fl_lib) first.
- **Always load and follow the `fl-lib` skill (`packages/fl_lib/skills/fl-lib/SKILL.md`) before creating or modifying any Flutter UI, forms, sheets, navigation, storage, sync, or theming.** Prefer `fl_lib` components (`SegmentedTabs`, `ContextMenuButton`/`.onSecondary`, `CardX`, `Btn.*`, `Btnx.cancelOk`, `Input`, `TipText`, `CustomAppBar`, `context.showSheet`, `DisposeWith`, `ListTile` under `ListTileTheme`) over raw Material widgets.
- **Reuse existing components before writing new ones**: before building any UI widget, helper, or layout pattern, search `lib/view/widget/`, sibling feature folders, and `packages/fl_lib/lib/src/view/widget/` (e.g. `SearchPill`, `TagSwitcher`/`ChoiceChipX`, `GroupTitle`, `SettingsGroup`, `ServerSideTile`/`StatusSideTile`, `SideBarList`/`SideBarTile`, `Hover`, `CardX`, `MasonryList`). Extend a shared widget rather than implementing a parallel copy.
- GetIt for stores and services. Split UI into build / actions / utils with `extension on`.
- **In `lib/`, a page is `AppRoute.go`, `AppPageRoute` or `AppPage` (fl_lib), never a bare `MaterialPageRoute` / `MaterialPage`**: a predictive back (Android, and the iOS/macOS edge swipe) pops every route current in its own navigator, and only these leave it to the page on screen. Navigators side by side or kept alive while hidden (tabs, workspace panes) sit under a `BackScope(enabled:)` saying which one back is for.
- **A pushed page keeps a way back at every width.** A page that draws no bar in some layout decides by the route it is on (`ModalRoute.canPopOf`), never by the width: the window changes after the push (rotation, Stage Manager). `test/widget/pushed_page_way_back_test.dart` pushes every route that takes no arguments narrow, wide and widened; a new one is listed there. A `route` nothing pushes is not declared.

### Storage (`lib/data/store/CLAUDE.md` before any change)

- One encrypted SQLite file; Drift owns the DDL, queries are hand-written and synchronous. Ids as keys, never names; lists/maps are child tables; enums by name.
- **A schema step is three edits** (the class, `SchemaVersion.current`, `kSchemaMigrations`) plus a permanent test fed by data the previous release wrote; never regenerate a fixture to pass.
- **The log syncs are fl_lib's engine** (`fl_sync_engine`: LK Cloud's log `lkcLog`, WebDAV/iCloud segments `fileLog`). What stays here is what ServerBox records: `SyncedStores` (the synced kv stores, the root tables), `ServerSyncRecords` (the entity tables, the kinds kept outside the stores, what an incoming op tells the app), `SyncCategory` (registered as fl_lib `SyncGroups`). Wire format, `sync_*` tables and `sync_state` keys are shared with every app on the engine.
- **A backup is an age file**, gzip inside. An export is sealed with the backup password (fl_lib `AgeCryptor`: passphrase mode, armored, `age -d` opens it). What syncs (the backup under the versioned name `Miscs.bakFileName`, the log, LK Cloud's theme packages) is sealed to the remote's sync key (fl_lib `SyncKeyring`), whose `identity.age` is the one file sealed with the password; **a password that does not open it syncs nothing there** (`SyncPasswordMismatch`), and a change seals only that file again. A build that cannot read a format must never see its file. `LKFL_ENC` (`Cryptor`) and the older names are read only (TODO: remove); `test/fixtures/backup/` holds one backup in every envelope, never regenerated.

### Tabs

- **A tab's single column is the subject**; the list moves behind a bar button (`view/page/benchmark/tab.dart`).
- **A narrow (one-column) tab bar is a `SwitcherBar`** (fl_lib): a `SessionSwitcherLabel` left, `BarAction`s right (folded into ⋮ when short; `BarAction.listen` for live state; `.button()` for a wide pane's own header). It keeps clear of the iPadOS window controls; a hand-built top bar must wrap itself in `WindowControlsInset`. Wide two-pane layouts keep their own headers.
- `detailId` is null at the root; give `leading` where the back button has nowhere to go; no `ref.watch`/`ref.listen` in `detailBuilder`; the subject is a widget, not a route.
- `AppTab` is positional; index 7 stays in `_retiredIndices`.

### Sheets

- **No dialogs** (`showDialog`, `AlertDialog`): a question is a bottom sheet. fl_lib's `context.showSheet` (title / child / actions), `showInputSheet`, `showPwdSheet`, `showPickSheet` / `showPickSingleSheet`, `showErrSheet`, `showLoadingSheet`; a body of its own (its own surface and grip too) is `showResizableSheet`.
- `showSheet` uses the root navigator: close a sheet with `context.popSheet()` (from a page gone since too: it closes `SheetX.topSheet`) or a returning `Btn.ok`/`Btnx.cancelOk`, never `context.pop()`. `dismissible: false` holds against the barrier and a drag.
- **No sheet stands over a sheet: whatever is raised from one (`showSheet`, `showRowsSheet`, `showResizableSheet`, and what is built on them, `pickServer`) is its next page** (`SheetStack`, one route): `popSheet`, `context.pop`, a raw `Navigator.pop`, back and the barrier pop the top page; the grip's drag down closes every page when none holds. `dismissible: false` is per page. An answer comes once the sheet (or page) is gone, so a test pumps past the exit before awaiting it. What closes itself (a progress) closes by its own handle (`showSheet(onShown:)`, which takes that page only), never by `popSheet`. `showResizableSheet(standalone: true)` is the one way to a second sheet, for a case argued in a comment. Every kind answers once gone, with taps under it held until then.
- A sheet is as wide as the window up to 640 and as tall as its content up to 90% of what the keyboard leaves (`PromptSheet.restLimit`): a taller body scrolls itself.
- **Trap: `Btn.ok(onTap: f)`** and `Input.onSubmitted` in a sheet — `f` must pop. Greps: `rg -U 'showSheet[\s\S]*?context\.pop\(' lib`, `rg -n 'Btnx?\.\w+\(onTap:' lib`.
- **Trap: a page embedding `SSHPage`** inherits `PopScope(canPop: false)`; a plain `BackButton()` types Esc. Use `onPressed: () => context.pop()`.

## Feature notes

`crates/sbm_ffi/CLAUDE.md` (SSH crypto) · `ios/CLAUDE.md` · `macos/CLAUDE.md` · `android/CLAUDE.md` · `lib/data/store/CLAUDE.md` · `lib/data/model/file/CLAUDE.md` (SFTP/SCP) · `lib/data/model/server/benchmark/CLAUDE.md` · `lib/core/service/CLAUDE.md` (watch, home widgets) · `lib/view/page/monitor/settings/CLAUDE.md` · `monitor/CLAUDE.md` · `monitor/frontend/src/desk/CLAUDE.md` (the panel's desk). Monitor API and access: `docs/src/content/docs/development/monitor-agent.md`; desk apps: `docs/src/content/docs/development/desk-app-reference.md`.
