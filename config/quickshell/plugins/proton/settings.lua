-- What the settings panel shows for this plugin (docs/content/en/development/plugins.md).
return {
  title = "Proton VPN",
  icon = "󰒃",
  description = "Quick connect, kill switch, NetShield, servers by country",
  group = "vpn",
  defaults = { connect_on_startup = "off", show_country = true, notifications = true },
  groups = {
    { title = "Connection", fields = {
      { key = "connect_on_startup", type = "choice", label = "Connect at login", options = {
        { value = "off", label = "Off" }, { value = "fastest", label = "Fastest" }, { value = "last", label = "Last used" } } },
      { key = "notifications", type = "bool", label = "Notifications" },
    } },
    { title = "In the bar", fields = {
      { key = "show_country", type = "bool", label = "Country", note = "its code next to the shield while connected" },
    } },
  },
}
