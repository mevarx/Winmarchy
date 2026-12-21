-- Personal Windows 11 keybinding overrides for Omarchy / Hyprland.

local home = os.getenv("HOME") or ""

-- Windows 11 Aero Snap (Super + Arrow keys):
-- Left/Right snap to 50% halves (or move between left/right quarters);
-- Up stacks full-screen (or snaps a half into top quarter);
-- Down restores from full-screen, snaps a half into bottom quarter, or minimizes.
o.rebind("SUPER + LEFT", "Snap window left (Windows split)", home .. "/.local/bin/varx-window-snap left")
o.rebind("SUPER + RIGHT", "Snap window right (Windows split)", home .. "/.local/bin/varx-window-snap right")
o.rebind("SUPER + UP", "Maximize / snap window up", home .. "/.local/bin/varx-window-snap up")
o.rebind("SUPER + DOWN", "Restore / snap window down / minimize", home .. "/.local/bin/varx-window-snap down")

-- Minimize active window to taskbar (saves live preview thumbnail beforehand).
o.rebind("SUPER + M", "Minimize window to taskbar", home .. "/.local/bin/varx-window-minimize")

-- Double-tap mini-layout window with ALT + Left-Click to minimize straight to taskbar
-- (preserves normal word-selection double-click and SUPER + Drag window moving).
o.rebind("ALT + mouse:272", "Double-tap mini window to minimize", home .. "/.local/bin/varx-mini-doubletap")

-- Smart window size stepping (Halo-inspired: 54% -> 70% -> 85% -> Full-Screen):
o.rebind("SUPER + EQUAL", "Step window size up", home .. "/.local/bin/varx-window-snap step-up")
o.rebind("SUPER + MINUS", "Step window size down", home .. "/.local/bin/varx-window-snap step-down")

-- Send active window to workspace 1-9 silently (stay on current workspace):
for ws = 1, 9 do
  o.rebind("SUPER + CTRL + " .. tostring(ws), "Send window silently to workspace " .. tostring(ws), o.workspaces.move_window(ws, false))
end

-- Live Keybind Cheat Sheet & Quick System Commands (Halo-inspired):
o.rebind("SUPER + F1", "Winmarchy Keybind Cheat Sheet", { tui = home .. "/.local/bin/varx-keyhelp", focus = true })
o.rebind("SUPER + X", "Winmarchy Quick Commands", { tui = home .. "/.local/bin/varx-quick", focus = true })

-- Winmarchy App Finder & Control Center (replaces default Omarchy menu / stock panels):
o.rebind("SUPER + SPACE", "Winmarchy App Finder (Win + Space)", { ipc = "varx.taskbar.toggleFinder" })
o.rebind("SUPER + ALT + SPACE", "Winmarchy App Finder", { ipc = "varx.taskbar.toggleFinder" })
o.rebind("SUPER + A", "Quick Settings / Control Center (Win + A)", { ipc = "varx.taskbar.toggleControlCenter" })
o.rebind("SUPER + CTRL + A", "Sound / Control Center", { ipc = "varx.taskbar.toggleControlCenter" })
o.rebind("SUPER + CTRL + B", "Bluetooth / Control Center", { ipc = "varx.taskbar.toggleControlCenter" })
o.rebind("SUPER + CTRL + N", "Network / Control Center", { ipc = "varx.taskbar.toggleControlCenter" })
o.rebind("SUPER + CTRL + P", "Battery / Control Center", { ipc = "varx.taskbar.toggleControlCenter" })
o.rebind("SUPER + CTRL + X", "Agents", { panel = "omarchy.agents" })

-- Authentic Windows 11 muscle-memory shortcuts:
o.rebind("SUPER + D", "Show / restore desktop (Win + D)", home .. "/.local/bin/varx-show-desktop")
o.rebind("SUPER + E", "Open File Explorer (Win + E)", "omarchy-launch-files")
o.rebind("SUPER + V", "Clipboard History (Win + V)", { panel = "omarchy.clipboard" })
o.rebind("SUPER + PERIOD", "Emoji Picker (Win + .)", { panel = "omarchy.emojis" })
o.rebind("SUPER + L", "Lock Screen (Win + L)", "omarchy system lock")
o.rebind("SUPER + SHIFT + S", "Snipping Tool (Win + Shift + S)", "omarchy capture screenshot region copy")
o.rebind("ALT + F4", "Close active window (Alt + F4)", hl.dsp.window.close())
o.rebind("CTRL + SHIFT + ESCAPE", "Task Manager (btop)", { tui = "btop", focus = true })
