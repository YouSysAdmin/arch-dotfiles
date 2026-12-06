---
title: "First steps"
description: "The keys to know, and where the everyday things are."
weight: 30
---

## Keys

**SUPER+K** lists every binding. The main ones:

| Keys                 | Action                        |
| -------------------- | ----------------------------- |
| SUPER+Enter          | Terminal (current folder)     |
| SUPER+Shift+Enter    | Terminal (home)               |
| SUPER+Shift+F, +Alt  | Files (home / current folder) |
| SUPER+Space          | Launcher (apps and panels)    |
| SUPER+W              | Close window (or the panel)   |
| SUPER+1..0, +Shift   | Go to / move to workspace     |
| SUPER+Ctrl+S         | Settings                      |
| SUPER+Ctrl+T / Space | Theme / wallpaper             |
| SUPER+Escape         | Power menu                    |

SUPER+C / V / X / A copy, paste, cut and select all the same way in terminals and other apps.
Every shortcut is written with SUPER (the Windows key). Where the host takes SUPER (a VM, a remote
session), Settings → Keyboard → Main modifier switches them all to ALT.

![Keybindings (SUPER+K)](/screenshots/keybindings.webp)

## Where things are

- **The launcher** (SUPER+Space) finds apps, the panels and system actions. See
  [Launcher](/desktop/launcher/).
- **The bar**: each widget opens its panel on click. The [panels](/desktop/) cover Wi-Fi,
  Bluetooth, audio, displays, the calendar and more.
- **Settings** (SUPER+Ctrl+S) for the everyday things, [`settings.lua`](/customizing/settings/)
  for everything else.
- **Your own changes** go in files the repo doesn't track, so updates never overwrite them. See
  [Customizing](/customizing/).

## The first things to do

- **Back up the disk encryption header:** `dotfiles disk-header-backup`, then copy the file off
  this disk.
- **Git identity:** name and email in `~/.config/git/config.local`, see [Git](/tools/git/).
- **Fingerprint or a security key** for sudo and the lock screen: `dotfiles fingerprint`,
  `dotfiles fido2`. See [Fingerprint and FIDO2](/security/fingerprint-and-fido2/).
- **Language versions** (Node.js, Python, ...): `toolchain install <name>`, see
  [Language toolchains](/tools/toolchains/).
