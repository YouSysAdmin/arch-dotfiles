-- Settings you are likely to tune, in one place.
--
-- Values are merged in this order (later wins):
--   1. the defaults below
--   2. the hardware profile for this model (hypr/hardware/<profile>.lua, `settings`)
--   3. changes made in the settings panel (SUPER+CTRL+S), kept in
--      ~/.local/state/hypr/settings-ui.lua. The fields it offers are listed in
--      hypr/settings-schema.lua
--   4. ~/.config/hypr/settings-local.lua, your overrides for this computer (not in git).
--      A value set here wins and shows as locked in the panel:
--        return {
--          monitors = { scale = { ["eDP-*"] = 1.25 } },
--          keyboard = { layouts = "us,de" },
--          theme = "gruvbox",
--        }
-- Save the file and Hyprland reloads its config, applying the change.
--
-- The `shell` section (plus the terminal, the colors and the list of themes) is also written to
-- $XDG_RUNTIME_DIR/hypr-settings.json for the Quickshell bar, which picks up
-- changes right away.

local defaults = {
  monitors = {
    -- Scale per output, by name (`hyprctl monitors` shows them). `*` matches
    -- anything and the most specific match wins. "auto" lets Hyprland pick.
    -- A scale picked in the display panel (SUPER+CTRL+D) takes precedence.
    scale = {
      ["*"] = "auto",
    },

    -- Laptop built-in panels (eDP-*) switch to this refresh rate at login when
    -- they offer it, to save power. False keeps the panel's own default. The
    -- display panel (SUPER+CTRL+D) changes it for the session.
    laptop_refresh = 60,
  },

  -- Apps opened by keybindings. Terminal apps in the launcher also use the
  -- terminal (as `<terminal> -e <command>`).
  apps = {
    terminal = "ghostty",     -- SUPER+RETURN (here), SUPER+SHIFT+RETURN (home)
    browser = "firefox",      -- SUPER+SHIFT+B
    files = "nautilus --new-window", -- SUPER+SHIFT+F
  },

  keyboard = {
    layouts = "us,ua",        -- xkb layouts, comma separated
    variants = "",            -- xkb variants, one per layout
    -- grp:caps_toggle: Caps Lock switches layouts (Shift+Caps Lock is Caps Lock).
    -- grp_led:caps: the Caps Lock LED is on while the second layout is active.
    options = "grp:caps_toggle,grp_led:caps",
    repeat_rate = 40,         -- keys per second
    repeat_delay = 250,       -- ms before repeating starts
    numlock = true,           -- Num Lock on at start
    layout_per_window = true, -- each window remembers its own layout
  },

  touchpad = {
    natural_scroll = true,
    scroll_factor = 0.4,
    clickfinger = true,       -- two-finger click = right click
    disable_while_typing = true,
    disable_while_typing_in_games = false, -- WASD + touchpad aiming needs this off
    sensitivity = 0,          -- -1.0 .. 1.0, pointer speed for all devices
  },

  appearance = {
    gaps_in = 5,              -- between windows
    gaps_out = 10,            -- between windows and screen edges
    border_size = 2,
    rounding = 0,             -- window corner radius
    animations = true,
    terminal_opacity = "0.97 0.9", -- active / inactive
  },

  -- Fonts for all apps: written as a fontconfig file and GTK settings by
  -- hypr/theme.lua. Run `fc-match sans-serif` to see what you get.
  fonts = {
    sans = "Noto Sans",
    serif = "Noto Serif",
    mono = "JetBrainsMono Nerd Font",
    emoji = "Noto Color Emoji",
    ui_size = 11,              -- GTK interface font size
    antialias = "grayscale",   -- grayscale, rgb, bgr, vrgb, vbgr (subpixel) or none
    hinting = "slight",        -- none, slight, medium, full
    embedded_bitmaps = false,  -- pixel glyphs some fonts carry for small sizes
    stem_darkening = false,    -- thicker thin strokes. Needs a new login
  },

  -- Color theme: a file in hypr/themes/ (tokyo-night, catppuccin, gruvbox, nord,
  -- rose-pine, everforest, kanagawa, matte-black). The theme picker
  -- (SUPER+CTRL+T) overrides this for this computer, see hypr/theme.lua.
  theme = "tokyo-night",

  -- Single colors on top of the theme, e.g. { accent = "#9ece6a" }. Keys:
  -- accent, bg, bg_dark, bg_darker, bg_light, selection, muted, fg, fg_dark,
  -- fg_bright, red, orange, yellow, green, cyan, blue, magenta.
  colors = {},

  -- Quickshell bar.
  shell = {
    bar_height = 26,
    font = "JetBrainsMono Nerd Font",
    font_size = 12,
    clock_format = "dddd HH:mm",  -- Qt date format. Click the clock for clock_format_long
    clock_format_long = "dddd, d MMMM yyyy  HH:mm",
    clock_locale = "en_US",
    workspaces_shown = 5,         -- always shown, even when empty

    -- Bar widgets, left to right, per area. In `center` the clock stays in the
    -- middle. What comes before it sits on its left, what comes after on its
    -- right. Names: workspaces, clock, media, updates, dnd (do not disturb, shown
    -- while it's on), tray, keyboard, network,
    -- bluetooth, volume, display, battery, plugins (every plugin's widget) or
    -- plugin:<id>. Leave a name out to hide that widget.
    bar = {
      left = { "workspaces", "media" },
      center = { "clock", "updates" },
      right = { "dnd", "plugins", "tray", "keyboard", "network", "bluetooth", "volume", "display", "battery" },
    },
    update_check_minutes = 30,    -- how often to look for package updates
    -- Public IP in the network panel, fetched each time it opens.
    -- Any URL that answers with the bare address. "" turns it off.
    public_ip_url = "https://checkip.amazonaws.com",

    -- Plugins: directories with a Main.qml (loaded once) and/or a BarWidget.qml
    -- (shown on every bar, left of the tray). `path` is relative to
    -- ~/.config/quickshell/plugins, or absolute or ~/... paths. `settings` are passed
    -- to the plugin. Only plugins listed here are loaded. See docs/DEVELOPMENT.md, "Plugins".
    -- Tailscale, for example (also `sudo pacman -S tailscale`, then ./install):
    --   plugins = { { path = "tailscale", settings = { refresh_seconds = 30 } } },
    plugins = {},
  },
}

-- Lists ({ "a", "b" }) are values: an override replaces them instead of
-- merging item by item.
local function is_list(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  for i = 1, n do
    if t[i] == nil then return false end
  end
  return n > 0
end

local function merge(base, over)
  for key, value in pairs(over or {}) do
    if type(value) == "table" and type(base[key]) == "table" and not is_list(value) then
      merge(base[key], value)
    else
      base[key] = value
    end
  end
  return base
end

local function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = copy(v) end
  return out
end

-- Defaults plus the hardware profile: what "Reset" in the panel goes back to.
local base = merge(defaults, require("hypr.hardware").settings)

-- The settings panel's changes. Read with dofile, so Hyprland doesn't watch
-- the file. The panel reloads the config after writing it. Only fields from
-- the schema, with the right type, are taken.
local schema = require("hypr.settings-schema")

-- Options that depend on the hardware: the built-in panel's refresh rates at
-- its current resolution, whole Hz (monitors.lua matches within 1 Hz).
local function laptop_rates()
  for _, m in ipairs(hl.get_monitors()) do
    if m.name:match("^eDP") then
      local seen, rates = {}, {}
      for _, mode in ipairs(m.available_modes or {}) do
        local hz = math.floor(mode.refresh_rate + 0.5)
        if mode.width == m.width and mode.height == m.height and not seen[hz] then
          seen[hz] = true
          table.insert(rates, hz)
        end
      end
      table.sort(rates)
      local options = { { value = false, label = "Default" } }
      for _, hz in ipairs(rates) do
        table.insert(options, { value = hz, label = hz .. " Hz" })
      end
      return options
    end
  end
end
for _, section in ipairs(schema) do
  for i = #section.fields, 1, -1 do
    local field = section.fields[i]
    if field.options_from == "laptop_rates" then
      field.options = laptop_rates()
      if not field.options then table.remove(section.fields, i) end
    end
  end
end
local ui_file = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr/settings-ui.lua"
local ui = {}
local ok_ui, ui_raw = pcall(dofile, ui_file)
if ok_ui and type(ui_raw) == "table" then
  for _, section in ipairs(schema) do
    for _, field in ipairs(section.fields) do
      local v = nil
      if type(ui_raw[section.id]) == "table" then
        v = ui_raw[section.id][field.key]
      end
      local want = (field.type == "bool" and "boolean") or (field.type == "number" and "number") or "string"
      local valid = v ~= nil and type(v) == want
      if v ~= nil and field.type == "choice" then
        valid = false
        for _, o in ipairs(field.options) do
          if (type(o) == "table" and o.value or o) == v then valid = true end
        end
      end
      if valid then
        ui[section.id] = ui[section.id] or {}
        ui[section.id][field.key] = v
      end
    end
  end
end

local settings = merge(copy(base), ui)

-- Through require (not dofile) so Hyprland watches the file and reloads on save.
local ok, user = pcall(require, "hypr.settings-local")
if not (ok and type(user) == "table") then
  user = {}
end
merge(settings, user)

-- Theme: the picker's choice if there is one, else `theme` above. The final
-- palette is the theme's colors with `colors` on top.
local config_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr"
local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr-theme"

local function theme_exists(id)
  local f = id and io.open(config_dir .. "/themes/" .. id .. ".lua", "r")
  if f then f:close() end
  return f ~= nil
end

local selected
local sf = io.open(state_dir .. "/selected", "r")
if sf then
  selected = (sf:read("*l") or ""):match("^[%w%-_]+$")
  sf:close()
end
local theme_id = theme_exists(selected) and selected or (theme_exists(settings.theme) and settings.theme or "tokyo-night")
local theme = require("hypr.themes." .. theme_id)

settings.theme = theme_id
settings.theme_info = { id = theme_id, name = theme.name, mode = theme.mode or "dark", terminal_theme = theme.terminal_theme }
settings.colors = merge(merge({}, theme.colors), settings.colors)

-- All themes, for the picker: id, name, mode and palette.
local themes = {}
local ls = io.popen("ls '" .. config_dir .. "/themes' 2>/dev/null")
if ls then
  for file in ls:lines() do
    local id = file:match("^([%w%-_]+)%.lua$")
    if id then
      local ok_t, t = pcall(dofile, config_dir .. "/themes/" .. file)
      if ok_t and type(t) == "table" then
        themes[id] = { name = t.name or id, mode = t.mode or "dark", colors = t.colors }
      end
    end
  end
  ls:close()
end

-- Minimal JSON for the bar: tables with string keys, strings, numbers, booleans.
local function json(value)
  local t = type(value)
  if t == "table" and is_list(value) then
    local parts = {}
    for _, v in ipairs(value) do
      table.insert(parts, json(v))
    end
    return "[" .. table.concat(parts, ",") .. "]"
  elseif t == "table" then
    local parts = {}
    for k, v in pairs(value) do
      table.insert(parts, string.format("%q:%s", tostring(k), json(v)))
    end
    return "{" .. table.concat(parts, ",") .. "}"
  elseif t == "string" then
    return '"' .. value:gsub('[%c"\\]', function(c)
      return string.format("\\u%04x", c:byte())
    end) .. '"'
  else
    return tostring(value)
  end
end

local shell = merge({ terminal = settings.apps.terminal }, settings.shell)

-- The settings panel: the schema with each field's current value, the value
-- "Reset" goes back to, whether the panel changed it and whether
-- settings-local.lua pins it.
local panel = { sections = {}, errors = {} }
for _, section in ipairs(schema) do
  local fields = {}
  for _, field in ipairs(section.fields) do
    local f = copy(field)
    local defined = type(base[section.id]) == "table" and base[section.id][field.key] ~= nil
    if not defined then
      table.insert(panel.errors, "settings-schema.lua: " .. section.id .. "." .. field.key .. " is not in settings.lua")
    else
      f.value = settings[section.id][field.key]
      f.base = base[section.id][field.key]
      f.changed = ui[section.id] ~= nil and ui[section.id][field.key] ~= nil
      f.locked = type(user[section.id]) == "table" and user[section.id][field.key] ~= nil
      table.insert(fields, f)
    end
  end
  if #fields > 0 then
    table.insert(panel.sections, { id = section.id, title = section.title, icon = section.icon, fields = fields })
  end
end
panel.file = ui_file
panel.ui = ui
shell.colors = settings.colors
shell.theme = theme_id
shell.themes = themes

-- Plugins, resolved to directories that exist, with which entry points they have.
local qs_plugins = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/quickshell/plugins"
local function file_exists(path)
  local h = io.open(path, "r")
  if h then h:close() end
  return h ~= nil
end
local plugins = {}
for _, entry in ipairs(settings.shell.plugins or {}) do
  if type(entry) == "string" then entry = { path = entry } end
  local path = entry.path or ""
  local dir = path:sub(1, 1) == "/" and path
    or path:sub(1, 2) == "~/" and (os.getenv("HOME") .. path:sub(2))
    or (qs_plugins .. "/" .. path)
  dir = dir:gsub("/+$", "")
  local main, bar = file_exists(dir .. "/Main.qml"), file_exists(dir .. "/BarWidget.qml")
  if main or bar then
    table.insert(plugins, {
      id = dir:match("([^/]+)$"),
      dir = dir,
      main = main,
      bar = bar,
      settings = entry.settings or {},
    })
  end
end
shell.plugins = plugins
shell.settings_panel = panel
local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-settings.json", "w")
if f then
  f:write(json({ shell = shell }), "\n")
  f:close()
end

return settings
