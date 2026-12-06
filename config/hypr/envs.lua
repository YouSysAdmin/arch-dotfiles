-- Environment.
--
-- Session-wide variables (Wayland toolkit hints, GPU selection, ...) live in
-- ~/.config/uwsm/env and env-hyprland: uwsm exports them to both systemd and
-- D-Bus, so they reach every app, not only the ones started by Hyprland.
-- Only Hyprland-specific bits go here.

-- Helper scripts in ~/.local/bin for keybindings. uwsm/env adds it to PATH too,
-- but exec_cmd from keybindings only sees what is set through hl.env.
local bin = os.getenv("HOME") .. "/.local/bin"
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
if not (":" .. path .. ":"):find(":" .. bin .. ":", 1, true) then
  path = bin .. ":" .. path
end
hl.env("PATH", path)

hl.config({
  xwayland = {
    -- Don't scale XWayland apps (they look blurry at scale > 1).
    force_zero_scaling = true,
  },

  ecosystem = {
    no_update_news = true,
    no_donation_nag = true,
  },
})
