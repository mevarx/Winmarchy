-- Windows 11 Precision Touchpad input & gesture overrides for Omarchy / Hyprland.

local home = os.getenv("HOME") or ""

hl.config({
  input = {
    touchpad = {
      -- Windows 11 default ("Down motion scrolls up" / Natural Scrolling)
      natural_scroll = true,

      -- Windows-style physical click zones: bottom-right corner = Right-Click, anywhere else = Left-Click
      -- (2-finger tap also triggers Right-Click via tap_button_map = "lrm")
      clickfinger_behavior = false,
      ["tap-to-click"] = true,
      tap_button_map = "lrm",
      ["tap-and-drag"] = true,

      scroll_factor = 0.6,
      disable_while_typing = true,
    },
  },
})

-- ------------------------------------------------------------------ Windows 11 3-Finger Gestures
-- 3-Finger Left / Right: Switch between open apps (Alt+Tab / Alt+Shift+Tab feel)
hl.gesture({
  fingers = 3,
  direction = "left",
  action = function()
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom" }))
  end,
})
hl.gesture({
  fingers = 3,
  direction = "right",
  action = function()
    hl.dispatch(hl.dsp.window.cycle_next())
  end,
})

-- 3-Finger Down: Show Desktop (minimize open windows to taskbar, swipe again or Win+D to restore)
hl.gesture({
  fingers = 3,
  direction = "down",
  action = function()
    hl.exec_cmd(home .. "/.local/bin/varx-show-desktop")
  end,
})

-- 3-Finger Up: Open Start / App Launcher (Task View feel)
hl.gesture({
  fingers = 3,
  direction = "up",
  action = function()
    hl.dispatch(hl.dsp.global("omarchy:menu.root"))
  end,
})

-- ------------------------------------------------------------------ Windows 11 4-Finger Gestures
-- 4-Finger Left / Right: Switch Virtual Desktops (Workspaces)
hl.gesture({
  fingers = 4,
  direction = "left",
  action = function()
    hl.dispatch(hl.dsp.focus({ workspace = "r-1" }))
  end,
})
hl.gesture({
  fingers = 4,
  direction = "right",
  action = function()
    hl.dispatch(hl.dsp.focus({ workspace = "r+1" }))
  end,
})

-- 4-Finger Down: Minimize active window to taskbar
hl.gesture({
  fingers = 4,
  direction = "down",
  action = function()
    hl.exec_cmd(home .. "/.local/bin/varx-window-minimize")
  end,
})

-- 4-Finger Up: Maximize / Restore active window
hl.gesture({
  fingers = 4,
  direction = "up",
  action = function()
    hl.exec_cmd(home .. "/.local/bin/varx-window-snap toggle-max")
  end,
})
