---
title: "Network and Bluetooth"
description: "Wi-Fi, hidden networks, Bluetooth pairing and headset modes."
weight: 30
---

The network panel (SUPER+Ctrl+N, or the network icon) has Wi-Fi on the left and VPN, the public
IP and [DNS over HTTPS](/security/dns-over-https/) on the right.

![Network panel](/screenshots/network.webp)

## Wi-Fi

Click a network to connect, or the connected one to disconnect. A new secured network asks for its
password. A wrong one is caught within seconds and the field opens again (also when a saved
password stopped working), and a new network that didn't connect isn't kept. Click a network while
it's connecting to cancel.

**Hidden network…** takes a name and a password (empty for an open one).

Enterprise networks (802.1X) and every other setting are in **Network settings** (nmtui).

## VPN

WireGuard and OpenVPN connections, Tailscale and Proton VPN have their own bar widgets, enabled as
[plugins](/plugins/).

## Bluetooth

The Bluetooth panel (SUPER+Ctrl+B) lists devices with their battery. Click one to pair, connect or
disconnect. A device that's trusted but not paired shows "Not paired: click to pair": without
pairing, a headset plays music but refuses calls and can't reconnect.

### Headphones

Under a connected headset, **Music** (A2DP, full quality) or **Calls** (HSP/HFP: the microphone
works, the sound is call quality), and the codec for that mode, best first (e.g. LDAC, AAC, SBC,
SBC-XQ. For calls LC3-SWB, mSBC, CVSD). Apps that open the headset's microphone switch it to Calls
on their own (WirePlumber), and the panel follows.
