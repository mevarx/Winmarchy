-- Premium Windows-inspired Hyprland look & feel for Omarchy.

hl.env("HYPRCURSOR_THEME", "Win11-Fluent")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Win11-Fluent")
hl.env("XCURSOR_SIZE", "24")

hl.config({
  general = {
    gaps_in = 0,
    gaps_out = 0,
    border_size = 1,
    col = {
      -- Ultra-subtle whisper hairline (macOS / Windows 11 Mica) — zero bright glow
      active_border = "rgba(ffffff18)",
      inactive_border = "rgba(ffffff08)",
    },
    resize_on_border = true,
    extend_border_grab_area = 10,
    hover_icon_on_border = true,
  },

  decoration = {
    rounding = 10,
    rounding_power = 3,

    dim_inactive = false,

    shadow = {
      enabled = true,
      range = 24,
      render_power = 3,
      color = "rgba(00000042)",
      color_inactive = "rgba(0000001e)",
    },

    blur = {
      enabled = true,
      size = 10,
      passes = 4,
      new_optimizations = true,
      xray = false,
      noise = 0.012,
      contrast = 1.02,
      brightness = 0.88,
      vibrancy = 0.42,
      vibrancy_darkness = 0.20,
      popups = true,
    },
  },

  animations = {
    enabled = true,
  },

  -- Authentic Windows click-to-focus stacking behavior: hovering over a
  -- background window never steals focus away from the active window.
  input = {
    follow_mouse = 2,
    float_switch_override_focus = 0,
  },

  misc = {
    mouse_move_focuses_monitor = false,
  },
})

-- Clean Fluent-style animation curves: crisp, responsive, zero bounce.
hl.curve("fluentOut", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("fluentInOut", { type = "bezier", points = { { 0.4, 0.0 }, { 0.2, 1.0 } } })
hl.curve("fluentSnap", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })

hl.animation({ leaf = "global", enabled = true, speed = 6, bezier = "fluentOut" })
hl.animation({ leaf = "border", enabled = true, speed = 4.0, bezier = "fluentOut" })
hl.animation({ leaf = "windows", enabled = true, speed = 3.2, bezier = "fluentSnap" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.2, bezier = "fluentOut", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.0, bezier = "fluentInOut", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3.2, bezier = "fluentSnap" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.8, bezier = "fluentOut" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.4, bezier = "fluentInOut" })
hl.animation({ leaf = "fade", enabled = true, speed = 2.2, bezier = "fluentOut" })
hl.animation({ leaf = "layers", enabled = true, speed = 2.8, bezier = "fluentOut" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 2.6, bezier = "fluentOut", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.6, bezier = "fluentInOut", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.2, bezier = "fluentOut", style = "slidefade 15%" })
