-- Hardware profiles: per-machine tweaks, picked by DMI product name the same way
-- as bin/lib.sh picks packages/<profile>.txt and system/<profile>/.
--
-- A profile is config/hypr/hardware/<profile>.lua. It can call hl.* directly
-- (extra keybindings, rules) and returns { settings = { ... } }: overrides for
-- hypr/settings.lua on that model.
--
-- Machines without a profile get the generic defaults.

local profiles = {
  { match = "G614J", name = "laptop-asus-hybrid" }, -- ASUS ROG Strix G16 (2023)
}

local function product_name()
  local f = io.open("/sys/class/dmi/id/product_name", "r")
  if not f then
    return ""
  end
  local name = f:read("*l") or ""
  f:close()
  return name
end

local product = product_name()
for _, profile in ipairs(profiles) do
  if product:find(profile.match, 1, true) then
    return require("hypr.hardware." .. profile.name)
  end
end

return {}
