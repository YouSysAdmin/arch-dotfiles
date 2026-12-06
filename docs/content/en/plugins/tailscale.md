---
title: "Tailscale"
description: "Status in the bar, a panel with login, profiles, exit nodes and the tailnet's machines."
weight: 10
---

```sh
sudo pacman -S tailscale && ~/.dotfiles/install
```

```lua
return {
  shell = { plugins = { { path = "tailscale" } } },
}
```

The install makes you Tailscale's operator, so the panel works without sudo (revoke with
`sudo tailscale set --operator=`).

In the bar: left click opens the panel, right click turns Tailscale on or off, middle click
refreshes. The panel has login, profiles, the exit node and the tailnet's machines: searchable,
click copies the IPv4, right click the DNS name.

![Tailscale panel](/screenshots/tailscale.webp)
