-- Keyboard layout per window instead of global: each window remembers its own
-- layout (us/ua), and new windows start with the first one (us).
--
-- Hyprland has no "layout changed" event, so the layout is saved when focus
-- leaves a window: at that moment the active layout is that window's layout.

-- Hyprland starts a fresh Lua state on every config reload, so the remembered
-- layouts are forgotten then (windows fall back to the first layout).
local state = { layouts = {}, current = nil }

local function main_keyboard()
  for _, device in ipairs(hl.get_devices()) do
    if device.type == "keyboard" and device.main then
      return device
    end
  end
end

hl.on("window.active", function(window)
  local keyboard = main_keyboard()
  if not keyboard or keyboard.active_layout_index == nil then
    return
  end

  if state.current then
    state.layouts[state.current] = keyboard.active_layout_index
  end

  state.current = window and window.address or nil
  if not state.current then
    return
  end

  local wanted = state.layouts[state.current] or 0
  if wanted ~= keyboard.active_layout_index then
    hl.exec_cmd("hyprctl switchxkblayout all " .. wanted)
  end
end)

hl.on("window.destroy", function(window)
  if window and window.address then
    state.layouts[window.address] = nil
    if state.current == window.address then
      state.current = nil
    end
  end
end)
