-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
return {
  title = "Tunnels",
  icon = "󰖂",
  description = "WireGuard and OpenVPN connections from NetworkManager",
  group = "vpn",
  defaults = { refresh_seconds = 10, stale_seconds = 180, notify = true, import_dir = "" },
  groups = {
    { title = "Tunnels", fields = {
      { key = "notify", type = "bool", label = "Notifications" },
      { key = "refresh_seconds", type = "number", label = "Check traffic every", note = "seconds, while a tunnel is up", min = 2, max = 60, step = 1 },
      { key = "stale_seconds", type = "number", label = "No reply after", note = "seconds without data from a keepalive peer", min = 30, max = 600, step = 30 },
      { key = "import_dir", type = "string", label = "Look for config files in", note = "a full path, empty: your Downloads folder" },
    } },
  },
}
