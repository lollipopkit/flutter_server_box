---
title: SFTP File Manager for Mobile and Desktop
description: Browse remote Linux, Unix and Windows servers over SFTP, transfer files and edit configuration files in place with ServerBox on iOS, Android and desktop.
---

ServerBox includes a built-in SFTP file manager so you can inspect logs, edit server configs, and transfer files without switching to a separate FTP or SFTP client.

## Remote and local browsing

- **Unified file view**: Navigate remote server directories alongside local device storage on iOS, Android, macOS, Windows, and Linux.
- **Common file operations**: Create files and folders, rename, copy, move, delete, inspect permissions, and copy full paths in a few taps.
- **Upload and download**: Transfer single or multiple files between your device and remote hosts with live transfer progress and cancellation.

## Edit configuration files in place

Quick edits to `/etc/nginx/`, Docker Compose files, or systemd units do not require opening a full terminal editor:

- Open remote text and code files directly in the built-in editor with syntax highlighting.
- Preview Markdown documents cleanly while browsing project directories.
- Save changes back over SFTP without manual download/re-upload steps.

## Works alongside SSH and Monitor

The SFTP browser reuses the exact same server routes, credentials, jump hosts, and SSH keys configured for your terminal and status views—or connects through [ServerBox Monitor](/docs/advanced/monitor-agent/) when operating over HTTPS.

## Related guides

- [SSH Terminal for iPhone, iPad and Android](/docs/guides/ssh-terminal/)
- [Docker and Podman Container Management](/docs/guides/docker-management/)
- [Quick Start](/docs/quick-start/)
