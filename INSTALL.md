# Installing Arch Linux with full disk encryption

The base Arch install these dotfiles expect: GPT with an unencrypted ESP and a LUKS2 partition
holding either LVM with ext4 or Btrfs subvolumes, unlocked by `sd-encrypt` in a systemd initramfs, booted by
systemd-boot. The dotfiles build on exactly this: their kernel parameters go into systemd-boot
entries, Plymouth hooks in before `sd-encrypt`, and tty1 autologin turns on only when `/` is
encrypted. This guide covers just enough to boot and run `./install`, which then takes care of the
rest (swap on zram, TRIM, the desktop). When it boots, continue with [README.md](README.md#install).

[`bootstrap/arch-install.sh`](bootstrap/arch-install.sh) does the same as the manual steps below in
one go.

## Before you start

- **Back up your data.** The whole disk will be erased.
- **UEFI mode:** set the boot mode to UEFI in the firmware settings and disable CSM/Legacy.
- **Secure Boot off** for the install: the Arch ISO is not signed. It can be turned back on
  afterwards, see [Secure Boot with sbctl](#secure-boot-with-sbctl).

## USB drive

- Install [Ventoy](https://github.com/ventoy/Ventoy) and copy the ISO from
  [archlinux.org/download](https://archlinux.org/download/) onto the drive, or
- write the ISO directly: `dd if=archlinux.iso of=/dev/sdX bs=4M status=progress oflag=sync`.

## Disk layout

| Partition | Size     | Type       | Contents                                                       |
| --------- | -------- | ---------- | -------------------------------------------------------------- |
| ESP       | 1 GiB    | EFI System | FAT32, mounted at `/boot`                                      |
| LUKS      | the rest | Linux LUKS | LUKS2, opened as `cryptroot`, holding one of the layouts below |

Device names used below:

| Device         | In this document        | Examples                      |
| -------------- | ----------------------- | ----------------------------- |
| Disk           | `/dev/<your-disk>`      | `/dev/sda`, `/dev/nvme0n1`    |
| EFI partition  | `/dev/<your-disk-efi>`  | `/dev/sda1`, `/dev/nvme0n1p1` |
| LUKS partition | `/dev/<your-disk-luks>` | `/dev/sda2`, `/dev/nvme0n1p2` |

Inside LUKS, pick one layout (the installer suggests B):

- **A: LVM + ext4.** Volumes `vg0/root` and `vg0/home` with fixed sizes. Simple and well trodden,
  but no snapshots.
- **B: Btrfs** (recommended). One filesystem with subvolumes `@` (/), `@home`, `@log` (/var/log), `@pkg` (the
  pacman cache) and `@snapshots`, plus zstd compression. There are no fixed sizes, and you can take
  snapshots of `/` before upgrades (see [Snapshots on Btrfs](#snapshots-on-btrfs)).

Why `/boot` is not encrypted: systemd-boot can't read LUKS, so the kernel and initramfs live on
the ESP and the initramfs unlocks the disk. Secure Boot is what protects an unencrypted `/boot` from
tampering.

## Install

1. Boot from the USB drive and make sure the system is in UEFI mode:

   ```sh
   cat /sys/firmware/efi/fw_platform_size
   ```

   It should print `64`. If the file doesn't exist, you booted in BIOS mode.

2. Connect to the internet. Wired works out of the box. For Wi-Fi use `iwctl`:

   ```sh
   iwctl
   [iwd]# station wlan0 connect "YOUR_SSID"
   ```

   Check with `ping archlinux.org`. The clock syncs on its own (`timedatectl`).

3. Partition the disk:

   ```sh
   fdisk /dev/<your-disk>
   ```

   Create a new GPT table. **This erases the entire disk**:

   ```
   Command (m for help): g
   ```

   The ESP:

   ```
   Command (m for help): n
   Partition number: <Enter>
   First sector: <Enter>
   Last sector, +/-sectors or +/-size{K,M,G,T,P}: +1G

   Command (m for help): t
   Partition type or alias (type L to list all): uefi
   ```

   The LUKS partition, using the rest of the disk:

   ```
   Command (m for help): n
   Partition number: <Enter>
   First sector: <Enter>
   Last sector, +/-sectors or +/-size{K,M,G,T,P}: <Enter>

   Command (m for help): t
   Partition number: 2
   Partition type or alias (type L to list all): linux
   ```

   fdisk has no "Linux LUKS" type, but the type is only a label (the script sets `8309`, "Linux
   LUKS", with sgdisk). Print the table (`p`), check it, then write it (`w`).

4. Format the ESP:

   ```sh
   mkfs.fat -F 32 /dev/<your-disk-efi>
   ```

5. Create the LUKS2 container and open it. On an SSD, enable TRIM right away. `--persistent` stores
   the flag in the LUKS header, so nothing extra is needed at boot:

   ```sh
   cryptsetup luksFormat /dev/<your-disk-luks>
   cryptsetup open --allow-discards --persistent /dev/<your-disk-luks> cryptroot
   ```

   Check:

   ```sh
   cryptsetup luksDump /dev/<your-disk-luks> | grep Flags
   # Flags:          allow-discards
   ```

   [dm-crypt/Specialties](<https://wiki.archlinux.org/title/Dm-crypt/Specialties#Discard/TRIM_support_for_solid_state_drives_(SSD)>)
   describes the trade-off of TRIM on an encrypted disk: free blocks become visible. On an HDD,
   skip both flags.

6. Create the filesystems and mount them, using **one** of the layouts.

   **A: LVM + ext4.** You can skip `home` and use a single `root` volume:

   ```sh
   pvcreate /dev/mapper/cryptroot
   vgcreate vg0 /dev/mapper/cryptroot

   lvcreate -L 100G vg0 -n root
   lvcreate -l 100%FREE vg0 -n home
   lvreduce -L -256M vg0/home

   mkfs.ext4 /dev/vg0/root
   mkfs.ext4 /dev/vg0/home

   mount /dev/vg0/root /mnt
   mount --mkdir /dev/vg0/home /mnt/home
   mount --mkdir -o fmask=0077,dmask=0077 /dev/<your-disk-efi> /mnt/boot
   ```

   The 256 MiB left free in the volume group is what `e2scrub` needs for its snapshot. If you need
   hibernation, add `lvcreate -L <RAM size> vg0 -n swap` before `home`.

   **B: Btrfs:**

   ```sh
   mkfs.btrfs -L arch /dev/mapper/cryptroot

   mount /dev/mapper/cryptroot /mnt
   for sub in @ @home @log @pkg @snapshots; do btrfs subvolume create /mnt/$sub; done
   umount /mnt

   opts=noatime,compress=zstd
   mount -o $opts,subvol=@ /dev/mapper/cryptroot /mnt
   mount --mkdir -o $opts,subvol=@home /dev/mapper/cryptroot /mnt/home
   mount --mkdir -o $opts,subvol=@log /dev/mapper/cryptroot /mnt/var/log
   mount --mkdir -o $opts,subvol=@pkg /dev/mapper/cryptroot /mnt/var/cache/pacman/pkg
   mount --mkdir -o $opts,subvol=@snapshots /dev/mapper/cryptroot /mnt/.snapshots
   mount --mkdir -o fmask=0077,dmask=0077 /dev/<your-disk-efi> /mnt/boot
   ```

   Logs and the pacman cache get subvolumes of their own, so snapshots of `/` don't carry them, and
   rolling `/` back doesn't lose logs. Btrfs trims free space by itself on SSDs (`discard=async` is
   the default), which works through the LUKS `allow-discards` flag. If you need hibernation,
   create a swap file: `btrfs filesystem mkswapfile --size <RAM size> /swap/swapfile` on a
   subvolume of its own.

   In both layouts, swap goes to zram (the dotfiles set it up), so there's no swap volume.
   `fmask`/`dmask` on the ESP stop `bootctl` from complaining that `random-seed` is world readable,
   and `genfstab` carries all mount options into fstab.

7. Install the base system. Pick `intel-ucode` or `amd-ucode` for your CPU. Beyond what it takes to
   boot and get online, this is what the dotfiles' `./install` needs to start: `git` and `python`
   (dotbot), and `zsh` (their shell). Everything else comes from `packages/` later:

   ```sh
   pacstrap -K /mnt base linux linux-firmware intel-ucode \
            networkmanager sudo vim git python zsh \
            lvm2            # layout A, for layout B use btrfs-progs instead
   ```

8. Generate fstab and enter the new system:

   ```sh
   genfstab -U /mnt >> /mnt/etc/fstab
   arch-chroot /mnt
   ```

9. Time zone and hardware clock:

   ```sh
   ln -sf /usr/share/zoneinfo/Europe/Kyiv /etc/localtime
   hwclock --systohc
   ```

10. Locale. Uncomment `en_US.UTF-8 UTF-8` in `/etc/locale.gen`, then:

    ````sh
    locale-gen
    echo LANG=en_US.UTF-8 > /etc/locale.conf
    ```git clone https://github.com/nodenv/nodenv.git ~/.nodenv

    ````

11. Console keymap. The `sd-vconsole` hook reads this file, and `mkinitcpio` warns without it:

    ```sh
    echo KEYMAP=us > /etc/vconsole.conf
    ```

12. Hostname:

    ```sh
    echo yourhostname > /etc/hostname
    ```

13. Create a user:

    ```sh
    useradd -m -G wheel -s /usr/bin/zsh yourusername
    passwd yourusername
    EDITOR=vim visudo
    # uncomment: %wheel ALL=(ALL:ALL) ALL
    ```

    With no root password set, root login stays locked and everything goes through `sudo`.

14. Configure the initramfs. In `/etc/mkinitcpio.conf`:

    ```sh
    # A: LVM + ext4
    HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt lvm2 filesystems fsck)
    # B: Btrfs (no lvm2, and fsck does nothing for Btrfs, so it's left out)
    HOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems)
    ```

    Order matters: `keyboard` and `sd-vconsole` come before `sd-encrypt`, otherwise the password
    prompt may have no keyboard or the wrong layout. With LVM, `sd-encrypt` comes before `lvm2`,
    because LVM lives inside LUKS.

    Recent mkinitcpio builds only the default image. Turn the fallback image back on, without
    autodetect, so the fallback boot entry has something that boots on any hardware (the dotfiles
    install the same preset later, adding `-S autodetect,plymouth`). In
    `/etc/mkinitcpio.d/linux.preset`:

    ```sh
    PRESETS=('default' 'fallback')
    fallback_image="/boot/initramfs-linux-fallback.img"
    fallback_options="-S autodetect"
    ```

    Then build both:

    ```sh
    mkinitcpio -P
    ```

15. Find the UUID of the LUKS partition. It has to be the **partition** (`TYPE="crypto_LUKS"`), not
    `/dev/mapper/cryptroot` and not `/dev/vg0/root`:

    ```sh
    blkid -s UUID -o value /dev/<your-disk-luks>
    ```

    Below it's called `<LUKS-UUID>`. The examples substitute it with `$(blkid ...)` to avoid copying
    it by hand.

16. Install systemd-boot:

    1. Install it to the ESP. `bootctl` adds the NVRAM entry and puts it first in the boot order:

       ```sh
       bootctl install
       ```

    2. `/boot/loader/loader.conf`:

       ```
       default  arch.conf
       timeout  3
       console-mode max
       editor   no
       ```

       `editor no` prevents editing the kernel command line from the menu. Otherwise anyone at the
       keyboard can append `init=/bin/sh`. The dotfiles later set `timeout 0` (hold Space while
       booting to show the menu).

    3. The Arch entry. Keep the `options` line to what's needed to boot: the dotfiles append their
       kernel parameters (`kernel-params/`) to this entry, and never to the fallback one:

       ```sh
       cat > /boot/loader/entries/arch.conf <<EOF
       title   Arch Linux
       linux   /vmlinuz-linux
       initrd  /initramfs-linux.img
       options rd.luks.name=$(blkid -s UUID -o value /dev/<your-disk-luks>)=cryptroot root=/dev/vg0/root rw
       EOF
       ```

       For layout B (Btrfs), the `options` line is:

       ```
       options rd.luks.name=<LUKS-UUID>=cryptroot root=/dev/mapper/cryptroot rootflags=subvol=@ rw
       ```

       `rw` is required here: systemd-boot doesn't add it on its own. There's no
       `initrd /intel-ucode.img` line, because the `microcode` hook already puts the microcode inside
       the initramfs.

    4. The fallback entry, using the fallback image from step 14:

       ```sh
       sed -e 's/^title.*/title   Arch Linux (fallback)/' \
           -e 's/initramfs-linux.img/initramfs-linux-fallback.img/' \
           /boot/loader/entries/arch.conf > /boot/loader/entries/arch-fallback.conf
       ```

    5. Check: `bootctl list`.

## Finish

1. Network, so you can get online after the first boot:

   ```sh
   systemctl enable NetworkManager
   ```

2. Exit, unmount and reboot:

   ```sh
   exit
   umount -R /mnt
   cryptsetup close cryptroot
   reboot
   ```

3. systemd asks for the `cryptroot` passphrase at boot, then shows the usual login. Get online
   (`nmtui` for Wi-Fi) and check with `ping archlinux.org`.

4. Install the dotfiles:

   ```sh
   git clone --recursive https://github.com/YouSysAdmin/arch-dotfiles ~/.dotfiles
   ~/.dotfiles/install
   ```

   Besides the desktop, `./install` sets up the boot side: swap on zram, `fstrim.timer`,
   systemd-boot updates, the Plymouth password prompt in the theme's colors, a quiet boot, the
   hidden boot menu and tty1 autologin (because `/` is encrypted). Reboot once more, and from then
   on the disk passphrase is the only password, followed by the desktop. See
   [README.md](README.md#install).

> **Important:** after the first boot, make the LUKS header backup from
> [Back up the LUKS header](#back-up-the-luks-header) and keep it off this disk.

## Notes

### Back up the LUKS header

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

### Snapshots on Btrfs

Layout B is ready for snapper: `@snapshots` is mounted at `/.snapshots`, and logs and the pacman cache
are outside `/`. The dotfiles set snapper up on Btrfs (snap-pac snapshots around every pacman run,
the snapshots panel, `snapshot-rollback <n>`, see docs/DEVELOPMENT.md).

When the system no longer boots at all, roll back from a live ISO: open the disk, mount the top level
(`mount -o subvolid=5 /dev/mapper/cryptroot /mnt`), `mv /mnt/@ /mnt/@.broken`, then
`btrfs subvolume snapshot /mnt/@snapshots/<n>/snapshot /mnt/@`. If the snapshot has an older kernel
than the ESP, mount it as a system (`mount -o subvol=@ /dev/mapper/cryptroot /mnt/root`, the ESP at
`/mnt/root/boot`), copy `/mnt/root/usr/lib/modules/<version>/vmlinuz` to `/mnt/root/boot/vmlinuz-linux`
and run `arch-chroot /mnt/root mkinitcpio -P`.

### UKI instead of separate vmlinuz and initramfs (systemd-boot)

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

### Secure Boot with sbctl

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

### Unlocking with TPM2 or FIDO2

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

## Installer

[`bootstrap/arch-install.sh`](bootstrap/arch-install.sh) runs the steps above as a wizard, then
installs the dotfiles. **It erases the disk you pick.** Boot the Arch ISO, get online (Wi-Fi:
`iwctl station wlan0 connect <network>`), then:

```sh
curl -fsSL https://raw.githubusercontent.com/YouSysAdmin/arch-dotfiles/master/bootstrap/arch-install.sh -o arch-install.sh
less arch-install.sh    # read what you are about to run as root
bash arch-install.sh
```

For a fixed version, use a tag or commit instead of `master` in the URL.

1. **Questions**, each with a suggested answer you can edit: the disk (from a list, without the
   ISO's own drive), Btrfs (the default) or LVM + ext4 (and the root size for LVM), hostname, timezone, locale,
   console keymap, username, whether to install the dotfiles (and from which repository and
   branch), the disk password and the user password (each twice, never shown or logged). Answers
   are checked as you go (the timezone must exist, the username must be valid, ...).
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
   login, `bin/first-login.sh`, before Hyprland starts. If this step fails, the base system still
   works, and the installer says how to finish by hand.
6. **Reboot**: the disk password, then the desktop.

Every answer can be preset in the environment, and is then offered as the default:
`DISK`, `LAYOUT`, `ROOT_SIZE`, `HOST_NAME`, `TIMEZONE`, `LOCALE`, `KEYMAP`, `USERNAME`,
`DOTFILES` (`no` for the base system only), `REPO`, `BRANCH`. The log is saved to
`/var/log/arch-install.log` on the new system.

## References

- [Installation guide](https://wiki.archlinux.org/title/Installation_guide)
- [dm-crypt: LVM on LUKS](https://wiki.archlinux.org/title/Dm-crypt/Encrypting_an_entire_system#LVM_on_LUKS)
- [dm-crypt: systemd-cryptsetup-generator](https://wiki.archlinux.org/title/Dm-crypt/System_configuration#Using_systemd-cryptsetup-generator)
- [systemd-boot](https://wiki.archlinux.org/title/Systemd-boot)
- [Unified kernel image](https://wiki.archlinux.org/title/Unified_kernel_image)
- [Secure Boot: sbctl](https://wiki.archlinux.org/title/Unified_Extensible_Firmware_Interface/Secure_Boot#sbctl)
- [systemd-cryptenroll](https://wiki.archlinux.org/title/Systemd-cryptenroll)
- [Btrfs](https://wiki.archlinux.org/title/Btrfs)
- [Snapper](https://wiki.archlinux.org/title/Snapper)
- [Zram](https://wiki.archlinux.org/title/Zram)
