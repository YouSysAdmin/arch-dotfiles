-- Hyprland config.
--
-- Layout: one module per concern in ~/.config/hypr/*.lua.
-- Wiki: https://wiki.hypr.land/configuring/
-- Lua API stubs for editor completion: /usr/share/hypr/stubs/hl.meta.lua

-- require("hypr.foo") loads ~/.config/hypr/foo.lua
package.path = os.getenv("HOME") .. "/.config/?.lua;" .. package.path

-- Lua state survives config reloads, so drop our cached modules. Otherwise
-- require() would keep returning the old versions of the files.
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
pcall(require, "hypr.local")
