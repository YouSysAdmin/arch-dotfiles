-- Window rules. Find a window's class with `hyprctl clients`.
-- https://wiki.hypr.land/configuring/core/rules/

local u = require("hypr.lib")

-- Ignore apps asking to maximize themselves: tiling decides the size.
u.window(".*", { suppress_event = "maximize" })

-- Fix dragging issues with XWayland.
u.window(
  { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
  { no_focus = true }
)

-- Floating windows: the floating-window tag gives one size and centers them.
u.window({ tag = "floating-window" }, { float = true, center = true, size = { 875, 600 } })

-- TUI utilities run with the TUI.float app-id (see misc/bin/tui-float).
u.window("(TUI\\.float.*|org\\.pulseaudio\\.pavucontrol|blueman-manager|nm-connection-editor)", {
  tag = "+floating-window",
})

-- btop (SUPER+SHIFT+T) needs room: 85% of the screen instead of the tag's size.
-- Matched on the tag too, so it is applied after the tag's own size rule.
u.window({ tag = "floating-window", class = "TUI\\.float\\.btop" }, { size = "monitor_w*0.85 monitor_h*0.85" })

-- Portal dialogs (file pickers, permission prompts) always float.
u.window("(xdg-desktop-portal-gtk|hyprland-share-picker|hyprpolkitagent)", { tag = "+floating-window" })
-- Thunar's small dialogs (copy progress, rename, properties) float too.
u.window({
  class = "^[Tt]hunar$",
  title = "^(File Operation Progress|Rename .*|.* - Properties|Confirm to .*|Create New .*|Attention)$",
}, { tag = "+floating-window" })
u.window({
  class = "firefox",
  title = "^(Open.*Files?|Open [Ff]older.*|Save.*Files?|Save.*As|Save|All Files|[Cc]hoose.*|File Upload)",
}, { tag = "+floating-window" })

-- Firefox Picture-in-Picture: floating, pinned, in the corner.
u.window({ class = "firefox", title = "^Picture-in-Picture$" }, {
  float = true,
  pin = true,
  keep_aspect_ratio = true,
  size = { 640, 360 },
  move = "monitor_w-650 monitor_h-370",
})

-- Camera bubble (misc/bin/camera-bubble): on every workspace, in a corner,
-- without taking the keyboard from the window you're in.
do
  local shell = require("hypr.settings").shell
  local size = math.floor(tonumber(shell.camera_size) or 240)
  size = math.max(80, math.min(1000, size))
  local corner = tostring(shell.camera_corner or "bottom-right")
  local margin = 20
  local x = corner:match("left$") and tostring(margin) or ("monitor_w-" .. (size + margin))
  local y = corner:match("^top") and tostring((tonumber(shell.bar_height) or 26) + margin)
    or ("monitor_h-" .. (size + margin))
  local rule = {
    float = true,
    pin = true,
    no_initial_focus = true,
    size = { size, size },
    move = x .. " " .. y,
  }
  -- A circle is drawn by mpv itself (a transparent window): no square frame around it.
  if shell.camera_shape == "circle" then
    rule.border_size = 0
    rule.no_shadow = true
    rule.no_blur = true
  end
  u.window({ class = "^camera-bubble$" }, rule)
end

-- Steam. The main client window tiles. Its secondary
-- windows (friends, settings, dialogs) float.
u.window("steam", { float = true, idle_inhibit = "fullscreen" })
u.window({ class = "steam", title = "^Steam$" }, { tile = true })
u.window({ class = "steam", title = "Friends List" }, { size = { 460, 800 } })

-- Proton games (class steam_app_<appid>) float instead of tiling beside other
-- windows. A game sizes its render buffer to its first window size. Tiled at
-- half width and resized afterwards, Unreal games got stuck showing a white
-- rectangle. Floating, they pick their own size and go fullscreen themselves.
u.window("^steam_app_\\d+$", { float = true, idle_inhibit = "fullscreen" })

-- Native Linux Steam games keep their own window class. Steam exports
-- SteamGameId to every game it launches (not to the client), so open such
-- windows fullscreen and keep the screen awake while they are.
u.window({ tag = "steam-game" }, { idle_inhibit = "fullscreen" })

local function steam_game_id(pid)
  local f = pid and pid > 0 and io.open("/proc/" .. pid .. "/environ", "rb")
  if not f then
    return nil
  end
  local env = "\0" .. (f:read("*a") or "")
  f:close()
  local id = env:match("%zSteamGameId=(%d+)%z")
  return id ~= "0" and id or nil
end

hl.on("window.open", function(window)
  local class = window.class or ""
  if class == "steam" or class:match("^steam_app_") or window.floating then
    return
  end
  -- Browsers and terminals started from a game inherit SteamGameId too.
  local tags = window.tags or {}
  if type(tags) == "string" then
    tags = { tags }
  end
  for _, tag in ipairs(tags) do
    if tag:gsub("%*$", "") == "terminal" then
      return
    end
  end
  if class:match("firefox") or not steam_game_id(window.pid) then
    return
  end
  hl.dispatch(hl.dsp.window.tag({ tag = "+steam-game", window = window }))
  if (window.fullscreen or 0) == 0 then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = window }))
  end
end)

-- Disable-while-typing ignores the touchpad while a key is held, so in a game
-- holding W froze the camera. Use touchpad.disable_while_typing_in_games while
-- a Steam game has focus and the normal value otherwise.
local touchpad = require("hypr.settings").touchpad
local dwt_applied = touchpad.disable_while_typing

local function is_game(window)
  if not window then
    return false
  end
  if (window.class or ""):match("^steam_app_%d+$") then
    return true
  end
  local tags = window.tags or {}
  if type(tags) == "string" then
    tags = { tags }
  end
  for _, tag in ipairs(tags) do
    if tag:gsub("%*$", "") == "steam-game" then
      return true
    end
  end
  return false
end

local function update_dwt()
  local want = touchpad.disable_while_typing
  if is_game(hl.get_active_window()) then
    want = touchpad.disable_while_typing_in_games
  end
  if want ~= dwt_applied then
    dwt_applied = want
    hl.config({ input = { touchpad = { disable_while_typing = want } } })
  end
end

hl.on("window.active", update_dwt)
-- A reload resets input to the defaults. Reapply if a game has focus now.
update_dwt()

-- satty screenshot editor: a full-screen capture would open as big as the
-- screen and slide under the bar, so cap it at 85% and center it.
u.window("com.gabm.satty", { float = true, size = "monitor_w*0.85 monitor_h*0.85", center = true })

-- imv (image viewer): floating, centered, most of the screen.
u.window("imv", { float = true, center = true, size = "monitor_w*0.8 monitor_h*0.8" })

-- Terminals: slight transparency.
u.window("(com.mitchellh.ghostty|kitty|Alacritty|foot)", { tag = "+terminal" })
u.window({ tag = "terminal" }, { opacity = require("hypr.settings").appearance.terminal_opacity })

-- Thunar: the same transparency as terminals, unless files_opacity says otherwise.
do
  local appearance = require("hypr.settings").appearance
  local opacity = appearance.files_opacity
  if opacity == nil or opacity == "" then opacity = appearance.terminal_opacity end
  u.window("^[Tt]hunar$", { opacity = opacity })
end
