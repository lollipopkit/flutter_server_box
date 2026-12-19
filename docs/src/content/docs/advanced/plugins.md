---
title: Plugins
description: Install, manage, and customize WebAssembly (.fsba) plugins in ServerBox
---

ServerBox includes a unified **WebAssembly Component Model** plugin system (`.fsba`) shared between the Flutter App and [ServerBox Monitor](/docs/advanced/monitor-agent/).

Plugins execute inside a sandboxed `wasmtime` runtime — using Cranelift on macOS, Linux, Windows, and Android, and the Pulley64 bytecode interpreter on iOS (no JIT, no downloaded native binaries). Plugins exporting the declarative `sbm:app/ui@0.1.0` interface render directly with native Flutter widgets in the App and native `desk/lk` components in Monitor.

## Built-in plugins

ServerBox ships with 12 first-party plugins installed on first launch:

| Plugin | ID | Default detail slot | Purpose |
|---|---|---|---|
| Cron Tasks | `serverbox.cron` | `system` | Manage crontab entries and schedules |
| Users & Groups | `serverbox.users` | `system` | Inspect system users, groups, and sudoers |
| Services | `serverbox.services` | `system` | Control `systemd`, `Procd`, and `OpenRC` services and inspect logs |
| Firewall | `serverbox.firewall` | `network` | Manage `ufw` and `firewalld` rules |
| Storage | `serverbox.storage` | `storage` | Inspect block devices, S.M.A.R.T., RAID (`mdadm`), and ZFS |
| Sensors | `serverbox.sensors` | `hardware` | Hardware temperatures, fan speeds, voltages, and power (`lm-sensors`, sysfs, WMI) |
| GPU | `serverbox.gpu` | `hardware` | NVIDIA, AMD, and Intel GPU utilization, VRAM, and thermals |
| Battery | `serverbox.battery` | `hardware` | Laptop and UPS battery health and charge state |
| File Shares | `serverbox.shares` | `storage` | Manage SMB and NFS exports |
| iPerf | `serverbox.iperf` | `network` | Run `iperf3` throughput tests |
| Processes | `serverbox.process` | `compute` | Search, sort, and signal live processes |
| Benchmark | `serverbox.benchmark` | `system` | Run server CPU, disk, and network benchmarks |

Built-in plugins can be disabled or removed at any time. Removing a built-in plugin records your choice so future launches will not reinstall it automatically.

## Installing plugins

Open **Plugins** in the app to install from:

- **Catalog**: browse published `.fsba` packages.
- **Install from URL**: fetch a `.fsba` archive over HTTPS.
- **Install `.fsba`**: pick a local package file from your device.
- **Mount Dev Folder**: mount an unpacked plugin folder directly for local development with live hot reload (desktop) or push updates over LAN via the built-in Dev Server (mobile and desktop).

## Permissions and security

Every plugin declares the capabilities it needs in `manifest.json`. The runtime verifies imported WIT interfaces against declared permissions at install time and requires your explicit approval before granting new or escalated permissions.

| Permission | Allows |
|---|---|
| `status` | Reading host `core.*` telemetry metrics |
| `metrics` | Publishing custom `plugin.<id>.*` metrics |
| `process` | Running shell commands as the target server account |
| `root` | Running commands as `root` with host-confirmed sudo prompts |
| `network` | Making outbound HTTP/HTTPS requests |
| `notifications` | Sending structured notifications (Monitor) |
| `background` | Registering periodic watches and calendar schedules (Monitor) |
| `providers` | Accessing Monitor AI Agent providers and endpoints |

- Plugins never receive raw SSH private keys, SSH passwords, sudo passwords, or LK Cloud tokens.
- Root actions always prompt through the host sudo dialog; the plugin never sees the password.
- Persistent plugin data lives in an isolated bucketed KV store (`sbm:app/store`) with a hard byte quota (SQLite on Monitor, per-plugin/server files on the Flutter App).

## Server detail card blending and quick picker

Plugins that export `ui.card` surface live summaries directly on each server's detail page. On the **Plugins** page, you can customize each plugin's placement:

- **Inline**: blends the summary directly inside the matching native host card (`compute`, `storage`, `network`, `hardware`, or `system`).
- **Card**: renders as its own standalone card on the server detail page.
- **Hide**: keeps the plugin accessible from the action bar without showing a summary on the detail page.

On mobile server detail pages, tap the plugins button on the floating bottom action bar to open the plugin picker sheet, which supports instant search (by title, ID, or description) and sorting by **Frequent**, **Installed**, or **Name** (ascending or descending).

## Developing plugins

See [Developing Plugins](/docs/development/plugins/) to build, hot-reload, and package your own `.fsba` plugin.
