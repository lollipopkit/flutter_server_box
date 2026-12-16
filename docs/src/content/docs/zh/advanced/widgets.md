---
title: 服务器监控小组件（iOS / Android / macOS）
description: 使用 ServerBox 在 iOS、Android 和 macOS 主屏幕添加 CPU、内存、磁盘与网络实时服务器监控小组件。
---

先在服务器上安装 [Monitor](/docs/zh/advanced/monitor-agent/)，再将服务器添加到 App。小组件会使用 App 中配置的 Monitor 服务器。

## 工作方式

小组件直接向 Monitor 请求数据，因此 App 无需保持打开。对于每台已配置 Monitor 的服务器，App 会向小组件提供名称、地址和短期 read-only token。token 保存在平台的安全凭据存储中。

小组件有两种固定布局：**Small** 显示当前读数，**Medium** 显示多个指标的图表。设置时选择服务器和主指标；URL 从服务器配置中读取，无需手动填写。

## iOS 小组件

iOS 小组件需要 iOS 17 或更新版本。

### 添加步骤

1. 长按主屏幕，然后点击 **+**。
2. 搜索 “ServerBox”。
3. 选择 **Small** 或 **Medium**。
4. 小组件出现后，长按它并点击 **编辑小组件**。
5. 选择要显示的服务器。

每个 iOS 小组件显示一台服务器。Small 显示当前读数；Medium 显示多个指标的图表。

### 注意事项

- 在 App 中添加已配置 Monitor 的服务器。
- App 会应用该服务器的 `allowInsecure` 设置。除非确实需要让非 loopback 连接使用明文 HTTP，否则请使用 HTTPS。
- iOS 决定小组件的刷新时间，不保证固定间隔。
- 可以添加多个小组件，分别显示不同服务器。

## macOS 小组件

macOS 小组件需要 macOS 14（Sonoma）或更新版本。App 本身仍支持 macOS 13；在 13 上不提供小组件。

### 添加步骤

1. 右键点击桌面，或打开通知中心，然后选择 **编辑小组件**。
2. 搜索 “ServerBox”。
3. 选择 **Small** 或 **Medium**。
4. 小组件出现后，右键点击它并选择 **编辑小组件**。
5. 选择要显示的服务器。

与 iOS 相同的两种小组件，同样选择服务器和主指标。锁屏小组件和实时活动仅限 iOS。

### 注意事项

- ServerBox 关闭时小组件仍会刷新：它直接读取 Monitor，使用 App 上次运行时保存的 token。
- 小组件只请求 `/api/v1/metrics` 和 `/api/v1/metrics/history`，因此只暴露 `/api/v1` 的隧道或反向代理就够用。
- 添加或编辑服务器后，打开一次 ServerBox，小组件提供的列表才会更新。
- macOS 决定小组件的刷新时间，不保证固定间隔。

## Android 小组件

### 添加步骤

1. 长按主屏幕，点击 **小组件**。
2. 找到 “ServerBox”，选择 Small 或 Medium 类型并添加。
3. 在配置页面选择服务器和主指标。
4. 点击保存。
5. 点击主屏幕上的小组件可以手动刷新。

每个 Android 小组件实例都会单独保存服务器和指标选择，因此多个小组件可以显示不同内容。服务器列表由 App 提供；如果列表为空，请先添加一台配置了 Monitor 的服务器。

## Watch App

Watch App 需要 watchOS 10 或更新版本，并直接从 Monitor 读取数据。因此，它只显示 App 中已配置 Monitor 的服务器。这些服务器默认会同步；如需排除某台服务器，请打开 **iOS 设置 → 应用 → iOS → Watch 应用**。

### 配置步骤

1. 在 iPhone 上打开 ServerBox。
2. 打开 **设置 → 应用 → iOS → Watch 应用**。
3. 排除不想在手表上显示的服务器，其余 Monitor 服务器会同步。
4. 等待同步完成。

Watch App 中服务器页面按名称排序，与 App 中服务器列表的顺序无关。

添加**锁屏小组件**时，请使用系统小组件库并在那里选择服务器；ServerBox 内没有单独的锁屏小组件设置项。

## 故障排除

### 小组件或 Watch App 不更新

- 确认 Monitor 正在运行，且配置地址可访问。
- 检查 App 中保存的 Monitor 密码、证书和 `allowInsecure` 设置。
- iOS 和 macOS 系统决定刷新时间。请等待下次刷新，或删除后重新添加小组件。
- 点击 Android 小组件可手动刷新；打开其配置页确认服务器和指标选择。
- Watch 必须与 iPhone 配对。更改服务器设置后，在 iPhone 上打开 ServerBox 并等待同步。

### 小组件显示错误或没有服务器

- 在 App 中至少添加一台配置了 Monitor 的服务器。
- 检查 Monitor 的 HTTPS 地址、登录凭据和网络连接。
- 小组件直接使用 App 同步的服务器列表，不再读取旧版手动填写的 `/status` URL。如遇迁移提示，请按引导重新配置服务器。

## 安全性

- 优先使用 HTTPS。
- 非 loopback 地址使用明文 HTTP 时，必须在 App 中为该服务器开启**允许不安全 HTTP**。小组件 endpoint（`/api/v1/metrics`、`/api/v1/metrics/history`、`/api/v1/watch-token`）没有对应的 Monitor 开关；Monitor 的 `allow_insecure` 仅适用于 `[remote_access.terminal]` 和 `[remote_access.fs]`。
- 不要将 Monitor 凭据或小组件 token 写入公开文档或提交到版本控制。
