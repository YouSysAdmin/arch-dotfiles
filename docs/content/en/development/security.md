---
title: "Security internals"
description: "Fingerprint and FIDO2, passwordless sudo, DNS over HTTPS and the firewall, from the inside."
weight: 90
---

## Fingerprint and FIDO2

`dotfiles fingerprint` and `dotfiles fido2` put one `auth sufficient` line first
in `/etc/pam.d/sudo` and `/etc/pam.d/polkit-1`, under a
`# dotfiles <feature>` marker line that `off` looks for. polkit's file normally lives only in
`/usr/lib/pam.d`: a copy goes to `/etc/pam.d` and is removed when it's back to that copy. The
login PAM stack isn't touched. hyprlock does fingerprints itself over fprintd's D-Bus
(`auth { fingerprint:enabled }`), set from `lock.fingerprint` and whether
`/usr/bin/fprintd-verify` exists when theme.lua generates `hyprlock.conf`. A FIDO2 key for the
lock screen goes into `/etc/pam.d/hyprlock` (asked for). theme.lua sees its marker and sets
`ignore_empty_input = false`, so Enter on the empty field starts PAM and pam_u2f waits for the
touch. `dotfiles disk-fido2` is `systemd-cryptenroll --fido2-device=auto
--fido2-with-client-pin=yes|no` plus `rd.luks.options=fido2-device=auto,token-timeout=1s` on the
default entry only (sd-encrypt adds libfido2 to the initramfs when it's installed). The short
`token-timeout` makes a boot without the key go straight to the password. FIDO2 keys are listed
in `/etc/fido2/fido2` (root's: in the home, any program running as the user could add a key and
get sudo).

## Passwordless sudo

The settings panel's "System" section shows the machine's state, not settings.lua values.
"Passwordless sudo" reads it with `sudo -k -n true` (`-k`: a cached password doesn't count) and
switches it with `/usr/local/bin/sudo-nopasswd on|off` (`system/base`): on through `pkexec`, which
asks for the password (the panel hides meanwhile so the polkit agent gets the keyboard), off through
`sudo -n`. The script edits only the caller's own `/etc/sudoers.d/10-<user>` rule from the installer,
switching `ALL` and `NOPASSWD: ALL`, refuses a file with other rules in it, and checks the new file
with `visudo` before moving it in place.

## DNS over HTTPS

The network panel's DNS column (`DnsColumn.qml`, state in `Dns.qml`) drives
`/usr/local/bin/doh` (`system/base`). `doh on <preset>|custom <url>` writes
`/etc/dnscrypt-proxy/doh.toml` (the provider's servers as fixed `sdns://` stamps with their IPs,
so no resolver lists and no bootstrap for presets; a custom URL's host is looked up through
9.9.9.9/1.1.1.1), restarts `dnscrypt-proxy.service` (the drop-in in
`etc/systemd/system/dnscrypt-proxy.service.d/doh.conf` points it at that file) on 127.0.0.1:53 and
[::1]:53, then `NetworkManager/conf.d/90-doh.conf` (global DNS = those addresses) and
`nmcli general reload conf` (one flag only: it rereads conf.d and rewrites resolv.conf). With Tailscale owning resolv.conf, its
`/etc/resolv.pre-tailscale-backup.conf` is rewritten too, since MagicDNS forwards other names to
it. If the tailnet sets "Override DNS servers" in the admin console, tailscaled sends lookups to
those itself and dnscrypt-proxy only serves while Tailscale is down: `Dns.qml` reads
`tailscale dns status --json` (`TailscaleDNS` and `Resolvers`, only while `BackendState` is
Running: the DNS setting stays on after `tailscale down`) and the column says so. Tailscale going
down restores an old resolv.conf (the network's servers), so `doh on` also enables
`doh-resolv.path` (PathChanged on /etc/resolv.conf), whose `doh check` has NetworkManager rewrite
the file when it doesn't point at 127.0.0.1 and isn't Tailscale's own. `doh off` undoes both and disables the service; `/etc/doh.conf` keeps `enabled`, `provider`,
`url` (read line by line, never sourced). The panel runs it with `sudo -n`, else `pkexec`;
`etc/polkit-1/rules.d/50-doh.rules` lets wheel users at the machine (local, active) run exactly
`doh off` or `doh on <preset>` without a password (setuid wouldn't work on a script). A custom URL
still asks (the panel hides while polkit does), so nothing can point the system's DNS elsewhere
silently. The preset ids live in both the script and the rule. Captive portals: `NetworkManager/dispatcher.d/90-doh` runs
`doh pause` on LIMITED/PORTAL connectivity (network DNS, `/run/doh-paused`) and `doh resume` on
FULL, which first checks the provider answers over HTTPS (an RFC 8484 GET with curl), so a network
that blocks DoH stays paused instead of flapping. `resume` also restores the NetworkManager part
when DoH is on but it's missing (paused at shutdown).

## Firewall

Incoming connections, and the kill switch below. `/usr/local/bin/firewall` (`system/base`, Python run as `python3 -I`) owns one
nftables table, `inet dotfiles_firewall`, with one `input` base chain (policy drop): established
and related, `lo`, the ICMPv6 that neighbor discovery and path MTU need, ICMP errors, DHCP
replies, ping (rate limited, optional), trusted interfaces (`iifname`, wildcards allowed), the
open services and ports, the per-network ones as `iifname <device>` for the devices of active
NetworkManager connections with those names, then a rate-limited `log` (prefix `dotfiles-fw: `)
after dropping broadcast and multicast quietly. It never flushes the ruleset and has no forward
chain, so Docker's and Tailscale's tables keep working. Docker's published ports go through
forward and aren't filtered here. The whole table is replaced in one `nft -f -` transaction
(`table`, `delete table`, the new table).

Settings come from `settings.lua` `firewall` (strings, one entry per line, or lists), exported in
`hypr-settings.json`. `FirewallSync.qml` (no window) sends them as one JSON line on stdin to
`pkexec firewall apply` when they change and once at start. `etc/polkit-1/rules.d/50-firewall.rules`
allows exactly that command line for wheel users at the machine, without a password. The helper
checks every value (services from its own list, ports 1-65535, interface names, connection names
as plain strings compared, never put into a rule), saves the result to
`/etc/dotfiles/firewall.json` and loads it. `firewall.service` (before `network-pre.target`, after
`nftables.service` in case its `flush ruleset` runs) runs `firewall restore` from that file at boot.
`bin/install-services.sh` enables it, also in the installer's chroot. With no file yet (the first
boot of a new install) the defaults apply: on, nothing open, the default trusted interfaces. `NetworkManager/dispatcher.d/90-firewall`
runs `restore` on `up`/`down` while per-network rules exist, so they follow the interface.
`firewall status` (JSON) and `firewall blocked` (from `journalctl -k`) need no root, and
`dotfiles firewall` shows both plus `nft list table`.

### Kill switch

`firewall.killswitch` loads a second table, `inet dotfiles_killswitch`, from the same helper and
independent of `firewall.enabled`. Its `output` and `forward` chains (policy drop) share one list:
`lo`, tunnels by kind (`meta oifkind` `wireguard` and `tun`, so names don't matter), local bridges
to private addresses, neighbor discovery, DHCP, the VPN servers (sets of address, protocol and
port), then DNS (53, 853) is rejected, then Tailscale's own packets (mark `0x80000/0xff0000`),
replies to private addresses, and the LAN when allowed. The rest gets a reject, so programs fail
at once. Things to keep:

- No plain `ct state established accept`: a connection from before, or from a tunnel that is gone,
  would go on outside it. Only the reply direction, and only to private addresses.
- DNS is rejected before the Tailscale and LAN rules, since MagicDNS and the router pass lookups on.
  tailscaled may still use DNS over HTTPS to a well-known resolver with its mark. With DoH on, it
  asks dnscrypt-proxy, which is blocked like the rest.
- The servers come from the NetworkManager keyfiles and `/etc/wireguard/*.conf`, read directly: at
  boot there is no NetworkManager yet. Names are looked up on `apply`, before the rules load, kept
  in `/etc/dotfiles/killswitch.json` and pinned in a block in `/etc/hosts`. `firewall refresh` looks
  them up again (past that block, `getent -s hosts:dns`) and a failed lookup keeps the old address.
  The dispatcher runs it, and `firewall-endpoints.path` when a profile is saved (enabled only while
  the kill switch is on).
- Proton VPN keeps its profile in memory and picks from its own list, and it gives up with "Timeout"
  when no TCP port of the server answers before the tunnel is up. So `apply` and `refresh` read
  `~/.cache/Proton/VPN/serverlist.json` and the ports in `clientconfig.json`, in a child running as
  the user who called pkexec (root never opens files in a home). Only global addresses and port
  numbers come back. They are kept in `killswitch.json` for the next boot. Its API and DNS stay blocked.
- `killswitch.json` exists only while it's on. Unreadable `firewall.json` with that file there means
  on, and settings that lack the key leave it as it is.
- `90-doh` doesn't pause DoH while it's on: without a VPN connectivity is limited, and the network's
  DNS is blocked anyway.

`/run/dotfiles-killswitch.loaded` tells `NetworkState.qml` that it's loaded. It then asks the routing
table (`ip route get`) whether the way out is a tunnel, for the wall icon in the bar.
