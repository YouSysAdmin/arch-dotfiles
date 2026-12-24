-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
-- `presets` (minutes, six at most) has no field: ["plugin:timer"] = { presets = { 5, 15 } }
-- in settings-local.lua.
return {
  title = "Timer",
  icon = "󰔛",
  description = "Countdown and stopwatch",
  defaults = {
    presets = { 1, 5, 10, 25 },
    sound = "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga",
  },
  groups = {
    { title = "Countdown", fields = {
      { key = "sound", type = "string", label = "Sound", note = "a sound file played when a countdown ends. Empty: silent" },
    } },
  },
}
