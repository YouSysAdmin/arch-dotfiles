---
title: "DNS over HTTPS"
description: "One switch encrypts every DNS lookup, with a choice of providers."
weight: 30
---

In the network panel's right column. One switch encrypts every DNS lookup (dnscrypt-proxy on
127.0.0.1).

- **Providers:** Cloudflare, Quad9 (blocks malware), Google, AdGuard (blocks ads), Mullvad, or
  your own `https://` address (NextDNS and the like).
- **No password** to switch, except for your own address.
- **Test a lookup** shows how long a lookup takes.
- **Captive portals:** on a Wi-Fi with a login page it pauses by itself until you're online, then
  comes back.

## Tailscale

Tailscale names keep working. If your tailnet overrides DNS servers (its admin console), Tailscale
uses those while it's up and the column tells you.
