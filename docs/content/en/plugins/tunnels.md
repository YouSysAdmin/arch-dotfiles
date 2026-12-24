---
title: "Tunnels"
description: "WireGuard and OpenVPN connections from NetworkManager, imported from a file in Downloads."
weight: 30
---

WireGuard needs nothing installed. OpenVPN needs:

```sh
sudo pacman -S networkmanager-openvpn
```

```lua
return {
  shell = {
    plugins = {
      { path = "tunnels", settings = {
        refresh_seconds = 10, -- while a tunnel is up, 2 with the panel open
        stale_seconds = 180,  -- nothing received this long on a keepalive tunnel: "no reply"
        notify = true,
        import_dir = "",      -- default: your Downloads folder
      } },
    },
  },
}
```

## In the bar

The icon shows only when there are tunnels or a config file waiting in Downloads (otherwise
`qs ipc call tunnels toggle` opens the panel). It's dim while they're down and yellow when an up
WireGuard tunnel gets nothing back from its peer. Left click opens the panel, right click brings
all down or the last one up, middle click refreshes.

## The panel

Click a tunnel to bring it up or down. Under it are its address, server and traffic, Copy address,
Autoconnect and Remove.

- **Import:** put a WireGuard `.conf` or an OpenVPN `.ovpn` file in Downloads and it shows up under
  Import. The tunnel is named after the file (a WireGuard one at most 15 characters).
- **Passwords:** an OpenVPN connection that asks for a password gets an "Enter the password" link,
  which asks in a terminal.
- **Failures:** when an OpenVPN connection fails, the panel says why, from its log: wrong username
  or password, a rejected certificate, the server unreachable, ...
- **Certificates** that expire within 30 days show on the tunnel's row.

Tunnels started with `wg-quick` are listed but not switched, and Proton VPN's own connections are
left to its plugin.

From scripts: `qs ipc call tunnels toggle | toggleAll`.
