-- Monitors. List them with `hyprctl monitors all`.
-- https://wiki.hypr.land/configuring/core/monitors/
--
-- Generic: every monitor gets its preferred mode. Scale and the laptop panel's
-- refresh rate come from hypr/settings.lua. The display panel (Quickshell)
-- changes them per output through set_refresh() and set_scale() below.
--
-- With more than one monitor connected, the arrangement (extend with each other
-- monitor left/right/above/below the main one, mirror, or only one side on) is
-- remembered per set of monitors, by model rather than port, and applied again
-- whenever that set is connected (set_layout() below, from the display panel).
-- For a fixed layout on one machine, add hl.monitor() calls to ~/.config/hypr/local.lua.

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

-- Color profile for a monitor: the most specific `icc` pattern matching its
-- output name or its description ("BOE NE160WUM-NX2"), if the file is there.
local config_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr"
local function icc_for(monitor)
  if not settings.color_profiles or type(settings.icc) ~= "table" then return nil end
  local names = { monitor.name or "", ((monitor.description or ""):gsub("%s+$", "")) }
  local best, best_len = nil, -1
  for pattern, path in pairs(settings.icc) do
    local re = "^" .. pattern:gsub("[%-%.%+%[%]%(%)%$%^%%%?]", "%%%0"):gsub("%*", ".*") .. "$"
    for _, name in ipairs(names) do
      local len = pattern == name and math.huge or #pattern
      if name ~= "" and type(path) == "string" and name:match(re) and len > best_len then
        best, best_len = path, len
      end
    end
  end
  if not best then return nil end
  if best:sub(1, 2) == "~/" then
    best = os.getenv("HOME") .. best:sub(2)
  elseif best:sub(1, 1) ~= "/" then
    best = config_dir .. "/" .. best
  end
  local f = io.open(best, "r")
  if not f then return nil end
  f:close()
  return best
end

-- Colors, HDR and VRR, per monitor model, chosen in the display panel
-- (set_color, set_hdr, set_vrr below) and kept in ~/.local/state/hypr-monitors/display.lua:
--   { ["LG Electronics LG ULTRAFINE ..."] = { wide = true, hdr = false, sdr_luminance = 200, sdrsaturation = 1, vrr = 2 } }
-- wide: colors from the monitor's EDID (Hyprland's cm = "edid") instead of
-- assuming sRGB, offered for monitors whose EDID gamut is clearly wider than
-- sRGB; without it, sRGB content is oversaturated on them. A color profile
-- (icc) takes precedence over both. hdr: only for monitors that report HDR
-- support, and it drops the color profile (Hyprland's `icc` overrides `cm`).
local choices_file = scale_dir .. "/display.lua"
local hdr_modes = { hdr = true, hdredid = true }
-- VRR as Hyprland counts it: 0 off, 1 always, 2 fullscreen only.
local vrr_modes = { [0] = true, [1] = true, [2] = true }
local wide_ratio = 1.15  -- EDID gamut area / sRGB's, from which "wide" is offered

local function read_choices()
  local ok, t = pcall(dofile, choices_file)
  return ok and type(t) == "table" and t or {}
end

local function model_of(monitor)
  local desc = (monitor.description or ""):gsub("%s+$", "")
  return desc ~= "" and desc or monitor.name
end

local function hdr_capable(monitor)
  return type(monitor.hardware_details) == "table" and monitor.hardware_details.hdr == true
end

local function clamp(x, lo, hi, default)
  x = tonumber(x)
  if not x then return default end
  return math.max(lo, math.min(hi, x))
end

-- The monitor's gamut (red, green, blue primaries from its EDID) as a share
-- of sRGB's area in CIE xy: 1 is sRGB, about 1.36 DCI-P3. nil when unknown.
local gamut_cache = {}
local function gamut_of(name)
  if gamut_cache[name] ~= nil then return gamut_cache[name] or nil end
  local edid
  for card = 0, 9 do
    local f = io.open(string.format("/sys/class/drm/card%d-%s/edid", card, name), "rb")
    if f then
      edid = f:read(128)
      f:close()
      break
    end
  end
  local ratio = false
  if edid and #edid >= 35 then
    local lo1, lo2 = edid:byte(26), edid:byte(27)
    local function c(high, low) return (edid:byte(high) * 4 + low) / 1024 end
    local rx, ry = c(28, (lo1 >> 6) & 3), c(29, (lo1 >> 4) & 3)
    local gx, gy = c(30, (lo1 >> 2) & 3), c(31, lo1 & 3)
    local bx, by = c(32, (lo2 >> 6) & 3), c(33, (lo2 >> 4) & 3)
    local area = math.abs((gx - rx) * (by - ry) - (bx - rx) * (gy - ry)) / 2
    local srgb = math.abs((0.30 - 0.64) * (0.06 - 0.33) - (0.15 - 0.64) * (0.60 - 0.33)) / 2
    -- Sane primaries only: some EDIDs carry zeros or junk here.
    if area > 0.05 and area < 0.3 and rx > gx and gy > by then ratio = area / srgb end
  end
  gamut_cache[name] = ratio
  return ratio or nil
end

local function wide_capable(monitor)
  return (gamut_of(monitor.name) or 0) >= wide_ratio
end

-- Rule fields from the monitor's choices: HDR, else EDID colors, else sRGB
-- said explicitly once anything was chosen (Hyprland would keep an earlier
-- rule's fields otherwise). Nothing chosen and nothing by default: nil.
local function color_for(monitor)
  local saved = read_choices()[model_of(monitor)]
  saved = type(saved) == "table" and saved or nil
  if saved and saved.hdr == true and hdr_capable(monitor) then
    return {
      icc = false,
      cm = hdr_modes[settings.hdr_mode] and settings.hdr_mode or "hdredid",
      bitdepth = 10,
      -- How bright white is in ordinary (SDR) content, in nits: Hyprland's 80
      -- looks dim next to the monitor in SDR mode.
      sdr_max_luminance = math.floor(clamp(saved.sdr_luminance, 80, 1000, clamp(settings.sdr_luminance, 80, 1000, 200))),
      sdrsaturation = clamp(saved.sdrsaturation, 0.5, 1.5, clamp(settings.sdr_saturation, 0.5, 1.5, 1)),
    }
  end
  if icc_for(monitor) then
    return saved and hdr_capable(monitor) and { bitdepth = 8 } or nil
  end
  local wide
  if saved and saved.wide ~= nil then wide = saved.wide == true else wide = settings.color == "edid" end
  if wide and wide_capable(monitor) then
    return { cm = "edid", bitdepth = 8 }
  end
  if saved then return { cm = "srgb", bitdepth = 8 } end
  return nil
end

-- VRR for monitors that can do it: the panel's choice, else nil (the global
-- misc.vrr from monitors.vrr in settings applies).
local function vrr_capable(monitor)
  return type(monitor.hardware_details) == "table" and monitor.hardware_details.vrr_capable == true
end
local function vrr_for(monitor)
  local saved = read_choices()[model_of(monitor)]
  if type(saved) ~= "table" or not vrr_modes[saved.vrr] or not vrr_capable(monitor) then return nil end
  return saved.vrr
end
local function vrr_shown(monitor)
  if not vrr_capable(monitor) then return -1 end
  return vrr_for(monitor) or (vrr_modes[settings.vrr] and settings.vrr or 2)
end

-- Save one monitor's choices (`changes` merged into what's kept).
local function save_choices(monitor, changes)
  local all = read_choices()
  local key = model_of(monitor)
  local entry = type(all[key]) == "table" and all[key] or {}
  for k, v in pairs(changes) do entry[k] = v end
  all[key] = entry
  os.execute("mkdir -p '" .. scale_dir .. "'")
  local out = { "-- Written by hypr/monitors.lua (display panel): colors, HDR and VRR per monitor model.", "return {" }
  for k, v in pairs(all) do
    if type(k) == "string" and type(v) == "table" then
      local fields = {}
      if v.wide ~= nil then table.insert(fields, "wide = " .. tostring(v.wide == true)) end
      table.insert(fields, "hdr = " .. tostring(v.hdr == true))
      if v.sdr_luminance then table.insert(fields, string.format("sdr_luminance = %d", math.floor(clamp(v.sdr_luminance, 80, 1000, 200)))) end
      if v.sdrsaturation then table.insert(fields, "sdrsaturation = " .. tostring(clamp(v.sdrsaturation, 0.5, 1.5, 1))) end
      if vrr_modes[v.vrr] then table.insert(fields, "vrr = " .. v.vrr) end
      table.insert(out, string.format("  [%q] = { %s },", k, table.concat(fields, ", ")))
    end
  end
  table.insert(out, "}")
  local f = io.open(choices_file, "w")
  if f then
    f:write(table.concat(out, "\n"), "\n")
    f:close()
  end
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

-- Arrangements: { [set key] = { mode = ..., positions = { [monitor id] = side } } }
-- in ~/.local/state/hypr-monitors/layouts.lua. The current one also goes to
-- $XDG_RUNTIME_DIR/hypr-layout.json for the display panel.
local layouts_file = scale_dir .. "/layouts.lua"
local layout_json = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-layout.json"
local modes = { extend = true, mirror = true, external = true, internal = true }
local sides = { right = "auto-right", left = "auto-left", above = "auto-up", below = "auto-down" }

local function read_layouts()
  local ok, t = pcall(dofile, layouts_file)
  return ok and type(t) == "table" and t or {}
end

local function is_internal(name)
  return name:match("^eDP") or name:match("^LVDS") or name:match("^DSI")
end

-- The connector's state in sysfs: "connected", "disconnected", or nil for
-- outputs that aren't DRM connectors (headless).
local function drm_status(name)
  for card = 0, 9 do
    local f = io.open(string.format("/sys/class/drm/card%d-%s/status", card, name), "r")
    if f then
      local status = f:read("*l")
      f:close()
      return status
    end
  end
end

-- Connected monitors (enabled or not) with a stable id: the model, plus the
-- port when two identical ones are connected. `gone`: the output of a
-- monitor.removed event. That fires both when a monitor is unplugged (it's
-- still listed then) and when one is turned off by a rule (it stays connected):
-- only the first is skipped, by the connector's state.
local function connected(gone)
  local unplugged = gone and drm_status(gone) ~= "connected"
  local list, count = {}, {}
  for _, m in ipairs(hl.get_monitors({ all = true })) do
    if m.name ~= "FALLBACK" and not (unplugged and m.name == gone) then
      local desc = (m.description or ""):gsub("%s+$", "")
      table.insert(list, { monitor = m, name = m.name, desc = desc ~= "" and desc or m.name, internal = is_internal(m.name) ~= nil })
      count[list[#list].desc] = (count[list[#list].desc] or 0) + 1
    end
  end
  for _, e in ipairs(list) do
    e.id = count[e.desc] > 1 and (e.desc .. " @ " .. e.name) or e.desc
  end
  table.sort(list, function(a, b)
    if a.internal ~= b.internal then return a.internal end
    return a.name < b.name
  end)
  return list
end

-- The arrangement for what's connected now, or nil with a single monitor.
-- The main monitor is the built-in panel, else the first by port name.
local function current_layout(list)
  if #list < 2 then return nil end
  local ids = {}
  for _, e in ipairs(list) do table.insert(ids, e.id) end
  table.sort(ids)
  local key = table.concat(ids, " + ")
  local saved = read_layouts()[key] or {}
  local mode = modes[saved.mode] and saved.mode or "extend"
  -- "Laptop only" / "External only" need a built-in panel.
  if not list[1].internal and (mode == "external" or mode == "internal") then mode = "extend" end
  local positions = {}
  for _, e in ipairs(list) do
    local side = type(saved.positions) == "table" and saved.positions[e.id]
    positions[e.id] = sides[side] and side or "right"
  end
  return { key = key, mode = mode, main = list[1], positions = positions, list = list }
end

local function json_str(s)
  return '"' .. tostring(s):gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
end

local function write_layout_json(layout, list)
  local items = {}
  for _, e in ipairs(list) do
    table.insert(items, string.format('{"name":%s,"id":%s,"internal":%s,"enabled":%s,"position":%s,"wide":%s,"icc":%s,"vrr":%d}',
      json_str(e.name), json_str(e.id), tostring(e.internal), tostring(e.monitor.enabled ~= false),
      json_str(layout and layout.positions[e.id] or ""), tostring(wide_capable(e.monitor)), tostring(icc_for(e.monitor) ~= nil),
      vrr_shown(e.monitor)))
  end
  local f = io.open(layout_json, "w")
  if f then
    f:write(string.format('{"key":%s,"mode":%s,"main":%s,"monitors":[%s]}\n',
      json_str(layout and layout.key or ""), json_str(layout and layout.mode or ""),
      json_str(layout and layout.main.name or ""), table.concat(items, ",")))
    f:close()
  end
end

-- The monitor rule for one output: its mode and scale, plus where the
-- arrangement puts it (or that it's off, or a mirror).
local function rule_for(monitor, hz, layout)
  local spec = {
    output = monitor.name,
    mode = hz and string.format("%dx%d@%.3f", monitor.width, monitor.height, hz) or "preferred",
    position = "auto",
    scale = scale_for(monitor.name),
    icc = icc_for(monitor),
    -- Explicit: Hyprland keeps an earlier `disabled` until a rule says otherwise.
    disabled = false,
  }
  for k, v in pairs(color_for(monitor) or {}) do spec[k] = v or nil end
  spec.vrr = vrr_for(monitor)
  if spec.vrr and not spec.bitdepth then spec.bitdepth = 8 end
  if not layout then return spec end
  local main = layout.main.name == monitor.name
  if (layout.mode == "external" and main) or (layout.mode == "internal" and not main) then
    return { output = monitor.name, disabled = true }
  end
  if layout.mode == "mirror" and not main then
    spec.mirror = layout.main.name
  elseif layout.mode == "extend" then
    for _, e in ipairs(layout.list) do
      if e.name == monitor.name then
        spec.position = main and "0x0" or sides[layout.positions[e.id]]
      end
    end
  end
  return spec
end

local function apply(monitor, hz)
  hl.monitor(rule_for(monitor, hz, current_layout(connected())))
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

-- Rules for every connected monitor. With one monitor, only those that need
-- something beyond the catch-all rule above (but always one that's off, so
-- unplugging the external screen turns a disabled built-in panel back on).
local function arrange(gone)
  local list = connected(gone)
  local layout = current_layout(list)
  for _, e in ipairs(list) do
    local hz = wanted_hz(e.monitor)
    if layout or hz or scale_for(e.name) ~= scale_for("") or icc_for(e.monitor) or color_for(e.monitor) or vrr_for(e.monitor) or e.monitor.enabled == false then
      hl.monitor(rule_for(e.monitor, hz, layout))
    end
  end
  write_layout_json(layout, list)
end

arrange()
hl.on("monitor.added", function() arrange() end)
hl.on("monitor.removed", function(monitor) arrange(monitor and monitor.name) end)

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
--   hyprctl dispatch 'function() set_hdr("DP-1", true, 220, 1) end'  (SDR white in nits, saturation: nil keeps them)
--   hyprctl dispatch 'function() set_color("DP-1", true) end'        (colors from EDID; false: sRGB)
--   hyprctl dispatch 'function() set_vrr("eDP-1", 2) end'           (0 off, 1 always, 2 fullscreen)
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

-- Used by the display panel: the arrangement for the monitors connected now.
--   hyprctl dispatch 'function() set_layout("extend", { ["DELL U2723QE"] = "left" }) end'
function _G.set_layout(mode, positions)
  local list = connected()
  local layout = current_layout(list)
  if not layout or not modes[mode] then return end
  local all = read_layouts()
  local saved = { mode = mode, positions = {} }
  for _, e in ipairs(list) do
    local side = type(positions) == "table" and positions[e.id] or layout.positions[e.id]
    if sides[side] then saved.positions[e.id] = side end
  end
  all[layout.key] = saved
  os.execute("mkdir -p '" .. scale_dir .. "'")
  local out = { "-- Written by hypr/monitors.lua (display panel): arrangement per set of monitors.", "return {" }
  for key, l in pairs(all) do
    if type(key) == "string" and type(l) == "table" and modes[l.mode] then
      local pos = {}
      for id, side in pairs(type(l.positions) == "table" and l.positions or {}) do
        if type(id) == "string" and sides[side] then table.insert(pos, string.format("[%q] = %q", id, side)) end
      end
      table.insert(out, string.format("  [%q] = { mode = %q, positions = { %s } },", key, l.mode, table.concat(pos, ", ")))
    end
  end
  table.insert(out, "}")
  local f = io.open(layouts_file, "w")
  if f then
    f:write(table.concat(out, "\n"), "\n")
    f:close()
  end
  arrange()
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

-- HDR on or off for the monitor on `output`, remembered for its model. SDR
-- white (nits) and saturation: how ordinary (SDR) content looks while HDR is
-- on (nil keeps them).
function _G.set_hdr(output, on, luminance, saturation)
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == output and hdr_capable(monitor) then
      local changes = { hdr = on == true }
      if luminance then changes.sdr_luminance = math.floor(clamp(luminance, 80, 1000, 200)) end
      if saturation then changes.sdrsaturation = clamp(saturation, 0.5, 1.5, 1) end
      save_choices(monitor, changes)
      apply(monitor, wanted_hz(monitor))
    end
  end
end

-- Colors from the monitor's EDID (true) or sRGB (false), remembered for its model.
function _G.set_color(output, wide)
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == output and wide_capable(monitor) then
      save_choices(monitor, { wide = wide == true })
      apply(monitor, wanted_hz(monitor))
    end
  end
end

-- VRR for the monitor on `output` (0 off, 1 always, 2 fullscreen only),
-- remembered for its model. The panel reads it back from hypr-layout.json.
function _G.set_vrr(output, mode)
  if not vrr_modes[mode] then return end
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == output and vrr_capable(monitor) then
      save_choices(monitor, { vrr = mode })
      -- Hyprland applies a rule's vrr only along with a change it notices
      -- (mode, bit depth, ...): nudge the bit depth, then the real rule, with
      -- its bit depth said explicitly (it sticks too).
      local spec = rule_for(monitor, wanted_hz(monitor), current_layout(connected()))
      if not spec.disabled then
        local depth = spec.bitdepth or 8
        spec.bitdepth = depth == 10 and 8 or 10
        hl.monitor(spec)
        -- Separately: two rules at once count as one.
        hl.timer(function()
          spec.bitdepth = depth
          hl.monitor(spec)
        end, { timeout = 100, type = "oneshot" })
      end
      write_layout_json(current_layout(connected()), connected())
    end
  end
end
