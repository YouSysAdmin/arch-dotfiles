-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
return {
  title = "Privacy",
  icon = "󰒃",
  description = "Shows when an app uses the microphone, the camera or the screen",
  defaults = {
    ignore = "",
  },
  groups = {
    { title = "Privacy", fields = {
      { key = "ignore", type = "text", label = "Ignore", note = "apps not to show, one per line, as the panel names them. * matches anything" },
    } },
  },
}
