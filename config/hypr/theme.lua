-- Theme: the palette of the current theme (hypr/themes/<id>.lua, chosen in
-- hypr/settings.lua or with the theme picker, plus `colors` overrides), for
-- Hyprland and for the other tools.
--
-- On every config load this writes color files for the tools that can't read
-- Lua into ~/.local/state/hypr-theme/ and, if any of them changed, makes the
-- running tools reload:
--   mako.conf      included by config/mako/config (fonts.mono, colors)
--   hyprlock.conf  sourced by config/hypr/hyprlock.conf ($bg, $fg, $accent, ...,
--                  and settings.lock as $lock_*)
--   swayosd.css    passed to swayosd-server --style (systemd/user/swayosd.service)
--   hypridle.conf  sourced by config/hypr/hypridle.conf: the listeners from
--                  settings.idle (dim, lock, screen off, suspend)
--   ghostty.conf   config-file in config/ghostty/config: fonts.mono, and the theme's
--                  ghostty theme or 16 terminal colors generated from the palette
--   mode           light/dark. A change switches GTK's color-scheme
--   icons.conf     Papirus or Papirus-Dark, the accent, appearance.folder_color:
--                  a change runs misc/bin/folder-icons (folders in the theme's color)
--   gtk3.css       the GTK3 theme adw-gtk3-palette: adw-gtk3(-dark) with the
--                  palette's colors (~/.local/share/themes/... links here). A
--                  change makes running GTK3 apps reload it
--   gtk4.css       the same colors for GTK4/libadwaita: ~/.config/gtk-4.0/gtk.css
--                  links here (read when an app starts)
--   colors.sh      shell variables (misc/bin/wallpaper, bin/install-plymouth.sh)
--   fonts.conf     fontconfig rules from settings.fonts, included by
--                  config/fontconfig/fonts.conf. A change also updates GTK's
--                  font settings (gsettings)
--   mpv.conf       OSD and subtitle font and colors, included by config/mpv/mpv.conf
--   imv.conf       the whole imv config (it has no includes). ~/.config/imv/config links here
--   fonts.sh       the same for shell: GTK values (misc/bin/gtk-fonts) and
--                  FREETYPE_PROPERTIES for stem darkening (config/uwsm/env)
-- and, straight into ~/.config/luciole/ (Luciole reloads them itself):
--   colors.toml    the file manager's palette
--   config.toml    its base settings: corner radius from appearance.rounding
-- and ~/.config/hypr/hyprtoolkit.conf, the look of Hyprland's own dialogs: what
-- to share, the password prompt (a running one reloads it itself).
-- The Quickshell bar gets the palette through $XDG_RUNTIME_DIR/hypr-settings.json.

local settings = require("hypr.settings")
local lib = require("hypr.lib")
local colors = settings.colors
local info = settings.theme_info

local M = {}

-- Hex values without "#", for Hyprland's rgb()/rgba().
for name, value in pairs(colors) do
  if type(value) == "string" and value:match("^#%x%x%x%x%x%x$") then
    M[name] = value:sub(2)
  end
end

function M.rgb(hex)
  return "rgb(" .. hex .. ")"
end

function M.rgba(hex, alpha)
  return "rgba(" .. hex .. alpha .. ")"
end

M.dir = lib.xdg("state") .. "/hypr-theme"

-- Fonts (settings.fonts) for fontconfig, GTK and FreeType.
-- Normalized here: the names go into shell (fonts.sh), mpv, XML and other
-- files, and the rest into shell variables and fontconfig constants.
local fonts = {}
for k, v in pairs(settings.fonts) do fonts[k] = v end
do
  local defaults = { sans = "sans-serif", serif = "serif", mono = "monospace", emoji = "emoji" }
  for key, default in pairs(defaults) do
    local name = type(fonts[key]) == "string" and fonts[key]:gsub("[%c\"'\\`$]", "") or ""
    fonts[key] = name ~= "" and name or default
  end
  local antialias = { none = true, grayscale = true, rgb = true, bgr = true, vrgb = true, vbgr = true }
  local hinting = { none = true, slight = true, medium = true, full = true }
  if not antialias[fonts.antialias] then fonts.antialias = "grayscale" end
  if not hinting[fonts.hinting] then fonts.hinting = "slight" end
  fonts.ui_size = math.floor(lib.clamp(fonts.ui_size, 6, 48, 11))
end
local function xml(s)
  return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local subpixel = ({ rgb = true, bgr = true, vrgb = true, vbgr = true })[fonts.antialias]
local function alias(generic, ...)
  local out = { "  <alias binding=\"same\">", "    <family>" .. generic .. "</family>", "    <prefer>" }
  for _, family in ipairs({ ... }) do
    out[#out + 1] = "      <family>" .. xml(family) .. "</family>"
  end
  out[#out + 1] = "    </prefer>"
  out[#out + 1] = "  </alias>"
  return table.concat(out, "\n")
end
local fonts_conf = table.concat({
  "<?xml version=\"1.0\"?>",
  "<!DOCTYPE fontconfig SYSTEM \"urn:fontconfig:fonts.dtd\">",
  "<fontconfig>",
  "  <match target=\"font\">",
  "    <edit name=\"antialias\" mode=\"assign\"><bool>" .. tostring(fonts.antialias ~= "none") .. "</bool></edit>",
  "    <edit name=\"hinting\" mode=\"assign\"><bool>" .. tostring(fonts.hinting ~= "none") .. "</bool></edit>",
  "    <edit name=\"hintstyle\" mode=\"assign\"><const>hint" .. fonts.hinting .. "</const></edit>",
  "    <edit name=\"rgba\" mode=\"assign\"><const>" .. (subpixel and fonts.antialias or "none") .. "</const></edit>",
  "    <edit name=\"lcdfilter\" mode=\"assign\"><const>lcddefault</const></edit>",
  "  </match>",
  -- Color emoji fonts are bitmaps themselves: keep them when turning bitmaps off.
  "  <match target=\"font\">",
  "    <test name=\"family\" compare=\"not_eq\"><string>" .. xml(fonts.emoji) .. "</string></test>",
  "    <edit name=\"embeddedbitmap\" mode=\"assign\"><bool>" .. tostring(fonts.embedded_bitmaps) .. "</bool></edit>",
  "  </match>",
  alias("sans-serif", fonts.sans, fonts.emoji),
  alias("serif", fonts.serif, fonts.emoji),
  alias("monospace", fonts.mono, fonts.emoji),
  alias("emoji", fonts.emoji),
  "</fontconfig>",
}, "\n")

-- The Pictures directory from user-dirs.dirs (misc/bin/user-dir).
local pictures = lib.user_dir("PICTURES")

-- Idle steps (settings.idle, minutes; 0 or less: never) for hypridle.conf.
local idle = settings.idle or {}
local function idle_secs(key)
  local m = tonumber(idle[key]) or 0
  return m > 0 and math.floor(m * 60 + 0.5) or nil
end
local dim_to = math.floor(lib.clamp(idle.dim_to, 1, 100, 10))
local idle_steps = {}
local function listener(comment, key, on_timeout, on_resume)
  local secs = idle_secs(key)
  if not secs then return end
  local lines = { "# " .. comment, "listener {", "    timeout = " .. secs, "    on-timeout = " .. on_timeout }
  if on_resume then table.insert(lines, "    on-resume = " .. on_resume) end
  table.insert(lines, "}")
  table.insert(idle_steps, table.concat(lines, "\n"))
end
-- Dim: never brighten, always save (so -r restores the right level), and the
-- keyboard light in the same listener: two brightnessctl -s at once race to
-- create the state dir, and the loser turns the light off without saving it.
listener("Dim the screen and turn the keyboard light off", "dim",
  string.format("brightnessctl -s -m | awk -F, '$3 > $5 * %d / 100 { f = 1 } END { exit !f }' && brightnessctl set %d%%; brightnessctl -sd '*::kbd_backlight' set 0", dim_to, dim_to),
  "brightnessctl -r; brightnessctl -rd '*::kbd_backlight'")
listener("Lock", "lock", "loginctl lock-session")
listener("Screens off", "screen_off", "hyprctl dispatch 'hl.dsp.dpms({ action = \"off\" })'",
  "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })' && brightnessctl -r")
listener("Suspend", "suspend", "systemctl suspend")

-- Lock screen (settings.lock) for hyprlock.conf. Values end up in hyprlang,
-- where "#" starts a comment ("##" is a literal one) and a newline ends the value.
local lock = settings.lock or {}
local home = os.getenv("HOME")
local function hyprlang(s)
  return (tostring(s):gsub("[\r\n]", ""):gsub("#", "##"))
end
local lock_path = ({
  screenshot = "screenshot",
  wallpaper = lib.xdg("state") .. "/wallpaper",
  color = "",
})[lock.background]
if lock.background == "image" then
  lock_path = tostring(lock.image or ""):gsub("^~/", home .. "/")
end
lock_path = lock_path or "screenshot"
-- `dotfiles fingerprint` installs fprintd. lock.fingerprint = false turns it off.
local fingerprint = lock.fingerprint ~= false and lib.exists("/usr/bin/fprintd-verify")
-- `dotfiles fido2` put a FIDO2 key into hyprlock's PAM stack: an empty Enter
-- then means "ask the key" (otherwise hyprlock ignores it).
local lock_fido2 = (lib.read("/etc/pam.d/hyprlock") or ""):find("\n# dotfiles fido2\n", 1, true) ~= nil
local lock_clock = "$TIME"
local fmt = tostring(lock.clock_format or "")
if fmt ~= "" and fmt:match("^[%w%%%s:%.,/%-]+$") and #fmt <= 64 then
  lock_clock = "cmd[update:1000] date +'" .. fmt .. "'"
end

-- The layout's label: keyboard.layouts in capitals ("us,ua": EN, UA).
local layout_names = {}
for name in tostring(settings.keyboard.layouts or ""):gmatch("[%w_%-]+") do
  table.insert(layout_names, (name == "us" or name == "gb") and "EN" or name:upper())
end
local lock_layout = #layout_names > 1 and "$LAYOUT[" .. table.concat(layout_names, ",") .. "]" or ""

local c = colors

-- GTK colors: libadwaita's named colors from the palette. GTK3 apps read them
-- through the adw-gtk3 theme (@define-color), GTK4/libadwaita apps through CSS
-- variables (libadwaita 1.6+; the named colors stay for apps' own CSS). Text on
-- a colored background is whichever of bg_darker/fg_bright stands out more.
local function luminance(hex)
  local function ch(i)
    local v = tonumber(hex:sub(i, i + 1), 16) / 255
    return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * ch(2) + 0.7152 * ch(4) + 0.0722 * ch(6)
end
local function contrast(a, b)
  local x, y = luminance(a), luminance(b)
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end
local function text_on(hex)
  return contrast(hex, c.bg_darker) >= contrast(hex, c.fg_bright) and c.bg_darker or c.fg_bright
end
local gtk_colors = {
  { "accent_color", c.accent },
  { "accent_bg_color", c.accent },
  { "accent_fg_color", text_on(c.accent) },
  { "destructive_color", c.red },
  { "destructive_bg_color", c.red },
  { "destructive_fg_color", text_on(c.red) },
  { "success_color", c.green },
  { "success_bg_color", c.green },
  { "success_fg_color", text_on(c.green) },
  { "warning_color", c.yellow },
  { "warning_bg_color", c.yellow },
  { "warning_fg_color", text_on(c.yellow) },
  { "error_color", c.red },
  { "error_bg_color", c.red },
  { "error_fg_color", text_on(c.red) },
  { "window_bg_color", c.bg },
  { "window_fg_color", c.fg },
  { "view_bg_color", c.bg },
  { "view_fg_color", c.fg },
  { "headerbar_bg_color", c.bg_dark },
  { "headerbar_fg_color", c.fg },
  { "headerbar_border_color", c.fg },
  { "headerbar_backdrop_color", c.bg_dark },
  { "sidebar_bg_color", c.bg_dark },
  { "sidebar_fg_color", c.fg },
  { "sidebar_backdrop_color", c.bg_dark },
  { "secondary_sidebar_bg_color", c.bg_dark },
  { "secondary_sidebar_fg_color", c.fg },
  { "secondary_sidebar_backdrop_color", c.bg_dark },
  { "card_bg_color", c.bg_light },
  { "card_fg_color", c.fg },
  { "dialog_bg_color", c.bg },
  { "dialog_fg_color", c.fg },
  { "popover_bg_color", c.bg_light },
  { "popover_fg_color", c.fg },
  { "thumbnail_bg_color", c.bg_light },
  { "thumbnail_fg_color", c.fg },
}
local gtk_defines, gtk_vars = {}, {}
for _, pair in ipairs(gtk_colors) do
  gtk_defines[#gtk_defines + 1] = "@define-color " .. pair[1] .. " " .. pair[2] .. ";"
  gtk_vars[#gtk_vars + 1] = "  --" .. pair[1]:gsub("_", "-") .. ": " .. pair[2] .. ";"
end
local gtk_defines_css = table.concat(gtk_defines, "\n")
-- GTK3 reads ~/.config/gtk-3.0/gtk.css only at start but reloads its theme when
-- the theme's name changes: so the colors are a theme of their own
-- (adw-gtk3-palette, ~/.local/share/themes links here) on top of adw-gtk3.
local gtk3_css = "@import url(\"file:///usr/share/themes/" .. (info.mode == "light" and "adw-gtk3" or "adw-gtk3-dark")
  .. "/gtk-3.0/gtk.css\");\n\n" .. gtk_defines_css
  -- adw-gtk3 writes white on accent buttons; a light accent needs dark text.
  .. "\n\nbutton.suggested-action, button.suggested-action:hover, button.suggested-action:checked {\n"
  .. "  color: @accent_fg_color;\n}"
local gtk4_css = gtk_defines_css .. "\n\n:root {\n" .. table.concat(gtk_vars, "\n") .. "\n}"

local files = {
  -- ~/.local/share/themes/adw-gtk3-palette/gtk-3.0/gtk.css and
  -- ~/.config/gtk-4.0/gtk.css link here (install.conf.yaml).
  ["gtk3.css"] = gtk3_css,
  ["gtk4.css"] = gtk4_css,

  ["fonts.conf"] = fonts_conf,

  -- imv (image viewer): colors without "#".
  ["imv.conf"] = table.concat({
    "[options]",
    "background = " .. c.bg:sub(2),
    "scaling_mode = shrink",
    "overlay_font = " .. fonts.mono .. ":11",
    "overlay_text_color = " .. c.fg:sub(2),
    "overlay_background_color = " .. c.bg_darker:sub(2),
    "overlay_background_alpha = cc",
    "title_text = imv - [${imv_current_index}/${imv_file_count}] ${imv_current_file}",
    "",
    "[binds]",
    "<Escape> = quit",
  }, "\n"),

  ["mpv.conf"] = table.concat({
    "osd-font=\"" .. fonts.sans .. "\"",
    "sub-font=\"" .. fonts.sans .. "\"",
    "osd-color=\"" .. c.fg_bright .. "\"",
    "osd-border-color=\"" .. c.bg_darker .. "\"",
    "osd-bar-align-y=0.9",
    "screenshot-directory=\"" .. pictures .. "/Screenshots\"",
  }, "\n"),

  ["fonts.sh"] = table.concat({
    "FONT_SANS='" .. fonts.sans .. "'",
    "FONT_MONO='" .. fonts.mono .. "'",
    "FONT_UI_SIZE=" .. fonts.ui_size,
    -- GTK names: antialiasing none/grayscale/rgba, plus the subpixel order.
    "FONT_ANTIALIAS=" .. (fonts.antialias == "none" and "none" or subpixel and "rgba" or "grayscale"),
    "FONT_RGBA=" .. (subpixel and fonts.antialias or "rgb"),
    "FONT_HINTING=" .. fonts.hinting,
    fonts.stem_darkening
        and "export FREETYPE_PROPERTIES='cff:no-stem-darkening=0 autofitter:no-stem-darkening=0 type1:no-stem-darkening=0 t1cid:no-stem-darkening=0'"
        or "unset FREETYPE_PROPERTIES",
  }, "\n"),

  ["mako.conf"] = table.concat({
    "font=" .. fonts.mono .. " 11",
    "background-color=" .. c.bg,
    "text-color=" .. c.fg,
    "border-color=" .. c.accent,
    "progress-color=over " .. c.muted,
    "",
    "[urgency=low]",
    "border-color=" .. c.muted,
    "",
    "[urgency=critical]",
    "border-color=" .. c.red,
  }, "\n"),

  ["hypridle.conf"] = #idle_steps > 0 and table.concat(idle_steps, "\n\n") or "# Nothing: every step is off (settings.idle).",

  ["hyprlock.conf"] = table.concat({
    "$bg = rgb(" .. M.bg .. ")",
    "$bg_alpha = rgba(" .. M.bg .. "cc)",
    "$bg_light = rgb(" .. M.bg_light .. ")",
    "$fg = rgb(" .. M.fg_bright .. ")",
    "$fg_dark = rgb(" .. M.fg_dark .. ")",
    "$accent = rgb(" .. M.accent .. ")",
    "$red = rgb(" .. M.red .. ")",
    -- Plain hex for Pango markup in placeholder/fail text. "##" is a literal
    -- "#" in hyprlang, where a single "#" starts a comment.
    "$fg_dark_hex = #" .. c.fg_dark,
    "$red_hex = #" .. c.red,
    -- settings.lock
    "$lock_path = " .. hyprlang(lock_path),
    "$lock_blur = " .. math.floor(lib.clamp(lock.blur_passes, 0, 10, 3)),
    "$lock_brightness = " .. lib.clamp(lock.brightness, 0, 1, 0.5),
    "$lock_clock = " .. lock_clock,
    "$lock_layout = " .. lock_layout,
    "$lock_font = " .. hyprlang(fonts.mono),
    -- Fingerprint: hyprlock talks to fprintd itself (D-Bus), next to the password.
    "$lock_fingerprint = " .. tostring(fingerprint),
    "$lock_prompt = Enter Password" .. (lock_fido2 and " or Enter for the key 󰌆" or "") .. (fingerprint and " 󰈷" or ""),
    "$lock_ignore_empty = " .. tostring(not lock_fido2),
  }, "\n"),

  ["swayosd.css"] = table.concat({
    "window#osd {",
    "  border-radius: 0;",
    "  border: 2px solid " .. c.accent .. ";",
    "  background: alpha(" .. c.bg .. ", 0.95);",
    "  padding: 12px 20px;",
    "}",
    "window#osd * {",
    "  color: " .. c.fg_bright .. ";",
    "}",
    "window#osd progressbar trough {",
    "  background: " .. c.muted .. ";",
    "  min-height: 6px;",
    "  border-radius: 0;",
    "}",
    "window#osd progressbar progress {",
    "  background: " .. c.accent .. ";",
    "  min-height: 6px;",
    "  border-radius: 0;",
    "}",
  }, "\n"),

  ["ghostty.conf"] = 'font-family = "' .. fonts.mono .. '"\n'
    .. (info.terminal_theme and ("theme = " .. info.terminal_theme) or table.concat({
    "background = " .. c.bg,
    "foreground = " .. c.fg,
    "cursor-color = " .. c.fg_bright,
    "selection-background = " .. c.selection,
    "selection-foreground = " .. c.fg_bright,
    "palette = 0=" .. c.bg_light,
    "palette = 1=" .. c.red,
    "palette = 2=" .. c.green,
    "palette = 3=" .. c.yellow,
    "palette = 4=" .. c.blue,
    "palette = 5=" .. c.magenta,
    "palette = 6=" .. c.cyan,
    "palette = 7=" .. c.fg,
    "palette = 8=" .. c.muted,
    "palette = 9=" .. c.red,
    "palette = 10=" .. c.green,
    "palette = 11=" .. c.yellow,
    "palette = 12=" .. c.blue,
    "palette = 13=" .. c.magenta,
    "palette = 14=" .. c.cyan,
    "palette = 15=" .. c.fg_bright,
  }, "\n")),

  ["mode"] = info.mode,

  -- Folder icons (misc/bin/folder-icons): Papirus with folders in the accent's
  -- color, or appearance.folder_color.
  ["icons.conf"] = table.concat({
    "base=" .. (info.mode == "light" and "Papirus" or "Papirus-Dark"),
    "accent=" .. c.accent,
    "folder_color=" .. tostring(settings.appearance.folder_color or "auto"):gsub("[^%w]", ""),
  }, "\n"),

  ["colors.sh"] = table.concat({
    "BG='" .. c.bg .. "'",
    "BG_LIGHT='" .. c.bg_light .. "'",
    "FG='" .. c.fg .. "'",
    "FG_DARK='" .. c.fg_dark .. "'",
    "FG_BRIGHT='" .. c.fg_bright .. "'",
    "ACCENT='" .. c.accent .. "'",
    "RED='" .. c.red .. "'",
  }, "\n"),
}

local changed = {}
for name, body in pairs(files) do
  local path = M.dir .. "/" .. name
  local text = "# Generated by hypr/theme.lua from hypr/settings.lua; edits are overwritten.\n" .. body .. "\n"
  if name:match("%.css$") then
    text = text:gsub("^# ([^\n]*)", "/* %1 */")
  elseif body:match("^<%?xml") then
    -- XML: the comment has to come after the <?xml ...?> declaration.
    local decl, rest = body:match("^([^\n]*)\n(.*)$")
    text = decl .. "\n<!-- Generated by hypr/theme.lua from hypr/settings.lua; edits are overwritten. -->\n" .. rest .. "\n"
  end
  if lib.read(path) ~= text and lib.write(path, text) then
    changed[name] = true
  end
end

-- Luciole (the file manager) watches only its own config folder, not where a
-- link points, so its files are written there directly. It reloads them itself.
-- colors.toml: its Material-style roles from the palette, laid out as in GTK
-- (sidebar bg_dark, menus bg_light, hover and selection `selection`).
-- config.toml: its base settings (it writes only settings.toml, which wins):
-- corners from appearance.rounding, 9 px being its largest radius at scale 1.
do
  local roles = {
    { "primary", c.accent }, { "on_primary", text_on(c.accent) },
    { "primary_container", c.selection }, { "on_primary_container", c.fg_bright },
    { "secondary", c.orange }, { "on_secondary", text_on(c.orange) },
    { "secondary_container", c.bg_light }, { "on_secondary_container", c.fg },
    { "tertiary", c.magenta }, { "on_tertiary", text_on(c.magenta) },
    { "tertiary_container", c.selection }, { "on_tertiary_container", c.fg_bright },
    { "error", c.red }, { "on_error", text_on(c.red) },
    { "error_container", c.red }, { "on_error_container", text_on(c.red) },
    { "surface", c.bg },
    { "surface_container_low", c.bg_dark },
    { "surface_container", c.bg_dark },
    { "surface_container_high", c.bg_light },
    { "surface_container_highest", c.selection },
    { "on_surface", c.fg }, { "on_surface_variant", c.fg_dark },
    { "outline_variant", c.muted },
    { "hover", c.selection }, { "on_hover", c.fg_bright },
    { "shadow", "#000000" }, { "scrim", "#000000" },
  }
  local lines = {}
  for _, pair in ipairs(roles) do
    lines[#lines + 1] = pair[1] .. ' = "' .. pair[2] .. '"'
  end
  local palette = table.concat(lines, "\n")
  local rounding = lib.clamp(settings.appearance.rounding, 0, 18, 0)
  local luciole = {
    -- Automatic reads [colors]. Dark and Light (Luciole's own setting) read their own table.
    ["colors.toml"] = "[colors]\n" .. palette .. "\n\n[" .. (info.mode == "light" and "light" or "dark") .. "]\n" .. palette,
    ["config.toml"] = "schema_version = 1\n\n[browser]\n"
      .. string.format("corner_radius_scale = %.2f", rounding / 9),
  }
  local dir = lib.xdg("config") .. "/luciole"
  for name, body in pairs(luciole) do
    local path = dir .. "/" .. name
    local text = "# Generated by hypr/theme.lua from hypr/settings.lua; edits are overwritten.\n" .. body .. "\n"
    if lib.read(path) ~= text then lib.write(path, text) end
  end
end

-- Hyprland's own dialogs (hyprtoolkit: the screen share picker, the password
-- prompt). A real file, since hyprtoolkit doesn't see a link's target change.
-- One that isn't ours stays as it is.
do
  local header = "# Generated by hypr/theme.lua from hypr/settings.lua; edits are overwritten.\n"
  local rounding = math.floor(lib.clamp(settings.appearance.rounding, 0, 18, 0))
  local function color(hex) return "rgb(" .. hex:sub(2) .. ")" end
  local text = header .. table.concat({
    "background = " .. color(c.bg),
    "base = " .. color(c.bg_light),
    "alternate_base = " .. color(c.selection),
    "text = " .. color(c.fg),
    "bright_text = " .. color(c.fg_bright),
    "link_text = " .. color(c.blue),
    "accent = " .. color(c.accent),
    "accent_secondary = " .. color(c.orange),
    "font_family = " .. fonts.sans:gsub("#", "##"),
    "font_family_monospace = " .. fonts.mono:gsub("#", "##"),
    "icon_theme = " .. (info.mode == "light" and "Papirus" or "Papirus-Dark"),
    "rounding_large = " .. rounding,
    "rounding_small = " .. math.floor(rounding / 2),
  }, "\n") .. "\n"
  local path = lib.xdg("config") .. "/hypr/hyprtoolkit.conf"
  local old = lib.read(path)
  if old ~= text and (not old or old:sub(1, #header) == header) then lib.write(path, text) end
end

-- Make running tools pick up new colors (hyprlock and the wallpaper read them
-- on their next start). Not on the session's first load: the tools aren't
-- running yet, and autostart starts them with these files.
local marker = lib.xdg("runtime") .. "/hypr-theme-loaded"
if not lib.read(marker) then
  lib.write(marker, "1\n")
  -- GTK settings (gsettings) still apply: nothing at startup sets them, and on
  -- a fresh install these files are new.
  -- So does hypridle: it may have started before this file existed.
  changed = { ["mode"] = changed["mode"], ["fonts.sh"] = changed["fonts.sh"], ["hypridle.conf"] = changed["hypridle.conf"],
    ["icons.conf"] = changed["icons.conf"],
    ["gtk3.css"] = changed["gtk3.css"] }
end

if changed["mako.conf"] then
  hl.exec_cmd("makoctl reload")
end
if changed["ghostty.conf"] then
  hl.exec_cmd("pkill -USR2 -x ghostty")
end
if changed["mode"] then
  local dark = info.mode ~= "light"
  hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme " .. (dark and "prefer-dark" or "prefer-light"))
end
if changed["fonts.sh"] then
  hl.exec_cmd(lib.shq(os.getenv("HOME") .. "/.local/bin/gtk-fonts"))
end
-- Same theme name, new colors: switch away and back so running GTK3 apps
-- reload it (GTK4/libadwaita apps read gtk4.css at start only).
if changed["gtk3.css"] then
  hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark; sleep 0.3; "
    .. "gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-palette")
end
if changed["icons.conf"] then
  hl.exec_cmd(lib.shq(os.getenv("HOME") .. "/.local/bin/folder-icons"))
end
-- One restart through systemd: separate pkill and start commands raced when
-- the theme changed several times in a row and could leave no server at all.
if changed["hypridle.conf"] then
  hl.exec_cmd("systemctl --user try-restart hypridle.service")
end
if changed["swayosd.css"] then
  hl.exec_cmd("systemctl --user try-restart swayosd.service")
end

return M
