---
title: SSH Terminal for iPhone, iPad and Android
description: Use ServerBox as a touch-ready SSH and Mosh terminal on iOS, Android, macOS, Windows and Linux with virtual keys, tmux control mode, jump hosts and encrypted sync.
---

ServerBox includes a native SSH and Mosh terminal built for both touch screens and desktop keyboards across iOS, Android, macOS, Windows, and Linux.

## Touch-first mobile terminal

Running interactive tools such as `vim`, `htop`, and `tmux` on a phone requires quick access to control sequences. ServerBox provides:

- **Customizable virtual key bar**: Tap `Ctrl`, `Alt`, `Esc`, `Tab`, arrow keys, and extra shortcuts directly above the keyboard, with customizable key order and auto-release for modifiers.
- **Multiple terminal tabs and workspaces**: Keep several hosts or shells open simultaneously and switch between them without dropping active sessions. On iPad and desktop, arrange terminals side by side in [Multi-Pane Workspaces](/docs/advanced/workspace/).
- **Terminal palettes and custom fonts**: Pick built-in color schemes, import themes from the [Theme Store](https://serverbox.lollipopkit.com/themes/), or load custom monospace fonts.

## Resilient connections and routing

- **Mosh support**: Keep interactive sessions alive across Wi-Fi/cellular handoffs and high-latency mobile networks.
- **tmux integration**: Auto-attach to tmux sessions and use tmux control mode to manage windows and panes cleanly.
- **Flexible SSH routing**: Connect via direct SSH, jump hosts (ProxyJump), [SSH Host Keys and Certificates](/docs/advanced/host-keys/), Tailscale, Cloudflare Access, or [ServerBox Monitor](/docs/advanced/monitor-agent/) over HTTPS.
- **Snippets and port forwarding**: Run saved command snippets across one or multiple servers, and configure local, remote, or SOCKS5 SSH tunnels.

## Local terminal on desktop and mobile

Beyond remote hosts, ServerBox also opens a [local terminal](/docs/advanced/local-terminal/) on macOS (non-sandboxed DMG), Linux, Windows (with configurable default shells such as PowerShell, cmd, Git Bash, or WSL), and an embedded Linux userland on mobile.

## Next steps

- [Install ServerBox](/docs/installation/) on iOS, Android, macOS, Windows, or Linux
- [Quick Start guide](/docs/quick-start/) to add your first SSH host
- [ServerBox vs Termius, ServerCat and JuiceSSH](/docs/guides/serverbox-vs-termius-servercat-juicessh/)
