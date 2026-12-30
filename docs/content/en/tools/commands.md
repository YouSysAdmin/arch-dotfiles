---
title: "Commands"
description: "dotfiles for upkeep, and the other helpers in ~/.local/bin."
weight: 10
---

## dotfiles

`dotfiles` gathers what otherwise means remembering a script or a cryptsetup command. It asks for
your password when a step needs root. `dotfiles help` lists everything.

```sh
dotfiles check                # what needs attention: failed services, config errors, .pacnew
                              # files, orphan packages, /etc files that differ from the repo
dotfiles update               # pull the dotfiles and install (also: relink, packages, system)
dotfiles boot-screen          # the disk-password screen in the current theme's colors
dotfiles disk-password        # change the disk encryption password
dotfiles disk-header-backup   # save the encryption header to Documents: keep a copy elsewhere
dotfiles snapshot "before X"  # Btrfs: a snapshot of / now
dotfiles fingerprint          # sudo, polkit and the lock screen take a finger too
dotfiles fido2                # sudo, polkit (and the lock screen) take a FIDO2 key touch
dotfiles disk-fido2           # the disk unlocks at boot with the key too
dotfiles firewall             # what the firewall lets in, what it blocked lately, the kill switch
dotfiles clean                # package cache, journal; orphan packages after asking
```

Also `initramfs` (rebuild), `gtk` (theme, icons, fonts again) and `shell` (restart the bar).

## Other commands

| Command                   | What it does                                                  |
| ------------------------- | ------------------------------------------------------------- |
| `toolchain`               | Install / update language version managers, see [Language toolchains](/tools/toolchains/) |
| `update-system`           | `yay -Syu` when yay is installed, else `sudo pacman -Syu` (the bar's update icon runs it) |
| `wallpaper <image>`       | Set the wallpaper (the picker does the same)                  |
| `screenshot [region\|output\|window]` | What Print does                                   |
| `screenrecord [region\|output\|stop]` | What Alt+Print does                               |
| `camera-bubble`           | The webcam in a bubble on top, see [Media](/desktop/media/#camera-bubble) |
| `play-audio <files>`      | Play music in the background, see [Media](/desktop/media/#music-in-the-background) |
| `terminal-here <cmd>`     | Run a terminal in the focused terminal's directory (SUPER+Enter) |
| `run-as-float <cmd>`      | Run a command in a floating terminal, see [Scripting](/customizing/scripting/#run-as-float) |
| `clipboard-history wipe`  | Empty the clipboard history and the clipboard, see [Launcher](/desktop/launcher/#clipboard-history) |
| `user-dir PICTURES`       | Your Pictures, Downloads, ... folder (from `user-dirs.dirs`)  |
| `settings-backup export`  | Your settings in one archive, see [Updating](/getting-started/updating/#moving-to-a-new-install) |
| `dk`                      | The default editor ([duck-editor](https://github.com/YouSysAdmin/duck-editor)) |

The panels can be driven from scripts and key bindings too: `qs ipc call <panel> toggle`, see
[Development → Quickshell](/development/quickshell/).
