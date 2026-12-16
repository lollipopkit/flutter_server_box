---
title: S.M.A.R.T. 硬盘健康、RAID 与 ZFS 存储监控
description: 使用 ServerBox 通过 S.M.A.R.T. 监测 SATA 与 NVMe 硬盘健康状态，查看 mdadm RAID 阵列、ZFS 存储池、分区与挂载点。
---

及早发现硬盘异常可有效避免 Homelab NAS 与生产服务器的数据损失。ServerBox 在服务器详情与存储视图中直接整合了存储拓扑与 S.M.A.R.T. 健康信息。

## S.M.A.R.T. 硬盘健康监测

在已安装 `smartmontools`（`smartctl`）的 Linux 主机上，ServerBox 会采集并展示：

- **整体健康评估**（`PASSED` 或异常状态），覆盖 SATA、SAS 与 NVMe 硬盘。
- **温度、通电时长与关键健康/磨损指标**，方便及时发现异常高温或重映射扇区。
- **单盘详细信息**：型号、序列号、固件版本与接口类型。

### 前置条件

1. 在目标服务器安装 `smartmontools`（例如 `apt install smartmontools` 或 `dnf install smartmontools`）。
2. 确保 SSH 账号有权限执行 `smartctl`（使用 root 或配置好 `sudo` 权限），或通过 [ServerBox Monitor](/docs/zh/advanced/monitor-agent/) 连接。

## 分区、RAID 与 ZFS

除单盘健康状态外，存储视图还汇总展示：

- **块设备、分区与挂载点**：容量占用及实时磁盘读写吞吐。
- **mdadm RAID 阵列**：阵列级别、成员盘、同步/重建进度与降级状态。
- **ZFS 存储池**：池健康状态（`ONLINE` / `DEGRADED`）、vdev 结构、容量与 scrub 状态。
- **网络共享**：配合存储管理查看并配置 SMB 与 NFS 共享。

## 持续监控与告警

在主机上安装 [ServerBox Monitor](/docs/zh/advanced/monitor-agent/) 后，磁盘指标会持续留存历史数据，并在异常时推送通知至 ServerBox App、Telegram、Discord、邮件或 Webhook。

## 相关指南

- [ServerBox Monitor](/docs/zh/advanced/monitor-agent/)
- [服务器监控小组件](/docs/zh/advanced/widgets/)
- [用手机与桌面管理 Proxmox VE 与 libvirt](/docs/zh/guides/proxmox-ve/)
