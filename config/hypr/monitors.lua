-- Monitors. List them with `hyprctl monitors all`.
-- https://wiki.hypr.land/configuring/core/monitors/
--
-- Generic: every monitor gets its preferred mode. Scale and the laptop panel's
-- refresh rate come from hypr/settings.lua. The display panel (Quickshell)
-- changes them per output through set_refresh() and set_scale() below. For a fixed layout on one machine
-- (positions, a specific mode), add hl.monitor() calls to ~/.config/hypr/local.lua.

local settings = require("hypr.settings").monitors
local u = require("hypr.lib")

-- Scale picked in the display panel, per output. Kept in ~/.local/state, so it
-- survives reboots. "Default" in the panel removes it.
local scale_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr-monitors"

local function scale_file(output)
  return scale_dir .. "/scale-" .. output
end

local function picked_scale(output)
  local f = output ~= "" and io.open(scale_file(output), "r")
  local scale = f and tonumber(f:read("*l"))
  if f then f:close() end
  return scale
end

-- Most specific scale entry for an output name: the panel's choice, then the
-- exact name, the longest wildcard pattern, then "*".
local function scale_for(name)
  local picked = picked_scale(name)
  if picked then
    return picked
  end
  local best, best_len = settings.scale["*"] or "auto", -1
  for pattern, scale in pairs(settings.scale) do
    if pattern ~= "*" then
      local re = "^" .. pattern:gsub("[%-%.%+%[%]%(%)%$%^%%%?]", "%%%0"):gsub("%*", ".*") .. "$"
      local len = pattern == name and math.huge or #pattern
      if name:match(re) and len > best_len then
        best, best_len = scale, len
      end
    end
  end
  return best
end

-- Every monitor not configured otherwise.
hl.monitor({
  output = "",
  mode = "preferred",
  position = "auto",
  scale = scale_for(""),
})

-- Refresh rate chosen in the display panel, per output. Hyprland starts a
-- fresh Lua state on every config reload, so the choice lives in
-- $XDG_RUNTIME_DIR: it survives reloads and is gone after logout or reboot.
local function choice_file(output)
  return (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-refresh-" .. output
end

local function read_choice(output)
  local f = io.open(choice_file(output), "r")
  local hz = f and tonumber(f:read("*l"))
  if f then f:close() end
  return hz
end

-- The monitor's own mode closest to `hz` at its current resolution, if it is
-- within 1 Hz (panels report e.g. 60.005).
local function offered(monitor, hz)
  for _, mode in ipairs(monitor.available_modes or {}) do
    if mode.width == monitor.width and mode.height == monitor.height and math.abs(mode.refresh_rate - hz) < 1 then
      return mode.refresh_rate
    end
  end
end

local function apply(monitor, hz)
  hl.monitor({
    output = monitor.name,
    mode = hz and string.format("%dx%d@%.3f", monitor.width, monitor.height, hz) or "preferred",
    position = "auto",
    scale = scale_for(monitor.name),
  })
end

-- Refresh rate an output should run at: the panel's choice, else the laptop
-- default from settings, else nil (its preferred mode).
local function wanted_hz(monitor)
  local hz = read_choice(monitor.name)
  if not hz and monitor.name:match("^eDP") and settings.laptop_refresh then
    hz = offered(monitor, settings.laptop_refresh)
  end
  return hz
end

local function setup(monitor)
  if not monitor then
    return
  end
  local hz = wanted_hz(monitor)
  -- Only touch monitors that need something beyond the catch-all rule above.
  if hz or scale_for(monitor.name) ~= scale_for("") then
    apply(monitor, hz)
  end
end

for _, monitor in ipairs(hl.get_monitors()) do
  setup(monitor)
end
hl.on("monitor.added", setup)

-- After a scale change, Hyprland keeps floating windows at their old logical
-- size and position, so they can end up past the screen edge, and swaybg keeps
-- its old buffer, which then looks blurry. The last scale per output lives in
-- $XDG_RUNTIME_DIR (reloads start a fresh Lua state), so only a real change
-- acts, not every reload.
local function last_scale_file(output)
  return (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-scale-" .. output
end

-- Shrink floating windows on `monitor` to its usable area and move them inside.
local function fit_floating(monitor)
  local r = monitor.reserved or {}
  local transposed = monitor.transform % 2 == 1
  local w = (transposed and monitor.height or monitor.width) / monitor.scale
  local h = (transposed and monitor.width or monitor.height) / monitor.scale
  local left = monitor.x + (r.left or 0)
  local top = monitor.y + (r.top or 0)
  local right = monitor.x + w - (r.right or 0)
  local bottom = monitor.y + h - (r.bottom or 0)
  for _, win in ipairs(hl.get_windows({ floating = true, monitor = monitor.name })) do
    if not win.fullscreen or win.fullscreen == 0 then
      local target = "address:" .. win.address
      local sw = math.min(win.size.x, right - left)
      local sh = math.min(win.size.y, bottom - top)
      if sw ~= win.size.x or sh ~= win.size.y then
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(sw), y = math.floor(sh), window = target }))
      end
      local x = math.max(left, math.min(win.at.x, right - sw))
      local y = math.max(top, math.min(win.at.y, bottom - sh))
      if x ~= win.at.x or y ~= win.at.y then
        hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = target }))
      end
    end
  end
end

-- Record each output's scale. True when it differs from an earlier record.
local function scale_changed(monitor)
  local file = last_scale_file(monitor.name)
  local f = io.open(file, "r")
  local last = f and tonumber(f:read("*l"))
  if f then f:close() end
  if last == monitor.scale then
    return false
  end
  f = io.open(file, "w")
  if f then
    f:write(tostring(monitor.scale), "\n")
    f:close()
  end
  return last ~= nil
end

-- Scales at load time, so the first change of the session is noticed too.
for _, monitor in ipairs(hl.get_monitors()) do
  scale_changed(monitor)
end

hl.on("monitor.layout_changed", function()
  local changed = false
  for _, monitor in ipairs(hl.get_monitors()) do
    if scale_changed(monitor) then
      fit_floating(monitor)
      changed = true
    end
  end
  if changed then
    hl.exec_cmd(u.launch("wallpaper"))
  end
end)

-- Used by the display panel:
--   hyprctl dispatch 'function() set_refresh("eDP-1", 165) end'
--   hyprctl dispatch 'function() set_scale("eDP-1", 1.25) end'   (nil: back to settings)
function _G.set_refresh(output, hz)
  local f = io.open(choice_file(output), "w")
  if f then
    f:write(tostring(hz), "\n")
    f:close()
  end
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == output then
      apply(monitor, hz)
    end
  end
end

function _G.set_scale(output, scale)
  if scale then
    os.execute("mkdir -p '" .. scale_dir .. "'")
    local f = io.open(scale_file(output), "w")
    if f then
      f:write(tostring(scale), "\n")
      f:close()
    end
  else
    os.remove(scale_file(output))
  end
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == output then
      apply(monitor, wanted_hz(monitor))
    end
  end
end
