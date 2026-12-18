<div align="center">

# Winmarchy

### Windows 11 Pro × Apple Liquid Glass for [Omarchy](https://omarchy.org) & Hyprland

[![Omarchy](https://img.shields.io/badge/Omarchy-Hyprland%20Lua-111111?style=for-the-badge&logo=archlinux&logoColor=1793D1)](https://omarchy.org)
[![Hyprland](https://img.shields.io/badge/Hyprland-0.57+-0ea5e9?style=for-the-badge&logo=wayland&logoColor=white)](https://hyprland.org)
[![Quickshell](https://img.shields.io/badge/Shell-Quickshell%20QML-6366f1?style=for-the-badge&logo=qt&logoColor=41CD52)](https://quickshell.outfoxxed.me)
[![License: MIT](https://img.shields.io/badge/License-MIT-22c55e?style=for-the-badge)](LICENSE)

*A crafted Windows 11 desktop experience reimagined with Apple Liquid Glass materiality, native stacked full-screen window management, live multi-window taskbar previews, hover Snap Layouts, and freely draggable desktop widgets — built cleanly as a first-class Omarchy shell plugin.*

<br/>

![Winmarchy Liquid Glass Desktop](assets/hero-glass.png)

</div>

---

## Showcase

### Live & Minimized Multi-Window Taskbar Previews
Hover any running or minimized app icon on the taskbar to preview every window side-by-side — combining live GPU `ScreencopyView` capture for open windows with automatic pre-minimize snapshots and direct per-window `×` close buttons.

![Live and Minimized Multi-Window Taskbar Previews](assets/taskbar-previews.png)

### Windows 11 Aero Split & Hover Snap-Layout Picker
Snap windows effortlessly with `Super + Arrow` keys or hover the Maximize (`□`) button in the Top Navbar to choose from 6 visual Windows 11 Pro snap blueprints (`50/50`, `65/35`, `3-Column`, `Half + Quarters`, `4-Quadrant`, `Full / Center`).

![Windows 11 Aero Split and Hover Snap Layout Picker](assets/aero-split.png)

### Surface Styles & Layouts at a Glance

| Floating Liquid Islands | Minimalist Clear Mode |
| :---: | :---: |
| ![Floating Liquid Islands](assets/floating-liquid.png) | ![Minimalist Clear Mode](assets/clear-desktop.png) |
| Floating frosted pills with 4-pass vibrant blur & theme-adaptive sheen | Crystal-clear zero-blur surfaces with editorial frameless desktop widgets |

---

## Signature Features

- **Custom Full-Bar Omarchy Shell Plugin (`varx.taskbar`)**
  - **4 Surface Materials**: `Glass` (Apple Liquid Glass + 4-pass blur + theme-adaptive accent sheen), `Blurred` (Windows 11 Acrylic), `Clear` (crystal transparent, zero blur), and `Solid` (matte opaque).
  - **1-Click Desktop Presets**: Switch instantly between `Zen`, `Win 11`, `Liquid`, and `Clear` from the taskbar, desktop context menu, or Control Center.
  - **Calm Auto-Hide & Double-Click Lock**: Smooth `1250ms` grace delay + `14px` hover cushion on both bars. **Double-left-click empty space** on either the bottom taskbar or top navbar to toggle `Auto-Hide ↔ Locked`.
  - **Live Multi-Window Hover Previews**: Real `ScreencopyView` GPU capture for open windows + instant cached snapshots for minimized windows, side-by-side cards for multi-window apps, and direct `×` close buttons.
  - **Native App Finder & Power User Menu**: Searchable app launcher (`🔍`) + Windows `Win+X` style right-click menu on Start.

- **Apple Liquid Glass Top Navbar & Control Center**
  - **Zero Redundant App Titlebars**: Disables `hyprbars` and hides GTK3/GTK4/Firefox CSD `× _ □` buttons; clean Minimize / Maximize-Restore / Close controls live in the Top Navbar.
  - **Hover Snap-Layout Picker**: Hover (or right-click) Maximize `□` for 6 visual multi-zone snap blueprints.
  - **Live System Telemetry**: CPU, RAM, temperature, and network throughput with an expandable smooth Bézier sparkline & top-processes dashboard.
  - **Unified Control Center**: 2×2 live toggles (Night Light, Stay Awake, Desktop Widgets, Floating Islands), live PipeWire volume slider, Surface Material switcher, Presets, and quick actions (`Shot / Wall / Theme / Lock`).
  - **Built-in Focus Timer & Auto-Saved Quick Notes**.

- **4 Freely Draggable Desktop Glass Widgets**
  - **Minimal Monthly Calendar** (prev/next month navigation, click title to jump to today, accent today pill)
  - **Clock & Time-of-Day Greeting**
  - **System Monitor** (CPU/RAM hairlines, temp, network, click to launch `btop`)
  - **Now Playing Media Card** (MPRIS album art + transport controls)
  - Grab and drag any widget anywhere on the wallpaper — positions persist automatically across restarts, with `Reset Widget Positions` in the desktop right-click menu.

- **Authentic Windows 11 Window Lifecycle & Muscle Memory**
  - **Stacked Full-Screen Opening**: Every new app opens flush full-screen (`varx-maximized`, zero border/rounding) **without** minimizing or shrinking previous full-screen apps underneath.
  - **Click-to-Focus Stacking**: Hovering over a background window never steals focus until you click it.
  - **Double-Tap Mini-Layout Minimize**: Double-click empty desktop wallpaper, double-click the Top Navbar app title, or press `Alt + Double-Left-Click` on a mini-layout window to send it straight to the taskbar.
  - **Native Vector `Win11-Fluent` Cursor**: Clean SVG Hyprcursor (`.hlc`) + Xcursor theme applied consistently across Hyprland, GTK3, and GTK4.

---

## Quick Install

> **Requirements:** [Omarchy Linux](https://omarchy.org) with Hyprland (`0.55+` Lua config), `quickshell` (`omarchy-shell`), `python3`, `jq`, and `grim` (for minimized window preview thumbnails).

```bash
git clone https://github.com/mevarx/Winmarchy.git ~/Projects/winmarchy
cd ~/Projects/winmarchy
./install.sh
```

The installer automatically backs up your existing Hyprland, GTK, Firefox, and plugin files to `~/.config/winmarchy-backups/<timestamp>/` before applying changes, validates `varx.taskbar`, disables the stock Omarchy dock, activates Winmarchy, and reloads Hyprland & `omarchy-shell`.

> **Note:** Restart Firefox once after installing so `userChrome.css` removes Firefox's built-in titlebar buttons.

---

## Keybindings & Gestures

| Shortcut / Gesture | Action |
| :--- | :--- |
| `Super + ←` / `→` | Aero Snap window to left / right 50% half (or cycle quarters) |
| `Super + ↑` | Stack full-screen (`varx-maximized`) or snap half into top quarter |
| `Super + ↓` | Restore full-screen to mini layout, snap bottom quarter, or minimize |
| `Super + =` / `-` | Step floating window size up / down (`54% → 70% → 85% → Full-Screen`) |
| `Super + Ctrl + 1–9` | Send active window to workspace silently (stay on current workspace) |
| `Super + F1` | Open Live Keybind Cheat Sheet (`varx-keyhelp`) |
| `Super + X` | Open Quick System Commands palette (`varx-quick`) |
| `Super + M` | Minimize active window to taskbar (captures hover preview snapshot) |
| `Super + D` | Show Desktop / Restore Desktop toggle |
| `Super + E` | Open File Explorer |
| `Super + V` | Clipboard History |
| `Super + .` | Emoji Picker |
| `Super + Shift + S` | Region Snipping Tool (copy to clipboard) |
| `Super + L` | Lock Screen |
| `Alt + F4` | Close active window |
| `Ctrl + Shift + Esc` | Open Task Manager (`btop`) |
| `Double-Click` empty bar | Toggle `Auto-Hide ↔ Locked` on Top Navbar or Bottom Taskbar |
| `Double-Click` wallpaper | Minimize open mini windows / Show Desktop toggle |
| `Double-Click` Top Navbar title | Minimize mini-layout window (or restore full-screen to mini) |
| `Alt + Double-Left-Click` | Minimize a mini-layout window straight to the taskbar |
| `Shift + Click` / `Middle-Click` app icon | Launch a new window of that app |
| `Scroll Wheel` on multi-window icon | Cycle through open/minimized windows of that app |
| `2-Finger Scroll` | Windows 11 natural scroll ("down motion scrolls up") |
| `1-Finger Tap` / `2-Finger Tap` / `Bottom-Right Click` | Left-Click / Right-Click / Right-Click (Precision Touchpad) |
| `3-Finger Swipe ←` / `→` | Switch between open windows (`Alt+Tab` style) |
| `3-Finger Swipe ↓` / `↑` | Show Desktop (`Win+D`) / Open Start Launcher |
| `4-Finger Swipe ←` / `→` | Switch Virtual Desktops (Workspaces) |
| `4-Finger Swipe ↓` / `↑` | Minimize / Maximize-Restore active window |

---

## Repository Structure

```text
winmarchy/
├── install.sh                       # Safe, backup-first installer
├── uninstall.sh                     # Cleanly restores stock Omarchy bar & dock
├── assets/                          # Showcase screenshots
├── bin/
│   ├── varx-window-snap             # Aero Snap, 15 Snap Layout zones & stacked full-screen
│   ├── varx-window-minimize         # Snapshot-backed minimize to special:minimized
│   ├── varx-show-desktop            # Win + D Show Desktop toggle
│   └── varx-mini-doubletap          # Alt + Double-Left-Click mini-layout minimize
├── config/
│   ├── hypr/                        # Hyprland Lua overrides (hyprland, looknfeel, bindings)
│   ├── gtk-3.0/ & gtk-4.0/          # CSD-free button layout + Win11-Fluent cursor
│   ├── firefox/                     # user.js + userChrome.css (borderless tab strip)
│   └── omarchy/plugins/varx.taskbar/# Full-bar Quickshell plugin (Taskbar, TopNavbar, DesktopLayer, Popups)
└── icons/
    └── Win11-Fluent/                # Vector Hyprcursor (.hlc) + Xcursor theme
```

---

## Uninstall

To cleanly revert to stock Omarchy:

```bash
cd ~/Projects/winmarchy
./uninstall.sh
```

Your pre-install backups remain untouched in `~/.config/winmarchy-backups/`.

---

## Bundled Themes & Wallpapers

Winmarchy ships with two curated dark Omarchy themes out of the box (switch anytime via `Super + Ctrl + T` or `omarchy theme set <name>`):

- **`winmarchy-halo`** — Deep obsidian monochrome surfaces (`#090a0d`) with cool silver-ice (`#9cc5f8`) Liquid Glass accents and 3 curated mountain & obsidian wave wallpapers (`01-halo-peaks.jpg`, `02-obsidian-mist.jpg`, `04-obsidian-waves.jpg`).
- **`sumi`** *(by [HANCORE-linux](https://github.com/HANCORE-linux/omarchy-sumi-theme))* — Ink-black (`#020202`) palette with silver mint, steel blue, and cream highlights plus 7 6K atmospheric wallpapers (`1-gravity.webp` through `7-sumi.webp`). *(For the optional animated `.mp4` intro/loop backgrounds, run `omarchy theme install https://github.com/HANCORE-linux/omarchy-sumi-theme`.)*

---

## Credits & Inspirations

- **[omarchy-sumi-theme](https://github.com/HANCORE-linux/omarchy-sumi-theme)** by **HANCORE-linux** (MIT) — Sumi color palette, theme files, and 7 6K atmospheric wallpapers.
- **[LiquidGlass](https://github.com/OverShifted/LiquidGlass)** by **OverShifted** — Superellipse SDF bevel geometry and optical frost grain concepts.
- **[MacShell](https://github.com/0-ss/MacShell)** by **0-ss** — macOS Tahoe quartic bevel normals, Snell's Law lensing, directional specular rim, meniscus highlight, and corner-light border physics.
- **[halo-hyprland](https://github.com/f967vQkOxbAIMa1H/halo-hyprland)** — Smart floating window size stepping, silent workspace send, live keybind cheat sheet, and quick commands inspiration.
- **[eww](https://github.com/elkowar/eww)** by **elkowar** — Minimal geometric bar iconography and compact inline metric troughs.

---

## License

Released under the [MIT License](LICENSE).
