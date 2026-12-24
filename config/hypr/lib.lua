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

-- XDG base directories with the spec's fallbacks: "state", "config" or "runtime".
-- The runtime dir falls back to /tmp.
function M.xdg(kind)
  local home = os.getenv("HOME")
  if kind == "state" then
    return os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
  elseif kind == "config" then
    return os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
  elseif kind == "runtime" then
    return os.getenv("XDG_RUNTIME_DIR") or "/tmp"
  end
  error("hypr.lib.xdg: unknown kind " .. tostring(kind))
end

-- The whole file, or nil when it can't be opened.
function M.read(path)
  local f = path and io.open(path, "r")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

-- The file's first line (without the newline), or nil when it can't be
-- opened or is empty.
function M.read_line(path)
  local f = path and io.open(path, "r")
  if not f then return nil end
  local line = f:read("l")
  f:close()
  return line
end

-- A string as one single-quoted shell word.
function M.shq(s)
  return "'" .. (tostring(s):gsub("'", "'\\''")) .. "'"
end

-- Write a file atomically: into path.tmp, then renamed over path, so readers
-- never see half a file. Creates the parent directory if needed. True on success.
function M.write(path, text)
  local tmp = path .. ".tmp"
  local f = io.open(tmp, "w")
  if not f then
    local dir = path:match("^(.+)/[^/]+$")
    if dir then os.execute("mkdir -p -- " .. M.shq(dir)) end
    f = io.open(tmp, "w")
    if not f then return false end
  end
  local ok = f:write(text)
  ok = f:close() and ok
  if ok and os.rename(tmp, path) then return true end
  os.remove(tmp)
  return false
end

-- A list ({ "a", "b" }): a table with keys 1..n and nothing else. Empty is not one.
function M.is_list(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  for i = 1, n do
    if t[i] == nil then return false end
  end
  return n > 0
end

-- Minimal JSON: tables, strings, numbers, booleans. Lists become arrays, other
-- tables objects with their keys as strings. An empty table is written as [].
-- Lua can't tell the two apart, and QML reads it as either. Keys are sorted, so
-- the same value always gives the same text (pairs() order changes per load).
function M.json(value)
  local t = type(value)
  if t == "table" and (next(value) == nil or M.is_list(value)) then
    local parts = {}
    for _, v in ipairs(value) do
      table.insert(parts, M.json(v))
    end
    return "[" .. table.concat(parts, ",") .. "]"
  elseif t == "table" then
    local keys = {}
    for k in pairs(value) do table.insert(keys, k) end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do
      table.insert(parts, M.json(tostring(k)) .. ":" .. M.json(value[k]))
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

-- The value of the most specific pattern in `map` that matches `name` (a
-- string, or a list of names, any of which may match): an exact name wins,
-- then the longest pattern. `*` in a pattern matches anything. `accept(value,
-- pattern)`, if given, skips entries it returns false for. Returns the value
-- and its pattern, or nil.
function M.glob_best(map, name, accept)
  if type(map) ~= "table" then return nil end
  local names = type(name) == "table" and name or { name }
  local best, best_pattern, best_len = nil, nil, -1
  for pattern, value in pairs(map) do
    if type(pattern) == "string" and (not accept or accept(value, pattern)) then
      local re = "^" .. pattern:gsub("[%-%.%+%[%]%(%)%$%^%%%?]", "%%%0"):gsub("%*", ".*") .. "$"
      for _, n in ipairs(names) do
        local len = pattern == n and math.huge or #pattern
        if type(n) == "string" and n ~= "" and n:match(re) and len > best_len then
          best, best_pattern, best_len = value, pattern, len
        end
      end
    end
  end
  return best, best_pattern
end

-- `x` as a number within lo..hi. Not a number: `default` (nil without one).
function M.clamp(x, lo, hi, default)
  x = tonumber(x) or default
  if x == nil then return nil end
  return math.max(lo, math.min(hi, x))
end

-- Whether a window has a tag. Hyprland gives tags as a string or a list. A
-- tag set by a rule ends in "*".
function M.has_tag(window, tag)
  local tags = window and window.tags or {}
  if type(tags) == "string" then tags = { tags } end
  for _, t in ipairs(tags) do
    if t:gsub("%*$", "") == tag then return true end
  end
  return false
end

-- A user directory from user-dirs.dirs (misc/bin/user-dir), e.g. "PICTURES".
-- Unset or not absolute: the English default (~/Pictures). Cached per load.
local user_dirs = {}
function M.user_dir(name)
  if user_dirs[name] then return user_dirs[name] end
  local home = os.getenv("HOME")
  local p = name:match("^%u+$") and io.popen(M.shq(home .. "/.local/bin/user-dir") .. " " .. name .. " 2>/dev/null")
  local dir = p and p:read("l")
  if p then p:close() end
  dir = (dir and dir:match("^/")) and dir or (home .. "/" .. name:sub(1, 1) .. name:sub(2):lower())
  user_dirs[name] = dir
  return dir
end

-- A message at the top of the screen (Hyprland's own notifications).
function M.notify(text, timeout_ms)
  pcall(function()
    hl.notification.create({ text = text, timeout = timeout_ms or 10000 })
  end)
end

return M
