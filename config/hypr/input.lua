-- Keyboard, touchpad, gestures. Values come from hypr/settings.lua.
-- https://wiki.hypr.land/configuring/core/config-options/#input

local settings = require("hypr.settings")
local kb, tp = settings.keyboard, settings.touchpad

hl.config({
  input = {
    kb_layout = kb.layouts,
    kb_variant = kb.variants,
    kb_model = "",
    kb_options = kb.options,
    kb_rules = "",

    repeat_rate = kb.repeat_rate,
    repeat_delay = kb.repeat_delay,
    numlock_by_default = kb.numlock,

    follow_mouse = 1,
    sensitivity = tp.sensitivity,

    touchpad = {
      natural_scroll = tp.natural_scroll,
      clickfinger_behavior = tp.clickfinger,
      scroll_factor = tp.scroll_factor,
      disable_while_typing = tp.disable_while_typing,
    },
  },

  misc = {
    key_press_enables_dpms = true,
    mouse_move_enables_dpms = true,
  },
})

-- Ghostty scrolls too fast on the touchpad, kitty too slow.
hl.window_rule({ match = { class = "com.mitchellh.ghostty" }, scroll_touchpad = 0.2 })
hl.window_rule({ match = { class = "kitty" }, scroll_touchpad = 1.5 })

-- Touchpad gestures.
-- 3 fingers left/right: neighbouring workspace.
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
-- 4 fingers: take the active window along to the neighbouring workspace.
hl.gesture({ fingers = 4, direction = "left", action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r-1" })) end })
hl.gesture({ fingers = 4, direction = "right", action = function() hl.dispatch(hl.dsp.window.move({ workspace = "r+1" })) end })
hl.gesture({ fingers = 4, direction = "down", action = "fullscreen" })
