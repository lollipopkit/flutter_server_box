简体中文 | [English](README.md)

<h2 align="center">ServerBox</h2>

<div align="center">
  <a href="https://discord.gg/SsVNbRhK7w"><img alt="discord" src="https://img.shields.io/badge/Discord-lpkt-purple?logo=discord&logoColor=white"></a>
  <a href="https://qm.qq.com/q/daCGa7eShG"><img alt="qq" src="https://img.shields.io/badge/QQ-群-pink?logo=qq&logoColor=white"></a>
  <a href="https://t.me/lpktg"><img alt="telegram" src="https://img.shields.io/badge/Telegram-lpktg-green?logo=telegram&logoColor=white"></a>
  <a href="https://lollipopkit.com/donate"><img alt="donate" src="https://img.shields.io/badge/捐赠-我-pink?logo=githubsponsors&logoColor=white"></a>
  <a href="https://x.com/lollipopkit"><img alt="x" src="https://img.shields.io/badge/关注-@lollipopkit-black?logo=x&logoColor=white"></a>
</div>

<p align="center">
使用 Flutter+Rust 开发的 Linux, Unix, Windows 服务器工具箱，提供服务器状态图表和管理工具。
<br>
访问<a href="https://serverbox.lollipopkit.com/zh/">官网</a>与<a href="https://serverbox.lollipopkit.com/docs/zh/">文档站</a>查看产品介绍、使用指南、架构说明和开发文档。
</p>


## 致谢

特别感谢 <a href="https://github.com/TerminalStudio/dartssh2">dartssh2</a> & <a href="https://github.com/TerminalStudio/xterm.dart">xterm.dart</a>。
感谢我的对象提供的 精神+经济 支持。
感谢 <a href="https://openai.com">OpenAI</a> 赠送的六个月 ChatGPT Pro 20x 订阅。


## 截屏

<table>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/home.jpg?v=20261208" alt="桌面端服务器列表"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/server-details.jpg?v=20261208" alt="桌面端服务器详情"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/terminal.jpg?v=20261208" alt="桌面端终端"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/files.jpg?v=20261208" alt="桌面端文件"></td>
  </tr>
</table>

<table>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/home.jpg?v=20261208" alt="iPhone 服务器列表"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/server-details.jpg?v=20261208" alt="iPhone 服务器详情"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/terminal.jpg?v=20261208" alt="iPhone 终端"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/files.jpg?v=20261208" alt="iPhone 文件"></td>
  </tr>
</table>

<details>
<summary>更多截图（桌面端、iPhone Duo、iPhone）</summary>
<br>

**桌面端**
<table>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/workspace.jpg?v=20261208" alt="桌面端工作区"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/remote-desktop.jpg?v=20261208" alt="桌面端远程桌面"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/container.jpg?v=20261208" alt="桌面端容器"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/process.jpg?v=20261208" alt="桌面端进程"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/services.jpg?v=20261208" alt="桌面端服务"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/users.jpg?v=20261208" alt="桌面端用户"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/storage.jpg?v=20261208" alt="桌面端存储"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/shares.jpg?v=20261208" alt="桌面端网络共享"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/firewall.jpg?v=20261208" alt="桌面端防火墙"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/scheduled-tasks.jpg?v=20261208" alt="桌面端定时任务"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/virt.jpg?v=20261208" alt="桌面端虚拟化"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/bench.jpg?v=20261208" alt="桌面端基准测试"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/agent.jpg?v=20261208" alt="桌面端 Agent"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/monitor.jpg?v=20261208" alt="桌面端 Monitor"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/snippets.jpg?v=20261208" alt="桌面端代码片段"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/port-forward.jpg?v=20261208" alt="桌面端端口转发"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/globe.jpg?v=20261208" alt="桌面端 3D 地球"></td>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/themes.jpg?v=20261208" alt="桌面端主题商店"></td>
  </tr>
  <tr>
    <td><img width="420" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/mac/settings.jpg?v=20261208" alt="桌面端设置"></td>
    <td></td>
  </tr>
</table>

**iPhone Duo**
<table>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/home.jpg?v=20261208" alt="iPhone Duo 服务器列表"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/server-details.jpg?v=20261208" alt="iPhone Duo 服务器详情"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/terminal.jpg?v=20261208" alt="iPhone Duo 终端"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/files.jpg?v=20261208" alt="iPhone Duo 文件"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/workspace.jpg?v=20261208" alt="iPhone Duo 工作区"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/remote-desktop.jpg?v=20261208" alt="iPhone Duo 远程桌面"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/container.jpg?v=20261208" alt="iPhone Duo 容器"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/process.jpg?v=20261208" alt="iPhone Duo 进程"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/services.jpg?v=20261208" alt="iPhone Duo 服务"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/users.jpg?v=20261208" alt="iPhone Duo 用户"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/storage.jpg?v=20261208" alt="iPhone Duo 存储"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/shares.jpg?v=20261208" alt="iPhone Duo 网络共享"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/firewall.jpg?v=20261208" alt="iPhone Duo 防火墙"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/scheduled-tasks.jpg?v=20261208" alt="iPhone Duo 定时任务"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/virt.jpg?v=20261208" alt="iPhone Duo 虚拟化"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/bench.jpg?v=20261208" alt="iPhone Duo 基准测试"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/agent.jpg?v=20261208" alt="iPhone Duo Agent"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/monitor.jpg?v=20261208" alt="iPhone Duo Monitor"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/snippets.jpg?v=20261208" alt="iPhone Duo 代码片段"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/port-forward.jpg?v=20261208" alt="iPhone Duo 端口转发"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/globe.jpg?v=20261208" alt="iPhone Duo 3D 地球"></td>
  </tr>
  <tr>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/themes.jpg?v=20261208" alt="iPhone Duo 主题商店"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/settings.jpg?v=20261208" alt="iPhone Duo 设置"></td>
    <td><img width="280" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone-duo/more.jpg?v=20261208" alt="iPhone Duo 工具菜单"></td>
  </tr>
</table>

**iPhone**
<table>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/workspace.jpg?v=20261208" alt="iPhone 工作区"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/remote-desktop.jpg?v=20261208" alt="iPhone 远程桌面"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/container.jpg?v=20261208" alt="iPhone 容器"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/process.jpg?v=20261208" alt="iPhone 进程"></td>
  </tr>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/services.jpg?v=20261208" alt="iPhone 服务"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/users.jpg?v=20261208" alt="iPhone 用户"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/storage.jpg?v=20261208" alt="iPhone 存储"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/shares.jpg?v=20261208" alt="iPhone 网络共享"></td>
  </tr>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/firewall.jpg?v=20261208" alt="iPhone 防火墙"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/scheduled-tasks.jpg?v=20261208" alt="iPhone 定时任务"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/virt.jpg?v=20261208" alt="iPhone 虚拟化"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/bench.jpg?v=20261208" alt="iPhone 基准测试"></td>
  </tr>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/agent.jpg?v=20261208" alt="iPhone Agent"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/monitor.jpg?v=20261208" alt="iPhone Monitor"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/snippets.jpg?v=20261208" alt="iPhone 代码片段"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/port-forward.jpg?v=20261208" alt="iPhone 端口转发"></td>
  </tr>
  <tr>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/globe.jpg?v=20261208" alt="iPhone 3D 地球"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/themes.jpg?v=20261208" alt="iPhone 主题商店"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/settings.jpg?v=20261208" alt="iPhone 设置"></td>
    <td><img width="180" loading="lazy" src="https://cdn.lollipopkit.com/serverbox/screenshot/iphone/more.jpg?v=20261208" alt="iPhone 工具菜单"></td>
  </tr>
</table>
</details>


## 安装

| 平台 | 下载 |
| --- | --- |
| iOS | [AppStore](https://apps.apple.com/app/id1586449703) / [GitHub](https://github.com/lollipopkit/ServerBox/releases)（`_NoSign.ipa`，未签名，需自行签名后安装） |
| macOS | [GitHub](https://github.com/lollipopkit/ServerBox/releases)（按架构分别提供 `.dmg`） / `brew install --cask server-box` |
| Android | [GitHub](https://github.com/lollipopkit/ServerBox/releases) / [F-Droid](https://f-droid.org/packages/tech.lolli.toolbox) / [OpenAPK](https://www.openapk.net/serverbox/tech.lolli.toolbox/) |
| Windows | [GitHub](https://github.com/lollipopkit/ServerBox/releases)（`.exe` 安装程序与便携版 `.zip`） / `winget install lollipopkit.serverbox` / `scoop bucket add extras && scoop install extras/serverbox` |
| Linux | [GitHub](https://github.com/lollipopkit/ServerBox/releases)（`.deb`、`.rpm`、`.AppImage` 与便携版 `.tar.gz`） |

请只从可信来源下载。CI 构建的 GitHub Release 产物附带 SLSA 构建溯源证明，可使用 `gh attestation verify` 验证来源（macOS `.dmg` 采用 Apple Developer ID 签名并经苹果公证）。

## 特点

**连接**

- 支持 SSH 直连、经跳板机、可复用代理或 `ProxyCommand` 连接，支持带本地回显预测的 **Mosh**、内置跨平台用户态 **Tailscale**（每台服务器独立账号与 Tailcat 传输）以及原生 **Cloudflare Access** SSH（无需安装 `cloudflared`）；可通过可视化路由拓扑画布编排多跳与故障转移链路，并导出脱敏连接追踪报告排查故障。
- 内置 [SSH 主机密钥与 CA 证书校验](https://serverbox.lollipopkit.com/docs/zh/advanced/host-keys/)、后量子 SSH（`mlkem768x25519-sha256`、`ssh-mldsa44-ed25519`）、`ssh-agent` 认证与转发、多密钥认证与私钥管理（含 ECDSA P-384/P-521）、主机发现（SSH config、Tailscale、Cloudflare Tunnel、局域网）、Wake-on-LAN 和 [JSON 批量导入](https://serverbox.lollipopkit.com/docs/zh/advanced/bulk-import/)。
- 可通过 [Monitor](https://serverbox.lollipopkit.com/docs/zh/advanced/monitor-agent/) 使用 HTTP 连接（支持备用地址与 `trusted_proxies`），适用于不希望暴露 SSH 端口的主机；同一台服务器可同时配置 SSH 与 Monitor，并在其中一种方式不可用时自动故障转移。
- 在支持的平台上，可打开本机 Shell（桌面端支持自定义默认 Shell），或安装 Linux 用户空间（[本机终端](https://serverbox.lollipopkit.com/docs/zh/advanced/local-terminal/)）。

**查看状态**

- CPU、内存、交换分区、磁盘、磁盘 I/O 和网络的实时与历史图表，以及传感器、GPU（NVIDIA、AMD）、电池、磁盘 S.M.A.R.T. 和[自定义命令](https://serverbox.lollipopkit.com/docs/zh/advanced/custom-commands/)。
- 在可自定义布局的状态页一览所有服务器、独立 BMC 主机与 **Uptimer** 可用性卡片，支持标签管理与分类筛选、将状态分享为海报或文本，也可在[地球视图](https://serverbox.lollipopkit.com/docs/zh/advanced/globe/)中查看。
- 推送提醒（支持自定义阈值规则与推送渠道）、原生[桌面小组件](https://serverbox.lollipopkit.com/docs/zh/advanced/widgets/)（iOS、Android、macOS）、watchOS App，以及桌面端系统托盘（macOS、Windows、Linux，支持开机自启与启动时最小化到托盘）；App 关闭后，Monitor 仍会为告警、小组件和手表 App 提供支持。

**管理服务器**

- 完整的终端，移动端提供虚拟按键，支持自定义标题栏、**Mosh** 传输、tmux（支持 SSH 与 Monitor 控制模式及窗格缩放）、终端[程序状态](https://serverbox.lollipopkit.com/docs/zh/advanced/program-status/)指示与通知（`OSC 7501`、`OSC 9;4`、`OSC 133`）、终端配色与明暗模式上报（`OSC 4/10/11/12`、`CSI ? 996 n`、`DEC Mode 2031`）、内置与自定义[终端配色方案](https://serverbox.lollipopkit.com/docs/zh/advanced/terminal-palettes/)（含配色工作室与 JSON 导入/导出），以及支持分屏和同步输入的[工作区](https://serverbox.lollipopkit.com/docs/zh/advanced/workspace/)。
- 通过 SFTP、SCP 或 Monitor 文件 API 浏览、上传、下载并编辑文件，内置多类型文件预览（Markdown、图片、SVG、压缩包与结构化数据）、适用于大文本与二进制/十六进制文件的分块查看器，以及支持增量语法高亮的高性能文本编辑器。
- [RDP 和 VNC](https://serverbox.lollipopkit.com/docs/zh/advanced/remote-desktop/)，可以连服务器本身，也可以连它能访问到的其他桌面。
- Docker 与 Podman、进程、systemd 服务、用户与用户组、防火墙规则（`ufw`、`firewalld`）、存储管理（磁盘、RAID、ZFS）、网络共享（SMB、NFS）、定时任务、电源控制、端口转发和代码片段。
- 管理 libvirt 和 Proxmox VE 上的虚拟机与容器（快照、硬件配置、备份、VNC 与串口控制台），以及通过 Redfish 管理服务器硬件（[BMC](https://serverbox.lollipopkit.com/docs/zh/advanced/bmc/)：传感器、电源、日志、磁盘、启动项与虚拟介质）。
- 基准测试（YABS）和 `iperf`。
- **统一插件系统（`.fsba`）：** 基于 WebAssembly Component Model 的跨端插件系统，可在 App（含 iOS，通过 Wasmtime Pulley64 字节码解释器运行）与 Monitor 中原生运行。默认内置 12 款官方插件（进程、系统服务、用户与组、防火墙、存储、传感器、GPU、电池、网络共享、定时任务、`iperf`、性能基准），支持将摘要直接融入服务器详情卡片，并提供显式权限审批、卡片位置控制、可搜索/排序的快捷插件面板与开发热重载（[插件系统](https://serverbox.lollipopkit.com/docs/zh/advanced/plugins/)）。
- **Monitor 网页面板：** 桌面风格 Web 界面，内置常用服务器管理工具，支持 Docker Compose [Monitor 应用](https://serverbox.lollipopkit.com/docs/zh/advanced/monitor-apps/)、沙箱化的第三方[桌面应用](https://serverbox.lollipopkit.com/docs/zh/advanced/monitor-desk-apps/)（`.fsba`）、加密的 [Monitor 配置备份](https://serverbox.lollipopkit.com/docs/zh/advanced/monitor-backup/) 以及 [Monitor Agent 模式](https://serverbox.lollipopkit.com/docs/zh/advanced/monitor-agent-mode/)。

**AI 与自动化**

- 内置 [AI Agent](https://serverbox.lollipopkit.com/docs/zh/advanced/agent/)，可协助管理服务器，并使用你选择的模型提供商、MCP server 和 skill，支持发送前自动脱敏敏感信息以及会话导入/导出。
- 内置 [App MCP Server](https://serverbox.lollipopkit.com/docs/zh/advanced/app-mcp/)（支持 HTTP 与 stdio 桥接）以及 Monitor MCP 端点与细粒度 API 令牌，供外部 MCP 客户端访问 ServerBox 管理的服务器。
- 支持 [`serverbox://` 链接](https://serverbox.lollipopkit.com/docs/zh/advanced/url-scheme/)，可在快捷指令、启动器和脚本中直接打开服务器、功能页或代码片段。

**个性化**

- 内置商店里的[主题和图标包](https://serverbox.lollipopkit.com/docs/zh/advanced/theme-packages/)与[终端配色方案](https://serverbox.lollipopkit.com/docs/zh/advanced/terminal-palettes/)，也可以自己制作或导入。
- 生物识别应用锁；可通过 iCloud 或 WebDAV 加密备份与同步，使用你设置的密码加密。
- 支持 iOS、watchOS、Android、macOS、Linux 和 Windows，17 种语言。

## 帮助

- [ServerBox Monitor](https://github.com/lollipopkit/ServerBox/tree/main/monitor) 是安装在你服务器上的服务端组件。不打开 ServerBox app 时仍需工作的功能都依赖它 —— **推送通知**、**桌面小部件** 和 **手表 app**；它同时也是添加服务器的第二种方式：app 可以经 HTTP 而不是 SSH 访问它，适用于不便暴露 SSH 端口的主机，并且图表在 app 首次连接前就已有历史数据。Monitor 还提供网页面板。
- **Agent skills：** 本仓库包含五份供 AI agent 使用的 skill。使用下面的命令添加：

  ```sh
  npx skills add lollipopkit/ServerBox
  ```

  - [`serverbox-help`](.claude/skills/serverbox-help)：使用 App，以及部署和配置 Monitor，例如添加服务器、某台服务器缺少某个功能的原因、权限、告警、小部件和备份。App 内置的 Agent 自带这份 skill。
  - [`serverbox-onboarding`](.claude/skills/serverbox-onboarding)：参与开发，包括搭建 Flutter + Rust + Node 开发环境、构建与测试，以及项目的工作原理。
  - [`serverbox-plugin`](.claude/skills/serverbox-plugin)：使用 `sbm:app@0.1.0` / `sbm:monitor@0.1.0` 与 `sbm_plugin_sdk` 制作、测试、热重载并打包 WebAssembly 插件（`.fsba`）。
  - [`serverbox-theme`](.claude/skills/serverbox-theme)：制作主题包（`.fsbt`），校验后发布到主题商店。
  - [`serverbox-webapp`](.claude/skills/serverbox-webapp)：将自托管 Web 服务适配为 Docker Compose Monitor 网页应用（`store/apps/`），校验后提交到应用目录。

  它们的源文件都在本仓库中，安装前可以先读一读它们会告诉你的 agent 什么。

Bug 反馈、功能请求与改进建议请直接提交到 [GitHub Issues](https://github.com/lollipopkit/ServerBox/issues)，无需发到 Discussions。提交 issue 前请确认：

1. 按对应模板填写（反馈 bug 请附带复现信息）。
2. 确认问题确实由 ServerBox 引起。
3. 欢迎具体、建设性的反馈。主观偏好，例如更喜欢其他 UI，可能不会被采纳。

## 项目历史

ServerBox 始于 2021 年 9 月，最初以 `lollipopkit/flutter_server_box` 为名，定位为一款轻量的 Flutter 移动端 Linux 服务器状态监控与 SSH 工具。自 2021 年起持续维护至今，项目逐步扩展至 iOS、Android、macOS、Windows 和 Linux 全平台，陆续加入了 SFTP、Docker/Podman、虚拟化（Proxmox VE / libvirt）、BMC、Rust 核心模块，以及自托管的 **ServerBox Monitor** 服务端与网页桌面。2026 年，仓库正式更名为 `lollipopkit/ServerBox`，以统一品牌名称并体现当前的 Flutter + Rust 架构。

## 贡献

[CONTRIBUTING.md](CONTRIBUTING.md) 说明了开发环境、commit 规范、提交前要跑的检查，以及翻译流程。

贡献者需要签署一次 [CLA](CLA_zh.md)（[英文原文](CLA.md)，以英文为准）：在你的第一个 PR 下留一条评论即可。它授予的权利使你的工作可以随 App Store 版本一起发布，同时源码保持 AGPLv3——你自己的版权仍然属于你。

如果我忘记在贡献者列表中添加你的名字，请在你打开的 issue 或 PR 中添加评论让我知道，我会尽快添加。

## 我的其他 App

- [LLMBox](https://github.com/lollipopkit/llmbox)：OpenAI API 的第三方客户端。
- [MFuse](https://mfuse.lollipopkit.com)：通过 File Provider 把 SFTP、S3、WebDAV 等挂载到 macOS 访达。
- [MosaicIt](https://mosaic.lollipopkit.com)：完全离线地给截图中的姓名、电话、证件号、二维码、人脸等打码。

## 证书

`AGPL v3 lollipopkit & 所有贡献者`
