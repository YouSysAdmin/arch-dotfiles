---
title: "Plugins"
description: "Optional bar widgets with their own panels: Tailscale, Proton VPN, WireGuard and OpenVPN tunnels, privacy."
weight: 50
icon: zap
---

Optional bar widgets, each with its own panel. On by default are only the
[calendar](/desktop/calendar-and-notes/), [notes](/desktop/calendar-and-notes/#quick-notes), the
[timer](/desktop/calendar-and-notes/#timer), [capture](/desktop/notifications/#capture-panel),
[media](/desktop/media/), [privacy](/plugins/privacy/), the ASUS panel and snapshots (the last two only show where the machine has
asusctl or snapper). Turn the others on in Settings → Plugins, where each also gets a page with its
settings. Or in `settings-local.lua`, which wins over the panel:

```lua
return {
  plugins = { tailscale = true, proton = true },
  ["plugin:proton"] = { show_country = false },
}
```

A plugin in another folder is listed by its path: `shell = { plugins = { { path = "~/src/my-plugin" } } }`.

- [Tailscale](/plugins/tailscale/): status, login, exit nodes and the tailnet's machines.
- [Proton VPN](/plugins/proton/): quick connect, kill switch, NetShield, servers by country.
- [Tunnels](/plugins/tunnels/): WireGuard and OpenVPN connections from NetworkManager.
- [Privacy](/plugins/privacy/): shows when an app uses the microphone, camera or screen.
- [Groups](/plugins/groups/): one icon for several of them.

A plugin of your own is a folder in `~/.config/quickshell/plugins/` next to the repo's
(`settings-backup` keeps it). How to write one: [Development → Writing plugins](/development/plugins/).
