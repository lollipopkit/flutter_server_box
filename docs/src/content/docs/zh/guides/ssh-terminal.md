---
title: iPhone、iPad 与 Android SSH 终端
description: 使用 ServerBox 在 iOS、Android、macOS、Windows 和 Linux 上体验触屏优化的 SSH 与 Mosh 终端，支持自定义虚拟按键、tmux 控制模式、跳板机与加密同步。
---

ServerBox 内置面向触屏手机与桌面键盘共同设计的原生 SSH / Mosh 终端，覆盖 iOS、Android、macOS、Windows 与 Linux。

## 面向触屏的移动终端

在手机上操作 `vim`、`htop`、`tmux` 等交互式工具，需要顺手的控制键与布局。ServerBox 提供：

- **可自定义虚拟按键栏**：键盘上方直接提供 `Ctrl`、`Alt`、`Esc`、`Tab`、方向键及常用快捷键，支持自定义按键顺序与修饰键自动复位。
- **多标签与多窗格工作区**：同时保持多台主机或多个 Shell 会话而不中断；在 iPad 与桌面端支持[多窗格工作区](/docs/zh/advanced/workspace/)并排操作。
- **终端配色与自定义字体**：支持内置配色方案、从[主题商店](https://serverbox.lollipopkit.com/themes/)导入主题，以及加载自定义等宽字体。

## 稳定连接与灵活路由

- **Mosh 支持**：在 Wi-Fi 与蜂窝网络切换或高延迟移动网络下保持交互会话不断线。
- **tmux 深度集成**：支持自动附加 tmux 会话及 tmux 控制模式，直观管理窗口与窗格。
- **多种连接路由**：支持直连 SSH、跳板机（ProxyJump）、[SSH 主机密钥与证书](/docs/zh/advanced/host-keys/)、Tailscale、Cloudflare Access，以及通过 HTTPS 连接 [ServerBox Monitor](/docs/zh/advanced/monitor-agent/)。
- **命令片段与端口转发**：将常用脚本保存为命令片段并对单台或多台服务器批量执行，同时支持本地、远程与 SOCKS5 隧道转发。

## 本机终端

除远程服务器外，ServerBox 还支持在 macOS（非沙盒 DMG）、Linux、Windows（可自定义默认 Shell，如 PowerShell、cmd、Git Bash、WSL）及移动端内嵌 Linux 环境中打开[本机终端](/docs/zh/advanced/local-terminal/)。

## 下一步

- [安装 ServerBox](/docs/zh/installation/)（iOS / Android / macOS / Windows / Linux）
- [快速开始](/docs/zh/quick-start/)：添加第一台 SSH 服务器
- [ServerBox 对比 Termius、ServerCat 与 JuiceSSH](/docs/zh/guides/serverbox-vs-termius-servercat-juicessh/)
