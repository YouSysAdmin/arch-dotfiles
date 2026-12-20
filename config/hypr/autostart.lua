-- Autostart.
--
-- Daemons that ship their own systemd user units are enabled by
-- bin/install-services.sh and started by uwsm with graphical-session.target:
--   quickshell (bar and panels), swayosd (volume/brightness OSD, own unit in
--   systemd/user), hypridle, hyprpolkitagent, mako, cliphist
-- Only things without a unit are started here.

local u = require("hypr.lib")

hl.on("hyprland.start", function()
  hl.exec_cmd(u.launch("wallpaper"))      -- swaybg (misc/bin/wallpaper)
  hl.exec_cmd("desk login")               -- the desk open last (misc/bin/desk, desks.restore)
end)
