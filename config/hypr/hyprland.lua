-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Customize Omarchy's hyprbars titlebar buttons into authentic Windows controls:
-- Close, Maximize/Restore, and Minimize (wired to varx-window-minimize so it
-- works cleanly with the stock dock turned off).
do
  local home = os.getenv("HOME") or ""
  local orig_load = hl.plugin and hl.plugin.load
  local function wrap_hyprbars()
    if hl.plugin and hl.plugin.hyprbars and hl.plugin.hyprbars.add_button and not hl.plugin.hyprbars._varx_wrapped then
      local orig_add = hl.plugin.hyprbars.add_button
      hl.plugin.hyprbars._varx_wrapped = true
      hl.plugin.hyprbars.add_button = function(btn)
        if type(btn) == "table" then
          if btn.shape == "tile" then
            return
          end
          if btn.shape == "minimize" then
            local copy = {}
            for k, v in pairs(btn) do copy[k] = v end
            copy.action = home .. "/.local/bin/varx-window-minimize %WINDOW%"
            return orig_add(copy)
          end
        end
        return orig_add(btn)
      end
    end
  end

  wrap_hyprbars()
  if orig_load then
    hl.plugin.load = function(path)
      local res = orig_load(path)
      wrap_hyprbars()
      return res
    end
  end
end

-- Replace Omarchy's macOS-style default touchpad gestures with Windows 11 Precision Touchpad gestures (defined in hypr/input.lua).
omarchy_default_gestures = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Disable redundant per-window hyprbars titlebars since window controls
-- (Minimize, Maximize/Restore, Close) now live cleanly in the glass Top Navbar,
-- giving apps maximum edge-to-edge screen space.
if hl.plugin and hl.plugin.hyprbars then
  hl.config({
    plugin = {
      hyprbars = {
        enabled = false,
      },
    },
  })
end
hl.window_rule({ match = { class = ".*" }, ["hyprbars:no_bar"] = true })

-- Stacked Windows-style maximized windows sit flush edge-to-edge with zero border & zero corner gap.
hl.window_rule({
  match = { fullscreen_state_internal = 1 },
  border_size = 0,
  rounding = 0,
})
hl.window_rule({
  match = { tag = "varx-maximized" },
  border_size = 0,
  rounding = 0,
})

-- Auto-maximize newly opened normal windows into stacked Windows full-screen geometry
-- (varx-maximized) so EVERY app opens full-screen without ever shrinking or minimizing
-- previously opened full-screen apps underneath!
do
  local home = os.getenv("HOME") or ""
  local function is_popup_or_dialog(win)
    local cls = string.lower(tostring(win.class or ""))
    if cls == "" then return true end
    local skip = {
      "xdg-desktop-portal",
      "polkit",
      "pinentry",
      "gcr-prompter",
      "pavucontrol",
      "blueman",
      "nm-connection-editor",
      "org.gnome.calculator",
      "omacalc",
    }
    for _, pat in ipairs(skip) do
      if string.find(cls, pat, 1, true) then
        return true
      end
    end
    local sz = win.size
    if type(sz) == "table" and tonumber(sz[1]) and tonumber(sz[2]) then
      if sz[1] > 0 and sz[2] > 0 and sz[1] < 420 and sz[2] < 320 then
        return true
      end
    end
    return false
  end

  hl.on("window.open", function(window)
    if not window or not window.workspace or (window.workspace.id or 0) < 1 then
      return
    end
    if window.xwayland and window.floating and not o.has_tag(window, "omarchy-mode-opened") then
      return
    end
    local addr = window.address
    hl.timer(function()
      local current = hl.get_window("address:" .. tostring(addr))
      if not current or not current.workspace or (current.workspace.id or 0) < 1 then
        return
      end
      if (current.fullscreen or 0) >= 2 then
        return
      end
      if is_popup_or_dialog(current) then
        return
      end
      hl.exec_cmd(home .. "/.local/bin/varx-window-snap max " .. tostring(current.address))
    end, { timeout = 60, type = "oneshot" })
  end)

  hl.on("window.close", function(window)
    if window and window.address then
      os.remove("/tmp/varx-previews/" .. string.lower(tostring(window.address)) .. ".jpg")
    end
  end)
end

-- Premium Windows-style taskbar, top navbar & desktop widget layer rules.
-- ignore_alpha = 0.12 ensures Clear mode (alpha 0) has zero blur while
-- Glass (alpha ~0.28) and Blurred (alpha ~0.64) get real frosted backdrop blur.
hl.layer_rule({
  match = { namespace = "^(varx-taskbar|varx-topbar|varx-desktop-widgets|varx-app-finder|varx-notes)$" },
  blur = true,
  ignore_alpha = 0.12,
  no_anim = true,
  animation = "none",
})

-- Cohesive frosted glass blur on Omarchy popups, menus, panels, and notifications.
hl.layer_rule({
  match = { namespace = "^(omarchy-menu|omarchy-notifications|omarchy-osd|omarchy-keyboard-panel|omarchy-clipboard|omarchy-emojis|omarchy-polkit|omarchy-reminders|omarchy-network-qr|omarchy-fingerprint|omarchy-dock-apps|omarchy-image-selector)$" },
  blur = true,
  ignore_alpha = 0.12,
})
