---
title: Docker 与 Podman 容器管理
description: 使用 ServerBox 在 iOS、Android、macOS、Windows 和 Linux 上监控和管理 Docker 与 Podman 容器、Compose 栈、日志、镜像与容器终端。
---

ServerBox 通过 SSH 或 [ServerBox Monitor](/docs/zh/advanced/monitor-agent/) 直接管理 Docker 与 Podman 宿主机，在移动端与桌面端即可完成日常容器运维。

## 容器与 Compose 总览

- **按项目分组**：自动按 Docker Compose 项目对容器分组，并与独立容器一同展示运行状态。
- **生命周期控制**：一键启动、停止、重启或删除容器，并清理无用镜像。
- **实时日志与资源**：实时查看容器 stdout/stderr 日志流，并查看 CPU、内存与网络占用以快速排障。
- **一键进入容器终端**：点击即可打开运行中容器的交互式 Shell，无需在手机键盘输入冗长的 `docker exec` 命令。

## 搭配 Monitor 一键部署自托管应用

在服务器上部署 [ServerBox Monitor](/docs/zh/advanced/monitor-apps/) 后，还可获得：

- **40+ 一键 Docker Compose 应用**（如 Immich、Jellyfin、Gitea、Home Assistant 等），可从 App 或网页端直接部署管理。
- **定时容器卷备份**：自动将容器数据卷归档为 `.tar.gz` 保存到本地或外接挂载磁盘，同时支持通过 WebDAV 对 [Monitor 配置](/docs/zh/advanced/monitor-backup/)做 `age` 加密备份。
- **应用健康检查与桌面通知**：Monitor 每分钟检查已部署应用的容器状态，在应用宕机或异常、恢复正常或应用目录发布新版本时于网页桌面发出通知。

## 相关指南

- [Monitor 应用目录](/docs/zh/advanced/monitor-apps/)
- [iPhone、iPad 与 Android SSH 终端](/docs/zh/guides/ssh-terminal/)
- [S.M.A.R.T. 硬盘健康、RAID 与 ZFS 存储监控](/docs/zh/guides/smart-disk-health/)
