-- ASUS ROG Strix G16 (G614JU): Intel iGPU + NVIDIA RTX 4050, 16" 1920x1200 panel.
-- Loaded by hypr/hardware.lua.

local u = require("hypr.lib")

-- The fan key (Fn+F5) cycles asusctl's performance profile.
u.bind("XF86Launch4", "Next power profile (asusctl)",
  "asusctl profile next && notify-send -t 1500 \"Power profile: $(asusctl profile get | grep -i active | cut -d: -f2 | xargs)\"")

return {
  -- Overrides for hypr/settings.lua on this model.
  settings = {
    monitors = {
      -- Hyprland's automatic scale picks 1.5 for this panel, too big for 16".
      scale = { ["eDP-*"] = 1 },
      -- The 1200p panel's factory color profile from ASUS (G614JV_8086_E5090B33.icm
      -- in ASUS's ICM package for the G614JV, same panel as the G614JU). By
      -- model, since other G614J* models have a different panel.
      icc = { ["BOE NE160WUM-NX2"] = "hardware/icc/BOE-NE160WUM-NX2.icm" },
    },
  },
}
