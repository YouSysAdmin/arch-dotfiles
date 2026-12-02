-- What the settings panel (Quickshell, SUPER+CTRL+S) shows and how. Values and
-- defaults stay in hypr/settings.lua. This only describes fields that are safe
-- to change from a form. Every key here must exist in settings.lua's defaults
-- (checked on load, mismatches show at the top of the panel).
--
-- Field types:
--   bool                                   switch
--   number   min, max, step                 slider
--   choice   options = { "a", "b", ... }    buttons. An option can also be
--            { value = v, label = "..." } (v may be false or a number)
--   string                                 text field, applied on Enter
-- `note` is a hint shown under the label.
-- options_from = "laptop_rates": the options are "Default" plus the refresh
-- rates the built-in panel offers (filled in by settings.lua). The field is
-- hidden on machines without one.

return {
  {
    id = "keyboard",
    title = "Keyboard",
    icon = "󰌌",
    fields = {
      { key = "layouts", type = "string", label = "Layouts", note = "xkb layouts, comma separated" },
      { key = "variants", type = "string", label = "Variants", note = "one per layout, comma separated" },
      { key = "options", type = "string", label = "xkb options", note = "e.g. grp:caps_toggle (layout switch key)" },
      { key = "repeat_rate", type = "number", label = "Repeat rate", note = "keys per second", min = 10, max = 80, step = 1 },
      { key = "repeat_delay", type = "number", label = "Repeat delay", note = "ms before repeating starts", min = 100, max = 1000, step = 25 },
      { key = "numlock", type = "bool", label = "Num Lock on at start" },
      { key = "layout_per_window", type = "bool", label = "Layout per window", note = "each window remembers its own layout" },
    },
  },
  {
    id = "touchpad",
    title = "Touchpad and pointer",
    icon = "󰟸",
    fields = {
      { key = "natural_scroll", type = "bool", label = "Natural scrolling" },
      { key = "scroll_factor", type = "number", label = "Scroll speed", min = 0.1, max = 2, step = 0.05 },
      { key = "clickfinger", type = "bool", label = "Two-finger click is right click" },
      { key = "disable_while_typing", type = "bool", label = "Disable while typing" },
      { key = "disable_while_typing_in_games", type = "bool", label = "Disable while typing in games", note = "off lets WASD and touchpad aiming work together" },
      { key = "sensitivity", type = "number", label = "Pointer speed", note = "all pointing devices", min = -1, max = 1, step = 0.05 },
    },
  },
  {
    id = "appearance",
    title = "Appearance",
    icon = "󰏘",
    fields = {
      { key = "gaps_in", type = "number", label = "Gaps between windows", min = 0, max = 30, step = 1 },
      { key = "gaps_out", type = "number", label = "Gaps at screen edges", min = 0, max = 40, step = 1 },
      { key = "border_size", type = "number", label = "Border width", min = 0, max = 6, step = 1 },
      { key = "rounding", type = "number", label = "Corner radius", min = 0, max = 20, step = 1 },
      { key = "animations", type = "bool", label = "Animations" },
      { key = "terminal_opacity", type = "string", label = "Terminal opacity", note = "active and inactive, e.g. 0.97 0.9" },
    },
  },
  {
    id = "fonts",
    title = "Fonts",
    icon = "󰛖",
    fields = {
      { key = "sans", type = "string", label = "Sans-serif" },
      { key = "serif", type = "string", label = "Serif" },
      { key = "mono", type = "string", label = "Monospace" },
      { key = "emoji", type = "string", label = "Emoji" },
      { key = "ui_size", type = "number", label = "GTK interface size", min = 8, max = 20, step = 1 },
      { key = "antialias", type = "choice", label = "Antialiasing", note = "rgb/bgr: subpixel", options = { "grayscale", "rgb", "bgr", "none" } },
      { key = "hinting", type = "choice", label = "Hinting", options = { "none", "slight", "medium", "full" } },
      { key = "embedded_bitmaps", type = "bool", label = "Embedded bitmaps", note = "pixel glyphs some fonts carry for small sizes" },
      { key = "stem_darkening", type = "bool", label = "Stem darkening", note = "thicker thin strokes; after the next login" },
    },
  },
  {
    id = "monitors",
    title = "Display",
    icon = "󰍹",
    fields = {
      { key = "laptop_refresh", type = "choice", label = "Laptop panel at login", note = "Default: the panel's own rate",
        options_from = "laptop_rates" },
    },
  },
  {
    id = "shell",
    title = "Bar",
    icon = "󰍜",
    fields = {
      { key = "bar_height", type = "number", label = "Height", min = 20, max = 40, step = 1 },
      { key = "font", type = "string", label = "Font" },
      { key = "font_size", type = "number", label = "Font size", min = 8, max = 20, step = 1 },
      { key = "clock_format", type = "string", label = "Clock format", note = "Qt date format, e.g. dddd HH:mm" },
      { key = "clock_format_long", type = "string", label = "Clock format (clicked)" },
      { key = "clock_locale", type = "string", label = "Clock locale", note = "e.g. en_US, uk_UA" },
      { key = "workspaces_shown", type = "number", label = "Workspaces always shown", min = 1, max = 10, step = 1 },
      { key = "update_check_minutes", type = "number", label = "Update check every (min)", min = 5, max = 240, step = 5 },
      { key = "public_ip_url", type = "string", label = "Public IP service", note = "empty turns it off" },
    },
  },
  {
    id = "apps",
    title = "Apps",
    icon = "󰀻",
    fields = {
      { key = "terminal", type = "string", label = "Terminal", note = "SUPER+RETURN (current directory), SUPER+SHIFT+RETURN (home)" },
      { key = "browser", type = "string", label = "Browser", note = "SUPER+SHIFT+B" },
      { key = "files", type = "string", label = "File manager", note = "SUPER+SHIFT+F" },
    },
  },
}
