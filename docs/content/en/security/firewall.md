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

## Kill switch

Settings → Firewall → Kill switch → **Enable** (`killswitch`, off by default), or **Toggle
Killswitch** in the launcher, stops everything that would leave outside a tunnel: when the VPN
drops, before it's up, and from boot on. Containers and VMs are stopped too. It works with the
firewall itself off.

```lua
return {
  firewall = {
    killswitch = true,
    killswitch_lan = true, -- printers, a NAS, the router
  },
}
```

It works with WireGuard and OpenVPN profiles saved in NetworkManager, WireGuard configs in
`/etc/wireguard`, and Tailscale with an exit node. A VPN has to route everything: with one that
only reaches some networks, the rest of the internet stays blocked. The servers in those profiles
are let through by themselves, also when you add one later.

The network icon in the bar gets a burning wall next to it, red while there is no VPN and nothing gets out.

- **DNS** never goes to the local network, even when that is allowed. Use a VPN profile that sets
  its own DNS server, or [DNS over HTTPS](/security/dns-over-https/).
- **Servers given by name** can't be looked up without the VPN, so their addresses are kept in a
  marked block in `/etc/hosts` while the kill switch is on. If a server has moved and the VPN no
  longer connects, turn the kill switch off, connect, and turn it on again.
- **Wi-Fi login pages** (hotels, airports) don't open. Turn it off to log in.
- **Proton VPN** connects with it on: the servers in its cached list are let through, on its VPN
  ports. Sign in first, since its account service stays blocked until it's connected. If it won't
  connect after a long break, turn the kill switch off once so it can renew its certificate. It also
  has a kill switch of its own in its [panel](/plugins/proton/): pick one.
- **Tailscale:** its own traffic is let through. Without an exit node the internet stays blocked.

It guards against leaks by accident. A program running as you can turn it off, as you can.

## What's going on

```sh
dotfiles firewall
```

shows the settings in force, the rules and the last blocked connections, the kill switch's too.
