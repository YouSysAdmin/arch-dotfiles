---
title: "Proton VPN"
description: "Quick connect, the kill switch, NetShield and servers by country, from the bar."
weight: 20
---

```sh
sudo pacman -S proton-vpn-cli
```

```lua
return {
  shell = {
    plugins = {
      { path = "proton", settings = {
        connect_on_startup = "off", -- or "fastest", "last": once per login session
        show_country = true,        -- country code next to the shield while connected
        notifications = true,
      } },
    },
  },
}
```

Sign in from the panel: it opens `protonvpn signin` in a terminal, so passwords and 2FA never pass
through the shell.

## In the bar

A shield. Left click opens the panel, right click connects to the fastest server or disconnects,
middle click refreshes.

## The panel

- **Quick connect** at the top.
- **Protection:** the kill switch (off, while connected, or always) and NetShield. The firewall
  has a [kill switch](/security/firewall/#kill-switch) for every VPN, Proton too: pick one.
- **More:** protocol, port forwarding, VPN Accelerator, Moderate NAT and IPv6.
- **Countries → cities → servers**, with their load.

![Proton VPN panel](/screenshots/proton.webp)

## From scripts

```sh
qs ipc call proton toggle | toggleConnection | connectFastest | connectCountry CH | disconnect | status
```
