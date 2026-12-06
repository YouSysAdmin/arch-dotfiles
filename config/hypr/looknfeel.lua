-- Look and feel. Sizes and colors come from hypr/settings.lua.
-- https://wiki.hypr.land/configuring/core/config-options/

local settings = require("hypr.settings")
local look = settings.appearance
local c = require("hypr.theme")

local active_border = { colors = { c.rgba(c.accent, "ee"), c.rgba(c.magenta, "ee") }, angle = 45 }
local inactive_border = c.rgba(c.muted, "aa")

hl.config({
  general = {
    gaps_in = look.gaps_in,
    gaps_out = look.gaps_out,
    border_size = look.border_size,

    col = {
      active_border = active_border,
      inactive_border = inactive_border,
    },

    -- Resize windows by dragging their border.
    resize_on_border = true,
    extend_border_grab_area = 8,
    hover_icon_on_border = true,

    allow_tearing = false,
    layout = "dwindle",
  },

  decoration = {
    rounding = look.rounding,
    shadow = { enabled = false },
    blur = { enabled = false },
  },

  group = {
    col = {
      border_active = active_border,
      border_inactive = inactive_border,
    },
    groupbar = {
      font_size = 12,
      font_family = settings.shell.font,
      height = 22,
      gaps_in = 5,
      gaps_out = 0,
      indicator_height = 1,
      text_color = c.rgb(c.fg_bright),
      text_color_inactive = c.rgba(c.fg_dark, "ff"),
      col = {
        active = c.rgba(c.selection, "ff"),
        inactive = c.rgba(c.bg, "ff"),
      },
    },
  },

  animations = { enabled = look.animations },

  dwindle = {
    preserve_split = true,
    -- New windows always go right/below.
    force_split = 2,
  },

  master = { new_status = "master" },
  scrolling = { column_width = 0.49 },

  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    background_color = c.rgb(c.bg_darker),
    disable_scale_notification = true,
    focus_on_activate = true,
    on_focus_under_fullscreen = 1,
    -- VRR (monitors.vrr in settings; per monitor in the display panel).
    vrr = settings.monitors.vrr,
  },

  cursor = {
    hide_on_key_press = true,
    warp_on_change_workspace = 1,
  },

  binds = {
    hide_special_on_workspace_change = true,
  },
})

-- Animations: snappy, no workspace switch animation.
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1.0 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global", enabled = true, speed = 8, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 4.31, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 3.03, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.28, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.19, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.38, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.17, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 2.42, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.05, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3.2, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.2, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 1.43, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.11, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = false })

-- swaybg (misc/bin/wallpaper) swaps wallpapers by starting a new instance and
-- killing the old one. With layer animations the old one fades out on top of
-- the new one, so the previous wallpaper flashes back for a moment.
hl.layer_rule({ match = { namespace = "^wallpaper$" }, no_anim = true })
