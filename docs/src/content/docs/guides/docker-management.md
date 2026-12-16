---
title: Docker and Podman Container Management
description: Monitor and manage Docker and Podman containers, Compose stacks, logs, images and shells from iOS, Android, macOS, Windows and Linux with ServerBox.
---

ServerBox connects directly to Docker and Podman hosts over SSH or [ServerBox Monitor](/docs/advanced/monitor-agent/) so you can inspect and control containers from mobile or desktop.

## Container and Compose overview

- **Grouped by project**: View containers organized by Docker Compose stack alongside standalone containers, with running/stopped status at a glance.
- **Lifecycle actions**: Start, stop, restart, or remove containers and clean up unused images directly from the app.
- **Live logs and stats**: Stream container stdout/stderr logs and inspect CPU, memory, and network usage to diagnose issues quickly.
- **One-tap container shell**: Open an interactive shell inside a running container without typing `docker exec` flags on a phone keyboard.

## One-click self-hosted apps with Monitor

When paired with [ServerBox Monitor](/docs/advanced/monitor-apps/), you also gain:

- **40+ one-click Docker Compose apps** (such as Immich, Jellyfin, Gitea, and Home Assistant) deployable from the app or web panel.
- **Scheduled container backups**: Archive container volumes as `.tar.gz` to local or mounted external disks, alongside `age`-encrypted WebDAV backups for [Monitor settings](/docs/advanced/monitor-backup/).
- **App health checks and desk notifications**: Monitor checks deployed apps every minute and surfaces web-desktop notifications when an app goes down or becomes unhealthy, recovers, or has a newer catalog version.

## Related guides

- [Monitor Apps catalog](/docs/advanced/monitor-apps/)
- [SSH Terminal for iPhone, iPad and Android](/docs/guides/ssh-terminal/)
- [Disk Health Monitoring with S.M.A.R.T., RAID and ZFS](/docs/guides/smart-disk-health/)
