---
title: Terminal Palettes
description: Choose, import, and export the colors used by the SSH terminal
---

The SSH terminal has its own color palettes, separate from [app theme
packages](/docs/advanced/theme-packages/). A `.fsbt` theme styles the app; it
does not change the terminal's foreground, background, or 16 ANSI colors.

Settings are under **Settings → Terminal → General** in the **Theme** group.
The palette studio renders a live preview (with an inline **Dark / Bright**
slot switcher when **Theme** is **Auto**) above a 1-tap palette grid, followed
by **Theme** (**Auto**, **Bright**, or **Dark**) and **Follow app theme
background**. Use **Import** (or drag and drop palette files onto the studio)
to add palettes, and open any palette card's menu to export, apply to both
light and dark slots, or delete custom palettes without leaving the page.

## Built-in palettes

Each palette has a dark half and a light half. Light mode always reads the
light half of the light palette, and dark mode reads the dark half of the dark
palette.

- **ServerBox** — the default. The dark half is the original terminal theme.
  The light half has its own 16 ANSI colors, so full-screen TUI programs stay
  readable on a light background.
- **Catppuccin** — Mocha (dark) and Latte (light).
- **Solarized** — Solarized Dark and Solarized Light.

A change applies to terminals that are already open. Turn on **Follow app
theme background** if you prefer the terminal to sit on the app theme's own
background color whenever both share the same light/dark mode while keeping the
palette's foreground and 16 ANSI colors.

## Import and export

**Import** accepts:

- A **ServerBox terminal palette** JSON file, as described below. This is also
  what **Export** writes, so a palette can be exported and imported again.
- A **Windows Terminal** color scheme: a single scheme object, or a
  `settings.json` / file fragment with a `schemes` array. `purple` /
  `brightPurple` are read as magenta. If a `profiles` entry pairs
  `colorScheme: { "dark": ..., "light": ... }` using scheme names from
  `schemes`, those two become the palette's two halves. If a file has multiple
  unpaired schemes, you can select one or more schemes to import at once. A
  single scheme becomes the matching half (by background luminance) and the
  other half uses the ServerBox default.
- An XML **iTerm2** `.itermcolors` file (sRGB / Calibrated color space). The
  same single-scheme rule applies.

**Export** always writes the native ServerBox format, including both halves of
the current palette (built-in or imported).

Imported palettes can be deleted from the palette card's menu. The built-in
palettes cannot. Up to 32 imported palettes are stored in settings, and
imported files are limited to 512 KiB.

Imported palettes are part of the settings, so backups and sync carry them as
one list: when two devices import different palettes before they sync, the
later list replaces the earlier one, and the palette missing from it has to be
imported again. A light or dark slot that selected it falls back to ServerBox.

## ServerBox palette format

The file is JSON. A JSON Schema lives at
[`docs/schemas/serverbox-terminal-palette.schema.json`](https://github.com/lollipopkit/flutter_server_box/blob/main/docs/schemas/serverbox-terminal-palette.schema.json).

```json
{
  "format": "serverbox-terminal-palette",
  "version": 1,
  "id": "my-palette",
  "name": "My Palette",
  "dark": {
    "foreground": "#cdd6f4",
    "background": "#1e1e2e",
    "cursor": "#f5e0dc",
    "selection": "#585b70",
    "black": "#45475a",
    "red": "#f38ba8",
    "green": "#a6e3a1",
    "yellow": "#f9e2af",
    "blue": "#89b4fa",
    "magenta": "#f5c2e7",
    "cyan": "#94e2d5",
    "white": "#bac2de",
    "brightBlack": "#585b70",
    "brightRed": "#f38ba8",
    "brightGreen": "#a6e3a1",
    "brightYellow": "#f9e2af",
    "brightBlue": "#89b4fa",
    "brightMagenta": "#f5c2e7",
    "brightCyan": "#94e2d5",
    "brightWhite": "#a6adc8"
  },
  "light": {
    "foreground": "#4c4f69",
    "background": "#eff1f5",
    "cursor": "#dc8a78",
    "selection": "#acb0be",
    "black": "#5c5f77",
    "red": "#d20f39",
    "green": "#40a02b",
    "yellow": "#df8e1d",
    "blue": "#1e66f5",
    "magenta": "#ea76cb",
    "cyan": "#179299",
    "white": "#acb0be",
    "brightBlack": "#6c6f85",
    "brightRed": "#d20f39",
    "brightGreen": "#40a02b",
    "brightYellow": "#df8e1d",
    "brightBlue": "#1e66f5",
    "brightMagenta": "#ea76cb",
    "brightCyan": "#179299",
    "brightWhite": "#bcc0cc"
  }
}
```

- `format` must be `serverbox-terminal-palette`.
- `version` must be `1`. Other versions are refused.
- `id` is optional; the app assigns a unique one if it is missing or already
  used.
- `name` is the label in Settings.
- `dark` and `light` each need `foreground`, `background`, and the 16 ANSI
  colors (`black` through `white`, and `brightBlack` through `brightWhite`).
- `cursor` and `selection` are optional.
- Colors are `#RGB`, `#RRGGBB`, or `#AARRGGBB`.

Search-hit colors are not part of the file; the app keeps its own defaults for
those. OSC 10 and OSC 11 (remote requests to change the default foreground or
background) are not applied.
