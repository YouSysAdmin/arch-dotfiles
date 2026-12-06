---
title: "Firewall"
description: "Incoming connections nobody asked for are dropped. Open services on every network or only on some."
weight: 20
---

Settings → Firewall, or `firewall` in settings.lua. On by default.

Incoming connections nobody asked for are dropped. Replies to your own connections always get
through, so browsing, updates, VPNs and calls work as before. Changes apply as you make them,
without a password, and stay after a reboot.

![Settings → Firewall](/screenshots/firewall.webp)

## Opening services and ports

- **Open everywhere:** services or ports reachable on every network.
- **Open on some networks:** only on the networks you name, by their NetworkManager name, one per
  line: `Home Wi-Fi: localsend 22/tcp`.

A service is one of `ssh`, `localsend`, `kdeconnect`, `syncthing`, `mdns`, `tailscale`, `web`. A
port is `8080` (TCP and UDP), `8080/tcp` or a range like `1714-1764/udp`.

```lua
return {
  firewall = {
    open = "ssh",
    networks = "Home Wi-Fi: localsend kdeconnect\nOffice: 8080/tcp",
  },
}
```

## Trusted interfaces

Tailscale (`tailscale0`), Docker (`docker0`, `br-*`) and VM bridges (`virbr*`) are trusted: all
traffic on them gets in. A trailing `*` matches any suffix.

{{< callout type="info" title="Docker's published ports" >}}
Ports Docker publishes (`-p 8080:80`) bypass the firewall: Docker's own rules handle those.
{{< /callout >}}

## Ping and logging

**Answer ping** and **Log blocked connections** are on by default. Logging is rate limited and
leaves out broadcast and multicast chatter.

## What's going on

```sh
dotfiles firewall
```

shows the settings in force, the rules and the last blocked connections.
