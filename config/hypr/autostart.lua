-- Autostart.
--
-- Daemons that ship their own systemd user units are enabled by
-- bin/install-services.sh and started by uwsm with graphical-session.target:
--   quickshell (bar and panels), hypridle, hyprpolkitagent, mako, cliphist
-- Only things without a unit are started here.

local u = require("hypr.lib")
local theme = require("hypr.theme")

hl.on("hyprland.start", function()
  hl.exec_cmd(u.launch("swayosd-server --style " .. theme.dir .. "/swayosd.css")) -- volume/brightness OSD
  hl.exec_cmd(u.launch("wallpaper"))      -- swaybg (misc/bin/wallpaper)
end)
