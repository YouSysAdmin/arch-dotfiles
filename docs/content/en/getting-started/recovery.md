---
title: "When something goes wrong"
description: "No desktop, no boot, a bad update: the ways back."
weight: 50
---

## Quick fixes

- **No desktop:** Ctrl+Alt+F2 for a console. (With autologin, tty1 logs in on its own and starts Hyprland again,
  so use tty2.)
- **Doesn't boot:** hold Space while booting and pick "Arch Linux (fallback)". That entry has none
  of the extra kernel parameters and no boot splash.
- **An update broke something (Btrfs):** Snapshots in the launcher, roll back to the one before it.
  See below.
- **No bar:** `dotfiles shell` restarts it.
- **Something's off:** `dotfiles check` lists failed services, config errors and the like.

## Snapshots

On Btrfs installs every pacman transaction takes a snapshot before and after. The Snapshots panel
(launcher or settings) lists them, makes new ones and rolls back: pick the snapshot from before
the bad update, roll back (asks for the password), reboot. Your home folder isn't touched, and the
system as it was before the rollback stays as a snapshot, so you can go back.

`dotfiles snapshot "before X"` takes one by hand.

![Snapshots panel](/screenshots/snapshots.webp)

### When it doesn't boot at all

Roll back from a live ISO: open the disk, mount the top level
(`mount -o subvolid=5 /dev/mapper/cryptroot /mnt`), `mv /mnt/@ /mnt/@.broken`, then
`btrfs subvolume snapshot /mnt/@snapshots/<n>/snapshot /mnt/@`.

If the snapshot has an older kernel than the ESP, mount it as a system
(`mount -o subvol=@ /dev/mapper/cryptroot /mnt/root`, the ESP at `/mnt/root/boot`), copy
`/mnt/root/usr/lib/modules/<version>/vmlinuz` to `/mnt/root/boot/vmlinuz-linux` and run
`arch-chroot /mnt/root mkinitcpio -P`.

How snapshots and rollbacks work: [Development → Snapshots](/development/snapshots/).

## After a hard reboot

A forced power-off can leave files that were being written empty. Look for them in the dotfiles
and in `/etc`:

```sh
find ~/.dotfiles -size 0 -not -path '*/.git/*'
```

## Suspend or hibernation hangs

Settings → System → Kernel log while sleeping (`~/.sleep-log`): suspend and hibernate then switch
to a text console (tty2) and print every kernel message there, one line per driver call, without
turning the console off while devices power down. When it hangs, the last lines stay on screen:
take a photo. Waking up goes back to the desktop. The hook is
`/usr/lib/systemd/system-sleep/sleep-log` (systemd-sleep reads hooks only from there).
