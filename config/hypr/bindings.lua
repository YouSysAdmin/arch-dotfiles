-- Keybindings.
-- List with descriptions: SUPER+K or `hyprctl binds`.
-- https://wiki.hypr.land/configuring/core/binds/
--
-- Digits and symbols are bound by keycode (code:N) rather than keysym so the
-- bindings work the same in both the us and ua layouts.

local u = require("hypr.lib")
local bind = u.bind
local run = u.run

local apps = require("hypr.settings").apps -- terminal, browser, files
local terminal, browser, files = apps.terminal, apps.browser, apps.files

---------------------------------------------------------------------------
-- Applications
---------------------------------------------------------------------------
bind("SUPER + RETURN", "Terminal (current directory)", run("terminal-here " .. terminal))
bind("SUPER + SHIFT + RETURN", "Terminal (home)", run(terminal))
bind("SUPER + SHIFT + B", "Browser", run(browser))
bind("SUPER + SHIFT + ALT + B", "Browser (private)", run(browser .. " --private-window"))
bind("SUPER + SHIFT + F", "File manager", run(files))
bind("SUPER + SHIFT + ALT + F", "File manager (current directory)", run("terminal-here --as-arg " .. files))
bind("SUPER + SHIFT + T", "Activity (btop)", run("tui-float btop"))

-- Launcher on SUPER+SPACE (layout switch is on Caps Lock).
-- Menus and panels live in Quickshell (~/.config/quickshell) and open over IPC.
bind("SUPER + SPACE", "App launcher", "qs ipc call launcher toggle")

---------------------------------------------------------------------------
-- System menus and utilities
---------------------------------------------------------------------------
bind("SUPER + ESCAPE", "Power menu", "qs ipc call power toggle")
bind("XF86PowerOff", "Power menu", "qs ipc call power toggle", { locked = true })
bind("SUPER + K", "Keybindings", "qs ipc call keybindings toggle")
bind("SUPER + CTRL + L", "Lock screen", "loginctl lock-session")
bind("SUPER + CTRL + V", "Clipboard history", "qs ipc call clipboard toggle")
bind("SUPER + SHIFT + SPACE", "Toggle bar", "qs ipc call bar toggle")
bind("SUPER + CTRL + SPACE", "Wallpaper picker", "qs ipc call wallpaper toggle")
bind("SUPER + CTRL + T", "Theme picker", "qs ipc call themes toggle")

bind("SUPER + CTRL + A", "Audio panel", "qs ipc call audio toggle")
bind("SUPER + SHIFT + S", "Quick notes", "qs ipc call notes toggle")
bind("SUPER + CTRL + D", "Display panel (refresh rate, scale)", "qs ipc call display toggle")
bind("SUPER + CTRL + M", "Night light on/off", "qs ipc call nightlight toggle")
bind("SUPER + CTRL + S", "Settings", "qs ipc call settings toggle")
bind("SUPER + CTRL + B", "Bluetooth panel", "qs ipc call bluetooth toggle")
bind("SUPER + CTRL + N", "Network panel", "qs ipc call network toggle")

-- Notifications (mako). SUPER+N: the notification center.
bind("SUPER + N", "Notification center", "qs ipc call notifications toggle")
bind("SUPER + comma", "Dismiss notification", "makoctl dismiss")
bind("SUPER + SHIFT + comma", "Dismiss all notifications", "makoctl dismiss --all")
bind("SUPER + ALT + comma", "Restore last notification", "makoctl restore")
-- Through Quickshell so the bar's indicator follows. Plain makoctl when it isn't running.
bind("SUPER + CTRL + comma", "Toggle do not disturb", "qs ipc call notifications toggleDnd || makoctl mode -t do-not-disturb")

-- Screenshots, screen recording and color picker. CTRL+PRINT: the capture panel.
bind("PRINT", "Screenshot region", "screenshot region")
bind("SHIFT + PRINT", "Screenshot screen", "screenshot output")
bind("CTRL + PRINT", "Capture panel", "qs ipc call capture toggle")
bind("ALT + PRINT", "Record region (again: stop)", "screenrecord region")
bind("ALT + SHIFT + PRINT", "Record screen (again: stop)", "screenrecord output")
bind("SUPER + PRINT", "Color picker", "pkill hyprpicker || hyprpicker -a")

---------------------------------------------------------------------------
-- Windows
---------------------------------------------------------------------------
-- A shell panel (Settings, notes, a picker, ...) holds the keyboard over the
-- windows, but Hyprland's binds still go to the window under it.
local function shell_panel_open()
  for _, layer in ipairs(hl.get_layers() or {}) do
    if layer.mapped and layer.keyboard_interactivity ~= 0 then return true end
  end
  return false
end

-- Close the panel then, not the window.
local function close()
  if shell_panel_open() then
    hl.dispatch(hl.dsp.exec_cmd("qs ipc call panels closeAll"))
    return
  end
  hl.dispatch(hl.dsp.window.close())
end
bind("SUPER + W", "Close window (or the open panel)", close)
bind("SUPER + Q", "Close window (or the open panel)", close)
bind("SUPER + J", "Toggle split", hl.dsp.layout("togglesplit"))
bind("SUPER + P", "Pseudo tile", hl.dsp.window.pseudo())

-- Hyprland picks the size of a window that starts floating without looking at
-- the gaps, so its border could end up past the screen edge. Bring it back
-- inside the free area (without the bar), at the same distance as tiled ones.
local function keep_on_screen(window)
  local monitor = window.monitor
  if not window.floating or not monitor then
    return
  end
  local width, height = monitor.width / monitor.scale, monitor.height / monitor.scale
  if monitor.transform % 2 == 1 then -- rotated by 90 or 270 degrees
    width, height = height, width
  end
  local gaps, border = hl.get_config("general.gaps_out"), hl.get_config("general.border_size")
  local reserved = monitor.reserved
  local left = monitor.x + reserved.left + gaps.left + border
  local top = monitor.y + reserved.top + gaps.top + border
  local right = monitor.x + width - reserved.right - gaps.right - border
  local bottom = monitor.y + height - reserved.bottom - gaps.bottom - border

  local at, size = window.at, window.size
  local w = math.floor(math.min(size.x, right - left))
  local h = math.floor(math.min(size.y, bottom - top))
  local x = math.floor(u.clamp(at.x, left, right - w))
  local y = math.floor(u.clamp(at.y, top, bottom - h))
  if w ~= size.x or h ~= size.y then
    hl.dispatch(hl.dsp.window.resize({ x = w, y = h, window = window }))
  end
  -- Always: a resize may have moved the window.
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = window }))
end

local function toggle_floating(window)
  hl.dispatch(hl.dsp.window.float({ action = "toggle", window = window }))
  keep_on_screen(window)
end

bind("SUPER + T", "Toggle floating", function()
  local window = hl.get_active_window()
  if window then
    toggle_floating(window)
  end
end)
bind("SUPER + F", "Fullscreen", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind("SUPER + ALT + F", "Maximize", hl.dsp.window.fullscreen({ mode = "maximized" }))
bind("SUPER + O", "Pop window out (float & pin)", function()
  local window = hl.get_active_window()
  if not window then
    return
  end
  local pinned, floating = window.pinned, window.floating
  -- Only a floating window can be pinned, so one that already floats must not
  -- be toggled back to tiled first.
  if pinned or not floating then
    toggle_floating(window)
  end
  if not pinned then
    hl.dispatch(hl.dsp.window.pin())
  end
end)

for _, d in ipairs({ { "LEFT", "l", "left" }, { "RIGHT", "r", "right" }, { "UP", "u", "up" }, { "DOWN", "d", "down" } }) do
  local key, dir, name = d[1], d[2], d[3]
  bind("SUPER + " .. key, "Focus " .. name, hl.dsp.focus({ direction = dir }))
  bind("SUPER + SHIFT + " .. key, "Swap window " .. name, hl.dsp.window.swap({ direction = dir }))
  bind("SUPER + ALT + " .. key, "Move window into group " .. name, hl.dsp.window.move({ into_group = dir }))
end

-- Resize: SUPER + minus/equal (+SHIFT for height).
bind("SUPER + code:20", "Shrink width", hl.dsp.window.resize({ x = -100, y = 0, relative = true }), { repeating = true })
bind("SUPER + code:21", "Grow width", hl.dsp.window.resize({ x = 100, y = 0, relative = true }), { repeating = true })
bind("SUPER + SHIFT + code:20", "Shrink height", hl.dsp.window.resize({ x = 0, y = -100, relative = true }), { repeating = true })
bind("SUPER + SHIFT + code:21", "Grow height", hl.dsp.window.resize({ x = 0, y = 100, relative = true }), { repeating = true })

-- Mouse: SUPER + LMB to move, SUPER + RMB to resize.
bind("SUPER + mouse:272", "Move window", hl.dsp.window.drag(), { mouse = true })
bind("SUPER + mouse:273", "Resize window", hl.dsp.window.resize(), { mouse = true })

-- ALT+TAB between windows.
bind("ALT + TAB", "Next window", function()
  hl.dispatch(hl.dsp.window.cycle_next())
  hl.dispatch(hl.dsp.window.bring_to_top())
end)
bind("ALT + SHIFT + TAB", "Previous window", function()
  hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
  hl.dispatch(hl.dsp.window.bring_to_top())
end)

-- Groups (tabbed windows).
bind("SUPER + G", "Toggle group", hl.dsp.group.toggle())
bind("SUPER + ALT + G", "Move window out of group", hl.dsp.window.move({ out_of_group = true }))
bind("SUPER + ALT + TAB", "Next window in group", hl.dsp.group.next())
bind("SUPER + ALT + SHIFT + TAB", "Previous window in group", hl.dsp.group.prev())

---------------------------------------------------------------------------
-- Workspaces
---------------------------------------------------------------------------
for i = 1, 10 do
  local key = "code:" .. (i + 9) -- 1..9, 0
  bind("SUPER + " .. key, "Workspace " .. i, hl.dsp.focus({ workspace = i }))
  bind("SUPER + SHIFT + " .. key, "Move window to workspace " .. i, hl.dsp.window.move({ workspace = i }))
  bind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. i, hl.dsp.window.move({ workspace = i, follow = false }))
end

bind("SUPER + TAB", "Next workspace", hl.dsp.focus({ workspace = "m+1" }))
bind("SUPER + SHIFT + TAB", "Previous workspace", hl.dsp.focus({ workspace = "m-1" }))
bind("SUPER + CTRL + TAB", "Former workspace", hl.dsp.focus({ workspace = "previous" }))
bind("SUPER + mouse_down", "Next workspace", hl.dsp.focus({ workspace = "e+1" }))
bind("SUPER + mouse_up", "Previous workspace", hl.dsp.focus({ workspace = "e-1" }))

-- Minimize: to the hidden workspace special:minimized (the bar shows how many).
bind("SUPER + M", "Minimize window", hl.dsp.window.move({ workspace = "special:minimized", follow = false }))
bind("SUPER + ALT + M", "Restore last minimized", "qs ipc call minimized restoreLast")
bind("SUPER + S", "Toggle scratchpad", hl.dsp.workspace.toggle_special("scratchpad"))
bind("SUPER + ALT + S", "Move window to scratchpad", hl.dsp.window.move({ workspace = "special:scratchpad", follow = false }))

---------------------------------------------------------------------------
-- Universal clipboard: SUPER+C/V/X/A work the same in
-- terminals (Ctrl+Shift+C/V) and in regular apps (Ctrl+C/V).
---------------------------------------------------------------------------
local function is_terminal(window)
  return u.has_tag(window, "terminal")
end

-- send_shortcut can leave the key stuck down, so send press and release
-- separately. Keys go by keycode: a name ("V") is looked up in the current
-- layout and sometimes isn't found there ("send_key_state: key not found").
local keycode = { A = "code:38", C = "code:54", V = "code:55", X = "code:53" }
local function send(mods, key)
  key = keycode[key] or key
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

-- Over a shell panel the keys would reach the window under it: the shell does
-- the action on the panel's focused field instead (ui/PopupPanel.qml).
local function clip(key, action, terminal_aware)
  return function()
    if shell_panel_open() then
      hl.dispatch(hl.dsp.exec_cmd("qs ipc call panels edit " .. action))
      return
    end
    local mods = (terminal_aware and is_terminal(hl.get_active_window())) and "CTRL SHIFT" or "CTRL"
    send(mods, key)
  end
end

bind("SUPER + C", "Copy", clip("C", "copy", true))
bind("SUPER + V", "Paste", clip("V", "paste", true))
bind("SUPER + X", "Cut", clip("X", "cut", false))
bind("SUPER + A", "Select all", clip("A", "selectAll", false))

---------------------------------------------------------------------------
-- Media keys (swayosd shows the level on screen)
---------------------------------------------------------------------------
local media = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume", "Volume up", "swayosd-client --output-volume raise", media)
bind("XF86AudioLowerVolume", "Volume down", "swayosd-client --output-volume lower", media)
bind("ALT + XF86AudioRaiseVolume", "Volume up 1%", "swayosd-client --output-volume +1", media)
bind("ALT + XF86AudioLowerVolume", "Volume down 1%", "swayosd-client --output-volume -1", media)
bind("XF86AudioMute", "Mute", "swayosd-client --output-volume mute-toggle", { locked = true })
bind("XF86AudioMicMute", "Mute microphone", "swayosd-client --input-volume mute-toggle", { locked = true })
bind("XF86MonBrightnessUp", "Brightness up", "swayosd-client --brightness raise", media)
bind("XF86MonBrightnessDown", "Brightness down", "swayosd-client --brightness lower", media)
bind("XF86KbdBrightnessUp", "Keyboard backlight up", "brightnessctl -d '*::kbd_backlight' set +1", media)
bind("XF86KbdBrightnessDown", "Keyboard backlight down", "brightnessctl -d '*::kbd_backlight' set 1-", media)

bind("XF86AudioPlay", "Play/pause", "playerctl play-pause", { locked = true })
bind("XF86AudioPause", "Play/pause", "playerctl play-pause", { locked = true })
bind("XF86AudioStop", "Stop playback", "playerctl stop", { locked = true })
bind("XF86AudioNext", "Next track", "playerctl next", { locked = true })
bind("XF86AudioPrev", "Previous track", "playerctl previous", { locked = true })
