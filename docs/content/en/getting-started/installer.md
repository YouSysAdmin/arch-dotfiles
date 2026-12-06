---
title: "Installer"
description: "From the Arch ISO to the desktop in one script. It erases the disk you pick."
weight: 10
---

[`bootstrap/arch-install.sh`](https://github.com/YouSysAdmin/arch-dotfiles/blob/master/bootstrap/arch-install.sh)
runs the [manual install](/getting-started/manual-install/) as a wizard, then installs the
dotfiles.

{{< callout type="danger" title="It erases the disk you pick" >}}
Back up your data first. Nothing is changed before you confirm the disk by typing its name.
{{< /callout >}}

## Before you start

- **UEFI mode:** set the boot mode to UEFI in the firmware settings and disable CSM/Legacy.
- **Secure Boot off** for the install: the Arch ISO is not signed. It can be turned back on
  afterwards, see [Secure Boot with sbctl](/security/disk-encryption/#secure-boot-with-sbctl).
- **A USB drive** with the ISO from [archlinux.org/download](https://archlinux.org/download/):
  copy it onto a [Ventoy](https://github.com/ventoy/Ventoy) drive, or write it directly with
  `dd if=archlinux.iso of=/dev/sdX bs=4M status=progress oflag=sync`.

## Run it

Boot the Arch ISO, get online (Wi-Fi: `iwctl station wlan0 connect <network>`), then:

```sh
curl -fsSL https://raw.githubusercontent.com/YouSysAdmin/arch-dotfiles/master/bootstrap/arch-install.sh -o arch-install.sh
less arch-install.sh    # read what you are about to run as root
bash arch-install.sh
```

For a fixed version, use a tag or commit instead of `master` in the URL.

## What it does

1. **Questions**, each with a suggested answer you can edit: the disk (from a list, without the
   ISO's own drive), Btrfs (the default) or LVM + ext4 (and the root size for LVM), hostname,
   timezone, locale, console keymap, username, whether to install the dotfiles (and from which
   repository and branch), the disk password and the user password (each twice, never shown or
   logged). Answers are checked as you go (the timezone must exist, the username must be valid,
   ...).
2. **A summary**, and the disk name typed once more. Nothing is changed before this.
3. **The base system**, as in the manual steps: partitions, LUKS2 (`cryptroot`), LVM or Btrfs,
   `pacstrap`, locale and time, the initramfs with a fallback image, systemd-boot with a default
   and a fallback entry. TRIM is enabled on SSDs. The user gets sudo through its own drop-in,
   `/etc/sudoers.d/10-<user>` (checked with `visudo`), and is in `wheel` for polkit. The settings
   panel's "Passwordless sudo" switches that rule to `NOPASSWD` and back.
4. **Wi-Fi**: networks you joined with `iwctl` are copied to NetworkManager (root-only files), so
   the new system is online after the reboot.
5. **The dotfiles**, inside the chroot: cloned into `~/.dotfiles` as the user, then packages,
   system files, the boot splash and services as root, then the links as the user. What needs a
   running session (user services, GTK settings, the Tailscale operator) runs once at the first
   login, before Hyprland starts. If this step fails, the base system still works, and the
   installer says how to finish by hand.
6. **Reboot**: the disk password, then the desktop.

Every answer can be preset in the environment, and is then offered as the default:
`DISK`, `LAYOUT`, `ROOT_SIZE`, `HOST_NAME`, `TIMEZONE`, `LOCALE`, `KEYMAP`, `USERNAME`,
`DOTFILES` (`no` for the base system only), `REPO`, `BRANCH`. The log is saved to
`/var/log/arch-install.log` on the new system.

## Which layout

- **Btrfs** (the default): one filesystem with subvolumes `@` (/), `@home`, `@log` (/var/log),
  `@pkg` (the pacman cache) and `@snapshots`, zstd compression, no fixed sizes. Every pacman run
  takes a [snapshot](/getting-started/recovery/#snapshots) you can roll back to.
- **LVM + ext4**: volumes `vg0/root` and `vg0/home` with fixed sizes. Simple and well trodden,
  but no snapshots.

{{< callout type="warning" title="Back up the LUKS header" >}}
After the first boot, run `dotfiles disk-header-backup` and keep the file off this disk. A damaged
header means all data is lost, and the password won't help. See
[Disk encryption](/security/disk-encryption/#back-up-the-luks-header).
{{< /callout >}}
