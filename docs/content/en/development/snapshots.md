---
title: "Snapshots"
description: "snapper, snap-pac and snapshot-rollback on Btrfs installs."
weight: 100
---

On Btrfs the `btrfs` feature profile installs snapper and snap-pac (`packages/btrfs.txt`) and
`system/btrfs/`:

- `/etc/snapper/configs/root` (+ `SNAPPER_CONFIGS="root"` in `/etc/conf.d/snapper`): snapshots in
  `@snapshots` at `/.snapshots`, no hourly timeline, cleanup by count (`NUMBER_LIMIT`,
  `NUMBER_LIMIT_IMPORTANT`, no qgroups) by `snapper-cleanup.timer`. `ALLOW_GROUPS="wheel"` lets the
  panel list, create and delete through snapperd without sudo. Tune the limits there and re-run
  `bin/install-system.sh`.
- `/etc/snap-pac.ini`: pre/post pairs around every pacman transaction. Kernel, systemd,
  mkinitcpio and NVIDIA updates are marked important.
- `/usr/local/bin/snapshot-rollback <n>` (root): `snapper rollback` switches the default
  subvolume, which `rootflags=subvol=@` ignores, so this script does it by name. It takes an
  important snapshot of the current `/` (the undo), makes a writable copy of snapshot n, and, when
  the copy's kernel differs from the one on the ESP (which isn't in the snapshots), installs that
  kernel to `/boot` and runs `mkinitcpio -P` chrooted into the copy (restoring `/boot` on failure).
  Then `@` becomes `@.old` (the previous `@.old` is deleted) and the copy becomes `@`. It applies
  at the next boot, and a second rollback before that reboot is refused (subvolume ids, not names).
  It refuses when `/.snapshots` isn't its own subvolume mount, since the snapshots would then leave
  with the old root. `/home`, `/var/log` and the pacman cache are untouched.
- `plugins/snapshots/Main.qml` (from the launcher and the settings panel, which show it only where
  `snapshot-rollback` is installed): list, new (manual snapshots have no cleanup algorithm, so they
  stay until deleted), delete (asks first, Del twice), roll back. The rollback goes through `pkexec` with the password (no
  polkit rule), so the panel closes first to let the polkit agent take the keyboard, and the result
  comes as a notification.
