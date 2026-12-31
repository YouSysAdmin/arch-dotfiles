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

local lib = require("hypr.lib")

-- The theme when neither the picker nor `theme` below names one that exists.
local default_theme = "retro-stripes"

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

    -- Color profiles (ICC), by output name or by the monitor's make and model
    -- as `hyprctl monitors` describes it (e.g. "BOE NE160WUM-NX2"), `*`
    -- allowed; the most specific match wins. A path is absolute, ~/..., or
    -- relative to ~/.config/hypr. Hardware profiles bring their panel's.
    -- color_profiles = false ignores them all.
    icc = {},
    color_profiles = true,

    -- Colors on monitors with a wider gamut than sRGB (most "P3" or "HDR"
    -- monitors): "srgb" treats them as sRGB, as Hyprland does by default, so
    -- ordinary content looks oversaturated; "edid" maps it to the gamut the
    -- monitor reports. Chosen per monitor in the display panel; this is for
    -- monitors not chosen there. A color profile (icc) takes precedence.
    color = "srgb",

    -- Variable refresh rate on monitors that can do it: 0 off, 1 always,
    -- 2 only for fullscreen windows (games, video; no flicker on the desktop).
    -- Chosen per monitor in the display panel; this is for the rest.
    vrr = 2,

    -- HDR, for monitors that support it: switched per monitor in the display
    -- panel (SUPER+CTRL+D) and remembered per model. "hdredid" takes the
    -- brightness range from the monitor's EDID, "hdr" uses Hyprland's
    -- defaults. In HDR the monitor's own brightness setting no longer counts:
    -- sdr_luminance is how bright white is in ordinary (SDR) content, in nits
    -- (Hyprland's own 80 looks dim; 200-250 is about a monitor in SDR mode).
    -- It and sdr_saturation are where the panel's sliders start.
    hdr_mode = "hdredid",
    sdr_luminance = 200,
    sdr_saturation = 1.0,
  },

  -- Apps opened by keybindings. Terminal apps in the launcher also use the
  -- terminal (as `<terminal> -e <command>`).
  apps = {
    terminal = "ghostty",     -- SUPER+RETURN (here), SUPER+SHIFT+RETURN (home)
    browser = "firefox",      -- SUPER+SHIFT+B
    files = "luciole",        -- SUPER+SHIFT+F
    editor = "",              -- terminal editor (quick notes' Edit), "" = $EDITOR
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
    -- The modifier for all keybindings (written SUPER+... everywhere): "SUPER"
    -- (the Windows key; Cmd on a Mac), or "ALT" (SUPER and ALT then trade
    -- places), e.g. in a VM or remote session where the host takes SUPER.
    main_mod = "SUPER",
    layout_per_window = true, -- each window remembers its own layout
    -- With layout_per_window: the layout new windows start with, by window
    -- class (`hyprctl clients` shows it), `*` allowed. Others start with the
    -- first layout. E.g. { ["org.telegram.desktop"] = "ua" }
    window_layouts = {},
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
    files_opacity = "",       -- file manager, active / inactive, "" = as terminal_opacity
    -- Folder icons: "auto" (the Papirus color closest to the theme's accent),
    -- "blue" (Papirus as it comes) or another Papirus color (folder-icons --colors).
    folder_color = "auto",
  },

  -- Night light: a warmer screen (hyprsunset) from `start` to `stop` each day.
  -- SUPER+CTRL+M or the display panel turns it on or off by hand until the next
  -- start or stop (with schedule = false: until you switch it again).
  nightlight = {
    schedule = true,
    start = "21:00",          -- HH:MM
    stop = "07:00",
    temperature = 4000,       -- K: 6500 is neutral, lower is warmer
  },

  -- Screen recording (misc/bin/screenrecord, gpu-screen-recorder): ALT+PRINT a
  -- region, ALT+SHIFT+PRINT the screen, or the capture panel (CTRL+PRINT). Its
  -- switches (audio, microphone, fps) override these until changed again.
  screenrecord = {
    audio = true,             -- system sound
    microphone = false,
    fps = 60,
    quality = "very_high",    -- medium, high, very_high, ultra
    codec = "h264",           -- h264 plays everywhere; hevc, av1 are smaller; auto
  },

  -- Lock screen (hyprlock, SUPER+CTRL+L). Written into the
  -- generated hyprlock.conf by hypr/theme.lua; applies at the next lock.
  lock = {
    -- screenshot: the screen as it was; wallpaper: the current wallpaper;
    -- color: the theme's background; image: the file in `image`.
    background = "screenshot",
    image = "",               -- a picture for background = "image", e.g. ~/Pictures/lock.png
    blur_passes = 3,          -- 0 turns blur off
    brightness = 0.5,         -- 0.0 .. 1.0
    -- Clock: "" is hyprlock's 24-hour $TIME, else a date(1) format, e.g. "%H:%M"
    -- or "%a %d %b  %H:%M". Letters, digits, spaces and % : . , / - only.
    clock_format = "",
    -- Unlock with a finger as well, once `dotfiles fingerprint` set it up
    -- (fprintd installed). The setting shows only where fprintd is.
    fingerprint = true,
  },

  -- When idle, in minutes (0: never). Written into the generated hypridle.conf
  -- by hypr/theme.lua; hypridle restarts when they change. Each step counts
  -- from the last input, so keep them in order.
  idle = {
    dim = 2.5,          -- dim the screen to dim_to % and turn the keyboard light off
    dim_to = 10,        -- percent (only ever darker, never brighter)
    lock = 5,           -- lock the session
    screen_off = 5.5,   -- turn the screens off
    suspend = 0,        -- suspend (0: never)
  },

  -- Battery (laptops; the shell's PowerWatch.qml, through UPower and
  -- power-profiles-daemon). Percentages, 0 turns a step off.
  power = {
    battery_warning = 20,   -- a notification once per discharge
    battery_critical = 10,  -- a critical one, until dismissed or plugged in
    -- And with it: "none", "sound", or "suspend" / "hibernate" / "poweroff" a
    -- minute later unless plugged in by then. Hibernate needs the swapfile from
    -- bin/install-system.sh (laptops on Btrfs), without it: suspend.
    critical_action = "none",
    saver_below = 20,       -- switch to Power saver at this charge on battery
    -- Profile on unplugging: "power-saver", "balanced", "performance", or ""
    -- to leave it. On plugging in: one of those, or "" for the one before.
    -- A profile you pick yourself meanwhile is left alone. ASUS laptops: asusd
    -- switches by power source itself, so these become its AC and battery
    -- profiles (asusctl profile set -a / -b), and "" keeps asusd's.
    on_battery = "",
    on_ac = "",
    -- Headphones, mice, keyboards (DeviceBattery.qml): a notification at this
    -- charge, once until it's charged. Also on computers without a battery.
    device_warning = 20,
  },

  -- Desks: named desktops, their workspaces and windows, saved and opened
  -- again (misc/bin/desk, the desk icon in the bar's workspaces widget,
  -- Settings → Workspaces). Off: no icon, panel or launcher entry, and nothing
  -- opens at login. Saved desks stay, `desk` still works in a terminal.
  desks = {
    enabled = true,
    restore = "last",        -- at login: "last" (the desk open last) or "off"
    close_on_switch = true,  -- switching closes the windows open now first
    save_on_leave = false,   -- and saves them into the desk being left
    window_wait = 20,        -- seconds a window gets to appear
  },

  -- Firewall for incoming connections (nftables, /usr/local/bin/firewall):
  -- everything nobody asked for is dropped. Replies to your own connections
  -- always get through. Applied by the shell when this changes (no password
  -- for wheel), kept across reboots. `dotfiles firewall` shows what's loaded
  -- and what was blocked.
  firewall = {
    enabled = true,
    ping = true,  -- answer ping
    log = true,   -- log blocked connections (kernel log, prefix "dotfiles-fw: ")
    -- Open on every network, one per line (or a list): a service (ssh,
    -- localsend, kdeconnect, syncthing, mdns, tailscale, web) or a port:
    -- "8080", "8080/tcp", "1714-1764/udp" (no protocol: both).
    open = "",
    -- Open only on some networks, by NetworkManager connection name, one per
    -- line: "Home Wi-Fi: localsend 22/tcp".
    networks = "",
    -- Interfaces trusted entirely (a trailing * matches any suffix): Tailscale,
    -- Docker and libvirt bridges.
    interfaces = "tailscale0\ndocker0\nbr-*\nvirbr*",
    -- Kill switch: no internet outside a VPN (WireGuard and OpenVPN profiles, a
    -- Tailscale exit node). Works with `enabled` off too.
    killswitch = false,
    killswitch_lan = true,  -- printers, a NAS, the router stay reachable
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

  -- Color theme: a file in hypr/themes/ (retro-stripes, tokyo-night, catppuccin,
  -- gruvbox, nord, rose-pine, everforest, kanagawa, matte-black). The theme picker
  -- (SUPER+CTRL+T) overrides this for this computer, see hypr/theme.lua.
  theme = default_theme,

  -- Single colors on top of the theme, e.g. { accent = "#9ece6a" }. Keys:
  -- accent, bg, bg_dark, bg_darker, bg_light, selection, muted, fg, fg_dark,
  -- fg_bright, red, orange, yellow, green, cyan, blue, magenta.
  colors = {},

  -- Quickshell bar.
  shell = {
    bar_height = 26,
    font = "JetBrainsMono Nerd Font",
    font_size = 12,
    clock_format = "dddd HH:mm",  -- Qt date format. Right-click the clock for clock_format_long
    clock_format_long = "dddd, d MMMM yyyy  HH:mm",
    clock_locale = "en_US",
    -- Clipboard history (SUPER+CTRL+V, misc/bin/clipboard-history): entries kept,
    -- and when it's emptied along with the clipboard itself. clipboard_clear:
    -- "never", "logout" (when the session ends, so a shutdown too) or "shutdown"
    -- (once per boot, kept over a logout). clipboard_clear_minutes: also emptied
    -- this long after the last copy, 0 for never.
    clipboard_max_items = 100,
    clipboard_clear = "never",
    clipboard_clear_minutes = 0,
    workspaces_shown = 5,         -- always shown, even when empty (and the desk icon before them, see desks)
    -- Music: the launcher's "Add link to playlist" puts the clipboard's link in
    -- <Music>/Playlists/<music_playlist>.m3u (misc/bin/play-audio).
    music_playlist = "Links",
    -- Camera bubble (the launcher's "Camera bubble", misc/bin/camera-bubble): the
    -- webcam in a small window on top of everything. Device "" = the first camera.
    -- Size in px, corner: top-left, top-right, bottom-left or bottom-right. Shape:
    -- square or circle. Resolution: "auto" (the smallest camera mode that's sharp
    -- at that size) or one the camera has, e.g. "1280x720" (`v4l2-ctl --list-formats-ext`).
    camera_device = "",
    camera_size = 240,
    camera_corner = "bottom-right",
    camera_shape = "square",
    camera_resolution = "auto",
    camera_mirror = true,

    -- Bar widgets, left to right, per area. In `center` the clock stays in the
    -- middle. What comes before it sits on its left, what comes after on its
    -- right. Names: workspaces (with the desk icon, see desks), minimized
    -- (count of minimized windows, SUPER+M, shown while there are some), clock,
    -- updates, tray, keyboard, network, bluetooth, volume, display, battery,
    -- notifications (the notification center's bell, unread count, do not
    -- disturb; the old name dnd works too), plugins (the widgets of every plugin
    -- not listed on its own) or plugin:<id>. Leave a name out to hide that widget
    -- (its panel, keys and plugin keep working); a plugin covered by "plugins"
    -- goes in `hidden` for that. `disabled` turns it off entirely: a plugin there
    -- isn't loaded at all (e.g. when its app has a tray icon of its own).
    bar = {
      left = { "workspaces", "minimized", "plugin:media" },
      center = { "clock", "plugin:privacy", "plugin:timer", "updates" },
      right = { "plugin:capture", "plugin:notes", "plugins", "tray", "keyboard", "network", "bluetooth", "volume", "display", "battery", "notifications" },
      hidden = {},
      disabled = {},
    },
    -- Tray icons to replace, e.g. a blurry one: the app's tray id (the part before
    -- "_status_icon_1" is enough) = a Nerd Font glyph or an image (/... or ~/...).
    -- It stays the same whatever the app shows. "" keeps the app's own icon.
    -- Slack has a glyph with a dot for unread messages without an entry here.
    -- The ids: docs/content/en/customizing/settings.md.
    tray_icons = {},
    update_check_minutes = 30,    -- how often to look for package updates
    -- Next to the battery icon in the bar: "low" (the percent at 20% and below,
    -- on battery), "percent", "time" (left on battery, until full while
    -- charging), "both" or "none" (the icon still turns yellow and red when
    -- the charge gets low).
    battery_label = "low",
    -- Public IP in the network panel, fetched each time it opens.
    -- Any URL that answers with the bare address. "" turns it off.
    public_ip_url = "https://checkip.amazonaws.com",

    -- Plugins: directories with a Main.qml (loaded once) and/or a BarWidget.qml
    -- (shown on every bar, left of the tray). `path` is relative to
    -- ~/.config/quickshell/plugins, or absolute or ~/... paths. `settings` are passed
    -- to the plugin. See docs/content/en/development/plugins.md.
    -- Tailscale, for example (also `sudo pacman -S tailscale`, then ./install):
    --   plugins = { { path = "tailscale", settings = { refresh_seconds = 30 } } },
    -- The ones in the plugins folder can also be turned on in Settings, Plugins
    -- (`plugins` below). An entry here turns the plugin on (the panel can still turn
    -- it off) and locks the `settings` it has.
    -- `group = "<name>"` changes the group (see plugin_groups below).
    plugins = {},
  },

  -- Plugins in ~/.config/quickshell/plugins turned on or off by name, like
  -- { tunnels = true }. Settings, Plugins writes it. A plugin's own settings go
  -- under its name, like ["plugin:timer"] = { presets = { 5, 15 } }. A value here
  -- in settings-local.lua locks the switch.
  plugins = { asus = true, calendar = true, capture = true, media = true, notes = true, privacy = true, snapshots = true, timer = true },
  -- Plugins of a group share one bar icon, with tabs in their panels to switch
  -- between them. A plugin names its group itself (tailscale, proton and tunnels:
  -- "vpn"). Another one here, "" for an icon of its own: { tunnels = "" }.
  plugin_groups = {},
}

-- Lists ({ "a", "b" }) are values: an override replaces them instead of
-- merging item by item.
local is_list = lib.is_list

local function merge(base, over)
  for key, value in pairs(over or {}) do
    -- An empty table over a list empties it (e.g. a bar area with no widgets).
    if type(value) == "table" and type(base[key]) == "table" and not is_list(value)
        and not (next(value) == nil and is_list(base[key])) then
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
-- A system battery (not a mouse's or a headset's: those have scope Device).
local function has_battery()
  local p = io.popen("grep -lx Battery /sys/class/power_supply/*/type 2>/dev/null")
  if not p then return false end
  local found = false
  for path in p:lines() do
    local scope = lib.read_line((path:gsub("/type$", "/scope"))) or "System"
    if scope ~= "Device" then found = true end
  end
  p:close()
  return found
end
local battery = has_battery()
for s = #schema, 1, -1 do
  local section = schema[s]
  for i = #section.fields, 1, -1 do
    local field = section.fields[i]
    if field.options_from == "laptop_rates" then
      field.options = laptop_rates()
      if not field.options then table.remove(section.fields, i) end
    end
    if field.requires == "battery" and not battery then table.remove(section.fields, i) end
    if field.requires == "fprintd" and not lib.exists("/usr/bin/fprintd-verify") then table.remove(section.fields, i) end
  end
  if #section.fields == 0 then table.remove(schema, s) end
end
for i = #(schema.pages or {}), 1, -1 do
  local used = false
  for _, section in ipairs(schema) do
    if section.page == schema.pages[i].id then used = true end
  end
  if not used then table.remove(schema.pages, i) end
end

-- Whether v fits the field: the right type, one of the options.
local function valid_value(field, v)
  local want = (field.type == "bool" and "boolean") or (field.type == "number" and "number") or "string"
  local valid = v ~= nil and type(v) == want
  if v ~= nil and field.type == "choice" then
    valid = false
    for _, o in ipairs(field.options) do
      -- Not `and/or`: an option's value may be false.
      local value = o
      if type(o) == "table" then value = o.value end
      if value == v then valid = true end
    end
  end
  -- Bar layout: { left = {...}, center = {...}, right = {...}, hidden = {...}, disabled = {...} },
  -- known widget names or plugin:<id>, each at most once.
  if v ~= nil and field.type == "bar" then
    valid = type(v) == "table"
    local known, seen = {}, {}
    for _, name in ipairs(field.options or {}) do known[name] = true end
    for key, list in pairs(valid and v or {}) do
      if (key ~= "left" and key ~= "center" and key ~= "right" and key ~= "hidden" and key ~= "disabled") or type(list) ~= "table" then
        valid = false
      else
        for i, name in pairs(list) do
          if type(i) ~= "number" or type(name) ~= "string" or seen[name]
              or not (known[name] or name:match("^plugin:[%w%-_%.]+$")) then
            valid = false
          end
          seen[name] = true
        end
      end
    end
    -- All three areas, so an empty one stays empty instead of merging the default back.
    valid = valid and v.left ~= nil and v.center ~= nil and v.right ~= nil
  end
  return valid
end

-- Parts of the shell that became plugins. What the panel or settings-local.lua
-- has under their old names is read as the plugin's.
local moved_widgets = { capture = "plugin:capture", media = "plugin:media", notes = "plugin:notes", timer = "plugin:timer" }
local moved_settings = {
  calendar_week_start = { "plugin:calendar", "week_start" },
  calendar_week_numbers = { "plugin:calendar", "week_numbers" },
  calendar_urls = { "plugin:calendar", "urls" },
  calendar_refresh_minutes = { "plugin:calendar", "refresh_minutes" },
  calendar_remind_minutes = { "plugin:calendar", "remind_minutes" },
  calendar_agenda_days = { "plugin:calendar", "agenda_days" },
  notes_count = { "plugin:notes", "count" },
  notes_dir = { "plugin:notes", "dir" },
  notes_width = { "plugin:notes", "width" },
  notes_height = { "plugin:notes", "height" },
  notes_remote_images = { "plugin:notes", "remote_images" },
  timer_presets = { "plugin:timer", "presets" },
  timer_sound = { "plugin:timer", "sound" },
}
local function read_moved(t)
  local old = type(t) == "table" and t.shell
  if type(old) ~= "table" then return end
  for key, to in pairs(moved_settings) do
    if old[key] ~= nil then
      if type(t[to[1]]) ~= "table" then t[to[1]] = {} end
      if t[to[1]][to[2]] == nil then t[to[1]][to[2]] = old[key] end
      old[key] = nil
    end
  end
  for _, names in pairs(type(old.bar) == "table" and old.bar or {}) do
    for i, name in ipairs(type(names) == "table" and names or {}) do
      names[i] = moved_widgets[name] or name
    end
  end
end

local ui_file = lib.xdg("state") .. "/hypr/settings-ui.lua"
local ui = {}
local ok_ui, ui_raw = pcall(dofile, ui_file)
if ok_ui and type(ui_raw) == "table" then
  read_moved(ui_raw)
  for _, section in ipairs(schema) do
    for _, field in ipairs(section.fields) do
      local v = nil
      if type(ui_raw[section.id]) == "table" then
        v = ui_raw[section.id][field.key]
      end
      if valid_value(field, v) then
        ui[section.id] = ui[section.id] or {}
        ui[section.id][field.key] = v
      end
    end
  end
end

local settings = merge(copy(base), ui)

-- Through require (not dofile) so Hyprland watches the file and reloads on save.
-- A broken file is reported, not silently dropped.
local load_errors = {}
local user, user_err = lib.require_optional("hypr.settings-local")
if user_err then
  table.insert(load_errors, "settings-local.lua: " .. user_err)
  lib.notify("settings-local.lua has an error, its settings are ignored: " .. user_err)
elseif user ~= nil and user ~= true and type(user) ~= "table" then
  -- (true: no return at all, as when everything in it is commented out.)
  table.insert(load_errors, "settings-local.lua: should return a table")
end
if type(user) ~= "table" then user = {} end
read_moved(user)
merge(settings, user)
-- A layout without one of them means it's off the bar, not one of "plugins".
local listed = {}
for _, names in pairs(settings.shell.bar) do
  for _, name in ipairs(type(names) == "table" and names or {}) do listed[name] = true end
end
local missing = {}
for _, name in pairs(moved_widgets) do
  if not listed[name] then table.insert(missing, name) end
end
table.sort(missing)
if #missing > 0 then
  settings.shell.bar.hidden = copy(settings.shell.bar.hidden or {})
  for _, name in ipairs(missing) do table.insert(settings.shell.bar.hidden, name) end
end

-- Theme: the picker's choice if there is one, else `theme` above. The final
-- palette is the theme's colors with `colors` on top.
local config_dir = lib.xdg("config") .. "/hypr"
local state_dir = lib.xdg("state") .. "/hypr-theme"

local function theme_exists(id)
  return id ~= nil and lib.exists(config_dir .. "/themes/" .. id .. ".lua")
end

local selected = (lib.read_line(state_dir .. "/selected") or ""):match("^[%w%-_]+$")
local theme_id = theme_exists(selected) and selected or (theme_exists(settings.theme) and settings.theme or default_theme)
local theme = require("hypr.themes." .. theme_id)

settings.theme = theme_id
settings.theme_info = { id = theme_id, name = theme.name, mode = theme.mode or "dark", terminal_theme = theme.terminal_theme }
-- Overrides must be #rrggbb: other tools build rgb()/rgba() and luminance from them.
local own_colors = {}
for name, value in pairs(type(settings.colors) == "table" and settings.colors or {}) do
  if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then
    own_colors[name] = value
  else
    table.insert(load_errors, "colors." .. tostring(name) .. ": " .. tostring(value) .. " is not #rrggbb, ignored")
  end
end
settings.colors = merge(merge({}, theme.colors), own_colors)

-- All themes, for the picker: id, name, mode and palette.
local themes = {}
local ls = io.popen("ls " .. lib.shq(config_dir .. "/themes") .. " 2>/dev/null")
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

local shell = merge({ terminal = settings.apps.terminal, editor = settings.apps.editor }, settings.shell)

-- The settings panel: the schema with each field's current value, the value
-- "Reset" goes back to, whether the panel changed it and whether
-- settings-local.lua pins it.
local panel = { sections = {}, errors = load_errors }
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
    table.insert(panel.sections, { id = section.id, page = section.page, title = section.title, fields = fields })
  end
end
panel.pages = schema.pages or {}
panel.file = ui_file
panel.ui = ui
shell.colors = settings.colors
shell.theme = theme_id
shell.themes = themes

-- Plugins: the ones listed in shell.plugins, then the others in the plugins
-- folder that are turned on (`plugins`, the panel's Plugins page). All of them
-- are on that page, with a page of their own for the settings they describe in
-- <plugin>/settings.lua (docs/content/en/development/plugins.md).
local qs_plugins = lib.xdg("config") .. "/quickshell/plugins"
local found, found_ids = {}, {}
local function add_plugin(dir, entry)
  dir = dir:gsub("/+$", "")
  local id = dir:match("([^/]+)$")
  local main, bar = lib.exists(dir .. "/Main.qml"), lib.exists(dir .. "/BarWidget.qml")
  if not id or found_ids[id] or not (main or bar) then return end
  found_ids[id] = true
  table.insert(found, { id = id, dir = dir, main = main, bar = bar, entry = entry })
end
for _, entry in ipairs(settings.shell.plugins or {}) do
  if type(entry) ~= "table" then entry = { path = entry } end
  local path = tostring(entry.path or "")
  add_plugin(path:sub(1, 1) == "/" and path
    or path:sub(1, 2) == "~/" and (os.getenv("HOME") .. path:sub(2))
    or (qs_plugins .. "/" .. path), entry)
end
local plugin_ls = io.popen("ls " .. lib.shq(qs_plugins) .. " 2>/dev/null")
if plugin_ls then
  for name in plugin_ls:lines() do
    if name:match("^[%w_][%w%-_%.]*$") then add_plugin(qs_plugins .. "/" .. name) end
  end
  plugin_ls:close()
end

-- A plugin's settings.lua, checked: { title, icon, description, defaults, groups }.
-- It's data: run without any globals, so it can't do more than return a table.
-- What's wrong in it is reported and left out, the rest still counts.
local field_types = { bool = true, number = true, choice = true, string = true, text = true }
local function plugin_manifest(plugin)
  local out = { title = plugin.id, icon = "󰐱", defaults = {}, groups = {} }
  local path = plugin.dir .. "/settings.lua"
  if not lib.exists(path) then return out end
  local function problem(text)
    table.insert(panel.errors, "plugin " .. plugin.id .. ": settings.lua: " .. text)
  end
  local chunk, err = loadfile(path, "t", {})
  local ok, m
  if chunk then ok, m = pcall(chunk) else m = err end
  if not ok or type(m) ~= "table" then
    problem(ok and "should return a table" or tostring(m))
    return out
  end
  for _, key in ipairs({ "title", "icon", "description", "group" }) do
    if type(m[key]) == "string" then out[key] = m[key] end
  end
  local defaults = type(m.defaults) == "table" and m.defaults or {}
  out.defaults = copy(defaults)
  local seen = {}
  for _, group in ipairs(type(m.groups) == "table" and m.groups or {}) do
    local fields = {}
    for _, field in ipairs(type(group) == "table" and type(group.fields) == "table" and group.fields or {}) do
      local key = type(field) == "table" and type(field.key) == "string" and field.key or "?"
      if not key:match("^[%a_][%w_]*$") or seen[key] then
        problem("field " .. key .. ": needs a key of its own (letters, digits, _)")
      elseif not field_types[field.type] then
        problem(key .. ": unknown type " .. tostring(field.type))
      elseif field.type == "number" and not (type(field.min) == "number" and type(field.max) == "number"
          and type(field.step) == "number" and field.min < field.max and field.step > 0) then
        problem(key .. ": a number needs min, max and step")
      elseif field.type == "choice" and not lib.is_list(field.options) then
        problem(key .. ": a choice needs options")
      elseif not valid_value(field, defaults[key]) then
        problem(key .. ": its value in defaults is missing or has the wrong type")
      else
        seen[key] = true
        local f = copy(field)
        f.label = type(f.label) == "string" and f.label or key
        f.note = type(f.note) == "string" and f.note or nil
        table.insert(fields, f)
      end
    end
    if #fields > 0 then
      table.insert(out.groups, { title = type(group.title) == "string" and group.title or out.title, fields = fields })
    end
  end
  return out
end

-- What the panel saved for plugins goes back to it whole, also for one that's
-- off, broken or missing right now: the panel writes back all it was given.
local ui_saved = ok_ui and type(ui_raw) == "table" and ui_raw or {}
for section_id, values in pairs(ui_saved) do
  if type(section_id) == "string" and (section_id == "plugins" or section_id:match("^plugin:")) and type(values) == "table" then
    local keep = {}
    for key, v in pairs(values) do
      if type(key) == "string" and (type(v) == "boolean" or type(v) == "number" or type(v) == "string") then keep[key] = v end
    end
    if next(keep) ~= nil then ui[section_id] = keep end
  end
end
local ui_plugins = ui.plugins or {}
local user_plugins = type(user.plugins) == "table" and user.plugins or {}
local base_plugins = type(base.plugins) == "table" and base.plugins or {}
local user_groups = type(user.plugin_groups) == "table" and user.plugin_groups or {}
local function group_name(v)
  local name = type(v) == "string" and v:match("^%s*(.-)%s*$") or ""
  return name ~= "" and name or nil
end
local bar_disabled = {}
for _, name in ipairs(settings.shell.bar.disabled or {}) do bar_disabled[name] = true end
local plugins, switches, plugin_pages = {}, {}, {}
for _, plugin in ipairs(found) do
  local id, entry = plugin.id, plugin.entry
  local manifest = plugin_manifest(plugin)
  local section_id = "plugin:" .. id

  -- On or off: settings-local.lua, the panel, the default.
  local default = entry ~= nil or base_plugins[id] == true
  local on = default
  if type(ui_plugins[id]) == "boolean" then
    on = ui_plugins[id]
  end
  if user_plugins[id] ~= nil then on = user_plugins[id] == true end
  table.insert(switches, {
    key = id, type = "bool", label = manifest.title, value = on, base = default,
    changed = type(ui_plugins[id]) == "boolean" and ui_plugins[id] ~= default, locked = user_plugins[id] ~= nil,
    note = bar_disabled[section_id] and "Not loaded: disabled in Bar, Widgets" or manifest.description,
  })

  -- Its settings: the defaults, the panel's values, settings-local.lua's
  -- (["plugin:<id>"], the entry's `settings`).
  local own = type(user[section_id]) == "table" and copy(user[section_id]) or {}
  if entry and type(entry.settings) == "table" then merge(own, entry.settings) end
  local saved = ui[section_id] or {}
  local values = manifest.defaults
  local fields_base = copy(values)
  local changed = {}
  for _, group in ipairs(manifest.groups) do
    for _, field in ipairs(group.fields) do
      if valid_value(field, saved[field.key]) then
        values[field.key] = saved[field.key]
        changed[field.key] = true
      end
    end
  end
  merge(values, own)

  -- Its group: settings-local.lua (plugin_groups, the entry's `group`), else the
  -- plugin's own.
  local group = user_groups[id]
  if group == nil and entry then group = entry.group end
  if group == nil then group = manifest.group end

  if on then
    table.insert(plugins, {
      id = id,
      dir = plugin.dir,
      main = plugin.main,
      bar = plugin.bar,
      settings = values,
      group = group_name(group),
    })
    for _, group in ipairs(manifest.groups) do
      for _, field in ipairs(group.fields) do
        field.value = values[field.key]
        field.base = fields_base[field.key]
        field.changed = changed[field.key] == true
        field.locked = own[field.key] ~= nil
      end
      table.insert(panel.sections, { id = section_id, page = section_id, title = group.title, fields = group.fields })
    end
    if #manifest.groups > 0 then
      table.insert(plugin_pages, { id = section_id, title = manifest.title, icon = manifest.icon })
    end
  end
end
-- After the shell's own pages.
if #switches > 0 then
  table.insert(panel.pages, { id = "plugins", title = "Plugins", icon = "󰐱" })
  table.insert(panel.sections, { id = "plugins", page = "plugins", title = "Bar widgets and panels", fields = switches })
  for _, page in ipairs(plugin_pages) do table.insert(panel.pages, page) end
end
-- In the bar's order: the first of a group gives it its icon, and the tabs follow.
-- Those not listed one by one are where "plugins" is.
local place, order = {}, {}
local places = 0
for _, area in ipairs({ "left", "center", "right" }) do
  for _, name in ipairs(settings.shell.bar[area] or {}) do
    places = places + 1
    place[name] = place[name] or places
  end
end
for i, plugin in ipairs(plugins) do
  order[plugin.id] = { place["plugin:" .. plugin.id] or place["plugins"] or places + 1, i }
end
table.sort(plugins, function(a, b)
  local x, y = order[a.id], order[b.id]
  if x[1] ~= y[1] then return x[1] < y[1] end
  return x[2] < y[2]
end)
shell.plugins = plugins

-- For plugins that keep files there (misc/bin/user-dir).
shell.documents_dir = lib.user_dir("DOCUMENTS")
shell.settings_panel = panel
shell.nightlight = settings.nightlight
shell.screenrecord = settings.screenrecord
shell.power = settings.power
shell.firewall = settings.firewall
shell.desks = settings.desks
lib.write(lib.xdg("runtime") .. "/hypr-settings.json", lib.json({ shell = shell }) .. "\n")

return settings
