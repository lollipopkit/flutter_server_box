---
title: Disk Health Monitoring with S.M.A.R.T., RAID and ZFS
description: Monitor SATA and NVMe drive health with S.M.A.R.T., inspect mdadm RAID arrays, ZFS pools, partitions and mount points in ServerBox.
---

Catching failing drives early prevents data loss on homelab NAS boxes and production Linux servers. ServerBox surfaces storage topology and S.M.A.R.T. health directly inside each server's status and storage views.

## S.M.A.R.T. drive health

On Linux hosts with `smartmontools` (`smartctl`) installed, ServerBox collects and displays:

- **Overall health assessment** (`PASSED` / failing status) for SATA, SAS, and NVMe drives.
- **Drive temperature, power-on hours, and wear/error indicators** so abnormal thermal spikes or reallocated sectors stand out quickly.
- **Per-device details** including model, serial number, firmware version, and interface type.

### Requirements

1. Install `smartmontools` on the target server (for example `apt install smartmontools` or `dnf install smartmontools`).
2. Ensure the SSH account has permission to run `smartctl` (either via root or configured `sudo` privileges), or connect through [ServerBox Monitor](/docs/advanced/monitor-agent/).

## Partitions, RAID and ZFS

Beyond individual drive health, the storage view consolidates:

- **Block devices, partitions, and mount points** with capacity and live disk I/O read/write rates.
- **mdadm RAID arrays**: Array level, member disks, sync/rebuild progress, and degraded-state visibility.
- **ZFS pools**: Pool health (`ONLINE` / `DEGRADED`), vdev layout, capacity, and scrub status.
- **Network shares**: Inspect and manage SMB and NFS exports when paired with storage management.

## Continuous monitoring and alerts

When you install [ServerBox Monitor](/docs/advanced/monitor-agent/) on the host, disk metrics are recorded historically and can trigger push alerts to the ServerBox app, Telegram, Discord, email, or webhooks.

## Related guides

- [ServerBox Monitor](/docs/advanced/monitor-agent/)
- [Server Monitoring Widgets](/docs/advanced/widgets/)
- [Manage Proxmox VE and libvirt](/docs/guides/proxmox-ve/)
