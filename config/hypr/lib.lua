-- Shared helpers for the config modules.

local M = {}

-- Launch an app as its own systemd unit via uwsm: every app gets its own scope,
-- inherits the session environment and doesn't die together with Hyprland.
function M.launch(cmd)
  return "uwsm-app -- " .. cmd
end

-- Dispatcher for keybindings: launch an app via uwsm.
function M.run(cmd)
  return hl.dsp.exec_cmd(M.launch(cmd))
end

-- The main modifier (keyboard.main_mod in hypr/settings.lua): bindings are
-- written with SUPER, and SUPER becomes this one. The two trade places, so
-- with ALT a "SUPER + ALT + F" becomes "ALT + SUPER + F", not "ALT + ALT + F".
local main_mods = { SUPER = true, ALT = true }
-- Read from the settings once they're loaded (not required from here:
-- hardware profiles bind keys while settings.lua is still loading them).
local function main_mod()
  local settings = package.loaded["hypr.settings"]
  local mod = type(settings) == "table" and type(settings.keyboard) == "table"
    and tostring(settings.keyboard.main_mod or ""):upper() or ""
  return main_mods[mod] and mod or "SUPER"
end

function M.keys(keys)
  local mod = main_mod()
  if mod == "SUPER" then return keys end
  local parts = {}
  for part in keys:gmatch("[^+]+") do
    local p = part:match("^%s*(.-)%s*$")
    if p:upper() == "SUPER" then p = mod elseif p:upper() == mod then p = "SUPER" end
    table.insert(parts, p)
  end
  return table.concat(parts, " + ")
end

-- Keybinding with a description (shown by SUPER+K and `hyprctl binds`).
-- A string dispatcher is run as a shell command. Keys go through M.keys.
function M.bind(keys, description, dispatcher, opts)
  keys = M.keys(keys)
  opts = opts or {}
  opts.description = description
  if type(dispatcher) == "string" then
    dispatcher = hl.dsp.exec_cmd(dispatcher)
  end
  return hl.bind(keys, dispatcher, opts)
end

-- Window rule: M.window("class-regex", { float = true }) or
-- M.window({ class = "...", title = "..." }, { ... })
function M.window(match, rules)
  rules.match = type(match) == "string" and { class = match } or match
  return hl.window_rule(rules)
end

-- require() for a per-machine file that may not exist. Returns its value. For
-- a file that exists but fails (a syntax error, ...) returns nil and the error.
function M.require_optional(name)
  local ok, value = pcall(require, name)
  if ok then return value end
  value = tostring(value)
  if value:find("module '" .. name .. "' not found", 1, true) then return nil end
  return nil, value
end

function M.exists(path)
  local f = io.open(path, "r")
  if f then f:close() end
  return f ~= nil
end

-- A message at the top of the screen (Hyprland's own notifications).
function M.notify(text, timeout_ms)
  pcall(function()
    hl.notification.create({ text = text, timeout = timeout_ms or 10000 })
  end)
end

return M
