-- Keyboard layout per window instead of global: each window remembers its own
-- layout (us/ua). New windows start with the first layout, or the one
-- keyboard.window_layouts in hypr/settings.lua gives their class:
--   window_layouts = { ["org.telegram.desktop"] = "ua", ["*.Chromium*"] = "us" }
-- (`*` matches anything; the most specific pattern wins).
--
-- Hyprland has no "layout changed" event, so the layout is saved when focus
-- leaves a window: at that moment the active layout is that window's layout.
--
-- Hyprland starts a fresh Lua state on every config reload (each save in the
-- settings panel), so what's remembered lives in $XDG_RUNTIME_DIR: it survives
-- reloads and is gone after logout.

local kb = require("hypr.settings").keyboard

local state_file = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-window-layouts"

-- { layouts = { [address] = index }, current = address }
local function load()
  local state = { layouts = {}, current = nil }
  local f = io.open(state_file, "r")
  if not f then return state end
  local alive = {}
  for _, w in ipairs(hl.get_windows()) do alive[w.address] = true end
  for line in f:lines() do
    local key, value = line:match("^(%S+) (%S+)$")
    if key == "current" and alive[value] then
      state.current = value
    elseif key and alive[key] and tonumber(value) then
      state.layouts[key] = math.floor(tonumber(value))
    end
  end
  f:close()
  return state
end

local state = load()

local function save()
  local out = {}
  if state.current then table.insert(out, "current " .. state.current) end
  for address, index in pairs(state.layouts) do
    table.insert(out, address .. " " .. index)
  end
  local f = io.open(state_file, "w")
  if f then
    f:write(table.concat(out, "\n"), "\n")
    f:close()
  end
end

-- Index of each layout name in keyboard.layouts ("us,ua": us = 0, ua = 1).
local layout_index = {}
do
  local i = 0
  for name in tostring(kb.layouts or ""):gmatch("[^,%s]+") do
    if layout_index[name] == nil then layout_index[name] = i end
    i = i + 1
  end
end

-- Layout for a new window of `class`: the most specific window_layouts match,
-- else the first layout.
local function default_for(class)
  local best, best_len = 0, -1
  if type(kb.window_layouts) ~= "table" or not class or class == "" then return best end
  for pattern, name in pairs(kb.window_layouts) do
    local index = type(pattern) == "string" and layout_index[name]
    if index then
      local re = "^" .. pattern:gsub("[%-%.%+%[%]%(%)%$%^%%%?]", "%%%0"):gsub("%*", ".*") .. "$"
      local len = pattern == class and math.huge or #pattern
      if class:match(re) and len > best_len then
        best, best_len = index, len
      end
    end
  end
  return best
end

local function main_keyboard()
  for _, device in ipairs(hl.get_devices()) do
    if device.type == "keyboard" and device.main then
      return device
    end
  end
end

hl.on("window.active", function(window)
  local keyboard = main_keyboard()
  if not keyboard or keyboard.active_layout_index == nil then
    return
  end

  if state.current then
    state.layouts[state.current] = keyboard.active_layout_index
  end

  state.current = window and window.address or nil
  if state.current then
    local wanted = state.layouts[state.current]
    if wanted == nil then
      wanted = default_for(window.class)
      state.layouts[state.current] = wanted
    end
    if wanted ~= keyboard.active_layout_index then
      hl.exec_cmd("hyprctl switchxkblayout all " .. wanted)
    end
  end
  save()
end)

hl.on("window.destroy", function(window)
  if window and window.address then
    state.layouts[window.address] = nil
    if state.current == window.address then
      state.current = nil
    end
    save()
  end
end)
