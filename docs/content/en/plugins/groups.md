---
title: "Groups"
description: "One bar icon for several plugins, with tabs to switch between their panels."
weight: 40
---

Tailscale, Proton VPN and Tunnels share one bar icon when more than one of them is on, with tabs at
the top of their panels to switch between them.

To give one an icon of its own, take it out of the group in settings-local.lua:

```lua
return {
  plugin_groups = { tunnels = "" },
}
```

The icon is that of the first plugin that's on, or of the first one while all are off. They follow the order of the bar, which Settings → Bar
changes, and those shown through "plugins (others)" go by name.

The icon is bright while any of them is on, yellow when one connects or
warns, red on an error, with a small number when more than one is on. A click opens the panel used
last.

A plugin with nothing to show (not installed, no tunnels) leaves the group, and with only one left
its own icon shows, with its usual clicks.
