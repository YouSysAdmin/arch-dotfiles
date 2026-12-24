-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
return {
  title = "Tailscale",
  icon = "󰛳",
  description = "Status, login, exit nodes and the tailnet's machines",
  group = "vpn",
  defaults = { refresh_seconds = 30 },
  groups = {
    { title = "Status", fields = {
      { key = "refresh_seconds", type = "number", label = "Check every", note = "seconds", min = 5, max = 120, step = 5 },
    } },
  },
}
