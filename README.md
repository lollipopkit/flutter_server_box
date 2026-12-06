English | [简体中文](README_zh.md)

<h2 align="center">Flutter Server Box</h2>

<div align="center">
  <a href="https://discord.gg/SsVNbRhK7w"><img alt="discord" src="https://img.shields.io/badge/Discord-lpkt-purple?logo=discord&logoColor=white"></a>
  <a href="https://qm.qq.com/q/daCGa7eShG"><img alt="qq" src="https://img.shields.io/badge/QQ-Group-pink?logo=qq&logoColor=white"></a>
  <a href="https://t.me/lpktg"><img alt="telegram" src="https://img.shields.io/badge/Telegram-lpktg-green?logo=telegram&logoColor=white"></a>
  <a href="https://lollipopkit.com/donate"><img alt="donate" src="https://img.shields.io/badge/donate-me-pink?logo=githubsponsors&logoColor=white"></a>
  <a href="https://x.com/lollipopkit"><img alt="x" src="https://img.shields.io/badge/Follow-@lollipopkit-black?logo=x&logoColor=white"></a>
</div>

<p align="center">
A Flutter+Rust project which provides charts to display Linux, Unix and Windows server status and tools to manage servers.
<br>
Read the <a href="https://serverbox.lollipopkit.com/docs/">documentation site</a> for user guides, architecture notes, and development instructions.
</p>

## Acknowledgements

Special thanks to <a href="https://github.com/TerminalStudio/dartssh2">dartssh2</a> & <a href="https://github.com/TerminalStudio/xterm.dart">xterm.dart</a>.
Thanks to my partner for their emotional and financial support.
Thanks to <a href="https://openai.com">OpenAI</a> for providing six months of ChatGPT Pro 20x subscription.

## Screenshots

<table>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/home.jpg?v=20261125" alt="Desktop server list"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/server-details.jpg?v=20261125" alt="Desktop server details"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/terminal.jpg?v=20261125" alt="Desktop terminal"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/files.jpg?v=20261125" alt="Desktop files"></td>
  </tr>
</table>

<table>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/home.jpg" alt="iPhone server list"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/server-details.jpg" alt="iPhone server details"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/terminal.jpg" alt="iPhone terminal"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/files.jpg" alt="iPhone files"></td>
  </tr>
</table>

<details>
<summary>More screenshots (Desktop, iPhone Duo, iPhone)</summary>
<br>

**Desktop**
<table>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/container.jpg?v=20261125" alt="Desktop containers"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/process.jpg?v=20261125" alt="Desktop processes"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/users.jpg?v=20261125" alt="Desktop users"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/agent.jpg?v=20261125" alt="Desktop Agent"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/settings.jpg?v=20261125" alt="Desktop themes and settings"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/more.jpg?v=20261125" alt="Desktop tools"></td>
  </tr>
</table>

**iPhone Duo**
<table>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/home.jpg" alt="iPhone Duo server list"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/server-details.jpg" alt="iPhone Duo server details"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/terminal.jpg" alt="iPhone Duo terminal"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/files.jpg" alt="iPhone Duo files"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/agent.jpg" alt="iPhone Duo Agent"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/settings.jpg" alt="iPhone Duo themes and settings"></td>
  </tr>
</table>

**iPhone**
<table>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/container.jpg" alt="iPhone containers"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/process.jpg" alt="iPhone processes"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/services.jpg" alt="iPhone services"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/users.jpg" alt="iPhone users"></td>
  </tr>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/agent.jpg" alt="iPhone Agent"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/bench.jpg" alt="iPhone benchmark"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/virt.jpg" alt="iPhone virtualization"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/themes.jpg" alt="iPhone theme store"></td>
  </tr>
</table>
</details>


## Installation

| Platform | Download |
| --- | --- |
| iOS | [AppStore](https://apps.apple.com/app/id1586449703) / [GitHub](https://github.com/lollipopkit/flutter_server_box/releases) (`_NoSign.ipa`, unsigned, you need to sign it yourself) |
| macOS | [GitHub](https://github.com/lollipopkit/flutter_server_box/releases) (architecture-specific `.dmg`) / `brew install --cask server-box` |
| Android | [GitHub](https://github.com/lollipopkit/flutter_server_box/releases) / [F-Droid](https://f-droid.org/packages/tech.lolli.toolbox) / [OpenAPK](https://www.openapk.net/serverbox/tech.lolli.toolbox/) |
| Windows | [GitHub](https://github.com/lollipopkit/flutter_server_box/releases) (`.exe` installer & portable `.zip`) / `winget install lollipopkit.serverbox` / `scoop bucket add extras && scoop install extras/serverbox` |
| Linux | [GitHub](https://github.com/lollipopkit/flutter_server_box/releases) (`.deb`, `.rpm`, `.AppImage`, portable `.tar.gz`) |

Download packages only from sources you trust.

## Features

**Connecting**

- Connect directly over SSH, through a jump host, reusable SSH proxy or `ProxyCommand`, or over **Mosh** with local echo prediction. Supports [SSH host key and CA certificate verification](https://serverbox.lollipopkit.com/docs/advanced/host-keys/), post-quantum SSH (`mlkem768x25519-sha256`, `ssh-mldsa44-ed25519`), `ssh-agent` authentication and forwarding, multi-key auth and private key management (including ECDSA P-384/P-521), host discovery (SSH config, Tailscale, Cloudflare Tunnel, LAN), Wake-on-LAN and [bulk JSON import](https://serverbox.lollipopkit.com/docs/advanced/bulk-import/).
- Connect over HTTP through the [Monitor](https://serverbox.lollipopkit.com/docs/advanced/monitor-agent/) (with fallback address support) when you do not want to expose a host's SSH port. A server can use both SSH and Monitor, with automatic fallback if one is unavailable.
- Open a shell on this device or install a Linux userland ([local terminal](https://serverbox.lollipopkit.com/docs/advanced/local-terminal/)) on supported platforms.

**Watching**

- Live and historical charts for CPU, memory, swap, disks, disk I/O and network, plus sensors, GPUs (NVIDIA, AMD), batteries, disk S.M.A.R.T. and [custom commands](https://serverbox.lollipopkit.com/docs/advanced/custom-commands/).
- View servers, standalone BMC hosts and **Uptimer** cards in customizable status layouts, manage tags and category filters, share status as a poster or text, or view hosts on a [globe](https://serverbox.lollipopkit.com/docs/advanced/globe/).
- Push alerts (with custom threshold rules and notification channels), [home-screen widgets](https://serverbox.lollipopkit.com/docs/advanced/widgets/), a watchOS app, and a desktop system tray (macOS, Windows, Linux) with launch at login and start minimized to tray. The Monitor keeps alerts, widgets and the watch app working while the app is closed.

**Working on a server**

- A full terminal with virtual keys on phones, **Mosh** transport, tmux integration (including pane zoom), [program status](https://serverbox.lollipopkit.com/docs/advanced/program-status/) indicators and notifications (`OSC 7501`, `OSC 9;4`, `OSC 133`), terminal color and light/dark scheme reporting (`OSC 4/10/11/12`, `CSI ? 996 n`, `DEC Mode 2031`), built-in and custom [terminal palettes](https://serverbox.lollipopkit.com/docs/advanced/terminal-palettes/) (with Palette Studio and JSON import/export), plus a [workspace](https://serverbox.lollipopkit.com/docs/advanced/workspace/) with split panes that can send input to several terminals at once.
- Browse, upload, download and edit files over SFTP, SCP or the Monitor file API. Markdown files open in a rendered preview.
- [RDP and VNC](https://serverbox.lollipopkit.com/docs/advanced/remote-desktop/), to the server itself or to a desktop it can reach.
- Docker and Podman, processes, systemd services, users and groups, firewall rules (`ufw`, `firewalld`), storage management (disks, RAID, ZFS), network shares (SMB, NFS), scheduled tasks, power actions, port forwards and snippets.
- Virtual machines and containers on libvirt and Proxmox VE (snapshots, hardware, backups, VNC and serial consoles), and a server's hardware over Redfish ([BMC](https://serverbox.lollipopkit.com/docs/advanced/bmc/): sensors, power, logs, drives, boot order and virtual media).
- Benchmarks (YABS) and `iperf`.
- **Monitor web panel:** a desktop-style web UI served by the Monitor with built-in server tools, Docker Compose [Monitor Apps](https://serverbox.lollipopkit.com/docs/advanced/monitor-apps/), sandboxed third-party [Desk Apps](https://serverbox.lollipopkit.com/docs/advanced/monitor-desk-apps/) (`.fsba`), encrypted [Monitor settings backup](https://serverbox.lollipopkit.com/docs/advanced/monitor-backup/) and [Monitor Agent Mode](https://serverbox.lollipopkit.com/docs/advanced/monitor-agent-mode/).

**AI & Automation**

- A built-in [AI Agent](https://serverbox.lollipopkit.com/docs/advanced/agent/) that works with your servers and the model providers, MCP servers and skills you choose, with secret redaction before sending prompts to models and conversation export/import.
- A built-in [App MCP server](https://serverbox.lollipopkit.com/docs/advanced/app-mcp/) (HTTP and stdio bridge) and a Monitor MCP endpoint with scoped API tokens so external MCP clients can reach the servers ServerBox manages.
- [`serverbox://` links](https://serverbox.lollipopkit.com/docs/advanced/url-scheme/) to open a server, tool or snippet from Shortcuts, launchers and scripts.

**Making it yours**

- Install [themes and icon packs](https://serverbox.lollipopkit.com/docs/advanced/theme-packages/) from the built-in store, design or import [terminal palettes](https://serverbox.lollipopkit.com/docs/advanced/terminal-palettes/), or make your own.
- Biometric app lock, and encrypted backups and sync via iCloud or WebDAV with a password you choose.
- iOS, watchOS, Android, macOS, Linux and Windows, in 17 languages.

## Help

- [ServerBox Monitor](https://github.com/lollipopkit/flutter_server_box/tree/main/monitor) is a component you install on your servers. It is required for features that need to work while the app is closed — **push notifications**, **home-screen widgets**, and the **watch app**. It also offers another way to add a server: the app can connect to it over HTTP instead of SSH, which suits hosts whose SSH port you prefer not to expose, and gives charts historical data from before the app's first connection. Monitor also serves its own web panel.
- **Agent skills:** This repository includes four skills for AI agents. Add them with

  ```sh
  npx skills add lollipopkit/flutter_server_box
  ```

  - [`serverbox-help`](.claude/skills/serverbox-help): using the app and deploying and configuring the Monitor — adding servers, why a feature is missing for a server, permissions, alerts, widgets, backups. The app's own Agent ships with it.
  - [`serverbox-onboarding`](.claude/skills/serverbox-onboarding): working on the code — setting up the Flutter + Rust + Node environment, building and testing, and how the project works.
  - [`serverbox-theme`](.claude/skills/serverbox-theme): making a theme package (`.fsbt`), validating it and publishing it to the theme store.
  - [`serverbox-webapp`](.claude/skills/serverbox-webapp): packaging a self-hosted web service as a Docker Compose Monitor web app (`store/apps/`) and validating it for the catalog.

  Their source is in this repository, so you can read what they will tell your Monitor before installing them.

Before opening an issue, please:

1. Use the bug report template.
2. Confirm that the issue is caused by ServerBox.
3. Concrete, constructive feedback is welcome. Subjective requests, such as preferring another UI, may not be accepted.

## Contributions

[CONTRIBUTING.md](CONTRIBUTING.md) covers the development setup, the commit convention, the checks to run, and how translations work.

Contributors sign the [CLA](CLA.md) once by leaving a comment on their first pull request. It grants the right to ship your work in App Store builds alongside the AGPLv3 source. You retain the copyright to your work.

If I forgot to add your name to the contributors list, please add a comment in the issue or PR you opened to let me know, I will add it as soon as possible.

## My other apps

- [LLMBox](https://github.com/lollipopkit/llmbox): a third-party client for the OpenAI API.
- [MFuse](https://mfuse.lollipopkit.com): mounts SFTP, S3, WebDAV and more in macOS Finder through File Provider.
- [MosaicIt](https://mosaic.lollipopkit.com): redacts names, phone numbers, IDs, QR codes, faces and more in screenshots, completely offline.

## License

`AGPL v3 lollipopkit & all contributors`
