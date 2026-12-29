# Omarchy Lock Keys

A lightweight [Omarchy](https://omarchy.org/) shell plugin that displays **Caps Lock** and **Num Lock** indicators in the status bar and triggers Omarchy's native on-screen display (OSD) whenever either key is toggled.

![Omarchy Lock Keys preview](preview.png)

## Features

- **Bar indicators**: Displays crisp Material Nerd Font icons (`󰪛` for Caps Lock highlighted in the theme's urgent color, `󰎠` for Num Lock) or compact `CAPS` / `NUM` text labels.
- **Native OSD alerts**: Automatically pops up Omarchy's built-in OSD (`omarchy-osd`) when Caps Lock or Num Lock turns on or off.
- **Interactive popup card**: Left-click the bar widget to view current status and toggle settings live without editing config files.
- **Zero-subprocess steady state**: Reads Linux `/sys/class/leds/*::{capslock,numlock}/brightness` directly via Quickshell `FileView`, with automatic `hyprctl devices -j` fallback for LED-less keyboards and VMs.
- **Multi-monitor safe**: Runs a single background service (`Service.qml`) shared across all bar instances.
- **Theme, orientation & language aware**: Follows your active Omarchy theme, horizontal/vertical bar orientation, animations toggle, and display language (`en`, `pt-BR`, `es`).

## Install

```bash
omarchy plugin add https://github.com/ferllon/omarchy-lock-keys.git --enable
```

## Configuration

Click the widget in the bar to toggle common options directly, or configure any option from the CLI:

```bash
# Always show both indicators (dimmed when off) instead of hiding inactive ones
omarchy bar set ferllon.lock-keys onlyWhenActive false --json

# Use CAPS / NUM text labels instead of icons
omarchy bar set ferllon.lock-keys style text

# Disable on-screen OSD alerts (bar indicator only)
omarchy bar set ferllon.lock-keys showOsd false --json

# Change OSD duration in milliseconds (400–4000)
omarchy bar set ferllon.lock-keys osdDuration 1500 --json

# Track only Caps Lock (hide Num Lock)
omarchy bar set ferllon.lock-keys showNum false --json
```

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `showOsd` | `boolean` | `true` | Show Omarchy's native OSD when toggled |
| `osdDuration` | `integer` | `1200` | OSD display duration in milliseconds (`400`–`4000`) |
| `showCaps` | `boolean` | `true` | Track and display Caps Lock |
| `showNum` | `boolean` | `true` | Track and display Num Lock |
| `onlyWhenActive` | `boolean` | `true` | Hide indicators when their lock key is off |
| `style` | `string` | `"icons"` | `"icons"` (`󰪛` / `󰎠`) or `"text"` (`CAPS` / `NUM`) |

## Update / Remove

```bash
omarchy plugin update ferllon.lock-keys
omarchy plugin remove ferllon.lock-keys
```

## License

MIT — see [LICENSE](LICENSE).
