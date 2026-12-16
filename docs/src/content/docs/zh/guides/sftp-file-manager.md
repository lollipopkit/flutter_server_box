---
title: 跨平台 SFTP 文件管理器
description: 使用 ServerBox 在 iOS、Android 和桌面端通过 SFTP 浏览远程 Linux、Unix 与 Windows 服务器文件、传输文件并直接在线编辑配置。
---

ServerBox 内置 SFTP 文件管理器，无需切换到第三方 FTP/SFTP 客户端，即可在手机或电脑上查看日志、修改配置与传输文件。

## 远程与本机文件浏览

- **统一文件视图**：在 iOS、Android、macOS、Windows 与 Linux 上同时浏览远程服务器目录与本机文件。
- **常用文件操作**：支持新建文件与文件夹、重命名、复制、移动、删除、查看权限及一键复制完整路径。
- **上传与下载**：支持单文件与多文件传输，实时显示传输进度并支持随时取消。

## 就地编辑服务器配置

修改 `/etc/nginx/`、Docker Compose 配置或 systemd 服务文件时，无需在手机终端里手动操作命令行编辑器：

- 在内置代码编辑器中直接打开远程文本与配置文件，支持语法高亮。
- 浏览项目目录时可直接预览 Markdown 文档。
- 编辑后直接通过 SFTP 写回服务器，省去手动下载再上传的步骤。

## 与 SSH 和 Monitor 无缝复用

SFTP 文件浏览器自动复用你为终端和状态监控配置的服务器路由、凭据、跳板机与 SSH 密钥，也可在 HTTPS 模式下通过 [ServerBox Monitor](/docs/zh/advanced/monitor-agent/) 访问文件。

## 相关指南

- [iPhone、iPad 与 Android SSH 终端](/docs/zh/guides/ssh-terminal/)
- [Docker 与 Podman 容器管理](/docs/zh/guides/docker-management/)
- [快速开始](/docs/zh/quick-start/)
