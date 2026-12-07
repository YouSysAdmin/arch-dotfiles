-- Hyprland config.
--
-- Layout: one module per concern in ~/.config/hypr/*.lua.
-- Wiki: https://wiki.hypr.land/configuring/
-- Lua API stubs for editor completion: /usr/share/hypr/stubs/hl.meta.lua

-- require("hypr.foo") loads ~/.config/hypr/foo.lua
package.path = os.getenv("HOME") .. "/.config/?.lua;" .. package.path

-- Each reload starts a fresh Lua state (checked on 0.57), so this is only a
-- guard: should a later Hyprland keep the state, require() would otherwise
-- return the old versions of the files.
for name in pairs(package.loaded) do
  if name:match("^hypr%.") then
    package.loaded[name] = nil
  end
end

require("hypr.envs")
require("hypr.hardware") -- per-machine profile (hypr/hardware/*.lua)
require("hypr.monitors")
require("hypr.input")
if require("hypr.settings").keyboard.layout_per_window then
  require("hypr.layout-per-window")
end
require("hypr.looknfeel")
require("hypr.windows")
require("hypr.bindings")
require("hypr.autostart")

-- Per-machine overrides, not tracked in git.
local lib = require("hypr.lib")
local _, local_err = lib.require_optional("hypr.local")
if local_err then lib.notify("local.lua has an error: " .. local_err) end
