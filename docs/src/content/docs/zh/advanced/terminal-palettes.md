---
title: 终端调色板
description: 选择、导入和导出 SSH 终端使用的颜色
---

SSH 终端有自己的调色板，与[应用主题包](/docs/zh/advanced/theme-packages/)是分开的。
`.fsbt` 主题包只影响应用外观，不会改终端的前景、背景或 16 色 ANSI 颜色。

设置位于 **设置 → 终端 → 通用** 下的 **主题** 分组。**主题**（**自动** / **亮** / **暗**）决定终端按亮色还是暗色显示。设为 **自动** 时，可分别选择 **亮色调色板** 和 **暗色调色板**（选同一套即自动在它的亮暗两半间切换）；固定为 **亮** 或 **暗** 时，只显示对应的 **亮色调色板** 或 **暗色调色板**。

## 内置调色板

每套调色板都有深色和浅色两半。浅色模式使用浅色调色板的浅色一半，深色模式使用深色调色板的深色一半。

- **ServerBox** — 默认方案。深色一半沿用原来的终端主题；浅色一半有独立的 16 色 ANSI 颜色，让全屏 TUI 在浅色背景上也能看清。
- **Catppuccin** — Mocha（深色）和 Latte（浅色）。
- **Solarized** — Solarized Dark 和 Solarized Light。

更改会应用到已经打开的终端。如果希望保留调色板的前景与 16 色 ANSI，但背景与外部应用融为一体，可开启 **跟随应用主题背景**（在终端与应用的亮暗模式一致时生效）。

## 导入和导出

**导入** 支持：

- **ServerBox 终端调色板** JSON 文件（见下文）。**导出** 也使用此格式，因此可以先导出再导回。
- **Windows Terminal** 配色：单个 scheme 对象，或带有 `schemes` 数组的 `settings.json` / 片段。`purple` / `brightPurple` 会读成品红。如果 `profiles` 中通过 `colorScheme: { "dark": ..., "light": ... }` 配对了 `schemes` 中的两套配色，它们会分别作为深浅两半；如果文件包含多套未配对的 scheme，导入时会让你选择其中一套。单套 scheme 按背景亮度放入对应的一半，另一半使用 ServerBox 默认颜色。
- XML 格式的 **iTerm2** `.itermcolors` 文件（支持 sRGB / Calibrated 色彩空间）。单套配色的规则同上。

**导出** 始终写出 ServerBox 原生格式，包含当前调色板（内置或导入）的深浅两半。

导入的调色板可以在同一面板中删除，内置调色板不能删除。设置中最多保存 32 套自定义调色板，单个导入文件上限为 512 KiB。

导入的调色板属于设置，备份和同步把它们作为一个列表传输：两台设备在同步前各自导入了不同的调色板时，较晚的列表会替换较早的列表，缺少的调色板需要重新导入，选中它的浅色或深色槽位回退到 ServerBox。

## ServerBox 调色板格式

文件为 JSON。JSON Schema 位于
[`docs/schemas/serverbox-terminal-palette.schema.json`](https://github.com/lollipopkit/flutter_server_box/blob/main/docs/schemas/serverbox-terminal-palette.schema.json)。

- `format` 必须是 `serverbox-terminal-palette`。
- `version` 必须为 `1`。其他版本会被拒绝。
- `id` 可选；缺失或与已有 id 冲突时，应用会分配一个唯一 id。
- `name` 是设置中显示的名称。
- `dark` 和 `light` 都需要 `foreground`、`background` 以及 16 色 ANSI 颜色（`black` 到 `white`，以及 `brightBlack` 到 `brightWhite`）。
- `cursor` 和 `selection` 可选。
- 颜色格式为 `#RGB`、`#RRGGBB` 或 `#AARRGGBB`。

搜索高亮颜色不属于该文件，应用会继续使用自己的默认值。OSC 10 / OSC 11（远端请求修改默认前景或背景）仍然不会被应用。
