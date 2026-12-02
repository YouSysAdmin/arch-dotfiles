-- Theme: the palette of the current theme (hypr/themes/<id>.lua, chosen in
-- hypr/settings.lua or with the theme picker, plus `colors` overrides), for
-- Hyprland and for the other tools.
--
-- On every config load this writes color files for the tools that can't read
-- Lua into ~/.local/state/hypr-theme/ and, if any of them changed, makes the
-- running tools reload:
--   mako.conf      included by config/mako/config
--   hyprlock.conf  sourced by config/hypr/hyprlock.conf ($bg, $fg, $accent, ...)
--   swayosd.css    passed to swayosd-server --style (hypr/autostart.lua)
--   ghostty.conf   config-file in config/ghostty/config (the theme's ghostty theme, or
--                  16 terminal colors generated from the palette)
--   mode           light/dark. A change switches GTK's color-scheme and theme
--   colors.sh      shell variables (misc/bin/wallpaper, bin/install-plymouth.sh)
--   fonts.conf     fontconfig rules from settings.fonts, included by
--                  config/fontconfig/fonts.conf. A change also updates GTK's
--                  font settings (gsettings)
--   mpv.conf       OSD and subtitle font and colors, included by config/mpv/mpv.conf
--   imv.conf       the whole imv config (it has no includes). ~/.config/imv/config links here
--   fonts.sh       the same for shell: GTK values (bin/install-theme.sh) and
--                  FREETYPE_PROPERTIES for stem darkening (config/uwsm/env)
-- The Quickshell bar gets the palette through $XDG_RUNTIME_DIR/hypr-settings.json.

local settings = require("hypr.settings")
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

M.dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr-theme"

-- Fonts (settings.fonts) for fontconfig, GTK and FreeType.
local fonts = settings.fonts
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
local function user_dir(name)
  local p = io.popen("'" .. os.getenv("HOME") .. "/.local/bin/user-dir' " .. name .. " 2>/dev/null")
  local dir = p and p:read("*l")
  if p then p:close() end
  return (dir and dir:match("^/")) and dir or (os.getenv("HOME") .. "/" .. name:sub(1, 1) .. name:sub(2):lower())
end
local pictures = user_dir("PICTURES")

local c = colors
local files = {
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

  ["ghostty.conf"] = info.terminal_theme and ("theme = " .. info.terminal_theme) or table.concat({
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
  }, "\n"),

  ["mode"] = info.mode,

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

local function read(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local text = f:read("*a")
  f:close()
  return text
end

os.execute("mkdir -p '" .. M.dir .. "'")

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
  if read(path) ~= text then
    local f = io.open(path, "w")
    if f then
      f:write(text)
      f:close()
      changed[name] = true
    end
  end
end

-- Make running tools pick up new colors (hyprlock and the wallpaper read them
-- on their next start). Not on the session's first load: the tools aren't
-- running yet, and autostart starts them with these files.
local marker = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-theme-loaded"
if not read(marker) then
  local f = io.open(marker, "w")
  if f then f:write("1\n"); f:close() end
  -- GTK settings (gsettings) still apply: nothing at startup sets them, and on
  -- a fresh install these files are new.
  changed = { ["mode"] = changed["mode"], ["fonts.sh"] = changed["fonts.sh"] }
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
  hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme " .. (dark and "Adwaita-dark" or "Adwaita"))
end
if changed["fonts.sh"] then
  hl.exec_cmd(". '" .. M.dir .. "/fonts.sh' && " .. table.concat({
    "gsettings set org.gnome.desktop.interface font-name \"$FONT_SANS $FONT_UI_SIZE\"",
    "gsettings set org.gnome.desktop.interface document-font-name \"$FONT_SANS $FONT_UI_SIZE\"",
    "gsettings set org.gnome.desktop.interface monospace-font-name \"$FONT_MONO $FONT_UI_SIZE\"",
    "gsettings set org.gnome.desktop.interface font-antialiasing $FONT_ANTIALIAS",
    "gsettings set org.gnome.desktop.interface font-rgba-order $FONT_RGBA",
    "gsettings set org.gnome.desktop.interface font-hinting $FONT_HINTING",
  }, " && "))
end
if changed["swayosd.css"] then
  hl.exec_cmd("pkill -x swayosd-server")
  hl.exec_cmd("uwsm-app -- swayosd-server --style " .. M.dir .. "/swayosd.css")
end

return M
