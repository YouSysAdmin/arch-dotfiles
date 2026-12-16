---
title: "Disk encryption"
description: "The LUKS header backup, unlocking with TPM2 or FIDO2, Secure Boot and unified kernel images."
weight: 10
---

`/` is a LUKS2 partition opened as `cryptroot` by `sd-encrypt` in the initramfs. Only the ESP
(`/boot`) isn't encrypted: systemd-boot can't read LUKS, so the kernel and initramfs live there and
the initramfs unlocks the disk. Secure Boot is what protects an unencrypted `/boot` from tampering.

## The disk password

```sh
dotfiles disk-password        # change it
dotfiles disk-header-backup   # save the header to Documents: keep a copy elsewhere
dotfiles disk-fido2           # unlock with a FIDO2 key too, see Fingerprint and FIDO2
```

## Autologin

tty1 logs in without a password while `~/.autologin` exists, and asks for it otherwise. The first
install creates the file when `/` is encrypted, since the disk password already proves who is
there. Without encryption it doesn't, but you can turn it on yourself: Settings → System →
Autologin, or

```sh
touch ~/.autologin   # on
rm ~/.autologin      # off
```

It applies from the next boot (or logout). Later `./install` runs don't bring a removed file back.

{{< callout type="warning" title="Without disk encryption" >}}
Anyone who turns the computer on gets straight into your session.
{{< /callout >}}

## Back up the LUKS header

A damaged header means all data is lost, and the passphrase won't help. Make a copy and keep it
somewhere other than this disk:

```sh
sudo cryptsetup luksHeaderBackup /dev/<your-disk-luks> \
     --header-backup-file luks-header-backup-$(date -I).img
```

To restore:

```sh
sudo cryptsetup luksHeaderRestore /dev/<your-disk-luks> \
     --header-backup-file /path/to/luks-header-backup.img
```

The backup contains the key slots, so an old passphrase that was later removed from the disk still
opens the data through this backup. Store it accordingly.

## UKI instead of separate vmlinuz and initramfs (systemd-boot)

A Unified Kernel Image is the kernel, initramfs, microcode and kernel command line in one EFI file.
systemd-boot picks such files up from `/boot/EFI/Linux/` by itself, with no `loader/entries`. The
main reason to use one is Secure Boot: one file gets signed, the command line along with it, and it
can't be swapped.

1. Kernel command line in `/etc/kernel/cmdline`:

   ```sh
   echo "rd.luks.name=$(blkid -s UUID -o value /dev/<your-disk-luks>)=cryptroot root=/dev/vg0/root rw" > /etc/kernel/cmdline
   ```

   For Btrfs, use `root=/dev/mapper/cryptroot rootflags=subvol=@` instead of `root=/dev/vg0/root`.

2. In `/etc/mkinitcpio.d/linux.preset`, comment out `default_image` and `fallback_image`, and set:

   ```sh
   default_uki="/boot/EFI/Linux/arch-linux.efi"
   fallback_uki="/boot/EFI/Linux/arch-linux-fallback.efi"
   ```

3. Build, then remove the old entries and images:

   ```sh
   mkdir -p /boot/EFI/Linux
   mkinitcpio -P
   rm /boot/loader/entries/arch*.conf /boot/initramfs-linux*.img
   ```

4. In `loader.conf`, change `default arch.conf` to `default arch-linux.efi`.

The dotfiles don't handle UKIs yet: their `linux.preset` and `kernel-params/` assume separate images
and loader entries. With a UKI, put the kernel parameters into `/etc/kernel/cmdline` yourself.

## Secure Boot with sbctl

Do this once the system already boots. Put Secure Boot into **Setup Mode** in the firmware (clear
the platform keys), then:

```sh
sudo pacman -S sbctl
sbctl status                     # should show Setup Mode: Enabled
sudo sbctl create-keys
sudo sbctl enroll-keys -m        # -m keeps the Microsoft keys, GPU option ROMs may need them
```

Sign everything the firmware loads:

```sh
sudo sbctl verify                # lists unsigned files
sudo sbctl sign -s /boot/EFI/systemd/systemd-bootx64.efi
sudo sbctl sign -s /boot/EFI/BOOT/BOOTX64.EFI
sudo sbctl sign -s /boot/EFI/Linux/arch-linux.efi     # with a UKI
# without a UKI: sudo sbctl sign -s /boot/vmlinuz-linux
```

`-s` records the file, and the sbctl pacman hook re-signs it after every upgrade. Then enable Secure
Boot in the firmware.

## Unlocking with TPM2 or FIDO2

These need `sd-encrypt`. The passphrase stays as a fallback key slot.

TPM2, where the disk unlocks by itself as long as the boot chain is unchanged:

```sh
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/<your-disk-luks>
```

PCR 7 is the Secure Boot state. Without Secure Boot enabled, TPM unlock protects almost nothing:
anyone with physical access can boot their own system, and the TPM hands over the key just the same.
For an extra PIN, add `--tpm2-with-pin=yes`.

A FIDO2 key (YubiKey and similar):

```sh
sudo systemd-cryptenroll --fido2-device=auto /dev/<your-disk-luks>
```

In both cases, add `rd.luks.options=tpm2-device=auto` or `rd.luks.options=fido2-device=auto` to the
kernel command line: the `options` line of the systemd-boot entry, or `/etc/kernel/cmdline` for a
UKI. Then rebuild the initramfs or UKI (`mkinitcpio -P`). The cleanest way with these dotfiles is to
put the option into `kernel-params/<profile>` and rerun `bin/install-system.sh`.

A recovery key you can write down on paper:

```sh
sudo systemd-cryptenroll --recovery-key /dev/<your-disk-luks>
```
