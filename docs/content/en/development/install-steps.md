---
title: "Install steps"
description: "What ./install does, step by step, and how the installer runs them in a chroot."
weight: 20
---

`./install` wraps dotbot, so its flags work:

```sh
./install --only link         # just (re)create symlinks
./install --only link clean   # and remove dead ones
./install --except shell      # symlinks only, skip the install-*.sh steps
bin/install-system.sh         # any step on its own
```

1. **clean:** removes dead symlinks into the repo under `~`, `~/.config` (recursive),
   `~/.local/bin` and `<Pictures>/Wallpapers`. Only links that point into the repo.
2. **link:** each top-level entry of `config/<tool>/` into `~/.config/<tool>/` (`glob: true`, so
   `~/.config/<tool>` stays a real directory where tools can write state). A new top-level file
   under `config/<tool>/` therefore needs `./install --only link`. Also `home/` -> `~`,
   `shell/*` -> `~/.local/share/shell`, `misc/bin/*` -> `~/.local/bin`,
   `wallpapers/*` -> `<Pictures>/Wallpapers`.

`<Pictures>` and the other user directories come from `~/.config/user-dirs.dirs` through
`misc/bin/user-dir` (like `xdg-user-dir`, but with the English default when unset), never as a
hardcoded `~/Pictures`: `./install` exports `XDG_PICTURES_DIR` for dotbot, the wallpaper and
screenshot scripts and the wallpaper picker call `user-dir`, and `theme.lua` writes mpv's
screenshot directory.
3. **steps** (`bin/`):
   - `install-packages.sh`: `packages/base.txt` plus the detected profiles' lists. Besides the
     hardware profiles (DMI) there are feature profiles from the system's setup
     (`feature_profiles` in `bin/lib.sh`): `btrfs` when `/` is on Btrfs, `gpu-intel`,
     `gpu-amd` and `gpu-nvidia` by the PCI bus (not next to a hardware profile).
   - `install-system.sh`: generates locales (en_US, the system's `LANG` and any in `DOTFILES_LOCALES`, e.g. `DOTFILES_LOCALES="uk_UA.UTF-8" ./install`), copies `system/base` and `system/<profile>` into `/`
     (keeping each file's mode), adds `kernel-params/base` and `kernel-params/<profile>` to the
     default systemd-boot entry only, hides the boot menu (`timeout 0`), sets up tty1 autologin
     (a getty drop-in that checks for `~/.autologin` at every start, the file itself is created only
     on the first run and only when `/` is on dm-crypt) and, on Btrfs, makes sure `/.snapshots` exists (mode 750).
   - `install-plymouth.sh`: writes the Plymouth theme from the current colors and logo, rebuilds
     the initramfs only when it or the mkinitcpio config changed.
   - `install-services.sh`: system services (NetworkManager, bluetooth, power-profiles-daemon,
     timesyncd, fstrim, systemd-oomd, tailscaled, snapper-cleanup on Btrfs, per-profile ones) and the user services (quickshell, hypridle,
     hyprpolkitagent, mako, cliphist, hyprsunset, ssh-agent). `--user` does only the latter.
   - `install-editor.sh`: [duck-editor](https://github.com/YouSysAdmin/duck-editor) into
     `~/.local/bin` from its latest release, SHA256-checked.
   - `install-local.sh`: creates the per-machine files if missing (`settings-local.lua`, which must
     exist before Hyprland starts, `launcher-hidden.local`, git's `config.local` and `ignore.local`,
     mako's `config.local` and mpv's `local.conf`, which the repo's configs include: mako fails on a
     missing include, mpv complains) and builds the global git ignore file. Ghostty (`?` prefix),
     fontconfig (`ignore_missing`) and uwsm's env (`[ -r ]`) skip a missing local file. With `~/.autologin`, an encrypted `/` and no keyring yet, it creates a passwordless default
     gnome-keyring (nothing types a login password to unlock it, and the disk is encrypted anyway). Without encryption it doesn't: the secrets would be readable from the disk.
   - `install-theme.sh`: GTK settings through gsettings (adw-gtk3-palette, Papirus light or dark from `mode`, then `folder-icons` and `gtk-fonts`).

## Running in the installer's chroot

`bootstrap/arch-install.sh` runs `install-packages`, `-system`, `-plymouth` and `-services` as
root inside `arch-chroot`, and the links as the user. So the steps must work there:

- `sudo` is a function in `bin/lib.sh` that runs the command directly as root.
- The user they set things up for is `$DOTFILES_USER` (falls back to `$SUDO_USER`, `$USER`).
- `in_chroot` guards anything that needs a running systemd, udev or user session.
- What can't run there goes to `bin/first-login.sh`, which `home/zprofile` runs once at the first
  login on tty1 while `~/.local/state/dotfiles/first-login` exists.

## Testing the installer

`bootstrap/test-vm.sh` runs it in QEMU (UEFI, KVM, needs `qemu-desktop` and `edk2-ovmf`):

```sh
bootstrap/test-vm.sh install ~/Downloads/archlinux-<date>-x86_64.iso [btrfs|lvm]   # Btrfs by default
bootstrap/test-vm.sh boot    # a window, disk and user password: test
bootstrap/test-vm.sh clean
```

`install` boots the ISO with archiso's `script=` parameter and answers the wizard from a script.
The output goes to `~/.cache/arch-dotfiles-vm/serial.log`. The installer comes from the checkout,
the dotfiles it installs from `REPO`/`BRANCH` (GitHub master by default), so push fixes to the
install steps before testing them. In the `boot` window, Ctrl+Alt+G grabs the keyboard so SUPER
shortcuts reach the VM instead of the host.
