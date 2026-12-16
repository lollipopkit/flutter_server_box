---
title: 用手机与桌面管理 Proxmox VE 与 libvirt
description: 使用 ServerBox 在手机和桌面端管理 Proxmox VE 与 libvirt 虚拟机和 LXC 容器，调整资源、管理快照并打开控制台。
---

ServerBox 原生支持 Proxmox VE（PVE）与 libvirt 虚拟化管理，方便 Homelab 与运维人员在不打开桌面浏览器的情况下完成虚拟机与 LXC 容器日常操作。

## 支持的虚拟化平台

- **Proxmox VE（PVE）**：连接 PVE 节点，查看 QEMU 虚拟机与 LXC 容器的实时 CPU、内存与运行时间。
- **libvirt / KVM**：直接管理运行 `libvirtd` 的 Linux 宿主机上的 KVM 虚拟机。

## 日常虚拟化操作

- **电源控制**：启动、优雅关机、重启、重置或强制停止虚拟机与 LXC 容器。
- **硬件与资源**：查看并调整虚拟机的 vCPU、内存、存储与网络配置。
- **快照与备份**：列出已有快照、升级前创建新快照，以及回滚或清理旧快照。
- **交互控制台**：直接在应用内打开虚拟机终端或图形控制台，并可配合[远程桌面（RDP / VNC）](/docs/zh/advanced/remote-desktop/)进行图形访问。

## 裸机带外管理

对于具备 IPMI / Redfish 接口的物理宿主机，ServerBox 还支持 [BMC（Redfish）](/docs/zh/advanced/bmc/)，即使宿主机系统或虚拟化层无响应，仍可查看硬件传感器并远程执行物理电源操作。

## 相关指南

- [BMC（Redfish）管理](/docs/zh/advanced/bmc/)
- [远程桌面（RDP 与 VNC）](/docs/zh/advanced/remote-desktop/)
- [S.M.A.R.T. 硬盘健康、RAID 与 ZFS 存储监控](/docs/zh/guides/smart-disk-health/)
