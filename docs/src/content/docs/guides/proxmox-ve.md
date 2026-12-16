---
title: Manage Proxmox VE and libvirt from Your Phone
description: Control Proxmox VE and libvirt virtual machines and LXC containers, adjust resources, manage snapshots and open consoles from mobile and desktop with ServerBox.
---

ServerBox provides native virtualization management for Proxmox VE (PVE) and libvirt hosts, allowing homelab and infrastructure operators to handle routine VM and LXC tasks without opening a desktop browser.

## Supported platforms

- **Proxmox VE (PVE)**: Connect to PVE nodes to list QEMU virtual machines and LXC containers with live CPU, memory, and uptime readings.
- **libvirt / KVM**: Manage KVM guests directly on Linux hosts running `libvirtd`.

## Day-to-day virtualization operations

- **Power control**: Start, gracefully shut down, reboot, reset, or stop VMs and LXC containers.
- **Hardware and resources**: Review and adjust guest vCPU, memory, storage, and network settings.
- **Snapshots and backups**: List existing snapshots, create new snapshots before upgrades, and roll back or delete old snapshots.
- **Interactive consoles**: Open guest terminal or graphical consoles directly from the app (paired with [Remote Desktop](/docs/advanced/remote-desktop/) for VNC/RDP access).

## Out-of-band hardware control

For bare-metal hypervisors with IPMI/Redfish support, ServerBox also includes [BMC (Redfish)](/docs/advanced/bmc/) integration so you can check hardware sensors and power-cycle the physical host even when the OS or hypervisor is unreachable.

## Related guides

- [BMC (Redfish) management](/docs/advanced/bmc/)
- [Remote Desktop (RDP & VNC)](/docs/advanced/remote-desktop/)
- [Disk Health Monitoring with S.M.A.R.T., RAID and ZFS](/docs/guides/smart-disk-health/)
