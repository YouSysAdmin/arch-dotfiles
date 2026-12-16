---
title: "Getting Started"
description: "Install it from the Arch ISO or on an existing Arch system, then find your way around."
weight: 10
icon: rocket
---

![Desktop: editor and terminal tiled, bar on top](/screenshots/desktop.webp)

There are two ways in:

- **A new machine:** the [installer](/getting-started/installer/) runs from the Arch ISO, sets up
  an encrypted disk and installs everything. It erases the disk you pick. The same steps by hand
  are in [Manual install](/getting-started/manual-install/).
- **An existing Arch install:** clone the repository and run `./install`:

  ```sh
  git clone --recursive https://github.com/YouSysAdmin/arch-dotfiles ~/.dotfiles
  ~/.dotfiles/install
  ```

  Reboot afterwards. Run `~/.dotfiles/install` again after pulling changes.

The dotfiles expect the base the installer makes: an encrypted `/` (LUKS2) and systemd-boot. On
another layout most of the desktop works, but the boot side (kernel parameters, the boot screen)
doesn't. Autologin is off without encryption, `touch ~/.autologin` turns it on.

Then: [First steps](/getting-started/first-steps/) for the keys and where things are,
[Updating](/getting-started/updating/) for keeping it current and moving to a new install, and
[When something goes wrong](/getting-started/recovery/).
