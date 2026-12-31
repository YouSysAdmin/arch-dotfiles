-- ALT+TAB: the windows of every workspace, last used first. One quick press goes
-- back to the previous window. While the modifier is held, TAB (or the arrows)
-- moves on, with SHIFT backwards, letting go focuses the chosen window and Esc
-- stays where you were.
--
-- All of the choosing is here, so it works without the shell too. The shell
-- only draws the list (config/quickshell/WindowSwitcher.qml) from the event
--   custom>>switcher:<which one, from 1>:<addresses, comma separated>
-- where an empty list means it's over. A "!" after an address: no picture of this
-- one. Capturing a window squeezed to nothing kills the shell's Wayland connection.

local u = require("hypr.lib")

local M = {}

-- An event holds 1024 bytes and an address is about 15. Nobody tabs further.
local max_windows = 60
local min_pictured = 10 -- pixels

local windows -- addresses while choosing, nil otherwise
local index = 0
local timer
local held_binds = {}

-- The modifier of ALT+TAB after keyboard.main_mod had its say.
local modifiers = u.keys("ALT + TAB"):find("SUPER", 1, true) and { "Super_L", "Super_R" } or { "Alt_L", "Alt_R" }

local function find(address)
  return hl.get_window("address:" .. address)
end

local function tell_shell()
  local list = {}
  for i, address in ipairs(windows or {}) do
    local w = find(address)
    local pictured = w and w.size.x >= min_pictured and w.size.y >= min_pictured
    list[i] = address .. (pictured and "" or "!")
  end
  hl.dispatch(hl.dsp.event("switcher:" .. index .. ":" .. table.concat(list, ",")))
end

local function finish()
  windows, index = nil, 0
  if timer then timer:set_enabled(false) end
  timer = nil
  for _, bind in ipairs(held_binds) do bind:set_enabled(false) end
  tell_shell()
end

local function accept()
  local address = windows and windows[index]
  finish()
  if address and find(address) then
    hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))
    hl.dispatch(hl.dsp.window.bring_to_top())
  end
end

-- Special workspaces (minimized windows, the scratchpad) have keys of their own.
local function by_last_use()
  local found = {}
  for _, w in ipairs(hl.get_windows() or {}) do
    if w.mapped and w.workspace and not w.workspace.special then
      found[#found + 1] = { address = w.address, order = w.focus_history_id }
    end
  end
  table.sort(found, function(a, b) return a.order < b.order end)
  local list = {}
  for i = 1, math.min(#found, max_windows) do list[i] = found[i].address end
  return list
end

local function start()
  windows = by_last_use()
  if #windows == 0 then
    windows = nil
    return false
  end
  local active = hl.get_active_window()
  index = 0
  for i, address in ipairs(windows) do
    if active and address == active.address then index = i end
  end
  for _, bind in ipairs(held_binds) do bind:set_enabled(true) end
  -- Asking for the key's state, rather than a bind on its release, can't miss
  -- it (a lock screen or another grab may take the release).
  timer = hl.timer(function()
    if windows and not (hl.is_key_down(modifiers[1]) or hl.is_key_down(modifiers[2])) then accept() end
  end, { timeout = 15, type = "repeat" })
  return true
end

local function step(by)
  if not windows then
    if not start() then return end
    -- Nothing focused (an empty workspace): the last used window comes first.
    if index == 0 and by < 0 then index = 1 end
  else
    -- Leave out the ones closed since.
    local current, open = windows[index], {}
    for _, address in ipairs(windows) do
      if find(address) then open[#open + 1] = address end
    end
    if #open == 0 then return finish() end
    windows, index = open, math.min(index, #open)
    for i, address in ipairs(open) do
      if address == current then index = i end
    end
  end
  index = (index + by - 1) % #windows + 1
  tell_shell()
end

-- A click in the shell's list:
--   hyprctl dispatch 'function() pick_window("0x55d0c0a81230") end'
function _G.pick_window(address)
  for i, known in ipairs(windows or {}) do
    if known == address then
      index = i
      return accept()
    end
  end
end

function M.next() step(1) end
function M.previous() step(-1) end

-- Only while choosing: the rest of the time these keys belong to the apps.
for keys, action in pairs({
  ["ALT + ESCAPE"] = finish,
  ["ALT + RIGHT"] = M.next,
  ["ALT + LEFT"] = M.previous,
}) do
  local bind = hl.bind(u.keys(keys), action)
  bind:set_enabled(false)
  held_binds[#held_binds + 1] = bind
end

return M
