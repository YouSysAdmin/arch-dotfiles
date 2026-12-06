---
title: "Groups"
description: "One bar icon for several plugins, with tabs to switch between their panels."
weight: 40
---

Give plugins the same `group` and the bar shows one icon for them, with tabs at the top of their
panels to switch between them:

```lua
plugins = {
  { path = "tailscale", group = "vpn" },
  { path = "proton", group = "vpn" },
  { path = "tunnels", group = "vpn" },
},
```

The icon (the first plugin's) is bright while any of them is on, yellow when one connects or
warns, red on an error, with a small number when more than one is on. A click opens the panel used
last.

A plugin with nothing to show (not installed, no tunnels) leaves the group, and with only one left
its own icon shows, with its usual clicks.
